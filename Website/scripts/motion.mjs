// Writes src/styles/frog.css: when the frog blinks, lifts his finger and breathes.
// The steps are those of the app; the moments lie unevenly in one round, so that they never look counted.
// Run: npm run motion
import { writeFileSync } from "node:fs";

const ROUND = 23;
const BLINKS = [1.6, 7.1, 7.42, 13.3, 18.2];
const LIFT = 9.4;
const BREATH = 14.6;

const half = [
  [0, 0.05],
  [0.12, 0.19],
];
const closed = [[0.05, 0.12]];
/** The frog with the stopwatch drums twice from the little finger to the first, then rests. */
const DRUM_ROUND = 7;
const SECOND_ROLL = 0.52;
const drum = [0, SECOND_ROLL]
  .flatMap((start) => [
    [start, 0],
    [start + 0.095, 0.5],
    [start + 0.19, 1],
    [start + 0.245, 0.75],
    [start + 0.3, 0],
  ])
  .map(
    ([time, up]) =>
      `  ${Math.round((time / DRUM_ROUND) * 1e5) / 1e3}% {\n    transform: rotate(calc(var(--turn) * ${up}));\n  }`,
  )
  .join("\n");

/** Finger pictures 1 to 5: up slowly, down with a tap. */
const lift = {
  1: [[0, 0.05]],
  2: [
    [0.05, 0.1],
    [0.4, 0.44],
  ],
  3: [[0.1, 0.15]],
  4: [
    [0.15, 0.21],
    [0.36, 0.4],
  ],
  5: [[0.21, 0.36]],
};

const percent = (time) => `${Math.round((time / ROUND) * 1e5) / 1e3}%`;

function shown(name, spans, { inverted = false } = {}) {
  const [on, off] = inverted ? [0, 1] : [1, 0];
  const steps = [[0, off]];
  for (const [from, to] of spans) steps.push([from, on], [to, off]);
  const body = steps.map(([time, value]) => `  ${percent(time)} {\n    opacity: ${value};\n  }`).join("\n");
  return `@keyframes ${name} {\n${body}\n}`;
}

const each = (spans) => BLINKS.flatMap((start) => spans.map(([a, b]) => [start + a, start + b]));
const once = (spans) => spans.map(([a, b]) => [LIFT + a, LIFT + b]);

const css = `/* Written by scripts/motion.mjs. Change it there. */
.frog:not(.on-edge) {
  position: relative;
}
.frog {
  display: block;
  aspect-ratio: 848 / 256;
}
.frog img {
  position: absolute;
  max-width: none;
}
.frog-waiting {
  aspect-ratio: 474 / 653;
}
.frog-body {
  position: absolute;
  inset: 0;
  transform-origin: 50% 73%;
  animation: frog-breath ${ROUND}s ease-in-out infinite;
}
.frog-open,
.frog-half,
.frog-closed,
.frog-finger {
  opacity: 0;
  animation: var(--when) ${ROUND}s step-end infinite;
}
.frog-open {
  opacity: 1;
  --when: frog-open;
}
.frog-half {
  --when: frog-half;
}
.frog-closed {
  --when: frog-closed;
}
.frog-finger-0 {
  opacity: 1;
  --when: frog-finger-0;
}
${Object.keys(lift)
  .map((i) => `.frog-finger-${i} {\n  --when: frog-finger-${i};\n}`)
  .join("\n")}

/* Tapped, he answers with a blink. */
.is-tapped .frog-open {
  animation: frog-tap-open 0.19s step-end;
}
.is-tapped .frog-half {
  animation: frog-tap-half 0.19s step-end;
}
.is-tapped .frog-closed {
  animation: frog-tap-closed 0.19s step-end;
}
@keyframes frog-tap-open {
  0% {
    opacity: 0;
  }
}
@keyframes frog-tap-half {
  0% {
    opacity: 1;
  }
  26% {
    opacity: 0;
  }
  63% {
    opacity: 1;
  }
}
@keyframes frog-tap-closed {
  26% {
    opacity: 1;
  }
  63% {
    opacity: 0;
  }
}

@keyframes frog-breath {
  ${percent(BREATH)} {
    transform: none;
  }
  ${percent(BREATH + 1.3)} {
    transform: scale(1.004, 1.018);
  }
  ${percent(BREATH + 2.6)} {
    transform: none;
  }
}
${shown("frog-open", each([[0, 0.19]]), { inverted: true })}
${shown("frog-half", each(half))}
${shown("frog-closed", each(closed))}
${shown("frog-finger-0", [[LIFT, LIFT + 0.44]], { inverted: true })}
${Object.entries(lift)
  .map(([i, spans]) => shown(`frog-finger-${i}`, once(spans)))
  .join("\n")}

.waiting-finger {
  animation: frog-drum ${DRUM_ROUND}s linear calc(2s + var(--late)) infinite;
}
@keyframes frog-drum {
${drum}
}

:root[data-still] .frog * {
  animation-play-state: paused;
}
@media (prefers-reduced-motion: reduce) {
  .frog * {
    animation: none !important;
  }
}
`;
writeFileSync(new URL("../src/styles/frog.css", import.meta.url), css);
console.log("frog.css written");
