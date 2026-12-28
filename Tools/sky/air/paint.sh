#!/bin/zsh
# paint.sh <built tool> [name,…]: paints the clouds of the sky again, into the catalogue of the app.
# With WIDGETS=1 half as large into that of the widgets, which may not unpack the large ones.
set -e
A=${1:A}; C=${0:A:h}/../../../App/Views/Sky/SkyAir.xcassets
[[ -n $WIDGETS ]] && C=${0:A:h}/../../../Widgets/WidgetSky.xcassets
T=$(mktemp -d); trap "rm -rf $T" EXIT
mkdir -p $C; echo '{"info":{"author":"xcode","version":1}}' > $C/Contents.json
typeset -A P
P[Ceiling]='roof size=2048x1024 seed=3 cover=0.63 lumps=1.25 wisps=0.8 low=11 high=52'
P[Storm]='roof size=2048x1024 seed=11 cover=0.6 lumps=1.25 wisps=0.8 low=11 high=52'
P[Broken]='roof size=2048x1024 seed=16 cover=0.57 lumps=1.3 wisps=0.7 thick=0.65 low=11 high=52 foot=0'
# The same once more with more pixels, for the high skies of wide windows.
for n in Ceiling Storm Broken; do P[${n}Large]=${P[$n]/2048x1024/2560x1280}; done
P[Fog]='veil size=1600x640 seed=5 lumps=1.9 density=10 billows=1.4 soft=0.045 cover=0.46'
# Cumuli, lit by followed light. The large masses are the composition: right, down, radius, towards the back.
CU='quality=0.92 torn=0.45 density=420 skin=0.009 lumps=26 small=26 heads=22 lee=0.5 melt=0.2 fray=0.7 key=0.75,-0.6,-0.45 sunTone=1.05'
P[Cumulus]="cumulus size=1000x720 rays=${RAYS:-768} $CU foot=0.75 seed=12 masses=0.66,0.31,0.15/0.64,0.47,0.19/0.40,0.52,0.15/0.93,0.45,0.15/0.97,0.60,0.15/0.25,0.65,0.10/1.17,0.65,0.10/0.32,0.72,0.11/0.52,0.72,0.14/0.76,0.72,0.14/0.98,0.73,0.11/0.50,0.60,0.12,-0.13/0.82,0.62,0.13,-0.13"
P[CumulusWide]="cumulus size=1080x600 rays=${RAYS:-768} $CU foot=0.76 seed=5 masses=1.10,0.42,0.18/0.85,0.55,0.17/1.35,0.55,0.18/0.55,0.55,0.16/0.35,0.67,0.12/1.55,0.68,0.10/0.60,0.70,0.13/0.85,0.71,0.14/1.12,0.71,0.15/1.35,0.71,0.13/0.72,0.63,0.12,-0.13/1.22,0.62,0.13,-0.14"
P[CumulusSmall]="cumulus size=540x367 rays=${RAYS:-768} $CU foot=0.74 seed=11 masses=0.75,0.42,0.17/0.55,0.56,0.17/0.98,0.57,0.15/0.33,0.68,0.10/0.75,0.68,0.15/1.16,0.69,0.08"
P[CumuliFar]="cumulus size=1200x240 rays=${RAYS:-768} quality=0.9 torn=0.45 density=420 heads=18 small=22 foot=0.8 seed=6 skin=0.014 lumps=16 lee=0.4 melt=0.2 fray=0.5 key=0.75,-0.6,-0.45 masses=0.50,0.65,0.15/0.75,0.61,0.17/1.00,0.67,0.14/1.20,0.72,0.10/2.0,0.7,0.10/2.2,0.68,0.12/3.0,0.71,0.09/3.72,0.62,0.17/3.96,0.50,0.23/4.22,0.60,0.18/4.44,0.70,0.11/4.72,0.73,0.07"
P[Cirrus]='cirrus size=1040x416 seed=3 cover=0.42'
# How far out of focus each is, in its pixels: about five points of a phone's page for all of them. So wherever a cloud
# is shown smaller or larger, it is as soft for its size.
typeset -A B
B=(Ceiling 11 Storm 11 Broken 11 CeilingLarge 13.75 StormLarge 13.75 BrokenLarge 13.75 Fog 6
   Cumulus 24 CumulusWide 18 CumulusSmall 17 CumuliFar 13.6 Cirrus 10.8)
for n in ${(s:,:)${2:-${(kj:,:)P}}}; do
  if [[ -n $WIDGETS ]]; then
    S=${${P[$n]#*size=}%% *}; P[$n]=${P[$n]/size=$S/size=$((${S%x*} / 2))x$((${S#*x} / 2))}; B[$n]=$((B[$n] / 2.0))
  fi
  $A ${P[$n]%% *} $T/$n ${=P[$n]#* } blur=${BLUR:-$B[$n]} | grep -E "heic|rows"
  D=$C/SkyAir$n.imageset; mkdir -p $D; mv $T/$n.heic $D/SkyAir$n.heic
  echo "{\"images\":[{\"filename\":\"SkyAir$n.heic\",\"idiom\":\"universal\"}],\"info\":{\"author\":\"xcode\",\"version\":1}}" > $D/Contents.json
done
