import { cp, mkdir, readFile, rm, writeFile } from "node:fs/promises";
import { dirname, extname } from "node:path";
import { fileURLToPath } from "node:url";

const root = new URL("../", import.meta.url);
const dist = new URL("dist/", root);
const ssr = new URL(".ssr/", root);
const { routes, render, prepare, fill, sitemap, robots } = await import(new URL("render.js", ssr));

// Pictures that only server-rendered components import are emitted by the server build alone.
await cp(new URL("assets/", ssr), new URL("assets/", dist), {
  recursive: true,
  force: false,
  filter: (source) => ![".js", ".map", ".css"].includes(extname(source)),
}).catch((error) => {
  if (error.code !== "ENOENT") throw error;
});

// Read once, before the home page is written over it.
const template = await readFile(new URL("index.html", dist), "utf8");

for (const route of routes) {
  const page = render(route);
  const path = route.path.endsWith("/") ? `${route.path}index.html` : route.path;
  const file = new URL(`.${path}`, dist);
  await mkdir(dirname(fileURLToPath(file)), { recursive: true });
  await writeFile(file, fill(prepare(template, page.hasScript), page));
}

await writeFile(new URL("sitemap.xml", dist), sitemap());
await writeFile(new URL("robots.txt", dist), robots());
await rm(ssr, { recursive: true, force: true });

console.log(`prerendered ${routes.length} pages`);
