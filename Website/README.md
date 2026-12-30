# WeatherFrog, the website

Three pages in English and Czech: the home page, the privacy policy and support. Vite, React, TypeScript and Tailwind CSS.
The folder needs nothing from outside, so it can move into a repository of its own as it is.

```bash
npm install
npm run dev        # while working
npm run build      # finished pages in dist/
npm run preview    # looks at dist/ as a web host would show it
npm run ready      # builds, and says what is still missing before the site may be published
npm run online     # the same, and puts it online if nothing is missing: only on the owner's yes
```

## Addresses

|         | English     | Czech          |
| ------- | ----------- | -------------- |
| Home    | `/`         | `/cs/`         |
| Privacy | `/privacy/` | `/cs/privacy/` |
| Support | `/support/` | `/cs/support/` |

The address is `https://weatherfrog.sebthe.dev`. The app links to the privacy and support pages in both languages, so
their paths stay for good, with the slash at the end.

Until the app can be downloaded, only privacy and support are online: the home page shows Apple's own pictures of the iPhone
and iPad, and Apple allows those only for an app one can download. `IS_IN_STORE` in `src/lib/site.ts` is the one switch.

|                         | Off, before the release         | On, from the release on |
| ----------------------- | ------------------------------- | ----------------------- |
| `/` and `/cs/`          | lead to support                 | the home page           |
| Logo, footer, 404       | no link to the home page        | link to the home page   |
| Pictures of the devices | not in `dist/`, not even unused | there                   |
| Button for the store    | on no page                      | leads to the store      |

With `npm run dev` the home page is always there, so that one can work on it. `npm run preview` shows what a visitor gets.

The host will be GitHub Pages, and the privacy policy names it. `dist/` is plain files, with the `CNAME` and `.nojekyll`
that a branch for Pages needs; a workflow ignores them. Pages shows `404.html` for an unknown address by itself.
Build with `npm run ready`: it fails while a gap in the words is open, a link leads nowhere, or a picture of a device lies in
`dist/` before the release. So such a site cannot go live.

The policy also says that the site uses no cookies and no analytics, and names nobody but Apple and GitHub. So nothing
may be loaded from anybody else: no fonts, scripts, pictures or films from another host.
Every page is written out at build time. Only the two home pages carry a script; the others have none.

## Going online

Only on the owner's yes, and in this order:

1. Fill in `src/lib/facts.ts`. This repository is public, so the address and the e-mail are public from then on. The line
   about the company is a duty in Czech law: its seat as in the commercial register, its number (IČO) and its entry there.
2. `npm run ready` has to end with "Nothing is open."
3. Make the public repository `weatherfrog.sebthe.dev` in the owner's own account, `Rektoooooo`, beside those of their other
   sites. It holds the finished pages only; the source stays here. Then `npm run online`, which goes no further than step 2
   while something is open.
4. In the settings of that repository, let Pages show the branch `main` from `/`. The address comes from the file `CNAME`;
   look that it stands there. The DNS entry is made already (2026-12-30): a `CNAME` for `weatherfrog` that leads to
   `rektoooooo.github.io`. And `sebthe.dev` is a verified domain of the account, so that nobody else can take one of its
   addresses. That rests on a `TXT` entry, which has to stay for good.
5. "Enforce HTTPS" can take up to a day to appear. The app opens the pages with `https`, so check all four after that.

On the day of the release: `IS_IN_STORE` on, `npm run online`.

## Where to change what

| What                                           | Where                                                                                                  |
| ---------------------------------------------- | ------------------------------------------------------------------------------------------------------ |
| The address of the site, the App Store link    | `src/lib/site.ts`. Turn `IS_IN_STORE` on once the app can be downloaded: the home page comes with it   |
| E-mail, address, date and the company's line   | `src/lib/facts.ts`. `null` shows as a yellow gap. Fill them in only when the site goes online          |
| Words of the privacy policy and support        | `Store/Texts` in the repository of the app, then `npm run words` here (or `npm run words -- <folder>`) |
| All other words                                | `src/content/en.ts` and `cs.ts`                                                                        |
| The app on iPhone and iPad, pictures and films | `uv run scripts/devices.py`, which says what it needs and writes `src/assets/app`                      |
| Pictures that a shared link shows              | `npm run sharing`                                                                                      |
| The frog and the icons                         | `uv run scripts/art.py`, from the originals in `raw/`                                                  |
| The frog's blinking, breathing and fingers     | `node scripts/motion.mjs`, with the timing of the app                                                  |
| Rain, snow and stars                           | `node scripts/weather.mjs`                                                                             |
| The chart of the 72 hours                      | `scripts/paint/paint.sh <folder>`, then `node scripts/paint/chart.mjs <folder>`: see below             |
| The drive in "On the road"                     | The same `paint.sh`, then `uv run scripts/paint/road.py <folder>`: see below                           |
| The weather on the chart and on the road       | `scripts/paint/chart.json` and `road.json`, then paint again                                           |

## The look

Chosen by the owner: the page is the app's first page, one large number on the sky and the frog on the edge of the sheet.
Their word on the first version was that it had to be much cleaner, like their other sites. So:

- One typeface, Geist, set tight. Headlines have two strengths: ink, then a quieter second part (`Title.tsx`).
- One column, one distance between sections, thin rules. No shadow on words, numbers or the frog.
- Colour comes from the weather: the sky, the stages behind the phones, the line. The page itself is paper and ink.
- One idea and one picture per section; everything smaller goes into the list "Also in the app".
- The frog appears where it does something. It is not decoration for every section.
- Skies are plain gradients with what falls, shines or passes in them. No scenery.

## The chart and the road: the app paints them

Their word on our own plain drawing was that it did not look like the app. So the app paints it itself: `paint.sh` copies
the app into another folder and lets its own drawing code (`HourSky`, `SkyMarks`, `SheetPaint`, `GraphLayout`) paint the
sky, the paper and the line, light and dark, once as on the iPhone and once as on the iPad. `chart.mjs` makes the pictures
small and writes `src/lib/chart.json`, which says where everything stands.

Words, weather signs, rain, wind, the mark and the frog are real parts of the page on top (`Line.tsx`, `line.css`), in the
sizes and colours of the app. When its chart changes, paint it again and compare, at the same scale. The pictures here
were painted from the branch `rebirth` (`REF=rebirth`).

- Under 60rem the hours are pulled as on the iPhone, and wider all of them stand there at once as on the iPad.
- The weather is made up, so the chart is called "An example" where the app has the name of the town, and Apple's mark is
  not there. Never put a real place over it.

"On the road" (`Road.tsx`, `road.css`, `src/lib/road.ts`) comes from the app in the same way. Its code paints the skies of
the six stops in every weather of the example (`SmallSky`), lays out the ground, the road and its signs (`RoadStage`,
`RoadCamera`, `RoadMarks`) and writes the sentence for every time of leaving (`RoadSummary`). `road.py` packs that into two
pictures and `src/lib/road.json`. The line moves, so the page draws it itself, by the rule of the app's `RoadLine`.

- One thing cannot be as in the app: Apple's map may not be here. In its place lies a plain ground in the colour that the
  app shows while its map loads, with towns and borders from the app's own list (GeoNames). The road between the six towns
  is worked out from their places, not taken from a map service.
- What only makes sense in the app is left out: the button that closes it, warnings, Apple's marks.
- From 64rem the sheet lies beside the road as on the iPad and the Mac, below that under it as on the iPhone.

## What moves

Their word on the second version was that it stood too still, and that they wanted real iPhones. So the page is alive, but
every motion says something: the weather changes, the line is drawn, the drive gets to the next town.

- When one arrives, the number rises and the frog climbs onto the edge. The weather above changes until one chooses.
- "Today" stays in place while one scrolls, and the next sky with the next page of the app rises over the last one.
  On a phone the headline goes out at the top first, so that the iPhone gets its room.
- The screens of the phones are recordings of the real app. A film plays only while it is seen.
- Headlines and rows come in once, from `data-enter` (`enter.css`). What goes on for ever is in `alive.css`.
- What is hidden before it comes in is only hidden while `html.moves` is set. A script in the head sets it, and takes it
  back if the page's own script never comes. So nothing can stay invisible.
- The road is drawn, then one drives along it from town to town, and then leaves later, when it is dry. Whoever touches it
  has it for themselves at once.
- The pause button stops all of it, and so does "reduce motion". Then the page is whole and stands still.

## Rules

- No cookies, no tracking, and nothing loaded from another server. The privacy policy says so.
- No picture with Apple's map in it, because the repository is public. See above for what lies under the road.
- Where a picture shows real weather, the words "Apple Weather" and the link to its other sources stay beside it (`Source.tsx`).
- Apple's devices come from Apple's own "Product Bezels" and stay as they are: whole, upright, no shadow, nothing on top,
  never moving. The bare frames stay out of the repository. A drawn or turning iPhone of our own is not allowed.
- The pictures and films here show real weather, and the words beside them say so. The iPad pictures in
  `Store/Pictures/Clean` have since been replaced by ones with made-up weather for the App Store. Those must not stand
  beside the words "real weather" or "Apple Weather", so do not run `scripts/devices.py` for the iPad with them.
- No Apple logo and no SF Symbols. The weather signs in `WeatherIcon.tsx` are our own.
- The frog is only the original one from 2012. It is never redrawn.
- The home page keeps to the facts in `Store/Texts/appstore.*.md`. Not in the app, so never here: rain radar, moon phases,
  widgets on the Mac, turn-by-turn navigation, weather without a connection, choosing kinds of alerts.
- Alerts depend on the device, so no text may promise that one arrives, or when.

The frog, the icon and all texts belong to IC Servis, s.r.o. The typeface is Geist (SIL Open Font License).
