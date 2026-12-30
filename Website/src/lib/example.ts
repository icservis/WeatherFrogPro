/**
 * A made-up forecast for the line: 72 hours from Thursday 14:00. It tells the same story as the first screen:
 * 23° now, warmest at 16:00, dry until Sunday. Nothing here comes from a weather service.
 */
export interface Hour {
  /** 0 to 72. */
  index: number;
  /** Of the clock. */
  hour: number;
  /** 0 is Thursday. */
  day: 0 | 1 | 2 | 3;
  temperature: number;
  /** Millimetres. */
  rain: number;
  /** Kilometres per hour. */
  wind: number;
  isNight: boolean;
}

export const FIRST_HOUR = 14;
export const SUNRISE = 5;
export const SUNSET = 21;

const WARMEST = [25, 26, 24, 17];
const COLDEST = [13, 14, 15, 12];
const RAIN = [0.4, 1.1, 1.8, 2.4, 2, 1.3, 1.6, 0.9, 0.5, 0.2, 0, 0, 0.3];
const RAIN_FROM = 59;

function temperatureAt(index: number) {
  const time = FIRST_HOUR + index;
  if (index < 2) return 23 + index * 1.2;
  // From one coldest moment (5:00) over the warmest (16:00) to the next.
  const day = Math.floor((time - 5) / 24);
  const hour = (time - 5) % 24;
  const isRising = hour < 11;
  const from = isRising ? COLDEST[Math.max(0, day - 1)] : WARMEST[day];
  const to = isRising ? WARMEST[day] : COLDEST[day];
  const way = isRising ? hour / 11 : ((hour - 11) / 13) ** 0.6;
  return from + (to - from) * (0.5 - Math.cos(way * Math.PI) / 2);
}

export const HOURS: readonly Hour[] = Array.from({ length: 73 }, (_, index) => {
  const time = FIRST_HOUR + index;
  const hour = time % 24;
  return {
    index,
    hour,
    day: Math.floor(time / 24) as Hour["day"],
    temperature: Math.round(temperatureAt(index)),
    rain: RAIN[index - RAIN_FROM] ?? 0,
    wind: Math.round(9 + 5 * Math.sin(index / 5) + (index > 52 ? (index - 52) * 0.9 : 0)),
    isNight: hour < SUNRISE || hour >= SUNSET,
  };
});

/** The same temperatures as one soft line: not rounded, and without corners at the turns. */
export const CURVE: readonly number[] = HOURS.map(({ index }) => {
  const [a, b, c, d, e] = [-2, -1, 0, 1, 2].map((step) => temperatureAt(Math.min(72, Math.max(0, index + step))));
  return (a + 2 * b + 3 * c + 2 * d + e) / 9;
});
