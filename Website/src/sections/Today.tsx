import { AppPicture } from "../components/AppPicture";
import { Title } from "../components/Title";
import { content } from "../content";
import type { Lang } from "../lib/site";

/** Where Apple's weather is shown, its other sources have to be one step away. */
export const SOURCES = "https://weatherkit.apple.com/legal-attribution.html";

const LIGHT = { today: "stage-noon", day: "stage-evening", places: "stage-night" } as const;

/** Three real pictures of the app, each in the light of another time of the day. */
export function Today({ lang }: { lang: Lang }) {
  const { today, pictures } = content[lang];
  return (
    <section className="page part" aria-labelledby="today">
      <Title id="today" text={today.title} />
      <ul className="mt-12 grid gap-x-5 gap-y-12 md:mt-20 md:grid-cols-3">
        {today.pages.map(({ shot, name, text }) => (
          <li key={shot}>
            <div className={`stage ${LIGHT[shot]} h-[30rem] pt-12 lg:h-[34rem] lg:pt-14`}>
              <AppPicture
                shot={shot}
                lang={lang}
                alt={pictures[shot]}
                className="phone max-w-[17.5rem] px-[2.6%] max-lg:w-[84%]"
              />
            </div>
            <h3 className="mt-6 text-[1.3rem] tracking-[-0.025em]">{name}</h3>
            <p className="mt-1.5 max-w-[34ch] text-ink-2">{text}</p>
          </li>
        ))}
      </ul>
      <p className="small mt-12">
        {today.source}{" "}
        <a href={SOURCES} className="link">
          {today.sources}
        </a>
      </p>
    </section>
  );
}
