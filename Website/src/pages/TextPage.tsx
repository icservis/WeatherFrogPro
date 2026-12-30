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
      <a href="#content" className="skip">
        {skip}
      </a>
      <Header lang={lang} page={page} />
      <main id="content">
        <div className="hero">
          <div className="hero-sky">
            <FixedSky sky={SKY_OF[page]} isStill />
          </div>
          <div className="page relative pt-32 pb-28 md:pt-44 md:pb-24">
            <h1 className="title max-w-[12ch]">{title}</h1>
          </div>
        </div>
        <div className="sheet">
          <div className="page">
            {/* On the page about privacy the frog keeps its eyes closed. */}
            <div className="relative">
              <Frog isAsleep={page === "privacy"} className="on-edge right-0 w-[min(13rem,65vw)] md:w-[19rem]" />
            </div>
          </div>
          <div className="page grid grid-cols-1 gap-x-20 pt-16 pb-24 md:pt-24 lg:grid-cols-[17rem_minmax(0,41rem)]">
            <nav aria-label={contents} className="top-10 hidden self-start lg:sticky lg:block">
              <p className="small mb-3 font-medium text-ink!">{contents}</p>
              <ul>
                {sections.map((section) => (
                  <li key={section.id}>
                    <a href={`#${section.id}`} className="small block py-1.5 leading-snug! hover:text-ink">
                      {section.title}
                    </a>
                  </li>
                ))}
              </ul>
            </nav>
            <div>
              <div className="words words-intro" dangerouslySetInnerHTML={{ __html: intro }} />
              {sections.map((section) => (
                <section key={section.id} aria-labelledby={section.id} className="mt-10 border-t border-rule pt-10">
                  <h2 id={section.id} className="scroll-mt-10 text-[min(1.5rem,13vw)] leading-tight tracking-[-0.03em]">
                    {section.title}
                  </h2>
                  <div className="words mt-4" dangerouslySetInnerHTML={{ __html: section.html }} />
                </section>
              ))}
            </div>
          </div>
        </div>
      </main>
      <Footer lang={lang} page={page} />
    </>
  );
}
