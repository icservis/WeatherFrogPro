import type { SkyName } from "./sky";

// The address is a proposal, not decided yet; everything absolute is made from this one constant.
export const SITE_URL = "https://weatherfrog.sebthe.dev";

// The App Store address goes here; while it is null the button says "coming soon".
export const STORE_URL: string | null = null;

export type Lang = "en" | "cs";
export type PageId = "home" | "privacy" | "support" | "notFound";

/** The weather of each page. On the home page one can change it. */
export const SKY_OF: Record<PageId, SkyName> = { home: "sun", privacy: "night", support: "sun", notFound: "rain" };

export interface Route {
  path: string;
  page: PageId;
  lang: Lang;
}

export const LANGS: readonly Lang[] = ["en", "cs"];

const SLUGS: Record<Exclude<PageId, "notFound">, string> = { home: "", privacy: "privacy/", support: "support/" };

// There is one 404 page for the whole site, in English.
export const pathFor = (page: PageId, lang: Lang) =>
  page === "notFound" ? "/404.html" : `${lang === "en" ? "/" : `/${lang}/`}${SLUGS[page]}`;

const NOT_FOUND: Route = { path: pathFor("notFound", "en"), page: "notFound", lang: "en" };

export const routes: readonly Route[] = [
  ...LANGS.flatMap((lang) =>
    (["home", "privacy", "support"] as const).map((page) => ({ path: pathFor(page, lang), page, lang })),
  ),
  NOT_FOUND,
];

export const routeFor = (pathname: string) => routes.find((route) => route.path === pathname) ?? NOT_FOUND;
