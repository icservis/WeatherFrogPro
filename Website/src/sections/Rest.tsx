import icon2012 from "../assets/icon-2012.webp";
import icon from "../assets/icon.webp";
import { AppPicture } from "../components/AppPicture";
import { Frog, WaitingFrog } from "../components/Frog";
import { FixedSky } from "../components/Sky";
import { StoreButton } from "../components/StoreButton";
import { content } from "../content";
import { pathFor, type Lang } from "../lib/site";

const HEADING = "text-[clamp(2.1rem,5vw,3.6rem)]";

export function Devices({ lang }: { lang: Lang }) {
  const { devices, pictures } = content[lang];
  return (
    <section className="page pt-24 md:pt-40" aria-labelledby="devices">
      <div className="grid items-center gap-x-20 gap-y-12 md:grid-cols-[1fr_17rem] lg:grid-cols-[1fr_19rem] lg:pr-[9%]">
        <div>
          <h2 id="devices" className={HEADING}>
            {devices.title}
          </h2>
          <p className="mt-5 max-w-[46ch] text-ink-2">{devices.text}</p>
          <dl className="mt-9 grid gap-x-10 gap-y-6 xl:grid-cols-2">
            {devices.points.map(([name, text]) => (
              <div key={name}>
                <dt className="font-display text-xl font-extrabold">{name}</dt>
                <dd className="mt-1 max-w-[46ch] text-ink-2">{text}</dd>
              </div>
            ))}
          </dl>
        </div>
        <AppPicture shot="today" isSwapped lang={lang} alt={pictures.otherLook} className="phone max-md:mx-auto" />
      </div>
      <div className="mt-14 grid gap-14 empty:hidden md:mt-24 md:gap-20">
        <AppPicture shot="mac" lang={lang} alt={pictures.mac} className="w-full rounded-2xl" />
        <AppPicture shot="ipad" lang={lang} alt={pictures.ipad} className="mx-auto w-full max-w-4xl rounded-[1.4rem]" />
      </div>
    </section>
  );
}

export function Quiet({ lang }: { lang: Lang }) {
  const { quiet } = content[lang];
  return (
    <section className="page pt-28 text-center md:pt-48" aria-labelledby="quiet">
      <h2 id="quiet" className="mx-auto max-w-[16ch] text-[clamp(2.5rem,7vw,5.2rem)]">
        {quiet.title}
      </h2>
      <p className="mx-auto mt-6 max-w-[42ch] text-ink-2">{quiet.text}</p>
      <a href={pathFor("privacy", lang)} className="link mt-3 inline-flex min-h-11 items-center">
        {quiet.link}
      </a>
    </section>
  );
}

export function Story({ lang }: { lang: Lang }) {
  const { story } = content[lang];
  return (
    <section
      className="page grid items-center gap-x-24 gap-y-12 pt-28 pb-28 md:grid-cols-[minmax(0,1fr)_1.25fr] md:pt-44 md:pb-44"
      aria-labelledby="story"
    >
      <WaitingFrog alt={story.alt} className="mx-auto w-full max-w-[17rem] md:max-w-[23rem]" />
      <div>
        <h2 id="story" className={HEADING}>
          {story.title}
        </h2>
        {story.text.map((paragraph) => (
          <p key={paragraph} className="mt-5 max-w-[46ch] text-ink-2">
            {paragraph}
          </p>
        ))}
        <ul className="mt-9 flex items-end gap-5">
          {[
            { src: icon2012, name: story.then },
            { src: icon, name: story.now },
          ].map(({ src, name }) => (
            <li key={name} className="grid justify-items-center gap-2 text-base font-semibold">
              <img src={src} alt="" width="96" height="96" loading="lazy" className="size-24" />
              {name}
            </li>
          ))}
        </ul>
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
      <div className="closing-top" />
      <div className="page pt-20 pb-44 text-center md:pt-28 md:pb-60">
        <h2 id="closing" className="text-[clamp(2.4rem,6vw,4.4rem)]">
          {closing.title}
        </h2>
        <p className="mx-auto mt-5 max-w-[40ch] text-[1.2rem]">{closing.text}</p>
        <StoreButton text={store} className="mt-8" />
      </div>
    </section>
  );
}

export function SleepingFrog() {
  return <Frog isAsleep className="on-edge left-1/2 w-[17.5rem] -translate-x-1/2 md:w-[26rem]" />;
}
