# /// script
# requires-python = ">=3.11"
# dependencies = ["pillow", "numpy", "scipy"]
# ///
"""Makes what the page needs of the drive that `paint.sh` has painted: `uv run scripts/paint/road.py <its folder>`.

- `src/assets/road/skies-*.webp`: the skies over the line, a column for each stop. Hours that look the same share one.
- `src/assets/road/ground-*.webp`: what lies under the road in place of Apple's map, which may not be here: the towns of
  the app's own list (GeoNames, CC BY 4.0) as dots, and lines where the country of the nearest towns changes.
- `src/lib/road.json`: where everything stands, the weather of every hour, and the sentences as the app writes them.
"""

import json
import math
import sqlite3
import sys
from collections import defaultdict
from pathlib import Path

import numpy as np
from PIL import Image, ImageDraw, ImageFilter
from scipy.spatial import cKDTree

ROOT = Path(__file__).resolve().parent.parent.parent
WORK = Path(sys.argv[1])
ASSETS = ROOT / "src" / "assets" / "road"
LIST = WORK / "app/Packages/WeatherFrogKit/Sources/WeatherFrogKit/Resources/Towns.sqlite"
STANDS = json.loads((WORK / "out" / "road.json").read_text())
WAY = json.loads((Path(__file__).parent / "road.json").read_text())

# MARK: The skies

# The line is never lower than 146, and under it lies paper.
TALL = 152
# Two hours differ when their skies do, on average, by so much of 255.
LEAST = 3.5


def skies() -> tuple[list[list[int]], dict]:
    """Which row of the picture each hour of each stop has."""
    rows, seen = [], []
    for stop, town in enumerate(WAY["towns"]):
        kept, own = [], []
        for hour in range(len(town["hours"])):
            pair = [
                Image.open(WORK / "out" / f"sky-{theme}-{stop}-{hour}.png").convert("RGB").crop
                for theme in ("light", "dark")
            ]
            pair = [crop((0, 0, crop.__self__.width, 2 * TALL)) for crop in pair]
            colours = np.concatenate([np.asarray(picture, float).ravel() for picture in pair])
            word = town["hours"][hour].split()[0]
            alike = [i for i, (_, other, its) in enumerate(kept) if its == word and abs(other - colours).mean() < LEAST]
            if not alike:
                alike = [len(kept)]
                kept.append((pair, colours, word))
            own.append(alike[0])
        rows.append(own)
        seen.append(kept)
    # A gap of some pixels, so that no sky takes colour from the one beside it when it is scaled.
    air = 4
    widths = [kept[0][0][0].width for kept in seen]
    size = (sum(widths) + air * (len(widths) - 1), max(map(len, seen)) * 2 * TALL)
    for i, theme in enumerate(("light", "dark")):
        sheet = Image.new("RGB", size, "#8a97a5" if theme == "light" else "#242e3a")
        x = 0
        for width, kept in zip(widths, seen):
            for row, (pair, _, _) in enumerate(kept):
                sheet.paste(pair[i], (x, row * 2 * TALL))
            x += width + air
        sheet.save(ASSETS / f"skies-{theme}.webp", quality=62, method=6)
    print("skies:", [len(kept) for kept in seen], size)
    lefts = [sum(width + air for width in widths[:i]) / 2 for i in range(len(widths))]
    return rows, {
        "size": [size[0] / 2, size[1] / 2], "tall": TALL, "lefts": lefts, "widths": [width / 2 for width in widths],
        # For as long as the picture is not there, or never.
        "colors": [
            [
                "light-dark({}, {})".format(
                    *("#%02x%02x%02x" % tuple(np.asarray(picture, float)[120:].mean((0, 1)).astype(int)) for picture in pair)
                )
                for pair, _, _ in kept
            ]
            for kept in seen
        ],
    }


# MARK: The ground

# Large towns whose names stand on the ground, where nothing else does, and beside which side of their dots.
NAMES = {
    "wide": {
        "Vienna": -1, "Munich": 1, "Regensburg": 1, "Pilsen": 1, "Innsbruck": 1, "Jihlava": 1, "Passau": -1, "Znojmo": 1,
        "Landshut": 1, "Leoben": 1, "Bayreuth": 1,
    },
    "phone": {"Vienna": 1, "Nuremberg": 1, "Brno": 1},
}


def flat(latitude: float, longitude: float) -> tuple[float, float]:
    return longitude, -math.log(math.tan(math.pi / 4 + latitude * math.pi / 360)) * 180 / math.pi


def ground(kind: str, left: float, width: int, height: int) -> list:
    """Dots and borders as one mask, which the page fills with the colour of its appearance."""
    world_x, world_y, world_width, _ = STANDS[kind]["world"]
    scale = STANDS[kind]["size"][0] / world_width
    list_ = sqlite3.connect(f"file:{LIST}?mode=ro", uri=True)
    towns = []
    for latitude, longitude, population, country, name, czech, of_city in list_.execute(
        "select lat, lon, population, country, name, name_cs, kind from towns"
    ):
        x, y = flat(latitude / 1e4, longitude / 1e4)
        x, y = (x - world_x) * scale - left, (y - world_y) * scale
        if -80 < x < width + 80 and -80 < y < height + 80:
            towns.append((x, y, population, country, name, czech or name, of_city))

    fine = 4
    grid = np.stack(np.meshgrid(np.arange(0, width, 0.5), np.arange(0, height, 0.5)), -1).reshape(-1, 2)
    countries = sorted({town[3] for town in towns})
    own = np.array([countries.index(town[3]) for town in towns])
    near = own[cKDTree([town[:2] for town in towns]).query(grid, k=7)[1]]
    votes = np.stack([(near == i).sum(1) for i in range(len(countries))], 1).argmax(1).reshape(height * 2, width * 2)
    mask = np.zeros((height * 2, width * 2))
    for i in range(len(countries)):
        soft = Image.fromarray(((votes == i) * 255).astype(np.uint8)).filter(ImageFilter.GaussianBlur(7))
        soft = np.asarray(soft, float) / 255
        slope = np.hypot(*np.gradient(soft)) + 1e-6
        # As wide everywhere, however softly the two countries go over into each other.
        mask = np.maximum(mask, np.clip(1.6 - abs(soft - 0.5) / slope, 0, 1) * (slope > 0.004))
    borders = Image.fromarray((mask * 150).astype(np.uint8))

    dots = Image.new("L", (width * fine, height * fine), 0)
    pen = ImageDraw.Draw(dots)
    few = 1 if kind == "wide" else 4
    for x, y, population, *_, of_city in sorted(towns, key=lambda town: town[2]):
        if population < 1500 * few or of_city:
            continue
        size, light = (0.8, 80) if population < 6000 * few else (1.2, 120) if population < 30000 * few else (2.0, 190)
        pen.ellipse([(x - size) * fine, (y - size) * fine, (x + size) * fine, (y + size) * fine], fill=light)
    dots = dots.resize((width * 2, height * 2), Image.LANCZOS)
    alpha = Image.fromarray(np.maximum(np.asarray(borders), np.asarray(dots)))
    picture = Image.merge("LA", (Image.new("L", alpha.size, 0), alpha)).convert("RGBA")
    picture.save(ASSETS / f"ground-{kind}.webp", quality=20, alpha_quality=70, method=6)

    found = []
    for name, side in NAMES[kind].items():
        same = [town for town in towns if town[4] == name and not town[6]]
        if not same:
            print("not in the list:", name)
            continue
        x, y, _, _, english, czech, _ = max(same, key=lambda town: town[2])
        found.append([english, czech, round(x + left), round(y), side])
    return found


# MARK: Where things stand


def signs(kind: str) -> list:
    """For each stop that is read: beside which side of its dot every sign stands, how far away, and how much higher."""
    places = defaultdict(set)
    for one in STANDS[kind]["signs"]:
        for stop, (x, y, width) in enumerate(one["signs"]):
            ring = 2.5 if stop == one["read"] else 0
            places[one["read"], stop].add((1 if x > 0 else -1, round(abs(x) - width / 2 + ring), round(y)))
    stops = range(len(WAY["towns"]))
    for read in stops:
        for stop in stops:
            assert len(places[read, stop]) == 1, (kind, read, stop, places[read, stop])
    return [[list(next(iter(places[read, stop]))) for stop in stops] for read in stops]


def stand(kind: str) -> dict:
    own = STANDS[kind]
    left, width, height = (0, 1168, 730) if kind == "wide" else (-29, 460, 372)
    capsule = own["capsule"]
    return {
        "middle": round(own["map"][0] + own["map"][2] / 2, 1),
        "ground": [left, width, height],
        "names": ground(kind, left, width, height),
        "road": [[round(value, 1) for value in point] for point in own["road"]],
        "spots": [[round(x, 1), round(y, 1), round(way, 4)] for x, y, way in own["spots"]],
        "borders": [round(border, 4) for border in own["borders"]],
        "signs": signs(kind),
        "capsule": [capsule[1], capsule[2], capsule[3]],
    }


ASSETS.mkdir(parents=True, exist_ok=True)
rows, sheet = skies()
hours = STANDS["hours"]
road = {
    "kilometers": WAY["kilometers"],
    "minutes": WAY["minutes"],
    "towns": [
        {
            "en": town["name"], "cs": town["czech"], "share": round(share, 5), "minutes": town["minutes"],
            "wind": town["wind"], "from": town["from"],
            # The weather, the temperature, what falls, by day or night, and the row of its sky.
            "hours": [
                [hour["condition"], hour["celsius"], hour["amount"], 0 if hour["symbol"][-5:] in ("stars", ".moon") else 1, row]
                for hour, row in zip(hours[stop], rows[stop])
            ],
        }
        for stop, (town, share) in enumerate(zip(WAY["towns"], STANDS["shares"]))
    ],
    "sentences": STANDS["sentences"],
    "skies": sheet,
    "phone": stand("phone"),
    "wide": stand("wide"),
}
for town in road["towns"]:
    for hour in town["hours"]:
        assert hour[0] != "cloudy" or hour[3] == 1
(ROOT / "src" / "lib" / "road.json").write_text(json.dumps(road, ensure_ascii=False, separators=(",", ":")) + "\n")
for path in sorted(ASSETS.iterdir()) + [ROOT / "src" / "lib" / "road.json"]:
    print(path.relative_to(ROOT), path.stat().st_size)
print({kind: road[kind]["names"] for kind in ("phone", "wide")})
