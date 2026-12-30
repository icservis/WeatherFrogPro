#!/bin/sh
# Paints the pictures of the website's chart and of its drive with the app's own drawing code, in a copy of it.
# Usage: scripts/paint/paint.sh <empty folder>. Needs Xcode and xcodegen.
# Then: node scripts/paint/chart.mjs <folder>, and uv run scripts/paint/road.py <folder>
# It takes the app of the last commit, or of the one that REF names. No window opens and nothing in the app changes.
set -eu
here=$(cd "$(dirname "$0")" && pwd)
work=${1:?an empty folder}
mkdir -p "$work"
[ -z "$(ls -A "$work")" ] || { echo "$work is not empty" >&2; exit 1; }
mkdir "$work/app" "$work/out"
work=$(cd "$work" && pwd)
root=$(git -C "$here" rev-parse --show-toplevel)

git -C "$root" archive "${REF:-HEAD}" -- App AppTests Config Packages UITests Widgets project.yml | tar -x -C "$work/app"
cd "$work/app"
# Only the painters, and what the app draws its chart with.
rm -r AppTests/* && cp "$here"/*.swift AppTests/
python3 - <<'PY'
import re
text = open("project.yml").read()
text = text.replace("          - HourNames.swift\n", "          - HourNames.swift\n          - GraphChart.swift\n          - ChartLine.swift\n", 1)
text = text.replace("      - path: AppTests\n", "      - path: AppTests\n      - path: App/Views/Sky/SkyAir.xcassets\n      - path: App/Rim.xcassets\n      - path: App/Assets.xcassets\n      - path: App/Views/WeatherSymbol.swift\n      - path: App/Views/Rim/EdgeFrog.swift\n", 1)
text = text.replace("schemes:\n", "schemes:\n  Painter:\n    build:\n      targets:\n        WeatherFrogTests: [test]\n    test:\n      config: Debug\n      targets: [WeatherFrogTests]\n", 1)
open("project.yml", "w").write(text)

def change(path, *changes):
    text = open(path).read()
    for old, new in changes:
        text = re.sub(old, new, text)
    open(path, "w").write(text)

# The page has a living frog of its own.
change(
    "App/Views/Graph/GraphChart.swift",
    (r"\n +LivingFrog\(.*\n.*offset\(x: frog.minX, y: frog.minY\)", ""),
    (r"    private func (colors\(|shade\(behind)", r"    func \1"))
change("App/Views/Sky/SkyPicture.swift", (r"NSImage\(named: name\)\?", "Bundle(for: SkyStock.self).image(forResource: name)?"))
change("App/Views/Road/RoadSamples.swift", (r"private static func track\(", "static func track("))
PY
xcodegen generate --quiet
TEST_RUNNER_PAINT_OUT="$work/out" TEST_RUNNER_PAINT_CHART="$here/chart.json" TEST_RUNNER_PAINT_ROAD="$here/road.json" \
  xcodebuild test -quiet -project WeatherFrog.xcodeproj -scheme Painter -destination 'platform=macOS' \
  -only-testing:WeatherFrogTests -derivedDataPath "$work/build" CODE_SIGN_IDENTITY=-
ls "$work/out"
