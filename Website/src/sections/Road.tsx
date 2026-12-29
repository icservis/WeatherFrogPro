import { useState } from "react";
import { degrees } from "../components/BigNumber";
import { WeatherIcon, type IconName } from "../components/WeatherIcon";
import { content } from "../content";
import type { Lang } from "../lib/site";

/** Our own drawing, seen from the seat: `way` 0 is where one starts, 1 the horizon. */
const WIDTH = 560;
const HEIGHT = 700;
function point(way: number) {
  const near = 1 - way;
  return {
    x: 278 + Math.sin(way * 8.2 + 0.35) * (150 * near ** 0.8 + 16),
    y: 150 + 560 * near ** 1.25,
    width: 9 + 74 * near ** 1.5,
  };
}
const steps = Array.from({ length: 61 }, (_, i) => point(-0.03 + (i / 60) * 1.03));
const side = (sign: 1 | -1, share: number) =>
  steps.map(({ x, y, width }) => `${(x + (sign * share * width) / 2).toFixed(1)} ${y.toFixed(1)}`);
const ribbon = (share: number) => `M${side(-1, share).join("L")}L${side(1, share).reverse().join("L")}Z`;

/** The dashes in the middle get shorter and closer with the distance. */
const dashes = Array.from({ length: 22 }, (_, i) => {
  const [a, b] = [point(i / 22), point(i / 22 + 0.022)];
  return `M${a.x.toFixed(1)} ${a.y.toFixed(1)}L${b.x.toFixed(1)} ${b.y.toFixed(1)}`;
});

const STOPS = [0.075, 0.26, 0.45, 0.66, 0.93];
const TREES: readonly (readonly [number, number, number])[] = [
  [58, 640, 1.25],
  [92, 672, 1],
  [500, 600, 1.2],
  [470, 632, 0.85],
  [44, 470, 0.85],
  [76, 484, 0.7],
  [520, 455, 0.8],
  [492, 470, 0.62],
  [150, 372, 0.5],
  [404, 340, 0.45],
  [426, 346, 0.38],
  [178, 296, 0.34],
  [360, 268, 0.28],
];

interface Reading {
  minutes: number;
  icon: IconName;
  temperature: number;
}
/** Three times of leaving for the same made-up drive. */
const DRIVES: readonly { leave: number; readings: readonly (readonly [IconName, number])[] }[] = [
  {
    leave: 8,
    readings: [
      ["partly", 9],
      ["rain", 7],
      ["rain", 6],
      ["cloud", 8],
      ["snow", 0],
    ],
  },
  {
    leave: 11,
    readings: [
      ["sun", 11],
      ["sun", 10],
      ["partly", 10],
      ["rain", 9],
      ["rain", 5],
    ],
  },
  {
    leave: 14,
    readings: [
      ["sun", 13],
      ["partly", 12],
      ["partly", 12],
      ["cloud", 9],
      ["cloud", 6],
    ],
  },
];
const MINUTES = [0, 65, 110, 195, 280];

export function Road({ lang }: { lang: Lang }) {
  const text = content[lang].road;
  const [chosen, setChosen] = useState(0);
  const drive = DRIVES[chosen];
  const clock = (minutes: number) => {
    const hour = Math.floor(minutes / 60);
    return `${lang === "en" ? String(hour).padStart(2, "0") : hour}:${String(minutes % 60).padStart(2, "0")}`;
  };
  const readings: Reading[] = drive.readings.map(([icon, temperature], i) => ({
    minutes: drive.leave * 60 + MINUTES[i],
    icon,
    temperature,
  }));

  return (
    <section
      className="page grid items-center gap-x-20 gap-y-10 pt-24 md:pt-40 lg:grid-cols-[1fr_minmax(0,34rem)]"
      aria-labelledby="road"
    >
      <div>
        <h2 id="road" className="text-[clamp(2.1rem,5vw,3.6rem)]">
          {text.title}
        </h2>
        <p className="mt-5 max-w-[44ch] text-ink-2">{text.text}</p>
        <fieldset className="needs-script mt-8">
          <legend className="mb-2 text-base font-semibold">{text.leave}</legend>
          <div className="capsule bg-well!">
            {DRIVES.map(({ leave }, i) => (
              <label key={leave}>
                <input
                  type="radio"
                  name="leave"
                  value={leave}
                  checked={chosen === i}
                  onChange={() => setChosen(i)}
                  className="sr-only"
                />
                <span className="tabular-nums">{clock(leave * 60)}</span>
              </label>
            ))}
          </div>
        </fieldset>
        <p
          className="mt-8 min-h-[3.4em] max-w-[24ch] font-display text-[1.6rem] leading-tight font-extrabold text-link"
          aria-live="polite"
        >
          {text.summaries[chosen]}
        </p>
        <p className="mt-6 max-w-[44ch] text-base text-ink-2">{text.note}</p>
      </div>
      <div className="road">
        <svg viewBox={`0 0 ${WIDTH} ${HEIGHT}`} className="absolute inset-0 size-full" aria-hidden="true">
          <path
            d="M0 178L70 118L112 148L176 74L236 140L290 96L352 158L424 88L486 142L560 104V260H0Z"
            fill="var(--rock)"
          />
          <path
            d="M176 74L148 105L164 101L176 112L190 100L207 108ZM424 88L398 115L414 112L427 122L440 111L452 113ZM290 96L268 117L283 114L294 122L309 114ZM70 118L52 134L66 131L78 139L90 132Z"
            fill="var(--snow)"
          />
          <path d="M0 196C90 150 170 190 262 172S430 150 560 190V330H0Z" fill="var(--hill-far)" />
          <path d="M0 262C120 212 210 250 300 236S470 214 560 262V470H0Z" fill="var(--hill-mid)" />
          <path d="M0 396C130 330 240 392 340 366S500 344 560 384V620H0Z" fill="var(--hill-near)" />
          <path d="M0 560C120 500 250 548 360 520S500 500 560 540V700H0Z" fill="var(--meadow)" />
          <path d={ribbon(1.16)} fill="var(--verge)" />
          <path d={ribbon(1)} fill="var(--road)" />
          <g stroke="var(--dash)" strokeLinecap="round">
            {dashes.map((d, i) => (
              <path key={d} d={d} strokeWidth={(point(i / 22).width * 0.055).toFixed(1)} />
            ))}
          </g>
          {TREES.map(([x, y, size]) => (
            <g key={`${x} ${y}`} transform={`translate(${x} ${y}) scale(${size})`}>
              <rect x="-3" y="-8" width="6" height="16" rx="2" fill="var(--trunk)" />
              <path d="M0 -62C8 -44 20 -26 24 -8C10 -2 -10 -2 -24 -8C-20 -26 -8 -44 0 -62Z" fill="var(--tree)" />
            </g>
          ))}
        </svg>
        <ol>
          {readings.map(({ minutes, icon, temperature }, i) => {
            const { x, y } = point(STOPS[i]);
            const isWet = icon === "rain" || icon === "snow";
            return (
              <li
                key={i}
                className="road-stop"
                style={{ left: `${(x / WIDTH) * 100}%`, top: `${(y / HEIGHT) * 100}%` }}
              >
                <span
                  className={`road-shower ${isWet ? "is-wet" : ""} ${icon === "snow" ? "is-snow" : ""}`}
                  aria-hidden="true"
                >
                  <i />
                </span>
                <span className={`road-sign ${x > WIDTH / 2 ? "is-left" : "is-right"}`}>
                  <WeatherIcon name={icon} className="size-9 shrink-0" />
                  <span>
                    <span className="sr-only">
                      {text.stops[i]}, {clock(minutes)}, {text.weather[icon]}, {degrees(temperature)}
                    </span>
                    <span aria-hidden="true" className="block text-[0.95rem] leading-tight whitespace-nowrap">
                      {text.stops[i]}
                    </span>
                    <span aria-hidden="true" className="flex items-baseline gap-2 leading-tight tabular-nums">
                      <strong className="font-display text-[1.3rem] font-extrabold">{degrees(temperature)}</strong>
                      <span className="text-[0.95rem] text-ink-2">{clock(minutes)}</span>
                    </span>
                  </span>
                </span>
              </li>
            );
          })}
        </ol>
      </div>
    </section>
  );
}
