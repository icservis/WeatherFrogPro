import type { SkyName } from "./sky";

/** Decided by the owner on 2026-12-29. Everything absolute is made from this one constant. */
export const SITE_URL = "https://weatherfrog.sebthe.dev";

/** The entry of 2012, which the new app updates. It does not open before Apple has approved the update. */
export const STORE_URL = "https://apps.apple.com/app/id537360236";
/**
 * Turn it on once the app can be downloaded. Until then the button says "coming soon" and leads nowhere, and the app is
 * shown on plain screens, as Apple allows its pictures of devices only for an app one can download.
 */
export const IS_IN_STORE = false as boolean;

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
/** The pages that have a link. */
export const PAGES = ["home", "privacy", "support"] as const;

/** The app links to privacy and support in both languages, so these paths stay as they are, with the slash at the end. */
const SLUGS: Record<Exclude<PageId, "notFound">, string> = { home: "", privacy: "privacy/", support: "support/" };

// There is one 404 page for the whole site, in English.
export const pathFor = (page: PageId, lang: Lang) =>
  page === "notFound" ? "/404.html" : `${lang === "en" ? "/" : `/${lang}/`}${SLUGS[page]}`;

const NOT_FOUND: Route = { path: pathFor("notFound", "en"), page: "notFound", lang: "en" };

export const routes: readonly Route[] = [
  ...LANGS.flatMap((lang) => PAGES.map((page) => ({ path: pathFor(page, lang), page, lang }))),
  NOT_FOUND,
];

export const routeFor = (pathname: string) => routes.find((route) => route.path === pathname) ?? NOT_FOUND;
