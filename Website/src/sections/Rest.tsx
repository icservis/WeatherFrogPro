import type { CSSProperties } from "react";
import { Pad, Phone } from "../components/Device";
import { SleepyFrog, WaitingFrog } from "../components/Frog";
import { MotionButton } from "../components/MotionButton";
import { FixedSky } from "../components/Sky";
import { Source } from "../components/Source";
import { StoreButton } from "../components/StoreButton";
import { Title } from "../components/Title";
import { content } from "../content";
import { pathFor, type Lang } from "../lib/site";

/** For `data-enter`: the things of a list come one after the other. */
const nth = (n: number) => ({ "--n": n }) as CSSProperties;

/** The iPad has room for the places and the whole day at once. It is shown to its foot, with Apple's mark. */
export function Large({ lang }: { lang: Lang }) {
  const { large, pictures, hero } = content[lang];
  return (
    <section className="page part" aria-labelledby="large">
      <div className="grid grid-cols-1 items-center gap-x-12 gap-y-12 lg:grid-cols-[minmax(0,1fr)_34rem] xl:grid-cols-[minmax(0,1fr)_36rem]">
        <div>
          <Title id="large" text={large.title} />
          <p className="lede mt-6 max-w-[34ch]" data-enter="rise" style={nth(2)}>
            {large.text}
          </p>
          <MotionButton text={hero} className="mt-6 bg-(--well) text-ink-2 hover:text-ink" />
        </div>
        <div>
          <Pad lang={lang} alt={pictures.ipad} />
          <Source lang={lang} className="mt-4" />
        </div>
      </div>
    </section>
  );
}

/** Everything else the app does, as a list, beside the app in its other look. */
export function More({ lang }: { lang: Lang }) {
  const { more, pictures, hero } = content[lang];
  return (
    <section className="page part" aria-labelledby="more">
      <div className="grid grid-cols-1 items-start gap-x-20 gap-y-14 lg:grid-cols-[minmax(0,1fr)_26rem]">
        <div>
          <Title id="more" text={more.title} />
          <dl className="rows mt-10 md:mt-14">
            {more.rows.map(([name, point, text]) => (
              <div
                key={name}
                className="grid gap-x-8 gap-y-2 py-6 sm:grid-cols-[8.5rem_1fr] md:py-7"
                data-enter="rise"
                style={nth(1)}
              >
                <dt className="small pt-[0.28rem]">{name}</dt>
                <dd>
                  <p className="text-[1.35rem] leading-tight font-semibold tracking-[-0.03em]">{point}</p>
                  <p className="mt-2 max-w-[50ch] text-ink-2">{text}</p>
                </dd>
              </div>
            ))}
          </dl>
        </div>
        <div className="lg:sticky lg:top-8">
          <div className="stage stage-night relative py-10 lg:py-14 large-text:pb-16">
            <span className="stars" aria-hidden="true" />
            <Phone film="night" lang={lang} alt={pictures.night} className="w-[min(17rem,85vw)] lg:w-[19rem]" />
            <MotionButton text={hero} className="absolute right-3 bottom-3 bg-white/12 text-white" />
          </div>
          <Source lang={lang} className="mt-4" />
        </div>
      </div>
    </section>
  );
}

export function Facts({ lang }: { lang: Lang }) {
  const { facts } = content[lang];
  return (
    <section className="page part" aria-labelledby="facts">
      <div className="grid grid-cols-1 gap-x-20 gap-y-12 lg:grid-cols-2">
        <div>
          <Title id="facts" text={facts.title} className="max-w-[9ch]" />
          <a href={pathFor("privacy", lang)} className="link mt-6 inline-flex min-h-11 items-center">
            {facts.link}
          </a>
        </div>
        <dl className="rows">
          {facts.rows.map(([name, value], i) => (
            <div
              key={name}
              className="grid grid-cols-[7rem_1fr] gap-x-6 gap-y-1 py-4 sm:grid-cols-[8.5rem_1fr] large-text:grid-cols-1"
              data-enter="rise"
              style={nth(i)}
            >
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
      <div className="grid grid-cols-1 items-center gap-x-20 gap-y-14 lg:grid-cols-2">
        <div>
          <Title id="story" text={story.title} />
          {story.text.map((paragraph, i) => (
            <p key={paragraph} className="lede mt-6 max-w-[42ch]" data-enter="rise" style={nth(i + 2)}>
              {paragraph}
            </p>
          ))}
        </div>
        <div className="mx-auto w-full max-w-[15rem] md:max-w-[19rem]" data-enter="hop">
          <WaitingFrog alt={story.alt} />
        </div>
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
        <h2 id="closing" className="title" data-enter="rise">
          {closing.title}
        </h2>
        <p className="mt-5 text-[1.15rem] text-balance text-white/80" data-enter="rise" style={nth(2)}>
          {closing.text}
        </p>
        <StoreButton text={store} className="mt-8" />
      </div>
    </section>
  );
}

export function SleepingFrog({ lang }: { lang: Lang }) {
  return (
    <div
      className="on-edge left-1/2 ml-[calc(min(17rem,85vw)/-2)] w-[min(17rem,85vw)] md:ml-[-12rem] md:w-[24rem]"
      data-enter="climb"
    >
      <SleepyFrog label={content[lang].closing.frog} />
    </div>
  );
}
