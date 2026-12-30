#!/usr/bin/env python3
"""Makes the one-colour frogs of the widgets from the two pictures of the app.

Usage: uv run --with pillow --with numpy design/rim/one-colour-frog.py

They are drawn so small that two pixels to a point are plenty.

Tinted widgets and the Lock Screen keep only how opaque a pixel is. So the skin becomes solid and
everything painted nearly black (pupils, rings round the eyes, mouth, nostrils) becomes a hole; the
glints in the pupils stay. Nothing is redrawn. Only asleep, the seam where the painted lids meet and
the inner edge of each eyeball are too soft to survive, so they are cut along the curves they follow.
"""
import json
from pathlib import Path

import numpy as np
from PIL import Image, ImageDraw, ImageFilter

ROOT = Path(__file__).resolve().parents[2]
SOURCE = ROOT / "App/Rim.xcassets"
TARGET = ROOT / "Widgets/Widgets.xcassets"

# In points of the uncut picture, of which the app keeps what lies right of 107.
LEFT = 107
# Middle and radii of an eyeball, the seam of its lids (from, bend, to), and its inner edge in radians.
EYES = [
    ((237.4, 38), (27, 31), ((205, 38), (230, 28.5), (264, 42)), (-1.25, 1.15)),
    ((392, 38), (28, 31), ((365, 42), (398, 28.5), (424, 38)), (np.pi - 1.15, np.pi + 1.25)),
]
SEAM, EDGE = 4.6, 3
SMOOTH = 4


def step(low, high, value):
    share = np.clip((value - low) / (high - low), 0, 1)
    return share * share * (3 - 2 * share)


def cuts(size):
    """How much stays of every pixel once the curves are cut out."""
    scale = 2 * SMOOTH
    picture = Image.new("L", (size[0] * SMOOTH, size[1] * SMOOTH), 255)
    draw = ImageDraw.Draw(picture)

    def cut(points, width):
        radius = width / 2 * scale
        for x, y in points:
            x, y = (x - LEFT) * scale, y * scale
            draw.ellipse((x - radius, y - radius, x + radius, y + radius), fill=0)

    for (x, y), (across, down), (start, bend, end), (first, last) in EYES:
        way = np.linspace(0, 1, 600)
        cut([tuple((1 - t) ** 2 * a + 2 * t * (1 - t) * b + t * t * c for a, b, c in zip(start, bend, end))
             for t in way], SEAM)
        cut([(x + across * np.cos(a), y + down * np.sin(a)) for a in np.linspace(first, last, 600)], EDGE)
    return np.asarray(picture.resize(size, Image.BOX)).astype(float) / 255


def make(name, is_asleep):
    source = SOURCE / f"{name}.imageset" / f"{name}@2x.png"
    picture = Image.open(source).convert("RGBA")
    # Fine dark lines are made darker first, or the nostrils and parts of the mouth would not be cut out.
    colour = picture.convert("RGB").filter(ImageFilter.UnsharpMask(1.6, 70, 0))
    pixels = np.dstack([np.asarray(colour), np.asarray(picture)[..., 3]]).astype(float)
    red, green, blue, alpha = (pixels[..., i] / 255 for i in range(4))
    light = 0.3 * red + 0.59 * green + 0.11 * blue
    row, column = np.mgrid[: pixels.shape[0], : pixels.shape[1]]
    x, y = column / 2 + LEFT, row / 2

    if is_asleep:
        # The green under the closed lids is as dark as the mouth, which lies lower.
        solid = np.where((y > 65) & (y < 90), step(0.13, 0.25, light), step(0.06, 0.12, light))
        solid *= cuts((pixels.shape[1], pixels.shape[0]))
    else:
        solid = step(0.13, 0.25, light)
        for middle, radius, _, _ in EYES:
            # The brown of the irises goes with the pupils, or no eye would be seen.
            eye = ((x - middle[0]) / (radius[0] + 2)) ** 2 + ((y - middle[1]) / (radius[1] + 2)) ** 2 < 1
            solid = np.where(eye, step(0.3, 0.5, light), solid)

    # White with an alpha of its own: `LA` is the smallest PNG that holds it.
    whole = np.full(alpha.shape, 255, dtype="uint8")
    picture = Image.fromarray(np.dstack([whole, (255 * alpha * solid).astype("uint8")]), "LA")
    folder = TARGET / f"{name}Mono.imageset"
    folder.mkdir(exist_ok=True)
    file = folder / f"{name}Mono@2x.png"
    picture.save(file, optimize=True)
    contents = {
        "images": [{"filename": file.name, "idiom": "universal", "scale": "2x"}],
        "info": {"author": "xcode", "version": 1},
    }
    (folder / "Contents.json").write_text(json.dumps(contents, indent=2) + "\n")
    print(file.name, picture.size, file.stat().st_size)


make("FrogEdgeOpen", is_asleep=False)
make("FrogEdgeAsleep", is_asleep=True)
