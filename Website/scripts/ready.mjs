// Says what is still missing before the site may be published: `npm run ready`. It fails while something is open,
// so it is the command a web host should build with: a page with a gap in it can then not go live.
import { existsSync, readFileSync, readdirSync } from "node:fs";

const open = new Set();
const pages = readdirSync("dist", { recursive: true }).filter((file) => file.endsWith(".html"));
for (const file of pages) {
  for (const [, name] of readFileSync(`dist/${file}`, "utf8").matchAll(/data-open="([^"]+)"/g))
    open.add(`${name}: write it into src/lib/facts.ts`);
}
for (const lang of ["en", "cs"]) {
  for (const film of ["today", "days", "places", "night"])
    for (const file of [`phone-${film}-${lang}.webp`, `film-${film}-${lang}.mp4`])
      if (!existsSync(`src/assets/app/${file}`)) open.add(`${file}: see scripts/devices.py`);
  for (const page of ["blue", "gold", "chart"])
    if (!existsSync(`src/assets/app/ipad-${page}-${lang}.webp`))
      open.add(`ipad-${page}-${lang}.webp: see scripts/devices.py`);
  if (!existsSync(`public/og-${lang}.jpg`)) open.add(`picture og-${lang}.jpg: npm run sharing`);
}

const list = (lines) => [...lines].map((line) => `- ${line}`).join("\n");
if (open.size === 0) console.log("Nothing is open.");
else {
  console.error(`Still open, do not publish:\n${list(open)}`);
  process.exitCode = 1;
}
