import { memo, useEffect, useRef, useState, type CSSProperties, type PointerEvent, type ReactNode } from "react";
import { BigNumber, degrees } from "../components/BigNumber";
import { Frog } from "../components/Frog";
import { Title } from "../components/Title";
import { WeatherIcon, type IconName } from "../components/WeatherIcon";
import { content } from "../content";
import { across, clockOf, dayOf, height, HOURS, LAST, PHONE, WIDE, type Drawing } from "../lib/chart";
import { animate, easeInOut, easeOut, isAside, isStill, useMeant, useStarted, useStill } from "../lib/motion";
import type { Lang } from "../lib/site";

/** Late in the morning of the second day, on the way up to the warmest hour. There the reading stops. */
const FIRST = 20;
const WALK = 2600;

const PICTURES = import.meta.glob<string>("../assets/chart/*.webp", { eager: true, import: "default" });
const SIGNS: Record<string, IconName> = {
  "sun.max": "sun",
  "cloud.sun": "partly",
  "moon.stars": "moon",
  "cloud.moon": "moonCloud",
  cloud: "cloud",
};

/** A place in the pixels of the app: see `--u` in line.css. */
const px = (value: number) => `calc(${value} * var(--u))`;
const at = (x: number, y: number) => ({ left: px(x), top: px(y) });
const slotOf = (drawing: Drawing, x: number) => Math.round((x - drawing.first) / drawing.hour);

/** Where the reading stands in both drawings. */
const placeOf = (hour: number) => ({
  "--hour": `${hour}`,
  "--wide-y": `${height(WIDE, hour)}`,
  "--phone-y": `${height(PHONE, hour)}`,
});
const FIRST_PLACE = placeOf(FIRST);
/** Where the styles find the rows and the edge that the frog holds. */
const layoutOf = (drawing: Drawing) => ({
  "--long": drawing.width,
  "--tall": drawing.height,
  "--first": drawing.first,
  "--step": drawing.hour,
  "--rain-row": drawing.rain,
  "--wind-row": drawing.wind,
  "--room": drawing.rainRoom,
  "--edge": drawing.heights[0],
});
const WIDE_LAYOUT = { ...layoutOf(WIDE), "--reading": WIDE.reading } as CSSProperties;
const PHONE_LAYOUT = layoutOf(PHONE) as CSSProperties;

function Layer({ name, drawing, className }: { name: string; drawing: Drawing; className: string }) {
  const picture = (theme: string) => PICTURES[`../assets/chart/${name.replace("-", `-${theme}-`)}.webp`];
  return (
    <picture>
      <source media="(prefers-color-scheme: dark)" srcSet={picture("dark")} />
      <img
        src={picture("light")}
        alt=""
        width={drawing.width}
        height={drawing.height}
        loading="lazy"
        className={className}
      />
    </picture>
  );
}

/** What stands on the painted sky and paper: the rain and the signs of the weather. */
const Marks = memo(function Marks({ drawing }: { drawing: Drawing }) {
  return (
    <>
      {drawing.dry.map((x) => (
        <i key={x} className="chart-dry" style={at(x, drawing.rain)} />
      ))}
      {drawing.bars.map(([x, width, tall]) => (
        <i
          key={x}
          className="chart-rain"
          style={
            {
              ...at(x, drawing.rain),
              width: px(width),
              height: px(tall),
              "--at": x / drawing.width,
            } as CSSProperties
          }
        />
      ))}
      {drawing.signs.map(({ slot, name, x, y, cloud, drop, shade: [light, dark] }) => (
        <span
          key={slot}
          className="chart-sign"
          style={
            {
              ...at(x, y),
              "--cloud": cloud,
              "--drop": drop,
              "--shade": `light-dark(rgb(0 0 0 / ${light}), rgb(0 0 0 / ${dark}))`,
              "--at": x / drawing.width,
            } as CSSProperties
          }
        >
          <WeatherIcon name={SIGNS[name] ?? "rain"} className="size-full" />
        </span>
      ))}
    </>
  );
});

/** The hours of one drawing with the reading on them. Words that the light of the hour would cross step aside. */
function Hours({ kind, now, index, factor }: { kind: "wide" | "phone"; now: string; index: number; factor: number }) {
  const drawing = kind === "wide" ? WIDE : PHONE;
  const beam = index > 0 ? across(drawing, index) : -100;
  const aside = (x: number, width: number) => (Math.abs(x - beam) < width / 2 + 5 ? " is-aside" : "");
  return (
    <>
      <Layer name={`${kind}-ground`} drawing={drawing} className="chart-ground" />
      <i className="chart-halo" />
      <Layer name={`${kind}-line`} drawing={drawing} className="chart-line" />
      <i className="chart-beam" />
      <strong
        className={`chart-word chart-hour is-now${aside(drawing.first + 2.5, 27)}`}
        style={at(drawing.first + 2.5, drawing.hours + 8)}
      >
        {now}
      </strong>
      {drawing.labels.map(([x, clock]) => (
        <span key={x} className={`chart-word chart-hour${aside(x, 16)}`} style={at(x, drawing.hours + 8)}>
          {clock}
        </span>
      ))}
      {drawing.figures.map(([x, y, celsius]) => (
        <span key={x} className={`chart-word chart-figure${aside(x, 28)}`} style={at(x, y)}>
          {degrees(celsius)}
        </span>
      ))}
      {drawing.sums.map(([x, y, amount]) => (
        <span key={x} className={`chart-word chart-sum${aside(x, 38)}`} style={at(x, y)}>
          {amount}&nbsp;mm
        </span>
      ))}
      {drawing.winds.map(([x, turn]) => (
        <span key={x} className={`chart-word chart-wind${aside(x, 32)}`} style={at(x, drawing.wind + 8)}>
          <svg viewBox="0 0 12 12" style={{ rotate: `${turn}deg` }}>
            <path d="M6 10.8V1.6M2.4 5.2 6 1.6l3.6 3.6" />
          </svg>
          {Math.round(HOURS[slotOf(drawing, x)].wind * factor)}
        </span>
      ))}
      <Marks drawing={drawing} />
      <i className="chart-dot" />
    </>
  );
}

function Row({ name, isWet = false, children }: { name: string; isWet?: boolean; children: ReactNode }) {
  return (
    <span className="chart-row">
      {name} <b className={isWet ? "is-wet" : ""}>{children}</b>
    </span>
  );
}

export function Line({ lang }: { lang: Lang }) {
  const text = content[lang].line;
  /** The hour that is read, and the one it is on its way to. Keys count on from the second. */
  const [index, setIndex] = useState(FIRST);
  const [goal, setGoal] = useState(FIRST);
  const area = useRef<HTMLDivElement>(null);
  const hours = useRef<HTMLDivElement>(null);
  const position = useRef(FIRST);
  /** How far the hours could be pulled when they were last put in their place. */
  const measured = useRef(0);
  const stop = useRef<() => void>(undefined);
  /** Ends the wait for the walk below. */
  const unwatch = useRef<() => void>(undefined);
  /** Where a finger has come down. */
  const finger = useRef([0, 0]);
  const isMeant = useMeant();
  const isCalm = useStill();
  const hasStarted = useStarted();
  const hour = HOURS[index];

  /** Straight into the styles, so that the mark glides and only a new hour renders anything. */
  function place(next: number, to = next) {
    position.current = next;
    for (const [name, value] of Object.entries(placeOf(next))) area.current?.style.setProperty(name, value);
    setIndex(Math.round(next));
    setGoal(Math.round(to));
  }
  /** On a phone the hours are pulled, and what stands under the mark is read. */
  const road = () => (hours.current ? hours.current.scrollWidth - hours.current.clientWidth : 0);
  function lead(next: number, to = next) {
    place(next, to);
    measured.current = road();
    if (hours.current) hours.current.scrollLeft = (next / LAST) * measured.current;
  }
  function follow() {
    if (stop.current || !road()) return;
    // In a window that has just changed its size, the hours stand elsewhere without having been pulled.
    if (road() !== measured.current) return lead(position.current);
    place((hours.current!.scrollLeft / road()) * LAST);
  }
  function run(milliseconds: number, draw: (share: number) => void) {
    const end = animate(milliseconds, (share) => {
      draw(share);
      if (share === 1) stop.current = undefined;
    });
    stop.current = end;
  }
  /** Whoever chooses an hour has the line for themselves, even before the walk has begun. */
  function halt() {
    unwatch.current?.();
    stop.current?.();
    stop.current = undefined;
  }
  function glide(to: number) {
    halt();
    if (isCalm) return lead(to);
    const from = position.current;
    setGoal(Math.round(to));
    run(260, (share) => lead(from + (to - from) * easeOut(share), to));
  }

  // When it first comes into sight, the reading walks along the line while the line is drawn. It shows what one can do.
  useEffect(() => {
    if (!document.documentElement.classList.contains("moves") || !area.current) return;
    const watcher = new IntersectionObserver(
      ([entry]) => {
        // Until then it waits at the beginning, so nothing jumps back when it sets off.
        if (!entry.isIntersecting) return lead(0);
        watcher.disconnect();
        if (isStill()) return lead(FIRST);
        run(WALK, (share) => {
          if (!isStill()) return lead(FIRST * easeInOut(share));
          halt();
          lead(FIRST);
        });
      },
      { rootMargin: "0px 0px -25% 0px" },
    );
    watcher.observe(area.current);
    unwatch.current = () => watcher.disconnect();
    return halt;
  }, []);
  // The hours begin at the reading, and it stays when the window changes its size.
  useEffect(() => {
    if (!hours.current) return;
    const watcher = new ResizeObserver(() => lead(position.current));
    watcher.observe(hours.current);
    return () => watcher.disconnect();
  }, []);

  /** The wide drawing shows all hours at once, so the hour under the pointer is read. */
  function read(event: PointerEvent<HTMLDivElement>) {
    const isMouse = event.pointerType === "mouse";
    if (!isMouse && event.type === "pointermove" && event.buttons === 0) return;
    // Safari also tells of a mouse that rests while the page scrolls under it.
    if (isMouse && event.type !== "pointerdown" && !event.movementX && !event.movementY) return;
    if (!isMeant(event)) return;
    const box = event.currentTarget.getBoundingClientRect();
    const x = ((event.clientX - box.left) / box.width) * WIDE.width;
    const to = Math.min(LAST, Math.max(0, (x - WIDE.first) / WIDE.hour));
    // From far away it glides there, and then it stays under the pointer.
    if (event.type !== "pointermove" || Math.abs(to - position.current) > 3) return glide(to);
    halt();
    place(to);
  }

  const number = new Intl.NumberFormat(lang === "en" ? "en-GB" : "cs-CZ", {
    minimumFractionDigits: 1,
    maximumFractionDigits: 1,
  });
  const speed = (value: number) => `${Math.round(value * text.windFactor)}\u00a0${text.windUnit}`;
  const tell = (index: number) => {
    const { celsius, condition, rain, wind, gust, from } = HOURS[index];
    const clock = `${String(clockOf(index)).padStart(lang === "en" ? 2 : 1, "0")}:00`;
    return {
      when: (days: readonly string[]) => (index ? `${days[dayOf(index)]} ${clock}` : text.now),
      celsius: Math.round(celsius),
      condition: text.conditions[condition],
      rain: `${number.format(rain)}\u00a0mm`,
      wind: `${speed(wind)} ${text.compass[Math.round(from / 45) % 8]}`,
      gusts: speed(gust),
    };
  };
  const { when, celsius, condition, rain, wind, gusts } = tell(index);
  const next = tell(goal);
  const spoken = [
    next.when(text.days),
    degrees(next.celsius),
    next.condition,
    `${text.rain} ${next.rain}`,
    `${text.wind} ${next.wind}`,
    `${text.gusts} ${next.gusts}`,
  ].join(", ");

  return (
    <section className="page part" aria-labelledby="line">
      <Title id="line" text={text.title} />
      <p className="lede mt-6 max-w-[46ch]" data-enter="rise" style={{ "--n": 2 } as CSSProperties}>
        {text.text}
      </p>

      <div
        ref={area}
        className="chart"
        data-enter="line"
        style={
          {
            ...FIRST_PLACE,
            "--dot": hour.dot,
            "--ring": hour.ring,
            "--light": hour.light,
            "--halo": hour.halo,
          } as CSSProperties
        }
      >
        <div
          className="chart-wide"
          style={WIDE_LAYOUT}
          aria-hidden="true"
          onPointerDown={read}
          onPointerMove={read}
          onPointerUp={read}
        >
          <div className="chart-canvas">
            <Hours kind="wide" now={text.now} index={index} factor={text.windFactor} />
            <strong className="chart-title">{text.example}</strong>
            {WIDE.days[lang].map(([name, x, ink]) => (
              <span key={name} className="chart-word chart-day" style={{ ...at(x, 54), color: ink }}>
                {name}
              </span>
            ))}
            <span className="chart-shelf">
              <i className="frog-shadow" />
            </span>
            <span className="chart-frog">
              <Frog className="on-edge inset-x-0" />
            </span>
            <span className="chart-reading">
              <span className="chart-when">
                <b>{when(text.daysShort)}</b> {degrees(celsius)}
              </span>
              <span className="chart-condition">{condition}</span>
            </span>
            <span className="chart-reading is-rain">
              <Row name={text.rain} isWet={hour.rain > 0}>
                {rain}
              </Row>
            </span>
            <span className="chart-reading is-wind">
              <Row name={text.wind}>{wind}</Row>
              <Row name={text.gusts}>{gusts}</Row>
            </span>
          </div>
        </div>

        <div className="chart-phone" style={PHONE_LAYOUT} aria-hidden="true">
          <strong className="chart-title">{text.example}</strong>
          <div
            ref={hours}
            className="chart-hours"
            tabIndex={-1}
            onScroll={follow}
            onWheel={(event) => isAside(event.deltaX, event.deltaY) && halt()}
            onClick={halt}
            onTouchStart={({ touches }) => (finger.current = [touches[0].clientX, touches[0].clientY])}
            onTouchMove={({ touches }) => {
              const [x, y] = finger.current;
              if (isAside(touches[0].clientX - x, touches[0].clientY - y)) halt();
            }}
            onPointerDown={(event) => {
              if (event.pointerType !== "mouse") return;
              halt();
              event.currentTarget.setPointerCapture(event.pointerId);
            }}
            onPointerMove={(event) => {
              if (event.pointerType === "mouse" && event.buttons > 0) event.currentTarget.scrollLeft -= event.movementX;
            }}
          >
            <div className="chart-canvas">
              <Hours kind="phone" now={text.now} index={index} factor={text.windFactor} />
              {PHONE.days[lang].map(([name, from, to], day) => (
                <span key={name} className="chart-day-room" style={{ left: from, width: to - from }}>
                  <span className={day ? "chart-day" : "chart-day is-first"}>{name}</span>
                </span>
              ))}
            </div>
          </div>
          <div className="chart-sheet">
            <span className="chart-paper">
              <i className="frog-shadow" />
            </span>
            <span className="chart-frog">
              <Frog className="on-edge inset-x-0" />
            </span>
            <span className="chart-number">
              <BigNumber value={celsius} />
            </span>
            <span className="chart-words">
              <b className="chart-when">{when(text.daysShort)}</b>
              <span className="chart-condition">{condition}</span>
              <Row name={text.rain} isWet={hour.rain > 0}>
                {rain}
              </Row>
              <Row name={text.wind}>{wind}</Row>
            </span>
          </div>
        </div>

        <input
          type="range"
          min={0}
          max={LAST}
          value={goal}
          disabled={!hasStarted}
          onChange={(event) => glide(Number(event.target.value))}
          aria-label={text.slider}
          aria-valuetext={spoken}
          className="chart-slider"
        />
      </div>
      <p className="small mt-6">
        <span className="needs-script">{text.hint}</span> {text.madeUp}
      </p>
    </section>
  );
}
