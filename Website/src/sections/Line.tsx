import { useEffect, useRef, useState, type CSSProperties, type PointerEvent } from "react";
import { degrees } from "../components/BigNumber";
import { Frog } from "../components/Frog";
import { Title } from "../components/Title";
import { content } from "../content";
import { CURVE, FIRST_HOUR, HOURS, SUNRISE, SUNSET, type Hour } from "../lib/example";
import { animate, easeInOut, easeOut, useStill } from "../lib/motion";
import type { Lang } from "../lib/site";

const LAST = HOURS.length - 1;
const across = (index: number) => (index / LAST) * 100;
/** Where a temperature stands, in percent of the height of the drawing. */
const down = (temperature: number) => 66 - ((temperature - 13) / 13) * 52;
/** The hours joined by curves, so that no corner shows at the warmest moment. */
const POINTS = CURVE.map((temperature, index) => [across(index), down(temperature)] as const);
const CURVES = POINTS.slice(1).map(([x, y], i) => {
  const [x0, y0] = POINTS[i];
  const [xBefore, yBefore] = POINTS[i - 1] ?? POINTS[i];
  const [xAfter, yAfter] = POINTS[i + 2] ?? POINTS[i + 1];
  return [x0 + (x - xBefore) / 6, y0 + (y - yBefore) / 6, x - (xAfter - x0) / 6, y - (yAfter - y0) / 6, x, y] as const;
});
const path = CURVES.reduce(
  (drawn, curve) => `${drawn}C${curve.map((value) => value.toFixed(2)).join(" ")}`,
  `M${POINTS[0].map((value) => value.toFixed(2)).join(" ")}`,
);
/** How high the drawn line is between two hours. */
function height(position: number) {
  const i = Math.min(LAST - 1, Math.floor(position));
  const t = position - i;
  const [, a, , b, , end] = CURVES[i];
  return (1 - t) ** 3 * POINTS[i][1] + 3 * (1 - t) ** 2 * t * a + 3 * (1 - t) * t ** 2 * b + t ** 3 * end;
}
const placeOf = (position: number) => ({ "--x": `${across(position)}%`, "--y": `${height(position)}%` });

/** The warmest hour of the second day. There the frog stops. */
const FIRST = 26;
const FIRST_PLACE = placeOf(FIRST) as CSSProperties;
const WALK = 2600;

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
  /** The hour under the frog, and the one it is on its way to. Keys count on from the second. */
  const [index, setIndex] = useState(FIRST);
  const [goal, setGoal] = useState(FIRST);
  const area = useRef<HTMLDivElement>(null);
  const position = useRef(FIRST);
  const stop = useRef<() => void>(undefined);
  const isStill = useStill();
  const hour = HOURS[index];

  /** Straight into the styles, so that the frog glides and only a new hour renders anything. */
  function place(next: number) {
    position.current = next;
    for (const [name, value] of Object.entries(placeOf(next))) area.current?.style.setProperty(name, value);
    setIndex(Math.round(next));
  }
  function glide(to: number) {
    stop.current?.();
    setGoal(Math.round(to));
    if (isStill) return place(to);
    const from = position.current;
    stop.current = animate(260, (share) => place(from + (to - from) * easeOut(share)));
  }

  // When it first comes into sight, the frog walks along the line while the line is drawn. It shows what one can do.
  useEffect(() => {
    if (!document.documentElement.classList.contains("moves") || !area.current) return;
    const watcher = new IntersectionObserver(
      ([entry]) => {
        // Until then it waits at the beginning, so nothing jumps back when it sets off.
        if (!entry.isIntersecting) return place(0);
        watcher.disconnect();
        if (document.documentElement.hasAttribute("data-still")) return place(FIRST);
        stop.current = animate(WALK, (share) => {
          if (!document.documentElement.hasAttribute("data-still")) return place(FIRST * easeInOut(share));
          stop.current?.();
          place(FIRST);
        });
      },
      { rootMargin: "0px 0px -25% 0px" },
    );
    watcher.observe(area.current);
    return () => {
      watcher.disconnect();
      stop.current?.();
    };
  }, []);

  const clock = ({ hour }: Hour) => `${lang === "en" ? String(hour).padStart(2, "0") : hour}:00`;
  const number = new Intl.NumberFormat(lang === "en" ? "en-GB" : "cs-CZ", { minimumFractionDigits: 1 });
  const whenOf = (hour: Hour) => `${text.days[hour.day]} ${clock(hour)}`;
  const fallOf = ({ rain }: Hour) =>
    rain > 0 ? `${text.rain} ${number.format(rain)}\u00a0${text.rainUnit}` : text.dry;
  // As the app does it: metres per second where people are used to them.
  const windOf = ({ wind }: Hour) =>
    `${text.wind} ${text.windUnit === "m/s" ? Math.round(wind / 3.6) : wind}\u00a0${text.windUnit}`;
  const next = HOURS[goal];

  function follow(event: PointerEvent) {
    const box = area.current?.getBoundingClientRect();
    if (!box) return;
    const share = (event.clientX - box.left) / box.width;
    const to = Math.min(LAST, Math.max(0, share * LAST));
    if (event.type === "pointerdown") return glide(to);
    stop.current?.();
    setGoal(Math.round(to));
    place(to);
  }

  return (
    <section className="page part" aria-labelledby="line">
      <Title id="line" text={text.title} />
      <p className="lede mt-6 max-w-[46ch]" data-enter="rise" style={{ "--n": 2 } as CSSProperties}>
        {text.text}
      </p>

      <div className="mt-14 flex flex-wrap items-end gap-x-6 gap-y-3 md:mt-20" aria-hidden="true">
        <strong className="line-now">{degrees(hour.temperature)}</strong>
        <span className="grid gap-0.5 pb-0.5">
          <span className="text-[1.15rem] font-semibold tracking-[-0.02em]">{whenOf(hour)}</span>
          <span className="text-ink-2 tabular-nums">
            {fallOf(hour)} · {windOf(hour)}
          </span>
        </span>
      </div>

      <div
        ref={area}
        className="line"
        data-enter="line"
        style={FIRST_PLACE}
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
            <i
              key={index}
              className="line-rain"
              style={{ left: `${across(index)}%`, height: `${4 + rain * 7}%`, "--at": index / LAST } as CSSProperties}
            />
          ))}
          <svg viewBox="0 0 100 100" preserveAspectRatio="none" className="line-curve">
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
              style={{ left: `${across(turn)}%`, top: `${down(CURVE[turn])}%`, "--at": turn / LAST } as CSSProperties}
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
            value={goal}
            onChange={(event) => glide(Number(event.target.value))}
            aria-label={text.slider}
            aria-valuetext={`${whenOf(next)}, ${degrees(next.temperature)}, ${fallOf(next)}, ${windOf(next)}`}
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
