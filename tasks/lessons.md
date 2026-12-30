# Lessons

- **Start from the user's own artwork.** I recommended a redrawn mascot, but the user wanted the original images brought to life. When someone revives a project they care about, try the original material first and offer a redraw only as the fallback.
- **Check "never used" and similar claims against the whole git history,** not only the last commit. The open-eyed frog had been used for a few days in October 2013.
- **Check pages in both light and dark theme.** Widget titles were unreadable in light only.
- **Open a page the way a person does, not only from a test page.** Two faults hid behind hidden galleries: the Lock Screen keeps a margin that shrank the temperature to 5 points, and the chart crashed when it slid up, because the system first lays a page out in no size at all.
- **Look at a small drawing large before showing it.** The first sun of ours looked fine in the graph and like a sunflower when the owner zoomed in. Anything under 40 points is judged at five times its size, by someone who did not draw it, before it is sent.
- **When the same kind of thing is turned down twice, leave that kind.** Apple's sun with rays and our sun with rays were both rejected. The next round has no rays at all, instead of nicer ones.
- **Nothing of ours may appear on the owner's screen.** A small test app that was marked as a background app still showed windows, up to five at once, over the owner's work. Test programs run in a simulator without a window, and whoever starts a new kind of program first checks that it stays unseen. A simulator can do it too: Apple's wallpaper program in it (PosterBoard) crashes at some starts, and the Mac shows a window for each. So start one simulator, keep it until the work is done, and do what needs many starts on the second Mac.
- **Test a widget past the hour in which the app helps it.** The widget looked right on the iPhone for as long as the app's own forecast lasted, and nobody saw that it could not get one by itself. Every App ID that asks WeatherKit, the widget's too, needs both ticks, "Capabilities" and "App Services". A widget counts as checked only after its app has been closed for longer than a forecast lives, better a night.
- **A suspicion written down is a check still to do.** The plan already named the missing tick as a possible fault. The owner found it before we did, because it stood among the things to look at some day.
- **A test that fails once is asked why, not run again until it passes.** The weather of a test did not run out, and it looked like bad luck. The film of the failed run and the log of the simulator showed a widget on its Home Screen that had mended the app's weather. Eight launches proved it, two of them with the widget's forecast.
- **Ask the app before believing a film.** Words seemed to jump onto a page in one step, now and then, in old and new versions alike. The app's own notes had every step of the fade, and so had the film: the recorder of the simulator had fallen behind and squeezed forty pictures into a tenth of a second. A film shows what is there, but its clock is not proof of when.
- **After a change ask who else goes that way.** Weather that was handed over early mended the list of the phone, and on the iPad, which opens places through the same lines, the words of two towns lay over each other for a moment.
- **Right-looking animation code may never run.** The edge, the frog and the number were told to glide, the code compiled, and a reviewer had asked for exactly that. A film of a warning that ended showed them jumping: SwiftUI never asks an `offset` for an animation of its own. A small program that prints the position five times a second said so in a minute. Every movement that is changed gets filmed in the case it was changed for.
- **Try the slow answer, not only the instant one.** Samples answer at once, so for hours nobody saw that a road whose weather came a second later was drawn half under its own light line. Sample answers now have a delay for such checks (`-sampleDelay`, `-sampleRoadDelay`).
- **Start the app many times, not once.** One start in four showed the map of an older state. Eight starts side by side in one picture showed it at a glance, and proved the repair.
- **`onChange` may lose the last change.** When a value changes more than twice in one frame, SwiftUI says so in the log and drops the rest. Whatever must end up right hears of it through `onLastChange`. A `ViewModifier` that only hands on its content is never run at all.
- **Apple's mark needs room, and nobody says how much.** MapKit takes its mark away when less than about 106 points of the map are free, without a word. Every page with a map is looked at with the keyboard up, in the lowest window.
- **The simulator's tools do not hear what VoiceOver hears.** They listed buttons under a covering page and found the map where the cross is. The app's own `accessibilityHitTest` and its list of elements were right both times.

## A map in a window that gets another size
- Looking at a page upright and on its side is not looking at it while it turns. Opened on its side the road stood right,
  turned with the drive open it came out half as large, and turned back its ends were cut off.
- While a window turns, `MKMapView` takes another scale by itself, also after it had the right one. So what it shows is
  compared once it rests, and it is asked again.
- SwiftUI's `Map` does nothing when it is asked for the same position twice, also when the map has left it meanwhile.
  The second time it has to be a hair different.
- Margins that are part of a fit must not have an animation, or the map is fitted between where they are just then.
- A number without a limit in a line that only writes a log can stop the app: an empty map has no scale.
- Where a map lies on the screen says nothing about what it shows while its page is still on its way up. Points asked of a
  `MapProxy` then were off by that way, the map was asked again for nothing and left showing the sea. What
  `onMapCameraChange` tells (`context.rect`) is the part of the world between the margins, wherever the page is.
- `onMapCameraChange(.onEnd)` also comes right after the map was sent somewhere, with what it showed before. Whoever
  judges it then gives up on a flight that is about to arrive. Wait until nothing has moved for a moment.
- A page opened by a launch argument is not a page opened by a person. Every picture of the road was right, and after
  typing a town on an iPad it was wrong each time. Go the way of the finger at least once on every device.
- Opening a page once, at one size of text, is not trying it. This one failed in two of three openings, and most with
  larger text, where everything takes a moment longer.

## Tests that wait
- Eight tests that failed together twice were put down to a busy Mac. They failed again on a quiet one: tests beside them
  held the main actor for minutes, so ten seconds went by with hardly a look. The same failure twice has a cause.
- Wait by time and by the number of looks (`AppTests/Support/Until.swift`), and have one such helper, not six.

## Drafts to choose from
- The draft of a button had a sun with rays, which the owner had turned down two days before. What was turned down or
  chosen once holds for every new drawing too: look for the app's own signs (`SunSign`, `WeatherSymbol`) first.
- A change under a list is looked at on a phone on its side as well. The same place was covered twice in one day.

## Texts for the store and the web
- This repository is public. What an account page at Apple shows (prices, countries, states of the entry) does not belong in
  a file here, not even as a note on what to do. Look for it before the commit, as for paths and names.
- A text that was corrected after a check is a new text. The second reading found a false sentence about light rain and
  two mistakes in Czech, all in the corrected sentences.
- A test with a stand-in does not show the way that a person's phone takes. The refused location was tried with the real
  build, a stored place and the system's own answer.

## The ID of an app
- An entry in the App Store keeps the bundle ID of its first upload for good. The menu there still offers others, and only
  saving fails. An app that shall be an update of an old one takes the old ID, from its first day.
- Data in the app group outlive a change of the ID, data in the app's own folder do not. Alerts, sound, permissions and
  placed widgets start anew.
- A count of passed tests that differs by one: look for a line of the log that was cut in two before anything else.

## Sharpness of pictures
- Pixels are not detail. An enlarged picture is measured by what it was made from, not by its size.
- A new enlargement is proved the same picture by scaling it down to the drawing and by the difference, not by eye alone.
- A larger picture for the app must not reach the widgets by a shared catalogue: ask first how large they show it, and what iOS's memory reports on the phone say.

## An app Apple removed
- Before a build goes to TestFlight for an old entry: read Apple's messages there. A removed app takes uploads and sends
  invitations, and still does not install until a new version is approved, for some developers until it is released.
- "Most likely" does not answer an owner who sees a bug. Compare Apple's records with an app that works, and find Apple's own
  words, before the cause is named. A quoted rule is written down whole, with the part on what lifts it.
