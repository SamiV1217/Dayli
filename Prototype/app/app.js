// The color picker offers this notebook's own moods.
Object.defineProperty(S, 'protoMoods', { get: () => S.app && activeMoods(book()).map((m) => [m.name, m.hex]) });
// Draws the current screen and wires up its events.
window.__screen = {
  get state() { return S; },
  setState(next) { Object.assign(S, next, { sheet: null }); render(); }, // the shell sends this each time the screen appears
};

const controls = () => iconBtn('monthSettings', 'gear', 'Month settings') + iconBtn('addPage', 'plus', 'Add page');
const emptyMonth = () => bar({ back: book().title, title: MONTHS[monthNo() - 1], hex: hex(), actions: controls() }) +
  `<main class="body center"><b>No pages in ${MONTHS[monthNo() - 1]} yet.</b><p class="muted">Add one with the plus button, or choose pages in month settings.</p></main>`;

function render() {
  if (!S.app) return;
  const scrolls = [...document.querySelectorAll('.scroll,.hscroll')].map((el) => [el.dataset.scroll || 'main', el.scrollTop, el.scrollLeft]);
  const focused = document.activeElement;
  const refocus = S.focus || (focused?.dataset?.act && `[data-act="${focused.dataset.act}"][data-v="${CSS.escape(focused.dataset.v || '')}"]`) || (focused?.dataset?.bind && `[data-bind="${focused.dataset.bind}"]`);
  const caret = focused?.selectionStart;
  const inside = monthNo() && !page();
  document.getElementById('app').innerHTML = (inside ? emptyMonth() : VIEWS[screen()]()) + (S.sheet ? sheetView() : '');
  drawBanners();
  scrolls.forEach(([name, top, left]) => {
    const el = [...document.querySelectorAll('.scroll,.hscroll')].find((x) => (x.dataset.scroll || 'main') === name);
    if (el) { el.scrollTop = top; el.scrollLeft = left; }
  });
  const target = refocus && document.querySelector(refocus);
  if (target) {
    target.focus({ preventScroll: !S.focus });
    if (target.matches('input:not([type=date]):not([type=checkbox]),textarea') && !S.focus && caret != null) target.setSelectionRange(caret, caret);
    if (target.isContentEditable) { getSelection().selectAllChildren(target); getSelection().collapseToEnd(); applyInk(); }
  }
  S.focus = null;
  if (S.sheetShown !== !!S.sheet) send({ type: 'sheet', on: (S.sheetShown = !!S.sheet) });
}

addEventListener('click', (e) => {
  const el = e.target.closest?.('[data-act]');
  if (!el || el.disabled || e.target.closest('.proto-picker')) return;
  if (el.closest('label') && e.target !== el) return; // the label's own click follows
  if (ACTS[el.dataset.act](el.dataset.v, el) !== 'keep') render();
});
// Keep the caret in the writing while picking a pen.
addEventListener('mousedown', (e) => { if (e.target.closest?.('.inks')) e.preventDefault(); });

const bind = (el) => {
  const path = el.dataset.bind.split('.'), key = path.pop();
  at(path.join('.'))[key] = el.dataset.number !== undefined ? +el.value : el.value;
};
addEventListener('input', (e) => {
  const el = e.target;
  if (el.dataset.rich) { const [a, b] = el.dataset.rich.split('.'); S[a][b] = el.innerHTML; }
  if (el.dataset.bind) { bind(el); if (el.dataset.redraw !== undefined && el.type !== 'date') render(); }
});
addEventListener('change', (e) => { if (e.target.type === 'date') render(); });
addEventListener('paste', (e) => {
  if (!e.target.closest?.('[data-rich]')) return;
  e.preventDefault();
  document.execCommand('insertText', false, e.clipboardData.getData('text/plain'));
});
addEventListener('keydown', (e) => {
  if (e.key === 'Enter' && e.target.dataset.line !== undefined) { // Return starts the next line
    e.preventDefault();
    const i = +e.target.dataset.bind.split('.')[2];
    if (!S.draft.lines[i].text.trim()) return;
    if (S.draft.lines[i + 1]?.text !== '') S.draft.lines.splice(i + 1, 0, { text: '', done: false });
    S.focus = `[data-bind="draft.lines.${i + 1}.text"]`;
    render();
  }
  if (e.key === 'Escape' && S.sheet && !document.querySelector('.proto-picker')) { if (S.sheet.asking) S.sheet.asking = false; else closeSheet(); render(); }
  const step = { ArrowUp: -1, ArrowDown: 1 }[e.key];
  if (step && e.target.dataset.handle !== undefined) {
    e.preventDefault();
    const id = e.target.closest('[data-order]').dataset.order;
    movePage(id, S.sheet.pages.findIndex((p) => p.id === id) + step);
    document.querySelector(`[data-order="${id}"] button`).focus();
  }
});

// Drag to reorder a month's pages.
function movePage(id, to) {
  const { pages } = S.sheet, from = pages.findIndex((p) => p.id === id);
  if (to < 0 || to >= pages.length || to === from) return;
  pages.splice(to, 0, pages.splice(from, 1)[0]);
  render();
}
let dragging = null;
addEventListener('pointerdown', (e) => { dragging = e.target.closest?.('[data-handle]')?.closest('[data-order]').dataset.order || null; if (dragging) e.preventDefault(); });
addEventListener('pointermove', (e) => {
  if (!dragging) return;
  const over = document.elementFromPoint(e.clientX, e.clientY)?.closest('[data-order]')?.dataset.order;
  if (over && over !== dragging) movePage(dragging, S.sheet.pages.findIndex((p) => p.id === over));
  document.querySelector(`[data-order="${dragging}"]`)?.classList.add('dragging');
});
for (const type of ['pointerup', 'pointercancel']) addEventListener(type, () => { if (dragging) { dragging = null; render(); } });
