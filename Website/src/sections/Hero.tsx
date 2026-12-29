import { useEffect, useState } from "react";
import { BigNumber, degrees } from "../components/BigNumber";
import { BySky } from "../components/BySky";
import { TappableFrog } from "../components/Frog";
import { Header } from "../components/Header";
import { LivingSky } from "../components/Sky";
import { StoreButton } from "../components/StoreButton";
import { WeatherIcon } from "../components/WeatherIcon";
import { content, type Content } from "../content";
import type { Lang } from "../lib/site";
import { SKIES, chooseSky, setStill, useSky } from "../lib/sky";

function SkyChooser({ text }: { text: Content["hero"] }) {
  const sky = useSky();
  const [isStill, setIsStill] = useState(false);
  useEffect(() => setStill(isStill), [isStill]);

  return (
    <div className="needs-script flex w-max flex-col items-center gap-2 lg:flex-row">
      <fieldset className="capsule max-lg:flex-col max-lg:rounded-[1.65rem]">
        <legend className="sr-only">{text.choose}</legend>
        {SKIES.map((name) => (
          <label key={name} className="max-lg:px-3! max-lg:text-[0.95rem]!">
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
      <div className="capsule motion-reduce:hidden">
        <button
          type="button"
          onClick={() => setIsStill((still) => !still)}
          aria-label={isStill ? text.play : text.pause}
          title={isStill ? text.play : text.pause}
          className="px-0!"
        >
          <svg viewBox="0 0 20 20" className="size-5" fill="currentColor" aria-hidden="true">
            {isStill ? (
              <path d="M6 4.2v11.6a.9.9 0 0 0 1.4.8l8.7-5.8a.9.9 0 0 0 0-1.6L7.4 3.4A.9.9 0 0 0 6 4.2z" />
            ) : (
              <path d="M5.5 3.5h2.6v13H5.5zM11.9 3.5h2.6v13h-2.6z" />
            )}
          </svg>
        </button>
      </div>
    </div>
  );
}

/** The next hours on the sheet, with the line of their temperatures. */
function Hours({ text }: { text: Content["hero"] }) {
  return (
    <BySky>
      {(name) => {
        const { hours, from } = text.skies[name];
        const all = hours.map(([, temperature]) => temperature);
        const top = Math.max(...all);
        const span = Math.max(4, top - Math.min(...all));
        const points = all.map((temperature, i) => [
          ((i + 0.5) / all.length) * 100,
          6 + ((top - temperature) / span) * 28,
        ]);
        return (
          <div className="relative w-full" aria-hidden="true">
            <svg
              viewBox="0 0 100 40"
              preserveAspectRatio="none"
              className="absolute inset-x-0 top-[4.6rem] hidden h-10 w-full md:block"
            >
              <path
                d={smooth(points)}
                fill="none"
                stroke="var(--line)"
                strokeWidth="3.5"
                strokeLinecap="round"
                vectorEffect="non-scaling-stroke"
              />
            </svg>
            <ol className="grid auto-cols-fr grid-flow-col text-center">
              {hours.map(([icon, temperature], i) => (
                <li key={i} className={`grid justify-items-center gap-1 ${i > 4 ? "max-sm:hidden" : ""}`}>
                  <span className="text-base text-ink-2">{i === 0 ? text.now : (from + i) % 24}</span>
                  <WeatherIcon name={icon} className="size-8" />
                  <span className="font-display text-[1.4rem] font-extrabold tabular-nums md:mt-11">
                    {degrees(temperature)}
                  </span>
                </li>
              ))}
            </ol>
          </div>
        );
      }}
    </BySky>
  );
}

/** A calm curve through all the points, without overshooting one. */
function smooth(points: readonly (readonly number[])[]) {
  return points
    .map(([x, y], i) => {
      if (i === 0) return `M${x.toFixed(2)} ${y.toFixed(2)}`;
      const [px, py] = points[i - 1];
      const middle = ((px + x) / 2).toFixed(2);
      return `C${middle} ${py.toFixed(2)} ${middle} ${y.toFixed(2)} ${x.toFixed(2)} ${y.toFixed(2)}`;
    })
    .join("");
}

export function Hero({ lang }: { lang: Lang }) {
  const { hero, store } = content[lang];
  return (
    <>
      <div className="relative flex flex-col text-words [--focus:var(--words)] lg:min-h-[max(38rem,min(100svh-15rem,46rem))]">
        <div className="absolute inset-0 -bottom-12">
          <LivingSky />
        </div>
        <Header lang={lang} page="home" />
        <div className="page relative grid grow grid-cols-[minmax(0,1fr)_auto] content-start gap-x-3 gap-y-7 pt-7 pb-24 lg:content-center lg:gap-x-10 lg:gap-y-10 lg:pt-2 lg:pb-28">
          <div className="max-lg:col-span-2 lg:self-end">
            <h1 className="max-w-[12ch] text-[clamp(2.7rem,12vw,3.4rem)] leading-none lg:text-[clamp(3.9rem,6.1vw,5.75rem)]">
              {hero.title}
            </h1>
            <p className="mt-4 max-w-[34ch] text-[1.1rem] leading-normal lg:mt-7 lg:text-[1.35rem]">{hero.text}</p>
          </div>
          <div className="lg:col-start-2 lg:row-span-2 lg:row-start-1 lg:self-center lg:text-right">
            <BySky>
              {(name) => {
                const sky = hero.skies[name];
                return (
                  <>
                    <p className="sr-only">{hero.spoken(sky)}</p>
                    <div aria-hidden="true">
                      <BigNumber
                        value={sky.temperature}
                        className="[--size:clamp(9.5rem,54vw,13.5rem)] lg:[--size:clamp(16rem,24vw,22rem)]"
                      />
                      <p className="mt-5 text-[1.05rem] leading-snug lg:mt-8 lg:text-xl">
                        <strong className="font-display text-xl font-extrabold lg:text-2xl">
                          {degrees(sky.high)} / {degrees(sky.low)}
                        </strong>
                        <span className="mt-0.5 block">{sky.outlook}</span>
                      </p>
                    </div>
                  </>
                );
              }}
            </BySky>
          </div>
          <SkyChooser text={hero} />
        </div>
      </div>
      <div className="sheet">
        <TappableFrog
          label={hero.frog}
          className="on-edge right-4 w-[17.5rem] [--focus:var(--ink)] md:right-16 md:w-[24rem] lg:right-[max(6rem,calc(50vw-32rem))] lg:w-[28.5rem]"
        />
        <div className="page grid items-center gap-x-12 gap-y-9 pt-12 pb-4 md:pt-16 lg:grid-cols-[auto_minmax(0,1fr)]">
          <StoreButton text={store} className="max-sm:w-full" />
          <Hours text={hero} />
        </div>
      </div>
    </>
  );
}
