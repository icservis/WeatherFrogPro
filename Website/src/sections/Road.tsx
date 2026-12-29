import { useState, type CSSProperties } from "react";
import { degrees } from "../components/BigNumber";
import { Title } from "../components/Title";
import { WeatherIcon, type IconName } from "../components/WeatherIcon";
import { content } from "../content";
import type { Lang } from "../lib/site";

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
/** After leaving. */
const MINUTES = [0, 65, 110, 195, 280];

/** The road in the colours of its weather, from stop to stop. */
const COLOURS: Partial<Record<IconName, string>> = {
  sun: "#ffc531",
  partly: "#cfd9e6",
  cloud: "#8494a8",
  rain: "#3f9cff",
  snow: "#ffffff",
};

/** A drive as one plain line: where one is, when, and the weather there. Our own drawing, not a map. */
export function Road({ lang }: { lang: Lang }) {
  const text = content[lang].road;
  const [chosen, setChosen] = useState(0);
  const { leave, readings } = DRIVES[chosen];
  const clock = (minutes: number) => {
    const hour = Math.floor(minutes / 60);
    return `${lang === "en" ? String(hour).padStart(2, "0") : hour}:${String(minutes % 60).padStart(2, "0")}`;
  };
  const far = MINUTES[MINUTES.length - 1];
  const colours = readings.map(([icon], i) => `${COLOURS[icon]} ${((MINUTES[i] / far) * 100).toFixed(1)}%`).join(", ");

  return (
    <section className="deep" aria-labelledby="road">
      <div className="page part">
        <Title id="road" text={text.title} />
        <p className="lede mt-6 max-w-[46ch]" data-enter="rise" style={{ "--n": 2 } as CSSProperties}>
          {text.text}
        </p>

        <div className="mt-16 flex flex-wrap items-center justify-between gap-x-10 gap-y-6 md:mt-24">
          <p className="max-w-[44ch] text-[1.4rem] leading-snug font-medium tracking-[-0.025em]" aria-live="polite">
            {text.summaries[chosen]}
          </p>
          <fieldset className="needs-script flex items-center gap-4">
            <legend className="sr-only">{text.leave}</legend>
            <span className="small" aria-hidden="true">
              {text.leave}
            </span>
            <span className="choice">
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
            </span>
          </fieldset>
        </div>

        {/* Another time of leaving is another drive: the new key lets it start again. */}
        <div data-enter="road">
          <ol key={chosen} className="road" style={{ "--colours": colours } as CSSProperties}>
            {readings.map(([icon, temperature], i) => {
              const time = clock(leave * 60 + MINUTES[i]);
              return (
                <li key={i} style={{ "--way": MINUTES[i] / far } as CSSProperties}>
                  <span className="sr-only">
                    {text.stops[i]}, {time}, {text.weather[icon]}, {degrees(temperature)}
                  </span>
                  <span className="road-weather" aria-hidden="true">
                    <WeatherIcon name={icon} className="size-8 md:size-9" />
                    <strong>{degrees(temperature)}</strong>
                  </span>
                  <span className="road-stop" aria-hidden="true">
                    <span className="font-medium">{text.stops[i]}</span>
                    <span className="small tabular-nums">{time}</span>
                  </span>
                </li>
              );
            })}
            <li className="road-car" aria-hidden="true" />
          </ol>
        </div>
        <p className="small mt-14 border-t border-rule pt-5">{text.note}</p>
      </div>
    </section>
  );
}
