# Pictures for the App Store

- `capture.py`: takes a picture of the app in a simulator that has no window, with a clock that agrees with the weather
  on the page, and can put towns into the app's list. It needs a signed build of the scheme `WeatherFrog Live` there,
  which shows real weather with Apple's mark. Taps and swipes go through `axe`, which comes with `xcodebuildmcp`.
- `iphone.sh`: all of the iPhone's pictures without a frame.
- `phone.py`: puts a picture on the screen of an iPhone drawn in Blender, straight or turned.

Nothing here opens a window. The pictures go to `Store/Pictures`, which is not in git.
