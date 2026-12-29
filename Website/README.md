# WeatherFrog, the website

Three pages in English and Czech: the home page, the privacy policy and support. Vite, React, TypeScript and Tailwind CSS.
The folder needs nothing from outside, so it can move into a repository of its own as it is.

```bash
npm install
npm run dev        # while working
npm run build      # finished pages in dist/
npm run preview    # looks at dist/ as a web host would show it
npm run ready      # builds, and says what is still missing before the site may be published
```

## Addresses

|         | English     | Czech          |
| ------- | ----------- | -------------- |
| Home    | `/`         | `/cs/`         |
| Privacy | `/privacy/` | `/cs/privacy/` |
| Support | `/support/` | `/cs/support/` |

`dist/` is plain files, so any static host will do. The host should show `404.html` for an unknown address.
Let the host build with `npm run ready`: it fails while a gap in the words is open, so such a page cannot go live.
Every page is written out at build time. Only the two home pages carry a script; the others have none.

## Where to change what

| What                                                 | Where                                                                                                  |
| ---------------------------------------------------- | ------------------------------------------------------------------------------------------------------ |
| The address of the site, the App Store link          | `src/lib/site.ts`. Turn `IS_IN_STORE` on once the app can be downloaded                                |
| E-mail, postal address, dates and names in the texts | `src/lib/facts.ts`. What is `null` shows as a yellow gap on the page                                   |
| Words of the privacy policy and support              | `Store/Texts` in the repository of the app, then `npm run words` here (or `npm run words -- <folder>`) |
| All other words                                      | `src/content/en.ts` and `cs.ts`                                                                        |
| Pictures of the app                                  | `uv run scripts/pictures.py <folder>`, which writes `src/assets/app`                                   |
| Pictures that a shared link shows                    | `npm run sharing`                                                                                      |
| The frog and the icons                               | `uv run scripts/art.py`, from the originals in `raw/`                                                  |
| The frog's blinking, breathing and fingers           | `node scripts/motion.mjs`, with the timing of the app                                                  |
| Rain, snow and stars                                 | `node scripts/weather.mjs`                                                                             |

## The look

Chosen by the owner: the page is the app's first page, one large number on the sky and the frog on the edge of the sheet.
Their word on the first version was that it had to be much cleaner, like their other sites. So:

- One typeface, Geist, set tight. Headlines have two strengths: ink, then a quieter second part (`Title.tsx`).
- One column, one distance between sections, thin rules. No shadow on words, numbers or the frog.
- Colour comes from the weather: the sky, the stages behind the phones, the line. The page itself is paper and ink.
- One idea and one picture per section; everything smaller goes into the list "Also in the app".
- The frog appears where it does something. It is not decoration for every section.
- Skies are plain gradients. No drawn clouds, no scenery.

## Rules

- No cookies, no tracking, and nothing loaded from another server. The privacy policy says so.
- No picture with Apple's map in it, because the repository is public. The road on the home page is our own drawing.
- Where a picture shows real weather, the words "Apple Weather" and the link to its other sources stay beside it.
- No Apple logo and no SF Symbols. The weather signs in `WeatherIcon.tsx` are our own.
- The frog is only the original one from 2012. It is never redrawn.
- The home page keeps to the facts in `Store/Texts/appstore.*.md`. Not in the app, so never here: rain radar, moon phases,
  widgets on the Mac, turn-by-turn navigation, weather without a connection, choosing kinds of alerts.
- Alerts depend on the device, so no text may promise that one arrives, or when.
- Everything that moves stops for people who asked their system for less motion.

The frog, the icon and all texts belong to IC Servis, s.r.o. The typeface is Geist (SIL Open Font License).
