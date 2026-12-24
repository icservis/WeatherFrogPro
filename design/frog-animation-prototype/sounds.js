// Tiny sounds for the frog, made in code: no audio files, nothing plays by itself, only after a tap.
const Sounds = (() => {
  let ctx, out, on = true;
  const env = (c, d, t, a, peak, len) => { const g = c.createGain(); g.gain.setValueAtTime(0.0001, t); g.gain.exponentialRampToValueAtTime(peak, t + a); g.gain.exponentialRampToValueAtTime(0.0001, t + len); g.connect(d); return g; };
  const tone = (c, d, t, f0, f1, len, peak, type = 'sine') => { const o = c.createOscillator(); o.type = type; o.frequency.setValueAtTime(f0, t); o.frequency.exponentialRampToValueAtTime(f1, t + len * .7); o.connect(env(c, d, t, .006, peak, len)); o.start(t); o.stop(t + len + .02); };
  const noise = (c, d, t, len, f, q, peak, a = .004) => { const b = c.createBuffer(1, Math.ceil(c.sampleRate * len), c.sampleRate), x = b.getChannelData(0); for (let i = 0; i < x.length; i++) x[i] = Math.random() * 2 - 1; const s = c.createBufferSource(), p = c.createBiquadFilter(); s.buffer = b; p.type = 'bandpass'; p.frequency.value = f; p.Q.value = q; s.connect(p); p.connect(env(c, d, t, a, peak, len)); s.start(t); };
  const kvak = (c, d, t, len, peak) => {            // one croak: a buzzing throat through two mouth resonances
    const o = c.createOscillator(), g = env(c, d, t, .02, peak, len); o.type = 'sawtooth'; o.frequency.setValueAtTime(74, t); o.frequency.linearRampToValueAtTime(96, t + len * .4); o.frequency.linearRampToValueAtTime(66, t + len);
    for (const [f, q, k] of [[620, 5, 1], [1500, 7, .5]]) { const p = c.createBiquadFilter(), v = c.createGain(); p.type = 'bandpass'; p.frequency.value = f; p.Q.value = q; v.gain.value = k; o.connect(p); p.connect(v); v.connect(g); } o.start(t); o.stop(t + len + .02);
  };
  const VOICE = {
    sun: (c, d, t) => { tone(c, d, t, 660, 680, .16, .035); tone(c, d, t + .09, 990, 1000, .24, .03); },
    rain: (c, d, t) => { tone(c, d, t, 620, 1500, .085, .06); tone(c, d, t + .05, 1100, 1900, .06, .02); },
    frost: (c, d, t) => [2637, 3520, 3136].forEach((f, i) => tone(c, d, t + i * .08, f, f, .34, .014)),
    night: (c, d, t) => { for (const k of [0, .3]) for (let i = 0; i < 3; i++) tone(c, d, t + k + i * .042, 4200, 4350, .034, .013); },
    stale: (c, d, t) => { noise(c, d, t, .75, 260, 1.6, .16, .4); noise(c, d, t + .95, .7, 420, 1.2, .07, .12); },
    croak: (c, d, t) => { kvak(c, d, t, .2, .2); kvak(c, d, t + .27, .26, .24); },
    tick: (c, d, t) => { for (let i = 0; i < 3; i++) { noise(c, d, t + i, .03, i % 2 ? 2600 : 3200, 6, .11, .001); } },
    blink: (c, d, t) => { tone(c, d, t, 420, 300, .06, .04); tone(c, d, t + .2, 380, 520, .06, .03); }
  };
  const LEVEL = { sun: 1.7, rain: 1.6, frost: 1.8, night: 2.8, stale: 2.3, croak: 2.6, tick: 3.6, blink: 2.3 };   // evened out by measurement, all still quiet
  const play = (name, delay = 0) => {
    if (!on) return; const AC = window.AudioContext || window.webkitAudioContext; if (!AC) return;
    if (!ctx) { ctx = new AC(); }
    if (out) { out.gain.setTargetAtTime(0, ctx.currentTime, .015); }   // a new tap replaces the last sound
    out = ctx.createGain(); out.gain.value = LEVEL[name]; out.connect(ctx.destination); const o = out;
    ctx.resume().then(() => VOICE[name](ctx, o, ctx.currentTime + .02 + delay)).catch(() => 0);
  };
  return { play, VOICE, LEVEL, get on() { return on; }, toggle() { on = !on; if (!on && out) out.gain.setTargetAtTime(0, ctx.currentTime, .01); return on; } };
})();
