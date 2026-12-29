import { AppPicture } from "../components/AppPicture";
import { Frog, WaitingFrog } from "../components/Frog";
import { FixedSky } from "../components/Sky";
import { StoreButton } from "../components/StoreButton";
import { Title } from "../components/Title";
import { content } from "../content";
import { pathFor, type Lang } from "../lib/site";

/** The iPad has room for the places and the whole day at once. It is shown to its foot, with Apple's mark. */
export function Large({ lang }: { lang: Lang }) {
  const { large, pictures } = content[lang];
  return (
    <section className="page part" aria-labelledby="large">
      <div className="grid items-center gap-x-12 gap-y-12 lg:grid-cols-[minmax(0,1fr)_34rem] xl:grid-cols-[minmax(0,1fr)_36rem]">
        <div>
          <Title id="large" text={large.title} />
          <p className="lede mt-6 max-w-[34ch]">{large.text}</p>
        </div>
        <AppPicture shot="ipad" lang={lang} alt={pictures.ipad} className="tablet" />
      </div>
      <AppPicture shot="mac" lang={lang} alt={pictures.mac} className="mt-16 block" />
    </section>
  );
}

/** Everything else the app does, as a list, beside the app in its other look. */
export function More({ lang }: { lang: Lang }) {
  const { more, pictures } = content[lang];
  return (
    <section className="page part" aria-labelledby="more">
      <div className="grid items-start gap-x-20 gap-y-14 lg:grid-cols-[minmax(0,1fr)_26rem]">
        <div>
          <Title id="more" text={more.title} />
          <dl className="rows mt-10 md:mt-14">
            {more.rows.map(([name, point, text]) => (
              <div key={name} className="grid gap-x-8 gap-y-2 py-6 sm:grid-cols-[8.5rem_1fr] md:py-7">
                <dt className="small pt-[0.28rem]">{name}</dt>
                <dd>
                  <p className="text-[1.35rem] leading-tight font-semibold tracking-[-0.03em]">{point}</p>
                  <p className="mt-2 max-w-[50ch] text-ink-2">{text}</p>
                </dd>
              </div>
            ))}
          </dl>
        </div>
        <div className="stage stage-night h-[32rem] pt-14 lg:sticky lg:top-8 lg:h-[44rem] lg:pt-20">
          <AppPicture shot="today" isSwapped lang={lang} alt={pictures.otherLook} className="phone max-w-[19rem]" />
        </div>
      </div>
    </section>
  );
}

export function Facts({ lang }: { lang: Lang }) {
  const { facts } = content[lang];
  return (
    <section className="page part" aria-labelledby="facts">
      <div className="grid gap-x-20 gap-y-12 lg:grid-cols-2">
        <div>
          <Title id="facts" text={facts.title} className="max-w-[9ch]" />
          <a href={pathFor("privacy", lang)} className="link mt-6 inline-flex min-h-11 items-center">
            {facts.link}
          </a>
        </div>
        <dl className="rows">
          {facts.rows.map(([name, value]) => (
            <div key={name} className="grid grid-cols-[7rem_1fr] gap-x-6 py-4 sm:grid-cols-[8.5rem_1fr]">
              <dt className="small pt-px">{name}</dt>
              <dd className="text-[1.1rem] leading-snug font-medium tracking-[-0.015em]">{value}</dd>
            </div>
          ))}
        </dl>
      </div>
    </section>
  );
}

export function Story({ lang }: { lang: Lang }) {
  const { story } = content[lang];
  return (
    <section className="page part" aria-labelledby="story">
      <div className="grid items-center gap-x-20 gap-y-14 lg:grid-cols-2">
        <div>
          <Title id="story" text={story.title} />
          {story.text.map((paragraph) => (
            <p key={paragraph} className="lede mt-6 max-w-[42ch]">
              {paragraph}
            </p>
          ))}
        </div>
        <WaitingFrog alt={story.alt} className="mx-auto w-full max-w-[15rem] md:max-w-[19rem]" />
      </div>
    </section>
  );
}

/** It is night, and the frog sleeps on the edge of the last sheet. The footer comes after it. */
export function Closing({ lang }: { lang: Lang }) {
  const { closing, store } = content[lang];
  return (
    <section className="closing" aria-labelledby="closing">
      <FixedSky sky="night" />
      <div className="page pt-28 pb-44 text-center md:pt-40 md:pb-64">
        <h2 id="closing" className="title">
          {closing.title}
        </h2>
        <p className="mt-5 text-[1.15rem] text-balance text-white/80">{closing.text}</p>
        <StoreButton text={store} className="mt-8" />
      </div>
    </section>
  );
}

export function SleepingFrog() {
  return <Frog isAsleep className="on-edge left-1/2 w-[17rem] -translate-x-1/2 md:w-[24rem]" />;
}
