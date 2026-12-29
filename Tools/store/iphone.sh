#!/bin/zsh
# The iPhone's pictures without a frame: iphone.sh <udid> <folder> [en cs]
# The towns are chosen for what the sky does there at the moment. Look before you use them.
set -e
cd ${0:A:h}
device=$1 folder=$2; shift 2
shot() { ./capture.py shot $device $folder/iphone-$1-$language.png --lang $language "${@:2}" }
for language in ${@:-en cs}; do
  ./capture.py places $device ${=DAY_TOWN:-Brisbane}
  shot today-light --zone ${DAY_ZONE:-Australia/Brisbane} --wait 6
  shot days-light --zone ${DAY_ZONE:-Australia/Brisbane} --wait 5 --swipe 200,740,200,170
  shot chart-light --zone ${DAY_ZONE:-Australia/Brisbane} --wait 5 --tap 163,818
  ./capture.py places $device ${=NIGHT_TOWN:-Oslo}
  shot today-dark --zone ${NIGHT_ZONE:-Europe/Oslo} --look dark --wait 6
  ./capture.py places $device Brisbane "Rio de Janeiro" Oslo Prague Tucson Reykjavík Tokyo
  shot places-light --zone Europe/Prague --wait 7 -- -showPlaces YES
  ./capture.py places $device Prague
  shot map-light --zone Europe/Prague --wait 9 -- -showMap YES
  shot road-light --zone Europe/Vienna --wait 11 -- -showRoad YES -roadFrom Vienna -roadTo Venice -roadUp YES \
    -roadLeave ${LEAVE:-$(date -v+1d +%Y-%m-%dT08:00:00%z | sed 's/..$/:&/')}
done
