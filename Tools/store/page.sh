#!/bin/zsh
# The finished pictures: page.sh <folder of the clean pictures> <folder for the finished ones> <device> [page ...]
# The device's pages in English and Czech, in every size that the App Store takes for it.
# Apple's frames lie in Store/Pictures/Frames of the main checkout, see README.md.
set -e
screens=${1:A} out=${2:A} device=$3; shift 3
cd ${0:A:h}
pictures=${PICTURES:-$(git worktree list --porcelain | sed -n '1s/^worktree //p')/Store/Pictures}
work=$(mktemp -d); trap 'rm -rf $work' EXIT
browser=$(find ~/Library/Caches/ms-playwright/chromium_headless_shell-* -type f -perm +111 -name '*headless*shell*' | tail -1)
for one in CumulusWide Cumulus Cirrus; do
  sips -s format png ../../App/Views/Sky/SkyAir.xcassets/SkyAir$one.imageset/SkyAir$one.heic --out $work/$one.png >/dev/null
done
case $device in
  iphone) sizes=(1320x2868 1206x2622) ;;
  ipad) sizes=(2064x2752) ;;
  mac) sizes=(2880x1800) ;;
esac
draw() { # page language size number
  local file=$out/$device-$3/$2/$4-$1.png; mkdir -p ${file:h}
  $browser --allow-file-access-from-files --hide-scrollbars --force-device-scale-factor=1 --window-size=${3/x/,} \
    --virtual-time-budget=5000 --user-data-dir=$work/$1-$2-$3 --screenshot=$work/$1-$2-$3.png \
    "file://$PWD/page.html?device=$device&page=$1&lang=$2&width=${3%x*}&height=${3#*x}&pictures=$pictures&screens=$screens&art=$work" >/dev/null 2>&1
  ffmpeg -v error -y -i $work/$1-$2-$3.png -pix_fmt rgb24 $file
}
# Without its picture a page would come out finished, with a black screen.
for page in $@; do for language in en cs; do
  [[ $page == dark ]] && shown=today-dark || shown=$page-light
  for needed in $screens/$device-$shown-$language.png $pictures/Frames/$device-silver.png; do
    [[ -f $needed ]] || { print -u2 "Missing: $needed"; exit 1 }
  done
done; done
number=0
for page in $@; do
  number=$((number + 1))
  for language in en cs; do for size in $sizes; do draw $page $language $size $number & done; done
  wait
done
