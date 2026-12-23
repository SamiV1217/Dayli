// Building blocks for the pages in pages.js: icons, sheets' chrome, drawing pads, banners.
const S = { app: null, route: '', sheet: null, draft: null, ui: {}, tool: { kind: 'pen', color: '#1C1C1E' }, undo: [] };
const send = (msg) => parent.postMessage({ dayli: true, ...msg }, '*');
const esc = (s) => String(s ?? '').replace(/[&<>"]/g, (c) => ({ '&': '&amp;', '<': '&lt;', '>': '&gt;', '"': '&quot;' }[c]));
const clone = (v) => JSON.parse(JSON.stringify(v));

const INKS = [['Black', '#1C1C1E'], ['Brown', '#7A4A12'], ['Red', '#B3141C'], ['Pink', '#E0409F'], ['Orange', '#CC7000'], ['Light green', '#759A00'],
  ['Green', '#1D6B2A'], ['Teal', '#009688'], ['Light blue', '#1E90D6'], ['Blue', '#1D338F'], ['Purple', '#6B3FA0']];
const WEEKDAY_COLORS = ['#F2B8C6', '#F4A58A', '#F6C56F', '#D7E27A', '#8CCBF0', '#9DB4F0', '#BBA6EE'];

const ICONS = {
  back: '<path d="M15 5l-7 7 7 7"/>', close: '<path d="M6 6l12 12M18 6L6 18"/>', check: '<path d="M5 12.5l4.5 4.5L19 7.5"/>',
  minus: '<circle cx="12" cy="12" r="9" fill="currentColor"/><path d="M8 12h8" stroke="#FFF"/>', less: '<path d="M5 12h14"/>',
  plus: '<path d="M12 5v14M5 12h14"/>', pencil: '<path d="M4 20l1-4L16.5 4.5a2 2 0 013 3L8 19z"/>', undo: '<path d="M8 5L4 9l4 4M4 9h10a5 5 0 010 10h-3"/>',
  gear: '<circle cx="12" cy="12" r="3.2"/><path d="M12 3v2.6M12 18.4V21M3 12h2.6M18.4 12H21M5.6 5.6l1.9 1.9M16.5 16.5l1.9 1.9M18.4 5.6l-1.9 1.9M7.5 16.5l-1.9 1.9"/>',
  palette: '<path d="M12 3a9 9 0 100 18c1.4 0 2-.9 2-1.8 0-1.4-1.2-1.6-1.2-2.8 0-1 .8-1.6 1.8-1.6H17a4 4 0 004-4c0-4-4-7.8-9-7.8z"/><path d="M7.5 11h.01M10 7h.01M15 7.5h.01"/>',
  goals: '<circle cx="12" cy="12" r="8.5"/><circle cx="12" cy="12" r="4.5"/><circle cx="12" cy="12" r=".6"/>',
  gift: '<path d="M4 11h16v9H4zM3 7h18v4H3zM12 7v13M12 7S9 2.500 7 4.500 12 7 12 7s3-4.500 5-2.500S12 7 12 7"/>',
  grid: '<path d="M4 4h16v16H4zM4 9.300h16M4 14.700h16M9.300 4v16M14.700 4v16"/>', drag: '<path d="M5 9h14M5 15h14"/>', chevron: '<path d="M9 5l7 7-7 7"/>', trash: '<path d="M5 7h14M10 7V4h4v3M7 7l1 13h8l1-13"/>',
};
const icon = (name, size = 24) => `<svg width="${size}" height="${size}" viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="2.2" stroke-linecap="round" stroke-linejoin="round" aria-hidden="true">${ICONS[name]}</svg>`;
// A button. `act` names a function in ACTS; `v` is passed to it.
const btn = (act, html, { v = '', cls = '', label = '', on, style = '', off } = {}) =>
  `<button data-act="${act}" data-v="${esc(v)}" class="${cls}"${label ? ` aria-label="${esc(label)}"` : ''}${on === undefined ? '' : ` aria-pressed="${!!on}"`}${style ? ` style="${style}"` : ''}${off ? ' disabled' : ''}>${html}</button>`;
const iconBtn = (act, name, label, cls = 'icon') => btn(act, icon(name), { label, cls });
const field = (bind, value, placeholder, extra = '') => `<input data-bind="${bind}" value="${esc(value)}" placeholder="${esc(placeholder)}" aria-label="${esc(placeholder)}" ${extra}>`;
const segmented = (act, options, value) => `<div class="segmented" role="group">${options.map(([v, label]) => btn(act, label, { v, on: v === value })).join('')}</div>`;
const swatchDot = (hex, size = 26) => `<i class="dot" style="background:${hex};width:${size}px;height:${size}px"></i>`;

function bar({ back, title = '', hex, actions = '', editing, save = '' }) {
  const colors = hex ? `background:${hex};color:${textOn(hex)}` : '';
  return `<header class="bar" style="${colors}">
    <div>${editing ? iconBtn('discard', 'close', 'Discard changes') : back ? btn('back', icon('back', 20) + `<span>${esc(back)}</span>`, { cls: 'backlink', label: 'Back to ' + back }) : ''}</div>
    <h1>${esc(title)}</h1>
    <div>${editing ? iconBtn('saveDraft', 'check', save, 'icon done') : actions}</div></header>`;
}

// ---- Drawing: strokes are { c: color, w: width, o: opacity, p: [x, y, ...] } ----
const strokePath = (s) => 'M' + s.p.map((v, i) => (i % 2 ? v + ' ' : v + ',')).join('L').replace(/,L/g, ',').trim();
const strokeSVG = (s) => `<path d="${strokePath(s)}" stroke="${s.c}" stroke-width="${s.w}" stroke-opacity="${s.o || 1}" fill="none" stroke-linecap="round" stroke-linejoin="round"/>`;
const artSVG = (strokes, [w, h], cls = 'art') => `<svg class="${cls}" viewBox="0 0 ${w} ${h}" aria-hidden="true">${strokes.map(strokeSVG).join('')}</svg>`;
const pad = (path, strokes, [w, h], under = '') =>
  `<svg class="pad" data-pad="${path}" viewBox="0 0 ${w} ${h}" role="img" aria-label="Drawing area">${under}<g>${strokes.map(strokeSVG).join('')}</g></svg>`;
const TOOLS = { pen: ['Pen', 3.5, 1], marker: ['Marker', 14, 0.45], pencil: ['Pencil', 2, 0.7], eraser: ['Eraser', 0, 0] };
function toolPicker() {
  const tool = (kind) => btn('tool', `<svg width="26" height="52" viewBox="0 0 26 52" aria-hidden="true">${kind === 'eraser'
    ? '<path d="M5 52V20h16v32z" fill="#FFF" stroke="#C7C7CC"/><path d="M5 22v-8a8 8 0 0116 0v8z" fill="#F2A7B5"/>'
    : `<path d="M5 52V22l${kind === 'marker' ? '4-10h8l4 10' : '8-18 8 18'}v30z" fill="#FFF" stroke="#C7C7CC"/><path d="${kind === 'marker' ? 'M9 13l1-7h6l1 7z' : 'M10.500 10L13 4l2.500 6z'}" fill="${S.tool.color}"/><path d="M5 30h16v5H5z" fill="${S.tool.color}" fill-opacity="${TOOLS[kind][2]}"/>`}</svg>`,
  { v: kind, label: TOOLS[kind][0], on: S.tool.kind === kind });
  return `<div class="tools noswipe" role="group" aria-label="Drawing tools">
    ${iconBtn('undo', 'undo', 'Undo')}<div class="pens">${Object.keys(TOOLS).map(tool).join('')}</div>
    <div class="colors">${['#1C1C1E', '#1D338F', '#1D6B2A', '#F5B83C', '#B3141C'].map((c) => btn('toolColor', swatchDot(c, 24), { v: c, label: 'Color ' + c, on: S.tool.color === c })).join('')}
    ${btn('toolCustom', '<i class="dot wheel"></i>', { label: 'More colors', on: false })}</div></div>`;
}
const at = (path) => path.split('.').reduce((o, k) => o[k], S);
let live = null;
addEventListener('pointerdown', (e) => {
  const svg = e.target.closest?.('[data-pad]');
  if (!svg) return;
  e.preventDefault();
  const inverse = svg.getScreenCTM().inverse();
  const strokes = at(svg.dataset.pad);
  live = { svg, strokes, inverse, id: e.pointerId };
  if (S.tool.kind !== 'eraser') {
    const [, w, o] = TOOLS[S.tool.kind];
    live.stroke = { c: S.tool.color, w, o, p: [] };
    S.undo.push([strokes, [...strokes]]);
    strokes.push(live.stroke);
    live.path = document.createElementNS('http://www.w3.org/2000/svg', 'path');
    svg.querySelector('g:last-of-type').append(live.path);
  }
  draw(e);
});
addEventListener('pointermove', (e) => { if (live?.id === e.pointerId) draw(e); });
for (const type of ['pointerup', 'pointercancel']) addEventListener(type, (e) => { if (live?.id === e.pointerId) { live = null; render(); } });
function draw(e) {
  const pt = new DOMPoint(e.clientX, e.clientY).matrixTransform(live.inverse);
  const [x, y] = [pt.x, pt.y].map((v) => Math.round(v * 10) / 10);
  if (live.stroke) {
    if (!live.stroke.p.length) live.stroke.p.push(x, y);
    live.stroke.p.push(x, y);
    live.path.outerHTML = strokeSVG(live.stroke);
    live.path = live.svg.querySelector('g:last-of-type').lastChild;
    return;
  }
  // Erases whole strokes, like PencilKit's object eraser.
  const hit = live.strokes.findIndex((s) => { for (let i = 0; i < s.p.length; i += 2) if (Math.hypot(s.p[i] - x, s.p[i + 1] - y) < 12) return true; return false; });
  if (hit < 0) return;
  S.undo.push([live.strokes, [...live.strokes]]);
  live.strokes.splice(hit, 1);
  live.svg.querySelector('g:last-of-type').children[hit].remove();
}

// ---- Tracker banners, after HandDrawn.swift: wobbly, the same way every time ----
const BANNERS = [['swallowtail', 'Swallowtail'], ['flag', 'Flag'], ['scroll', 'Scroll'], ['tape', 'Tape'], ['underline', 'Underline']];
const ART_BANNER = [600, 180];
function wobble(text) {
  let s = [...text].reduce((h, c) => ((h ^ c.charCodeAt(0)) * 16777619) >>> 0, 2166136261) % 2147483646 + 1;
  return (amount) => { s = (s * 48271) % 2147483647; return ((s / 2147483647) * 2 - 1) * amount; };
}
function bannerPath(style, w, h, j) {
  const P = (x, y) => `${x + j(2)} ${y + j(2)}`;
  const bow = (y) => `Q${w / 2 + j(20)} ${y + j(4)} `;
  if (style === 'flag') return `M${P(0, 0)}${bow(0)}${P(w - 30, 0)}L${P(w, h / 2)}L${P(w - 30, h)}${bow(h)}${P(0, h)}Z`;
  if (style === 'scroll') return `M${P(20, 0)}${bow(0)}${P(w - 20, 0)}Q${P(w, h / 2)} ${P(w - 20, h)}${bow(h)}${P(20, h)}Q${P(0, h / 2)} ${P(20, 0)}Z`;
  if (style === 'tape') {
    const n = Math.max(3, Math.floor(h / 9));
    let d = `M5 0L${w - 5} 0`;
    for (let i = 1; i <= n; i++) d += `L${w - (i % 2 ? 0 : 5) + j(1.5)} ${(h * i) / n}`;
    for (let i = 0; i <= n; i++) d += `L${(i % 2 ? 0 : 5) + j(1.5)} ${h - (h * i) / n}`;
    return d + 'Z';
  }
  return `M${P(0, 0)}${bow(0)}${P(w, 0)}L${P(w - 18, h / 2)}L${P(w, h)}${bow(h)}${P(0, h)}L${P(18, h / 2)}Z`;
}
function squiggle(w, h, waves, j) {
  let d = '';
  for (let i = 0; i <= 48; i++) d += `${i ? 'L' : 'M'}${((i / 48) * w).toFixed(1)} ${(h / 2 + Math.sin((i / 48) * waves * Math.PI * 2) * h * 0.35 + j(h * 0.08)).toFixed(1)}`;
  return d;
}
function banner({ id, name, hexes, style, art }, compact) {
  if (style === 'drawn' && art?.length) return `<div class="banner drawn" role="img" aria-label="${esc(name)}">${artSVG(art, ART_BANNER)}</div>`;
  const kind = style === 'drawn' ? 'swallowtail' : style;
  return `<div class="banner ${kind}${compact ? ' compact' : ''}" data-banner="${kind}" data-seed="${esc(id)}" data-fill="${hexes[1]}"><b>${esc(name)}</b><i></i><i></i></div>`;
}
// The shapes depend on the text's size, so they're drawn once it is on screen.
function drawBanners() {
  document.querySelectorAll('[data-banner]').forEach((el) => {
    const { banner: kind, seed, fill } = el.dataset;
    const [w, h] = [el.offsetWidth, el.offsetHeight];
    const line = el.classList.contains('compact') ? 1.5 : 2.5;
    const j = wobble(seed);
    if (kind !== 'underline') el.insertAdjacentHTML('afterbegin', `<svg class="shape" width="${w}" height="${h}" aria-hidden="true"><path d="${bannerPath(kind, w, h, j)}" fill="${fill}" stroke="#1F3A40" stroke-width="${line}" stroke-linejoin="round"/></svg>`);
    el.querySelectorAll('i').forEach((i, n) => {
      i.innerHTML = `<svg width="${i.offsetWidth}" height="${i.offsetHeight}" aria-hidden="true"><path d="${squiggle(i.offsetWidth, i.offsetHeight, n ? 5 : 7, j)}" fill="none" stroke="#1F3A40" stroke-opacity="${n ? 0.7 : 1}" stroke-width="${n ? line * 0.8 : line}" stroke-linecap="round" stroke-linejoin="round"/></svg>`;
    });
  });
}

// ---- Trace guides and the printed cover (CoverArt.swift), in the 358 x 676 page ----
const wave = (y) => `M8 ${y}` + [...Array(8)].map((_, i) => `Q${8 + i * 18 + 9} ${y + (i % 2 ? 12 : -12)} ${8 + i * 18 + 18} ${y}`).join('');
const GUIDES = {
  off: ['No guide', []],
  sunAndVine: ['Sun and vine', [['M62 38a18 18 0 1036 0a18 18 0 10-36 0M80 10V4M80 66v6M50 38h-6M110 38h6', '#E8741F'], ['M30 106Q32 68 58 44M38 82Q19 82 19 64Q38 64 38 82', '#1B6B61']]],
  moon: ['Moon', [['M96 14C62 30 86 80 120 58C92 58 80 30 96 14', '#1F3A40'], ['M30 30v10M25 35h10M126 84v8M122 88h8', '#E8741F']]],
  waves: ['Waves', [[wave(56), '#1B6B61'], [wave(84), '#5FB8A8']]],
  leaves: ['Leaves', [['M80 106Q83 66 80 26', '#1B6B61'], ['M80 80Q46 80 44 52Q80 52 80 80M80 60Q114 60 116 32Q80 32 80 60', '#5FB8A8']]],
};
const guidePaths = (g) => GUIDES[g][1].map(([d, c]) => `<path d="${d}" stroke="${c}" stroke-width="3" fill="none" stroke-linecap="round" stroke-linejoin="round"/>`).join('');
const COVER = [358, 676];
const LETTERING = { script: "700 52px 'Dancing Script'", handwritten: '600 60px Caveat', print: '700 40px Quicksand' };
function coverPrint(cover, monthName, guide = 'off') {
  const title = cover.title.trim() || monthName;
  // Long titles shrink to fit the page's width.
  const text = cover.lettering === 'drawn' ? '' : `<text x="179" y="102" text-anchor="middle" fill="#1F3A40" style="font:${LETTERING[cover.lettering]}"${title.length > 13 ? ' textLength="310" lengthAdjust="spacingAndGlyphs"' : ''}>${esc(title)}</text>`;
  return `<g transform="translate(54 210) scale(1.5625)" opacity=".35">${guidePaths(guide)}</g>${text}`;
}

// ---- Writing in pen colors (contenteditable) ----
const inkBar = () => `<div class="inks noswipe" role="group" aria-label="Text color">${INKS.map(([name, hex]) =>
  btn('ink', `<i style="background:${hex}">${icon('check', 16)}</i>`, { v: hex, label: name, on: (S.ui.ink || INKS[0][1]) === hex })).join('')}</div>`;
const writing = (bind, html, placeholder) => `<div class="writing noswipe" contenteditable="true" role="textbox" aria-multiline="true" aria-label="${esc(placeholder)}" data-rich="${bind}" data-placeholder="${esc(placeholder)}">${html}</div>`;
const plain = (html) => { const d = document.createElement('div'); d.innerHTML = html; return d.textContent.trim(); };
function applyInk() {
  document.execCommand('styleWithCSS', false, false);
  document.execCommand('foreColor', false, S.ui.ink || INKS[0][1]);
}
