import { Footer } from "../components/Footer";
import { content } from "../content";
import type { Lang } from "../lib/site";
import { Hero } from "../sections/Hero";
import { Line } from "../sections/Line";
import { Alerts, Places } from "../sections/Places";
import { Closing, Devices, Quiet, SleepingFrog, Story } from "../sections/Rest";
import { Road } from "../sections/Road";
import { Today } from "../sections/Today";

export function Home({ lang }: { lang: Lang }) {
  return (
    <>
      <a href="#more" className="skip">
        {content[lang].skip}
      </a>
      <main>
        <Hero lang={lang} />
        <Today lang={lang} />
        <Line lang={lang} />
        <Road lang={lang} />
        <Places lang={lang} />
        <Alerts lang={lang} />
        <Devices lang={lang} />
        <Quiet lang={lang} />
        <Story lang={lang} />
        <Closing lang={lang} />
      </main>
      <div className="sheet pt-10">
        <SleepingFrog />
        <Footer lang={lang} page="home" />
      </div>
    </>
  );
}
