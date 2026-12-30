import type { Content } from "./en";
import { en } from "./en";
import { tied } from "../lib/czech";

const { skies } = en.hero;

const plural = new Intl.PluralRules("cs");
const DEGREES: Partial<Record<Intl.LDMLPluralRule, string>> = { one: "stupeň", few: "stupně" };

export const cs: Content = tied<Content>({
  meta: {
    home: {
      title: "WeatherFrog: počasí pro iPhone a iPad",
      description:
        "Počasí zdarma: jedno velké číslo, obloha podle počasí a původní žába z roku 2012. 72 hodin, až 10 dní, počasí na cestě a widgety.",
    },
    privacy: {
      title: "Zásady ochrany soukromí | WeatherFrog",
      description:
        "WeatherFrog nemá účty, reklamy ani sledování. Na co se aplikace ptá společnosti Apple a co zůstává ve vašem zařízení.",
    },
    support: {
      title: "Podpora | WeatherFrog",
      description: "Pomoc s aplikací WeatherFrog: místa, upozornění, widgety, počasí na cestě, poloha a jednotky.",
    },
    notFound: { title: "Stránka nenalezena | WeatherFrog", description: "Na této adrese žádná stránka není." },
    ogAlt: "Zelená žába WeatherFrog se drží okraje světlé stránky pod modrou oblohou, před velkým číslem 23°.",
  },
  skip: "Přejít k obsahu",
  contents: "Na této stránce",
  nav: {
    home: "WeatherFrog, úvodní stránka",
    label: "Hlavní",
    privacy: "Soukromí",
    support: "Podpora",
    language: "Jazyk",
  },
  store: { soon: "Brzy v App Storu", badge: "Stáhnout v App Store", get: "Stáhnout aplikaci" },
  hero: {
    title: "Žába je\u00a0zpátky.",
    text: "Jedno velké číslo, obloha podle počasí a původní žába z roku 2012. Zdarma, pro iPhone a iPad.",
    choose: "Zkuste jinou oblohu",
    pause: "Zastavit pohyb",
    play: "Spustit pohyb",
    frog: "Žába. Po klepnutí mrkne a zakváká.",
    example: "Ukázkové počasí",
    spoken: ({ temperature, high, low, outlook }) =>
      `Ukázkové počasí: ${temperature} ${DEGREES[plural.select(Math.abs(temperature))] ?? "stupňů"}, nejvíce ${high}, nejméně ${low}. ${outlook}`,
    now: "Teď",
    skies: {
      sun: { ...skies.sun, name: "Slunce", outlook: "Beze srážek do neděle. Nejtepleji v\u00a016:00." },
      rain: { ...skies.rain, name: "Déšť", outlook: "Ustane v\u00a018:00. O\u00a0půlnoci 10°." },
      night: { ...skies.night, name: "Noc", outlook: "Beze srážek do neděle. Zítra až 24°." },
      frost: { ...skies.frost, name: "Mráz", outlook: "Ustane v\u00a019:00. O\u00a0půlnoci \u22128°." },
    },
  },
  today: {
    title: ["Jedno číslo, jedna věta.", "Pak všechno ostatní."],
    pages: [
      { shot: "today", name: "Dnešek", text: "Jak je teplo a co přijde. Potom déšť, sníh a teplota hodinu po hodině." },
      { shot: "days", name: "Až 10 dní", text: "Otevřete den a uvidíte jeho ráno, den a večer." },
      {
        shot: "places",
        name: "Doma i daleko",
        text: "Hledejte v\u00a0seznamu více než 170\u00a0000 měst, obcí a\u00a0jejich částí. Nebo klepněte na místo na mapě.",
      },
    ],
    source: "Na displejích je skutečná aplikace se skutečným počasím z Apple Weather.",
    sources: "Další zdroje dat",
  },
  line: {
    title: ["Příštích 72 hodin", "v\u00a0jedné čáře."],
    text: "Posouvejte se po ní a čtěte každou hodinu: jak bude teplo, jestli bude pršet a jak silný bude vítr. Nad čárou je obloha té hodiny.",
    hint: "Posouvejte se po čáře, nebo použijte šipky na klávesnici.",
    madeUp: "Počasí v této ukázce je vymyšlené.",
    example: "Ukázka",
    slider: "Hodina ukázkové předpovědi",
    days: ["Čtvrtek", "Pátek", "Sobota", "Neděle"],
    daysShort: ["Čt", "Pá", "So", "Ne"],
    now: "Teď",
    conditions: {
      clear: "Jasno",
      mostlyClear: "Skoro jasno",
      partlyCloudy: "Polojasno",
      mostlyCloudy: "Oblačno",
      cloudy: "Zataženo",
      drizzle: "Mrholení",
      rain: "Déšť",
      heavyRain: "Silný déšť",
    },
    rain: "Srážky",
    wind: "Vítr",
    gusts: "Nárazy",
    compass: ["S", "SV", "V", "JV", "J", "JZ", "Z", "SZ"],
    windUnit: "m/s",
    windFactor: 1,
  },
  road: {
    title: ["Počasí tam, kde budete,", "ve chvíli, kdy tam budete."],
    text: "Vyberte, kam jedete a kdy vyrazíte. WeatherFrog ukáže předpověď pro místa po cestě, vždy na dobu, kdy tam dorazíte.",
    hint: "Posuňte čas odjezdu nebo vyberte město.",
    note: "Ukázka s vymyšleným počasím. V aplikaci leží cesta na Mapách Apple a časy jsou odhad pro auto. Není to navigace.",
    length: "Asi 4 h 55 min, 440 km",
    leave: "Odjezd",
    arrive: "Příjezd",
    tomorrow: "Zítra",
    dayAfter: "So",
    slider: "Čas odjezdu",
    stops: "Průběh cesty",
    falls: (amount: string) => `${amount} za hodinu`,
    sight: "Dohlednost asi 300 m",
    wind: "Vítr",
    windUnit: "m/s",
    windFactor: 1,
    weather: {
      clear: "Jasno",
      partlyCloudy: "Polojasno",
      cloudy: "Zataženo",
      fog: "Mlha",
      rain: "Déšť",
      snow: "Sněžení",
    },
  },
  large: {
    title: ["Na iPadu", "všechno najednou."],
    text: "Vaše místa zůstávají vlevo. Vedle nich jsou příští hodiny, až deset dní a také vítr, tlak a vlhkost.",
  },
  more: {
    title: ["Co ještě", "v\u00a0aplikaci je."],
    rows: [
      [
        "Upozornění",
        "Umí dát vědět, že bude pršet.",
        "Nebo že se blíží sníh, bouřka či vichřice. Zapněte upozornění a aplikace bude na pozadí kontrolovat předpověď pro jedno místo. Jak často smí kontrolovat, určuje vaše zařízení.",
      ],
      ["Výstrahy", "Oficiální výstrahy před počasím.", "Najdete je přímo u předpovědi, tam, kde jsou dostupné."],
      ["Widgety", "Žába na vaší ploše.", "Tři velikosti na plochu a jedna na zamčenou obrazovku, na iPhonu a iPadu."],
      [
        "Podrobnosti",
        "Vítr, tlak, vlhkost, slunce.",
        "Také pocitová teplota, UV index, dohlednost, rosný bod, východ a západ slunce a délka dne.",
      ],
      [
        "Pro každého",
        "VoiceOver, velké písmo, omezený pohyb.",
        "Ve světlém i tmavém vzhledu, česky a anglicky. Jednotky si zvolíte sami.",
      ],
    ],
  },
  facts: {
    title: ["Žádný\u00a0účet. Žádné\u00a0reklamy.", "Žádné\u00a0sledování."],
    link: "Přečíst zásady ochrany soukromí",
    rows: [
      ["Cena", "Zdarma"],
      ["Účet", "Žádný"],
      ["Reklamy", "Žádné"],
      ["Počasí", "Vaše zařízení se ptá přímo společnosti Apple. Aplikace nám nic neposílá."],
      ["Potřebujete", "iOS 18 nebo iPadOS 18, případně novější"],
    ],
  },
  story: {
    title: ["Na tohle", "čekala."],
    text: [
      "V roce 2012 začala lidem hlásit počasí zelená žába. Potom musela čekat.",
      "Celá aplikace je teď nová, ale žába zůstala ta původní. Drží se okraje stránky, mrká, dýchá a zvedá prst. Když máte zapnutý zvuk a klepnete na ni, tiše zakváká.",
    ],
    alt: "Původní žába se opírá o velké stopky a podpírá si bradu.",
  },
  closing: {
    title: "Žába vstává brzy.",
    text: "WeatherFrog je zdarma, pro iPhone a iPad.",
    frog: "Spící žába. Když na ni klepnete, probudí se.",
  },
  footer: {
    links: "Stránky",
    note: "WeatherFrog není určen pro nouzové situace. Řiďte se prosím oficiálními výstrahami a pokyny úřadů.",
    credits:
      "Počasí v aplikaci pochází z Apple Weather, mapy a cesty z Map Apple. Počasí nakreslené na této stránce je jen ukázka.",
    towns: ["Seznam měst z ", ", licence ", ", upraveno."],
    marks:
      "Apple, logo Apple, iPhone, iPad a iPadOS jsou ochranné známky společnosti Apple Inc. registrované v USA a dalších zemích a oblastech. App Store a iCloud jsou značky služeb společnosti Apple Inc.",
  },
  pictures: {
    today: "První stránka aplikace na iPhonu: velká teplota na obloze, žába na okraji listu a příští hodiny jako čára.",
    days: "Deset dní na iPhonu: u každého značka počasí, srážky a barevný pás od nejchladnější po nejteplejší chvíli.",
    night: "Aplikace na iPhonu v tmavém vzhledu za zimní noci: teplota se žábou a další hodiny.",
    places: "Seznam míst. Každé má vlastní pruh s oblohou a teplotou.",
    ipad: "Aplikace na iPadu: vlevo seznam míst, vedle něj velká teplota se žábou, příští hodiny, deset dní a podrobnosti.",
  },
  notFound: {
    title: "Tuhle stránku žába neviděla.",
    text: "Na této adrese nic není.",
    back: "Přejít na úvodní stránku",
  },
  open: "Zatím otevřené",
});
