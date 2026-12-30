import data from "./chart.json";
import type { Lang } from "./site";

/*
 * The example on the chart: 72 made-up hours from a Thursday, 15:00. `scripts/paint` lets the app's own code paint
 * them and writes `chart.json`, which says where everything stands in those pictures. Nothing of it comes from a
 * weather service.
 */
export type Condition =
  "clear" | "mostlyClear" | "partlyCloudy" | "mostlyCloudy" | "cloudy" | "drizzle" | "rain" | "heavyRain";

export interface Hour {
  celsius: number;
  condition: Condition;
  /** Millimetres. */
  rain: number;
  /** Metres a second, as its gusts. */
  wind: number;
  gust: number;
  /** Where the wind comes from, in degrees from north. */
  from: number;
  /** The colour of the temperature, the same deep enough for light paper, and the light behind the line. */
  dot: string;
  ring: string;
  light: string;
  halo: number;
}

export interface Drawing {
  width: number;
  height: number;
  /** Where the running hour stands, and how far it is to the next. */
  first: number;
  hour: number;
  /** The upper edges of the rows. */
  hours: number;
  rain: number;
  wind: number;
  /** What the longest bar of rain has. */
  rainRoom: number;
  /** How high the line is, every half hour. */
  heights: number[];
  /** All of these have the middle of the word first. */
  figures: [x: number, y: number, celsius: number][];
  labels: [x: number, clock: number][];
  dry: number[];
  bars: [x: number, width: number, height: number][];
  sums: [x: number, y: number, millimetres: string][];
  signs: {
    slot: number;
    name: string;
    x: number;
    y: number;
    cloud: string;
    drop: string;
    shade: [light: number, dark: number];
  }[];
  winds: [x: number, turn: number][];
}
/** On the wide one a day has its middle and its ink. */
export type WideDay = [name: string, x: number, ink: string];
/** On a phone it stays in sight between two places. */
export type PhoneDay = [name: string, from: number, to: number];

export const HOURS = data.hours as readonly Hour[];
export const LAST = HOURS.length - 1;
export const WIDE = data.wide as unknown as Drawing & { reading: number; days: Record<Lang, WideDay[]> };
export const PHONE = data.phone as unknown as Drawing & { days: Record<Lang, PhoneDay[]> };

const FIRST_HOUR = 15;
export const clockOf = (index: number) => (FIRST_HOUR + index) % 24;
/** 0 is Thursday. */
export const dayOf = (index: number) => Math.floor((FIRST_HOUR + index) / 24);

export const across = (drawing: Drawing, hour: number) => drawing.first + hour * drawing.hour;
/** How high the line is at an hour with its fraction. */
export function height({ heights }: Drawing, hour: number) {
  const place = Math.min(Math.max(hour, 0), LAST) * 2;
  const i = Math.min(Math.floor(place), heights.length - 2);
  return heights[i] + (heights[i + 1] - heights[i]) * (place - i);
}
