#!/usr/bin/env python3
"""Cuts the original branch frog off its log, so that it can hold the edge of the forecast sheet.

Usage: uv run --with pillow --with numpy --with scipy design/rim/cut-frog.py

Reads the owner's frog at twice its size (see ../frog-animation-prototype/source/layers.py) and
writes the two pictures of the app. Nothing is redrawn: pixels are kept, faded at the rim of the
cut, or, along the chin, repeated downwards where the log had covered them.
"""
from pathlib import Path

import numpy as np
from PIL import Image
from scipy import ndimage

ROOT = Path(__file__).resolve().parents[2]
SOURCE = ROOT / "design/frog-animation-prototype/img"
ASSETS = ROOT / "App/Assets.xcassets"

# The part of the source that is kept. The app places the frog by these numbers: a picture of
# 424 x 128 pt whose chin rests 93.5 pt below its top.
LEFT, WIDTH, HEIGHT = 214, 848, 256
CHIN_COLUMNS, CHIN_TOP, CHIN_END = slice(452, 834), 172, 190


def cut(name, asset):
    pixels = np.asarray(Image.open(SOURCE / name).convert("RGBA")).astype(float)
    red, green, blue, alpha = (pixels[..., i] for i in range(4))
    y, x = np.mgrid[: pixels.shape[0], : pixels.shape[1]]

    is_green = (green > red * 1.12) & (green > blue * 1.12) & (alpha > 40) & (green > 35)
    head = (y < 176) & (x > 404) & (x < 866) & (alpha > 8)
    chin = (y >= 170) & (y < 192) & (x > 446) & (x < 836) & (green > red * 0.97) & (alpha > 40) & (green > 60)
    arms = is_green & (x > 205) & (x < 1075) & (y < 262)

    # Fingers are orange inside a green outline, so the holes belong to the frog.
    frog = ndimage.binary_fill_holes(ndimage.binary_closing(arms | head | chin, iterations=3))
    parts, count = ndimage.label(frog)
    sizes = ndimage.sum(frog, parts, range(1, count + 1))
    frog = ndimage.binary_opening(parts == 1 + int(np.argmax(sizes)), iterations=1)

    # The log was painted over the lowest rows of the chin, a little differently in each picture.
    # Colour is carried down from just above to one straight line, the same for both.
    for column in range(CHIN_COLUMNS.start, CHIN_COLUMNS.stop):
        for row in range(CHIN_TOP, CHIN_END):
            if not frog[row, column] and frog[row - 1, column]:
                pixels[row, column] = pixels[row - 1, column]
                frog[row, column] = True
    frog[CHIN_END:, CHIN_COLUMNS] = False

    rim = np.clip(ndimage.gaussian_filter(frog.astype(float), 0.9) * 1.25 - 0.12, 0, 1)
    pixels[..., 3] *= rim
    picture = Image.fromarray(pixels.clip(0, 255).astype("uint8"))
    file = next((ASSETS / f"{asset}.imageset").glob("*.png"), ASSETS / f"{asset}.imageset" / f"{asset}@2x.png")
    picture.crop((LEFT, 0, LEFT + WIDTH, HEIGHT)).save(file, optimize=True)
    print(asset, picture.getbbox(), file.stat().st_size)


cut("open2.webp", "FrogEdgeOpen")
cut("close2.webp", "FrogEdgeAsleep")
