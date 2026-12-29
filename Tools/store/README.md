# Pictures for the App Store

- `capture.py`: takes a picture of the app in a simulator that has no window, with a clock that agrees with the weather
  on the page, and can put towns into the app's list. It needs a signed build of the scheme `WeatherFrog Live` there,
  which shows real weather with Apple's mark. Taps and swipes go through `axe`, which comes with `xcodebuildmcp`.
- `iphone.sh`, `ipad.sh`: the pictures of these devices without a frame.
- `mac.sh`, `window.swift`: one picture of the Mac app's window, with its real glass and Apple's real map. The app opens
  on this Mac for some ten seconds and comes to the front, so ask first. Only its window is photographed, and only
  sample towns are shown.
- `home.py`: a Home Screen with only the app's widgets, and the language of the simulator.
- `page.html`, `page.sh`: the finished pictures in both languages and all sizes. The headlines are in `page.html`.
- `phone.py`: puts a picture on the screen of an iPhone drawn in Blender. Was for the first drafts, not in use.

Apart from `mac.sh` nothing here opens a window. The pictures go to `Store/Pictures`, which is not in git.

## Apple's frames

The devices are Apple's own pictures, from https://developer.apple.com/design/resources/ ("Product Bezels"), under the
licence that comes with them. They must not be changed or passed on, so they are not in git. `page.sh` looks for them in
`Store/Pictures/Frames` as `iphone-silver.png` (iPhone 18 Pro, portrait), `ipad-silver.png` (iPad Pro 13", portrait) and
`mac-silver.png` (MacBook Pro 14"). Apple wants the device whole and upright, without shadow and without words on it.
