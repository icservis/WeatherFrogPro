import { StrictMode, type ReactNode } from "react";
import { renderToString } from "react-dom/server";
import { head } from "./lib/head";
import { SKY_OF, type Lang, type PageId, type Route } from "./lib/site";
import { Home } from "./pages/Home";
import { NotFound } from "./pages/NotFound";
import { TextPage } from "./pages/TextPage";

export { domain, forwards, robots, sitemap } from "./lib/head";
export { routeFor, routes } from "./lib/site";

const PAGES: Record<PageId, (lang: Lang) => ReactNode> = {
  home: (lang) => <Home lang={lang} />,
  privacy: (lang) => <TextPage page="privacy" lang={lang} />,
  support: (lang) => <TextPage page="support" lang={lang} />,
  notFound: (lang) => <NotFound lang={lang} />,
};

export function render(route: Route) {
  return {
    html: renderToString(<StrictMode>{PAGES[route.page](route.lang)}</StrictMode>),
    head: head(route),
    lang: route.lang,
    sky: SKY_OF[route.page],
    // Only the home pages load the client bundle.
    hasScript: route.page === "home",
  };
}

/** Takes the scripts out of the template for a page that has none. */
export function prepare(template: string, hasScript: boolean) {
  if (hasScript) return template.replace(/[ \t]*<!--\/?home-only-->\n?/g, "");
  return template
    .replace(/[ \t]*<!--home-only-->[\s\S]*?<!--\/home-only-->\n?/g, "")
    .replace(/[ \t]*<script type="module"[^>]*src=[^>]*><\/script>\n?/g, "")
    .replace(/[ \t]*<link rel="modulepreload"[^>]*>\n?/g, "");
}

export function fill(template: string, page: ReturnType<typeof render>) {
  // Functions, so that a "$" in the text is not read as a replacement pattern.
  return template
    .replace('<html lang="en" data-sky="sun"', () => `<html lang="${page.lang}" data-sky="${page.sky}"`)
    .replace("<!--app-head-->", () => page.head)
    .replace("<!--app-html-->", () => page.html);
}
