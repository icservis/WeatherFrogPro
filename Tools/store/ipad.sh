#!/bin/zsh
# The iPad's pictures without a frame: ipad.sh <udid> <folder> <made-up|real> <en|cs>, with the builds of `iphone.sh`.
# The iPad's status bar has the date in the language of the simulator, so that one starts anew. Before the first time:
#   xcrun simctl spawn <udid> defaults write com.apple.springboard SBChamoisWindowingEnabled -bool false
# or the corner of each picture has the handle of a window.
set -e
device=$1 folder=${2:A} weather=$3 language=$4
cd ${0:A:h}
xcrun simctl shutdown $device 2>/dev/null || true
./home.py ~/Library/Developer/CoreSimulator/Devices/$device/data/Library $language
SIMCTL_CHILD_TZ=Europe/Vienna xcrun simctl boot $device; xcrun simctl bootstatus $device -b >/dev/null; sleep 3
shot() { ./capture.py shot $device $folder/ipad-$1-$language.png --lang $language "${@:2}" }
case $weather in
  made-up)
    work=$(mktemp -d); trap 'rm -rf $work' EXIT
    [[ $language == cs ]] && swiftc -O date.swift -o $work/date
    made() { # page day clock moment in Prague's summer time, arguments of the app
      local page=$1 day=$2 clock=$3; shift 3
      shot $page --zone Europe/Prague --clock ${day}T$clock --wait 9 ${LOOK:+--look} $LOOK -- \
        -samplePlaces moods -sampleNow $(date -u -r $(date -j -f %FT%R%z ${day}T$clock+0200 +%s) +%FT%TZ) $@
      [[ $language == cs ]] || return 0
      $work/date $folder/ipad-$page-cs.png $work/dated.png "pá ${day[9,10]}. ${${day[6,7]}#0}." $clock
      mv $work/dated.png $folder/ipad-$page-cs.png
    }
    # Both days were a Friday in 2023, see `capture.py`. Only towns are opened that have official warnings, because each
    # of these pages says that there are none.
    made today-light 2023-04-14 15:41 -place prague
    made chart-light 2023-04-14 15:41 -place prague -showChart YES
    made places-light 2023-04-14 15:41 -place longyearbyen -sampleMood frost
    LOOK=dark made today-dark 2023-06-16 21:41 -place prague -sampleMood clearNight ;;
  real)
    ./capture.py places $device Prague
    shot road-light --clock own --zone Europe/Vienna --wait 11 -- -showRoad YES -roadFrom Vienna -roadTo Venice \
      -roadUp YES -roadLeave ${LEAVE:-$(date -v+1d +%Y-%m-%dT08:00:00%z | sed 's/..$/:&/')} ;;
esac
