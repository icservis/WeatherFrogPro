import { useEffect, useState } from "react";
import { BigNumber, degrees } from "../components/BigNumber";
import { BySky } from "../components/BySky";
import { TappableFrog } from "../components/Frog";
import { LivingSky } from "../components/Sky";
import { StoreButton } from "../components/StoreButton";
import { WeatherIcon } from "../components/WeatherIcon";
import { content, type Content } from "../content";
import type { Lang } from "../lib/site";
import { SKIES, chooseSky, setStill, useSky } from "../lib/sky";

/** Changes the weather of the first screen. What moves in it can be stopped. */
function SkyChooser({ text }: { text: Content["hero"] }) {
  const sky = useSky();
  const [isStill, setIsStill] = useState(false);
  useEffect(() => setStill(isStill), [isStill]);

  return (
    <div className="needs-script flex items-center gap-1.5">
      <fieldset className="choice">
        <legend className="sr-only">{text.choose}</legend>
        {SKIES.map((name) => (
          <label key={name}>
            <input
              type="radio"
              name="sky"
              value={name}
              checked={sky === name}
              onChange={() => chooseSky(name)}
              className="sr-only"
            />
            {text.skies[name].name}
          </label>
        ))}
      </fieldset>
      <button
        type="button"
        onClick={() => setIsStill((still) => !still)}
        aria-label={isStill ? text.play : text.pause}
        title={isStill ? text.play : text.pause}
        className="grid size-11 place-items-center rounded-full text-ink-2 hover:text-ink motion-reduce:hidden"
      >
        <svg viewBox="0 0 20 20" className="size-4" fill="currentColor" aria-hidden="true">
          {isStill ? <path d="M6 3.5v13l10-6.5z" /> : <path d="M5.5 3.5h2.6v13H5.5zM11.9 3.5h2.6v13h-2.6z" />}
        </svg>
      </button>
    </div>
  );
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
              <li key={i} className={i > 5 ? "max-[22rem]:hidden" : ""}>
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
  return (
    <>
      <div className="hero hero-first">
        <div className="hero-sky">
          <LivingSky />
        </div>
        <div className="page hero-page">
          <div className="hero-words">
            <h1 className="title">{hero.title}</h1>
            <p className="mt-5 max-w-[30ch] text-[1.15rem] leading-[1.45] tracking-[-0.012em] lg:mt-7 lg:text-[1.35rem]">
              {hero.text}
            </p>
            <StoreButton text={store} className="mt-7 lg:mt-9" />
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
        <div className="page grid items-center gap-x-16 gap-y-10 pt-16 md:pt-20 lg:grid-cols-[auto_minmax(0,1fr)]">
          <div className="max-lg:order-last max-lg:justify-self-center">
            <BySky>
              {(name) => (
                <p className="mb-4 font-medium max-lg:hidden" aria-hidden="true">
                  {hero.skies[name].outlook}
                </p>
              )}
            </BySky>
            <SkyChooser text={hero} />
          </div>
          <Hours text={hero} />
        </div>
      </div>
    </>
  );
}
