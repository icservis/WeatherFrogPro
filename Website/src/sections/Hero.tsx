import { useEffect, useRef, useState, type CSSProperties, type RefObject } from "react";
import { BigNumber, degrees } from "../components/BigNumber";
import { BySky } from "../components/BySky";
import { TappableFrog } from "../components/Frog";
import { MotionButton } from "../components/MotionButton";
import { LivingSky } from "../components/Sky";
import { StoreBadge } from "../components/StoreButton";
import { Joined } from "../components/Title";
import { WeatherIcon } from "../components/WeatherIcon";
import { content, type Content } from "../content";
import { useInView, useStill } from "../lib/motion";
import type { Lang } from "../lib/site";
import { SKIES, chooseSky, nextSky, useSky } from "../lib/sky";

/** Changes the weather of the first screen. What moves in it can be stopped. */
function SkyChooser({ text, onChoose }: { text: Content["hero"]; onChoose: () => void }) {
  const sky = useSky();
  return (
    <div className="flex items-center gap-1.5 large-text:flex-wrap large-text:justify-center">
      {/* Nothing may change under the hands of someone who is choosing with the keys. */}
      <fieldset className="needs-script choice large-text:basis-full" onFocus={onChoose}>
        <legend className="sr-only">{text.choose}</legend>
        {SKIES.map((name) => (
          <label key={name}>
            <input
              type="radio"
              name="sky"
              value={name}
              checked={sky === name}
              onChange={() => {
                onChoose();
                chooseSky(name);
              }}
              className="sr-only"
            />
            {text.skies[name].name}
          </label>
        ))}
      </fieldset>
      <MotionButton text={text} className="text-ink-2 hover:text-ink" />
    </div>
  );
}

const REST = 6500;

/** The weather changes by itself, until the reader chooses one or stops it. */
function useWeather(area: RefObject<Element | null>) {
  const [isChosen, setIsChosen] = useState(false);
  const isInView = useInView(area, "-30% 0px");
  const isStill = useStill();
  useEffect(() => {
    if (isChosen || isStill || !isInView) return;
    const timer = setInterval(() => {
      if (!document.hidden) chooseSky(nextSky());
    }, REST);
    return () => clearInterval(timer);
  }, [isChosen, isStill, isInView]);
  return () => setIsChosen(true);
}

/** The next hours on the sheet. */
function Hours({ text }: { text: Content["hero"] }) {
  return (
    <BySky>
      {(name) => {
        const { hours, from } = text.skies[name];
        return (
          <ol className="hours w-full" aria-hidden="true">
            {hours.map(([icon, temperature], i) => (
              <li
                key={i}
                className={i > 5 ? "max-[22rem]:hidden" : i > 3 ? "max-[15rem]:hidden" : ""}
                style={{ "--n": i } as CSSProperties}
              >
                <span className="small">{i === 0 ? text.now : (from + i) % 24}</span>
                <WeatherIcon name={icon} className="size-7" />
                <span className="font-medium">{degrees(temperature)}</span>
              </li>
            ))}
          </ol>
        );
      }}
    </BySky>
  );
}

export function Hero({ lang }: { lang: Lang }) {
  const { hero, store } = content[lang];
  const area = useRef<HTMLDivElement>(null);
  const choose = useWeather(area);
  return (
    <>
      <div ref={area} className="hero hero-first">
        <div className="hero-sky">
          <LivingSky />
        </div>
        <div className="page hero-page">
          <div className="hero-words">
            <h1 className="title">
              <Joined text={hero.title} />
            </h1>
            <p className="mt-5 max-w-[30ch] text-[1.15rem] leading-[1.45] tracking-[-0.012em] lg:mt-7 lg:text-[1.35rem]">
              {hero.text}
            </p>
            <StoreBadge text={store} lang={lang} className="mt-7 lg:mt-9" />
          </div>
          <div className="hero-weather">
            <BySky>
              {(name) => (
                <>
                  <p className="sr-only">{hero.spoken(hero.skies[name])}</p>
                  <BigNumber value={hero.skies[name].temperature} />
                </>
              )}
            </BySky>
            <TappableFrog label={hero.frog} className="hero-frog" />
          </div>
        </div>
      </div>
      <div className="sheet">
        <div className="page grid items-center gap-x-16 gap-y-10 pt-16 md:pt-20 lg:grid-cols-[auto_minmax(0,1fr)] large-text:grid-cols-1">
          <div className="max-lg:order-last max-lg:justify-self-center">
            <BySky>
              {(name) => (
                <p className="mb-4 font-medium max-lg:hidden" aria-hidden="true">
                  {hero.skies[name].outlook}
                </p>
              )}
            </BySky>
            <SkyChooser text={hero} onChoose={choose} />
          </div>
          <Hours text={hero} />
        </div>
      </div>
    </>
  );
}
