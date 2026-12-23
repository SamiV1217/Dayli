// The device frame: owns history, keeps visited screens alive, plays transitions.
const $ = (sel) => document.querySelector(sel);
const byId = Object.fromEntries(SCREENS.map((s) => [s.id, s]));
const SIZE = { phone: [390, 844, 44], pad: [1180, 820, 28] };

let device = 'phone';
let stack = [];
let journal = newJournal();
let frames = new Map(); // screen id -> { el, ready }
let moving = false;

// A route is a screen id, and for a month's page also which one: "CoverPage#10/cover".
const current = () => stack[stack.length - 1];
const base = (route) => route.split('#')[0];
const isPage = (route) => !!route?.includes('#');
const monthIn = (route) => +route.split('#')[1].split('/')[0];
const pagesOf = (route) => monthOf(bookOf(journal.app), monthIn(route)).pages;
const pageIndex = (route) => pagesOf(route).findIndex((p) => p.id === route.split('/')[1]);
function forDevice(route) {
  const [id, rest] = route.split('#');
  return (byId[id].device === device ? id : byId[id].twin) + (rest ? '#' + rest : '');
}
const routeTo = (m, p) => forDevice(`${PAGE_SCREENS[p ? p.kind : 'cover']}#${m}/${p ? p.id : 'none'}`);

// Turns a link into a route on this device. Accepts "Year", "MoodPhone", "CoverPage#3" or "#3/goals".
function resolve(to) {
  const [name, rest = ''] = to.split('#');
  const id = REPLACED[name] || name;
  const [m, pid] = rest.split('/');
  const kind = Object.keys(PAGE_SCREENS).find((k) => [PAGE_SCREENS[k], byId[PAGE_SCREENS[k]].twin].includes(id));
  if (!kind && !pid) return byId[id] ? forDevice(id) : null;
  const number = +m || journal.app.month || +TODAY_KEY.slice(5, 7);
  const { pages } = monthOf(bookOf(journal.app), number);
  const found = pages.find((p) => (pid ? p.id === pid : p.kind === kind));
  if (found || kind === 'cover') return routeTo(number, found || pages[0]);
  toast(`${MONTHS[number - 1]} has no ${KINDS[kind]} page. Add one with the plus button on its Cover.`);
  return undefined;
}

function frameFor(id) {
  if (!frames.has(id)) {
    const el = document.createElement('iframe');
    el.title = byId[base(id)].title;
    el.src = byId[base(id)].built ? 'screens/app.html' : `screens/${base(id)}.dc.html`;
    const frame = { el };
    frame.ready = new Promise((resolve) => { frame.resolve = resolve; });
    // If the page never answers, don't leave the prototype stuck.
    setTimeout(() => frame.resolve(false), 10000);
    $('#glass').append(el);
    frames.set(id, frame);
  }
  return frames.get(id);
}

const post = (frame, msg) => frame.el.contentWindow.postMessage({ dayli: true, ...msg }, '*');

function drop(id) {
  frames.get(id)?.el.remove();
  frames.delete(id);
}

const X = (a, b) => [{ transform: `translateX(${a}%)` }, { transform: `translateX(${b}%)` }];
const Y = (a, b) => [{ transform: `translateY(${a}%)` }, { transform: `translateY(${b}%)` }];
const HOLD = X(0, 0);
const MOVES = { // [incoming, outgoing, which one is on top]
  push: [X(100, 0), X(0, -30), 'in'],
  pop: [X(-30, 0), X(0, 100), 'out'],
  sheet: [Y(100, 0), HOLD, 'in'],
  dismiss: [HOLD, Y(0, 100), 'out'],
  next: [X(100, 0), X(0, -100), 'in'],
  previous: [X(-100, 0), X(0, 100), 'in'],
  fade: [[{ opacity: 0 }, { opacity: 1 }], HOLD, 'in'],
};

async function show(from, to, isBack, turn) {
  moving = true;
  try {
    const incoming = frameFor(to);
    await incoming.ready;
    const state = stateFor(base(to), journal, to);
    if (state) post(incoming, { type: 'apply', state });
    if (isPage(to)) {
      const book = bookOf(journal.app), hex = monthHex(book, monthIn(to));
      post(incoming, { type: 'month', hex, text: textOn(hex), back: book.title });
    }
    sheetOpen = false;
    strip(to);
    post(incoming, { type: 'hints', on: $('#hints').checked });

    const outgoing = from && from !== to ? frames.get(from) : null;
    const still = matchMedia('(prefers-reduced-motion: reduce)').matches;
    const move = outgoing && !still && MOVES[turn || transitionFor(base(from), base(to), isBack)];
    incoming.el.classList.add('shown');
    if (move) {
      incoming.el.style.zIndex = move[2] === 'in' ? 2 : 1;
      outgoing.el.style.zIndex = move[2] === 'in' ? 1 : 2;
      const timing = { duration: 320, easing: 'cubic-bezier(.3,.7,.2,1)', fill: 'both' };
      const running = [incoming.el.animate(move[0], timing), outgoing.el.animate(move[1], timing)];
      // Timers, not .finished: a background tab may never finish an animation.
      await new Promise((done) => setTimeout(done, 340));
      running.forEach((a) => a.cancel());
    }
    if (outgoing) {
      outgoing.el.classList.remove('shown');
      if (SHEETS.has(base(from))) drop(from); // sheets open fresh; pages keep their edits
    }
    // Leaving a month closes its pages.
    if (!isPage(to) && !SHEETS.has(base(to))) [...frames.keys()].filter(isPage).forEach(drop);
  } finally {
    moving = false;
    refresh();
  }
}

function go(link) {
  const to = resolve(link);
  const from = current();
  if (moving || !to || to === from) return;
  if (isPage(to)) journal.app.month = monthIn(to);
  // Flipping pages swaps the page; it doesn't pile up in the history.
  if (isPage(to) && isPage(from) && monthIn(to) === monthIn(from)) {
    const turn = pageIndex(to) > pageIndex(from) ? 'next' : 'previous';
    stack[stack.length - 1] = to;
    return show(from, to, false, turn);
  }
  const passing = SHEETS.has(base(from)); // leaving a sheet doesn't leave it in the history
  const seen = stack.lastIndexOf(to);
  const isBack = seen >= 0 && (passing || seen === stack.length - 2);
  if (isBack) stack.length = seen + 1;
  else {
    if (passing && !SHEETS.has(base(to))) while (SHEETS.has(base(current() || ''))) stack.pop();
    if (isPage(to)) {
      if (isPage(current())) stack.pop();
      if (current() !== forDevice('Year')) stack.push(forDevice('Year'));
    }
    if (current() !== to) stack.push(to);
  }
  show(from, to, isBack);
}

function back(target) {
  if (moving || stack.length < 2) return;
  const from = current();
  const seen = target ? stack.lastIndexOf(target, stack.length - 2) : -1;
  stack.length = seen >= 0 ? seen + 1 : stack.length - 1;
  show(from, current(), true);
}

// The labelled back button ("‹ 2026") goes where it says, however you got here.
function up() {
  const from = current();
  const phone = byId[base(from)].device === 'phone' ? base(from) : byId[base(from)].twin;
  const parent = isPage(from) ? 'Year' : PARENTS[phone];
  if (!parent) return back();
  const to = forDevice(parent);
  if (stack.lastIndexOf(to, stack.length - 2) >= 0 && stack.length > 1) return back(to);
  if (moving) return;
  stack = [to];
  show(from, to, true);
}

// The month's page strip: tap to flip, press and hold to remove.
let sheetOpen = false;
function strip(route) {
  const el = $('#strip');
  el.hidden = !isPage(route) || sheetOpen;
  if (!isPage(route)) return;
  const m = monthIn(route), book = bookOf(journal.app), color = monthHex(book, m);
  el.replaceChildren(Object.assign(document.createElement('b'), { textContent: `${MONTHS[m - 1]} ${book.year}` }));
  for (const p of pagesOf(route)) {
    const b = document.createElement('button');
    b.textContent = pageTitle(p);
    const on = routeTo(m, p) === route;
    b.setAttribute('aria-pressed', on);
    if (on) Object.assign(b.style, { background: color, color: textOn(color) });
    let held, timer;
    b.onpointerdown = () => { held = false; timer = setTimeout(() => { held = true; removeMenu(b, m, p); }, 500); };
    b.onpointerup = b.onpointerleave = () => clearTimeout(timer);
    b.oncontextmenu = (e) => { e.preventDefault(); clearTimeout(timer); held = true; removeMenu(b, m, p); };
    b.onclick = () => { if (!held) go(routeTo(m, p)); held = false; };
    el.append(b);
    if (on) el.scrollLeft = b.offsetLeft - (el.clientWidth - b.offsetWidth) / 2;
  }
}
function removeMenu(chip, m, p) {
  const menu = $('#chipmenu');
  menu.hidden = false;
  menu.style.left = `${Math.max(8, Math.min(chip.offsetLeft - $('#strip').scrollLeft, $('#glass').clientWidth - 180))}px`;
  menu.firstElementChild.onclick = () => {
    menu.hidden = true;
    const month = monthOf(bookOf(journal.app), m);
    month.pages = month.pages.filter((x) => x !== p);
    keepPage();
  };
  menu.firstElementChild.focus();
}
addEventListener('pointerdown', (e) => { if (!e.target.closest('#chipmenu')) $('#chipmenu').hidden = true; });

// After the month's pages change: stay on this page, or move to the first one left.
function keepPage() {
  const route = current();
  if (!isPage(route)) return;
  if (pageIndex(route) >= 0) return show(null, route, false);
  const to = routeTo(monthIn(route), pagesOf(route)[0]);
  if (to === route) return show(null, route, false);
  stack[stack.length - 1] = to;
  show(route, to, false, 'previous');
}

function follow(screen, { href, label, state }) {
  const fix = LINK_FIXES[`${base(screen)}/${label}`];
  if (fix?.say) return toast(fix.say);
  const id = fix || href.replace('.dc.html', '');
  if (/^(Save|Create|Log|Open )| notebook, /.test(label)) onSave(base(screen), state, journal, label);
  const to = resolve(id);
  if (to === null) return toast(`${label}: not designed yet`);
  if (!to) return;
  if (/^(Back|Cancel|Discard)/.test(label) && stack.length > 1) return back(to);
  // Drawing setup is a first-run step, but Settings and Home open it too.
  const before = stack[stack.length - 2];
  if (/^DrawSetup/.test(screen) && before && !/^Welcome/.test(before)) return back();
  go(to);
}

addEventListener('message', (e) => {
  if (!e.data?.dayli) return;
  const [id, frame] = [...frames].find(([, f]) => f.el.contentWindow === e.source) || [];
  if (!frame) return;
  if (e.data.type === 'rename') { // a Week page moved to another week
    frames.delete(e.data.from);
    frames.set(e.data.to, frame);
    stack = stack.map((r) => (r === e.data.from ? e.data.to : r));
    return;
  }
  if (e.data.type === 'ready') {
    if (!e.data.ok) toast('This screen could not load. Check your internet connection.');
    frame.resolve();
  } else if (id === current() && !moving) {
    if (e.data.type === 'link') follow(id, e.data);
    if (e.data.type === 'dead') toast(`${e.data.label}: no action in the design yet`);
    if (e.data.type === 'go') go(e.data.to);
    if (e.data.type === 'back') up();
    if (e.data.type === 'sheet') { sheetOpen = e.data.on; strip(id); }
    if (e.data.type === 'app') {
      const before = isPage(id) && JSON.stringify([pagesOf(id), monthHex(bookOf(journal.app), monthIn(id))]);
      journal.app = e.data.app;
      if (before && before !== JSON.stringify([pagesOf(id), monthHex(bookOf(journal.app), monthIn(id))])) keepPage();
    }
    if (e.data.type === 'swipe' && isPage(id) && !sheetOpen) {
      const page = pagesOf(id)[pageIndex(id) + e.data.by];
      if (page) go(routeTo(monthIn(id), page));
    }
  }
});

let toastTimer;
function toast(message) {
  $('#toast').textContent = message;
  $('#toast').classList.add('on');
  clearTimeout(toastTimer);
  toastTimer = setTimeout(() => $('#toast').classList.remove('on'), 2200);
}

function start(id) {
  if (moving) return;
  [...frames.keys()].forEach(drop);
  stack = isPage(id) ? [forDevice('Year'), id] : [id];
  if (stack.length === 2) journal.app.month = monthIn(id);
  layout();
  show(null, id, false);
}

function layout() {
  const [w, h, radius] = SIZE[device];
  const box = $('#stage').getBoundingClientRect();
  const scale = Math.min(1, (box.width - 32) / (w + 24), (box.height - 32) / (h + 24));
  Object.assign($('#device').style, {
    width: `${w + 24}px`, height: `${h + 24}px`, borderRadius: `${radius + 12}px`,
    transform: `translate(-50%, -50%) scale(${scale})`,
  });
  $('#glass').style.borderRadius = `${radius}px`;
}

function refresh() {
  $('#back').disabled = stack.length < 2;
  document.querySelectorAll('[data-device]').forEach((b) => b.setAttribute('aria-pressed', b.dataset.device === device));
  if ($('#list').dataset.device !== device) {
    $('#list').dataset.device = device;
    $('#list').replaceChildren();
    let group;
    for (const s of SCREENS.filter((x) => x.device === device)) {
      if (s.group !== group) {
        group = s.group;
        const h = document.createElement('h2');
        h.textContent = group.replace(/^\d+\.\s*/, '');
        $('#list').append(h);
      }
      const b = document.createElement('button');
      b.textContent = s.title;
      b.dataset.id = s.id;
      b.onclick = () => go(s.id);
      $('#list').append(b);
    }
  }
  document.querySelectorAll('#list button').forEach((b) => {
    if (b.dataset.id === base(current())) {
      b.setAttribute('aria-current', 'page');
      b.scrollIntoView({ block: 'nearest' });
    } else b.removeAttribute('aria-current');
  });
}

$('#back').onclick = () => back();
$('#restart').onclick = () => { if (!moving) { journal = newJournal(); start(START[device]); } };
$('#hints').onchange = (e) => frames.forEach((f) => post(f, { type: 'hints', on: e.target.checked }));
document.querySelectorAll('[data-device]').forEach((b) => {
  b.onclick = () => {
    if (moving || b.dataset.device === device) return;
    device = b.dataset.device;
    start(forDevice(current()));
  };
});
addEventListener('resize', layout);
start(START.phone);
