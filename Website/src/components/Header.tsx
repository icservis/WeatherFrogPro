import icon from "../assets/icon.webp";
import { content } from "../content";
import { LANGS, pathFor, type Lang, type PageId } from "../lib/site";

const NAMES: Record<Lang, string> = { en: "English", cs: "Čeština" };

function LanguageSwitch({ lang, page }: { lang: Lang; page: PageId }) {
  // There is one 404 page for both languages. From there one goes to the home pages.
  const target = page === "notFound" ? "home" : page;
  return (
    <nav aria-label={content[lang].nav.language} className="capsule">
      {LANGS.map((other) => (
        <a
          key={other}
          href={pathFor(target, other)}
          hrefLang={other}
          lang={other}
          aria-label={`${other.toUpperCase()}, ${NAMES[other]}`}
          aria-current={other === lang ? "true" : undefined}
          className="px-3! text-[0.95rem]! uppercase"
        >
          {other}
        </a>
      ))}
    </nav>
  );
}

/** Lies over the sky of the page, which leaves room for it: `pt-19 md:pt-20`. */
export function Header({ lang, page }: { lang: Lang; page: PageId }) {
  const { nav } = content[lang];
  return (
    <header className="page absolute inset-x-0 top-0 z-10 flex items-center gap-2 pt-4 text-words [--focus:var(--words)] md:pt-7">
      <a
        href={pathFor("home", lang)}
        aria-label={nav.home}
        aria-current={page === "home" ? "page" : undefined}
        className="mr-auto flex min-h-11 items-center gap-2.5 rounded-xl font-display text-[1.3rem] font-extrabold tracking-tight"
      >
        <img src={icon} alt="" width="38" height="38" className="size-[38px] shadow-sm" />
        <span translate="no">WeatherFrog</span>
      </a>
      <nav aria-label={nav.label} className="hidden sm:flex">
        {(["privacy", "support"] as const).map((other) => (
          <a
            key={other}
            href={pathFor(other, lang)}
            aria-current={page === other ? "page" : undefined}
            className="flex min-h-11 items-center rounded-full px-4 text-[1.05rem] font-medium underline-offset-4 hover:underline aria-[current]:underline"
          >
            {nav[other]}
          </a>
        ))}
      </nav>
      <LanguageSwitch lang={lang} page={page} />
    </header>
  );
}
