import type { Condition } from "../lib/chart";
import type { IconName } from "../components/WeatherIcon";
import type { Sky } from "../lib/road";
import type { SkyName } from "../lib/sky";

interface HeroSky {
  /** On the button. */
  name: string;
  temperature: number;
  high: number;
  low: number;
  /** As the app would put it. */
  outlook: string;
  /** The first hour is now, so the hours count on from `from`. */
  from: number;
  hours: readonly (readonly [IconName, number])[];
}

/** The second part is quieter. */
type Title = readonly [string, string];

export interface Content {
  meta: Record<"home" | "privacy" | "support" | "notFound", { title: string; description: string }> & {
    ogAlt: string;
  };
  skip: string;
  /** The list of chapters beside a long text. */
  contents: string;
  nav: { home: string; label: string; privacy: string; support: string; language: string };
  /** `badge` is what Apple's badge says, and `get` the button further down. */
  store: { soon: string; badge: string; get: string };
  hero: {
    title: string;
    text: string;
    choose: string;
    pause: string;
    play: string;
    frog: string;
    example: string;
    spoken: (sky: HeroSky) => string;
    now: string;
    skies: Record<SkyName, HeroSky>;
  };
  today: {
    title: Title;
    pages: readonly { shot: "today" | "days" | "places"; name: string; text: string }[];
    source: string;
    sources: string;
  };
  line: {
    title: Title;
    text: string;
    hint: string;
    madeUp: string;
    /** Stands where the app has the name of the place. */
    example: string;
    slider: string;
    days: readonly [string, string, string, string];
    daysShort: readonly [string, string, string, string];
    now: string;
    conditions: Record<Condition, string>;
    rain: string;
    wind: string;
    gusts: string;
    /** From north, clockwise. */
    compass: readonly string[];
    windUnit: string;
    /** What a metre a second is in that unit. */
    windFactor: number;
  };
  road: {
    title: Title;
    text: string;
    hint: string;
    note: string;
    /** How long the drive takes and how far it is. */
    length: string;
    leave: string;
    arrive: string;
    tomorrow: string;
    /** The day after the drive, when one arrives after midnight. */
    dayAfter: string;
    slider: string;
    /** Spoken for the stops along the line. */
    stops: string;
    falls: (amount: string) => string;
    sight: string;
    wind: string;
    windUnit: string;
    windFactor: number;
    weather: Record<Sky, string>;
  };
  large: { title: Title; text: string };
  /** Everything else: what it is, the point, and a word more. */
  more: { title: Title; rows: readonly (readonly [string, string, string])[] };
  facts: { title: Title; link: string; rows: readonly (readonly [string, string])[] };
  story: { title: Title; text: readonly string[]; alt: string };
  closing: { title: string; text: string; frog: string };
  footer: { links: string; note: string; credits: string; towns: readonly [string, string, string]; marks: string };
  pictures: Record<"today" | "days" | "places" | "night" | "ipad", string>;
  notFound: { title: string; text: string; back: string };
  open: string;
}

export const en: Content = {
  meta: {
    home: {
      title: "WeatherFrog: weather app for iPhone and iPad",
      description:
        "A free weather app with one big number, a sky that follows the weather and the original frog from 2012. 72 hours, up to 10 days, weather on the road and widgets.",
    },
    privacy: {
      title: "Privacy policy | WeatherFrog",
      description:
        "WeatherFrog has no accounts, no ads and no tracking. What the app asks Apple for, and what stays on your device.",
    },
    support: {
      title: "Support | WeatherFrog",
      description: "Help with WeatherFrog: places, alerts, widgets, weather on the road, location and units.",
    },
    notFound: { title: "Page not found | WeatherFrog", description: "There is no page at this address." },
    ogAlt: "The green WeatherFrog holding on to the edge of a pale page under a blue sky, in front of a large 23°.",
  },
  skip: "Skip to the content",
  contents: "On this page",
  nav: { home: "WeatherFrog, home page", label: "Main", privacy: "Privacy", support: "Support", language: "Language" },
  store: { soon: "Coming soon to the App Store", badge: "Download on the App Store", get: "Get the app" },
  hero: {
    title: "The\u00a0weather frog\u00a0is\u00a0back.",
    text: "One big number, a sky that follows the weather, and the original frog from 2012. Free, for iPhone and iPad.",
    choose: "Try another sky",
    pause: "Pause the motion",
    play: "Play the motion",
    frog: "The frog. Blinks and croaks when tapped.",
    example: "Example weather",
    spoken: ({ temperature, high, low, outlook }) =>
      `Example weather: ${temperature} degrees, high ${high}, low ${low}. ${outlook}`,
    now: "Now",
    skies: {
      sun: {
        name: "Sun",
        temperature: 23,
        high: 26,
        low: 14,
        outlook: "Dry until Sunday. Warmest at 16:00.",
        from: 14,
        hours: [
          ["partly", 23],
          ["sun", 25],
          ["sun", 26],
          ["sun", 25],
          ["partly", 23],
          ["partly", 21],
          ["moonCloud", 20],
          ["moon", 18],
        ],
      },
      rain: {
        name: "Rain",
        temperature: 12,
        high: 13,
        low: 9,
        outlook: "Stops at 18:00. 10° by midnight.",
        from: 14,
        hours: [
          ["rain", 12],
          ["rain", 12],
          ["rain", 11],
          ["rain", 11],
          ["cloud", 12],
          ["cloud", 11],
          ["moonCloud", 10],
          ["moonCloud", 10],
        ],
      },
      night: {
        name: "Night",
        temperature: 14,
        high: 24,
        low: 11,
        outlook: "Dry until Sunday. Up to 24° tomorrow.",
        from: 22,
        hours: [
          ["moon", 14],
          ["moon", 13],
          ["moon", 13],
          ["moon", 12],
          ["moonCloud", 12],
          ["moon", 11],
          ["moon", 11],
          ["moon", 11],
        ],
      },
      frost: {
        name: "Frost",
        temperature: -4,
        high: -2,
        low: -9,
        outlook: "Stops at 19:00. −8° by midnight.",
        from: 14,
        hours: [
          ["snow", -4],
          ["snow", -4],
          ["snow", -5],
          ["snow", -5],
          ["snow", -6],
          ["cloud", -6],
          ["moonCloud", -7],
          ["moon", -8],
        ],
      },
    },
  },
  today: {
    title: ["One number, one sentence.", "Then everything else."],
    pages: [
      {
        shot: "today",
        name: "Today",
        text: "How warm it is and what comes next. Then rain, snow and temperature, hour by hour.",
      },
      { shot: "days", name: "Up to 10 days", text: "Open a day to see its morning, day and evening." },
      {
        shot: "places",
        name: "Here and far away",
        text: "Search more than 170,000 towns and town districts. Or tap a spot on the map.",
      },
    ],
    source: "On the screens: the real app with real weather from Apple Weather.",
    sources: "Other data sources",
  },
  line: {
    title: ["The next 72 hours,", "on one line."],
    text: "Slide along it and read every hour: how warm it will be, whether it rains and how strong the wind is. Above the line is the sky of that hour.",
    hint: "Slide along the line, or use the arrow keys.",
    madeUp: "The weather in this example is made up.",
    example: "An example",
    slider: "Hour of the example forecast",
    days: ["Thursday", "Friday", "Saturday", "Sunday"],
    daysShort: ["Thu", "Fri", "Sat", "Sun"],
    now: "Now",
    conditions: {
      clear: "Clear",
      mostlyClear: "Mostly clear",
      partlyCloudy: "Partly cloudy",
      mostlyCloudy: "Mostly cloudy",
      cloudy: "Cloudy",
      drizzle: "Drizzle",
      rain: "Rain",
      heavyRain: "Heavy rain",
    },
    rain: "Rain",
    wind: "Wind",
    gusts: "Gusts",
    compass: ["N", "NE", "E", "SE", "S", "SW", "W", "NW"],
    windUnit: "km/h",
    windFactor: 3.6,
  },
  road: {
    title: ["The weather where you will be,", "when you will be there."],
    text: "Choose where you are going and when you leave. WeatherFrog shows the forecast for places along your drive, for the time you get there.",
    hint: "Move the time of leaving, or choose a town.",
    note: "An example with made-up weather. In the app the road lies on Apple Maps, and the times are estimates for a car. This is not navigation.",
    length: "About 4 h 55 min, 440 km",
    leave: "Leave",
    arrive: "Arrive",
    tomorrow: "Tomorrow",
    dayAfter: "Sat",
    slider: "Time of leaving",
    stops: "The drive",
    falls: (amount: string) => `${amount} an hour`,
    sight: "You see about 300 m",
    wind: "Wind",
    windUnit: "km/h",
    windFactor: 3.6,
    weather: {
      clear: "Clear",
      partlyCloudy: "Partly cloudy",
      cloudy: "Cloudy",
      fog: "Fog",
      rain: "Rain",
      snow: "Snow",
    },
  },
  large: {
    title: ["On iPad,", "all of it at\u00a0once."],
    text: "Your places stay on the left. Beside them stand the hours ahead, up to ten days, and the wind, pressure and humidity.",
  },
  more: {
    title: ["Also in", "the app."],
    rows: [
      [
        "Alerts",
        "It can tell you when rain is coming.",
        "Or snow, a thunderstorm or a gale. Turn alerts on and the app checks the forecast for one place in the background. Your device decides how often it may check.",
      ],
      ["Warnings", "Official weather warnings.", "They stand beside the forecast, where they are available."],
      [
        "Widgets",
        "The frog on your Home Screen.",
        "Three sizes for the Home Screen and one for the Lock Screen, on iPhone and iPad.",
      ],
      [
        "Details",
        "Wind, pressure, humidity, sun.",
        "Also feels like, UV index, visibility, dew point, sunrise, sunset and the length of the day.",
      ],
      [
        "For everyone",
        "VoiceOver, large text, reduced motion.",
        "In light and dark, in English and Czech. You choose the units.",
      ],
    ],
  },
  facts: {
    title: ["No\u00a0account. No\u00a0ads.", "No\u00a0tracking."],
    link: "Read the privacy policy",
    rows: [
      ["Price", "Free"],
      ["Account", "None"],
      ["Ads", "None"],
      ["Weather", "Your device asks Apple directly. The app sends us nothing."],
      ["You need", "iOS 18 or iPadOS 18, or newer"],
    ],
  },
  story: {
    title: ["It has been", "waiting for this."],
    text: [
      "In 2012 a green frog started telling people the weather. Then it had to wait.",
      "Now the whole app is new, and the frog is still the original one. It holds on to the edge of the page, blinks, breathes and lifts a finger. With the sound on, tap it and it croaks quietly.",
    ],
    alt: "The original frog, leaning on a large stopwatch with its chin in its hand.",
  },
  closing: {
    title: "The frog gets up early.",
    text: "WeatherFrog is free, for iPhone and iPad.",
    frog: "The sleeping frog. Wakes up when tapped.",
  },
  footer: {
    links: "Pages",
    note: "WeatherFrog is not made for emergencies. Please follow the official warnings and the instructions of the authorities.",
    credits:
      "In the app, the weather comes from Apple Weather, and maps and roads from Apple Maps. The weather drawn on this page is an example.",
    towns: ["Town list from ", ", ", ", changed."],
    marks:
      "Apple, the Apple logo, iPhone, iPad and iPadOS are trademarks of Apple Inc., registered in the U.S. and other countries and regions. App Store and iCloud are service marks of Apple Inc.",
  },
  pictures: {
    today:
      "The first page of the app on an iPhone: a large temperature in the sky, the frog on the edge of a sheet, and the hours ahead as a line.",
    days: "The ten days on an iPhone: each with its sign, its rain and a coloured band from the coldest to the warmest moment.",
    night:
      "The app on an iPhone in its dark look, on a winter night: the temperature with the frog, and the hours ahead.",
    places: "The list of places. Each one is a strip with its own sky and temperature.",
    ipad: "The app on an iPad: the list of places on the left, beside it the large temperature with the frog, the hours ahead, ten days and the details.",
  },
  notFound: {
    title: "The frog has not seen this page.",
    text: "There is nothing at this address.",
    back: "Go to the home page",
  },
  open: "Still open",
};
