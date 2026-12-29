import { content } from "../content";
import { LANGS, pathFor, type Lang, type PageId } from "../lib/site";

export function Footer({ lang, page }: { lang: Lang; page: PageId }) {
  const { footer, nav } = content[lang];
  const target = page === "notFound" ? "home" : page;
  return (
    <footer className="page grid gap-x-16 gap-y-8 pt-10 pb-[max(2.5rem,env(safe-area-inset-bottom))] text-base text-ink-2 md:grid-cols-[1fr_auto]">
      <div className="grid max-w-2xl gap-3">
        <p>{footer.note}</p>
        <p>
          {page === "home" && `${footer.credits} `}
          {footer.towns[0]}
          <a href="https://www.geonames.org" className="link">
            GeoNames
          </a>
          {footer.towns[1]}
          <a href="https://creativecommons.org/licenses/by/4.0/" className="link">
            CC BY 4.0
          </a>
          {footer.towns[2]}
        </p>
        <p>{footer.marks}</p>
        <p>© 2012–2026 IC Servis, s.r.o.</p>
      </div>
      <nav aria-label={footer.links} className="-my-2 flex flex-wrap content-start gap-x-6 md:flex-col">
        {(["home", "privacy", "support"] as const)
          .filter((other) => other !== page)
          .map((other) => (
            <a key={other} href={pathFor(other, lang)} className="link flex min-h-11 items-center">
              {other === "home" ? "WeatherFrog" : nav[other]}
            </a>
          ))}
        {LANGS.filter((other) => other !== lang).map((other) => (
          <a
            key={other}
            href={pathFor(target, other)}
            hrefLang={other}
            lang={other}
            className="link flex min-h-11 items-center"
          >
            {other === "en" ? "English" : "Česky"}
          </a>
        ))}
      </nav>
    </footer>
  );
}
