import { cs } from "../content/cs";
import { en, type Content } from "../content/en";
import { HAS_HOME, LANGS, SITE_URL, START, pathFor, routes, type Lang, type Route } from "./site";

const content: Record<Lang, Content> = { en, cs };
const LOCALES: Record<Lang, string> = { en: "en_US", cs: "cs_CZ" };

const ENTITIES: Record<string, string> = { "&": "&amp;", "<": "&lt;", ">": "&gt;", '"': "&quot;", "'": "&#39;" };
const escape = (text: string) => text.replace(/[&<>"']/g, (char) => ENTITIES[char]);

// Inside <script> entities are not decoded; unicode escapes keep the JSON valid and the element closed.
const jsonLd = (data: object) =>
  JSON.stringify(data).replace(
    /[<>&\u2028\u2029]/g,
    (char) => `\\u${char.charCodeAt(0).toString(16).padStart(4, "0")}`,
  );

const absolute = (path: string) => new URL(path, SITE_URL).href;

const meta = (key: "name" | "property", name: string, value: string) =>
  `<meta ${key}="${name}" content="${escape(value)}" />`;

export function head({ page, lang }: Route) {
  const { title, description } = content[lang].meta[page];
  const image = absolute(`/og-${lang}.jpg`);
  const imageAlt = content[lang].meta.ogAlt;
  const indexed = page !== "notFound";

  const tags = [
    `<title>${escape(title)}</title>`,
    meta("name", "description", description),
    meta("property", "og:type", "website"),
    meta("property", "og:site_name", "WeatherFrog"),
    meta("property", "og:title", title),
    meta("property", "og:description", description),
    meta("property", "og:locale", LOCALES[lang]),
    meta("property", "og:image", image),
    meta("property", "og:image:width", "1200"),
    meta("property", "og:image:height", "630"),
    meta("property", "og:image:alt", imageAlt),
    meta("name", "twitter:card", "summary_large_image"),
    meta("name", "twitter:title", title),
    meta("name", "twitter:description", description),
    meta("name", "twitter:image", image),
    meta("name", "twitter:image:alt", imageAlt),
  ];

  if (indexed) {
    const url = absolute(pathFor(page, lang));
    tags.push(
      `<link rel="canonical" href="${escape(url)}" />`,
      meta("property", "og:url", url),
      ...LANGS.filter((other) => other !== lang).map((other) =>
        meta("property", "og:locale:alternate", LOCALES[other]),
      ),
      ...[...LANGS, "x-default" as const].map((hreflang) => {
        const href = absolute(pathFor(page, hreflang === "x-default" ? "en" : hreflang));
        return `<link rel="alternate" hreflang="${hreflang}" href="${escape(href)}" />`;
      }),
    );
  } else {
    tags.push(meta("name", "robots", "noindex"));
  }

  if (page === "home") {
    const app = {
      "@context": "https://schema.org",
      "@type": "SoftwareApplication",
      name: "WeatherFrog",
      description,
      url: absolute(pathFor(page, lang)),
      inLanguage: lang,
      applicationCategory: "WeatherApplication",
      operatingSystem: "iOS 18, iPadOS 18, macOS 15",
      offers: { "@type": "Offer", price: 0, priceCurrency: "EUR" },
      publisher: { "@type": "Organization", name: "IC Servis, s.r.o." },
    };
    tags.push(`<script type="application/ld+json">${jsonLd(app)}</script>`);
  }

  return tags.join("\n    ");
}

export function sitemap() {
  const urls = routes
    .filter((route) => route.page !== "notFound")
    .map(({ page, path }) => {
      const links = [...LANGS, "x-default" as const].map((hreflang) => {
        const href = absolute(pathFor(page, hreflang === "x-default" ? "en" : hreflang));
        return `    <xhtml:link rel="alternate" hreflang="${hreflang}" href="${escape(href)}" />`;
      });
      return ["  <url>", `    <loc>${escape(absolute(path))}</loc>`, ...links, "  </url>"].join("\n");
    });
  return [
    '<?xml version="1.0" encoding="UTF-8"?>',
    '<urlset xmlns="http://www.sitemaps.org/schemas/sitemap/0.9" xmlns:xhtml="http://www.w3.org/1999/xhtml">',
    ...urls,
    "</urlset>",
    "",
  ].join("\n");
}

/** Without the home page its addresses lead on to where the site begins: the bare domain must not be a dead end. */
export const forwards = () =>
  HAS_HOME
    ? []
    : LANGS.map((lang) => {
        const path = pathFor(START, lang);
        const title = escape(content[lang].meta[START].title);
        const html = [
          "<!doctype html>",
          `<html lang="${lang}">`,
          "<head>",
          '<meta charset="UTF-8" />',
          '<meta name="viewport" content="width=device-width, initial-scale=1.0" />',
          `<title>${title}</title>`,
          `<meta http-equiv="refresh" content="0; url=${path}" />`,
          `<link rel="canonical" href="${escape(absolute(path))}" />`,
          "</head>",
          "<body>",
          `<a href="${path}">${title}</a>`,
          "</body>",
          "</html>",
          "",
        ].join("\n");
        return { path: pathFor("home", lang), html };
      });

/** The file in which GitHub Pages keeps the domain of a site. */
export const domain = () => `${new URL(SITE_URL).hostname}\n`;

export const robots = () => `User-agent: *\nAllow: /\n\nSitemap: ${absolute("/sitemap.xml")}\n`;
