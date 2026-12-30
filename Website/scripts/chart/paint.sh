#!/bin/sh
# Paints the pictures of the website's chart with the app's own drawing code, in a copy of it.
# Usage: scripts/chart/paint.sh <empty folder>. Needs Xcode and xcodegen. Then: node scripts/chart/pack.mjs <folder>
# It takes the app of the last commit, or of the one that REF names. No window opens and nothing in the app changes.
set -eu
here=$(cd "$(dirname "$0")" && pwd)
work=${1:?an empty folder}
mkdir -p "$work/app" "$work/out"
work=$(cd "$work" && pwd)
root=$(git -C "$here" rev-parse --show-toplevel)

git -C "$root" archive "${REF:-HEAD}" -- App AppTests Config Packages UITests Widgets project.yml | tar -x -C "$work/app"
cd "$work/app"
# Only the painter, and what the app draws its chart with.
rm -r AppTests/* && cp "$here/Painter.swift" AppTests/
python3 - <<'PY'
import re
text = open("project.yml").read()
text = text.replace("          - HourNames.swift\n", "          - HourNames.swift\n          - GraphChart.swift\n          - ChartLine.swift\n", 1)
text = text.replace("      - path: AppTests\n", "      - path: AppTests\n      - path: App/Views/Sky/SkyAir.xcassets\n      - path: App/Rim.xcassets\n      - path: App/Assets.xcassets\n      - path: App/Views/WeatherSymbol.swift\n      - path: App/Views/Rim/EdgeFrog.swift\n", 1)
text = text.replace("schemes:\n", "schemes:\n  Painter:\n    build:\n      targets:\n        WeatherFrogTests: [test]\n    test:\n      config: Debug\n      targets: [WeatherFrogTests]\n", 1)
open("project.yml", "w").write(text)
chart = "App/Views/Graph/GraphChart.swift"
text = open(chart).read()
# The page has a living frog of its own.
text = re.sub(r"\n +LivingFrog\(.*\n.*offset\(x: frog.minX, y: frog.minY\)", "", text)
text = text.replace("    private func colors(", "    func colors(").replace("    private func shade(behind", "    func shade(behind")
open(chart, "w").write(text)
sky = "App/Views/Sky/SkyPicture.swift"
text = open(sky).read()
text = text.replace("NSImage(named: name)?", "Bundle(for: SkyStock.self).image(forResource: name)?")
open(sky, "w").write(text)
PY
xcodegen generate --quiet
TEST_RUNNER_PAINT_OUT="$work/out" TEST_RUNNER_PAINT_WEATHER="$here/weather.json" xcodebuild test -quiet \
  -project WeatherFrog.xcodeproj -scheme Painter -destination 'platform=macOS' \
  -only-testing:WeatherFrogTests -derivedDataPath "$work/build" CODE_SIGN_IDENTITY=-
ls -la "$work/out"
