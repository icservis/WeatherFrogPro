import { Footer } from "../components/Footer";
import { Frog } from "../components/Frog";
import { Header } from "../components/Header";
import { FixedSky } from "../components/Sky";
import { content } from "../content";
import { SKY_OF, type Lang } from "../lib/site";
import { wordsOf } from "../lib/words";

/** Privacy and support: a strip of sky, and the words on the sheet. These pages have no script. */
export function TextPage({ page, lang }: { page: "privacy" | "support"; lang: Lang }) {
  const { title, intro, sections } = wordsOf(page, lang);
  const { skip, contents } = content[lang];
  return (
    <>
      <a href="#words" className="skip">
        {skip}
      </a>
      <div className="relative text-words [--focus:var(--words)]">
        <div className="absolute inset-0 -bottom-12">
          <FixedSky sky={SKY_OF[page]} />
        </div>
        <Header lang={lang} page={page} />
        <div className="page relative pt-12 pb-32 md:pt-20 md:pb-28">
          <h1 className="max-w-[14ch] text-[clamp(2.5rem,7vw,4.75rem)] leading-none">{title}</h1>
        </div>
      </div>
      <div className="sheet">
        {/* On the page about privacy the frog keeps its eyes closed. */}
        <Frog
          isAsleep={page === "privacy"}
          className="on-edge right-4 w-[15rem] md:right-16 md:w-[22rem] lg:right-[max(6rem,calc(50vw-32rem))] lg:w-[26rem]"
        />
        <main id="words" className="page grid gap-x-20 pt-20 pb-16 md:pt-24 lg:grid-cols-[17rem_minmax(0,42rem)]">
          <nav aria-label={contents} className="top-10 hidden self-start lg:sticky lg:row-span-2 lg:block">
            <ul className="border-l-2 border-ink/15 text-base">
              {sections.map((section) => (
                <li key={section.id}>
                  <a
                    href={`#${section.id}`}
                    className="block py-1.5 pl-5 leading-snug text-ink-2 hover:text-ink hover:underline"
                  >
                    {section.title}
                  </a>
                </li>
              ))}
            </ul>
          </nav>
          <div>
            <div className="words words-intro" dangerouslySetInnerHTML={{ __html: intro }} />
            {sections.map((section) => (
              <section key={section.id} aria-labelledby={section.id}>
                <h2 id={section.id} className="mt-14 scroll-mt-8 text-[1.75rem] leading-tight">
                  {section.title}
                </h2>
                <div className="words mt-4" dangerouslySetInnerHTML={{ __html: section.html }} />
              </section>
            ))}
          </div>
        </main>
        <Footer lang={lang} page={page} />
      </div>
    </>
  );
}
