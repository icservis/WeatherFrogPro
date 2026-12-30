import { useEffect, useRef, useState, type CSSProperties, type PointerEvent } from "react";
import dark from "../assets/road/skies-dark.webp";
import light from "../assets/road/skies-light.webp";
import { BigNumber, degrees } from "../components/BigNumber";
import { Frog } from "../components/Frog";
import { Title } from "../components/Title";
import { WeatherIcon, type IconName } from "../components/WeatherIcon";
import { content } from "../content";
import { animate, easeInOut, isStill, useMeant, useStarted, useStill } from "../lib/motion";
import {
  drive,
  drop,
  EARLIEST,
  END,
  GROUNDS,
  heightAt,
  heights,
  LATEST,
  paper,
  piece,
  sentence,
  SKIES,
  TOWNS,
  wayAt,
  type Reading,
} from "../lib/road";
import type { Lang } from "../lib/site";

/** Leaving at eight one drives into the snow. At noon it is dry all the way. */
const FIRST = 32;
const NOON = 48;
/** How the page shows what one can do, in milliseconds: it waits for the road, drives, rests, and leaves later. */
const WAIT = 1500;
const LEG = 1050;
const REST = 1500;
const LATER = 2800;

const SIGNS = { cloudy: "cloud", fog: "fog", rain: "rain", snow: "snow" } as const;
const signOf = ({ sky, isDay }: Reading): IconName => {
  if (sky === "clear") return isDay ? "sun" : "moon";
  if (sky === "partlyCloudy") return isDay ? "partly" : "moonCloud";
  return SIGNS[sky];
};
/** Which names have room under the line, as the app thins them out: see `.road-place` in road.css. */
const NAMED = ["", "is-beside", "is-between", "", "is-wider", ""];
const KINDS = ["wide", "phone"] as const;
const HOURS = [5, 7, 9, 11, 13, 15, 17, 19, 21];

const middle = (stop: number) => (TOWNS[stop].share + TOWNS[stop + 1].share) / 2;
const shareOf = (leave: number) => (leave - EARLIEST) / (LATEST - EARLIEST);
/** The stop that is nearest to a place on the road. */
function stopAt(place: number) {
  const far = TOWNS.map(({ share }) => Math.abs(share - place));
  return far.indexOf(Math.min(...far));
}

/** What moves between two times of leaving and between two stops. */
interface Look {
  celsius: number[];
  /** Where the blue dot is on the road, and the knob on the slider. */
  place: number;
  leave: number;
}
const lookOf = (leave: number, read: number): Look => ({
  celsius: drive(leave).map((stop) => stop.celsius),
  place: TOWNS[read].share,
  leave: shareOf(leave),
});
function stylesOf({ celsius, place, leave }: Look) {
  const line = heights(celsius);
  const styles: Record<string, string> = {
    "--place": place.toFixed(4),
    "--place-y": heightAt(line, place).toFixed(2),
    "--leave": leave.toFixed(4),
  };
  for (const kind of KINDS) styles[`--${kind}-way`] = `${(wayAt(GROUNDS[kind], place) * 100).toFixed(2)}%`;
  line.forEach((y, stop) => {
    styles[`--y${stop}`] = y.toFixed(2);
    styles[`--drop${stop}`] = drop(line, stop).toFixed(2);
  });
  return styles;
}
const FIRST_LOOK = lookOf(FIRST, END);
const FIRST_STYLES = stylesOf(FIRST_LOOK) as CSSProperties;
const FIRST_LINE = heights(FIRST_LOOK.celsius);

/** One sky after the other fades in over the last one, as in the app. All of them are in one picture. */
function StopSky({ stop, row }: { stop: number; row: number }) {
  const [{ now, before }, setRows] = useState({ now: row, before: row });
  if (row !== now) setRows({ now: row, before: now });
  return (
    <span
      className="road-sky"
      style={
        {
          "--from": stop ? middle(stop - 1) : -1,
          "--to": stop < END ? middle(stop) : 2,
          background: SKIES.colors[stop][row],
        } as CSSProperties
      }
    >
      {[...new Set([before, row])].map((row) => (
        <picture key={row}>
          <source media="(prefers-color-scheme: dark)" srcSet={dark} />
          <img
            src={light}
            alt=""
            loading="lazy"
            width={SKIES.size[0]}
            height={SKIES.size[1]}
            style={{ left: -SKIES.lefts[stop], top: -row * SKIES.tall }}
          />
        </picture>
      ))}
    </span>
  );
}

interface Stops {
  lang: Lang;
  stops: Reading[];
  read: number;
}

/** The road on a plain ground, where the app has Apple's map: its colours, its dots and its signs. */
function Ground({
  kind,
  lang,
  stops,
  read,
  clock,
  onRead,
}: Stops & { kind: "wide" | "phone"; clock: (time: number) => string; onRead: (stop: number) => void }) {
  const { middle, ground, names, road, spots, borders, signs } = GROUNDS[kind];
  const [left, width, height] = ground;
  const way = `M${road.map((point) => point.join(" ")).join("L")}`;
  return (
    <div className={`road-map is-${kind}`} style={{ "--middle": `${middle}px` } as CSSProperties} aria-hidden="true">
      <i className="road-dots" style={{ left, width, height }} />
      {names.map(([english, czech, x, y, side]) => (
        <span
          key={english}
          className={`road-name ${x < 520 ? "is-near" : ""}`}
          style={{ left: x, top: y, translate: `calc(${side * 7}px + ${(side - 1) * 50}%) -50%` }}
        >
          {lang === "en" ? english : czech}
        </span>
      ))}
      <svg width={left + width} height={height} className="road-way">
        <path d={way} className="road-casing" />
        {stops.map(({ color }, i) => {
          const from = i ? borders[i - 1] : 0;
          return (
            <path
              key={i}
              d={way}
              pathLength={1}
              stroke={color}
              strokeDasharray={`${((i < END ? borders[i] : 1) - from).toFixed(4)} 2`}
              strokeDashoffset={-from}
            />
          );
        })}
      </svg>
      {stops.map((stop, i) => {
        const [x, y, share] = spots[i];
        const [side, gap, down] = signs[read][i];
        const isRead = i === read;
        return (
          <span
            key={i}
            className={`road-spot ${isRead ? "is-read" : ""}`}
            style={{ left: x, top: y, "--at": share } as CSSProperties}
          >
            <i className="road-dot" style={{ borderColor: stop.color }} />
            <span
              className="road-sign"
              style={{ translate: `calc(${side * gap}px + ${(side - 1) * 50}%) calc(${down}px - 50%)` }}
              onClick={() => onRead(i)}
            >
              <WeatherIcon name={signOf(stop)} />
              <b>{degrees(stop.celsius)}</b>
              {kind === "wide" && <span>{clock(stop.time)}</span>}
            </span>
          </span>
        );
      })}
      <i className="road-here" style={{ offsetPath: `path("${way}")`, offsetDistance: `var(--${kind}-way)` }} />
    </div>
  );
}

/** Weather on the road, as in the app: the ground with the road, and the sheet with the line of the drive. */
export function Road({ lang }: { lang: Lang }) {
  const text = content[lang].road;
  const [leave, setLeave] = useState(FIRST);
  const [read, setRead] = useState(END);
  const area = useRef<HTMLDivElement>(null);
  const line = useRef<SVGSVGElement>(null);
  /** What is seen now, and what it is on its way to. */
  const look = useRef(FIRST_LOOK);
  const goal = useRef(FIRST_LOOK);
  const frame = useRef(0);
  const show = useRef<() => void>(undefined);
  /** The time that a finger has touched on the slider, until it is clear that it does not scroll the page. */
  const wish = useRef<{ leave?: number }>(undefined);
  const isForBand = useMeant();
  const isForSlider = useMeant();
  const isCalm = useStill();
  const hasStarted = useStarted();
  const stops = drive(leave);
  const own = stops[read];

  function draw() {
    for (const [name, value] of Object.entries(stylesOf(look.current))) area.current?.style.setProperty(name, value);
    const [under, ...pieces] = line.current?.children ?? [];
    const ys = heights(look.current.celsius);
    under?.setAttribute("d", paper(ys));
    pieces.forEach((path, stop) => path.setAttribute("d", piece(ys, stop)));
  }
  /** Straight into the styles, frame by frame, so that only another stop or another time renders anything. */
  function go(next: Partial<Look>, isAtOnce = isCalm) {
    goal.current = { ...goal.current, ...next };
    if (isAtOnce) {
      cancelAnimationFrame(frame.current);
      frame.current = 0;
      look.current = goal.current;
      return draw();
    }
    if (frame.current) return;
    let last = performance.now();
    frame.current = requestAnimationFrame(function step(now) {
      // Of what is left, the same part in the same time, however often the screen is drawn.
      const part = 1 - Math.exp(-Math.max(0, now - last) / 75);
      last = now;
      let far = 0;
      const nearer = (from: number, to: number, scale: number) => {
        far = Math.max(far, Math.abs(to - from) * scale);
        return from + (to - from) * part;
      };
      const [from, to] = [look.current, goal.current];
      look.current = {
        celsius: from.celsius.map((value, i) => nearer(value, to.celsius[i], 10)),
        place: nearer(from.place, to.place, 334),
        leave: nearer(from.leave, to.leave, 334),
      };
      const isThere = far < 0.2;
      if (isThere) look.current = to;
      draw();
      frame.current = isThere ? 0 : requestAnimationFrame(step);
    });
  }
  function readStop(stop: number, isAtOnce?: boolean) {
    setRead(stop);
    go({ place: TOWNS[stop].share }, isAtOnce);
  }
  function leaveAt(next: number) {
    halt();
    setLeave(next);
    go({ celsius: drive(next).map((stop) => stop.celsius), leave: shareOf(next) });
  }
  /** Whoever chooses something has it for themselves. The dot goes to the nearest town. */
  function halt(isAtOnce?: boolean) {
    if (!show.current) return;
    show.current();
    show.current = undefined;
    readStop(stopAt(goal.current.place), isAtOnce);
  }
  function choose(stop: number) {
    halt();
    readStop(stop);
  }

  // When it first comes into sight, one drives along the road, and then leaves later. It shows what one can do.
  useEffect(() => {
    if (!document.documentElement.classList.contains("moves") || !area.current) return;
    const drives = LEG * END;
    const watcher = new IntersectionObserver(
      ([entry]) => {
        // Until then the drive waits at its start, so nothing jumps back when it sets off.
        if (!entry.isIntersecting) return readStop(0, true);
        watcher.disconnect();
        if (isStill()) return readStop(END, true);
        const whole = WAIT + drives + REST + LATER;
        show.current = animate(whole, (share) => {
          const time = share * whole - WAIT;
          if (isStill()) return halt(true);
          if (time < 0) return;
          if (time < drives) {
            const leg = Math.min(END - 1, Math.floor(time / LEG));
            // It stops for a moment in every town.
            const part = easeInOut(Math.min(1, (time / LEG - leg) / 0.7));
            const [from, to] = [TOWNS[leg].share, TOWNS[leg + 1].share];
            go({ place: from + (to - from) * part }, true);
            return setRead(part < 0.5 ? leg : leg + 1);
          }
          setRead(END);
          const later = easeInOut(Math.min(1, Math.max(0, (time - drives - REST) / LATER)));
          const next = Math.round(FIRST + (NOON - FIRST) * later);
          setLeave(next);
          go(
            {
              place: 1,
              celsius: drive(next).map((stop) => stop.celsius),
              leave: shareOf(FIRST + (NOON - FIRST) * later),
            },
            false,
          );
        });
      },
      { rootMargin: "0px 0px -30% 0px" },
    );
    watcher.observe(area.current);
    show.current = () => watcher.disconnect();
    return () => {
      show.current?.();
      cancelAnimationFrame(frame.current);
    };
  }, []);

  /** On the line one goes from stop to stop. A finger may also want to scroll the page: then nothing is chosen. */
  function slide(event: PointerEvent<HTMLElement>) {
    if ((event.type === "pointermove" && event.buttons === 0) || !isForBand(event)) return;
    const box = event.currentTarget.getBoundingClientRect();
    const next = stopAt((event.clientX - box.left - 34) / (box.width - 68));
    if (next !== read || show.current) choose(next);
  }
  /** A slider moves as soon as a finger touches it, also one that is about to scroll. So its first value has to wait. */
  function pull(event: PointerEvent) {
    const isMeant = isForSlider(event);
    if (!isMeant && event.type === "pointermove") return;
    const next = wish.current?.leave;
    wish.current = !isMeant && event.type === "pointerdown" ? {} : undefined;
    if (isMeant && next !== undefined) leaveAt(next);
  }

  const clock = (time: number) =>
    `${String(Math.floor(time / 60) % 24).padStart(lang === "en" ? 2 : 1, "0")}:${String(time % 60).padStart(2, "0")}`;
  const number = new Intl.NumberFormat(lang === "en" ? "en-GB" : "cs-CZ", { minimumFractionDigits: 1 });
  const detail = ({ millimetres, sky, wind }: Reading) => {
    if (millimetres > 0) return text.falls(`${number.format(millimetres)}\u00a0mm`);
    if (sky === "fog") return text.sight;
    return `${text.wind} ${Math.round(wind * text.windFactor)}\u00a0${text.windUnit}`;
  };
  const arrival = `${stops[END].time >= 1440 ? `${text.dayAfter} ` : ""}${clock(stops[END].time)}`;
  const start = `${text.tomorrow} ${clock(leave * 15)}`;
  const summary = sentence(lang, leave);

  return (
    <section className="page part" aria-labelledby="road">
      <Title id="road" text={text.title} />
      <p className="lede mt-6 max-w-[46ch]" data-enter="rise" style={{ "--n": 2 } as CSSProperties}>
        {text.text}
      </p>

      <div ref={area} className="road" data-enter="road" style={FIRST_STYLES}>
        {KINDS.map((kind) => (
          <Ground key={kind} kind={kind} lang={lang} stops={stops} read={read} clock={clock} onRead={choose} />
        ))}
        <p className="road-capsule">
          <b>{TOWNS[END][lang]}</b>
          <span>{text.length}</span>
        </p>

        <div className="road-sheet">
          <span className="road-paper" aria-hidden="true">
            <i />
          </span>
          <span className="road-frog">
            <Frog className="on-edge inset-x-0" />
          </span>
          <div className="road-now" aria-hidden="true">
            <BigNumber value={own.celsius} />
            <p>
              <b>
                {clock(own.time)}, {text.weather[own.sky]}
              </b>
              <strong>{TOWNS[read][lang]}</strong>
              <span>{detail(own)}</span>
            </p>
          </div>
          <p className="road-sentence">{summary}</p>

          <fieldset
            className="road-band"
            disabled={!hasStarted}
            onPointerDown={slide}
            onPointerMove={slide}
            onPointerUp={slide}
          >
            <legend className="sr-only">{text.stops}</legend>
            <span className="road-skies" aria-hidden="true">
              {stops.map(({ row }, stop) => (
                <StopSky key={stop} stop={stop} row={row} />
              ))}
            </span>
            <svg ref={line} viewBox="0 0 1000 250" preserveAspectRatio="none" className="road-line" aria-hidden="true">
              <path d={paper(FIRST_LINE)} className="road-under" />
              {stops.map(({ color }, stop) => (
                <path key={stop} d={piece(FIRST_LINE, stop)} stroke={color} vectorEffect="non-scaling-stroke" />
              ))}
            </svg>
            {stops.map((stop, i) => (
              <label
                key={i}
                className={`road-stop ${i === read ? "is-read" : ""} ${NAMED[i]}`}
                style={
                  {
                    "--share": TOWNS[i].share,
                    "--y": `var(--y${i})`,
                    "--drop": `var(--drop${i})`,
                  } as CSSProperties
                }
              >
                <input
                  type="radio"
                  name="stop"
                  className="sr-only"
                  checked={i === read}
                  onChange={() => choose(i)}
                  aria-label={`${TOWNS[i][lang]}, ${clock(stop.time)}, ${text.weather[stop.sky]}, ${degrees(stop.celsius)}, ${detail(stop)}`}
                />
                <span aria-hidden="true">
                  <i className="road-dot" style={{ borderColor: stop.color }} />
                  <span className="road-icon">
                    <WeatherIcon name={signOf(stop)} className="size-full" />
                  </span>
                  <b className="road-degrees">{degrees(stop.celsius)}</b>
                  <span className="road-place">
                    <b>{clock(stop.time)}</b>
                    <span>{TOWNS[i][lang]}</span>
                  </span>
                </span>
              </label>
            ))}
            <i className="road-knob" />
          </fieldset>

          <p className="road-times">
            <span>
              {text.leave} <b>{start}</b>
            </span>
            <span>
              {text.arrive} <b>{arrival}</b>
            </span>
          </p>
          <div className="road-slider">
            <span aria-hidden="true">
              {HOURS.map((hour) => (
                <i key={hour} style={{ "--share": shareOf(hour * 4) } as CSSProperties}>
                  {hour}
                </i>
              ))}
              <i className="road-thumb" />
            </span>
            <input
              type="range"
              min={EARLIEST}
              max={LATEST}
              value={leave}
              disabled={!hasStarted}
              onPointerDown={pull}
              onPointerMove={pull}
              onPointerUp={pull}
              onPointerCancel={pull}
              onChange={(event) => {
                const next = Number(event.target.value);
                if (wish.current) wish.current.leave = next;
                else leaveAt(next);
              }}
              aria-label={text.slider}
              aria-valuetext={`${text.leave} ${start}, ${text.arrive} ${arrival}. ${summary}`}
            />
          </div>
        </div>
      </div>
      <p className="small mt-6">
        <span className="needs-script">{text.hint}</span> {text.note}
      </p>
    </section>
  );
}
