// Runs inside every screen: reports taps to the shell, applies state it sends back.
(() => {
  const send = (msg) => parent.postMessage({ dayli: true, ...msg }, '*');
  const text = (el) => (el.getAttribute('aria-label') || el.textContent).replace(/\s+/g, ' ').trim();

  // One color picker for pens and moods, laid out like Apple's (UIColorPickerViewController).
  const INK_COLOR = /^Ink color: /;
  const GRID = `FFFFFF EBEBEB D6D6D6 C2C2C2 ADADAD 999999 858585 707070 5C5C5C 474747 333333 000000
    00374A 011D57 11053B 2E063D 3C071B 5C0701 5A1C00 583300 563D00 666100 4F5504 263E0F
    004D65 012F7B 1A0A52 450D59 551029 831100 7B2900 7A4A00 785800 8D8602 6F760A 38571A
    016E8F 0042A9 2C0977 61187C 791A3D B51A00 AD3E00 A96800 A67B01 C4BC00 9BA50E 4E7A27
    008CB4 0056D6 371A94 7A219E 99244F E22400 DA5100 D38301 D19D01 F5EC00 C3D117 669D34
    00A1D8 0061FD 4D22B2 982ABC B92D5D FF4015 FF6A00 FFAB01 FCC700 FEFB41 D9EC37 76BB40
    01C7FC 3A87FD 5E30EB BE38F3 E63B7A FE6250 FE8648 FEB43F FECB3E FFF76B E4EF65 96D35F
    52D6FC 74A7FF 864FFD D357FE EE719E FF8C82 FEA57D FEC777 FED977 FFF994 EAF28F B1DD8B
    93E3FC A7C6FF B18CFE E292FE F4A4C0 FFB5AF FFC5AB FED9A8 FDE4A8 FFFBB9 F1F7B7 CDE8B5
    CBF0FF D2E2FE D8C9FE EFCAFE F9D3E0 FFDAD8 FFE2D6 FEECD4 FEF1D5 FDFBDD F6FADB DEEED4`
    .split(/\s+/).map((c) => '#' + c);
  const BRAND = [['Ink', '#1F3A40'], ['Orange', '#E8741F'], ['Teal', '#1B6B61']];
  const MOODS = [['Happy', '#F5B83C'], ['Upset', '#7A2B52'], ['Meh', '#B9A98C'], ['Tired', '#6C7FA3'], ['Content', '#5FB8A8']];
  const toHex = (rgb) => '#' + rgb.map((v) => Math.round(v).toString(16).padStart(2, '0')).join('').toUpperCase();
  const toRGB = (hex) => [1, 3, 5].map((i) => parseInt(hex.slice(i, i + 2), 16));

  function openPicker({ title, hex, onPick, onClose }) {
    const saved = window.__screen.state.protoMoods || MOODS;
    const swatch = ([name, c]) => `<button data-hex="${c}" aria-label="${name}" title="${name}" style="--c:${c}"></button>`;
    const dialog = document.createElement('dialog');
    dialog.className = 'proto-picker';
    dialog.setAttribute('aria-label', title);
    dialog.innerHTML = `
      <header><b></b><button class="close" aria-label="Close colors">
        <svg width="12" height="12" viewBox="0 0 12 12" stroke="currentColor" stroke-width="2.2" stroke-linecap="round" aria-hidden="true"><path d="M1 1l10 10M11 1L1 11"/></svg></button></header>
      <div class="tabs" role="group" aria-label="Picker style">
        ${['Grid', 'Spectrum', 'Sliders'].map((t) => `<button data-tab="${t}">${t}</button>`).join('')}</div>
      <div class="pane" data-pane="Grid"><div class="grid">${GRID.map((c) => swatch([c, c])).join('')}</div></div>
      <div class="pane" data-pane="Spectrum"><canvas width="336" height="280" role="img" aria-label="Color spectrum. Use Sliders to pick with the keyboard."></canvas><i class="dot"></i></div>
      <div class="pane" data-pane="Sliders">${['Red', 'Green', 'Blue'].map((c) =>
        `<label>${c}<output></output><input type="range" min="0" max="255" aria-label="${c}"></label>`).join('')}
        <label class="hex">Hex color<input type="text" maxlength="7" spellcheck="false"></label></div>
      <footer><span class="now"></span><div class="saved">${[...BRAND, ...saved].map(swatch).join('')}</div></footer>`;
    const q = (sel) => dialog.querySelector(sel);
    const qa = (sel) => [...dialog.querySelectorAll(sel)];
    q('b').textContent = title;
    const sliders = qa('input[type=range]');
    const canvas = q('canvas');
    const ctx = canvas.getContext('2d', { willReadFrequently: true });

    const mark = (value) => {
      hex = value.toUpperCase();
      const rgb = toRGB(hex);
      q('.now').style.background = hex;
      qa('[data-hex]').forEach((b) => b.setAttribute('aria-pressed', b.dataset.hex.toUpperCase() === hex));
      sliders.forEach((input, i) => {
        input.value = rgb[i];
        input.previousElementSibling.textContent = rgb[i];
        const ends = [0, 255].map((v) => toHex(rgb.map((c, n) => (n === i ? v : c))));
        input.style.background = `linear-gradient(to right, ${ends})`;
      });
      if (document.activeElement !== q('.hex input')) q('.hex input').value = hex;
    };
    const choose = (value) => { mark(value); onPick(hex); };

    qa('[data-hex]').forEach((b) => { b.onclick = () => choose(b.dataset.hex); });
    sliders.forEach((input) => { input.oninput = () => choose(toHex(sliders.map((s) => +s.value))); });
    q('.hex input').oninput = (e) => {
      const value = '#' + e.target.value.replace('#', '');
      if (/^#[0-9a-f]{6}$/i.test(value)) choose(value);
    };

    const across = ctx.createLinearGradient(0, 0, 336, 0);
    for (let i = 0; i <= 6; i++) across.addColorStop(i / 6, `hsl(${i * 60} 100% 50%)`);
    const down = ctx.createLinearGradient(0, 0, 0, 280);
    [[0, '#FFFF'], [0.5, '#FFF0'], [0.5, '#0000'], [1, '#000F']].forEach(([at, c]) => down.addColorStop(at, c));
    for (const fill of [across, down]) { ctx.fillStyle = fill; ctx.fillRect(0, 0, 336, 280); }
    const sample = (e) => {
      const box = canvas.getBoundingClientRect();
      const at = (v, size, max) => Math.max(0, Math.min(max - 1, Math.floor((v / size) * max)));
      const x = at(e.clientX - box.left, box.width, 336);
      const y = at(e.clientY - box.top, box.height, 280);
      Object.assign(q('.dot').style, { display: 'block', left: `${x}px`, top: `${y}px` });
      choose(toHex([...ctx.getImageData(x, y, 1, 1).data].slice(0, 3)));
    };
    canvas.onpointerdown = (e) => { canvas.setPointerCapture(e.pointerId); sample(e); };
    canvas.onpointermove = (e) => { if (e.buttons) sample(e); };

    const showTab = (name) => {
      qa('[data-tab]').forEach((b) => b.setAttribute('aria-pressed', b.dataset.tab === name));
      qa('[data-pane]').forEach((p) => { p.hidden = p.dataset.pane !== name; });
    };
    qa('[data-tab]').forEach((b) => { b.onclick = () => showTab(b.dataset.tab); });
    q('.close').onclick = () => dialog.close();
    dialog.onclick = (e) => { if (e.target === dialog) dialog.close(); };
    dialog.onclose = () => { dialog.remove(); onClose?.(); };
    document.body.append(dialog);
    showTab('Grid');
    mark(hex);
    dialog.showModal();
  }

  function pickInk(button) {
    openPicker({
      title: 'Colors',
      hex: window.__screen.state.pkInk,
      onPick: (hex) => window.__screen.setState({ pkInk: hex, pkOpen: false }),
      onClose: () => button.focus(),
    });
  }

  window.protoPicker = openPicker; // the rebuilt screens in app/ use the same picker

  function pickCover(button) {
    openPicker({
      title: 'Custom color',
      hex: window.__screen.state.custom || '#F58A3C',
      onPick: (hex) => window.__screen.setState({ custom: hex }),
      onClose: () => button.focus(),
    });
  }

  // Swiping sideways turns the month's page: drag, or two fingers on a trackpad.
  let from = null;
  let swiped = false;
  const still = (e) => !document.documentElement.classList.contains('in-month') ||
    e.target.closest?.('.proto-picker, .noswipe, [data-pad], input, textarea, select, .sheet, .menu');
  addEventListener('pointerdown', (e) => { swiped = false; from = still(e) ? null : [e.clientX, e.clientY]; });
  addEventListener('pointerup', (e) => {
    if (!from) return;
    const [dx, dy] = [e.clientX - from[0], e.clientY - from[1]];
    from = null;
    if (Math.abs(dx) > 60 && Math.abs(dx) > 2 * Math.abs(dy)) { swiped = true; send({ type: 'swipe', by: dx < 0 ? 1 : -1 }); }
  });
  let wheeled = 0;
  let quiet = 0;
  addEventListener('wheel', (e) => {
    if (still(e) || Math.abs(e.deltaX) < Math.abs(e.deltaY)) return;
    const now = Date.now();
    if (now - quiet > 250) wheeled = 0; // a new gesture
    quiet = now;
    if (wheeled === null) return;
    wheeled += e.deltaX;
    if (Math.abs(wheeled) > 80) { send({ type: 'swipe', by: Math.sign(wheeled) }); wheeled = null; }
  }, { passive: true });

  // A design page inside a month: its bar takes the month's color and the
  // notebook's name, and the shell's page strip covers the drawn one.
  function joinMonth({ hex, text: color, back }) {
    document.documentElement.classList.add('in-month');
    const link = document.querySelector('a[aria-label^="Back to"]');
    const bar = link?.parentElement.parentElement;
    if (!bar) return;
    bar.classList.add('proto-bar');
    Object.assign(bar.style, { background: hex, color });
    link.lastChild.textContent = back;
    link.setAttribute('aria-label', 'Back to ' + back);
  }

  addEventListener('click', (e) => {
    if (swiped) { swiped = false; e.preventDefault(); e.stopImmediatePropagation(); return; }
    const custom = e.target.closest?.('label')?.querySelector('input[type=color]');
    if (custom) { e.preventDefault(); return pickCover(custom); }
    const el = e.target.closest?.('a[href], button');
    if (!el) return;
    const pick = el.tagName === 'BUTTON' && !el.closest('.proto-picker') &&
      INK_COLOR.test(text(el)) && pickInk;
    if (pick) {
      e.preventDefault();
      e.stopImmediatePropagation();
      return pick(el);
    }
    if (el.tagName === 'A') {
      e.preventDefault();
      e.stopImmediatePropagation();
      const state = window.__screen ? JSON.parse(JSON.stringify(window.__screen.state || {})) : {};
      send({ type: 'link', href: el.getAttribute('href'), label: text(el), state });
    } else if (el.dataset.protoDead) {
      send({ type: 'dead', label: text(el) });
    }
  }, true);

  addEventListener('message', (e) => {
    if (e.source !== parent || !e.data?.dayli) return;
    if (e.data.type === 'apply' && window.__screen) {
      const next = {};
      for (const [k, v] of Object.entries(e.data.state)) {
        next[k] = Array.isArray(v) || typeof v !== 'object' ? v : { ...window.__screen.state[k], ...v };
      }
      window.__screen.setState(next);
    }
    if (e.data.type === 'month') joinMonth(e.data);
    if (e.data.type === 'hints') document.documentElement.classList.toggle('proto-hints', e.data.on);
  });

  const css = document.createElement('style');
  css.textContent = `
    .proto-picker { box-sizing: border-box; width: 368px; margin: auto auto 16px; padding: 12px 16px 16px; border: 0; border-radius: 26px; background: #F2F2F7; color: #1C1C1E; font: 500 15px -apple-system, system-ui, sans-serif }
    .proto-picker::backdrop { background: rgba(0,0,0,.2) }
    .proto-picker button { font: inherit; color: inherit; border: 0; padding: 0; cursor: pointer }
    .proto-picker header { display: flex; align-items: center; justify-content: center; height: 44px; position: relative }
    .proto-picker b { font-size: 17px; font-weight: 600 }
    .proto-picker .close { position: absolute; right: -8px; width: 44px; height: 44px; background: radial-gradient(#E3E3E8 15px, transparent 15.5px) }
    .proto-picker .tabs { display: flex; margin: 4px 0 14px; padding: 2px; border-radius: 9px; background: #E3E3E8 }
    .proto-picker .tabs button { flex: 1; height: 32px; border-radius: 7px; background: none }
    .proto-picker .tabs [aria-pressed=true] { background: #FFF; font-weight: 600; box-shadow: 0 1px 4px rgba(0,0,0,.15) }
    .proto-picker .pane { height: 280px; position: relative }
    .proto-picker .grid { display: grid; grid-template-columns: repeat(12, 28px); border-radius: 10px; overflow: hidden }
    .proto-picker .grid button { height: 28px; background: var(--c) }
    .proto-picker .grid [aria-pressed=true] { box-shadow: inset 0 0 0 3px #FFF, inset 0 0 0 4px rgba(0,0,0,.35) }
    .proto-picker canvas { display: block; border-radius: 10px; touch-action: none; cursor: crosshair }
    .proto-picker .dot { display: none; position: absolute; width: 26px; height: 26px; margin: -13px; box-sizing: border-box; border: 3px solid #FFF; border-radius: 13px; box-shadow: 0 1px 5px rgba(0,0,0,.4); pointer-events: none }
    .proto-picker label { display: flex; flex-wrap: wrap; justify-content: space-between; align-items: center; margin-bottom: 14px; font-size: 13px; color: #55555A }
    .proto-picker input[type=range] { appearance: none; -webkit-appearance: none; width: 100%; height: 32px; margin: 6px 0 0; border-radius: 16px; cursor: pointer }
    .proto-picker input[type=range]::-webkit-slider-thumb { -webkit-appearance: none; width: 30px; height: 30px; border-radius: 15px; border: 3px solid #FFF; background: transparent; box-shadow: 0 1px 5px rgba(0,0,0,.4) }
    .proto-picker .hex input { width: 110px; height: 36px; box-sizing: border-box; border: 0; border-radius: 8px; padding: 0 10px; font: inherit; font-size: 15px; color: #1C1C1E }
    .proto-picker footer { display: flex; align-items: center; gap: 14px; margin-top: 14px; padding-top: 14px; border-top: 1px solid #D1D1D6 }
    .proto-picker .now { width: 64px; height: 64px; flex: none; border-radius: 12px; border: 1px solid rgba(0,0,0,.1); box-sizing: border-box }
    .proto-picker .saved { display: grid; grid-template-columns: repeat(5, 44px); flex: 1; justify-content: space-between }
    .proto-picker .saved button { height: 36px; background: none }
    .proto-picker .saved button::before { content: ''; display: block; width: 28px; height: 28px; margin: auto; border-radius: 14px; background: var(--c) }
    .proto-picker .saved [aria-pressed=true]::before { box-shadow: 0 0 0 2px #F2F2F7, 0 0 0 4px #0A84FF }
    .proto-bar a, .proto-bar button { color: inherit !important }
    .in-month nav[aria-label^="Pages in"] { visibility: hidden }
    ::-webkit-scrollbar { width: 0; height: 0 }
    .proto-hints a[href], .proto-hints button:not([data-proto-dead]) { box-shadow: 0 0 0 2px #0A84FF !important }`;
  document.head.append(css);

  // Ready once the design has rendered.
  const started = Date.now();
  const timer = setInterval(() => {
    if (window.__screen || Date.now() - started > 8000) {
      clearInterval(timer);
      requestAnimationFrame(() => send({ type: 'ready', ok: !!window.__screen }));
    }
  }, 30);
})();
