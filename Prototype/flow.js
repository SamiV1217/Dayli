// How the prototype flows. This is the file to edit by hand.

const START = { phone: 'WelcomePhone', pad: 'WelcomePad' };

// Screens that sit on top of another one: create, log, edit, pick.
// (The rebuilt screens in app/ open their own sheets.)
const SHEETS = new Set([
  'NewNotebook', 'NewNotebookPad', 'AppSettings', 'AppSettingsPad', 'MoodDrawPhone', 'MoodDrawPad', 'MoodPlacePhone', 'MoodPlacePad',
  'BestOfAddPhone', 'BestOfAddPad', 'BestOfSongPhone', 'BestOfSongPad', 'BestOfPlacePhone', 'BestOfPlacePad',
]);

// Where "Back" leads when it says so on the button. A month's pages all go to Year.
const PARENTS = {
  Year: 'Notebooks', YearGoals: 'Year', YearTrackers: 'Year', TrackerYear: 'YearTrackers', BirthdaysPage: 'Year',
};

/**
 * Picks the animation between two screens. Flipping between a month's pages
 * doesn't come here: the shell always turns those left or right.
 *   from, to  screen ids, e.g. 'MoodPhone'
 *   isBack    true when returning to a screen already visited
 * Returns one of:
 *   'push' | 'pop'       slide in from the right / back out to the right
 *   'sheet' | 'dismiss'  rise from the bottom / drop back down
 *   'fade' | 'none'
 */
function transitionFor(from, to, isBack) {
  const opensSheet = SHEETS.has(to);
  const leavesSheet = SHEETS.has(from);
  if (opensSheet && !leavesSheet && !isBack) return 'sheet';
  // Saved or cancelled, a sheet drops away to show what's under it.
  if (leavesSheet && !opensSheet) return 'dismiss';
  return isBack ? 'pop' : 'push';
}

// Links whose design target is missing or wrong. Key: "Screen/label".
// Value: a screen id, 'back', or { say } for a message.
const LINK_FIXES = {
  'NewNotebook/Create notebook': 'Notebooks',
  'NewNotebookPad/Create notebook': 'NotebooksPad',
  'EmptyHomePad/Settings': 'SettingsPad',
  'MainNoICloud/Open Settings': { say: 'Opens the iOS Settings app' },
  'SignInNoICloudPad/Open Settings': { say: 'Opens the iOS Settings app' },
  'BestOfPhone/Open in Spotify': { say: 'Opens Spotify' },
  'BestOfPad/Open in Spotify': { say: 'Opens Spotify' },
  'BestOfPhone/Open all in Maps': { say: 'Opens Maps' },
  'BestOfPad/Open all in Maps': { say: 'Opens Maps' },
};

// What a saved sheet changes elsewhere. `journal` lasts until "Start over".
// `app` is everything the rebuilt screens show; see app/model.js.
const newJournal = () => ({ notebooks: [], app: newApp() });

function onSave(screen, state, journal, label) {
  switch (screen) {
    case 'Notebooks': case 'NotebooksPad': // "2026 notebook, Daily journal"
      journal.app.book = names(journal).find((n) => label.startsWith(n + ' notebook, ')) || journal.app.book;
      break;
    case 'NewNotebook': case 'NewNotebookPad': {
      const bg = state.custom || ['#F58A3C', '#1B6B61', '#5FB8A8', '#F5B83C', '#A8325E', '#6A4C9C'][state.color];
      const base = state.name.replace(/\s+/g, ' ').trim() || String(state.year);
      let name = base;
      for (let n = 2; names(journal).includes(name); n++) name = `${base} (${n})`;
      journal.notebooks.push({ name, sub: 'New notebook', bg, fg: textOn(bg) });
      journal.app.books[name] = { ...newBook(name), year: state.year };
    }
  }
}
const names = (journal) => ['2026', 'Work log', 'Fitness', 'Travel', ...journal.notebooks.map((n) => n.name)];

// State to hand a screen when it appears, merged over what it already has.
function stateFor(screen, journal, route) {
  const { app } = journal;
  if (byId[screen].built) {
    // Bills due this month are added when its Finances page opens, as in the app.
    if (/^FinancesPage/.test(screen) && route.includes('#')) addDueBills(app, bookOf(app), +route.split('#')[1].split('/')[0]);
    return { app, route };
  }
  if (/^Notebooks/.test(screen)) return { extra: [...journal.notebooks] };
  return { protoMoods: activeMoods(bookOf(app)).map((m) => [m.name, m.hex]) }; // every pen offers the mood colors
}
