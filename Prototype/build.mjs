// Turns the design artboards in design/ into prototype screens in screens/.
// Re-run after refreshing design/:  node Prototype/build.mjs
import { readFileSync, writeFileSync, readdirSync, mkdirSync, rmSync } from 'node:fs';
import { dirname, join } from 'node:path';
import { fileURLToPath } from 'node:url';

const root = dirname(fileURLToPath(import.meta.url));
const design = join(root, 'design');
const out = join(root, 'screens');
rmSync(out, { recursive: true, force: true });
mkdirSync(out);

const canvas = JSON.parse(readFileSync(join(design, 'canvas.json'), 'utf8'));
const NOT_SCREENS = ['Sitemap', 'BrandStyle', 'Icon'];

// Screens rebuilt in app/ after the real app, and the design artboards they replace.
// Each works on both devices; the iPad one gets "Pad" added to its id.
const BUILT = [
  ['Year', 'Notebook', 'Notebook and year', ['Menu', 'MenuPad']],
  ['BirthdaysPage', 'Birthdays', 'Notebook and year', ['BirthdaysPhone', 'BirthdaysMonthsPhone', 'BirthdaysPad', 'BirthdaysUpcomingPhone', 'BirthdayEditPhone', 'BirthdayEditPad', 'BirthdayArtPhone', 'BirthdayArtPad']],
  ['YearGoals', 'Year goals', 'Notebook and year', ['GoalsYearPhone', 'GoalsYearPad']],
  ['YearTrackers', 'Trackers', 'Notebook and year', ['Trackers', 'TrackersPad', 'NewTracker', 'NewTrackerPad', 'BannerDrawPhone', 'BannerDrawPad']],
  ['TrackerYear', 'One tracker', 'Notebook and year', ['TrackerGrid', 'TrackerGridPad', 'LogEntryPhone', 'LogEntryPad', 'EditTrackerPhone', 'EditTrackerPad']],
  ['AppSettings', 'App settings', 'Notebook and year', ['AppSettingsPhone', 'AppSettingsPad']],
  ['CoverPage', 'Cover', 'Month pages', ['Cover', 'CoverPad', 'CoverNewPhone', 'CoverNewPad', 'AddPagePhone', 'AddPagePad', 'CoverDetailsPhone', 'CoverDetailsPad', 'MonthSettingsPhone', 'MonthSettingsPad', 'PageOrderPhone', 'PageOrderPad']],
  ['MoodPage', 'Mood', 'Month pages', ['Mood', 'MoodPhone', 'MoodLogPhone', 'MoodLogPad', 'MoodSetupPhone', 'MoodSetupPad']],
  ['ThoughtsPage', 'Thoughts', 'Month pages', ['Thoughts', 'ThoughtsPad']],
  ['WeekPage', 'Week', 'Month pages', ['WeekPhone', 'Week', 'DayNotePhone', 'DayNotePad']],
  ['VacationPage', 'Vacation', 'Month pages', ['VacationPhone', 'VacationPad', 'VacationNewPhone', 'VacationNewPad', 'TripEntryPhone', 'TripEntryPad']],
  ['GratitudePage', 'Gratitude', 'Month pages', ['GratitudePhone', 'GratitudePad']],
  ['FinancesPage', 'Finances', 'Month pages', ['Finances', 'FinancesPhone', 'BillNewPhone', 'BillNewPad', 'BillEditPhone', 'BillEditPad', 'BillScopePhone', 'BillScopePad']],
  ['MonthTrackers', 'Trackers (month)', 'Month pages', ['MonthTrackersPhone', 'MonthTrackersPad', 'PageColorsPhone', 'PageColorsPad']],
  ['CyclePage', 'Cycle', 'Month pages', ['CyclePhone', 'CyclePad', 'CycleLogPhone', 'CycleLogPad']],
  ['GoalsPage', 'Goals', 'Month pages', ['GoalsMonthPhone', 'GoalsMonthPad']],
];
const replaced = Object.fromEntries(BUILT.flatMap(([id, , , ids]) => ids.map((old) => [old, id])));

const headings = Object.values(canvas.notes)
  .filter((n) => n.kind === 'title1')
  .sort((a, b) => a.y - b.y);

// Replace exactly one match, so a design change can't silently skip a patch.
function patch(html, id, find, replacement) {
  const count = html.split(find).length - 1;
  if (count !== 1) throw new Error(`${id}: expected 1 match for "${find}", found ${count}`);
  return html.replace(find, () => replacement);
}

const screens = [];
for (const file of readdirSync(design).filter((f) => f.endsWith('.dc.html')).sort()) {
  const id = file.replace('.dc.html', '');
  if (NOT_SCREENS.includes(id) || replaced[id]) continue;
  const board = canvas.boards[file];
  let html = readFileSync(join(design, file), 'utf8');

  html = patch(html, id, '<script src="./support.js"></script>',
    '<script src="../bridge.js"></script>\n<script src="../assets/support.js"></script>');
  html = html
    .replace(/<link rel="preconnect"[^>]*>\s*/g, '')
    .replace(/<link[^>]*fonts\.googleapis\.com[^>]*>/g, '<link href="../fonts/fonts.css" rel="stylesheet">')
    .replace(/\/_blob\/[a-z0-9]+/g, '../assets/icon.png')
    // Buttons the design leaves without an action say so when tapped.
    .replace(/<button\b(?![^>]*onClick)/g, '<button data-proto-dead="true"');
  // Let the bridge read and update the screen's state.
  html = html.replace('renderVals() {', 'renderVals() { window.__screen = this;');

  // The drawing picker's position has a typo ("100%%"), so it opened off screen.
  html = html.replaceAll('right: 0; bottom: calc(100%% + 10px)', 'right: 8px; bottom: calc(100% + 10px)');
  if (html.includes('100%%')) throw new Error(`${id}: unfixed "100%%"`);
  // Pens offer the notebook's own mood colors.
  html = html.replace(/const favDefs = .*/, (line) => line +
    '\n    if (s.protoMoods) favDefs.splice(3, Infinity, ...s.protoMoods);');
  if (id === 'Notebooks' || id === 'NotebooksPad') {
    html = patch(html, id, 'const books = defs.map(',
      'defs.push(...(this.state?.extra || []));\n    const books = defs.map(');
  }
  // The design fits four notebooks; let the list scroll once there are more.
  if (id === 'Notebooks') {
    html = patch(html, id, 'gap: 16px; padding-top: 4px',
      'gap: 16px; margin: -4px -8px 0; padding: 8px; min-height: 0; overflow-y: auto');
  }
  if (id === 'NotebooksPad') {
    html = patch(html, id, 'gap: 24px; padding: 12px 4px 0',
      'gap: 24px; margin: 0 -8px; padding: 12px 12px 24px; overflow-x: auto');
  }
  writeFileSync(join(out, file), html);

  const heading = headings.filter((h) => h.y <= board.y).pop();
  screens.push({
    id, title: board.title.replace(' (iPad)', ''),
    device: board.w > 600 ? 'pad' : 'phone',
    group: heading ? heading.text : 'Other',
    x: board.x, y: board.y,
  });
}
screens.sort((a, b) => a.y - b.y || a.x - b.x);
const numbered = screens.findLastIndex((s) => s.group.startsWith('2.'));
screens.splice(numbered + 1, 0, ...BUILT.flatMap(([id, title, group]) => [
  { id, title, group, device: 'phone', twin: id + 'Pad', built: true }, { id: id + 'Pad', title, group, device: 'pad', twin: id, built: true }]));

// The same screen on the other device, matched by title.
const EXTRA_TWINS = {
  AccountPhone: 'SettingsPad', ColorsPhone: 'SettingsPad',
};
for (const s of screens.filter((x) => !x.built)) {
  const twin = screens.find((t) => !t.built && t.device !== s.device && t.title === s.title);
  s.twin = twin ? twin.id : EXTRA_TWINS[s.id];
  if (!s.twin) throw new Error(`${s.id} has no screen for the other device`);
}
// One file for the rebuilt screens: many small ones overwhelm the simple local server.
let page = readFileSync(join(root, 'app/screen.html'), 'utf8')
  .replace(/<script src="([^"]+)"><\/script>/g, (_, src) => `<script>\n${readFileSync(join(root, 'app', src), 'utf8')}</script>`)
  .replace('<link rel="stylesheet" href="app.css">', () => `<style>\n${readFileSync(join(root, 'app/app.css'), 'utf8')}</style>`);
if (/<script src|app\.css/.test(page)) throw new Error('app/screen.html was not packed completely');
writeFileSync(join(out, 'app.html'), page);

writeFileSync(join(root, 'screens.js'),
  '// Generated by build.mjs\nwindow.SCREENS = ' +
  JSON.stringify(screens.map(({ x, y, ...s }) => s), null, 1) + ';\nwindow.REPLACED = ' + JSON.stringify(replaced) + ';\n');
console.log(`${screens.length} screens: ${BUILT.length * 2} rebuilt, ${screens.length - BUILT.length * 2} from the design`);
