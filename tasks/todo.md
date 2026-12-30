# WeatherFrog reborn: plan

Status: phase 1 (data core on WeatherKit) built and tested live on 2026-12-24. Phase 2 (the app) finished on 2026-12-24, with open checks listed there. Phase 2b (the new look) being built since 2026-12-25. On 2026-12-25 the user asked for the whole app to be finished: phases 3, 4 and 5 follow phase 2b without a further go-ahead. Phase 6 stays out, it was only ever a list of extras.

What that go-ahead does not cover, each needs its own yes: pushes (local commits of each finished step were approved the same day); anything in the developer account (an app group, a widget App ID, devices); how clause 1.6 of the WeatherKit terms is read for background checks; days of testing on a real iPhone. Phases 3 to 5 are therefore built and tested as sample builds, and what is left is listed.

Goal: a native app for macOS, iPhone and iPad with widgets, showing Apple WeatherKit forecasts, with the original frog as its identity.

## Ground rules

- `~/Developer/WeatherFrog` is read-only reference. All new work happens here.
- New code starts from the clean `master`. Nothing is carried over from `develop` (2017 UIKit prototype on Dark Sky, which no longer exists).
- "Dashboard widget" is read as: desktop and Notification Center widgets on Mac, Home Screen, Lock Screen and Today View on iPhone and iPad. The old macOS Dashboard is gone.
- WeatherKit rules (Apple Developer Program License Agreement, Attachment 8, and developer.apple.com/weatherkit, read 2026-12-24): the Apple Weather mark and legal link must show with the data; no fee for the data in its original form; stored only temporarily and in a limited way; no secondary database; official warnings unaltered, with their source and link; not for emergency use; a set notice in the user licence.
- This repository is public, so no real WeatherKit response is saved in it. Tests use forecasts written by hand.
- WeatherKit has no Developer ID support, so the Mac app ships only through the Mac App Store.

## Decisions needed

- [x] Frog: animations made from the original 2013 images, not a redraw (decided by the user, 2026-12-24)
- [x] Sounds: tiny and discreet (decided by the user, 2026-12-24)
- [x] Originals: the owner's image folder adds separate head and log layers and a deck-chair frog, but nothing larger (copies in `design/originals`). Full-width use still needs enlarged, retouched layers
- [x] Background weather alerts for the current location, as in 2014: core feature, not an extra (decided by the user, 2026-12-24)
- [x] Weather source: Apple's WeatherKit alone, called on the device (decided by the user, 2026-12-24). Replaces the earlier choice of MET Norway through an own server
- [x] Own server on Proxmox: no longer needed for weather. With it go the questions of reaching it away from home and of a contact for MET
- [x] Rain chance: shown, WeatherKit has it for every hour. Value for Prague still to be seen live
- [x] Licence: replace GPLv3 with all rights reserved (decided by the user, 2026-12-24). Text in `LICENSE`, holder IC Servis, s.r.o.
- [x] Rights: all code, graphics and other resources belong to IC Servis, s.r.o. (confirmed by the user, 2026-12-24)
- [x] Apple developer account: available (user, 2026-12-24)
- [x] App ID: `com.ic-servis.WeatherFrogPro` (decided by the user, 2026-12-24). Since 2026-12-29 `com.ic-servis.WeatherFrog`, see "Release"
- [x] Price: free (decided by the user, 2026-12-24)
- [x] WeatherKit switched on for the app ID, under both Capabilities and App Services (2026-12-24, the user signed in; page reloaded and both still on)

## Phase 1: data core on WeatherKit

- [x] Own forecast types in `Packages/WeatherFrogKit` (current, hours, days, sun, warnings, credit). App, widgets, frog and alerts use only these, so the source stays replaceable. The MET-only types and client moved to `parked/met-norway`, together with the server and its test data
- [x] One WeatherKit source behind a small protocol, plus a hand-written one for tests and previews
- [x] Own list of weather conditions, each mapped from WeatherKit's 34, with a safe answer for ones Apple adds later
- [x] Keep a forecast only until the expiry time Apple sends with it. After that the frog sleeps and no old numbers show (our strict reading of clause 1.6). Since 2026-12-28 this holds for the app, and the widget has an exception, see phase 5
- [x] Clear errors: no network, not permitted, unknown. A pause after failures.
- [x] Apple Weather mark and legal link as one reusable view (`WeatherCreditView`), seen with the real marks in light and dark
- [x] Smallest signed app with the ID `com.ic-servis.WeatherFrogPro`. Built and runs with sample weather. WeatherKit is on for the app ID; signed with a development profile and running with real weather
- [x] Verify: offline tests, then live for Prague, Oslo and Longyearbyen: rain chance, warnings available or not, polar night, expiry times. Prague beside MET's forecast for the same hours (10 hours compared: within about 1 °C, same pressure, light rain from midnight in both)

### Design

- `Packages/WeatherFrogKit`, no dependencies, iOS 18 and macOS 15. `Models` are our own types. `WeatherSource` is the only door to a service: `WeatherKitSource` is the real one, `SampleWeatherSource` the hand-written one (debug builds only, never shown with Apple's credit).
- Every part of a forecast (now, hours, days, warnings) carries its own expiry time from Apple. An expired part disappears, the others stay.
- `ForecastProvider` (actor): returns the stored forecast while it is complete; otherwise asks once, however many callers wait. When asking fails, the unexpired parts are still returned; with none left, the error is thrown. After a failure other than being offline it waits 1 minute, doubling to 30, before asking again. A person tapping "Try again" skips the wait. After a success the same place is not asked again for a minute, even if a part arrived already expired.
- WeatherKit gives official warnings no expiry of their own when there are none, so they take the earliest expiry of the other parts.
- Two builds: sample (no WeatherKit entitlement, runs without a profile, labelled as not real) and live (entitlement plus the user's profile). The app never falls back from live to sample by itself. A build may register something in the developer account only with the user's OK, as on 2026-12-24 (this Mac and one development profile).
- `ForecastStore` (actor): one small file per place in Caches, for app restarts and later the widgets. Expired parts are never returned and are wiped from the disk at the next read or save, except the hours and days that are kept for widgets, see phase 5. Files with nothing left are deleted.
- `App/`: one SwiftUI target for iPhone, iPad and Mac, project generated by XcodeGen from `project.yml`. For now it only shows what the core delivers for Prague, Oslo and Longyearbyen, with the credit and a still frog that sleeps when everything has expired.
- An answer that arrives already expired counts as nothing new: the unexpired stored parts are returned, or an error.
- The team ID stays in an ignored `Config/Local.xcconfig`, because the repository is public.

Checked on 2026-12-24: a scratch package using current, hourly, daily, warnings, availability and attribution compiles in Swift 6 mode for macOS 15 and iOS 18.

### Checked on 2026-12-24

- Data core: 43 tests pass, no network used.
- App: builds without warnings for Mac, iPhone and iPad, sample and live, and Release for iPhone. Looked at on the Mac, an iPhone 17e and an iPad Pro 11-inch simulator: light, dark, largest text size, polar night, failures, forecast expiring in the background, and a Mac window behind another app. Hidden past the expiry, the Mac app dropped the numbers and fetched again when shown.
- Not checked: largest text size below the top of the page, iPad in landscape, wake from sleep, a slow answer for an earlier place.
- One live try in the iPhone simulator without a profile. After about 30 seconds WeatherKit answered `WeatherDaemon.WDSJWTAuthenticatorServiceListener.Errors` code 2, "could not generate an authentication token". The app showed it as intended. The Mac's DNS was failing at the time, so this did not prove that the missing setup was the only cause. The live test below settled it.

### Live test, 2026-12-24, with WeatherKit switched on

- [x] First line of `README.md` corrected: WeatherKit instead of YR.no
- [x] Team ID in `Config/Local.xcconfig` (ignored by git). Xcode registered this Mac and made the development profile, with the user's OK. `WeatherFrog Live` runs on the Mac and in the iPhone 17e simulator with real weather
- [x] Prague, Oslo, Longyearbyen, Sydney: 231 hours (Sydney 240), 10 days, first hour is the running one, times in the place's own zone, polar night without sunrise. Current weather and warnings live 5 minutes, hours and days 1 hour. Official warnings: available for the first three, unsupported for Sydney, and the app says so
- [x] The credit with the real mark: dark on the Mac, light on the iPhone. VoiceOver did not get the mark; fixed
- [x] Bad connection and refusal give the same domain and code. Only the refusal has a failure reason ("HTTP 401"), seen in the simulator's log of 17:00 and 17:16. The app now tells them apart by that. A real refusal checked with a temporary app ID that has no WeatherKit
- [x] A bad connection during sign-in therefore no longer starts the pause
- [x] With a valid sign-in but no network, WeatherKit hides the connection error inside its own (`WDSClientErrors 0`). The app said "unavailable" and paused; it now finds the cause. Checked with the real error: a Mac copy without network access and an empty store
- [x] One failed refresh left "Now" missing until the hours expired, up to an hour. The app now asks again every minute while someone is looking
- [x] Parts arriving with less than a minute left: does not happen, the shortest life seen is 5 minutes
- [ ] Sign-in itself failing because the network is off. It runs in a system process, so the copy without network access did not cover it. So far only the logged error of 17:00 (a timeout) and a unit test with its shape
- [ ] A sign-in failure with any answer counts as a refusal, also a server fault (5xx) or too many requests (429). Tell those apart if they ever turn up
- [x] When the hour turns and no new forecast arrives, the list still starts with the past hour (seen offline at 18:00). Phase 2 redraws on the hour
- [x] The wait before a bad connection gives up: about 30 seconds of "Loading" is too long for the real app. Phase 2 says after 12 seconds that it is slow
- [ ] The current weather lives 5 minutes, so an open app asks 12 times an hour. Count this against the 500,000 calls a month before release

## Phase 2: app on all three platforms

Status: approved by the user on 2026-12-24 as planned, including the GeoNames download and a local commit after each step. No push.

Goal: the app a person would use every day on iPhone, iPad and Mac, with the original frog as a still picture. Moving frog, ladder, sounds and icon are phase 4, alerts phase 3, widgets phase 5.

### What it looks like

The window's size decides, never the device, so iPad split screen, a small Mac window and iPhone Duo need no code of their own.

| Window | Shows |
|---|---|
| Narrow (iPhone upright, small Mac window, Duo closed) | One day per page, swipe sideways as in 2014: date, frog, morning / day / evening, hour list, sunrise and sunset. The first page adds the current weather and official warnings. Tapping the date opens the ten-day list to jump to a day |
| Low and wide (iPhone on its side) | The 72-hour chart alone, as in 2014. A chart button opens it without turning the phone |
| Large (iPad, Mac, Duo open) | Places on the left. Current weather and frog, chart, ten-day list and the chosen day on the right |

- Places are the first column everywhere. On iPhone the back button leads there, like the 2014 side menu.
- First start: the waiting frog with "Use my location" and "Find a town". No location question before a tap.
- Apple's weather symbols for now. Own ones that match the frog are a phase 4 question.
- Colours from the agreed mockup: greens, cream, orange temperature line (the 2014 orange), blue rain, each with a dark version.

### Decisions

- [x] **Town names come from a built-in list, not from Apple's search.**
  - Why: Apple's agreement counts "latitude and longitude coordinates" as map data, and clause 2.5 of Attachment 6 lets map data be stored only temporarily. Read strictly, a town found with Apple's search must not be kept as a pinned place. Place IDs may be kept, but tests on 2026-12-24 returned none for Prague, Brno, Oslo and Reykjavik. Clause 2.4 also wants an Apple map beside every result shown.
  - Apple's search was also weak in the test: limited to towns, "Praha" gave "Prague 8" and "Sněžka" gave an error.
  - Instead: GeoNames `cities1000`, about 172,000 towns above 1,000 people or with a local office, with coordinates and time zone, under CC BY 4.0. Search works offline and sends nothing anywhere.
  - Cost: a larger app (the list is 15 MB, 8.5 MB compressed), a credit in the app and a separate notice in this repository, no villages below 1,000 people (the map pin reaches them), and a new list only with an app update.
  - A pin on the map may be kept, in our reading: the coordinate is where the person pointed, not something Apple's service returned. It is rounded to about 1 km, and its name and time zone come from the built-in list.
  - Alternative: Apple's search with the chosen place kept on the device. Finds every village and address, but only under a looser reading of clause 2.5
- [x] Wind in Czech: m/s as in the mockup. ČHMÚ and Czech Television forecast the wind in m/s, In-počasí and Meteoblue show km/h, and Apple's formatting gives km/h. A setting changes it
- [x] Day parts: morning 06–10, day 10–18, evening 18–24. In Czech "Ráno", "Přes den", "Večer". In 2014 the first part was 00–10, so its "morning" was really the night. Each part shows the temperature of its middle hour as in 2014, the highest rain chance and the total rain. Its symbol is the wettest hour's when rain is likely, so a wet spell is not hidden
- [x] Recent places not pinned are forgotten after 48 hours (2014: 6 hours, adjustable to 48)
- [x] Each pinned place in the list shows temperature and symbol, as in the mockup. They come from the hourly forecast, which lives an hour, so each place is asked at most once an hour and only while the list is visible
- [x] When the 5-minute current weather runs out, the top shows this hour's forecast, labelled as such, until the next answer. Asking again every 5 minutes only while the window is in front, otherwise every 30 minutes. Warnings that ran out say when they were last checked

### Steps

Each step ends with passing tests, a warning-free build for Mac and iPhone, a look at the running app, and a local commit on `rebirth`. No push.

- [x] **1. Towns and places (package).** Script that turns three GeoNames files (`cities1000.zip`, `admin1CodesASCII.txt`, and `alternateNamesV2.zip`, 205 MB, for the Czech names) into one read-only SQLite file: names in English and Czech, region, country, coordinates, time zone, population. The result is committed, the downloads are not, so a fresh clone builds without a network. Search without accents, biggest town first. Nearest town to a point. `Place` as a stored type (town, pin or current location) and a list of pinned and recent places in Application Support. Tests: "praha", "Vídeň", two Springfields, nearest town, sea without a town, a pin across a time zone border, date line, expiry of recents, damaged file
- [x] **2. Day parts and chart numbers (package).** Pure code: parts of a day, the 72 hours, night bands from the real sun times, temperature scale, logarithmic rain scale that keeps drizzle visible, an icon and a wind arrow every 6 hours. Tests: 23- and 25-hour days, today with parts already over, polar night and day, half-hour zones, missing hours, a completely flat temperature
- [x] **3. App frame.** Sidebar and detail, a chosen place per window, first-start screen, Mac menus (refresh, find a town, settings). Refresh rules from above, redraw when the hour turns, give up a slow connection after about 12 seconds instead of 30
- [x] **4. Now, day pages, ten days.** With warnings and the Apple Weather mark on every weather screen
- [x] **5. Chart.** One Swift Charts plot: temperature in the upper band, rain in the lower, so both share the hours. Swift Charts has one vertical scale, so step 2's code places both bands on it, with our own axis labels. Pointing or touching shows the values of that hour. Spoken by VoiceOver with real numbers
- [x] **6. Adding a place.** Search field, map with a pin set by a tap and named after the nearest town (editable). The nearest town can lie across a time zone border, so the pin's zone is checked against the start of the day that WeatherKit sends. "Use my location", with approximate accuracy, asked only then
- [x] **7. Settings and licence.** Temperature, wind, rain and pressure units, each "automatic" by default. About screen with IC Servis, GeoNames credit, user licence with Apple's required notice word for word, no emergency use, no reverse engineering. The licence wording needs the owner's review before release
- [x] **8. Czech and accessibility.** All texts in English and Czech, largest text size on every screen, VoiceOver, more contrast, Reduce Motion
- [x] **9. Check everything.** Mac (small, medium, wide window), iPhone 17e, iPhone Duo closed, half open and open, iPad upright, on its side and in split screen; light and dark; English and Czech; real weather and sample weather; no network at first start; wake from sleep

Steps 1 and 2 do not depend on each other. 4 and 5 need 2 and 3. 6 needs 1 and 3.

### Review of step 9, 2026-12-24

Tests: 158 in the package, the Mac app tests, 11 accessibility audits on the iPhone 17e, and every text has Czech. Mac builds of sample, live and release without warnings.

Looked at: the Mac app, iPhone 17e, iPhone Duo (closed, half open, open, turned) and iPad (upright, on its side, middle and narrow window). Light and dark, English and Czech, though not every combination on every device. Real weather on the Mac, iPhone and iPad, the last two in the simulator.

Found and fixed:
- iPad: the place list had square white cards and did not mark the open place
- Ten days: rain amounts were cut short in narrow columns
- iPhone Duo: the next day showed under the bar at the side, the frog's log ended before the screen did, and closed on its side it did not show the chart alone. The largest iPhones missed the chart by one point
- Mac: a VoiceOver press on a place did not open it (fixed with step 8)
- Test builds with real weather now take `-place` and `-samplePlaces`, with a list of their own

Not checked, to do before release:
- [ ] A real iPhone and iPad: everything so far ran in simulators
- [ ] Wake from sleep on the Mac
- [ ] VoiceOver by ear, Reduce Transparency, Bold Text
- [ ] Mac: keyboard only, and the context menus for renaming and unpinning a place
- [ ] Mac: Settings by Cmd-comma, Refresh in the menu, the place list in a narrow window
- [ ] iPad: the search sheet, and a short, wide window
- [x] The label "Forecast for 14:00" once the current weather has expired: seen 2026-12-28 at five sizes, both languages, 12 and 24 hours. Right as it was
- [x] The error page showed a technical line under the button, also in release. The page no longer has it, the system's log does
- [ ] The owner reads the user licence, English and Czech

Small things left as they are: the longest names break at the largest text size ("Longyear-byen"), and on the settings and error pages the log ends in a straight cut, as in the original picture (phase 4, larger artwork).

### Known limits

- Calls, assuming one request counts as one: an iPhone opened 5 times a day with 5 places uses about 10 a day, so 500,000 a month cover about 1,600 such people. A Mac window visible 10 hours a day, one of them in front, with 5 places uses about 70 a day, enough for about 240 such people. More calls can be bought. Count again before release.
- Four iPad simulators on this Mac have missing data. Checks use a temporary one, deleted afterwards.
- This Mac has no iOS 18 simulator and no macOS 15, the oldest versions the app promises. Before release either test there or raise the minimum.
- Not part of this phase: privacy policy, App Store page and screenshots.

## Phase 2b: the new look, "Rim"

Status: design chosen by the user on 2026-12-25. Build plan written the same day. **The user said go on 2026-12-25**, for all eleven steps.

Goal: the whole app in the chosen look, on iPhone, iPad and Mac: a full sky, one giant temperature, the original frog holding the edge of a sheet, the forecast on that sheet. The data core, places, units, texts and tests of phases 1 and 2 stay; nearly all views are replaced.

### What changes for a person using it

- One page that scrolls, instead of one page per day. **Swiping sideways from day to day goes away** (decided for phase 2 as in 2014). A sideways swipe now moves the hours, and tapping a day opens it in place.
- Places, chart and search sit in a floating capsule with three icons. Settings move to the places screen.
- New: one sentence about what is coming ("Dry until Sunday. Warmest at 16:00.").
- Glass on the capsule from iOS 26 and macOS 26. Before that, a frosted material.
- iPad and Mac are redrawn too: places on the left, one sky across the window.
- The frog stays still in this phase: eyes open, asleep when there is no weather. Blinking, half-closed lids, moving fingers and sounds remain phase 4.

### Proven in a throwaway Swift app, 2026-12-25

- The first screen matches the chosen picture: outlines of the number overlap by 98%, sky colours differ by at most 5 of 255.
- Scrolling with the frog, sheet and number moving together: no late frame in 479 on the simulator, about 1 ms of main-thread work per frame.
- Light and dark, five weathers, text sizes up to the largest, a very long town name, the same code on the Mac, the capsule with and without glass.

Rules that came out of it:
- Move the layers with `visualEffect`. Page state driven by the scroll offset redraws the whole page and costs more than twice as much.
- `ScrollTargetBehavior` also catches `scrollTo` from code, so "Hour by hour" must aim at a resting position.
- The clock turns white over a dark sky only through `preferredColorScheme` on the window, which flips every colour below it. The content's own scheme has to be set back.
- Hide the system's blur at the scroll edge (iOS 27), it smears the town name.
- The number is drawn from the font's outline: `Font.Width` has fixed steps only.

Not proven: iOS 18 and macOS 15 (no simulator here), a real iPhone, scrolling on the Mac, the chart turned on its side, the frog travelling between screens.

### Rules that do not move

- Apple's mark and the link to the data sources wherever weather shows, also on the places screen, where the drawing forgot them.
- Official warnings word for word, with agency, severity and link. No colour name of our own: the drawing's "Orange warning" was invented.
- The label on sample weather stays, in a place that does not push the sky down.
- The window's size decides, never the device. The app never shows expired weather. A widget may, see phase 5.
- Text contrast 4.5:1, the giant number 3:1, targets 44 pt, everything readable with Reduce Motion, Reduce Transparency and more contrast.
- Nothing by Apple goes into this public repository: no exported symbols, no map pictures from the prototype.

### Kept as they work today, only restyled

The drawing does not show these. None is dropped: several warnings at once, "no official warnings" and when they were last checked, "Forecast for 14:00", local time of far places, slow loading, errors other than no network, location refused, rename / pin / unpin / reorder, the pin on the map, all unit choices, about, licence, credits, Mac menus and shortcuts, pull to refresh.

### Decisions

- [x] **The giant number: "Soft"** (chosen by the user, 2026-12-25, from three built in Swift): the system's rounded digits, 188 pt high on a phone, lit from above, with a short minus sign. It replaces the flat, condensed blue everywhere, also on iPad and Mac. The same height from 0 to 39 degrees, two-digit frost about 80%. The sheet starts higher than in the chosen picture, so more hours fit
  - Contrast at least 3:1 in every weather. In dark mode its foot was still too pale on a sunny day (15% below): new colours for sun, heat and frost measured on 2026-12-25, all twelve skies now reach 3:1, built in step 4
- [x] Day swiping goes away (above): confirmed by the user with the go-ahead, 2026-12-25
- [x] Dew point and visibility also come from the hourly forecast, so they do not vanish when the 5-minute current weather runs out
- [x] Heat has its own sky from 30 degrees up by day. Cloud and fog get a calm grey one, which the drawing lacks

### Steps

Each step leaves an app that runs, with passing tests, builds without warnings for Mac and iPhone, and a look at the running app beside the drawing. The old views stayed until step 10 and are gone since 2026-12-27.

- [x] **1. Pictures.** The frog without its log (open, asleep) cut from the original into the app, with the script that cuts it, in `design/rim`. Done 2026-12-25: 163 package tests pass, Mac and iPhone builds without warnings
- [x] **2. Sample weather for every mood.** Sun, heat, clear night, rain, cloud, frost by day, a severe warning, midnight sun. Without them no sky can be checked. Done 2026-12-25: twelve moods, `-sampleMood sun` to `missingHours`, and `-samplePlaces moods` for a different one in each place
- [x] **3. Rules as pure, tested code (package).** The outlook sentence in English and Czech, which hours get a figure, colour of a temperature, rain spells and their sums, the next three parts of the day across midnight, "3 degrees warmer than Saturday", wind directions, length of the day, new skies, layout widths. Tests: missing hours, 23- and 25-hour days, polar day and night, twelve-hour clocks, every Czech weekday. Done 2026-12-25: 278 package tests pass. Left as it is: in the hour that repeats when the clocks go back, a stop at the second 02:00 still reads "Stops at 02:00."
- [x] **4. Building blocks.** Sky, rain and snow, sheet, frog on its edge, giant number, capsule. A hidden gallery shows each in every weather, light and dark. Done 2026-12-25: 32 app tests pass, `-showRimGallery YES` shows them. Not looked at yet: Reduce Motion, Reduce Transparency, systems before 26, the Mac's mouse wheel (steps 9 and 11). In a language written from right to left, high and low would touch the number
- [x] **5. Today on the iPhone.** Scrolling, hours, parts of the day, ten days that open in place, sun, wind, values, warnings, credit. Layout for the largest text sizes. Done 2026-12-26: 401 package tests and all app tests pass, builds for Mac and iPhone without warnings. Looked at in six kinds of weather, light and dark, Czech, the largest text, 320 pt wide. The capsule opens the new chart
  - [x] The accessibility audits ran for the first time: 5 of 11 pass. Sorted out and rewritten 2026-12-27: Apple's audit goes over 21 pages in light, dark and the largest text. Every complaint that is let through is written down with its reason, never a whole kind of them. The audits measure contrast on the picture themselves
  - [x] Small stars in a clear night sky, built 2026-12-28. Built differently: the sentence can take one line more than drawn, so the rim sits lower
  - [ ] Not looked at: VoiceOver by ear, Reduce Motion in the running app
- [x] **6. Places and search.** Skies as a list, search in the field, my location, the map
  - [x] Places and search, 2026-12-26: every place is a strip of its own sky with its temperature, and the frog sits on the open one. A tapped strip grows into the page and takes the frog along. Order, names and pins change in place, towns are found while typing. 2400 app tests pass, builds for Mac and iPhone without warnings. Filmed on the simulator and looked at picture by picture
  - [x] The map and the warnings, 2026-12-26: a map over the page, a pin with the nearest town and a name of one's own, and the weather of the pinned places on it. Several official warnings stand as a stack, each with its own words, agency and link. 2435 app tests pass, builds for Mac and iPhone without warnings
  - [ ] In the largest texts the map's form is lower than drawn, so that Apple's mark stays. A place under that mark is hidden until the map moves
  - [x] "Ostr" listed East Jerusalem before Ostrava, because of a Swedish name in the town list. A town's own name counts more now, 2026-12-26
  - [ ] The minus in edit mode removes a place at once, without a way back
  - [x] The frog sat on the low sheet of the list when "My location" was open without a position, and hid a digit of the last strip on small phones. He waits on the page's edge now and the list has no frog then
  - [x] The pieces that 6 and 8 share, 2026-12-26: a sheet that rises over any page and takes the frog along, its field, wide button and rows, and every page of a phone in its place with its old content. The app now knows why there is no newer weather, for the page and for each place in the list. 409 package tests and 1946 app tests pass, builds for Mac and iPhone without warnings
  - [ ] Not proven: whether VoiceOver stays on a risen sheet (the buttons of the page below are still in the raw tree), and pulling it down with a pointer on the Mac. Closed with the keyboard up, the map changes its scale in the last moment
- [ ] **7. Chart.** 72 hours with the line as the sheet's edge. Works however the phone is held, never turned by 90 degrees on an upright phone, and the hours are moved sideways with a finger (the owner's wish, 2026-12-25)
  - [x] First version, 2026-12-26: all 72 hours across a phone on its side, a large window, and stacked in the largest texts. A finger reads any hour. The capsule opens it since step 5. 344 package tests and 124 app tests pass, builds for Mac and iPhone without warnings. Looked at in every mood, light and dark, Czech, twelve-hour clock, more contrast
  - [x] Hours that scroll sideways, on an upright phone and on its side (the owner's choice, 2026-12-25), 2026-12-26: a finger moves them, they come to rest on a whole hour, a tap goes to an hour, "Now" goes back. The hour stays when the phone is turned and when new weather comes. It replaces the page that was turned by 90 degrees. 409 package tests and 2301 app tests pass, builds for Mac and iPhone without warnings. Swiped, tapped and turned on the simulator, compared with the drawing in 23 pictures
  - [ ] The frog moves out of sight with the first hours, as drawn. Asked the owner whether he should stay, no answer yet
  - [x] Found on a real iPhone 16 Pro (iOS 27.0, 2026-12-26): the chart took 72 % of a processor core while it was moved, because every hour that passed built the whole chart anew. Repaired the same day: everything the chart is made from is one value, and only a change of that makes a new one. While 48 hours pass, the layout was made 48 times and is now made not once
  - [x] Measured again on the same iPhone, 2026-12-27, real weather, by `xctrace` with a trial build that rolled the hours to and fro without a pause: 27 % of a core while they move (between 21 and 31), 6 % at rest, which is the frog's own movement. The rest of the 27 is SwiftUI bringing the words and marks of each new hour onto the page
  - [x] The endless animation that the test tool reports after the phone was turned costs nothing: app and drawing process use as much at rest as after a fresh start (simulator, 2026-12-27)
  - [ ] Not measured: a finger instead of the trial build, the phone on its side, and the graphics chip
  - [ ] Not proven: a real iPhone (smoothness at 120 Hz, the tick under the finger), iOS 18, VoiceOver by ear. Colour of the clock over a changing sky waits 0.4 s, found by trying on iOS 27.2 only
  - [x] A phone on its side shows the new page when a forecast has run out, 2026-12-27; by the code, not played through
  - [ ] Not looked at yet: VoiceOver's order by ear, the Mac, how smoothly it scrolls. Names of days are small in the largest texts
- [x] **8. First start, loading, errors, settings, about**
  - [x] Settings and about, 2026-12-26: every unit is a tile with a number of its own, so the choice shows what it does. Switches for the alerts and for the sounds. About, licence and credits on the same sheet, and in windows of their own on the Mac. All four pages together: 409 package tests and 2496 app tests pass, builds for Mac and iPhone without warnings, tried on an iPhone 18 Pro simulator
  - [x] First start, loading and errors, 2026-12-26: a sky, one giant sign (a question mark, three dots, a sleeping frog's Zzz) and the frog on the sheet. When the weather comes, the page turns into Today without a cut. 2318 app tests pass, builds for Mac and iPhone without warnings
  - [ ] Changes of these pages are announced to VoiceOver, but nobody has heard it yet
  - [ ] American units at 375 pt stand in two columns
  - [x] In the largest texts the gear and the capsule did not react to a simulated tap. The cause: a finger that stays longer than 0.15 s brings the system's large sign, and that kept the touch from the button. Repaired 2026-12-27: the button is pressed when the finger lifts there. The gear also had a wrong frame for VoiceOver once a sheet had closed
  - [ ] The chart opens again by itself when weather returns after it ran out
- [ ] **9. iPad, Mac, iPhone Duo.** One column from 680 pt, places open from 1000 pt, the phone page below. Mac title bar, pointer, keyboard. Wide chart, search and map still need a drawing: made first, in this step
  - [x] The page itself, from 680 pt, with the places beside it from 1000 pt or pushed in before that. Ten days side by side, one opens in place; hours, wind and values below one sky. Joined with the new phone pages on 2026-12-26: 409 package tests and 2,717 app tests pass. Looked at as pictures the Mac app draws of its own window, 834 to 1600 pt wide: dark, sun, rain, snow, two warnings, no network, no position, Czech. The phone page is the same to the pixel as before
  - [x] Looked at on an iPad simulator with real glass, 2026-12-27: upright and on its side, light and dark, sun, heat, rain, frost and night, the list, the chart and the map. Search with its keyboard, swiping a row, its menu, and a finger that drags a place all work. Found and repaired: a grey block of night at the left end of the hours, although the sun had risen before the first of them
  - [ ] Not looked at yet: a real iPad, a live Mac window with its glass, scrolling and keyboard
  - [x] iPhone Duo, looked at in the simulator 2026-12-27: open and half open, wide and upright, Today, list, chart, map and no internet are right without a change. The days and the frog keep clear of the fold
  - [ ] iPhone Duo, closed and upright: the sky ends at the camera's column, the frog of a raised sheet sits on the clock, the first line sticks to the upper edge
  - [x] The chart and the map open in the place of the page while the places stay; one thing at a time, and a search brings the list with it
  - [x] The list of places with its search, the first start and every state without weather, the chart and the map in the new look, 2026-12-26: strips of sky beside the page or pushed in over it, removing with a way back, 72 hours over the whole width with the frog at the left, a map with its form at the foot. A change of place turns the page without a jump. 409 package tests and 3,664 app tests pass, builds for Mac, iPhone and iPad without warnings, with sample and with real weather. Looked at as pictures the Mac app draws of itself, 834 to 1440 pt wide. The phone's pages are the same to the pixel as before
  - [x] Known faults of the list in a wide window, repaired 2026-12-27: rain fell over its words; the search stayed on under a map opened from it; "Use my location" still won after another place was opened; it asked for weather while only the search was in sight; a strip being dragged stayed lifted when the search opened; the arrow keys' mark stayed on a removed place; Return right after typing opened the old answer; three colours on glass were too faint
  - [x] Those colours on real glass, seen on the iPad simulator 2026-12-27: the button over a hot sky in dark mode was white on light glass (2.3 to 1). Glass on the sky is now as light or as dark as the sky and no more as the paper. Measured again: 13.0 to 1 in the heat, 9.7 at night, and at least 5.6 in rain, frost and sun
  - [x] Tests for two rules that were built without: the sheet's edge glides when weather arrives, and arrow keys on the map go on from the last goal. A map that nobody sees asks for no weather any more. 2026-12-27
  - [x] The findings of a review of the app on a phone, 2026-12-26: turning between pages, search, sheets, numbers and words. Repaired 2026-12-27, those of the largest text in a step of their own. 428 package tests and 3,797 app tests pass, builds for Mac and iPhone without warnings, with sample and with real weather. Nine pages compared with the version before: only what was meant to change has changed
  - [ ] To see on a real iPhone: whether a white edge flashes when the phone is turned in light mode, and whether a town being typed stays above the keyboard when the phone is turned and turned back
  - [x] VoiceOver under the finger found only the chart and Close on the chart's page. Repaired 2026-12-27: the hours leave out the name over them and the foot. The chart itself says the reading
  - [x] After a place was chosen on the map, VoiceOver's finger found the rows of Today and not the buttons that lie over them. Found by a walk through the app, repaired 2026-12-27
  - [x] In the largest Czech text the form of the map cut off its last lines. Repaired 2026-12-27
  - [x] While a town is searched on a phone, VoiceOver still found the places under the search, and tapping one only closed it. They are hidden then, and the space beside the search says Close. Repaired 2026-12-27
  - [x] Rare: on a day whose rain is written as zero, with neither a current value nor any hour known, the sky showed drizzle while the row of the day did not (repaired 2026-12-28)
  - [ ] A town opened from the search after a scrolled page was not filmed, and the largest text does not keep the day listed under the hours when the phone is turned
  - [x] Real weather on the iPhone (Prague, 2026-12-26) read oddly beside itself: the head said "Dry until Monday" while the rows of today (0.01 mm for the whole day) and Sunday (0.2 mm, 13 %) showed Apple's drizzle. Decided and repaired 2026-12-27: a day whose rain is written as zero looks like most of its hours still to come, and the sentence knows rain that only its day tells. With an official warning every sign stays as Apple sent it, because a warning does not say which days it means
- [x] **10. Clean up**, 2026-12-27. Old views, colours and texts are gone: 60 files, 3,250 lines and 55 texts fewer. Every text has Czech. The accessibility audits are rewritten. A second pair of eyes looked for anything still needed among what went and found nothing
  - [x] The test `theTextOfWeatherFormatIsUnderstood` failed once in about fifteen runs: the same digits came out 0.14 pt wider. The cause, found 2026-12-27: now and then the system does not deliver the rounded font when several threads make and free it at once. It is made once now and kept
- [ ] **11. Check everything.** All sizes, light and dark, English and Czech, real weather, no network, performance, and the open points of phase 2 that this touches

3 and 4 do not depend on each other. 6, 7 and 8 need 5's pieces but not each other.

## What "finished" means (2026-12-27)

The owner: "keep going until the whole app is finished". Done without asking:
- [x] A phone on its side without a chart in the new look, and the closed iPhone Duo
  - [x] First start, no location, no internet, loading, the list beside the chart, search, map and settings on a phone on its side, 2026-12-27: they use the pages of the large window. Reviewed from two sides, 16 of 17 findings repaired: a new name, an order being changed, a search, a moved map and its pin all survive turning. The 17th, how far a long list was scrolled, is left on purpose
  - [ ] Seen on a simulator only at 874 x 402 points; the smaller phones as pictures the Mac app draws, the largest by tests alone
  - [x] The closed iPhone Duo on 2026-12-27: sky, rain and snow run on under the column of the camera, pages, sheets and buttons keep to the page, the turns land without a jump, also right to left. Reviewed by a second pair of eyes; the other phones draw the same pixels as before
  - [x] The upright chart on the closed Duo keeps clear of the column as well, 2026-12-28: words, buttons and frog stand beside it, the hours go on under it, and the signs of the weather vanish as a whole before they reach the clock. Also right to left
- [x] The old screens, colours and texts deleted, 2026-12-27
  - [ ] What went with the old design, for the owner to know: single hours after the first 72 (later days have morning, day and evening), the wind of every hour at a glance (the chart tells it for the chosen hour), and small chances of rain without an amount (VoiceOver still says them)
  - [x] The reason of a weather error is written into the log of the system (category "weather"), never with a place
- [x] A tap on a widget or an alert opens its place; app and widgets share places, units and the newest forecast, behind one switch, proven in the simulator (2026-12-27, each part reviewed by a second pair of eyes and repaired)
  - [ ] Not tried: iPad with several windows, a tap on an alert on a signed Mac, taps on a small, large or sleeping widget
  - [x] The switches `SHARED_GROUP` and `WIDGETS_EMBEDDED` in `project.yml` are on for every build for iPhone and iPad. The owner said yes on 2026-12-27; the app group and the App ID of the widgets are registered, and app and widgets are signed with the group and with WeatherKit
  - [ ] The signed Mac app carries no widgets yet: it needs a profile of its own, for which the owner has not been asked
  - [x] With more than 16 places the forecast of the open one could be thrown away, and the page said there was no weather. Repaired 2026-12-27: the store keeps 64 places, the place nobody has asked for longest goes first (app and widgets both count), and whoever was answered within the last minute gets that answer even if the disk refused it. A clock that was set back no longer silences a place. Beyond 64 pinned places every start costs one round of calls
  - [x] A quick second tap on "Places" landed on "Use my location" of the page that was just arriving, and the system asked for the location. Repaired 2026-12-28 with one rule for every page and sheet: what comes takes no tap until it stands there. Proven with true double taps, also while the machine is overloaded
- [x] The phone stopped the version of 2026-12-26 on 2026-12-27 at 17:59 (0x8BADF00D, scene-update, in the background): the main thread laid out pages for ten seconds without an end, inside a scroll view, with none of our own functions on the stack. Found the same evening: in `HourScroller` two readings of the scroll position work against each other without an end, after turns of the page in the background and also after a drag in the foreground. The chart lies under every page as soon as the page is on its side, so Today hangs too
  - [x] Repaired at its cause, 2026-12-28: one answer to a movement in place of two. Under way the offset says which hour is read, at rest the hour says where the hours belong. In 240 drags and 36 rows of turns on the simulator nothing hung, where the old one hung in 6 of 10 drags; a test keeps it so
  - [x] Attacked from two sides and mended, 2026-12-28: a phone turned with a finger on the hours stood 62 points beside its hour; a wheel on the Mac that went on after a key was put back at every notch; a scroll lost while the window changes size quickly. Afterwards 120 drags, 30 rows of turns and 48 rows with wheel and trackpad gestures without a wrong hour. The gestures were made by the test, not by a hand
  - [x] While a phone turned, the page of the chart did not hold together for about 0.3 s: the system moved each of its parts by itself. Repaired 2026-12-28: the chart is another page for each way the phone is held, and keeps its hour, also one it is still rolling to
  - [ ] The repaired version on the owner's iPhone, dragged and turned there
  - [ ] Old and harmless: three arrow keys pressed within half a second end an hour or two short
- [x] The chart no longer opens by itself: once the page has said that there is no weather, what comes later is shown on Today. A short gap keeps the chart, and so does another place chosen in the list beside it
- [x] A wide window offers the ways to a place once, on the page or in the list, no longer in both
- [ ] Left as it is: a window that was hidden past the end of its forecast comes back on Today, also when the chart was open
- [x] A place that was removed by mistake comes back, 2026-12-28: "Prague removed · Undo" stands for six seconds at the foot of every list, with VoiceOver until the list is left, and the system's undo does the same. Also for the only place there is, on a phone and in a large window
  - [ ] Not tried: shaking a real iPhone, VoiceOver by ear, a real iPad
- [x] On an iPad a drag from the left edge no longer closes an open map and loses its pin
- [ ] Watch: once, on film, the page of a place stood there with the shadow of the frog but without him, until it was left. That was a trial copy with its own flight on a simulator under heavy load. In the code of the app 59 openings, also under load and with stalls put in, always had him
- [x] Stars in a clear night sky, 2026-12-28 (with the new sky)
- [x] What the last review finds, 2026-12-28. Films at 60 pictures a second, before and after
  - [x] After a refresh the page of a phone glides back to its top in a third of a second. It used to be there from one picture to the next, because a page with a rule for where it may rest is not moved by the system
  - [x] The map on a raised sheet stays whole and still while the sheet goes. For some pictures it had lost its upper part
  - [x] Pulled down, a wide number such as -14 no longer pushes high and low over the edge
  - [x] A town picked on a sheet: behind it the sky of the place before goes at once, and no longer stands under the new name
  - [x] A sample build that is told to run out of weather keeps it to itself. A widget on the Home Screen had stored a good forecast in the folder of both, and an interface test waited in vain
  - [x] The row with the parts of the day stays where it is while the page is pulled. It used to vanish
  - [x] A place chosen in the list of a phone opens with the weather its strip already shows. The page used to come up grey, or in the colours of the place before, until the store had answered. Elsewhere the old words still go before the new ones come
  - [x] When the measured weather takes over from the forecast of the hour, the big number and the words fade over with the sky, in 0.6 seconds. They used to change in one step. The owner chose it
    - [x] The edge, the frog and the rows glide to where the new number needs them, also at the largest text. With Reduce Motion they are there at once and only the words, the number and the sky fade
    - [x] Snow on the edge goes with it, rain that ends no longer slips behind the clouds, and nothing of a place that is left in the middle of it stays under the next name
    - [ ] Left: the hours under "Now" and the days still change in one step. So does everything when a measurement runs out and the forecast of the hour stands in
  - [x] On an iPad and a Mac the clouds of the last place no longer flash up over the next one. They came back for a moment when its weather took about a second to load
    - [ ] Left: the drawing of the new sky holds the app up for about 0.3 seconds on an iPad in the simulator, and the background then goes over in one picture instead of fading. It did before as well. Not measured on a real iPad
  - [ ] Left, only in builds for developers: started with `-place here` and without a position, the first tap in the list opens another place. The argument is cleared one update before the window's own memory has the new place. Without that argument it cannot happen
  - [ ] Left: on an iPad the rows run through the row at the foot while the page is pulled; with Reduce Motion a link that is opened over the list shows a plain sky for a third of a second
- [x] A careful check of every page, every movement and every tap, 2026-12-28, as the owner asked: phone, iPad, windows of every width, closed Duo, widgets, light and dark, English and Czech, largest text. About forty finds, each repaired and seen again in the running app
  - [x] Movements: no dark band and no see-through strip while a page closes, words of a sheet and of a row stay in one piece, settings stand there at once when the phone is turned back, weather that arrives late does not flash, a page or a frog never fades through another one
  - [x] Taps and keys: a sideways stroke on a place or a day no longer presses it, Escape and Command-comma do what they should on an iPad, what is open or half written stays when the window changes, names of places are not "corrected" by the keyboard
  - [x] Looks: buttons keep clear of the window buttons of an iPad, a chosen place keeps its own sky until its page has it, a line under the day in place of a ring that cut its words, a place half under another keeps its name
  - [x] A widget whose place was removed says so and asks for another one; before it went on with a forecast that ran out
  - [x] A warning opened from an alert stands under its title, also over a page that was scrolled
  - [ ] Not reached by it: raised contrast and less transparency in the running app, a refresh without a network, a real iPad, glass over every sky
- [x] An icon, my pick
- [x] The Mac window tried by hand on 2026-12-27, in the background and with sample weather: list, search, Escape, chart with the arrow keys, settings, menus, live map with a pin and its name. A covered window asks for no weather, and the system stops drawing its map; both come back when it is seen
- [x] From that try: "WeatherFrog Help" leads to the system's "Help isn't available" (put licence and credits there instead); the View menu has no "Show Chart"
- [ ] Not tried on the Mac: a click on an hour of the chart (a click from the background did nothing), scrolling with a real trackpad, waking from sleep
- [x] The numbers and the failures checked with care, 2026-12-28: the same number everywhere, time zones, clock changes, no network, forecasts and warnings that run out, long walks. What was found was doubted by a second pair of eyes, then repaired
  - [x] Hours in India and Nepal carry their minutes (17:30, not 17); "Now" and the sun stand beside each other on the wide page; the high and the low of today hold what is measured; "by midnight" is the hour of midnight; rain too little to be shown is neither spoken nor in a widget
  - [x] The page of the warnings stays open and Today keeps their room while new ones are asked for; an alert that waits for a removed place is taken back; without a network the list tries again after a minute; two warnings alike in every word are shown once
  - [ ] Left: beside a large page the list shows the forecast of the hour, the page what is measured, so the two can differ by a degree or two. The list does not ask for the measured weather of every place on purpose
  - [x] The audits of accessibility once more with everything together (2026-12-28, in all 88 interface tests)
- [x] One review of everything together, all tests, a new version on the owner's iPhone (2026-12-28)
  - [x] 5,695 app tests, 507 of the package and all 88 interface tests. One of the 88, the audit of the settings in the largest text, ran into the time limit of Apple's checker in the full run (no complaint about the page) and passed five times of five on its own
  - [x] Release builds for iPhone, iPad and Mac without warnings; the version with real weather is on the owner's iPhone, and its widget has fetched a forecast by itself
  - [ ] Only the owner's iPhone can tell: how the widget looks after a whole night with the app closed, sounds and VoiceOver by ear

The owner's notes of 2026-12-27, first in line:
- [x] Sun graph on the page of Today: a sun of our own in place of the system's symbol, and a richer drawing (2026-12-27)
  - [x] The first sun of ours, a disc with painted rays, was turned down on 2026-12-27. Three new ones without any rays: pure light, golden glass, and a glowing globe in the spirit of 2014
  - [x] The owner chose the globe on 2026-12-27. It stands in the new graph and was looked at in the app at sunrise, noon and evening, on a cloudy and a winter day and in dark mode, also enlarged. It lands together with the graph
  - Three graphs were built and shown to the owner: the real sky under the line, a track of dots, a golden ribbon. My pick is the sky, finished 2026-12-27: the colours of the sky by the height of the sun, night with stars under the ground, the past quieter. Looked at in all moments, light and dark, Czech, right to left, 320 to 440 pt, largest text, more contrast, iPad and Mac. A second pair of eyes found "Now" printed over the times on short days, repaired. 4,197 app tests pass
- [x] Hour chart, first hour: no bare paper under the frog (2026-12-28)
  - Three starts were built and shown: the frog on the readout, highest and lowest under him, the frog riding along the line. My pick is the frog on the readout, shown to the owner on 2026-12-27
- [x] Hour chart: day and night run up to the upper edge of the screen
- [x] Hour chart, last hour: no end of the drawing to be seen, also when it is pulled
- [x] Hour chart: a better line than a flat stripe of one colour, without kinks, and a better line of the reading
  - Three lines were built and shown: a lit cord, light behind the hill, a ribbon that shows time. My pick is the light behind the hill, with more body by day
  - Tried on the simulator on 2026-12-28 by day, in the rain and at night, light and dark: opened, dragged to both ends, back to now, closed twice. The clock of the phone keeps the colour of each page. The reading says the hour and not "Now" when nothing was measured
- [x] The bar at the foot in real Liquid Glass (added later the same day, finished 2026-12-27). It was glass already, but tinted white and over an opaque fade of paper, so it looked like a flat pill: now the page goes on under it
  - Three bars were built and shown: Places and Chart with words and the search on its own, one clear drop, three drops. The owner chose the first on 2026-12-27 ("this one i love it"), and called the finished one good
  - [x] Looked at on 375 to 440 pt and on the iPhone Duo closed and open, light and dark, Czech, right to left, largest text, more contrast. Lowest contrast on real glass 5.0 for signs and 8.1 for words. It costs what the old one cost
  - [ ] Not looked at: real glass, hover and the keyboard's focus in a narrow Mac or iPad window
- [x] The sky itself (added in the evening): "i just basic radiant and the snow rain etc could look better". A cloudy night looks like a clear one, partly cloudy has no cloud, drizzle and thunderstorm are the same lines
  - [x] The sky is told more: how much is covered, what falls and how strongly, fog, lightning, the wind, the height and the side of the sun. The word beside it always wins over a number that contradicts it (2026-12-28)
  - [x] Three looks in the real app to choose from: a real sky, one formed like the frog, one of pure light. The owner chose the real sky on 2026-12-27 ("A is my clear winner")
  - [x] "polish it this scene could look a bit better", said of partly cloudy: a cloud that holds up close, a sun that belongs to the scene, depth, never an empty moment, a day and not a night in dark mode
  - [x] The other weathers of it finished as well: drizzle and rain told apart, drops that read as water, readable at every moment, cost measured
  - [x] The chosen one everywhere, 2026-12-28: phone, wide window, page turns, list, widgets, map, settings and the hours of the chart, from one description of the weather. The clouds are painted beforehand by a tool of our own (`Tools/sky/air`) and moved by the system, so the app sleeps meanwhile
  - [x] Reviewed by two pairs of fresh eyes on the joined code, and mended, 2026-12-28: page, list, chart and widgets agree on how much is covered for the same word, no day sky with clouds of the night around sunrise, no orange spot in the fog of a night, fog in the chart begins grey, no line under the clouds of a wide chart
  - [x] Opening the chart kept all the cores busy for two seconds, because each step of its way up painted its clouds anew. Now they are painted once, away from the main thread, and in a window under a hand only when it comes to rest: a seventh of the work
  - [x] "mabey a little bit blured could be better", 2026-12-28: a sharp sky and three blurred ones were shown in six weathers, and the owner chose "B, Dreamy". Clouds and sun are soft now, everywhere: phone, iPad, Mac, list, widgets and the hours of the chart. Rain, snow, stars, lightning, number, words and frog are as sharp as before
    - [x] The softness is painted into the stored clouds (`blur` in `Tools/sky/air`), so nothing is blurred while the app runs and the pictures are no larger. Beside the picture the owner chose, the finished sky differs by less than one step of 255 on average, light and dark. The words have the same contrast as in that picture, never less than before
    - [x] A test fails when a cloud is sharp, cut off, has a seam, or when the app and the widgets have different ones. Tried with sharp clouds put back
    - [x] All app tests and 87 of the 88 interface tests pass. The 88th is again the audit of the settings in the largest text: Apple's checker gave up after 15 seconds in the full run, as it did before the soft clouds, without a complaint about the page. On its own it passed four times of four, and the checker took 3 to 4 seconds
    - [ ] The chart was not in the pictures the owner chose from; it is soft as well, because "everywhere" was the word. Not seen: the widgets themselves on a Home Screen (the page of samples in the app draws them with the app's larger clouds)
  - [ ] Left: a cloudy sky costs two to four times as much as a clear one, for its clouds drift one by one. For the owner to know

Only the owner can do these, and none of them holds up the list above:
- [x] The App ID and the App Group of the widgets in the developer account (2026-12-27)
- [x] The widget's own weather on the real iPhone (2026-12-28). After a night the widget had none: each request of its own was refused, because WeatherKit was ticked for its App ID only under "Capabilities", which automatic signing does, and not under "App Services". With the owner's yes that is ticked too, and within a minute the widget fetched a forecast by itself, after five refusals in a row
- [ ] A whole night on the owner's iPhone with the app left closed
- Whether the hourly check and a shared forecast fit WeatherKit's terms (attachment 8, 1.6)
- Alerts on an iPhone that is left alone for some days
- Somebody whose first language is Czech reads the app; the owner reads the user licence
- The sounds by ear, VoiceOver by ear

Set aside, because the look the owner chose has the frog on the edge everywhere: the ladder, the frogs with the stopwatch, in the deck chair, on the branch and lying down.

## Phase 3: background weather alerts

How 2014 did it (`AppDelegate.m`, `WeatherSymbol.m` at `d3ee6e0^`): background fetch at most hourly plus significant location changes, forecast for the current location, only the next forecast step checked, one of five levels, no repeat until the symbol changes, local notification with time and weather name.

Limits checked on 2026-12-24:
- WeatherKit: Attachment 8 does not mention background checks, but clause 1.6 names "pre-fetched" data next to stored data. Reading a background check for alerts as allowed is our interpretation. An hourly check is about 720 calls per user a month, assuming each check counts as one, so 500,000 cover about 700 users before widgets and app openings.
- iOS: a background refresh has no guaranteed time, gets up to 30 seconds, and may not run at all, for example after a force quit.
- Location: only the "Always" permission lets iOS relaunch a closed app after a move of roughly 500 m.
- Mac: `BGTaskScheduler` is not available natively. `NSBackgroundActivityScheduler` is, but Apple does not say it relaunches a quit app, so plan on the app staying open, for example in the menu bar.

- [x] Background refresh on iPhone and iPad, `NSBackgroundActivityScheduler` on Mac
- [x] Forecast for the place where the person was last found, or else the first place of the list, straight from WeatherKit
- [x] Alert rules as pure, tested code: four levels, 12 hours ahead, one alert per spell, silent until something worse comes
- [x] The croak is a short audio file in the app bundle, for the notifications too. Several at the same moment croak once
- [x] Local notification with the frog's croak as its sound, mutable (was built with the alerts, 2026-12-26)
- [x] Safety net: whenever a forecast arrives, the coming alerts are scheduled from it and replaced when a newer one arrives. No alert outlives its forecast, which is valid for about an hour, so in the background most depends on the hourly check. `AlertPlan.mayOutliveForecast` is the one switch if clause 1.6 allows more
- [x] Official warnings where Apple has them: text unaltered, agency named, link included
- [x] Notifications are asked for only when the person turns alerts on. The app never asks for location in the background
- [x] The switch for alerts and their sound in the settings (phase 2b, step 8), 2026-12-26
- [ ] Verify: rules tested on hand-written forecasts, then a real iPhone left alone for several days

## Phase 4: the frog

- [x] Start from `design/frog-animation-prototype` (layers, timing, sounds)
- [x] The white highlight on the branch frog's hand: that frog is no longer shown anywhere in the new look. The frog on the edge had a pale rest of his old white background beside both cheeks, seen on a dark sky; taken out of all nine pictures, nothing else in them changed (2026-12-27)
- Set aside: Use the original separate layers in `design/originals` for the branch frog (three heads, one log) in place of my cut-outs
- [x] Waiting frog drums its fingers and blinks (asked for by the user, 2026-12-24): in the app on the first start and while loading
- Set aside: The same for the lying waiting frog, for wide windows
- Set aside: Cut out the deck-chair frog for hot, dry days (my suggestion, not decided)
- Set aside: Layers cut from the original images: branch frog (lids, gaze, breathing), crouching frog (lids, throat), stopwatch frog (both hands, foot)
- [x] The frog on the edge blinks, breathes and lifts a finger, in five moods: awake, rain, heat, night and frost, asleep. Still when Reduce Motion is on
- [x] Put him on the Today page and into the chart in place of the still `EdgeFrog`, with the mood that follows from the weather. Done 2026-12-26: he goes on blinking while the page is scrolled, and a tap makes him blink and croak. Pulling the page down to refresh plays the drip
- [x] Paused when off screen or in the background
- [x] Larger artwork (2026-12-29): the 848 pixels counted on 2026-12-27 held only 424 of real detail. The frog on the edge and the icon's frog are now enlarged sharp from the drawings (`design/rim/enlarge.py`, `icon.py`), the edge frog at 3x too. The owner approved the sharper frog and icon on 2026-12-30. The waiting frog, seen only in the hidden gallery, is as before
- [x] Tiny sounds, with their switch in the settings (phase 2b, step 8, 2026-12-26). Not heard on a real device yet. Only after a tap, quiet, in step with the animation. Ambient audio session, so the silent switch mutes them and music keeps playing. Never from widgets
- Set aside: Ladder score with a visible explanation of why the frog sits where it does
- [x] Layered app icon in Icon Composer, light, dark, tinted and clear: the frog's face before the sun, from the original painting (2026-12-27). It is my pick out of three. The owner has not chosen yet; the other two are kept, and a change is one folder
- Set aside: Stopwatch frog for loading, sleeping frog for old data
- [ ] Verify: every mood beside the original art, sounds listened to on a real iPhone and Mac

## Phase 5: widgets

- [x] Small, medium and large, Lock Screen, Mac desktop. Chosen by the owner on 2026-12-25: as drawn, the frog may touch the number a little, on the Lock Screen only the wide widget. Built 2026-12-26 as an extension with a choice of place, all sizes on a hidden page, `-showWidgetGallery YES`. 398 package tests and 150 app tests pass. Looked at there in every mood, light and dark, English and Czech, tinted, clear, StandBy, large text, the sizes of small phones, iPad mini and Mac
- [x] On the Home Screen of the iPhone simulator, 2026-12-26: placed from the app's icon, medium and large, another town chosen in its settings, in the system's own default, dark, clear and tinted styles. The next reload is asked for ten minutes before the hours expire
- [x] On the Lock Screen of the simulator, 2026-12-26: the system keeps a margin of 7 points at every side whatever the widget says, which had left the temperature 5 points high. Under a height of 71 points there is now a second arrangement with a number of 20 points or more. Tests cover the sizes with the margin taken off
- [x] Official warnings on the Lock Screen: long ones went under 11 points (8 for a title of 100 letters), because nothing of a warning may be left out. Now a warning is quoted whole at 11 points or more, or not at all: then the widget says in our own words that there is an official warning, whose it is and where, and a tap leads to its full text. The same rule holds for the small, medium and large widget. VoiceOver reads the whole title
  - [ ] At the narrowest Lock Screens (137 to 144 pt) no warning of the Czech institute is ever quoted, however short: title, severity and the long name of the agency do not fit together
- [x] On the owner's iPhone since 2026-12-27, version c8d8ff6 with real weather: the app starts, the widgets' own process runs, places and forecast lie in the shared folder
- [ ] A widget placed there and looked at by the owner; StandBy; the Mac's desktop
- [x] A tap opens the place, or its warnings (2026-12-27). From a cold start, from the background, while the weather loads, offline and with any page open. An address from another app can only choose among the places of the list
- [x] Reload the widgets when the app has a new forecast, another place or other units (2026-12-27), and never without news
- [ ] The link to the other data sources: a widget has no room for it, so a tap leads to a page that has it (built 2026-12-27). Check against Apple's rules before the release
- [x] In sample builds only: a long agency's name came close to the word "Sample" on the Lock Screen. The letters are measured now, 2026-12-26
- [x] App and widgets share one unexpired forecast through an app group (2026-12-27, one switch `sharesForecasts` in `SharedFolder`). A widget asks WeatherKit itself when that copy has expired or is about to: Apple's data lasts up to an hour, and without asking a little early the frog would sleep at the end of every hour. One switch, because clause 1.6 names pre-fetched data
- [ ] Apple Weather credit inside widgets. Found 2026-12-25: no text of Apple's names widgets or exempts them, and the general rule covers any display of the weather, so every widget carries the mark. The round and the one-line Lock Screen widgets have no room for it: left out for now
- [x] Sleeping frog when the forecast has expired
- [x] The night (owner's decision, 2026-12-28): iOS hardly reloads a widget while the phone sleeps, so the frog slept every morning. The widget now goes on with the hours and days of its last forecast, for at most 12 hours after they were fetched, says when they were made, and shows the current weather as soon as it comes. Never carried on: measured weather and official warnings. Apple's texts neither allow nor forbid it: clause 1.6 allows storing "on a temporary and limited basis" without a number, and Apple's advice for widgets is to give the later hours of a forecast for a reload that comes late. One constant switches it off. For the release somebody at IC Servis should know of it
- [x] After failed requests a widget asks again within an hour, not four (2026-12-28)
- [x] The memory of a widget (2026-12-28). iOS stops one that takes more than 30 MB, and the sky of a large one took 40 while it was painted. Large canvases of the widget now lie in a file without a name, which does not count, and a sky is painted a few rows at a time. Highest in the simulator, through twelve kinds of weather and several reloads: 25 MB, also with three widgets at once. On the owner's iPhone the small one had 9 MB to spare, before 5
  - [ ] Not tried: a real large or medium widget on a real iPhone. Only its skies were painted there, off the screen
  - [x] iOS's own memory reports on the owner's iPhone (2026-12-29 and 30, version before the sharper frog): the widgets took 27.0 MB at most and were never stopped. So the widgets carry the sharper frog in the smaller size only, `Widgets/WidgetFrog.xcassets`, and take no more for him than before
- [x] Frog as still poses: Apple caps widget animation at 2 seconds and ties it to content changes, so no continuous blinking
- [ ] Verify: on device, including tinted and clear styles

## Phase 6: optional extras

- [ ] Mac menu bar frog, Siri and Shortcuts, share card
- [ ] iCloud sync of places

## Phase 7: weather on the road

The owner's idea (2026-12-29), to be built before anything goes to Apple: enter a destination and see the weather along the way, at each place for the time one gets there.

Rules found (2026-12-29, Apple's licence agreement and the SDK of iOS 27.3):
- A road, its length and its times may only be shown together with the Apple map they belong to (Attachment 6, 2.4). So the map stays on screen all the time, also while a list scrolls, with the mark and the link of Apple Maps uncovered. No road in a widget or an alert
- Roads are kept only for a short time and then deleted (2.5): nothing of a road goes into the list of places or into the shared folder
- Two notices in the licence, one for roads and one for weather, because it is unclear whether a planner counts as real-time guidance. Never described as something for safety or emergencies, in the app and in the store
- Every place asked for is one call of the 500,000 a month, so a journey has at most about a dozen
- MapKit gives one time for the whole road and none for its parts

Measured on this Mac:
- Three drives of about 2, 5 and 10 hours were answered in 1 to 4 seconds. Their lengths and times are Apple's and are not kept here
- Another time of leaving changed the answer by a few minutes at most
- The time at a place reckoned from its share of the road was off by 1 to 17 minutes. Good enough for a forecast by the hour: times are shown rounded to 5 minutes and called estimates, or put right with a few more questions
- The names come from the app's own list of towns: the largest town near the road, evenly spaced. It found sensible ones on both drives tried

Steps:
- [x] Three drawings on the phone, light and dark, tried with a drive of 2, 5 and 10 hours (2026-12-29): A the road as a line under the sky, B a sky for every stop, C a large map with signs
- [x] The owner chose (2026-12-29): C, and the sheet pulled up unfolds the line of A, while the map keeps its weather signs. Drawn as one page: one enters the destination on the same sheet, the sheet reads one stop, a finger on the line goes from stop to stop, and the dot on the map with it. Drives of 5 and 10 hours, light and dark
- [x] The owner said "build it as drawn" (2026-12-29), the iPhone first, then iPad and Mac. The page is described in `road-page.md`. Way in: the button "On the road" beside "Choose on a map" on Places; the bar stays as it is. One leaves at any time the forecast covers
- [x] Core, described in `road.md`: stops along a road with names, times and weather, tested without a network. The number is always that of a stop, never a blend between two (across a mountain it would be wrong, and Apple asks for a notice where its data were changed). Night, midnight and another time zone on the way
- [x] Asking: three at a time, each until it expires. One failure does not pause the rest of the app
- [x] Official warnings on the way, word for word with agency and link
- [x] A sentence for the whole drive ("Fog, snow and rain, 08:35 to 11:20."), and a time of leaving that changes everything at once
- [x] No road found, no network, over the sea, longer than the forecast reaches, no permission for the location
- [x] The frog never sits on the road or on the mark of the map
- [x] Tried in the simulator on Apple's real map with sample weather: iPhone upright and on its side, iPad both ways and in a small window, light, dark, English, Czech, the largest text, mirrored, warnings, failures. Every place that VoiceOver gets was asked from inside the app
- [x] Found on the way and mended on "Choose on a map" too: Apple's mark went away while a pin got its name
- [ ] The reason that is shown when the app asks for the location does not name the road, though the place goes to Apple Maps as its start. The owner's words
- [ ] On the road for real: a drive on the owner's iPhone, and VoiceOver by ear

### Review of phase 7, 2026-12-29

- Found by trying it, not by reading: the map sometimes opened over the sea and stayed there, most often with large text. It asked where things were on the screen while the page was still on its way up. Now it goes by the part of the world that the map shows
- After a town was typed, the map could stay zoomed out over Europe with the road as a dot, on an iPad every time. It was judged while it was still on its way. Now it is judged once it no longer moves
- [x] The two buttons on Places are pictures now, "B" of three that the owner saw as pictures from the running app (2026-12-29): a map with a pin, and the line of a drive under its skies. Drawn in the app, not a picture of any map service. The sun is the globe chosen on 2026-12-27, not the one with rays that stood in the draft
- A phone on its side: whatever stands under the list there must leave the second place its number. The pictures are lower there, and the empty strip under the settings is gone. With very large text the location and the two pictures share one row there
- A low window with large words and a sentence about the location: the low sheet scrolls and leaves one place in sight
- The interface tests audit the page like every other one, light, dark and with the largest text, and pull the sheet up
- Seen in the simulator with Apple's real map, and with real roads and sample weather. Real weather on a real road came together in a signed Mac build on 2026-12-29, with the stops and the arrival in their places; drawn into a file, which leaves out Apple's map
- Pictures that the Mac app draws of itself have no live map, so the page on the Mac was judged on a drawn ground
- Not tried by a finger: the large sign on a long press, weather that arrives while the map is held, the taps one feels, less motion while the window turns
- Accepted: on a phone on its side the line of the drive has to be scrolled, with the largest text the pulled-up map has room for one sign only, and two places a few metres apart are told as "The road could not be found."

## Release

Decided by the owner (2026-12-29): an update of the entry from 2012, with new screenshots, after phase 7. Nothing at Apple is changed without their yes.

- [x] Everything on GitHub (branch `rebirth`), and a signed Release build in Applications on the owner's Mac
- [x] App ID: the entry of 2012 keeps its own, Apple allows no other. So the app takes it: `com.ic-servis.WeatherFrog`, widgets `com.ic-servis.WeatherFrog.Widgets` (decided by the owner, 2026-12-29). The app group keeps its name with "Pro", so that places on a phone stay
- [x] At Apple, with the owner's yes of 2026-12-29: WeatherKit (Capabilities and App Services) and the group for `com.ic-servis.WeatherFrog`; the App ID of the widgets with the same; development profiles for iPhone (app and widgets) and Mac (app). Signed builds for both carry them. Apple answers the new ID with real weather, seen the same evening on the phone (twice, each time right after a start) and on the Mac
- [x] On the owner's iPhone beside the version with "Pro" and on their Mac in its place (2026-12-29). The places of the phone are there
- [ ] By the owner on the iPhone: look at the places, put up a widget, switch the alerts on, and only then delete the old one. The shared folder goes with the last app of the group
- [ ] On the owner's Mac the places have to be added again: they lie in the folder of the version with "Pro"
- [x] Version 3.0, build 1. It is at Apple since 2026-12-30, so every further upload needs a higher build number
- [x] Signing for the App Store, iPhone and iPad (2026-12-30, on the owner's yes): Xcode used the distribution certificate the team already has and made two store profiles, for the app and for the widgets. No new certificate
- [ ] For the Mac in the App Store: profiles for the app and for its widgets
- [x] Key for the export rules (`ITSAppUsesNonExemptEncryption` is false: only the encryption of the system)
- [x] Words of the privacy policy and the support page, English and Czech, in `Store/Texts`
- [x] Facts for their blanks given by the owner, 2026-12-29. iCloud Mail, GitHub Pages and 12 months stand in the privacy policy, checked against what Apple and GitHub say themselves
- [x] Address, e-mail and date put into the website on the day it went online (2026-12-30)
- [x] The phone put into Apple's form for the review and into the licence for the store (2026-12-30). In this repository it stays a blank; it lies in `Store/Texts/facts.local.md`, not in git
- [x] The address of the website: `weatherfrog.sebthe.dev` (chosen by the owner, 2026-12-29)
- [x] The website built and brought in, folder `Website` (2026-12-30)
- [x] The 72-hour chart and "On the road" of the website painted by the app's own code, brought in on the owner's yes (2026-12-30). Reviewed by four helpers and checked by four more: 13 points mended, each shown gone in the browser, among them that a finger scrolling over the slider of the leaving time or over the wide chart changed them. Left as they are: the thumb of the slider over the 5 and the 21 (so in the app), two pictures of the road's ground that lie unused beside privacy and support, unread numbers in `road.json`
- [x] The sentence for the whole road names up to two kinds of weather in each of two parts, chosen by the owner ("Name both", 2026-12-30). Before, "Fog, 08:30 to 09:15, and snow, 10:10 to 12:55." stood over a road where it rains until 11:20; now it is "and rain and snow". Checked over all 19,544 roads of two to five stops that have a sentence. The road of the website painted again: the pictures are the same, three sentences in each language changed, and English keeps room for two lines at every width
- [x] Privacy and support at double text size (2026-12-30): the languages at the top and long words in the title stood outside of a phone's screen. Now nothing does, from 320 px on, in both languages, and at the usual size nothing moved
- [x] The home page with the browser's text at double size (2026-12-30): from 320 px on nothing stands outside of the screen, is cut or lies on something else, in both languages, at 20, 24, 28 and 32 px. Under 20rem, which no phone reaches at the usual size, the pages of "One number" stand below each other, the chooser of the sky two by two, and the list of "No account" in one column. The frogs on privacy, support and the page for wrong addresses fit too. At the usual size nothing moved
- [x] The round pause button lay on the corner of the iPhone in "One number" and in "Also in the app". Since the website went online it stands beside the name of the page under 64rem, and the night iPhone has more room below (2026-12-30). There the box of the words lay over it, so under 64rem neither a mouse nor, in Chrome, a finger could press it: mended after the merge, tapped at 320, 390, 768 and 1280 px in Chromium and WebKit. On the live site since the same evening
- [x] The iPhone in "One number" fits its stage in both directions (2026-12-30): at least 200 px wide and whole in every window from 280 x 600 to 1920 x 1080, in both languages, with and without motion, in Chromium and WebKit. Before, it was narrower in low windows (375 x 553, an iPhone SE in Safari: 149 px), and an upright iPad Pro (1024 x 1366) cut 170 px off it. Read again at Apple the same evening: its 200 px mean the height, so only the cut ones broke its rule; the width is our own wish. In windows lower than 37rem the pages stand in a row, as the words did not fit there
  - [x] Looked at by four reviewers, each checked by a second one, the same evening. Put right: a thin line of the picture beside the playing film, a last line of words cut in windows just over 592 px high, a name that hopped 13 px between 768 and 1023 px, an iPhone of 192 px at 320 x 900, "-4 stupňů", one-letter words at the ends of Czech lines, iCloud missing among Apple's names. In Safari itself (iPhone 17 and iPhone SE in the simulator): the pages rise over each other, the phone can be turned, and the layout does not change when Safari's bars fold away
- [x] In "One number" the pause button stands above the three pages where they are in a row (2026-12-30)
- [x] One first year for the copyright line: 2012, the year of the first app in the store, in the app, `LICENSE` and the website (chosen by the owner, 2026-12-30)
- [x] The website online at that address (2026-12-30, on the owner's yes): home, privacy and support in both languages, so the links of the app open
- [ ] Apple's pictures of the iPhone and iPad on the home page: Apple's marketing guidelines (read 2026-12-30) allow them for apps that can be downloaded, whole and unchanged, at least 200 pixels high. So the home page shows them from the release on. Until then the same recordings run on plain screens with round corners (chosen by the owner, 2026-12-30). The bare frames are not in this repository
- [x] Privacy and support made ready to go online first, the home page waits for the release (chosen by the owner, 2026-12-30; later that day they chose the home page too, so the forward from `/` and the site without a home page are gone again)
  - [x] One switch, `IS_IN_STORE` in `Website/src/lib/site.ts`: off, a build has no home page, and `/` leads to support. While working on the site the home page stays
  - [x] A build holds only the files its pages ask for, so none of the pictures of devices goes along
  - [x] `npm run ready` fails if one of them is there, or if a link leads nowhere
  - [x] With the switch on, the build is the same as before, file by file, but for the button of the store, the script that knows about the switch, the line about the company in the footer, the style of its yellow gap, and two small mends (print, long addresses)
  - [x] Looked at in both languages, light and dark, on a phone and on a wide screen
- [x] The company's line in the footer of the website, as in the commercial register (2026-12-30). Czech law asks for it on a company's website (Civil Code § 435, Business Corporations Act § 7 (3))
- [x] One spelling of the company's name (owner's decision, 2026-12-30: as in the register): `IC SERVIS s.r.o.` now also in the app's About page, its licence in both languages, the copyright line, `LICENSE`, `project.yml` and the licence for the store. Older entries of this plan keep the spelling of their day
- [x] Where the website lives on GitHub: in the owner's own account, decided on 2026-12-30. A public repository `weatherfrog.sebthe.dev` for the finished pages only, named like those of their other sites; the source stays here. `npm run online` fills it, tried with a stand-in on this Mac: it stops while something is open or not committed, sends exactly `dist/`, and takes out what is old. `sebthe.dev` is a verified domain of that account and the DNS entry is made (2026-12-30), so nobody else can take the address
- [x] Online since 2026-12-30: repository `Rektoooooo/weatherfrog.sebthe.dev`, switched on in Pages, with https. How to send a change stands in `Website/README.md`; each one waits for the owner's yes
- [x] The changes for very large text and the pause button are on the live site (2026-12-30, on the owner's yes), looked up there
- [x] Links to both pages in the app: About and the Help menu of the Mac, in the language of the app. Apple asks for the policy inside the app
- [x] Licence page in the app with both notices
- [x] Licence agreement for the store: `Store/Texts/eula.en.md` with its blanks filled in is at Apple in place of the standard one, for all 175 countries of the form (2026-12-30, on the owner's yes). Read back from a page loaded anew: the same text by checksum. Not read by a lawyer
- [x] Name, subtitle, description, keywords, what is new, notes for the review, in `Store/Texts`. Czech still to be read by a person
- [x] Screenshots: iPhone, iPad and Mac, English and Czech, 48 pictures approved by the owner on 2026-12-29 (folder `Store/Pictures`, not in git). The tools that make them are in `Tools/store`
- [x] The sharper frog and icon are in `rebirth` and on the owner's iPhone and Mac (2026-12-30), who looked at both and found them good. One cream speck of the log beside each hand, which the new cut had taken in, left out again. App tests 6192 + 67 passed. Looked at: the Mac app and an iPhone simulator by day, at night, in rain and frost
- [x] Store pictures with the sharper frog taken again for iPhone and iPad (2026-12-30, "New ones first"): the same 19 pages in both languages, 38 files in the same sizes, each looked at beside the old one. The night page and one widget show Athens, because Oslo had a warning that evening. They lie in `Store/Pictures/Final`, not in git, the set of 2026-12-29 in `Store/Pictures/Old-2026-12-29`
- [x] The new pictures are in the draft in place of the old ones (2026-12-30, on the owner's yes: "Build 2 + pictures"). All 38 read back: the same files by checksum, in the same order
- [x] The website with the sharper frog, its icons and the pictures of shared links (2026-12-30): from the app's `@3x` pictures, 1272 px wide in place of 848. Where the moving finger is cut out, the steeper outline showed a nick of one pixel; both parts overlap there now, and `art.py` reports such holes. The recordings of the app stay: at their size the two frogs differ by 1.5 of 255
- [ ] iPhone Duo is asked for from April 2027
- [x] Apple's own store badge, English and Czech, for the day `IS_IN_STORE` is turned on (2026-12-30, on the owner's yes "Get the badges"): Apple's files unchanged, at the top of the home page, 52 px high, without motion. The button at the end says "Get the app", because Apple wants one badge on a page. Not online
  - [x] Found on the way: on a phone the unseen box of the large number lay over 43% of the button, which would not have reacted to a tap there. It lets taps through now. Every link and button of the home page can be pressed in five sizes of window
  - [x] Found by the review: on a computer the headline, the button and the frog jumped when the weather changed (Czech by 40 px up and down, the frog by 50 px sideways in both languages). The number now has one width in every weather. The picture of a shared link is taken without the badge, and the Czech one again without a lone "a" at the end of a line
- [x] The website with the sharper frog and the still first screen is online (2026-12-30, on the owner's yes "Publish the fixes"): pages of `5896a38`, switch off, so without Apple's devices and badge. Nine files compared with the build, the same; links, buttons and films tried on the live address
- [x] Apple's names on the website by its rules (2026-12-30): "on the App Store", iPadOS among the trademarks, App Store a service mark
- [x] Answers on age, privacy and content rights entered as the owner gave them (2026-12-30), the same as in `Store/Texts/answers.md`: rating 4+, no data collected, content of others with the rights. Read back from pages loaded anew
- [x] The privacy answer published on Apple's privacy page (2026-12-30, on the owner's yes)
- [x] The last place found is forgotten once the app may not use the location any more
- [ ] iOS 18 and macOS 15 tried, or the minimum raised
- [x] A Release archive for iPhone and iPad checked: signature, version, entitlements, privacy manifests, no paths or test switches left in it. Again before the upload, then with the App Store certificate
- [x] The draft in App Store Connect filled in (2026-12-30, on the owner's yes) and read back from a page loaded anew: version 3.0, name, subtitle and all texts in English and Czech, letter for letter those of `Store/Texts`; support and privacy pages of the new site, no marketing address; copyright `2012–2026 IC SERVIS s.r.o.`; no sign-in for the review, notes for it; build 1; 38 pictures (iPhone in two sizes, iPad). Nothing was sent to the review
- [x] The eight pictures of 2012 are out of the English draft (2026-12-30, on the owner's yes). Copies in full size are in `Store/Pictures/Of-2012`, not in git, and Apple keeps them in the Asset Library of the entry
- [x] The contact for the review is the owner, with the phone and address they gave (their choice, entered 2026-12-30)
- [x] Content rights, privacy and the new questions on age (shared location, dating) in App Store Connect (2026-12-30). "Cannot Sell" stands beside the countries because Apple blocks the app since 2021
- [x] Release by hand, so nothing is public before the owner says so, and website and app start together (their choice, entered 2026-12-30)
- [x] Trader status for the EU: declared already (seen 2026-12-30)
- [x] The Mac comes later (owner's choice, 2026-12-30). It is out of the store texts and the notes for the review, in both languages, here and in the draft, read back by checksum. The iPad version is not offered on Macs or on Vision Pro either: nobody has tried it there
- [x] The Mac is out of the website, its support and its privacy page, in both languages, with the pictures that a shared link shows and the data for search engines (2026-12-30, on the owner's yes). Built and looked at on this Mac, on a phone's width and a wide window
- [x] That change on the live site (2026-12-30, on the owner's yes), the pages of `d10cd53`. Checked there: all 74 files equal the build, no page names the Mac, no errors, nothing from another host. The privacy policy changed on the day it carries. A later change of it needs a new `DATE` in `Website/src/lib/facts.ts`
- [x] China mainland left out, the other 174 countries stay (owner's choice, entered 2026-12-30). It can be added later
- [x] Build 3.0 (1) uploaded and ready in TestFlight (2026-12-30). Checked before: signature, rights of the app and the widgets, store profiles without devices, privacy manifests, no test switches and no paths of this Mac
- [x] The owner added as internal tester in TestFlight, on their yes (2026-12-30). App Store Connect says "Invited"
- [x] A second internal tester added, the login chosen by the owner (2026-12-30), also "Invited". Nobody else
- [x] TestFlight is skipped, the copy from this Mac is tried on the iPhone instead (owner's choice, 2026-12-30). The test from TestFlight failed with "The requested app is not available or doesn't exist"
  - The cause, looked into a second time the same evening: a rule of Apple for apps it removed, not a fault of the build or of the phone. Our letter of February 2021 says it, with the way out: TestFlight is unavailable for external and internal testing "until the production version of your app is submitted for review and approved". Two notices to other developers say the first half too: July 2021 (litchie.com/2021/07/idos2-will-be-gone) and late 2023 (developer.apple.com/forums/thread/742467). No help page of Apple says it, and TestFlight takes the build and sends the invitation all the same
  - Apple's own records: the build is valid, open for internal testing, without errors or warnings, just like the build of another app of the account that does install on the same iPhone. The difference that fits is in the entry of the app: `AVAILABLE_FOR_SALE` there, `REMOVED_FROM_SALE` here (of the fields compared; the content rights and the test notes are not filled in here either, which is not ruled out as a cause and shows itself once the content rights are answered). So the account, the agreements and the phone are fine, and the fault many developers report in December 2026 (thread/813703, thread/864584) is not the cause
  - Ways out. Apple's words name only the approval. What developers report: (1) the approval alone was not enough for two of them, the version had to be released; one waited some hours after that (thread/673860), one released it for a few minutes, took it off sale again and TestFlight worked (stackoverflow.com/questions/66172052). One of November 2024 released and still could not install (thread/674932). So the release by hand may leave no time for TestFlight before the app is public. (2) Apple itself: in June 2024 an engineer answered the same case with "we believe that we have resolved the issue", not confirmed by the developer (thread/756432). (3) A second entry with an ID of its own, only for testing: worked for two developers (the same Stack Overflow page; thread/817955). Nobody reports that waiting or a second build helped
  - Not proven: that the copy installed from this Mac plays no part. No report speaks for it; removing it would be a test, but it takes the only working copy and its places
  - [ ] A message to Apple Developer Support (Contact, Distribution, TestFlight, by e-mail): open TestFlight for internal testers now, as in thread/756432, or say what opens it. Written, sent only on the owner's yes. Apple's message of 2021 in App Store Connect still takes a reply too
  - Until then the version put on the phone from this Mac is the way to test
- [x] TestFlight and probably the store name the developer "Code Frog", as given with the first app. Settled on 2026-12-30: the owner says it is a registered trade name of the company, so it stays and no question goes to Apple
- [x] The owner's test of the copy on the iPhone: location refused and allowed, the chart while the phone is turned, a drive from Prague to Brno, the alerts, all widgets, no internet, the links in About, sounds. On 2026-12-30 the owner reported: it all works. The copy was 3.0 (2), the same code as in the draft, signed for development
- [x] Build 2 in the code (2026-12-30), for two points of the check below: the row with one official warning on the page about a drive now names the agency, and the licence in the app has the whole weather notice
- [x] Build 3.0 (2) uploaded and in the draft in place of build 1 (2026-12-30, on the owner's yes)
- [x] Sent to the review: 3.0 (2), on 2026-12-30 at 20:04, on the owner's yes, who knew that iOS 18 and a real iPad were never tried. Read right before: texts, notes and licence equal the repository by checksum, 19 pictures in each language, release by hand. Apple shows "Waiting for Review" and says up to 48 hours
- [ ] Apple's answer. It comes by e-mail to the owner. While it waits or is in review, nothing in the draft is changed
- [ ] After the approval, on the owner's yes, together: "Release This Version" at Apple, `IS_IN_STORE` on and `npm run online`. Before that the open points on the devices on the home page

### Review of build 2 and the pictures, 2026-12-30

- The archive comes from the pushed commit `f57376b`, configuration Release. Compared with build 1: the same 44 files, the same rights, signature and store profiles, no devices in them, no test switches; both languages of the licence have the new sentence.
- Apple has processed the build ("Valid"). The draft read back from a page loaded anew: version 3.0, build 2, release by hand, texts and notes equal to `Store/Texts` by checksum, 38 pictures, nothing left in the sizes of 2012.
- Build 2 also went to the two internal testers in TestFlight, because their group gets every build. TestFlight still cannot install it.
- Nothing sent to review. The build with the store's signature has still not run on a phone; the owner's iPhone has the same code and settings, signed for development.

### Check against Apple's rules, 2026-12-30

Five helpers read the app, the texts and the prepared answers against Apple's pages, four more tried to refute what they found. No certain ground for a rejection in the code.

- Mended: the Mac in the texts, the agency in the row of a single warning, the whole weather notice in the app's licence, the notes for the review (chart, frog and sounds, units, links), small points in the licence for the store and the prepared answers.
- Left as it is: widgets carry Apple's mark but no link to the sources, and a warning there leads to the app first. Apple's words make no exception for widgets, and name none either. The app has both.
- For the owner or a lawyer: the licence for the store against Czech consumer law (sections 7 and 8), a note on settling disputes out of court, and laws on the age of users in Texas and California.
- For the owner's test the iPhone gets the configuration Release, signed for development: the same code and settings as the build for Apple, with another signature.
- Not covered: the build with the store's signature has not run on a phone, and nobody has tried a real iPad, iOS 18 or macOS 15.

### Review of the draft and the upload, 2026-12-30

- Read back from pages loaded anew: texts of both languages by checksum, name and subtitle, both privacy links, version, copyright, build 1, and all 38 pictures by eye, in their order. The status is "Prepare for Submission", and the page of the review lists nothing sent.
- The archive comes from the pushed commit `d0f4417` (texts and code; the commits after it only touch this plan), configuration Release.
- TestFlight does not install it, by Apple's rule for removed apps (see above). Warnings that Apple sends by e-mail after an upload are not seen here.
- The pictures show the frog from before the sharpening. No person has read the Czech yet.

### Review of the preparation, 2026-12-29

- Texts read twice against the code, by a Czech reader and against Apple's rules. 49 points of weight in the first round, some of them named twice, and 9 in the second. No person has read the Czech or the licence yet.
- All app tests pass (6174 side by side, 67 timed ones). The build for the iPhone, the archive and the build for the Mac are signed and say 3.0 (1).
- The refused location was tried in a simulator with the release build: a stored place goes at the next start, and stays when nothing was refused.
- Not tried: the same on a real iPhone, iOS 18 and macOS 15.

## Set aside: MET Norway data core and server

Built and tested on 2026-12-24, replaced the same day by the switch to WeatherKit. Now in `parked/met-norway`, where all its tests still pass. Kept as reference and as the way back.

- [x] Swift package with the MET client: `locationforecast/2.0/complete` and `sunrise/3.0`
- [x] User-Agent from `MET_USER_AGENT` (a generic default until the owner picks a contact), HTTPS to MET, max 4 decimals, `Expires` and `If-Modified-Since`
- [x] Minimum cache: 30 min in the Nordics, 3 h elsewhere, with random jitter
- [x] Models that treat Nordic-only values (rain chance, gusts, thunder, percentiles) as optional
- [x] All 41 symbol codes including MET's two misspelled ones
- [x] Small caching proxy in front of MET: rounds coordinates, stores no locations, shares cached forecasts between users
- [x] Configurable base URL
- [x] Verify: tests against saved Oslo, Prague and polar-night responses, plus one live call

### Design

- `parked/met-norway/Packages/WeatherFrogKit`: Swift package, no dependencies, iOS and macOS. Models, symbol codes, client, disk cache, Swift Testing.
- `parked/met-norway/server`: one small Node program without dependencies, so it moves to a Linux container on Proxmox unchanged. Listens on 127.0.0.1 unless told otherwise.
- `parked/met-norway/Fixtures`: saved MET responses used by both test suites.
- The app talks only to the proxy. The base URL is configuration.

Contract between the two:
- `GET /v1/forecast?lat=50.09&lon=14.42`: MET's `locationforecast/2.0/complete` JSON, unchanged
- `GET /v1/sun?lat=50.09&lon=14.42&date=2026-12-24&offset=%2B01:00`: MET's `sunrise/3.0/sun` JSON, unchanged. The plus sign must be sent as `%2B`: a bare `+` arrives as a space and is answered with 400
- `GET /health`: `{"ok":true}`
- The proxy checks every value and builds the MET address itself. It never forwards the caller's query
- Both sides round to 2 decimals (about 1 km), so nearby users share one cached answer
- Success carries `Expires` and `Last-Modified`; `If-Modified-Since` gives 304. An old answer served because MET failed carries `X-Forecast-Stale: 1`
- Errors are JSON `{"error":"..."}`: 400 bad input, 404 unknown path, 502 MET failed and nothing is cached, 503 with `Retry-After` when throttled or paused after MET refused, 405 for anything but GET and HEAD, 500 for an internal error

## Review

### MET data core, now set aside, 2026-12-24

- Server: 43 offline tests pass (`npm test` in `server/`). Swift package: 43 tests pass (`swift test`), and it builds for the iOS Simulator without warnings.
- Together, with live MET data: Prague, Oslo and polar-night sun times read correctly; two simultaneous requests became one; a repeat used no network; an expired copy was confirmed with a 304; with the server stopped the last forecast came back marked stale, and an empty store gave `offline`.
- Added after review: a 403 from MET pauses all calls for a minute, not only the refused place.
- Not checked: a Linux container, a real iPhone, MET's real 304, 403 and 429 answers (stub only).
- Reviewed choices of the two builds: MET's 203 (deprecated or beta, confirmed in its status code page) is served and logged; a place MET does not cover (422) looks like a failure to the app; old answers are served up to 48 hours after MET last confirmed them; the client falls back to a stored answer on any failure.
- For phase 3: with an expired copy the client asks the server again on every call, so the background check needs its own pause after failures.
- Gusts and rain ranges also exist for Svalbard. Rain chance, thunder and percentiles were in the Oslo answer only.
- Known limits: the server forgets its cache on restart. The app's cache keeps up to 64 recent places and sun times on the device.
