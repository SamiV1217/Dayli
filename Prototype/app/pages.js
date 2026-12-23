// The screens you changed since the design, rebuilt after the SwiftUI views in DayliFeatures.
const wide = () => innerWidth > 700;
const book = () => bookOf(S.app);
const monthNo = () => +(S.route.split('#')[1] || '').split('/')[0] || 0;
const pageID = () => S.route.split('/')[1];
const month = () => monthOf(book(), monthNo());
const page = () => month().pages.find((p) => p.id === pageID());
const hex = () => monthHex(book(), monthNo());
const save = () => send({ type: 'app', app: S.app });
const tracker = () => book().trackers.find((t) => t.id === S.app.tracker) || book().trackers[0];
const nextLevel = (n) => ((n || 0) + 1) % 4;
const edit = iconBtn('edit', 'pencil', 'Edit');
const empty = (text) => `<p class="muted">${esc(text)}</p>`;
const pageBar = (title, actions = '', done = 'Save') => bar({ back: book().title, title, hex: hex(), actions: (hasCover() ? '' : controls()) + actions, editing: !!S.draft, save: done });
// Month settings and Add page live on the Cover, or everywhere if the month has none.
const hasCover = () => month().pages.some((p) => p.kind === 'cover');
const holes = '<div class="holes" aria-hidden="true"><i></i><i></i><i></i></div>';
const paper = (html) => `<section class="paper scroll" data-scroll="paper">${html}</section>${holes}`;
const numberOn = (n, on = n) => (S.app.numbers && on ? n : '');

const VIEWS = {
  // ---- Notebook: year cards, then months (NotebookView, YearPagesSection) ----
  Year() {
    const b = book();
    const next = [...S.app.birthdays].sort((x, y) => until(x) - until(y))[0];
    const cards = [
      ['Birthdays', 'BirthdaysPage', 'gift', '#FBE7B5', next ? `${next.name}, ${countdown(until(next)).toLowerCase()}` : 'Add the first one'],
      ['Year goals', 'YearGoals', 'goals', '#DCEFEA', b.yearGoals.length ? `${b.yearGoals.filter((g) => g.done).length} of ${b.yearGoals.length} done` : 'Add the first one'],
      ['Trackers', 'YearTrackers', 'grid', '#D6E6F5', b.trackers.length ? `${b.trackers.length} tracker${b.trackers.length > 1 ? 's' : ''}` : 'Add the first one'],
    ];
    return bar({ back: 'Notebooks' }) + `<main class="scroll body">
      <h2 class="title">${esc(b.title)}</h2>
      <div class="cards">${cards.map(([t, to, i, tint, sum]) => btn('go', `${icon(i, 26)}<b>${t}</b><span>${esc(sum)}</span>`, { v: to, cls: 'yearcard', style: `background:${tint}` })).join('')}</div>
      <h3 class="months-title">Months</h3>
      <div class="months">${MONTHS.map((name, i) => {
        const color = monthHex(b, i + 1);
        const now = TODAY_KEY.startsWith(`${b.year}-${two(i + 1)}`);
        return btn('openMonth', name, { v: i + 1, cls: 'month' + (now ? ' now' : ''), style: `background:${color};color:${textOn(color)}` });
      }).join('')}</div></main>`;
  },

  // ---- Cover ----
  CoverPage() {
    const { cover } = month();
    return `<div class="cover" style="background:${cover.paper || book().paper}">
      <svg viewBox="0 0 358 676" role="img" aria-label="Cover for ${MONTHS[monthNo() - 1]}">${coverPrint(cover, MONTHS[monthNo() - 1])}${cover.art.map(strokeSVG).join('')}</svg>
      ${bar({ back: book().title, actions: controls() + iconBtn('editCover', 'pencil', 'Edit cover') })}</div>`;
  },

  // ---- Mood (MoodPageView): the days in order, not lined up with weekdays ----
  MoodPage() {
    const all = book().moods;
    return pageBar('Mood', iconBtn('editMoods', 'palette', 'Edit moods')) + `<main class="scroll body">
      <div class="moodgrid">${[...Array(daysIn(book().year, monthNo()))].map((_, i) => {
        const key = dayKey(book().year, monthNo(), i + 1), entry = book().moodDays[key];
        const mood = all.find((x) => x.id === entry?.mood);
        return btn('moodDay', `${entry?.art.length ? fittedArt(entry.art) : ''}<span>${i + 1}</span>`, {
          v: key, cls: mood ? 'logged' : '', label: `${i + 1}, ${mood ? mood.name : 'no mood logged'}`, style: mood ? `background:${mood.hex};color:${textOn(mood.hex)}` : '',
        });
      }).join('')}</div>
      <section class="card moodkey">${activeMoods(book()).map((x) => `<span>${moodDot(x.hex, 22)}${esc(x.name)}</span>`).join('')}</section></main>`;
  },

  // ---- Finances (FinancesPageView): a draft of typed amounts while editing ----
  FinancesPage() {
    const d = S.draft || financeDraft(), on = !!S.draft;
    const amount = (path, v, label) => `<input class="amount" data-bind="draft.${path}" value="${esc(v)}" placeholder="0" aria-label="${esc(label)}" inputmode="decimal" autocomplete="off" data-redraw>`;
    const shown = (v, none = '') => `<span class="amount">${parseMoney(v) === null ? none : money(parseMoney(v))}</span>`;
    const section = (title, list, columns, add, row) => `<section class="card money"><header><h3>${title}</h3>${on ? (list === 'bills' ? btn('newBill', icon('plus'), { label: add, cls: 'icon' }) : btn('addLine', icon('plus'), { v: list, label: add, cls: 'icon' })) : ''}</header>
      <div class="line head">${columns.map((c, i) => `<span class="${i ? 'amount' : ''}">${c}</span>`).join('')}${on ? '<i></i>' : ''}</div>${d[list].map((l, i) => row(l, `${list}.${i}`)).join('')}</section>`;
    const line = (l, path, what, cells) => `<div class="line">${on ? field(`draft.${path}.title`, l.title, what + ' name') : `<span>${esc(l.title)}</span>`}${cells}${on ? btn('removeLine', icon('minus', 22), { v: path, label: 'Remove ' + (l.title || 'line'), cls: 'minus' }) : ''}</div>`;
    const cost = (l, path, what) => line(l, path, what, on ? amount(`${path}.amount`, l.amount, what + ' cost') : shown(l.amount));
    const total = d.expenses.reduce((sum, l) => sum + (parseMoney(l.amount) || 0), 0);
    return pageBar('Finances', edit, 'Save finances') + `<main class="scroll body finances">
      <section class="card row"><h3>Income</h3>${on ? amount('income', d.income, 'Income').replace('class="amount"', 'class="amount boxed"') : `<b>${parseMoney(d.income) === null ? '—' : money(parseMoney(d.income))}</b>`}</section>
      ${section('Bills', 'bills', ['Item', 'Cost'], 'Add bill', (l, path) => {
        const bill = S.app.bills.find((b) => b.id === l.bill);
        return `<div>${cost(l, path, 'Bill')}${bill ? btn('editBill', 'Repeats: ' + ruleText(bill.rule), { v: bill.id, cls: 'repeats', label: `Edit ${l.title} schedule. Repeats ${ruleText(bill.rule)}` }) : ''}</div>`;
      })}
      ${section('Savings', 'savings', ['Item', 'Goal', 'Saved'], 'Add savings goal', (l, path) => {
        const goal = parseMoney(l.amount), percent = goal > 0 ? Math.round(((parseMoney(l.saved) || 0) / goal) * 100) : 0;
        return `<div>${line(l, path, 'Savings goal', on ? amount(`${path}.amount`, l.amount, 'Savings goal amount') + amount(`${path}.saved`, l.saved, 'Amount saved for ' + l.title) : shown(l.amount) + shown(l.saved, '$0'))}
          <div class="progress" role="img" aria-label="${esc(l.title)}: ${percent} percent saved"><i><i style="width:${Math.max(0, Math.min(percent, 100))}%"></i></i><b>${percent}%</b></div></div>`;
      })}
      ${section('Expenses', 'expenses', ['Item', 'Cost'], 'Add expense', (l, path) => cost(l, path, 'Expense'))}
      <section class="card row total"><b>Total for the month</b><b>${money(total)}</b></section>
      ${S.ui.moneyError && on ? `<p class="error" role="alert">${esc(S.ui.moneyError)}</p>` : ''}</main>`;
  },

  ThoughtsPage() {
    const text = month().thoughts;
    return pageBar('Thoughts', edit) + `<div class="sheetpage">${paper(S.draft
      ? writing('draft.html', S.draft.html, 'Write here…')
      : plain(text) ? `<div class="writing">${text}</div>` : empty('Nothing written yet. Tap the pencil to start.'))}</div>${S.draft ? inkBar() : ''}`;
  },

  GratitudePage() {
    const PROMPTS = ['Who made this month a little easier?', 'What small thing are you glad you noticed?', 'What went better than you expected?', 'Which ordinary moment would you like to keep?', 'What is something you have now that you once hoped for?', 'Who are you thankful to have in your life?', 'What did your body let you do this month?', 'What made you laugh lately?', 'Which place felt like home this month?', 'What are you glad is behind you?', 'What is good in your life right now?', 'What do you want to remember about this month?'];
    const lines = month().gratitude;
    return pageBar('Gratitude', edit) + `<div class="sheetpage">${paper(S.draft
      ? `<ol class="lines">${S.draft.lines.map((l, i) => `<li><span>${i + 1}.</span>${field(`draft.lines.${i}.text`, l.text, 'What are you grateful for?', 'data-line')}</li>`).join('')}</ol>`
      : lines.length ? `<ol class="lines">${lines.map((l, i) => `<li><span>${i + 1}.</span><p>${esc(l)}</p></li>`).join('')}</ol>`
        : empty(PROMPTS[(book().year * 12 + monthNo()) % 12]) + empty('Tap the pencil to start.'))}</div>`;
  },

  GoalsPage: () => goals(false),
  YearGoals: () => goals(true),

  // ---- Week and Vacation share the day rows ----
  WeekPage() {
    const start = S.draft?.start || page().start;
    return pageBar('Week of ' + longDay(start), edit) + `<main class="scroll body days">
      ${S.draft ? `<label class="card row">Week<select data-bind="draft.start" data-redraw>${weekStarts(book().year, monthNo()).map((k) => `<option value="${k}"${k === start ? ' selected' : ''}>Week of ${longDay(k)}</option>`).join('')}</select></label>` : ''}
      ${[...Array(7)].map((_, i) => {
        const key = addDays(start, i);
        const note = month().notes[key];
        return dayRow(key, note ? [note] : [], S.draft && btn('dayNote', icon('pencil', 18) + (note ? 'Edit note' : 'Write or draw'), { v: key + '|0', cls: 'dashed' }));
      }).join('')}</main>`;
  },

  VacationPage() {
    const t = S.draft || month().trip;
    const days = t.start && t.end >= t.start ? [...Array(Math.min(31, daysBetween(t.start, t.end) + 1))].map((_, i) => addDays(t.start, i)) : [];
    const short = (k) => longDay(k).replace(/^(\w{3})\w*/, '$1');
    return pageBar(month().trip.place || 'Vacation', edit) + `<main class="scroll body days">
      <section class="card">${S.draft
        ? `${field('draft.place', t.place, 'Where are you going?', 'class="big"')}
          <label class="row">From<input type="date" data-bind="draft.start" data-redraw value="${t.start}"></label><label class="row">To<input type="date" data-bind="draft.end" data-redraw min="${t.start}" value="${t.end}"></label>`
        : days.length ? `<b class="big">${esc(t.place || 'Trip')}</b><p class="muted">${short(t.start)} to ${short(t.end)}, ${parts(t.end)[0]} · ${days.length} day${days.length > 1 ? 's' : ''}</p>`
          : '<b class="big">Plan your trip</b><p class="muted">Tap the pencil to add where you’re going and when.</p>'}</section>
      <section class="paper journal">${S.draft ? writing('draft.journal', t.journal, 'Write about the trip…')
        : plain(t.journal) ? `<div class="writing">${t.journal}</div>` : empty('Your trip journal. Tap the pencil to write.')}</section>
      ${days.map((key) => {
        const entries = month().trip.entries[key] || [];
        return dayRow(key, entries, btn('tripNote', icon('pencil', 18) + (entries.length ? 'Add another entry' : 'Write or draw'), { v: `${key}|${entries.length}`, cls: 'dashed' }), true);
      }).join('')}</main>${S.draft ? inkBar() : ''}`;
  },

  // ---- Trackers: the month page ----
  MonthTrackers() {
    const t = tracker();
    if (!t) return pageBar('Trackers') + `<main class="scroll body center"><h3>No trackers yet</h3>${empty('Add one from Trackers on the notebook screen, then it shows up here.')}</main>`;
    const own = (id) => month().tracked[id] || {};
    const hexes = own(t.id).hexes || t.hexes;
    const days = own(t.id).days || {};
    return pageBar('Trackers', iconBtn('pageLook', 'palette', 'Colors and key for ' + t.name)) + `<main class="scroll body narrow">
      <div class="hscroll noswipe" data-scroll="chips">${book().trackers.map((x) => {
        const c = (own(x.id).hexes || x.hexes)[1];
        return btn('pickTracker', esc(x.name), { v: x.id, cls: 'chip', on: x.id === t.id, style: `background:${c};color:${textOn(c)}` });
      }).join('')}</div>
      ${calendar((key) => btn('monthLevel', `${parts(key)[2]}<small>${numberOn(days[key], days[key])}</small>`, {
        v: key, cls: 'day' + (key === TODAY_KEY ? ' today' : ''), label: `${longDay(key)}, ${days[key] ? 'level ' + days[key] : 'not logged'}`,
        style: days[key] ? `background:${hexes[days[key] - 1]};color:${textOn(hexes[days[key] - 1])}` : '',
      }))}
      ${levelKey(hexes, [0, 1, 2].map((i) => own(t.id).labels?.[i] || t.labels[i] || 'Level ' + (i + 1)))}</main>`;
  },

  // ---- Trackers: the year ----
  YearTrackers() {
    return bar({ back: book().title }) + `<main class="scroll body banners"><h2 class="title small">Trackers</h2>
      ${book().trackers.map((t) => {
        const n = Object.keys(t.days).length;
        return btn('openTracker', `${banner(t)}<span class="muted">${n} day${n === 1 ? '' : 's'} logged in ${book().year}</span>`, { v: t.id, cls: 'bannerrow' });
      }).join('') || empty('No trackers yet. Add one, like Water or Reading, then open it to log your days.')}
      ${btn('newTracker', 'Add a tracker', { cls: 'primary' })}</main>`;
  },
  TrackerYear() {
    const t = tracker();
    if (!t) return bar({ back: 'Trackers' }) + `<main class="body">${empty('No trackers yet.')}</main>`;
    const y = book().year;
    let cells = '<span></span>' + MONTHS.map((m) => `<b>${m.slice(0, 3)}</b>`).join('');
    for (let d = 1; d <= 31; d++) {
      cells += `<b class="n">${d}</b>`;
      for (let m = 1; m <= 12; m++) {
        const key = dayKey(y, m, d), level = t.days[key];
        cells += d > daysIn(y, m) ? '<span></span>' : btn('yearLevel', numberOn(level, level), {
          v: key, cls: key === TODAY_KEY ? 'today' : '', label: `${longDay(key)}, ${level ? 'level ' + level : 'not logged'}`,
          style: level ? `background:${t.hexes[level - 1]};color:${textOn(t.hexes[level - 1])}` : '',
        });
      }
    }
    return bar({ back: 'Trackers', actions: iconBtn('editTracker', 'pencil', 'Edit ' + t.name) }) + `<main class="scroll body banners">
      ${banner(t)}<div class="yeargrid">${cells}</div>${levelKey(t.hexes, t.labels.map((l, i) => l || 'Level ' + (i + 1)))}</main>`;
  },

  // ---- Cycle ----
  CyclePage() {
    const c = cycleSummary();
    const days = (n) => `${n} day${n === 1 ? '' : 's'}`;
    const wait = c.next ? daysBetween(TODAY_KEY, c.next) : 0;
    const when = !c.next ? 'estimate' : wait === 0 ? 'today (estimate)' : wait === 1 ? 'tomorrow (estimate)' : wait > 0 ? `in ${wait} days (estimate)` : `${days(-wait)} late (estimate)`;
    const stat = (t, v, d) => `<div><span>${t}</span><b>${v}</b><small>${d}</small></div>`;
    const expected = new Set(c.expected);
    return pageBar('Cycle') + `<main class="scroll body narrow">
      <section class="card stats">${c.periods.length
        ? stat('Next period', c.next ? longDay(c.next).replace(/^(\w{3})\w*/, '$1') : 'Needs 2 periods', when) + stat('Cycle', c.cycle ? days(c.cycle) : 'Needs 2 periods', 'average') + stat('Period', days(c.length), 'average')
        : empty('Tap a day to log your first period. Averages and an estimate for the next one appear as you log.')}</section>
      ${calendar((key) => {
        const mark = book().cycle[key], flow = FLOWS.find((f) => f[0] === mark?.flow);
        return btn('cycleDay', `${parts(key)[2]}<small>${flow ? numberOn(FLOWS.indexOf(flow) + 1) : ''}</small>`, {
          v: key, cls: 'day' + (key === TODAY_KEY ? ' today' : '') + (!flow && expected.has(key) ? ' expected' : ''),
          label: `${longDay(key)}, ${flow ? flow[1] + ' flow' : expected.has(key) ? 'expected period' : 'not logged'}${mark?.note ? ', has a note' : ''}`,
          style: flow ? `background:${flow[2]};color:${textOn(flow[2])}` : '',
        });
      })}
      <div class="key">${FLOWS.map((f, i) => `<span><i style="background:${f[2]};color:${textOn(f[2])}">${numberOn(i + 1)}</i>${f[1]}</span>`).join('')}<span><i class="expected"></i>Expected</span></div>
      ${c.periods.length ? `<section class="periods"><h3>Periods</h3>${[...c.periods].reverse().map(([a, b]) => `<div class="card row"><b>${longDay(a)}${a === b ? '' : ' to ' + longDay(b)}</b><span class="muted">${days(daysBetween(a, b) + 1)}</span></div>`).join('')}</section>` : ''}</main>`;
  },

  // ---- Birthdays ----
  BirthdaysPage() {
    const mode = S.ui.birthdays || 'all';
    const all = S.app.birthdays;
    const row = (b, end) => btn('editBirthday', `<i class="initial" style="background:${WEEKDAY_COLORS[(b.month - 1) % 7]}">${esc(b.name[0])}</i><span><b>${esc(b.name)}</b><small>${esc(b.note || detail(b))}</small></span><em>${end}</em>`, { v: b.id, cls: 'card birthday' });
    const soonest = [...all].sort((a, b) => until(a) - until(b));
    const m = S.ui.birthdayMonth || 10;
    const views = {
      all: () => `<section class="card">${btn('birthdayArt', book().birthdayArt.length ? artSVG(book().birthdayArt, ART_BANNER) : icon('pencil', 20) + 'Draw this year’s page', { cls: book().birthdayArt.length ? 'yearart' : 'dashed tall', label: book().birthdayArt.length ? 'Edit this year’s birthday drawing' : 'Draw this year’s birthday page' })}
        <div class="names">${[...all].sort((a, b) => a.month - b.month || a.day - b.day).map((b) => btn('editBirthday', `<i></i>${esc(b.name)}, ${MONTHS[b.month - 1].slice(0, 3)} ${b.day}`, { v: b.id, cls: until(b) <= 30 ? 'soon' : '' })).join('') || empty('No birthdays yet.')}</div></section>`,
      upcoming: () => (soonest.length ? btn('editBirthday', `<small>Next up</small><b class="title">${esc(soonest[0].name)}</b><span>${detail(soonest[0])}</span><strong>${countdown(until(soonest[0]))}</strong>`, { v: soonest[0].id, cls: 'nextup' }) + soonest.slice(1).map((b) => row(b, countdown(until(b)))).join('') : empty('No birthdays yet.')),
      month: () => `<div class="monthchips">${MONTHS.map((n, i) => btn('birthdayMonth', n.slice(0, 3) + `<i class="${all.some((b) => b.month === i + 1) ? 'has' : ''}"></i>`, { v: i + 1, on: m === i + 1 })).join('')}</div>
        ${all.filter((b) => b.month === m).sort((a, b) => a.day - b.day).map((b) => row(b, `${MONTHS[b.month - 1]} ${b.day}`)).join('') || empty(`No birthdays in ${MONTHS[m - 1]} yet.`)}`,
    };
    return bar({ back: book().title }) + `<main class="scroll body narrow"><h2 class="title small">Birthdays</h2>
      ${segmented('birthdayMode', [['all', 'All'], ['upcoming', 'Upcoming'], ['month', 'By month']], mode)}${views[mode]()}${btn('editBirthday', 'Add a birthday', { v: 'new', cls: 'primary' })}</main>`;
  },

  AppSettings() {
    return bar({ title: 'Settings', editing: true, save: 'Done' }).replace('data-act="saveDraft"', 'data-act="back"').replace('data-act="discard"', 'hidden data-act="back"') + `<main class="body narrow"><h4>Accessibility</h4>
      <section class="form">${toggle('numbers', 'Show numbers on colors', S.app.numbers)}</section>
      <p class="muted foot">Writes 1, 2 or 3 on each tracker color, so you can tell levels apart without relying on color.</p></main>`;
  },
};

// ---- Mood and Finances pieces ----
const moodDot = (hex, size) => `<i class="dot mood" style="background:${hex};width:${size}px;height:${size}px"></i>`;
// A drawing cropped to its strokes, like the app's thumbnails.
function fittedArt(art) {
  const xs = art.flatMap((s) => s.p.filter((_, i) => i % 2 === 0)), ys = art.flatMap((s) => s.p.filter((_, i) => i % 2));
  const m = Math.max(...art.map((s) => s.w)) / 2 + 2, x = Math.min(...xs) - m, y = Math.min(...ys) - m;
  return `<svg viewBox="${x} ${y} ${Math.max(...xs) + m - x} ${Math.max(...ys) + m - y}" aria-hidden="true">${art.map(strokeSVG).join('')}</svg>`;
}
const thisMonth = () => monthIndex(book().year, monthNo());
const linesOfKind = (kind) => month().items.filter((x) => x.kind === kind && !x.gone).map((x) => ({ id: x.id, title: x.title, amount: editable(x.cents), saved: editable(x.saved), bill: x.bill }));
function financeDraft() {
  const income = month().items.find((x) => x.kind === 'income' && !x.gone);
  return { income: income ? editable(income.cents) : '', bills: linesOfKind('bill'), savings: linesOfKind('savingsGoal'), expenses: linesOfKind('expense') };
}
// Returns an error to show, or nothing once saved.
function saveFinances(d) {
  const m = month(), next = [];
  const wrong = (name) => `Check the amount for ${name || 'a line'}. Use numbers like 44.38.`;
  if (d.income.trim()) {
    const cents = parseMoney(d.income);
    if (cents === null) return wrong('income');
    next.push({ ...(m.items.find((x) => x.kind === 'income') || newItem('income', 'Income')), cents });
  }
  for (const [kind, lines] of [['bill', d.bills], ['savingsGoal', d.savings], ['expense', d.expenses]]) {
    for (const l of lines) {
      const title = l.title.trim();
      if (!title && !l.amount.trim()) continue;
      const cents = parseMoney(l.amount), saved = kind === 'savingsGoal' && l.saved.trim() ? parseMoney(l.saved) : 0;
      if (cents === null || saved === null) return wrong(title);
      const old = m.items.find((x) => x.id === l.id);
      // A hand edit keeps this month's line out of later changes to the bill.
      const edited = old?.edited || !!(old?.bill && (old.title !== title || old.cents !== cents));
      next.push({ ...(old || newItem(kind)), title, cents, saved, edited });
    }
  }
  // A removed bill line is remembered, so it isn't added again.
  m.items = [...next, ...m.items.filter((x) => x.bill && !next.some((n) => n.id === x.id)).map((x) => ({ ...x, gone: true }))];
}

// ---- Pieces used by more than one page ----
const toggle = (act, label, on, v = '') => `<label class="row toggle">${esc(label)}<input type="checkbox" role="switch" data-act="${act}" data-v="${esc(v)}"${on ? ' checked' : ''}></label>`;
const levelKey = (hexes, labels) => `<div class="key">${hexes.map((h, i) => `<span><i style="background:${h};color:${textOn(h)}">${numberOn(i + 1)}</i>${esc(labels[i])}</span>`).join('')}</div>`;
function calendar(cell) {
  const y = book().year, m = monthNo();
  return `<div class="calendar">${[...'SMTWTFS'].map((d) => `<b>${d}</b>`).join('')}${'<span></span>'.repeat(weekday(dayKey(y, m, 1)))}${[...Array(daysIn(y, m))].map((_, i) => cell(dayKey(y, m, i + 1))).join('')}</div>`;
}
function goals(isYear) {
  const list = isYear ? book().yearGoals : month().goals;
  const box = (act, i, g) => btn(act, g.done ? icon('check', 18) : '', { v: i, cls: 'box', on: g.done, label: g.text || 'Done' });
  const head = isYear ? bar({ back: book().title, title: 'Year goals', actions: edit, editing: !!S.draft, save: 'Save goals' }) : pageBar('Goals', edit);
  return head + `<div class="sheetpage">${paper(S.draft
    ? `<ul class="lines">${S.draft.lines.map((g, i) => `<li>${box('draftTick', i, g)}${field(`draft.lines.${i}.text`, g.text, isYear ? 'A goal for this year' : 'A goal for this month', 'data-line')}</li>`).join('')}</ul>`
    : list.length ? `<p class="muted">${list.filter((g) => g.done).length} of ${list.length} done</p><ul class="lines">${list.map((g, i) => `<li>${box('tick', i, g)}<p class="${g.done ? 'done' : ''}">${esc(g.text)}</p></li>`).join('')}</ul>`
      : empty(isYear ? 'No goals for the year yet. Tap the pencil to add one.' : 'No goals yet. Tap the pencil to add one.'))}</div>`;
}
function dayRow(key, notes, prompt, trip) {
  const events = eventsOn(key), done = month().done;
  const index = (weekday(key) + 6) % 7;
  const note = (n, i) => {
    const html = `${n.html !== undefined ? n.html : esc(n.text)}${n.art.length ? artSVG(n.art, NOTE_ART, 'thumb') : ''}`;
    return trip ? btn('tripNote', html, { v: `${key}|${i}`, cls: 'note' }) : `<div class="note">${html}</div>`;
  };
  return `<section class="dayrow"><div style="background:${WEEKDAY_COLORS[index]}"><b>${['Mon', 'Tue', 'Wed', 'Thu', 'Fri', 'Sat', 'Sun'][index]}</b>${parts(key)[2]}</div><div>
    ${events.map((e) => btn('event', `<i>${done[e.id] ? icon('check', 16) : ''}</i><span>${esc(e.title)}<small>${e.time}</small></span>`, { v: e.id, cls: 'event', on: done[e.id] })).join('')}
    ${notes.map(note).join('')}${prompt || (events.length || notes.length ? '' : '<p class="muted">Nothing scheduled</p>')}</div></section>`;
}
const NOTE_ART = [320, 220];
const FLOWS = [['spotting', 'Spotting', '#F6D3CE'], ['light', 'Light', '#EDA59D'], ['medium', 'Medium', '#D4655F'], ['heavy', 'Heavy', '#8E3040']];

/** Periods are runs of marked days, one skipped day allowed. Averages and the estimate are never stored. */
function cycleSummary() {
  const periods = [];
  for (const key of Object.keys(book().cycle).filter((k) => book().cycle[k].flow).sort()) {
    const last = periods[periods.length - 1];
    if (last && daysBetween(last[1], key) <= 2) last[1] = key; else periods.push([key, key]);
  }
  const average = (list) => (list.length ? Math.round(list.reduce((a, b) => a + b, 0) / list.length) : 0);
  const cycle = average(periods.slice(1).map((p, i) => daysBetween(periods[i][0], p[0])));
  const length = average(periods.map(([a, b]) => daysBetween(a, b) + 1));
  const next = cycle ? addDays(periods[periods.length - 1][0], cycle) : null;
  return { periods, cycle, length, next, expected: next ? [...Array(length)].map((_, i) => addDays(next, i)) : [] };
}

const nextDate = (b) => { const y = parts(TODAY_KEY)[0], k = dayKey(y, b.month, b.day); return k >= TODAY_KEY ? k : dayKey(y + 1, b.month, b.day); };
const until = (b) => daysBetween(TODAY_KEY, nextDate(b));
const countdown = (n) => (n === 0 ? 'Today' : n === 1 ? 'Tomorrow' : `In ${n} days`);
const detail = (b) => `${MONTHS[b.month - 1]} ${b.day}` + (b.year ? `, turning ${parts(nextDate(b))[0] - b.year}` : '');
