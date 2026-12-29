import { useRef, useState, type PointerEvent } from "react";
import { degrees } from "../components/BigNumber";
import { Frog } from "../components/Frog";
import { content } from "../content";
import { CURVE, HOURS, SUNRISE, SUNSET, type Hour } from "../lib/example";
import type { Lang } from "../lib/site";

const LAST = HOURS.length - 1;
/** Air on both sides, in percent of the width, so that the first and the last hour can be reached. */
const EDGE = 3;
const across = (index: number) => EDGE + (index / LAST) * (100 - 2 * EDGE);
/** Where a temperature stands, in percent of the height of the drawing. */
const down = (temperature: number) => 88 - ((temperature - 11) / 16) * 50;

const line = CURVE.map((temperature, index) => `${across(index).toFixed(2)} ${down(temperature).toFixed(2)}`);
const path = `M-1 ${down(CURVE[0] - 1).toFixed(2)}L${line.join("L")}L101 ${down(CURVE[LAST]).toFixed(2)}`;
/** The warmest and the coldest moments carry their number. */
const TOPS = [2, 26, 50];
const TURNS = [...TOPS, 15, 39, 63];

/** The name of a day stands where its sky is bright, about noon. Thursday begins at the edge. */
const NAMES_AT = [-0.8, 23, 47, 66];

/** The sky over the line: day and night side by side, grey where it rains. */
const sky = (() => {
  const stops: string[] = [];
  const add = (index: number, color: string) => stops.push(`${color} ${across(index).toFixed(1)}%`);
  for (const { index, hour, rain } of HOURS) {
    const isWet = rain > 0;
    if (index === 0) add(0, "var(--day)");
    if (hour === SUNSET - 3) add(index, isWet ? "var(--wet)" : "var(--day)");
    if (hour === SUNSET - 1) add(index, "var(--dusk)");
    if (hour === SUNSET + 1) add(index, "var(--dark)");
    if (hour === SUNRISE - 1) add(index, isWet ? "var(--wet-dark)" : "var(--dark)");
    if (hour === SUNRISE + 1 && !isWet) add(index, "var(--dawn)");
    if (hour === SUNRISE + 4) add(index, isWet ? "var(--wet)" : "var(--day)");
  }
  add(LAST, "var(--wet)");
  return `linear-gradient(90deg, ${stops.join(", ")})`;
})();

const nights = [0, 1, 2].map((day) => ({
  left: across(SUNSET + 1 + 24 * day - 14),
  width: across(8) - across(0),
}));
const wet = HOURS.filter(({ rain }) => rain > 0);
const wetFrom = across(wet[0].index - 0.5);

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
    const share = ((event.clientX - box.left) / box.width) * 100;
    setIndex(Math.min(LAST, Math.max(0, Math.round(((share - EDGE) / (100 - 2 * EDGE)) * LAST))));
  }

  return (
    <section className="pt-24 md:pt-36" aria-labelledby="line">
      <div className="page grid items-end gap-x-16 gap-y-5 md:grid-cols-[1.1fr_1fr]">
        <h2 id="line" className="text-[clamp(2.1rem,5vw,3.6rem)]">
          {text.title}
        </h2>
        <p className="max-w-[46ch] text-ink-2">{text.text}</p>
      </div>
      <div
        ref={area}
        className="line-area relative mt-10 cursor-ew-resize touch-pan-y select-none md:mt-14"
        onPointerDown={(event) => {
          event.currentTarget.setPointerCapture(event.pointerId);
          follow(event);
        }}
        onPointerMove={(event) => {
          if (event.buttons > 0) follow(event);
        }}
      >
        <div className="relative h-[17rem] overflow-hidden md:h-[23rem]" style={{ backgroundImage: sky }}>
          {nights.map(({ left, width }) => (
            <div key={left} className="line-stars" style={{ left: `${left}%`, width: `${width}%` }} />
          ))}
          <div className="line-cloud line-cloud-a" />
          <div className="line-cloud line-cloud-b" />
          <div className="line-wet" style={{ left: `${wetFrom - 5}%` }}>
            <i />
            <b />
          </div>
          <svg
            viewBox="0 0 100 100"
            preserveAspectRatio="none"
            className="absolute inset-0 size-full"
            aria-hidden="true"
          >
            <defs>
              <linearGradient id="line-warmth" gradientUnits="userSpaceOnUse" x1="0" x2="0" y1={down(26)} y2={down(13)}>
                <stop offset="0" stopColor="var(--hot)" />
                <stop offset="0.55" stopColor="var(--warm)" />
                <stop offset="1" stopColor="var(--mild)" />
              </linearGradient>
              <linearGradient id="line-glow" gradientUnits="userSpaceOnUse" x1="0" x2="0" y1={down(26)} y2="100">
                <stop offset="0" stopColor="var(--hot)" stopOpacity="0.3" />
                <stop offset="0.6" stopColor="var(--mild)" stopOpacity="0.16" />
                <stop offset="1" stopColor="var(--mild)" stopOpacity="0" />
              </linearGradient>
            </defs>
            <path d={`${path}V101H-1Z`} fill="var(--paper)" />
            <path d={`${path}V101H-1Z`} fill="url(#line-glow)" />
            <path
              d={path}
              fill="none"
              stroke="url(#line-warmth)"
              strokeWidth="6"
              strokeLinejoin="round"
              vectorEffect="non-scaling-stroke"
            />
          </svg>
          {text.days.map((day, i) => (
            <span
              key={day}
              className={`line-day ${i === text.days.length - 1 ? "is-dark" : ""}`}
              style={{ left: `${across(NAMES_AT[i])}%` }}
            >
              <span className="max-md:hidden">{day}</span>
              <span className="md:hidden">{text.daysShort[i]}</span>
            </span>
          ))}
          {TURNS.map((turn) => (
            <span
              key={turn}
              className={`line-turn ${Math.abs(turn - index) < 3 ? "opacity-0" : ""} ${TOPS.includes(turn) ? "is-top" : ""} ${turn < 6 ? "max-md:hidden" : ""}`}
              style={{ left: `${across(turn)}%`, top: `${down(CURVE[turn])}%` }}
            >
              {degrees(HOURS[turn].temperature)}
            </span>
          ))}
        </div>
        <div
          className="line-reading"
          style={{ "--x": `${across(index)}%`, "--y": `${down(CURVE[index])}%` } as React.CSSProperties}
        >
          <i className="line-hair" />
          <i className="line-dot" />
        </div>
        <div className="line-card" style={{ "--x": across(index) / 100 } as React.CSSProperties}>
          <Frog className="on-edge left-1/2 w-40 -translate-x-1/2" />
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
          <div className="line-paper" aria-hidden="true">
            <span className="text-base text-ink-2">{when}</span>
            <strong className="font-display text-[2.6rem] leading-none font-extrabold tabular-nums">
              {degrees(hour.temperature)}
            </strong>
            <span className="text-base whitespace-nowrap">{fall}</span>
            <span className="text-base whitespace-nowrap text-ink-2">{wind}</span>
          </div>
        </div>
        <p className="needs-script page pt-4 text-center text-base text-ink-2">{text.hint}</p>
      </div>
    </section>
  );
}
