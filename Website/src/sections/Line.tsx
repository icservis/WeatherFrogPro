import { useRef, useState, type CSSProperties, type PointerEvent } from "react";
import { degrees } from "../components/BigNumber";
import { Frog } from "../components/Frog";
import { Title } from "../components/Title";
import { content } from "../content";
import { CURVE, FIRST_HOUR, HOURS, SUNRISE, SUNSET, type Hour } from "../lib/example";
import type { Lang } from "../lib/site";

const LAST = HOURS.length - 1;
const across = (index: number) => (index / LAST) * 100;
/** Where a temperature stands, in percent of the height of the drawing. */
const down = (temperature: number) => 66 - ((temperature - 13) / 13) * 52;
/** The hours joined by curves, so that no corner shows at the warmest moment. */
const POINTS = CURVE.map((temperature, index) => [across(index), down(temperature)] as const);
const path = POINTS.slice(1).reduce(
  (drawn, [x, y], i) => {
    const [x0, y0] = POINTS[i];
    const [xBefore, yBefore] = POINTS[i - 1] ?? POINTS[i];
    const [xAfter, yAfter] = POINTS[i + 2] ?? POINTS[i + 1];
    const curve = [x0 + (x - xBefore) / 6, y0 + (y - yBefore) / 6, x - (xAfter - x0) / 6, y - (yAfter - y0) / 6, x, y];
    return `${drawn}C${curve.map((value) => value.toFixed(2)).join(" ")}`;
  },
  `M${POINTS[0].map((value) => value.toFixed(2)).join(" ")}`,
);

/** The warmest and the coldest moments carry their number. */
const TOPS = [2, 26, 50];
const TURNS = [...TOPS, 15, 39, 63];
const MIDNIGHTS = [0, 1, 2].map((day) => 24 * (day + 1) - FIRST_HOUR);
const NIGHTS = MIDNIGHTS.map((midnight) => ({
  from: across(midnight - (24 - SUNSET)),
  width: across(24 - SUNSET + SUNRISE),
}));
/** The name of a day stands at its beginning. */
const DAYS = [0, ...MIDNIGHTS];
const TICKS = HOURS.filter(({ index, hour }) => index > 0 && index < LAST && hour % 6 === 0);

export function Line({ lang }: { lang: Lang }) {
  const text = content[lang].line;
  const [index, setIndex] = useState(26);
  const area = useRef<HTMLDivElement>(null);
  const hour = HOURS[index];

  const clock = ({ hour }: Hour) => `${lang === "en" ? String(hour).padStart(2, "0") : hour}:00`;
  const number = new Intl.NumberFormat(lang === "en" ? "en-GB" : "cs-CZ", { minimumFractionDigits: 1 });
  const when = `${text.days[hour.day]} ${clock(hour)}`;
  const fall = hour.rain > 0 ? `${text.rain} ${number.format(hour.rain)}\u00a0${text.rainUnit}` : text.dry;
  const wind = `${text.wind} ${hour.wind}\u00a0${text.windUnit}`;

  function follow(event: PointerEvent) {
    const box = area.current?.getBoundingClientRect();
    if (!box) return;
    const share = (event.clientX - box.left) / box.width;
    setIndex(Math.min(LAST, Math.max(0, Math.round(share * LAST))));
  }

  return (
    <section className="page part" aria-labelledby="line">
      <Title id="line" text={text.title} />
      <p className="lede mt-6 max-w-[46ch]">{text.text}</p>

      <div className="mt-14 flex flex-wrap items-end gap-x-6 gap-y-3 md:mt-20" aria-hidden="true">
        <strong className="line-now">{degrees(hour.temperature)}</strong>
        <span className="grid gap-0.5 pb-0.5">
          <span className="text-[1.15rem] font-semibold tracking-[-0.02em]">{when}</span>
          <span className="text-ink-2 tabular-nums">
            {fall} · {wind}
          </span>
        </span>
      </div>

      <div
        ref={area}
        className="line"
        style={{ "--x": `${across(index)}%`, "--y": `${down(CURVE[index])}%` } as CSSProperties}
        onPointerDown={(event) => {
          event.currentTarget.setPointerCapture(event.pointerId);
          follow(event);
        }}
        onPointerMove={(event) => {
          if (event.buttons > 0) follow(event);
        }}
      >
        <div className="line-drawing" aria-hidden="true">
          {NIGHTS.map(({ from, width }) => (
            <i key={from} className="line-night" style={{ left: `${from}%`, width: `${width}%` }} />
          ))}
          {HOURS.filter(({ rain }) => rain > 0).map(({ index, rain }) => (
            <i key={index} className="line-rain" style={{ left: `${across(index)}%`, height: `${4 + rain * 7}%` }} />
          ))}
          <svg viewBox="0 0 100 100" preserveAspectRatio="none" className="absolute inset-0 size-full">
            <defs>
              <linearGradient id="line-warmth" gradientUnits="userSpaceOnUse" x1="0" x2="0" y1={down(26)} y2={down(13)}>
                <stop offset="0" stopColor="var(--hot)" />
                <stop offset="1" stopColor="var(--cool)" />
              </linearGradient>
            </defs>
            <path d={path} fill="none" stroke="url(#line-warmth)" strokeWidth="4" vectorEffect="non-scaling-stroke" />
          </svg>
          {TURNS.map((turn) => (
            <span
              key={turn}
              className={`line-turn ${turn < 6 ? "max-md:hidden" : ""} ${TOPS.includes(turn) ? "is-top" : ""} ${Math.abs(turn - index) < 3 ? "opacity-0" : ""}`}
              style={{ left: `${across(turn)}%`, top: `${down(CURVE[turn])}%` }}
            >
              {degrees(HOURS[turn].temperature)}
            </span>
          ))}
          <i className="line-hair" />
          <i className="line-dot" />
        </div>
        <div className="line-frog">
          <Frog className="on-edge inset-x-0" />
          <input
            type="range"
            min={0}
            max={LAST}
            value={index}
            onChange={(event) => setIndex(Number(event.target.value))}
            aria-label={text.slider}
            aria-valuetext={`${when}, ${degrees(hour.temperature)}, ${fall}, ${wind}`}
            className="line-slider"
          />
        </div>
        <div className="line-time" aria-hidden="true">
          {TICKS.map(({ index, hour }) => (
            <span key={index} className={hour % 12 ? "max-md:hidden" : ""} style={{ left: `${across(index)}%` }}>
              {hour}
            </span>
          ))}
          {DAYS.map((from, i) => (
            <strong key={from} style={{ left: `${across(from)}%` }}>
              <span className="max-md:hidden">{text.days[i]}</span>
              <span className="md:hidden">{text.daysShort[i]}</span>
            </strong>
          ))}
        </div>
      </div>
      <p className="needs-script small mt-8">{text.hint}</p>
    </section>
  );
}
