import type { SkyName } from "./sky";

/** Decided by the owner on 2026-12-29. Everything absolute is made from this one constant. */
export const SITE_URL = "https://weatherfrog.sebthe.dev";

/** The entry of 2012, which the new app updates. It does not open before Apple has approved the update. */
export const STORE_URL = "https://apps.apple.com/app/id537360236";
/**
 * Turn it on once the app can be downloaded. Until then the button says "coming soon" and leads nowhere.
 * A build also leaves out the home page, as Apple allows its pictures of devices only for an app one can download.
 */
export const IS_IN_STORE: boolean = false;
/**
 * While working on the site (`npm run dev`, `npm run sharing`) the home page is always there.
 * Not `import.meta.env.DEV`: that is also true in a build, if the shell says NODE_ENV=development.
 */
export const HAS_HOME: boolean = import.meta.env.MODE === "development" || IS_IN_STORE;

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
/** The pages that are out and have a link. */
export const PAGES: readonly Exclude<PageId, "notFound">[] = HAS_HOME
  ? ["home", "privacy", "support"]
  : ["privacy", "support"];
/** Where the site begins, for links from the 404 page. */
export const START: Exclude<PageId, "notFound"> = HAS_HOME ? "home" : "support";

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
