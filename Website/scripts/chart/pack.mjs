// Makes what the page needs of what `paint.sh` has painted: small pictures, and one file with where things stand.
// Usage: node scripts/chart/pack.mjs <the folder given to paint.sh>. Needs cwebp.
import { execFileSync } from "node:child_process";
import { mkdirSync, readFileSync, writeFileSync } from "node:fs";
import { join } from "node:path";
import { fileURLToPath } from "node:url";

const from = join(process.argv[2], "out");
const at = (path) => fileURLToPath(new URL(path, import.meta.url));
const pictures = at("../../src/assets/chart/");
const weather = JSON.parse(readFileSync(at("weather.json"), "utf8"));
const stands = JSON.parse(readFileSync(join(from, "stands.json"), "utf8"));

mkdirSync(pictures, { recursive: true });
const pack = (name, ...how) =>
  execFileSync("cwebp", ["-quiet", "-m", "6", ...how, join(from, `${name}.png`), "-o", join(pictures, `${name}.webp`)]);
// The app paints more level ground after the last hour than any window of the page shows.
stands.phone.width = 1240;
for (const kind of ["wide", "phone"]) {
  const crop = ["-crop", "0", "0", `${2 * stands[kind].width}`, `${2 * stands[kind].height}`];
  for (const theme of ["light", "dark"]) {
    pack(`${kind}-${theme}-ground`, "-q", "84", "-sharp_yuv", ...crop);
    pack(`${kind}-${theme}-line`, "-q", "80", "-alpha_q", "80", "-sharp_yuv", ...crop);
  }
}
pack("frog-shadow", "-q", "50", "-alpha_q", "60");

const round = (value, digits = 1) => Number(value.toFixed(digits));
/** The same in both appearances is written once. */
const pair = (light, dark) => (light === dark ? light : `light-dark(${light}, ${dark})`);
const luminance = (hex) =>
  [0.2126, 0.7152, 0.0722].reduce((sum, weight, i) => {
    const part = parseInt(hex.slice(1 + 2 * i, 3 + 2 * i), 16) / 255;
    return sum + weight * (part <= 0.04045 ? part / 12.92 : ((part + 0.055) / 1.055) ** 2.4);
  }, 0);

function drawing(kind) {
  const own = stands[kind];
  const { light, dark } = own.themes;
  const words = (names, i) => [names[i].text, round(names[i].x), pair(names[i].ink, dark.en[i].ink)];
  return {
    ...Object.fromEntries(
      ["width", "height", "first", "hour", "hours", "rain", "rainRoom", "wind"].map((key) => [key, round(own[key], 3)]),
    ),
    heights: own.heights.map((y) => round(y)),
    figures: own.figures.map(({ text, x, y }) => [round(x), round(y), Number(text.replace("−", "-").replace("°", ""))]),
    // The first one is the running hour.
    labels: own.labels.slice(1).map(({ text, x }) => [round(x), Number(text)]),
    dry: own.dry.map((x) => round(x)),
    bars: own.bars.map((bar) => bar.map((value) => round(value))),
    sums: own.sums.map(({ text, x, y }) => [round(x), round(y), text.split(/\s/)[0]]),
    signs: own.symbols.map(({ slot, name, x, y }, i) => {
      const [day, night] = [light.symbols[i], dark.symbols[i]];
      return {
        slot,
        name,
        x: round(x),
        y: round(y),
        cloud: pair(day.cloud, night.cloud),
        drop: pair(day.drop, night.drop),
        shade: [round(day.shade, 2), round(night.shade, 2)],
      };
    }),
    winds: own.winds.map(({ x, arrow, turn }) => [round((x + arrow) / 2), turn % 360]),
    days:
      kind === "wide"
        ? // The last one is the title.
          Object.fromEntries(
            ["en", "cs"].map((lang) => [lang, light[lang].slice(0, -1).map((_, i) => words(light[lang], i))]),
          )
        : Object.fromEntries(
            Object.entries(stands.days).map(([lang, days]) => [
              lang.slice(0, 2),
              days.map(({ text, from, to }) => [text, round(from), round(to)]),
            ]),
          ),
  };
}

const { light, dark } = stands.wide.themes;
const chart = {
  hours: weather.map((hour, i) => ({
    ...hour,
    dot: light.dots[i],
    ring: pair(light.rings[i], dark.rings[i]),
    light: light.lights[i],
    // As bright at every hour: the light of the day is lighter than that of the moon.
    halo: round(Math.min(0.36 / luminance(light.lights[i]), 0.75), 2),
  })),
  // Under the frog on the wide one: the words of the hour that is read.
  wide: { ...drawing("wide"), reading: round(stands.reading) },
  phone: drawing("phone"),
};
writeFileSync(at("../../src/lib/chart.json"), `${JSON.stringify(chart)}\n`);
