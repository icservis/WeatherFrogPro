import { existsSync, readFileSync, statSync } from "node:fs";
import type { ServerResponse } from "node:http";
import { join, resolve } from "node:path";
import { defineConfig, type Connect, type Plugin } from "vite";
import react from "@vitejs/plugin-react";
import tailwindcss from "@tailwindcss/vite";

// What the dev server uses of src/render.tsx, which `ssrLoadModule` loads.
interface ServerEntry {
  routeFor(pathname: string): { path: string };
  render(route: { path: string }): { html: string; head: string; lang: string; hasScript: boolean };
  prepare(template: string, hasScript: boolean): string;
  fill(template: string, page: ReturnType<ServerEntry["render"]>): string;
}

const isFile = (path: string) => existsSync(path) && statSync(path).isFile();

const pathnameOf = (req: Connect.IncomingMessage) => {
  const [pathname] = (req.originalUrl ?? req.url ?? "/").split("?");
  try {
    return decodeURIComponent(pathname);
  } catch {
    return pathname;
  }
};

const redirect = (res: ServerResponse, location: string) => {
  res.writeHead(301, { Location: location });
  res.end();
};

function pages(): Plugin {
  return {
    name: "weatherfrog:pages",

    // Dev: every page is rendered on the server, on each request.
    configureServer(server) {
      // The browser never loads what only the server renders, so nothing would hot-replace it.
      const source = resolve(server.config.root, "src");
      server.watcher.on("change", (file) => {
        if (!file.startsWith(source) || file.endsWith(".css")) return;
        const { moduleGraph, hot } = server.environments.client;
        // "asset" entries are files that are only watched (Tailwind scans them), not loaded.
        const loaded = [...(moduleGraph.getModulesByFile(file) ?? [])].some((module) => module.type !== "asset");
        if (!loaded) hot.send({ type: "full-reload" });
      });

      return () => {
        server.middlewares.use(async (req, res, next) => {
          const pathname = pathnameOf(req);
          const extension = /\.[^./]*$/.exec(pathname)?.[0];
          if ((req.method !== "GET" && req.method !== "HEAD") || (extension && extension !== ".html")) return next();
          try {
            const entry = (await server.ssrLoadModule("/src/render.tsx")) as ServerEntry;
            const wanted = pathname.replace(/\/index\.html$/, "/");
            const route = entry.routeFor(wanted);
            const found = route.path === wanted;
            if (!found && entry.routeFor(`${wanted}/`).path === `${wanted}/`) return redirect(res, `${wanted}/`);

            const page = entry.render(route);
            const raw = readFileSync(resolve(server.config.root, "index.html"), "utf8");
            // Stripped before the transform, so that Vite's own hot-reload scripts stay on every page.
            const template = await server.transformIndexHtml(route.path, entry.prepare(raw, page.hasScript));
            res.writeHead(found ? 200 : 404, { "Content-Type": "text/html; charset=utf-8" });
            res.end(entry.fill(template, page));
          } catch (error) {
            server.ssrFixStacktrace(error as Error);
            next(error);
          }
        });
      };
    },

    // Preview: behave like a static host, with 404.html for unknown paths.
    configurePreviewServer(server) {
      const dist = resolve(server.config.root, server.config.build.outDir);
      return () => {
        server.middlewares.use((req, res, next) => {
          // By now Vite has turned a directory address into its index.html.
          const pathname = (req.url ?? "/").split("?")[0];
          if (isFile(join(dist, pathname))) return next();
          if (isFile(join(dist, pathname, "index.html"))) return redirect(res, `${pathname}/`);
          res.writeHead(404, { "Content-Type": "text/html; charset=utf-8" });
          res.end(readFileSync(join(dist, "404.html")));
        });
      };
    },
  };
}

export default defineConfig(({ isPreview }) => ({
  appType: isPreview ? "mpa" : "custom",
  plugins: [react(), tailwindcss(), pages()],
  build: { ssrEmitAssets: true },
}));
