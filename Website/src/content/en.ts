import type { IconName } from "../components/WeatherIcon";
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

export interface Content {
  meta: Record<"home" | "privacy" | "support" | "notFound", { title: string; description: string }> & {
    ogAlt: string;
  };
  skip: string;
  /** The list of chapters beside a long text. */
  contents: string;
  nav: { home: string; label: string; privacy: string; support: string; language: string };
  store: { soon: string; get: string };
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
    title: string;
    text: string;
    sentences: readonly string[];
    points: readonly (readonly [string, string])[];
    source: string;
    sources: string;
  };
  line: {
    title: string;
    text: string;
    hint: string;
    slider: string;
    days: readonly [string, string, string, string];
    /** For a narrow screen. */
    daysShort: readonly [string, string, string, string];
    rain: string;
    dry: string;
    wind: string;
    rainUnit: string;
    windUnit: string;
  };
  road: {
    title: string;
    text: string;
    leave: string;
    note: string;
    stops: readonly string[];
    summaries: readonly [string, string, string];
    weather: Partial<Record<IconName, string>>;
  };
  places: { title: string; text: string; warnings: string };
  alerts: { title: string; text: string; sample: string; sampleTitle: string };
  devices: { title: string; text: string; points: readonly (readonly [string, string])[] };
  quiet: { title: string; text: string; link: string };
  story: { title: string; text: readonly string[]; then: string; now: string; alt: string };
  closing: { title: string; text: string };
  footer: { links: string; note: string; credits: string; towns: readonly [string, string, string]; marks: string };
  pictures: Record<"today" | "day" | "otherLook" | "places" | "ipad" | "mac", string>;
  notFound: { title: string; text: string; back: string };
  open: string;
}

export const en: Content = {
  meta: {
    home: {
      title: "WeatherFrog: weather app for iPhone, iPad and Mac",
      description:
        "A free weather app with one big number, a sky that follows the weather and the original frog from 2012. 72 hours, 10 days, weather on the road and widgets.",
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
    ogAlt: "The green WeatherFrog holding on to the edge of a cream page under a blue sky, beside a large 23°.",
  },
  skip: "Skip to the content",
  contents: "On this page",
  nav: { home: "WeatherFrog, home page", label: "Main", privacy: "Privacy", support: "Support", language: "Language" },
  store: { soon: "Coming soon to the App Store", get: "Get it in the App Store" },
  hero: {
    title: "The weather frog is\u00a0back.",
    text: "One big number, a sky that follows the weather, and the original frog from 2012. Free, for iPhone, iPad and Mac.",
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
        high: 25,
        low: 14,
        outlook: "Dry until Sunday. Warmest at 16:00.",
        from: 14,
        hours: [
          ["partly", 23],
          ["sun", 24],
          ["sun", 25],
          ["sun", 24],
          ["partly", 22],
          ["partly", 21],
          ["moonCloud", 19],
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
    title: "Today, at a glance",
    text: "The app begins with what you want to know: how warm it is, and what comes next, in one plain sentence.",
    sentences: ["Dry until Sunday.", "Stops at 18:00.", "Warmest at 16:00."],
    points: [
      ["The hours ahead", "Temperature, rain and snow, hour by hour."],
      ["Up to 10 days", "Open a day to see its morning, day and evening."],
      ["The sun", "Sunrise, sunset and the length of the day."],
      ["The details", "Feels like, wind, pressure, humidity, UV index, visibility and dew point."],
    ],
    source: "In the pictures: real weather from Apple Weather.",
    sources: "Other data sources",
  },
  line: {
    title: "The next 72 hours, on one line",
    text: "Slide along it. The frog comes with you and says how warm it will be, whether it rains and how strong the wind is.",
    hint: "Drag the line, or use the arrow keys.",
    slider: "Hour of the example forecast",
    days: ["Thursday", "Friday", "Saturday", "Sunday"],
    daysShort: ["Thu", "Fri", "Sat", "Sun"],
    rain: "Rain",
    dry: "Dry",
    wind: "Wind",
    rainUnit: "mm",
    windUnit: "km/h",
  },
  road: {
    title: "The weather where you will be",
    text: "Choose where you are going and when you leave. WeatherFrog shows the forecast along your drive, for the time you get to each stop.",
    leave: "Leave at",
    note: "An example. In the app the times are estimates for a car. This is not navigation.",
    stops: ["Prague", "Tábor", "České Budějovice", "Linz", "Salzburg"],
    summaries: ["Rain, 08:30 to 10:35, and snow, 11:55 to 12:40.", "Rain, 13:30 to 15:40.", "Dry all the way."],
    weather: { sun: "sun", partly: "partly cloudy", cloud: "cloudy", rain: "rain", snow: "snow" },
  },
  places: {
    title: "Here, there and far away",
    text: "Search more than 170,000 towns, even without a connection. Or tap a spot on the map and give it a name of your own.",
    warnings: "Official weather warnings stand beside the forecast, where they are available.",
  },
  alerts: {
    title: "It can tell you when rain is\u00a0coming",
    text: "Turn alerts on and the app checks the forecast in the background. It can tell you when rain, snow, a storm or strong wind is on the way. Your device decides how often the app may check.",
    sampleTitle: "WeatherFrog",
    sample: "Rain from 16:00, about 3 mm.",
  },
  devices: {
    title: "On every screen you have",
    text: "WeatherFrog is made for iPhone, iPad and Mac, upright or on its side, in light and dark, in English and Czech.",
    points: [
      ["Widgets on iPhone and iPad", "Three sizes for the Home Screen and one for the Lock Screen, all with the frog."],
      ["For everyone", "It works with VoiceOver, large text and reduced motion. Choose your own units."],
    ],
  },
  quiet: {
    title: "No\u00a0account. No\u00a0ads. No\u00a0tracking.",
    text: "Your device asks Apple for the weather directly. The app sends us nothing.",
    link: "Read the privacy policy",
  },
  story: {
    title: "It has been waiting for\u00a0this",
    text: [
      "In 2012 a green frog started telling people the weather. Then it had to wait.",
      "Now the whole app is new, and the frog is still the original one. It holds on to the edge of the page, blinks, breathes and lifts a finger. Tap it and it croaks, quietly.",
    ],
    then: "2012",
    now: "Today",
    alt: "The original frog, leaning on a large stopwatch with its chin in its hand.",
  },
  closing: { title: "The frog gets up early.", text: "WeatherFrog is free, for iPhone, iPad and Mac." },
  footer: {
    links: "Pages",
    note: "WeatherFrog is not made for emergencies. Please follow the official warnings and the instructions of the authorities.",
    credits:
      "In the app, the weather comes from Apple Weather, and maps and roads from Apple Maps. The weather drawn on this page is an example.",
    towns: ["Town list from ", ", ", ", changed."],
    marks: "Apple, iPhone, iPad, Mac and App Store are trademarks of Apple Inc.",
  },
  pictures: {
    today:
      "The first page of the app on an iPhone: a large temperature in the sky, the frog on the edge of a sheet, and the hours ahead as a line.",
    day: "The ten days on an iPhone: each with its sign, its rain and a coloured band from the coldest to the warmest moment.",
    otherLook: "The first page of the app in its other look, dark beside light.",
    places: "The list of places. Each one is a strip with its own sky and temperature.",
    ipad: "WeatherFrog on an iPad.",
    mac: "WeatherFrog on a Mac.",
  },
  notFound: {
    title: "The frog has not seen this page.",
    text: "There is nothing at this address.",
    back: "Go to the home page",
  },
  open: "Still open",
};
