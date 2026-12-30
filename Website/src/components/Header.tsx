import icon from "../assets/icon.webp";
import { content } from "../content";
import { LANGS, pathFor, type Lang, type PageId } from "../lib/site";

const NAMES: Record<Lang, string> = { en: "English", cs: "Čeština" };
const LINK =
  "flex min-h-10 min-w-9 items-center justify-center rounded-full px-3 text-[0.95rem] font-medium opacity-90 hover:opacity-100 aria-[current]:opacity-100";

function LanguageSwitch({ lang, page }: { lang: Lang; page: PageId }) {
  // There is one 404 page for both languages. From there one goes to the home pages.
  const target = page === "notFound" ? "home" : page;
  return (
    <nav aria-label={content[lang].nav.language} className="flex">
      {LANGS.map((other) => (
        <a
          key={other}
          href={pathFor(target, other)}
          hrefLang={other}
          lang={other}
          aria-label={`${other.toUpperCase()}, ${NAMES[other]}`}
          aria-current={other === lang ? "true" : undefined}
          className={`${LINK} uppercase aria-[current]:bg-(--glass)`}
        >
          {other}
        </a>
      ))}
    </nav>
  );
}

/** Lies over the sky of the page. With very large letters the languages go under the name. */
export function Header({ lang, page }: { lang: Lang; page: PageId }) {
  const { nav } = content[lang];
  return (
    <header className="page absolute inset-x-0 top-0 z-10 flex flex-wrap items-center gap-1 pt-4 text-words [--focus:var(--words)] md:pt-6">
      <a
        href={pathFor("home", lang)}
        aria-label={nav.home}
        aria-current={page === "home" ? "page" : undefined}
        className="mr-auto flex min-h-11 items-center gap-2.5 rounded-lg text-[min(1.1rem,9vw)] font-semibold tracking-[-0.03em]"
      >
        <img src={icon} alt="" width="32" height="32" className="size-8" />
        <span translate="no">WeatherFrog</span>
      </a>
      <nav aria-label={nav.label} className="mr-3 hidden sm:flex">
        {(["privacy", "support"] as const).map((other) => (
          <a
            key={other}
            href={pathFor(other, lang)}
            aria-current={page === other ? "page" : undefined}
            className={LINK}
          >
            {nav[other]}
          </a>
        ))}
      </nav>
      <LanguageSwitch lang={lang} page={page} />
    </header>
  );
}
