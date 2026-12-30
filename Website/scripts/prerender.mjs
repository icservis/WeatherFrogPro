import { cp, mkdir, readFile, readdir, rm, writeFile } from "node:fs/promises";
import { dirname, extname } from "node:path";
import { fileURLToPath } from "node:url";

const root = new URL("../", import.meta.url);
const dist = new URL("dist/", root);
const ssr = new URL(".ssr/", root);
const { routes, render, prepare, fill, forwards, sitemap, robots, domain } = await import(new URL("render.js", ssr));

// Pictures that only server-rendered components import are emitted by the server build alone.
await cp(new URL("assets/", ssr), new URL("assets/", dist), {
  recursive: true,
  force: false,
  filter: (source) => ![".js", ".map", ".css"].includes(extname(source)),
}).catch((error) => {
  if (error.code !== "ENOENT") throw error;
});

// The font that every page needs at once. Without this the words would jump when they arrive.
const fonts = (await readdir(new URL("assets/", dist)))
  .filter((file) => /^geist-latin-wght-normal.*\.woff2$/.test(file))
  .map((file) => `<link rel="preload" href="/assets/${file}" as="font" type="font/woff2" crossorigin />\n    `);

// Read once, before the home page is written over it.
const template = (await readFile(new URL("index.html", dist), "utf8")).replace(
  '<link rel="icon"',
  `${fonts.join("")}<link rel="icon"`,
);

const written = [];
async function write(address, html) {
  const path = address.endsWith("/") ? `${address}index.html` : address;
  const file = new URL(`.${path}`, dist);
  await mkdir(dirname(fileURLToPath(file)), { recursive: true });
  await writeFile(file, html);
  written.push(html);
}

for (const route of routes) {
  const page = render(route);
  await write(route.path, fill(prepare(template, page.hasScript), page));
}
const onward = forwards();
for (const { path, html } of onward) await write(path, html);

// Only what a page asks for stays in assets. Without the home page this takes Apple's pictures of devices out.
const assets = new URL("assets/", dist);
const files = await readdir(assets);
const asked = new Set();
const texts = [...written];
// The list grows while it is read: styles and scripts name further files.
for (const text of texts) {
  // A name followed by a slash is a folder in the source, not a file that is asked for.
  for (const [, name] of text.matchAll(/\/assets\/([\w.-]+)(?![\w./-])/g)) {
    if (asked.has(name)) continue;
    if (!files.includes(name)) throw new Error(`a page asks for assets/${name}, which is not there`);
    asked.add(name);
    if (/\.(css|js)$/.test(name)) texts.push(await readFile(new URL(name, assets), "utf8"));
  }
}
const unused = files.filter((name) => !asked.has(name));
for (const name of unused) await rm(new URL(name, assets));

await writeFile(new URL("sitemap.xml", dist), sitemap());
await writeFile(new URL("robots.txt", dist), robots());
// For GitHub Pages, if a branch holds the finished files: the domain, and "serve them as they are".
await writeFile(new URL("CNAME", dist), domain());
await writeFile(new URL(".nojekyll", dist), "");
await rm(ssr, { recursive: true, force: true });

console.log(`prerendered ${routes.length} pages and ${onward.length} forwards, left out ${unused.length} unused files`);
