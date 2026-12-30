// Says what is still missing before the site may be published: `npm run ready`. It fails while something is open,
// so it is the command a web host should build with: a page with a gap in it can then not go live.
// It also fails on a link that leads nowhere, and on Apple's devices and store badge before the app can be downloaded.
import { existsSync, readFileSync, readdirSync, statSync } from "node:fs";
import { basename } from "node:path";

const open = new Set();
const files = readdirSync("dist", { recursive: true });
const pages = files.filter((file) => file.endsWith(".html"));
// Asked of the switch and not of the build, so that a picture which should not be there is noticed.
const isInStore = /IS_IN_STORE = true as boolean;/.test(readFileSync("src/lib/site.ts", "utf8"));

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
if (!isInStore) {
  const devices = readdirSync("src/assets/app").filter((file) => /^(phone|ipad)-/.test(file));
  for (const file of files)
    if (devices.some((device) => basename(file).startsWith(device.replace(/\.webp$/, "-"))))
      open.add(`${file}: shows a device of Apple, which waits for the release`);
  for (const file of files)
    if (basename(file).startsWith("badge-")) open.add(`${file}: is Apple's store badge, which waits for the release`);
}
for (const lang of ["en", "cs"]) {
  const kind = isInStore ? "" : "screen-";
  for (const file of [
    ...["today", "days", "places", "night"].flatMap((film) => [
      `${kind}phone-${film}-${lang}.webp`,
      `film-${film}-${lang}.mp4`,
    ]),
    ...["blue", "gold", "chart"].map((page) => `${kind}ipad-${page}-${lang}.webp`),
  ])
    if (!existsSync(`src/assets/app/${file}`)) open.add(`${file}: see scripts/devices.py`);
  if (!existsSync(`public/og-${lang}.jpg`)) open.add(`picture og-${lang}.jpg: npm run sharing`);
}

const list = (lines) => [...lines].map((line) => `- ${line}`).join("\n");
if (open.size === 0) console.log("Nothing is open.");
else {
  console.error(`Still open, do not publish:\n${list(open)}`);
  process.exitCode = 1;
}
