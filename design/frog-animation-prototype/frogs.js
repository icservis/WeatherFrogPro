// Live animation of the original WeatherFrog paintings. Every pixel of the frog comes from the 2013 art;
// this file only cuts, slides and turns layers. Coordinates are those of the original images.
const Frogs = (() => {
  const still = matchMedia('(prefers-reduced-motion:reduce)').matches;
  const load = f => { const i = new Image(); i.src = 'img/' + f; return i; };
  const IMG = { open: load('open2.webp'), close: load('close2.webp'), watch: load('watch.webp'), hand: load('hand.webp'), small: load('small.webp'), fl: load('footl.webp'), fr: load('footr.webp'), sit: load('sit.webp'), f1: load('f1.webp'), f2: load('f2.webp'), f3: load('f3.webp'), f4: load('f4.webp'), f5: load('f5.webp'), lidl: load('lidl.webp'), lidr: load('lidr.webp') };
  // Each eye: outline as an ellipse and the seam where the painted lids meet.
  const EYES = [{ x: 237.4, y: 38, rx: 27, ry: 31, s: [[209, 36.5], [230, 30.5], [264, 41.5]] }, { x: 392, y: 38, rx: 28, ry: 31, s: [[365, 41.5], [398, 30.5], [421, 36.5]] }];
  const MOOD = { sun: { o: 1, look: 1 }, rain: { o: .74, look: 1 }, frost: { o: .5, look: 0 }, night: { o: .36, look: 0 }, stale: { o: 0, look: 0 } };
  const ease = t => t < 0 ? 0 : t > 1 ? 1 : t * t * (3 - 2 * t);
  const blink = (t, every, off = 0) => { const p = (t + off) % every; return p < .09 ? 1 - ease(p / .09) : p < .15 ? 0 : p < .36 ? ease((p - .15) / .21) : 1; };

  const lens = (c, e, o) => {              // the visible part of the eye between the two lids
    const n = 18, up = [], lo = [], grow = o > .97 ? 5 : 0;
    const seam = x => { const [a, b, d] = e.s, u = (x - a[0]) / (d[0] - a[0]), m = (b[0] - a[0]) / (d[0] - a[0]); const k = (b[1] - a[1] * (1 - m) - d[1] * m) / (m * (1 - m)); return a[1] * (1 - u) + d[1] * u + k * u * (1 - u); };
    for (let i = 0; i <= n; i++) {
      const x = e.x - e.rx - grow + (2 * (e.rx + grow)) * i / n, q = Math.sqrt(Math.max(0, 1 - ((x - e.x) / (e.rx + grow)) ** 2)) * (e.ry + grow), m = Math.min(e.y + q, Math.max(e.y - q, seam(x)));
      up.push([x, m + (e.y - q - m) * o]); lo.push([x, m + (e.y + q - m) * o]);
    }
    c.beginPath(); up.forEach((p, i) => i ? c.lineTo(...p) : c.moveTo(...p)); lo.reverse().forEach(p => c.lineTo(...p)); c.closePath();
    return [up, lo];
  };

  // The frog on the branch. o: 0 closed, 1 wide open.
  const branch = (c, t, st) => {
    const m = MOOD[st.mood] || MOOD.sun, slow = st.mood == 'stale' || st.mood == 'night';
    let b = m.o ? blink(t, slow ? 6.5 : 4.3, st.seed) : 1;
    let drop = -1;
    if (st.mood == 'rain' && st.fx) { drop = (t - (st.t0 ?? -1.2)) % 3.6; if (drop > .55 && drop < .95) b = Math.min(b, drop < .64 ? 1 - ease((drop - .55) / .09) : ease((drop - .7) / .25)); }
    if (st.tap && t - st.tap < .4) b = Math.min(b, blink(t - st.tap, 9));
    st.o += (m.o - st.o) * (still ? 1 : .12);
    const o = Math.max(0, Math.min(1, st.o * b)), g = Math.floor((t + st.seed) / 2.7) % 5;
    const tx = m.look ? [0, 0, -2.6, 2.6, 0][g] : 0, ty = drop >= 0 && drop < .55 ? -1.6 : 0;
    st.gx += (tx - st.gx) * .16; st.gy += (ty - st.gy) * .2;
    const br = Math.sin(t * (slow ? 1.25 : 2.1)), k = 1 + (slow ? .022 : .014) * br, sh = st.mood == 'frost' ? Math.sin(t * 46) * .55 * (Math.sin(t * 1.7) > .1 ? 1 : 0) : 0, Y = 88;
    const d = (im, x, y, w, h, dx = 0, dy = 0) => c.drawImage(im, x * 2, y * 2, w * 2, h * 2, x + dx, y + dy, w, h);
    d(IMG.close, 0, 0, 205, 173); d(IMG.close, 430, 0, 210, 173); d(IMG.close, 204.5, Y - .5, 226, 85.5);
    c.save(); c.translate(sh, Y * (1 - k)); c.scale(1, k);
    d(IMG.close, 204.5, 0, 226, Y + .5);
    if (o > .015) for (const e of EYES) {
      c.save(); const [up, lo] = lens(c, e, o); c.clip(); d(IMG.open, 204, 0, 228, Y, o < .99 ? st.gx : st.gx * .5, st.gy); c.restore();
      if (o < .97) { c.lineWidth = 1.5; c.strokeStyle = 'rgba(2,52,20,.75)'; for (const l of [up, lo]) { c.beginPath(); l.slice(3, -3).forEach((p, i) => i ? c.lineTo(...p) : c.moveTo(...p)); c.stroke(); } }
    }
    c.restore();
    if (!st.fx) return;
    if (drop >= 0) {
      c.fillStyle = '#bfe6f7';
      if (drop < .55) { const y = -70 + 112 * (drop / .55) ** 2; c.beginPath(); c.moveTo(315, y - 13); c.quadraticCurveTo(322, y - 1, 315, y); c.quadraticCurveTo(308, y - 1, 315, y - 13); c.fill(); c.beginPath(); c.arc(315, y - 3, 3.7, 0, 7); c.fill(); }
      else if (drop < 1) { const u = (drop - .55) / .45; c.globalAlpha = 1 - u; for (const v of [-1, -.45, .45, 1]) { c.beginPath(); c.arc(315 + v * 34 * u, 42 - 62 * u * (1 - Math.abs(v) * .3) + 82 * u * u, 2.7 * (1 - u * .5), 0, 7); c.fill(); } c.globalAlpha = 1; }
    }
    if (st.mood == 'frost') for (const v of [-1, 1]) for (let i = 0; i < 4; i++) {   // breath from both nostrils, rising between the eyes
      const u = still ? .25 + i * .15 : (t * .4 + i * .09) % 1, x = 314 + v * (13 + u * 9), y = 50 - u * 62, r = 5 + u * 13, a = .5 * Math.sin(Math.min(1, u * 1.15) * Math.PI);
      if (a <= 0) continue; const g = c.createRadialGradient(x, y, 0, x, y, r); g.addColorStop(0, `rgba(255,255,255,${a})`); g.addColorStop(1, 'rgba(255,255,255,0)'); c.fillStyle = g; c.beginPath(); c.arc(x, y, r, 0, 7); c.fill();
    }
    if (st.mood == 'stale') { c.fillStyle = '#fff'; for (let i = 0; i < 3; i++) { const u = still ? .3 + i * .22 : (t * .23 + i / 3) % 1; c.globalAlpha = Math.sin(u * Math.PI); c.font = `600 ${13 + u * 17}px Fredoka,sans-serif`; c.fillText('z', 424 + u * 46 + Math.sin(u * 7) * 5, 22 - u * 62); } c.globalAlpha = 1; }
  };

  // The waiting frog: both hands of the watch turn, a foot taps, the fingers drum, the eyes blink.
  // Fingers: position in the image, knuckle to turn around, how far they lift. Order is little finger last.
  const FINGERS = [['f1', 312, 357, 430, 369, .13], ['f2', 319, 369, 428, 379, .155], ['f3', 357, 384, 446, 391, .17], ['f4', 395, 395, 468, 402, .2]];
  const LIDS = [['lidl', 157, 143, 212, 204, 51.5, 59.5, .27, 0], ['lidr', 365, 145, 413.5, 201, 48, 55.5, -.25, 1]];
  const lift = u => u <= 0 || u >= .3 ? 0 : u < .19 ? ease(u / .19) : 1 - ((u - .19) / .11) ** 2;   // up gently, down with a tap
  const watch = (c, t, st) => {
    const s = still ? 4 : Math.floor(t) + ease((t % 1) / .16), tap = p => { const u = (t + p) % 1.6; return u < .9 ? Math.abs(Math.sin(u / .9 * Math.PI * 2)) : 0; };
    const foot = (im, x, px, py, a) => { c.save(); c.translate(px, py); c.rotate(still ? 0 : a); c.drawImage(im, x - px, 800 - py); c.restore(); };
    foot(IMG.fl, 80, 232, 832, 0); foot(IMG.fr, 480, 505, 830, -tap(0) * .17);
    c.drawImage(IMG.watch, 0, 0);
    const turn = (im, cx, cy, a, px, py, k) => { c.save(); c.translate(cx, cy); c.rotate(a); c.scale(k, k); c.drawImage(im, 300 - px, 430 - py); c.restore(); };
    turn(IMG.small, 324.5, 695.5, s / 30 * 2 * Math.PI, 327, 700, .8);
    turn(IMG.hand, 355.5, 627, s / 60 * 2 * Math.PI - .16, 348, 646, .84);
    // Two rolls from the little finger to the first, then a pause. A tap starts a roll at once.
    const since = st.tap ? t - st.tap : 9, w = since < 1.1 ? since : (t + .4) % 3.2, own = since < 1.1;
    const swing = ([n, x, y, px, py, a], r) => { c.save(); c.translate(px, py); c.rotate(still ? 0 : a * r); c.drawImage(IMG[n], x - px, y - py); c.restore(); };
    FINGERS.forEach((f, i) => { const u = w - (3 - i) * .1; swing(f, Math.max(lift(u), lift(u - .52)) * (own ? 1.15 : 1)); });
    const k = (t + 1.2) % 4.8; swing(['f5', 203, 266, 219, 328, .075], Math.max(lift(k), lift(k - .34)));
    const b = still ? 1 : Math.min(blink(t, 3.7, 2.1), t % 11 > 3 ? 1 : blink(t, 11, 9.3), since < .4 ? blink(since, 9) : 1);
    if (b < .985) for (const [n, x, y, cx, cy, rx, ry, a, e] of LIDS) {
      const E = EYES[e], base = c.getTransform(), local = () => { c.translate(cx, cy); c.rotate(a); c.scale(rx / E.rx, ry / E.ry); c.translate(-E.x, -E.y); };
      c.save(); local(); const [up, lo] = lens(c, E, b); c.rect(E.x + 90, E.y - 90, -180, 180); c.clip('evenodd'); c.setTransform(base); c.drawImage(IMG[n], x, y); c.restore();
      if (b > .03) { c.save(); local(); c.lineWidth = 1.1; c.strokeStyle = 'rgba(20,66,8,.8)'; for (const l of [up, lo]) { c.beginPath(); l.slice(2, -2).forEach((p, i) => i ? c.lineTo(...p) : c.moveTo(...p)); c.stroke(); } c.restore(); }
    }
  };

  // The crouching frog: the throat swells, the painted lids of the branch frog are fitted over its eyes.
  const N = 26, sit = (c, t, st) => {
    const W = 420, H = 280, im = IMG.sit, q = still ? 0 : Math.max(Math.max(0, Math.sin(t * 2.3)) ** 1.5, st.tap && t - st.tap < .62 ? 1.7 * Math.abs(Math.sin((t - st.tap) / .62 * Math.PI * 2)) ** .8 : 0), b = blink(t, 3.9, 1), cx = 222, cy = 157, rx = 66, ry = 46;
    c.drawImage(im, 0, 0, W, H);
    if (q > .01) { c.save(); for (let i = N; i > 0; i--) { const r = i / N, k = 1 + .085 * q * (1 - r * r) ** 2; c.beginPath(); c.ellipse(cx, cy, rx * r, ry * r, -.12, 0, 7); c.save(); c.clip(); c.translate(cx, cy); c.scale(k, k); c.drawImage(im, -cx, -cy, W, H); c.restore(); } c.restore(); }
    if (b < .99) for (const [x, y, w, h, a, e] of [[163.5, 72, 25.5, 30, .12, 0], [309.5, 58, 20, 30, -.2, 1]]) {
      const E = EYES[e]; c.save(); c.translate(x, y); c.rotate(a);
      c.beginPath(); c.ellipse(0, 0, w, h, 0, 0, 7); c.clip();
      const vis = h * b; c.beginPath(); c.rect(-w, -h, 2 * w, h - vis + 1.5); c.rect(-w, vis - 1.5, 2 * w, h - vis + 2); c.clip();
      const f = 1.16; c.drawImage(IMG.close, (E.x - E.rx) * 2, (E.y - E.ry) * 2, E.rx * 4, E.ry * 4, -w * f, -h * f, 2 * w * f, 2 * h * f); c.restore();
    }
  };

  const KIND = { branch: { w: 640, h: 173, f: branch }, head: { w: 216, h: 92, ox: 206, f: branch }, watch: { w: 610, h: 840, ox: 78, oy: 118, f: watch }, sit: { w: 420, h: 280, f: sit } };
  const all = new Set();
  const io = new IntersectionObserver(l => l.forEach(e => e.target.frog.on = e.isIntersecting), { rootMargin: '80px' });
  const paint = (s, t) => {
    const K = KIND[s.kind], c = s.el.getContext('2d'), W = s.el.clientWidth; if (!W) return;
    const r = Math.min(2, devicePixelRatio || 1), top = s.top, w = Math.round(W * r), h = Math.round(W * r * (K.h + top) / K.w);
    if (s.el.width != w || s.el.height != h) { s.el.width = w; s.el.height = h; }
    c.setTransform(1, 0, 0, 1, 0, 0); c.clearRect(0, 0, w, h); const k = w / K.w; c.setTransform(k, 0, 0, k, -(K.ox || 0) * k, (top - (K.oy || 0)) * k); c.imageSmoothingQuality = 'high'; K.f(c, s.pose ?? t, s);
  };
  const add = (el, kind, mood = 'sun', o = {}) => {
    const K = KIND[kind], s = { el, kind, mood, on: true, top: o.top || 0, fx: !!o.fx, seed: o.seed ?? all.size * 1.37, pose: o.pose, o: MOOD[mood].o, gx: 0, gy: 0 };
    el.style.aspectRatio = K.w + '/' + (K.h + s.top); el.frog = s; all.add(s); io.observe(el); return s;
  };
  let last = 0; const at = +new URLSearchParams(location.search).get('t');
  const loop = ms => { if (still || at || ms - last > 30) { last = ms; for (const s of all) if (s.on || still || at) try { paint(s, at || (still ? 1 : ms / 1000)); } catch (e) { all.delete(s); console.warn('Frog stopped:', s.kind, e); } } if (!still && !at) requestAnimationFrame(loop); };
  const start = () => { loop(100); if (still || at) for (const e of ['resize']) addEventListener(e, () => loop(1e9)); };
  Promise.all(Object.values(IMG).map(i => i.decode().catch(() => 0))).then(start);
  return { add, redraw: () => (still || at) && loop(1e9) };
})();
