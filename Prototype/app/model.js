// The notebook's data, shared by the shell (page strip) and the pages in app.js.
// Colors, defaults and rules are copied from DayliKit.
const MONTHS = ['January', 'February', 'March', 'April', 'May', 'June', 'July', 'August', 'September', 'October', 'November', 'December'];
const MONTH_COLORS = ['#D6E6F5', '#F2B8C6', '#CFE5B8', '#D9CCF5', '#D7E27A', '#FBE7B5', '#F4A58A', '#F6C56F', '#E6DAC6', '#F7B27A', '#CDBFA6', '#BFE0D8'];
const TODAY_KEY = '2026-10-19'; // the designs are set on this day
const KINDS = {
  cover: 'Cover', mood: 'Mood', thoughts: 'Thoughts', week: 'Week', workouts: 'Workouts', schedule: 'Schedule',
  vacation: 'Vacation', gratitude: 'Gratitude', bestOf: 'Best of', finances: 'Finances', trackers: 'Trackers', cycle: 'Cycle', goals: 'Goals',
};
const OPTIONAL = ['vacation', 'gratitude', 'bestOf', 'finances', 'trackers', 'cycle', 'goals'];
const PALETTES = [
  ['Teal', '#DCEFEA', '#5FB8A8', '#1B6B61'], ['Orange', '#FCE0C8', '#F7A866', '#B4501A'], ['Pink', '#F8DCE3', '#E58BA3', '#A83A5A'],
  ['Blue', '#D6E6F5', '#6FA3D6', '#245A8F'], ['Purple', '#E4DAF5', '#A98BD9', '#5A3C99'], ['Green', '#E0EFC8', '#9CC96B', '#4E7D2B'],
];

const DEFAULT_MOODS = [['happy', 'Happy', '#F5B83C'], ['upset', 'Upset', '#7A2B52'], ['meh', 'Meh', '#B9A98C'], ['tired', 'Tired', '#6C7FA3'], ['content', 'Content', '#5FB8A8']];

// ---- Days ("yyyy-mm-dd") ----
const two = (n) => String(n).padStart(2, '0');
const dayKey = (y, m, d) => `${y}-${two(m)}-${two(d)}`;
const parts = (key) => key.split('-').map(Number);
const utc = (key) => { const [y, m, d] = parts(key); return Date.UTC(y, m - 1, d); };
const keyOf = (ms) => new Date(ms).toISOString().slice(0, 10);
const addDays = (key, n) => keyOf(utc(key) + n * 864e5);
const daysBetween = (a, b) => Math.round((utc(b) - utc(a)) / 864e5);
const weekday = (key) => new Date(utc(key)).getUTCDay(); // Sunday = 0
const daysIn = (y, m) => new Date(Date.UTC(y, m, 0)).getUTCDate();
const monday = (key) => addDays(key, -((weekday(key) + 6) % 7));
function weekStarts(y, m) {
  const starts = [];
  for (let k = monday(dayKey(y, m, 1)); k <= dayKey(y, m, daysIn(y, m)); k = addDays(k, 7)) starts.push(k);
  return starts;
}
const longDay = (key) => { const [, m, d] = parts(key); return `${MONTHS[m - 1]} ${d}`; };

// ---- Colors ----
function lightText(hex) {
  const [r, g, b] = [1, 3, 5].map((i) => parseInt(hex.slice(i, i + 2), 16) / 255)
    .map((c) => (c <= 0.03928 ? c / 12.92 : ((c + 0.055) / 1.055) ** 2.4));
  return 0.2126 * r + 0.7152 * g + 0.0722 * b <= 0.18;
}
const textOn = (hex) => (lightText(hex) ? '#FFFFFF' : '#1F3A40');

// ---- Notebooks and months ----
function newBook(title) {
  return {
    title, year: +(title.match(/\b20\d\d\b/) || [2026])[0], paper: '#FFFCF4',
    monthColors: {}, months: {}, trackers: [], yearGoals: [], cycle: {}, birthdayArt: [],
    moods: DEFAULT_MOODS.map(([id, name, hex]) => ({ id, name, hex })), moodDays: {},
  };
}
function weekPage(start) { return { id: 'week-' + start, kind: 'week', start }; }
function newMonth(year, m) {
  const inMonth = TODAY_KEY.startsWith(`${year}-${two(m)}`);
  return {
    pages: ['cover', 'mood', 'thoughts', 'week', 'workouts', 'schedule'].map((kind) =>
      (kind === 'week' ? weekPage(inMonth ? monday(TODAY_KEY) : weekStarts(year, m)[0]) : { id: kind, kind })),
    cover: { paper: null, lettering: 'script', guide: 'off', title: '', art: [] },
    thoughts: '', gratitude: [], goals: [], notes: {}, done: {}, tracked: {}, items: [],
    trip: { place: '', start: '', end: '', journal: '', entries: {} },
  };
}
const activeMoods = (book) => book.moods.filter((m) => !m.gone);
const bookOf = (app) => (app.books[app.book] ||= newBook(app.book));
const monthOf = (book, m) => (book.months[m] ||= newMonth(book.year, m));
const monthHex = (book, m) => book.monthColors[m] || MONTH_COLORS[m - 1];
const pageTitle = (page) => (page.kind === 'week' ? 'Week of ' + longDay(page.start) : KINDS[page.kind]);

// ---- Sample journal ----
function sampleTracker(id, name, palette, style, labels, chance) {
  const days = {};
  let seed = name.length * 7919;
  for (let k = '2026-01-01'; k <= '2026-10-18'; k = addDays(k, 1)) {
    seed = (seed * 48271) % 2147483647;
    const roll = seed / 2147483647;
    if (roll < chance) days[k] = 1 + Math.floor((roll / chance) * 3);
  }
  return { id, name, hexes: PALETTES[palette].slice(1), labels, style, art: [], days };
}
function sampleArt() {
  const curve = (x0, y0, x1, y1, bend, c, w) => {
    const p = [];
    for (let i = 0; i <= 16; i++) {
      const t = i / 16, swing = Math.sin(t * Math.PI) * bend;
      p.push(Math.round(x0 + (x1 - x0) * t - (y1 - y0) * swing), Math.round(y0 + (y1 - y0) * t + (x1 - x0) * swing));
    }
    return { c, w, p };
  };
  const art = [curve(60, 640, 292, 250, -0.06, '#1B6B61', 4)];
  [[92, 562], [140, 478], [193, 398], [246, 318]].forEach(([x, y], i) => {
    const c = ['#B4501A', '#E8741F', '#B3141C', '#CC7000'][i];
    for (const s of [-1, 1]) {
      art.push(curve(x, y, x + 62 * s, y - 44, 0.35, c, 5), curve(x, y, x + 62 * s, y - 44, -0.35, c, 5), curve(x, y, x + 50 * s, y - 35, 0, c, 2));
    }
  });
  return art;
}
function sampleSun() {
  const line = (...p) => ({ c: '#B4501A', w: 5, p });
  const ring = [...Array(25)].flatMap((_, i) => [160 + 45 * Math.cos(i * 0.2618), 150 + 45 * Math.sin(i * 0.2618)].map(Math.round));
  return [line(...ring), ...[...Array(8)].map((_, i) => line(...[64, 95].flatMap((r) => [160 + r * Math.cos(i * 0.7854), 150 + r * Math.sin(i * 0.7854)].map(Math.round))))];
}
function newApp() {
  const book = newBook('2026');
  const app = {
    book: '2026', numbers: false, tracker: null, books: { 2026: book },
    birthdays: [
      ['Priya', 1, 23, 1994, 'Loves ceramics'], ['Theo', 3, 8, null, ''], ['Mom', 5, 14, 1962, 'Garden gloves'], ['Jonah', 7, 2, 1991, ''],
      ['Ana', 10, 24, 1995, 'That green scarf'], ['Dad', 11, 9, 1960, ''], ['Kit', 11, 30, 2018, 'Dinosaurs'], ['Rosa', 12, 17, null, ''],
    ].map(([name, month, day, year, note], id) => ({ id, name, month, day, year, note })),
  };
  book.trackers = [
    sampleTracker('water', 'Water', 0, 'swallowtail', ['A glass or two', 'Halfway', 'All 8 cups'], 0.8),
    sampleTracker('reading', 'Reading', 4, 'scroll', ['A page', 'A chapter', 'Lost track of time'], 0.55),
    sampleTracker('moving', 'Moving', 5, 'flag', ['Walked', 'Worked out', 'Ran'], 0.6),
    sampleTracker('anxiety', 'Anxiety', 2, 'tape', ['', '', ''], 0.45),
  ];
  book.yearGoals = [['Read 20 books', true], ['Run a 10K', false], ['Call Grandma every week', false], ['Learn to make bread', true]].map(([text, done]) => ({ text, done }));
  for (const start of ['2026-07-28', '2026-08-25', '2026-09-22']) {
    ['light', 'heavy', 'medium', 'light', 'spotting'].forEach((flow, i) => { book.cycle[addDays(start, i)] = { flow, note: '' }; });
  }
  // Bills are set up once, outside notebooks; each due month gets its own line.
  app.bills = [
    ['Rent', 40000, { type: 'monthly' }, 1], ['Phone', 4438, { type: 'monthly' }, 1],
    ['Car insurance', 6233, { type: 'everyFew', n: 6 }, 4], ['Giving', 50000, { type: 'monthly' }, 1],
  ].map(([title, cents, rule, m]) => ({ id: title, title, cents, rule, start: monthIndex(2026, m), end: null }));
  for (let k = '2026-08-03', i = 0; k < TODAY_KEY; k = addDays(k, 1), i++) {
    if (i % 9 !== 4) book.moodDays[k] = { mood: DEFAULT_MOODS[(i * 3 + 1 + (i % 4)) % 5][0], note: '', art: [] };
  }
  book.moodDays['2026-10-14'] = { mood: 'happy', note: 'Long walk by the river', art: sampleSun() };
  const oct = monthOf(book, 10);
  oct.items = [
    newItem('income', 'Income', 350000), newItem('savingsGoal', 'Car fund', 50000, { saved: 15000 }),
    newItem('savingsGoal', 'Emergency', 50000, { saved: 30000 }), newItem('savingsGoal', 'General', 50000, { saved: 45000 }),
    newItem('expense', 'Nintendo Switch', 30000), newItem('expense', 'Groceries', 5000), newItem('expense', 'Gas', 3500),
  ];
  oct.pages = [...oct.pages, ...OPTIONAL.map((kind) => ({ id: kind, kind }))];
  oct.cover.art = sampleArt();
  oct.thoughts = 'The light is different this week.<div><font color="#CC7000">Everything on our street went orange overnight.</font></div><div><br></div><div><font color="#1D338F">Remember: slow mornings are worth protecting.</font></div>';
  oct.gratitude = ['Soup weather', 'Ana calling just to talk', 'The walk home on Thursday', 'Clean sheets'];
  oct.goals = [['Finish the scarf', false], ['Dentist', true], ['Two dinners with friends', false]].map(([text, done]) => ({ text, done }));
  oct.notes['2026-10-20'] = { text: 'Bring the blue folder', art: [] };
  oct.trip = {
    place: 'Lisbon', start: '2026-10-22', end: '2026-10-25', journal: '<font color="#009688">First trip since spring!</font>',
    entries: { '2026-10-22': [{ html: 'Landed early. <font color="#E0409F">Pastel de nata by 9.</font>', art: [] }] },
  };
  return app;
}
// Stand-ins for the iOS calendar: [weekday (Monday = 0), title, time].
const EVENTS = [[0, 'Team standup', '9:30 AM'], [1, 'Dentist', '2:00 PM'], [2, 'Yoga with Ana', '6:00 PM'], [4, 'Dinner at Theo’s', '7:30 PM'], [5, 'Farmers market', '10:00 AM']];
const eventsOn = (key) => EVENTS.filter(([d]) => d === (weekday(key) + 6) % 7).map(([, title, time]) => ({ title, time, id: key + title }));

// Which screen shows each kind of page. The ones ending in "Phone" are still the design's.
const PAGE_SCREENS = {
  cover: 'CoverPage', mood: 'MoodPage', thoughts: 'ThoughtsPage', week: 'WeekPage', workouts: 'WorkoutsPhone', schedule: 'SchedulePhone',
  vacation: 'VacationPage', gratitude: 'GratitudePage', bestOf: 'BestOfPhone', finances: 'FinancesPage', trackers: 'MonthTrackers', cycle: 'CyclePage', goals: 'GoalsPage',
};
const pageScreen = (kind) => PAGE_SCREENS[kind];
