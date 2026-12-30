#!/usr/bin/env python3
"""Pictures of the app alone, taken in a simulator without a window. Needs a signed `WeatherFrog Live` build there.

    capture.py places <udid> <town> [<town> ...]     REPLACES the app's list of places, so use a simulator kept for
                    pictures. Towns are GeoNames numbers or English names
    capture.py shot <udid> <out.png> [--zone Europe/Prague] [--look light|dark] [--lang en|cs] [--wait 7]
                    [--clock [2023-04-14T]9:41] [--swipe x,y,x,y ...] [--tap x,y ...] [-- launch arguments]
    capture.py shot <udid> <out.png> --there [--zone Europe/Prague]     what is on the screen, as the Home Screen

The clock in the status bar shows the time in `--zone`, so that it agrees with the hours of the page, or for made-up
weather the time that `--clock` names. An iPad shows the date too, with the weekday it had in 2023: there made-up weather
needs a day of that year, and with real weather `--clock own` leaves the clock alone, and the simulator starts in the zone.
The picture has no transparency and is in sRGB, as the App Store wants it.
"""
import argparse
import glob
import json
import os
import pathlib
import sqlite3
import subprocess
import sys
import tempfile
import time
from datetime import datetime, timezone
from zoneinfo import ZoneInfo

APP = "com.ic-servis.WeatherFrog"
GROUP = "group.com.ic-servis.WeatherFrogPro"
ROOT = pathlib.Path(__file__).resolve().parents[2]
TOWNS = ROOT / "Packages/WeatherFrogKit/Sources/WeatherFrogKit/Resources/Towns.sqlite"
SRGB = "/System/Library/ColorSync/Profiles/sRGB Profile.icc"


def simctl(*words, check=True, env=None):
    done = subprocess.run(
        ["xcrun", "simctl", *words], capture_output=True, text=True, env={**os.environ, **(env or {})})
    if check and done.returncode:
        sys.exit(f"simctl {words[0]}: {done.stderr.strip()}")
    return done.stdout


def town(name):
    """The biggest town of that name, in the form in which the app stores it."""
    base = sqlite3.connect(f"file:{TOWNS}?mode=ro", uri=True)
    column = "t.id" if name.isdigit() else "t.name"
    row = base.execute(
        f"""select t.id, t.name, t.name_cs, r.name, r.name_cs, t.country, t.lat, t.lon, z.name, t.population
            from towns t left join regions r on r.id = t.region join zones z on z.id = t.zone
            where {column} = ? order by t.population desc limit 1""", (name,)).fetchone()
    if not row:
        sys.exit(f"No town {name}")
    lat, lon = (value / 10_000 for value in row[6:8])
    keys = ["id", "name", "czechName", "region", "czechRegion", "countryCode", "latitude", "longitude",
            "timeZoneIdentifier", "population"]
    values = [*row[:6], lat, lon, *row[8:]]
    whole = {key: value for key, value in zip(keys, values) if value is not None}
    return {"kind": {"town": {"_0": whole}},
            "coordinate": {"latitude": round(lat, 2), "longitude": round(lon, 2)}}


def places(device, names):
    simctl("terminate", device, APP, check=False)
    folders = dict(line.split("\t") for line in simctl("get_app_container", device, APP, "groups").splitlines())
    file = pathlib.Path(folders[GROUP]) / "Library/Application Support/Places.json"
    file.parent.mkdir(parents=True, exist_ok=True)
    book = {"version": 1, "book": {"pinned": [town(name) for name in names], "recent": []}}
    file.write_text(json.dumps(book))
    print("places:", ", ".join(p["kind"]["town"]["_0"]["name"] for p in book["book"]["pinned"]))


def axe():
    found = glob.glob(os.path.expanduser("~/.npm/_npx/*/node_modules/xcodebuildmcp/bundled/axe"))
    return found[0] if found else sys.exit("No axe, which comes with xcodebuildmcp")


def has_pill(picture):
    """Whether the middle of the status bar is pure black, which no sky of the app is."""
    spot = subprocess.run(
        ["ffmpeg", "-v", "error", "-i", picture, "-vf", "crop=8:8:iw/2:iw*0.078", "-f", "rawvideo", "-pix_fmt", "rgb24",
         "-"], check=True, capture_output=True).stdout
    return max(spot) < 4


def set_clock(device, moment):
    # simctl takes the time only in this one form, and shows it in the zone of the Mac.
    stamp = moment.astimezone(timezone.utc).strftime("%Y-%m-%dT%H:%M:%S.000Z")
    simctl("status_bar", device, "override", "--time", stamp, "--dataNetwork", "wifi", "--wifiMode", "active",
           "--wifiBars", "3", "--cellularMode", "active", "--cellularBars", "4", "--operatorName", "",
           "--batteryState", "discharging", "--batteryLevel", "100")


def shot(asked):
    device = asked.device
    if not asked.there:
        simctl("terminate", device, APP, check=False)
        simctl("ui", device, "appearance", asked.look)
    there = datetime.now(ZoneInfo(asked.zone)).replace(tzinfo=None)
    if ":" in asked.clock:
        day, _, clock = asked.clock.rpartition("T")
        there = datetime.fromisoformat(f"{day or there.date()}T{clock.zfill(5)}")
    if asked.clock == "own":
        simctl("status_bar", device, "clear")
    else:
        set_clock(device, there)
    language = ["-AppleLanguages", "(cs)", "-AppleLocale", "cs_CZ"] if asked.lang == "cs" else \
        ["-AppleLanguages", "(en-GB)", "-AppleLocale", "en_GB"]
    # As for a person who lives there. Otherwise the page says that it shows the local time of another zone.
    if not asked.there:
        simctl("launch", device, APP, *language, *asked.arguments, env={"SIMCTL_CHILD_TZ": asked.zone})
    time.sleep(1.5 if asked.there else asked.wait)
    for kind, points in asked.moves:
        numbers = points.split(",")
        if kind == "tap":
            words = ["tap", "-x", numbers[0], "-y", numbers[1], "--tap-style", "physical"]
        else:
            # So slow that the page stays where the finger leaves it.
            words = ["drag", "--start-x", numbers[0], "--start-y", numbers[1], "--end-x", numbers[2],
                     "--end-y", numbers[3], "--duration", "5", "--steps", "150"]
        done = subprocess.run([axe(), *words, "--udid", device], capture_output=True, text=True)
        if done.returncode:
            sys.exit(f"{kind}: {done.stderr.strip()}")
        time.sleep(2.5)
    out = pathlib.Path(asked.out)
    out.parent.mkdir(parents=True, exist_ok=True)
    with tempfile.TemporaryDirectory() as folder:
        raw, flat = f"{folder}/raw.png", f"{folder}/flat.png"
        # The system shows its black pill in the camera's place only now and then. The pictures go without.
        for _ in range(8):
            simctl("io", device, "screenshot", "--mask=ignored", raw)
            if not has_pill(raw):
                break
            time.sleep(1.5)
        else:
            print("The camera's pill did not go away")
        subprocess.run(["sips", "--matchTo", SRGB, raw, "--out", flat], check=True, capture_output=True)
        # The simulator leaves a black speck of 4 pixels in the corner. What is beside it goes over it.
        subprocess.run(
            ["ffmpeg", "-v", "error", "-y", "-i", flat, "-filter_complex",
             "[0]format=rgb24,split[whole][part];[part]crop=6:6:6:0[patch];[whole][patch]overlay=0:0:format=rgb",
             "-pix_fmt", "rgb24", str(out)], check=True)
    print(f"{out.name}: {there:%H:%M} in {asked.zone}")


class Move(argparse.Action):
    """Taps and swipes in the order in which they were given."""

    def __call__(self, parser, namespace, values, option=None):
        namespace.moves = [*namespace.moves, (option.lstrip("-"), values)]


def main():
    words = sys.argv[1:]
    cut = words.index("--") if "--" in words else len(words)
    parser = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    kinds = parser.add_subparsers(dest="kind", required=True)
    one = kinds.add_parser("places")
    one.add_argument("device")
    one.add_argument("towns", nargs="+")
    two = kinds.add_parser("shot")
    two.add_argument("device")
    two.add_argument("out")
    two.add_argument("--zone", default="Europe/Prague")
    two.add_argument("--look", default="light", choices=["light", "dark"])
    two.add_argument("--lang", default="en", choices=["en", "cs"])
    two.add_argument("--wait", type=float, default=7)
    two.add_argument("--there", action="store_true")
    two.add_argument("--clock", default="set")
    two.add_argument("--tap", action=Move, default=[], dest="moves")
    two.add_argument("--swipe", action=Move, dest="moves")
    asked = parser.parse_args(words[:cut])
    if asked.kind == "places":
        places(asked.device, asked.towns)
    else:
        asked.arguments = words[cut + 1:]
        shot(asked)


main()
