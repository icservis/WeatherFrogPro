#!/bin/zsh
# The iPad's pictures without a frame: ipad.sh <udid> <folder> <en|cs> [today chart places europe]
# The iPad's status bar has the date, so the simulator starts anew in the zone of each page. Before the first time:
#   xcrun simctl spawn <udid> defaults write com.apple.springboard SBChamoisWindowingEnabled -bool false
# or the corner of each picture has the handle of a window.
set -e
cd ${0:A:h}
device=$1 folder=$2 language=$3; shift 3
(( $# )) || set -- today chart places europe
data=~/Library/Developer/CoreSimulator/Devices/$device/data/Library
start() { # zone
  zone=$1; xcrun simctl shutdown $device 2>/dev/null || true
  ./home.py $data $language
  SIMCTL_CHILD_TZ=$zone xcrun simctl boot $device; xcrun simctl bootstatus $device -b >/dev/null; sleep 3
}
shot() { ./capture.py shot $device $folder/ipad-$1-$language.png --clock own --zone $zone --lang $language "${@:2}" }
for part in $@; do case $part in
  today) start America/Phoenix; ./capture.py places $device Tucson "Rio de Janeiro" Oslo Prague Brisbane Reykjavík Tokyo
    shot today-light --wait 9 ;;
  chart) start Australia/Brisbane; ./capture.py places $device Brisbane "Rio de Janeiro" Oslo Prague Tucson Reykjavík Tokyo
    shot chart-light --wait 9 -- -showChart YES ;;
  places) start America/Sao_Paulo; ./capture.py places $device "Rio de Janeiro" Brisbane Oslo Prague Tucson Reykjavík Tokyo
    shot places-light --wait 9 ;;
  europe) start Europe/Oslo; ./capture.py places $device Oslo Prague Tucson "Rio de Janeiro" Brisbane Reykjavík Tokyo
    shot today-dark --look dark --wait 9
    shot road-light --wait 11 -- -showRoad YES -roadFrom Vienna -roadTo Venice -roadUp YES \
      -roadLeave ${LEAVE:-$(date -v+1d +%Y-%m-%dT08:00:00%z | sed 's/..$/:&/')} ;;
esac; done
