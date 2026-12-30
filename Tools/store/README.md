# Pictures for the App Store

- `capture.py`: takes a picture of the app in a simulator that has no window, with a clock that agrees with the weather
  on the page, and can replace the app's list of places, so use a simulator kept for pictures. Taps and swipes go
  through `axe`, which comes with `xcodebuildmcp`.
- `iphone.sh`, `ipad.sh`: the pictures of these devices without a frame, first those with made-up weather, then those
  with real weather. The widgets are photographed by hand, on the Home Screen that `home.py` makes.
- `date.swift`: writes the Czech date in the iPad's status bar, which `simctl` cannot.
- `mac.sh`, `window.swift`: one picture of the Mac app's window, with its real glass and Apple's real map. The app opens
  on this Mac for some ten seconds and comes to the front, so ask first. Only its window is photographed, and only
  sample towns are shown.
- `home.py`: a Home Screen with only the app's widgets, and the language of the simulator.
- `page.html`, `page.sh`: the finished pictures in both languages and all sizes. The headlines are in `page.html`.
- `phone.py`: puts a picture on the screen of an iPhone drawn in Blender. Was for the first drafts, not in use.

Apart from `mac.sh` nothing here opens a window. The pictures go to `Store/Pictures`, which is not in git.

## Made-up weather

Most pages of the iPhone and the iPad show made-up weather, so that the set has sun, rain, night, snow and heat. The road,
the widgets, the iPhone's dark page and all pages of the Mac show real weather, from a signed build of `WeatherFrog Live`.

The build for the made-up pages is `WeatherFrog Sample` with `made-up.patch`, which takes away the banner "Sample, not
real weather" and the stand-in for Apple's mark. The owner decided this for the App Store pictures alone. Apple's mark must
not stand on these pages, because Apple did not supply that weather. The patch never goes into a commit or into a build
for people:

    git apply Tools/store/made-up.patch
    xcodebuild build -project WeatherFrog.xcodeproj -scheme "WeatherFrog Sample" \
      -destination 'generic/platform=iOS Simulator' -derivedDataPath <folder> ARCHS=arm64
    git apply -R Tools/store/made-up.patch

It also makes every town one without official warnings. That is true only where Apple has warnings at all: Prague, Oslo and
Longyearbyen have them, Sydney and Tokyo do not. So a page that shows this line opens one of the first three.

## Apple's frames

The devices are Apple's own pictures, from https://developer.apple.com/design/resources/ ("Product Bezels"), under the
licence that comes with them. They must not be changed or passed on, so they are not in git. `page.sh` looks for them in
`Store/Pictures/Frames` as `iphone-silver.png` (iPhone 18 Pro, portrait), `ipad-silver.png` (iPad Pro 13", portrait) and
`mac-silver.png` (MacBook Pro 14"). Apple wants the device whole and upright, without shadow and without words on it.
