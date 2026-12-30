import { Footer } from "../components/Footer";
import { Header } from "../components/Header";
import { content } from "../content";
import { useEntrances } from "../lib/motion";
import type { Lang } from "../lib/site";
import { Hero } from "../sections/Hero";
import { Line } from "../sections/Line";
import { Closing, Facts, Large, More, SleepingFrog, Story } from "../sections/Rest";
import { Road } from "../sections/Road";
import { Today } from "../sections/Today";

export function Home({ lang }: { lang: Lang }) {
  useEntrances();
  return (
    <>
      <a href="#content" className="skip">
        {content[lang].skip}
      </a>
      <Header lang={lang} page="home" />
      <main id="content">
        <Hero lang={lang} />
        <Today lang={lang} />
        <Line lang={lang} />
        <Road lang={lang} />
        <Large lang={lang} />
        <More lang={lang} />
        <Facts lang={lang} />
        <Story lang={lang} />
        <Closing lang={lang} />
      </main>
      <div className="sheet">
        <SleepingFrog lang={lang} />
        <Footer lang={lang} page="home" />
      </div>
    </>
  );
}
