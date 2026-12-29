import { AppPicture } from "../components/AppPicture";
import { content } from "../content";
import type { Lang } from "../lib/site";

/** Where Apple's weather is shown, its other sources have to be one step away. */
export const SOURCES = "https://weatherkit.apple.com/legal-attribution.html";

export function Today({ lang }: { lang: Lang }) {
  const { today, pictures } = content[lang];
  return (
    <section
      id="more"
      className="page grid scroll-mt-8 items-center gap-x-20 gap-y-10 pt-24 md:pt-32 lg:grid-cols-[minmax(0,34rem)_1fr]"
      aria-labelledby="today"
    >
      <div className="lg:self-end">
        <h2 id="today" className="text-[clamp(2.1rem,5vw,3.6rem)]">
          {today.title}
        </h2>
        <p className="mt-5 max-w-[44ch] text-ink-2">{today.text}</p>
        <p className="mt-7 font-display text-[clamp(1.6rem,3vw,2.2rem)] leading-[1.22] font-extrabold tracking-tight text-link">
          {today.sentences.map((sentence) => (
            <span key={sentence} className="block">
              {sentence}
            </span>
          ))}
        </p>
      </div>
      <figure className="lg:order-first lg:row-span-2">
        <div className="phones">
          <AppPicture shot="today" lang={lang} alt={pictures.today} className="phone" />
          <AppPicture shot="day" lang={lang} alt={pictures.day} className="phone md:mt-20" />
        </div>
        <figcaption className="mt-6 text-center text-base text-ink-2">
          {today.source}{" "}
          <a href={SOURCES} className="link">
            {today.sources}
          </a>
        </figcaption>
      </figure>
      <dl className="grid gap-x-10 gap-y-6 sm:grid-cols-2 lg:self-start">
        {today.points.map(([name, text]) => (
          <div key={name}>
            <dt className="font-display text-xl font-extrabold">{name}</dt>
            <dd className="mt-1 text-ink-2">{text}</dd>
          </div>
        ))}
      </dl>
    </section>
  );
}
