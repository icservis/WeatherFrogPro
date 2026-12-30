// Says what is still missing before the site may be published: `npm run ready`. It fails while something is open,
// so it is the command a web host should build with: a page with a gap in it can then not go live.
// It also fails on a link that leads nowhere, and on parts of the home page in a site without one.
import { existsSync, readFileSync, readdirSync, statSync } from "node:fs";
import { basename } from "node:path";

const open = new Set();
const files = readdirSync("dist", { recursive: true });
const pages = files.filter((file) => file.endsWith(".html"));
// Asked of the switch and not of the build, so that a home page which should not be there is noticed.
const hasHome = /IS_IN_STORE: boolean = true;/.test(readFileSync("src/lib/site.ts", "utf8"));

const isFile = (path) => existsSync(path) && statSync(path).isFile();
const leadsSomewhere = (address) => {
  const path = `dist${address.split(/[?#]/)[0]}`;
  return isFile(path) || isFile(`${path.replace(/\/$/, "")}/index.html`);
};

for (const file of pages) {
  const html = readFileSync(`dist/${file}`, "utf8");
  for (const [, name] of html.matchAll(/data-open="([^"]+)"/g)) open.add(`${name}: write it into src/lib/facts.ts`);

  // React writes some names with capitals, such as srcSet, which HTML does not mind.
  const addresses = [...html.matchAll(/\s(href|src|srcset|imagesrcset|poster)="([^"]*)"/gi)].flatMap(
    ([, key, value]) =>
      key.toLowerCase().endsWith("srcset") ? value.split(",").map((part) => part.trim().split(/\s+/)[0]) : [value],
  );
  for (const [, address] of html.matchAll(/http-equiv="refresh" content="\d+; url=([^"]*)"/g)) addresses.push(address);
  for (const address of addresses) {
    const isMissing = address.startsWith("#")
      ? !html.includes(`id="${address.slice(1)}"`)
      : address.startsWith("/") && !leadsSomewhere(address);
    if (isMissing) open.add(`${address} in ${file}: leads nowhere`);
  }
}
if (!hasHome)
  for (const file of files)
    if (file.endsWith(".js") || /^(i?phone|ipad|film)-/i.test(basename(file)))
      open.add(`${file}: belongs to the home page, which is not out yet`);
for (const lang of ["en", "cs"]) {
  if (hasHome) {
    for (const film of ["today", "days", "places", "night"])
      for (const file of [`phone-${film}-${lang}.webp`, `film-${film}-${lang}.mp4`])
        if (!existsSync(`src/assets/app/${file}`)) open.add(`${file}: see scripts/devices.py`);
    for (const page of ["blue", "gold", "chart"])
      if (!existsSync(`src/assets/app/ipad-${page}-${lang}.webp`))
        open.add(`ipad-${page}-${lang}.webp: see scripts/devices.py`);
  }
  if (!existsSync(`public/og-${lang}.jpg`)) open.add(`picture og-${lang}.jpg: npm run sharing`);
}

const list = (lines) => [...lines].map((line) => `- ${line}`).join("\n");
if (open.size === 0) console.log("Nothing is open.");
else {
  console.error(`Still open, do not publish:\n${list(open)}`);
  process.exitCode = 1;
}
