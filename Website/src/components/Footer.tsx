import { content } from "../content";
import { COMPANY } from "../lib/facts";
import { LANGS, PAGES, START, pathFor, type Lang, type PageId } from "../lib/site";

export function Footer({ lang, page }: { lang: Lang; page: PageId }) {
  const { footer, nav } = content[lang];
  const target = page === "notFound" ? START : page;
  return (
    <footer className="page small grid gap-x-16 gap-y-10 pt-16 pb-[max(3rem,env(safe-area-inset-bottom))] md:grid-cols-[1fr_auto]">
      <div className="grid max-w-[62ch] gap-3">
        <p>{footer.note}</p>
        <p>
          {page === "home" && `${footer.credits} `}
          {footer.towns[0]}
          <a href="https://www.geonames.org" className="link">
            GeoNames
          </a>
          {footer.towns[1]}
          <a href="https://creativecommons.org/licenses/by/4.0/" className="link">
            CC&nbsp;BY&nbsp;4.0
          </a>
          {footer.towns[2]}
        </p>
        <p>{footer.marks}</p>
        <p>© 2012–2026 IC Servis, s.r.o.</p>
        <p>{COMPANY ? COMPANY[lang] : <mark data-open="COMPANY">[{content[lang].open}: company]</mark>}</p>
      </div>
      <nav aria-label={footer.links} className="-my-2 flex flex-wrap content-start gap-x-6 md:flex-col">
        {PAGES.filter((other) => other !== page).map((other) => (
          <a key={other} href={pathFor(other, lang)} className="flex min-h-10 items-center text-ink hover:underline">
            {other === "home" ? "WeatherFrog" : nav[other]}
          </a>
        ))}
        {LANGS.filter((other) => other !== lang).map((other) => (
          <a
            key={other}
            href={pathFor(target, other)}
            hrefLang={other}
            lang={other}
            className="flex min-h-10 items-center text-ink hover:underline"
          >
            {other === "en" ? "English" : "Česky"}
          </a>
        ))}
      </nav>
    </footer>
  );
}
