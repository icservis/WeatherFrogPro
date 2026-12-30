import data from "./road.json";
import type { Lang } from "./site";

/*
 * The example of a drive: six towns, and made-up weather by the clock of a day in March. `scripts/paint` lets the app's
 * own code paint the skies, lay out the road and its signs, and write the sentences; `road.json` holds what came of it.
 * The road is drawn by arithmetic between the towns. It is not the road of a map service.
 *
 * The line over the skies moves, so it is reckoned here, by the rule of `RoadLine` in the app.
 */
export type Sky = "clear" | "partlyCloudy" | "cloudy" | "fog" | "rain" | "snow";

/** Points on the screen, of a map whose free part has its middle at `middle`. */
export interface Ground {
  middle: number;
  /** Of the picture under it: from the left, and how large. */
  ground: [left: number, width: number, height: number];
  /** Large towns, and beside which side of its dot the name stands. */
  names: [english: string, czech: string, x: number, y: number, side: number][];
  road: [x: number, y: number][];
  /** Of every stop, with how much of the road lies before it. */
  spots: [x: number, y: number, way: number][];
  /** Where one stop's part of the road ends and the next one's begins. */
  borders: number[];
  /** For the stop that is read, beside which side of its dot each sign stands, how far, and how much lower. */
  signs: [side: number, gap: number, down: number][][];
  capsule: [top: number, width: number, height: number];
}

interface Town {
  en: string;
  cs: string;
  /** How far along the road. */
  share: number;
  minutes: number;
  /** Metres a second. */
  wind: number;
  /** The clock of its first hour. */
  from: number;
  hours: [sky: Sky, celsius: number, millimetres: number, isDay: number, row: number][];
}

export const TOWNS = data.towns as unknown as readonly Town[];
export const END = TOWNS.length - 1;
export const SKIES = data.skies as {
  size: number[];
  tall: number;
  lefts: number[];
  widths: number[];
  colors: string[][];
};
export const GROUNDS = { phone: data.phone, wide: data.wide } as unknown as Record<"phone" | "wide", Ground>;

/** Quarters of an hour since midnight, as on the slider of the app. */
export const EARLIEST = 20;
export const LATEST = 84;
export const sentence = (lang: Lang, leave: number) => data.sentences[lang][leave - EARLIEST];

/** The colour of the road, from the worst weather of a stop. */
const HAZARDS: Partial<Record<Sky, string>> = { fog: "#8795a1", rain: "#1f8bea", snow: "#7f5cf0" };
const DRY = "#35b457";

export interface Reading {
  /** Minutes since the midnight before the drive. */
  time: number;
  sky: Sky;
  celsius: number;
  millimetres: number;
  wind: number;
  isDay: boolean;
  row: number;
  color: string;
}

/** The weather in each town at the time one gets there. */
export function drive(leave: number): Reading[] {
  return TOWNS.map(({ minutes, wind, from, hours }) => {
    const time = leave * 15 + minutes;
    const [sky, celsius, millimetres, isDay, row] = hours[Math.floor(time / 60) - from];
    return { time, sky, celsius, millimetres, wind, isDay: isDay === 1, row, color: HAZARDS[sky] ?? DRY };
  });
}

// MARK: The line, in the points of the app

const TOP = 88.4;
const LOW = 146;
/** The line covers at least so many degrees, or a change of one would look like a mountain. */
const LEAST_RANGE = 6;
/** The way from the first stop to the last on the usual sheet. */
const LONG = 334;

export function heights(celsius: readonly number[]) {
  const coldest = Math.min(...celsius);
  const warmest = Math.max(...celsius);
  const more = Math.max(0, LEAST_RANGE - (warmest - coldest)) / 2;
  const range = warmest - coldest + 2 * more;
  return celsius.map((degrees) => LOW - ((degrees - coldest + more) / range) * (LOW - TOP));
}

/** Level at each stop, so that it never goes beyond what was forecast. */
export function heightAt(line: readonly number[], share: number) {
  const next = Math.max(
    1,
    TOWNS.findIndex((town) => town.share >= share),
  );
  if (share >= 1) return line[END];
  const [from, to] = [TOWNS[next - 1].share, TOWNS[next].share];
  const part = Math.min(1, Math.max(0, (share - from) / (to - from)));
  return line[next - 1] + (line[next] - line[next - 1]) * part * part * (3 - 2 * part);
}

/** How much further down the degrees under a stop stand, so that a steep line does not run through them. */
export function drop(line: readonly number[], stop: number) {
  let beside = line[stop];
  for (let x = -12; x <= 16; x += 2) {
    const share = TOWNS[stop].share + x / LONG;
    if (share >= 0 && share <= 1) beside = Math.max(beside, heightAt(line, share));
  }
  return Math.min(Math.max(0, beside - line[stop] - 10.5), 16);
}

const at = (share: number) => (share * 1000).toFixed(1);
const down = (y: number) => y.toFixed(2);

/** The half of the way between two stops as a curve: that of the app is one of the third degree, so it is the same. */
function half(line: readonly number[], from: number, isFirst: boolean) {
  const [left, right] = [TOWNS[from].share, TOWNS[from + 1].share];
  const [start, end] = [line[from], line[from + 1]];
  const step = (right - left) / 6;
  const middle = (left + right) / 2;
  return isFirst
    ? `C${at(left + step)} ${down(start)} ${at(left + 2 * step)} ${down((3 * start + end) / 4)} ${at(middle)} ${down((start + end) / 2)}`
    : `C${at(middle + step)} ${down((start + 3 * end) / 4)} ${at(middle + 2 * step)} ${down(end)} ${at(right)} ${down(end)}`;
}

/** The part of the line that a stop speaks for: halfway to the one before and to the one after. */
export function piece(line: readonly number[], stop: number) {
  const { share } = TOWNS[stop];
  const start =
    stop === 0
      ? `M0 ${down(line[0])}`
      : `M${at((TOWNS[stop - 1].share + share) / 2)} ${down((line[stop - 1] + line[stop]) / 2)}${half(line, stop - 1, false)}`;
  return stop === END ? start : start + half(line, stop, true);
}

/** The paper from the line down, level to both sides. */
export function paper(line: readonly number[]) {
  const way = TOWNS.slice(1).map((_, i) => half(line, i, true) + half(line, i, false));
  return `M-1000 ${down(line[0])}H0${way.join("")}H2000V260H-1000z`;
}

/** Where the blue dot is on the ground: how much of the road lies behind it. */
export function wayAt({ spots }: Ground, share: number) {
  const next = Math.min(
    END,
    Math.max(
      1,
      TOWNS.findIndex((town) => town.share >= share),
    ),
  );
  const [from, to] = [TOWNS[next - 1].share, TOWNS[next].share];
  const part = Math.min(1, Math.max(0, (share - from) / (to - from)));
  return spots[next - 1][2] + (spots[next][2] - spots[next - 1][2]) * part;
}
