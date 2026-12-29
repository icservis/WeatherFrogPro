// Says what is still missing before the site may be published: `npm run ready`. It fails while something is open,
// so it is the command a web host should build with: a page with a gap in it can then not go live.
import { existsSync, readFileSync, readdirSync } from "node:fs";

const open = new Set();
const pages = readdirSync("dist", { recursive: true }).filter((file) => file.endsWith(".html"));
for (const file of pages) {
  for (const [, name] of readFileSync(`dist/${file}`, "utf8").matchAll(/data-open="([^"]+)"/g))
    open.add(`${name}: write it into src/lib/facts.ts`);
}
const later = [];
for (const lang of ["en", "cs"]) {
  for (const shot of ["today", "day", "places", "ipad"])
    if (!existsSync(`src/assets/app/${shot}-${lang}-light.webp`))
      open.add(`picture ${shot}-${lang}: see scripts/pictures.py`);
  if (!existsSync(`public/og-${lang}.jpg`)) open.add(`picture og-${lang}.jpg: npm run sharing`);
  // The page is whole without it.
  if (!existsSync(`src/assets/app/mac-${lang}-light.webp`)) later.push(`picture mac-${lang}: see scripts/pictures.py`);
}

const list = (lines) => [...lines].map((line) => `- ${line}`).join("\n");
if (later.length > 0) console.log(`Can come later:\n${list(later)}`);
if (open.size === 0) console.log("Nothing is open.");
else {
  console.error(`Still open, do not publish:\n${list(open)}`);
  process.exitCode = 1;
}
