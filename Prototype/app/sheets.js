// Everything that opens over a page. Each edits a draft in S.sheet: ✓ saves it, ✕ drops it.
const colorRow = (act, v, name, hexes, on) => btn(act, `${hexes.map((h) => swatchDot(h)).join('')}<span>${esc(name)}</span>${on ? icon('check', 20) : ''}`, { v, cls: 'row colorrow', on });
const keyFields = (hexes, labels, hints) => labels.map((l, i) => `<label class="row"><i class="level" style="background:${hexes[i]}"></i>${field(`sheet.labels.${i}`, l, hints[i])}</label>`).join('');
const switchable = Object.keys(KINDS).filter((k) => k !== 'week');

const SHEETS_IN = {
  monthSettings: {
    title: () => MONTHS[monthNo() - 1] + ' settings',
    body: (d) => (d.ordering
      ? `<section class="form order noswipe">${d.pages.map((p) => `<div class="row" data-order="${p.id}">${esc(pageTitle(p))}<button aria-label="Move ${esc(pageTitle(p))}. Use the arrow keys." data-handle>${icon('drag', 22)}</button></div>`).join('')}</section>${btn('orderDone', 'Back to settings', { cls: 'secondary' })}`
      : `<h4>Color</h4><section class="form">${btn('monthColor', `<span>Month color</span><i class="well" style="--c:${d.color || MONTH_COLORS[monthNo() - 1]}"></i>`, { cls: 'row' })}
          ${d.color ? btn('defaultColor', 'Use default color', { cls: 'row link' }) : ''}</section>
        <section class="form">${btn('orderPages', `<span>Page order</span>${icon('chevron', 18)}`, { cls: 'row' })}</section><p class="muted foot">Drag pages to change the order they flip in.</p>
        <h4>Pages</h4><section class="form">${switchable.map((k) => toggle('togglePage', KINDS[k], d.pages.some((p) => p.id === k), k)).join('')}</section>
        <p class="muted foot">Turning a page off hides it. What you logged on it is kept and comes back if you turn it on again. Week pages are added from the plus button.</p>`),
    save(d) {
      month().pages = d.pages;
      if (d.color) book().monthColors[monthNo()] = d.color; else delete book().monthColors[monthNo()];
    },
  },
  addPage: {
    menu: true,
    body(d) {
      if (d.page) return `<b>Where should it go?</b>${btn('placePage', 'At the start', { v: 0 })}${month().pages.map((p, i) => btn('placePage', 'After ' + pageTitle(p), { v: i + 1 })).join('')}${btn('discardSheet', 'Cancel', { cls: 'cancel' })}`;
      const has = (id) => month().pages.some((p) => p.id === id);
      const list = [...weekStarts(book().year, monthNo()).map(weekPage), ...OPTIONAL.map((kind) => ({ id: kind, kind }))].filter((p) => !has(p.id));
      return `<b>Add page</b>${list.map((p) => btn('choosePage', pageTitle(p), { v: JSON.stringify(p) })).join('')}${btn('discardSheet', 'Cancel', { cls: 'cancel' })}`;
    },
  },
  cover: {
    title: () => 'Edit cover', full: true,
    body(d) {
      const c = d.cover, name = MONTHS[monthNo() - 1], drawn = c.lettering === 'drawn';
      return `${segmented('coverTab', [['draw', 'Draw'], ['details', 'Details']], d.tab)}
        <div class="covercanvas ${d.tab}" style="background:${c.paper || book().paper}">${pad('sheet.cover.art', c.art, COVER, coverPrint(c, name, c.guide))}</div>
        ${d.tab === 'draw' ? toolPicker() : `<div class="swatches">${[['Cream', '#FFFCF4'], ['Mint', '#DCEFEA'], ['Peach', '#F9D9C4'], ['Butter', '#FBE7B5'], ['Sky', '#D6E6F5'], ['Lilac', '#E4DBF3']].map(([n, h]) => btn('coverPaper', '', { v: h, label: n + ' paper', on: (c.paper || book().paper) === h, style: `background:${h}` })).join('')}</div>
          ${segmented('coverTitle', [['typed', 'Type it'], ['drawn', 'Draw it']], drawn ? 'drawn' : 'typed')}
          ${drawn ? btn('coverTab', icon('pencil', 20) + 'Draw your title', { v: 'draw', cls: 'secondary' }) : field('sheet.cover.title', c.title, name, 'maxlength="24" data-redraw') + segmented('lettering', [['script', 'Script'], ['handwritten', 'Handwritten'], ['print', 'Print']], c.lettering)}
          <div class="swatches">${Object.entries(GUIDES).map(([g, [label]]) => btn('coverGuide', `<svg viewBox="0 0 160 110" aria-hidden="true">${guidePaths(g)}</svg>`, { v: g, label, on: c.guide === g })).join('')}</div>
          <p class="muted center">Trace guide: ${GUIDES[c.guide][0]}. It never prints.</p>${btn('clearCover', icon('trash', 20) + 'Clear drawing', { cls: 'danger' })}`}`;
    },
    save: (d) => { month().cover = d.cover; },
  },
  moodDay: { // MoodDayEditor
    title: (d) => { const [y, m, n] = parts(d.key); return new Date(Date.UTC(y, m - 1, n)).toLocaleDateString('en-US', { weekday: 'long', month: 'long', day: 'numeric', timeZone: 'UTC' }); },
    full: true,
    can: (d) => d.existing || d.mood || d.art.length,
    body: (d) => `<div class="hscroll noswipe moodpick" data-scroll="moods">${activeMoods(book()).map((x) => btn('pickMood', moodDot(x.hex, 44) + esc(x.name), { v: x.id, on: d.mood === x.id })).join('')}</div>
      <div class="drawing square">${pad('sheet.art', d.art, MOOD_ART)}</div>${toolPicker()}
      ${field('sheet.note', d.note, 'Add a note')}`,
    save: ({ key, mood, note, art }) => { book().moodDays[key] = { mood, note, art }; },
  },
  moods: { // Edit moods. From the design: the app doesn't have this sheet yet.
    title: () => 'Edit moods',
    can: (d) => d.moods.every((x) => x.name.trim()),
    body: (d) => `<section class="form">${d.moods.map((x, i) => `<div class="row">${btn('moodColor', '', { v: i, cls: 'dot mood pickdot', label: `Change ${x.name || 'mood'} color`, style: `background:${x.hex}` })}${field(`sheet.moods.${i}.name`, x.name, 'Mood name', 'maxlength="20" data-redraw')}${btn('removeMood', icon('minus', 22), { v: i, cls: 'minus', label: 'Remove ' + (x.name || 'mood'), off: d.moods.length <= 2 })}</div>`).join('')}
        ${d.moods.length < 8 ? btn('addMood', 'Add a mood', { cls: 'row link' }) : ''}</section>
      <p class="muted foot">2 to 8 moods. A new color also repaints shapes you already colored in.</p>`,
    save(d) {
      const b = book();
      for (const x of d.moods) {
        const old = b.moods.find((o) => o.id === x.id);
        if (!old || old.hex === x.hex) continue;
        // MoodRecolor: strokes in the old color, on days logged with this mood.
        for (const day of Object.values(b.moodDays)) if (day.mood === x.id) for (const s of day.art) if (s.c.toUpperCase() === old.hex.toUpperCase()) s.c = x.hex;
      }
      b.moods = [...d.moods.map((x) => ({ ...x, name: x.name.trim() })), ...b.moods.filter((o) => !d.moods.some((x) => x.id === o.id)).map((o) => ({ ...o, gone: true }))];
    },
  },
  bill: { // BillEditorSheet, then BillScopeSheet
    title: (d) => (d.id ? 'Edit bill' : 'New bill'),
    can: (d) => d.title.trim() && parseMoney(d.cost) !== null && (d.type !== 'specific' || d.months.length),
    body(d) {
      const name = MONTHS[monthNo() - 1], bill = billOf(d), next = nextDue(ruleOf(d), billStart(d), ruleChanged(d) ? null : bill?.end, thisMonth());
      const option = (type, title, detail) => choice('billType', type, title, detail, d.type === type);
      return `<section class="card fields"><label>Name${field('sheet.title', d.title, 'Rent', 'data-redraw')}</label><label>Cost${field('sheet.cost', d.cost, '0.00', 'inputmode="decimal" data-redraw')}</label></section>
        <section class="card choices"><h3>Repeats</h3>${option('oneTime', 'One time', `Only in ${name}. It won’t carry into other months.`)}${option('monthly', 'Every month', 'Rent, phone, subscriptions.')}${option('everyFew', 'Every few months', 'Pick how many months between bills.')}
          ${d.type === 'everyFew' ? `<div class="stepper">${btn('billEvery', icon('less', 20), { v: -1, label: 'Fewer months between bills' })}<b>${d.n === 12 ? 'Every 12 months (yearly)' : `Every ${d.n} months`}</b>${btn('billEvery', icon('plus', 20), { v: 1, label: 'More months between bills' })}</div>` : ''}
          ${option('specific', 'Specific months', 'Pick the months it is due. Yearly bills are every 12 months.')}
          ${d.type === 'specific' ? `<div class="duemonths" role="group" aria-label="Months this bill is due">${MONTHS.map((m, i) => btn('billMonth', m.slice(0, 3), { v: i + 1, label: m, on: d.months.includes(i + 1) })).join('')}</div>` : ''}</section>
        <b>Next due: ${next === null ? 'not again' : indexName(next, thisMonth())}</b>
        <p class="muted small">${d.type === 'oneTime' ? `A one-time bill stays in ${name} only. It isn’t copied into other months.` : 'Bills are set up once and carry into every notebook, including next year.'}</p>
        ${bill && bill.end == null && d.type !== 'oneTime' ? btn('stopBill', `Stop this bill after ${name}`, { cls: 'danger' }) : ''}`;
    },
    over(d) {
      if (!d.asking) return '';
      const name = MONTHS[monthNo() - 1], old = billDraft(billOf(d));
      const changed = [d.title.trim() !== old.title && 'the name', parseMoney(d.cost) !== billOf(d).cents && 'the cost', ruleChanged(d) && 'when this bill repeats'].filter(Boolean);
      return `<div class="scrim"></div><div class="sheet scope" role="dialog" aria-modal="true" aria-label="Apply this change to…"><div class="scroll sheetbody" data-scroll="scope">
        <h3>Apply this change to…</h3><p class="muted">You changed ${new Intl.ListFormat('en').format(changed)}.</p>
        ${choice('billScope', '', 'This month and later', `${name} and every month after. Earlier months stay as they are.`, !d.all)}${choice('billScope', 'all', 'All months', 'Every month this bill appears in, past and future.', d.all)}
        <p class="muted small">Months you edited by hand keep your edits. Changing when a bill repeats never rewrites past months.</p>
        <div class="row">${btn('scopeCancel', 'Cancel', { cls: 'secondary' })}${btn('scopeApply', 'Apply', { cls: 'primary' })}</div></div></div>`;
    },
    save(d) {
      const bill = billOf(d);
      if (!bill) {
        S.app.bills.push({ id: 'bill' + Date.now(), title: d.title.trim(), cents: parseMoney(d.cost), rule: ruleOf(d), start: thisMonth(), end: null });
        return billsChanged();
      }
      const changes = {};
      if (d.title.trim() !== bill.title) changes.title = d.title.trim();
      if (parseMoney(d.cost) !== bill.cents) changes.cents = parseMoney(d.cost);
      if (ruleChanged(d)) Object.assign(changes, { rule: ruleOf(d), start: billStart(d) });
      if (!Object.keys(changes).length) return;
      if (!d.asking) { S.sheet.asking = true; S.focus = '.scope [data-act=billScope]'; return 'stay'; }
      changeBill(S.app, bill, changes, thisMonth(), d.all);
      billsChanged();
    },
  },
  dayNote: { // a Week page's day: typed or drawn, one note a day
    title: (d) => longDay(d.key), full: true,
    body: (d) => `${segmented('noteTab', [['write', 'Write'], ['draw', 'Draw']], d.tab)}${d.tab === 'write'
      ? `<textarea data-bind="sheet.text" placeholder="Write here…" aria-label="Note">${esc(d.text)}</textarea>`
      : `<div class="drawing">${pad('sheet.art', d.art, NOTE_ART)}</div>${toolPicker()}`}`,
    save(d) {
      if (d.text.trim() || d.art.length) month().notes[d.key] = { text: d.text.trim(), art: d.art };
      else delete month().notes[d.key];
    },
  },
  tripNote: { // a Vacation day: any number of entries, in pen colors, drawing on request
    title: (d) => longDay(d.key), full: true,
    body: (d) => `<section class="paper journal">${writing('sheet.html', d.html, 'Write about the day…')}</section>${inkBar()}
      ${d.drawing ? `<div class="drawing">${pad('sheet.art', d.art, NOTE_ART)}</div>${toolPicker()}` : btn('addDrawing', icon('pencil', 20) + 'Add a drawing', { cls: 'secondary' })}`,
    save(d) {
      const list = (month().trip.entries[d.key] ||= []);
      if (plain(d.html) || d.art.length) list[d.index] = { html: d.html, art: d.art };
      else list.splice(d.index, 1);
    },
  },
  tracker: {
    title: (d) => (d.id ? 'Edit tracker' : 'New tracker'),
    can: (d) => d.name.trim(),
    body: (d) => (d.drawing
      ? `<p class="muted center">Draw the whole banner, title included.</p><div class="drawing wide">${pad('sheet.art', d.art, ART_BANNER)}</div>${toolPicker()}${btn('bannerDone', 'Use this drawing', { cls: 'primary', off: !d.art.length })}`
      : `<section class="form">${field('sheet.name', d.name, 'Name, like Water or Reading', 'class="row" data-redraw')}</section>
        <h4>Colors</h4><section class="form">${PALETTES.map(([n, ...h]) => colorRow('palette', n, n, h, h[1] === d.hexes[1])).join('')}</section>
        <h4>Banner</h4><section class="form"><div class="hscroll noswipe" data-scroll="banners">${BANNERS.map(([s, label]) => btn('bannerStyle', banner({ ...d, id: d.id || 'new', name: d.name.trim() || 'Name', style: s }, true), { v: s, label: label + ' banner', cls: 'bannerchoice', on: d.style === s })).join('')}
          ${btn('drawBanner', d.style === 'drawn' ? banner(d) : icon('pencil', 20) + 'Draw your own', { cls: 'bannerchoice own', label: d.style === 'drawn' ? 'Edit your drawing' : 'Draw your own', on: d.style === 'drawn' })}</div></section>
        <h4>Key</h4><section class="form">${keyFields(d.hexes, d.labels, ['Level 1', 'Level 2', 'Level 3'])}</section>
        ${d.id ? btn('deleteTracker', d.confirm ? 'Tap again to delete it and everything logged on it' : 'Delete tracker', { cls: 'danger' }) : ''}`),
    save(d) {
      const { confirm, drawing, ...t } = d;
      const i = book().trackers.findIndex((x) => x.id === t.id);
      if (i >= 0) book().trackers[i] = t; else book().trackers.push({ ...t, id: 't' + Date.now() });
    },
  },
  pageLook: { // this month page's own colors and key
    title: () => tracker().name,
    body(d) {
      const t = tracker();
      return `<h4>Colors</h4><section class="form">${colorRow('lookPalette', '', 'Same as ' + t.name, t.hexes, !d.hexes)}${PALETTES.map(([n, ...h]) => colorRow('lookPalette', n, n, h, d.hexes?.[1] === h[1])).join('')}</section>
        <p class="muted foot">Only for this page. ${esc(t.name)} keeps its own colors everywhere else.</p>
        <h4>Key</h4><section class="form">${keyFields(d.hexes || t.hexes, d.labels, t.labels.map((l, i) => l || 'Level ' + (i + 1)))}</section><p class="muted foot">Leave one blank to use ${esc(t.name)}’s own wording.</p>`;
    },
    save(d) { month().tracked[tracker().id] = { ...month().tracked[tracker().id], hexes: d.hexes, labels: d.labels.map((l) => l.trim()) }; },
  },
  cycleDay: {
    title: (d) => longDay(d.key),
    body: (d) => `<h4>Flow</h4><section class="form">${[[null, 'Not logged', '#FFFCF4'], ...FLOWS].map(([f, name, h], i) => btn('flow', `<i class="level" style="background:${h};color:${textOn(h)}">${i ? numberOn(i) : ''}</i><span>${name}</span>${d.flow === f ? icon('check', 20) : ''}`, { v: f || '', cls: 'row', on: d.flow === f })).join('')}</section>
      <h4>Note</h4><section class="form"><textarea data-bind="sheet.note" placeholder="How are you feeling?" aria-label="Note" rows="3">${esc(d.note)}</textarea></section>`,
    save(d) {
      if (d.flow || d.note.trim()) book().cycle[d.key] = { flow: d.flow, note: d.note.trim() };
      else delete book().cycle[d.key];
    },
  },
  birthday: {
    title: (d) => (d.id === undefined ? 'New birthday' : 'Edit birthday'),
    can: (d) => d.name.trim(),
    body: (d) => `<section class="form">${field('sheet.name', d.name, 'Name', 'class="row" data-redraw')}
        <label class="row">Month<select data-bind="sheet.month" data-number data-redraw>${MONTHS.map((m, i) => `<option value="${i + 1}"${d.month === i + 1 ? ' selected' : ''}>${m}</option>`).join('')}</select></label>
        <label class="row">Day<select data-bind="sheet.day" data-number>${[...Array(daysIn(2024, d.month))].map((_, i) => `<option${Math.min(d.day, daysIn(2024, d.month)) === i + 1 ? ' selected' : ''}>${i + 1}</option>`).join('')}</select></label>
        ${field('sheet.year', d.year || '', 'Birth year (optional)', 'class="row" inputmode="numeric" maxlength="4"')}${field('sheet.note', d.note, 'Gift idea or note', 'class="row"')}</section>
      ${d.id === undefined ? '' : btn('deleteBirthday', 'Delete birthday', { cls: 'danger' })}`,
    save(d) {
      const year = +d.year;
      const b = { ...d, name: d.name.trim(), day: Math.min(d.day, daysIn(2024, d.month)), year: year >= 1900 && year <= 2026 ? year : null };
      const i = S.app.birthdays.findIndex((x) => x.id === d.id);
      if (i >= 0) S.app.birthdays[i] = b; else S.app.birthdays.push({ ...b, id: Date.now() });
    },
  },
  birthdayArt: {
    title: () => `Birthdays ${book().year}`, full: true,
    body: (d) => `<div class="drawing wide">${pad('sheet.art', d.art, ART_BANNER)}</div>${toolPicker()}<p class="muted center">Each notebook has its own drawing, so every year can look different.</p>`,
    save: (d) => { book().birthdayArt = d.art; },
  },
};
const MOOD_ART = [320, 300];
const choice = (act, v, title, detail, on) => btn(act, `<i></i><span><b>${title}</b><small>${detail}</small></span>`, { v, cls: 'choice', on });
const billOf = (d) => S.app.bills.find((b) => b.id === d.id);
const billDraft = (bill) => ({ id: bill?.id, title: bill?.title || '', cost: bill ? editable(bill.cents) : '', type: bill?.rule.type || 'monthly', n: bill?.rule.n || 2, months: bill?.rule.months || [monthNo()], all: false });
const ruleOf = (d) => ({ type: d.type, ...(d.type === 'everyFew' && { n: d.n }), ...(d.type === 'specific' && { months: [...d.months].sort((a, b) => a - b) }) });
const ruleChanged = (d) => !!billOf(d) && JSON.stringify(ruleOf(d)) !== JSON.stringify(ruleOf(billDraft(billOf(d))));
// A changed schedule counts from this month; otherwise a bill keeps its own start.
function billStart(d) {
  const bill = billOf(d), now = thisMonth();
  if (!bill) return now;
  return ruleChanged(d) && (now > bill.start || d.type === 'oneTime') ? now : bill.start;
}
// Bill sheets save right away; the rest of a page being edited stays a draft.
function billsChanged() {
  addDueBills(S.app, book(), monthNo());
  if (S.draft) S.draft.bills = linesOfKind('bill');
}
const openSheet = (name, draft = {}) => { S.undo = []; S.sheet = { sheet: name, ...clone(draft) }; };
const closeSheet = () => { S.sheet = null; };
const canSave = () => { const { can } = SHEETS_IN[S.sheet.sheet]; return !can || can(S.sheet); };
function sheetView() {
  const kind = SHEETS_IN[S.sheet.sheet];
  if (kind.menu) return `<div class="scrim" data-act="discardSheet"></div><div class="menu scroll" data-scroll="sheet" role="dialog" aria-modal="true" aria-label="Add page">${kind.body(S.sheet)}</div>`;
  return `<div class="scrim"></div><div class="sheet${kind.full ? ' full' : ''}" role="dialog" aria-modal="true" aria-label="${esc(kind.title(S.sheet))}">
    <header>${iconBtn('discardSheet', 'close', 'Discard changes')}<b>${esc(kind.title(S.sheet))}</b>${btn('saveSheet', icon('check'), { cls: 'icon done', label: 'Save', off: !canSave() })}</header>
    <div class="scroll sheetbody" data-scroll="sheet">${kind.body(S.sheet)}</div></div>${kind.over?.(S.sheet) || ''}`;
}

// ---- What every button does. The screen redraws after each one unless it returns 'keep'. ----
const swapInk = (hexValue) => { S.ui.ink = hexValue; document.querySelectorAll('.inks button').forEach((b) => b.setAttribute('aria-pressed', b.dataset.v === hexValue)); applyInk(); return 'keep'; };
const linesOf = (list) => [...list.map((l) => (typeof l === 'string' ? { text: l } : { ...l })), { text: '', done: false }];
const isGoals = () => /^(GoalsPage|YearGoals)/.test(S.route);
const screen = () => S.route.split('#')[0].replace(/Pad$/, '');

const ACTS = {
  back() { send({ type: 'back' }); return 'keep'; },
  go(v) { send({ type: 'go', to: v }); return 'keep'; },
  openMonth(v) { send({ type: 'go', to: `${pageScreen('cover')}#${v}` }); return 'keep'; },
  openTracker(v) { S.app.tracker = v; save(); send({ type: 'go', to: 'TrackerYear' }); return 'keep'; },

  edit() {
    const m = monthNo() && month();
    S.draft = {
      ThoughtsPage: () => ({ html: m.thoughts }), GratitudePage: () => ({ lines: linesOf(m.gratitude) }),
      GoalsPage: () => ({ lines: linesOf(m.goals) }), YearGoals: () => ({ lines: linesOf(book().yearGoals) }),
      WeekPage: () => ({ start: page().start }), VacationPage: () => ({ ...clone(m.trip), start: m.trip.start || TODAY_KEY, end: m.trip.end || TODAY_KEY }),
      FinancesPage: financeDraft,
    }[screen()]();
    S.focus = S.draft.lines ? `[data-bind="draft.lines.${S.draft.lines.length - 1}.text"]` : S.draft.html !== undefined ? '[data-rich]' : null;
  },
  discard() { S.draft = null; S.ui.moneyError = null; },
  saveDraft() {
    if (screen() === 'FinancesPage') {
      S.ui.moneyError = saveFinances(S.draft);
      if (S.ui.moneyError) S.focus = '.error';
      else { S.draft = null; save(); }
      return;
    }
    const d = S.draft, m = monthNo() && month();
    const lines = d.lines?.filter((l) => l.text.trim()).map((l) => ({ text: l.text.trim(), done: !!l.done }));
    S.draft = null;
    ({
      ThoughtsPage() { m.thoughts = plain(d.html) ? d.html : ''; },
      GratitudePage() { m.gratitude = lines.map((l) => l.text); },
      GoalsPage() { m.goals = lines; }, YearGoals() { book().yearGoals = lines; },
      WeekPage() {
        // One page per week: moving onto a week that already has a page changes nothing.
        const next = weekPage(d.start);
        if (m.pages.some((p) => p.id === next.id)) return;
        m.pages[m.pages.findIndex((p) => p.id === pageID())] = next;
        const old = S.route;
        S.route = old.replace(/\/.*/, '/' + next.id);
        send({ type: 'rename', from: old, to: S.route });
      },
      VacationPage() { Object.assign(m.trip, { place: d.place.trim(), start: d.start, end: d.end < d.start ? d.start : d.end, journal: plain(d.journal) ? d.journal : '' }); },
    })[screen()]();
    save();
  },
  tick(i) { const list = screen() === 'YearGoals' ? book().yearGoals : month().goals; list[i].done = !list[i].done; save(); },
  draftTick(i) { S.draft.lines[i].done = !S.draft.lines[i].done; },
  ink: swapInk,
  event(id) { month().done[id] = !month().done[id]; save(); },
  numbers() { S.app.numbers = !S.app.numbers; save(); },

  discardSheet: closeSheet,
  saveSheet() { if (!canSave()) return 'keep'; if (SHEETS_IN[S.sheet.sheet].save((({ sheet, ...d }) => d)(S.sheet)) === 'stay') return; closeSheet(); save(); },

  monthSettings() { openSheet('monthSettings', { color: book().monthColors[monthNo()] || null, pages: month().pages }); },
  monthColor(_, el) {
    protoPicker({ title: 'Month color', hex: S.sheet.color || MONTH_COLORS[monthNo() - 1], onPick: (c) => { S.sheet.color = c; render(); }, onClose: () => document.querySelector('[data-act=monthColor]')?.focus() });
    return 'keep';
  },
  defaultColor() { S.sheet.color = null; },
  orderPages() { S.sheet.ordering = true; }, orderDone() { S.sheet.ordering = false; },
  togglePage(id) {
    const { pages } = S.sheet, i = pages.findIndex((p) => p.id === id);
    if (i >= 0) pages.splice(i, 1); else pages.push({ id, kind: id });
  },
  addPage() { openSheet('addPage'); },
  choosePage(v) { S.sheet.page = JSON.parse(v); },
  placePage(i) {
    const added = S.sheet.page;
    month().pages.splice(+i, 0, added);
    closeSheet(); save();
    send({ type: 'go', to: `#${monthNo()}/${added.id}` });
  },
  editCover() { openSheet('cover', { tab: 'draw', cover: month().cover }); },
  coverTab(v) { S.sheet.tab = v; },
  coverPaper(v) { S.sheet.cover.paper = v; },
  coverTitle(v) { S.sheet.cover.lettering = v === 'drawn' ? 'drawn' : 'script'; },
  lettering(v) { S.sheet.cover.lettering = v; },
  coverGuide(v) { S.sheet.cover.guide = v; },
  clearCover() { S.sheet.cover.art = []; },

  moodDay(key) { const e = book().moodDays[key]; openSheet('moodDay', { key, existing: !!e, mood: e?.mood || null, note: e?.note || '', art: e?.art || [] }); },
  pickMood(v) { S.sheet.mood = S.sheet.mood === v ? null : v; },
  editMoods() { openSheet('moods', { moods: activeMoods(book()) }); },
  moodColor(i) {
    const x = S.sheet.moods[i];
    protoPicker({ title: `${x.name || 'Mood'} color`, hex: x.hex, onPick: (c) => { x.hex = c; render(); }, onClose: () => document.querySelector(`[data-act=moodColor][data-v="${i}"]`)?.focus() });
    return 'keep';
  },
  addMood() {
    const { moods } = S.sheet, free = ['#F58A3C', '#1F5F58', '#C46F9A', ...DEFAULT_MOODS.map((m) => m[2])].find((h) => !moods.some((x) => x.hex === h));
    moods.push({ id: 'mood' + Date.now(), name: '', hex: free || '#F58A3C' });
    S.focus = `[data-bind="sheet.moods.${moods.length - 1}.name"]`;
  },
  removeMood(i) { S.sheet.moods.splice(+i, 1); },

  addLine(list) { S.draft[list].push({ title: '', amount: '', saved: '' }); S.focus = `[data-bind="draft.${list}.${S.draft[list].length - 1}.title"]`; },
  removeLine(v) { const [list, i] = v.split('.'); S.draft[list].splice(+i, 1); },
  newBill() { openSheet('bill', billDraft()); S.focus = '[data-bind="sheet.title"]'; },
  editBill(id) { openSheet('bill', billDraft(S.app.bills.find((b) => b.id === id))); },
  billType(v) { S.sheet.type = v; },
  billEvery(v) { S.sheet.n = Math.max(2, Math.min(24, S.sheet.n + +v)); },
  billMonth(v) { const { months } = S.sheet, i = months.indexOf(+v); if (i >= 0) months.splice(i, 1); else months.push(+v); },
  billScope(v) { S.sheet.all = v === 'all'; },
  scopeCancel() { S.sheet.asking = false; },
  scopeApply() { return ACTS.saveSheet(); },
  stopBill() { stopBill(S.app, billOf(S.sheet), thisMonth()); billsChanged(); closeSheet(); save(); },

  dayNote(v) { const key = v.split('|')[0], n = month().notes[key]; openSheet('dayNote', { key, tab: n?.art.length && !n.text ? 'draw' : 'write', text: n?.text || '', art: n?.art || [] }); },
  noteTab(v) { S.sheet.tab = v; },
  tripNote(v) { const [key, i] = v.split('|'), n = month().trip.entries[key]?.[i]; openSheet('tripNote', { key, index: +i, html: n?.html || '', art: n?.art || [], drawing: !!n?.art.length }); S.focus = '.sheet [data-rich]'; },
  addDrawing() { S.sheet.drawing = true; },

  tool(v) { S.tool.kind = v; }, toolColor(v) { S.tool.color = v; if (S.tool.kind === 'eraser') S.tool.kind = 'pen'; },
  toolCustom() { protoPicker({ title: 'Colors', hex: S.tool.color, onPick: (c) => { ACTS.toolColor(c); render(); }, onClose: () => document.querySelector('[data-act=toolCustom]')?.focus() }); return 'keep'; },
  undo() { const last = S.undo.pop(); if (last) last[0].splice(0, Infinity, ...last[1]); },

  pickTracker(v) { S.app.tracker = v; save(); },
  monthLevel(key) { const t = (month().tracked[tracker().id] ||= {}); setLevel((t.days ||= {}), key); },
  yearLevel(key) { setLevel(tracker().days, key); },
  pageLook() { const own = month().tracked[tracker().id]; openSheet('pageLook', { hexes: own?.hexes || null, labels: own?.labels || ['', '', ''] }); },
  lookPalette(v) { S.sheet.hexes = v ? PALETTES.find((p) => p[0] === v).slice(1) : null; },
  newTracker() { openSheet('tracker', { name: '', hexes: PALETTES[0].slice(1), labels: ['', '', ''], style: 'swallowtail', art: [], days: {} }); S.focus = '[data-bind="sheet.name"]'; },
  editTracker() { openSheet('tracker', tracker()); },
  palette(v) { S.sheet.hexes = PALETTES.find((p) => p[0] === v).slice(1); },
  bannerStyle(v) { S.sheet.style = v; },
  drawBanner() { S.sheet.drawing = true; },
  bannerDone() { S.sheet.drawing = false; S.sheet.style = 'drawn'; },
  deleteTracker() {
    if (!S.sheet.confirm) { S.sheet.confirm = true; return; }
    book().trackers = book().trackers.filter((t) => t.id !== S.sheet.id);
    closeSheet(); save(); send({ type: 'back' });
  },

  cycleDay(key) { const c = book().cycle[key]; openSheet('cycleDay', { key, flow: c?.flow || null, note: c?.note || '' }); },
  flow(v) { S.sheet.flow = v || null; },

  birthdayMode(v) { S.ui.birthdays = v; }, birthdayMonth(v) { S.ui.birthdayMonth = +v; },
  editBirthday(v) { openSheet('birthday', v === 'new' ? { name: '', month: S.ui.birthdayMonth || 10, day: 1, year: '', note: '' } : S.app.birthdays.find((b) => b.id === +v)); },
  deleteBirthday() { S.app.birthdays = S.app.birthdays.filter((b) => b.id !== S.sheet.id); closeSheet(); save(); },
  birthdayArt() { openSheet('birthdayArt', { art: book().birthdayArt }); },
};
function setLevel(days, key) { const n = nextLevel(days[key]); if (n) days[key] = n; else delete days[key]; save(); }
