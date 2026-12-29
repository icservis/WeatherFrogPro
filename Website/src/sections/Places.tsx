import { AppPicture } from "../components/AppPicture";
import { FixedSky } from "../components/Sky";
import { WeatherIcon } from "../components/WeatherIcon";
import { content } from "../content";
import type { Lang } from "../lib/site";

export function Places({ lang }: { lang: Lang }) {
  const { places, pictures } = content[lang];
  return (
    <section
      className="page grid items-center gap-x-20 gap-y-12 pt-24 md:grid-cols-[17rem_1fr] md:pt-40 lg:grid-cols-[1fr_19rem_1.6fr] lg:gap-x-16"
      aria-labelledby="places"
    >
      <AppPicture
        shot="places"
        lang={lang}
        alt={pictures.places}
        className="phone max-md:order-last max-md:mx-auto lg:col-start-2"
      />
      <div>
        <h2 id="places" className="max-w-[11ch] text-[clamp(2.1rem,5vw,3.6rem)]">
          {places.title}
        </h2>
        <p className="mt-5 max-w-[42ch] text-ink-2">{places.text}</p>
        <p className="mt-4 max-w-[42ch] text-ink-2">{places.warnings}</p>
      </div>
    </section>
  );
}

export function Alerts({ lang }: { lang: Lang }) {
  const { alerts } = content[lang];
  return (
    <section className="px-3 pt-24 md:px-6 md:pt-40" aria-labelledby="alerts">
      <div className="panel mx-auto max-w-[90rem]">
        <FixedSky sky="rain" />
        <div className="page grid items-center gap-x-16 gap-y-10 py-16 md:py-28 lg:grid-cols-[1.15fr_1fr]">
          <div>
            <h2 id="alerts" className="text-[clamp(2.1rem,5vw,3.6rem)]">
              {alerts.title}
            </h2>
            <p className="mt-5 max-w-[46ch]">{alerts.text}</p>
          </div>
          <div className="notice lg:justify-self-center" aria-hidden="true">
            <WeatherIcon name="rain" className="size-12 shrink-0" />
            <span className="leading-snug">
              <strong className="block" translate="no">
                {alerts.sampleTitle}
              </strong>
              {alerts.sample}
            </span>
          </div>
        </div>
      </div>
    </section>
  );
}
