// Draws what falls and what shines as small tiles that repeat without a seam:
// three depths of rain, three of snow, and two groups of stars.
// Sizes and counts follow the app. Run: npm run weather
import { mkdirSync, writeFileSync } from "node:fs";
import { fileURLToPath } from "node:url";

const out = fileURLToPath(new URL("../src/assets/sky/", import.meta.url));
mkdirSync(out, { recursive: true });

/** Always the same numbers for the same seed, so that every run writes the same files. */
function dice(seed) {
  let state = seed >>> 0;
  return (from = 0, to = 1) => {
    state = (state + 0x6d2b79f5) >>> 0;
    let t = Math.imul(state ^ (state >>> 15), 1 | state);
    t = (t + Math.imul(t ^ (t >>> 7), 61 | t)) ^ t;
    return from + (((t ^ (t >>> 14)) >>> 0) / 4294967296) * (to - from);
  };
}

const n = (value) => String(Math.round(value * 10) / 10);

function write(name, width, height, body) {
  const svg = `<svg xmlns="http://www.w3.org/2000/svg" width="${width}" height="${height}" viewBox="0 0 ${width} ${height}">${body}</svg>\n`;
  writeFileSync(`${out}${name}.svg`, svg);
  console.log(`${name}.svg ${(svg.length / 1024).toFixed(1)} KB`);
}

/** Streaks in four strengths, so that one path carries many of them. */
function rain(name, { width, height, count, length, stroke, light, seed }) {
  const next = dice(seed);
  const paths = ["", "", "", ""];
  for (let i = 0; i < count; i++) {
    const x = next(stroke, width - stroke);
    const y = next(0, height);
    const long = next(...length);
    const group = Math.floor(next(0, 4));
    // What leaves the tile below comes in again above.
    for (const top of y + long > height ? [y, y - height] : [y]) {
      paths[group] += `M${n(x)} ${n(top)}v${n(long)}`;
    }
  }
  const body = paths
    .map((d, i) => `<path d="${d}" opacity="${n10(light[0] + ((light[1] - light[0]) * i) / 3)}"/>`)
    .join("");
  write(
    name,
    width,
    height,
    `<g fill="none" stroke="#e2eef2" stroke-width="${stroke}" stroke-linecap="round">${body}</g>`,
  );
}

const n10 = (value) => String(Math.round(value * 100) / 100);

function dots(name, { width, height, count, radius, light, color, seed, fall = 1, soft = false }) {
  const next = dice(seed);
  let body = "";
  for (let i = 0; i < count; i++) {
    const r = next(...radius);
    const x = next(0, width);
    const y = Math.pow(next(), fall) * height;
    const opacity = n10(next(...light));
    for (const dx of [0, x < r ? width : 0, x > width - r ? -width : 0].filter(unique)) {
      for (const dy of [0, y < r ? height : 0, y > height - r ? -height : 0].filter(unique)) {
        body += `<circle cx="${n(x + dx)}" cy="${n(y + dy)}" r="${n(r)}" opacity="${opacity}"/>`;
      }
    }
  }
  const paint = soft
    ? `<defs><radialGradient id="s"><stop offset=".25" stop-color="${color}"/><stop offset="1" stop-color="${color}" stop-opacity="0"/></radialGradient></defs><g fill="url(#s)">${body}</g>`
    : `<g fill="${color}">${body}</g>`;
  write(name, width, height, paint);
}

const unique = (value, index, all) => all.indexOf(value) === index;

rain("rain-far", { width: 220, height: 300, count: 130, length: [10, 22], stroke: 0.7, light: [0.16, 0.36], seed: 7 });
rain("rain-mid", { width: 290, height: 400, count: 52, length: [28, 58], stroke: 1.15, light: [0.22, 0.5], seed: 8 });
rain("rain-near", { width: 390, height: 560, count: 11, length: [80, 150], stroke: 2.4, light: [0.1, 0.22], seed: 9 });

dots("snow-far", {
  width: 240,
  height: 280,
  count: 90,
  radius: [0.6, 1.2],
  light: [0.35, 0.75],
  color: "#fff",
  seed: 11,
});
dots("snow-mid", {
  width: 600,
  height: 720,
  count: 130,
  radius: [1.6, 3],
  light: [0.5, 0.95],
  color: "#fff",
  seed: 12,
  soft: true,
});
dots("snow-near", {
  width: 940,
  height: 880,
  count: 54,
  radius: [4, 8],
  light: [0.4, 0.8],
  color: "#fff",
  seed: 13,
  soft: true,
});

dots("stars-a", {
  width: 560,
  height: 520,
  count: 46,
  radius: [0.5, 1.3],
  light: [0.35, 0.95],
  color: "#f4f2ff",
  seed: 21,
  fall: 1.3,
});
dots("stars-b", {
  width: 560,
  height: 520,
  count: 18,
  radius: [0.8, 1.7],
  light: [0.6, 1],
  color: "#fff",
  seed: 22,
  fall: 1.4,
});
