// Says what is still missing before the site may be published: `npm run ready`. Fails while something is open.
import { existsSync, readFileSync, readdirSync } from "node:fs";

const open = new Set();
const pages = readdirSync("dist", { recursive: true }).filter((file) => file.endsWith(".html"));
for (const file of pages) {
  for (const [, name] of readFileSync(`dist/${file}`, "utf8").matchAll(/data-open="([^"]+)"/g))
    open.add(`${name}: write it into src/lib/facts.ts`);
}
for (const lang of ["en", "cs"]) {
  for (const shot of ["today", "day", "places", "ipad", "mac"])
    if (!existsSync(`src/assets/app/${shot}-${lang}-light.webp`))
      open.add(`picture ${shot}-${lang}: see scripts/pictures.py`);
  if (!existsSync(`public/og-${lang}.jpg`)) open.add(`picture og-${lang}.jpg: npm run sharing`);
}

if (open.size === 0) console.log("Nothing is open.");
else {
  console.error(`Still open:\n${[...open].map((line) => `- ${line}`).join("\n")}`);
  process.exitCode = 1;
}
