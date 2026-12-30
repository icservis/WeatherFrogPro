#!/bin/zsh
# The iPhone's pictures without a frame: iphone.sh <udid> <folder> <made-up|real> [en cs]
#   made-up: pages with weather that shows what the app can do. Needs the build of README.md, "Made-up weather".
#   real: pages with real weather and Apple's mark. Needs the build of `WeatherFrog Live`. The town for the dark page is
#   chosen for what the sky does there at the moment. Look before you use it. The app's list of places is replaced.
set -e
device=$1 folder=${2:A} weather=$3; shift 3
cd ${0:A:h}
shot() { ./capture.py shot $device $folder/iphone-$1-$language.png --lang $language "${@:2}" }
for language in ${@:-en cs}; do case $weather in
  made-up)
    # The clock is the one that each weather was made for, see `SampleMood.swift`.
    shot today-light --zone Europe/Prague --clock 9:41 --wait 7 -- -place prague -sampleMood sun
    shot chart-light --zone Europe/Prague --clock 22:41 --wait 5 --tap 163,818 -- -place prague -sampleMood clearNight
    shot days-light --zone Europe/Prague --clock 9:41 --wait 4 --swipe 200,740,200,170 --swipe 200,500,200,414 -- \
      -place longyearbyen -sampleMood frost
    shot places-light --zone Europe/Prague --clock 15:41 --wait 14 -- -samplePlaces moods -showPlaces YES ;;
  real)
    ./capture.py places $device ${=NIGHT_TOWN:-Oslo}
    shot today-dark --zone ${NIGHT_ZONE:-Europe/Oslo} --look dark --wait 6
    ./capture.py places $device Prague
    shot map-light --zone Europe/Prague --wait 9 -- -showMap YES
    shot road-light --zone Europe/Vienna --wait 11 -- -showRoad YES -roadFrom Vienna -roadTo Venice -roadUp YES \
      -roadLeave ${LEAVE:-$(date -v+1d +%Y-%m-%dT08:00:00%z | sed 's/..$/:&/')} ;;
esac; done
