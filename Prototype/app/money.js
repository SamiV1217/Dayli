// Money and bill rules, after Money.swift, Bills.swift and FinancesPageView.swift. Amounts are whole cents.
const parseMoney = (text) => {
  const clean = String(text).replace(/[^0-9.,-]/g, '');
  if (!/^-?(\d+|\d{1,3}(,\d{3})+)?(\.\d*)?$/.test(clean) || !/\d/.test(clean)) return null;
  return Math.round(+clean.replace(/,/g, '') * 100);
};
const editable = (cents) => (cents ? (cents / 100).toLocaleString('en-US', { maximumFractionDigits: 2 }) : '');
const money = (cents) => (cents / 100).toLocaleString('en-US', { style: 'currency', currency: 'USD', minimumFractionDigits: cents % 100 ? 2 : 0, maximumFractionDigits: cents % 100 ? 2 : 0 });

// Months counted from year 0, so they can be compared and subtracted.
const monthIndex = (year, m) => year * 12 + m - 1;
const indexName = (i, near) => MONTHS[i % 12] + (Math.floor(i / 12) === Math.floor(near / 12) ? '' : ' ' + Math.floor(i / 12));

// A bill's rule is { type: 'oneTime' | 'monthly' | 'everyFew' | 'specific', n, months }.
function ruleDue(rule, start, i) {
  if (i < start) return false;
  if (rule.type === 'oneTime') return i === start;
  if (rule.type === 'everyFew') return (i - start) % rule.n === 0;
  return rule.type === 'monthly' || rule.months.includes((i % 12) + 1);
}
const billDue = (bill, i) => (bill.end == null || i <= bill.end) && ruleDue(bill.rule, bill.start, i);
function nextDue(rule, start, end, from) {
  for (let i = Math.max(from, start), n = 0; n < 120; i++, n++) {
    if (end != null && i > end) return null;
    if (ruleDue(rule, start, i)) return i;
  }
  return null;
}
const ruleText = (rule) => ({
  oneTime: () => 'One time', monthly: () => 'Every month', everyFew: () => (rule.n === 12 ? 'Every year' : `Every ${rule.n} months`),
  specific: () => rule.months.map((m) => MONTHS[m - 1].slice(0, 3)).join(', '),
}[rule.type]());

let lineCount = 0;
const newItem = (kind, title, cents, more) => ({ id: `line${Date.now()}-${lineCount++}`, kind, title, cents, saved: 0, ...more });
// Adds a line for each bill due this month. A line removed by hand stays removed.
function addDueBills(app, book, m) {
  const { items } = monthOf(book, m), i = monthIndex(book.year, m);
  for (const bill of app.bills) {
    if (billDue(bill, i) && !items.some((x) => x.bill === bill.id)) items.push(newItem('bill', bill.title, bill.cents, { bill: bill.id }));
  }
}
// Every line copied from a bill, in every notebook, that wasn't edited by hand.
function eachCopy(app, id, act) {
  for (const book of Object.values(app.books)) {
    for (const [m, month] of Object.entries(book.months)) {
      for (const line of month.items) if (line.bill === id && !line.gone && !line.edited) act(line, monthIndex(book.year, +m));
    }
  }
}
// Unlinked, so the bill can come back if it's due again. A line removed by hand keeps its link.
function removeCopy(line) { line.gone = true; line.bill = null; }
// `changes` holds only what changed. from = the month being looked at; all = reach earlier months too.
function changeBill(app, bill, changes, from, all) {
  Object.assign(bill, changes);
  if (changes.rule) bill.end = null; // a new schedule restarts a stopped bill
  eachCopy(app, bill.id, (line, i) => {
    if (!all && i < from) return;
    if (changes.rule && i >= from && !billDue(bill, i)) { removeCopy(line); return; }
    if (changes.title !== undefined) line.title = changes.title;
    if (changes.cents !== undefined) line.cents = changes.cents;
  });
}
function stopBill(app, bill, after) {
  bill.end = after;
  eachCopy(app, bill.id, (line, i) => { if (i > after) removeCopy(line); });
}
