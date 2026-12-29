# Weather on the road: the page

Phase 7 of `todo.md`, on top of the parts in `road.md`. The owner chose the drawing on 2026-12-29 ("Build it as drawn: the page exactly like the four pictures,
iPhone first, then iPad and Mac"). Measures are those of the drawing, on a phone of 402 x 874 points; other sizes follow from them.

## Always
- The Apple map fills the window behind everything and never goes, not while the sheet is pulled up, scrolls or takes the keyboard's room on a trip. Apple's mark and its legal
  link stay uncovered, just over the edge of the sheet at the leading side (Apple's agreement: a road, its length and its times only together with their map).
- The Weather mark and "Other data sources" stand at the foot of the sheet whenever weather shows (`WeatherCreditView`).
- The frog (`LivingFrog`, 236 wide, awake) holds the edge of the sheet at the trailing side, 18 from it. He never covers the road, a sign or Apple's mark.
- Colours: `Palette(.cloud)` in light and dark, the number in `ink` (`TemperatureFigure` with the three figure colours set to `ink`). `WeatherFormat` for every number and unit.
- The road is an 11 pt line, white (black at 0.55 in the dark), and on it 6.5 pt in the colour of its weather: dry 0x35b457, fog 0x8795a1, snow 0x7f5cf0, rain 0x1f8bea; ice and
  storm get their own (ice 0x27b8c9, storm 0xe0a100). It changes halfway between two stops. Without weather yet: `ink2`. Colour never says anything alone: the signs have symbols.
- Nothing of a road is stored: no scene storage, no user defaults, no log.

## 1. Where to
- Sheet edge at 470. Title "Weather on the road" (title2 semibold, 30 under the edge). A `well` with corner 22 and two rows of 52: symbol in blue, "From" / "To" in `ink2` (46 wide), the
  value. From is "My location" at first, To asks "Where are you going?". Under it "Your places" (subheadline semibold, `ink2`) and rows of 46: blue `arrow.turn.up.right`, name. The rows scroll.
- The map shows where one is, with the blue dot, about 60 km across; without a place Europe as in `PinMap`.
- A tap on a row makes it a field (`TownSearch`): the sheet goes up under the clock, the frog with it, and the towns found stand in the place of "Your places", over the keyboard. Return takes the first.
  With From as the field, "My location" stands first in the list. The other end is not offered again.
- A place chosen for To starts the search for the road when From is known. "My location" without a position asks for it then, and only then may the system put its question. Refused or switched
  off: a sentence and "Open Settings" as in `LocationWay`, and From can be a town instead.
- While the road is looked for: the sheet of the map with destination and "Looking for the road…" and a small progress. The cross ends it.
- Failures, each a sentence and one button on the same sheet: no road ("No road leads there."), no network, asked too often ("Too many roads at once. Try again in a minute."), anything else; "Try again", and the fields stay.

## 2. The map
- Head: round close button at the leading side, 16 from the edge, at the safe top (62). In the middle a capsule 226 x 44 (wider for a long name, up to the free room): destination (body semibold), under it
  "About 4 h 55 min, 451 km" (caption, `ink2`). The ground of both is white 0.94, in the dark grey 0.16 at 0.92, as drawn, not glass, so that they can be read on any map. The capsule leads back to "Where to"
  with both ends filled in; the cross there returns to the trip.
- Signs: capsules 34 high with symbol (17 pt), degrees (body semibold) and time (footnote, `ink2`), beside their stop. The rule for their places: the stop that is read first, then both ends, then the others in order; each tries the
  spots of the drawing (beside, a little higher or lower, further out, above, below) and takes the first where it lies on no road, no other sign (3 pt air), not under the head, the sheet, the frog or Apple's mark, and 8 from the sides. No room: no sign, only the dot. The read one has a blue line of 2.5 around it.
  Chosen anew when the map has come to rest, not while it moves. A tap on a sign or a dot reads that stop.
- Dots 14 with a line of 4 in the colour of the weather. The read stop has the blue dot (22, white line 4), which goes along the road to the next one, in about a third of a second.
- The road is fitted between the head and the sheet with room for the signs. The map can be moved and zoomed, not turned or tilted. Pulling the sheet, another road and turning the device fit it anew; another time of leaving does not.
- Sheet, edge at 552: grabber 36 x 5 at 24, 10 under the edge. Number 78 high, 34 under the edge; beside it "09:35, Snow" (title3 semibold), "České Budějovice" (body medium), and one line in `ink2` (subheadline): what falls in the
  hour, in fog how far one sees, else the wind. Under it the sentence of the drive (body medium). Then "Leave", the time with `chevron.up.chevron.down`, "Arrive" and its time; the slider; the credit.
- Its height is that of its content. At least 270 of the map stay over it; what does not fit scrolls on the sheet.

## 3. Pulled up
- Edge at 312. Exactly the same sheet; between the sentence and "Leave" the line of the drive unfolds (250 high, from edge to edge), so everything under it stands still while the upper part goes up. It follows the finger (`pulls` and `PullRoom` of the raised sheets, not another gesture), from anywhere on the sheet that does not slide sideways,
  and goes on to the nearer end when let go. A tap on the grabber does the same. Nothing is written over the line while it is half open: it is cut, not squeezed.
- The line: x from 34 to 34 before the end by share of the road. Skies of the stops side by side (`SmallSkyView`, 196 high, fading into each other over 52), the paper from the line down, the line 6 pt in the colours of the road, dots 13, symbols 30 over
  them, degrees 21 under them, times and names at the foot (66 wide). They thin out by distance: symbols and degrees need 34, times and names 62; read stop first, then the ends. The line covers the range of its temperatures, at least 6 degrees.
- A finger on it, or a tap, goes from stop to stop; the knob (24, blue, white line 4) and the dot on the map go along, and number, time and words change at once. A soft tick for each stop, as elsewhere in the system. Between two stops nothing is read.
- A stop without weather: a hollow dot, no degrees, the line dotted past it.
- The map fits the road into the strip above. Signs get small: symbol 15 and degrees (subheadline semibold), 28 high, no time. Dots 10.

## Leaving
- At first now, rounded up to 5 minutes. The slider covers 16 hours of the day from 5 to 21, in steps of 15 minutes, a number every two hours. A time before 5 or after 21 (many leave at night) shifts those 16 hours, from 0 or up to 24, never while a finger
  slides. What is over today is paler and cannot be chosen.
- A tap on the time opens the system's date and time picker (popover, on a phone a small sheet): from now to the last time at which one still arrives within the hours of the forecast. Zone of the start.
- "Today", "Tomorrow", else the short day. Arriving on another day than leaving names that day. Every time is that of the clock at its place. All of it changes at once and asks nothing.

## What the pictures do not show
- Official warnings on the way: under the sentence one row, "2 official warnings on the way", which opens them word for word with agency, link and the places they are given for. No row without any.
- Weather that is still on its way: signs with only the time, and no sentence yet. Some stops without an answer: "No weather for 2 of 6 places." and "Try again". None at all: the reason, and "Try again".
- Weather that has run out is asked for again while the page is seen, the old signs go when it is over.
- Beyond the hours of the forecast: "The forecast does not reach that far." for those stops.

## Way in and out
- A button "On the road" (`road.lanes`) beside "Choose on a map" on Places, on the phone and in the list of a wide window; in the menu of the Mac and of an iPad's keyboard "Weather on the Road…". The bar at the foot stays as it is.
- `WindowState.isShowingRoad`. One page over everything in the window, whatever its width, so that turning a phone or a resized window keeps the drive. It comes up from below, with less motion it fades. What is under it rests (sky, frog, clock, VoiceOver), as under the chart. A link closes it.
- Escape and the cross close it; from a picker or a list on it first that one.

## Wide windows and a phone on its side
- From 700 wide, or lower than 500: the sheet stands beside the road, at the leading side, 402 wide (a phone on its side 340), 20 from the side, down to the foot, always unfolded, no grabber. The road is fitted into the rest, with the large signs. Its height is that of its content,
  at least 90 under the top for the frog; on a phone on its side it scrolls and the frog is 155 wide.
- An iPad upright and narrow windows from 500 to 700: the sheet of the phone over the whole width, always unfolded when at least 420 of the map stay.
- The cross is at the trailing side there, as on the other pages of a wide window (on a Mac the window's own buttons are at the leading side). The capsule stands in the middle of the free map.
- Arrow keys go from stop to stop, Escape closes.

## For everybody
- VoiceOver: title, then the number with its words as one element, the sentence, "The drive" (adjustable: from stop to stop, says town, time, weather, degrees), "Leave" (adjustable by quarter hours) and the picker, the signs in the order of the road, the credit. The road itself is not spoken. The grabber is a button ("Show the drive" / "Hide the drive").
- Largest text: the sheet scrolls, signs stop growing at xxxLarge, the head at accessibility1. More contrast: lines around signs, head and sheet. Less motion: the dot jumps, the camera and the sheet fade or stand.
- Contrast 4.5 : 1 for words, 3 : 1 for number, signs and dots; targets 44.
- From right to left everything is mirrored but the map; the line begins at the right.

## How it is checked
- Everything is drawn from one plain value, `RoadDrive`. Three made-up drives of 2, 5 and 10 hours (`RoadSamples`, bends by arithmetic) serve tests and pictures.
- Pictures that the Mac app draws of itself have no live map: a drawn ground stands in (`RoadGround`). They prove the sheet, the line and the places of the signs, beside the drawing at the same scale.
- Only a simulator with the real map proves: Apple's mark and legal link uncovered at every rest of the sheet, the road fitted anew when the sheet has gone up, signs on real places, and which finger movement goes to the map, the line, the slider or the sheet. Movements are filmed.
- While the search covers the map, the length and the time of the trip that is still there are not shown.
- The real `MapRoadSource` is tried once in a build with real weather before the page goes to the owner's phone.

## Files
`App/Views/Road/`, one job per file, tests in `AppTests/Road/`. Measures and rules (stage, places of the signs, thinning, slider, pull) are plain values with tests; the views only draw them.
- Map: `RoadMap`, `RoadSigns` (the rule), `RoadSign`, `RoadGround` (a drawn stand-in for pictures without a network, as `MapGround`).
- Sheet: `RoadStage`, `RoadSheet`, `RoadNow`, `RoadBand`, `RoadLeave`, `RoadSlider`.
- Start: `RoadStart`, `RoadFields`, `RoadTrouble`.
- Page: `RoadPage`, `RoadHead`, `RoadWarnings`, and the ways in.
- Launch arguments for pictures: `-showRoad YES`, `-roadFrom <town>`, `-roadTo <town>`, `-roadUp YES`, `-roadRead <n>`, `-roadLeave <ISO>`.
