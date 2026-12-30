#!/bin/zsh
# One picture of the Mac app's window: mac.sh <app> <out.png> <zone> <en|cs> <light|dark> [launch arguments]
# OPENS THE WINDOW ON THIS MAC for some ten seconds, so ask first. Only that window is in the picture. The app must be a
# signed build of `WeatherFrog Live`. It shares its folder with an installed WeatherFrog, so ALWAYS name sample towns:
# `-place sydney -samplePlaces moods`. Without them the picture shows the person's own places. With them the app keeps to
# a list of its own, `SamplePlaces.json`, and `-alertsOn NO` keeps the sample town out of their alerts. `dark` sets
# nothing and needs a Mac that is in the dark look.
set -e
app=${1:A} out=$2 zone=$3 language=$4 look=$5; shift 5
# A copy that runs already could be the person's own, and its window would be the one in the picture.
! pgrep -f "^$app/Contents/MacOS/WeatherFrog" >/dev/null || { print -u2 "Quit WeatherFrog first"; exit 1 }
work=$(mktemp -d); trap 'rm -rf $work' EXIT
[[ $language = cs ]] && set -- -AppleLanguages "(cs)" -AppleLocale cs_CZ "$@" || set -- -AppleLanguages "(en-GB)" -AppleLocale en_GB "$@"
[[ $look = light ]] && set -- -NSRequiresAquaSystemAppearance YES "$@"
open -n --env TZ=$zone --stdout $work/own.txt --stderr $work/errors.txt $app --args -ApplePersistenceIgnoreState YES \
  -alertsOn NO -snapshot YES -snapshotSize ${SIZE:-1440x900} -snapshotAfter $((${WAIT:-9} + 5)) "$@"
sleep ${WAIT:-9}
window=$(swift ${0:A:h}/window.swift $app/Contents/MacOS/WeatherFrog)
/usr/sbin/screencapture -x -o -l $window $work/raw.png
mkdir -p ${out:h}
sips --matchTo "/System/Library/ColorSync/Profiles/sRGB Profile.icc" $work/raw.png --out $out >/dev/null
print "${out:t}: $(TZ=$zone date +%H:%M) in $zone"
while pgrep -f "^$app/Contents/MacOS/WeatherFrog" >/dev/null; do sleep 0.5; done
