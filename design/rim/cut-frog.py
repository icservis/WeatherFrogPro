#!/usr/bin/env python3
"""Cuts the original branch frog off its log, so that it can hold the edge of the forecast sheet.

Usage: uv run --with pillow --with numpy --with scipy design/rim/cut-frog.py

Reads the owner's frog, made larger by `enlarge.py`, and writes the two pictures of the app, each for
screens with two and with three pixels to a point, and the smaller ones once more for the widgets. Nothing is redrawn: pixels are kept, faded at the rim
of the cut, or, along the chin, repeated downwards where the log had covered them.
"""
import numpy as np
from scipy import ndimage

from enlarge import drawing, straight, write

# The part of the drawing that is kept, in points. The app places the frog by these numbers: a picture of
# 424 x 128 pt whose chin rests 93.5 pt below its top.
LEFT, WIDTH, HEIGHT = 107, 424, 128
CHIN_LEFT, CHIN_RIGHT, CHIN_TOP, CHIN_END = 226, 417, 86, 95
# Where a speck of the log touches the outermost knuckle of each hand. In points of the drawing, from and to.
SPECKS = [((139.5, 144), (83.5, 90)), ((489.5, 494), (83.5, 90))]
SCALES = (2, 3)


def cut(name, scale):
    pixels = straight(drawing(name, scale))
    red, green, blue, alpha = (pixels[..., i] for i in range(4))
    y, x = np.mgrid[: pixels.shape[0], : pixels.shape[1]] / scale

    is_green = (green > red * 1.12) & (green > blue * 1.12) & (alpha > 40) & (green > 35)
    head = (y < 88) & (x > 202) & (x < 433) & (alpha > 8)
    chin = (y >= 85) & (y < 96) & (x > 223) & (x < 418) & (green > red * 0.97) & (alpha > 40) & (green > 60)
    arms = is_green & (x > 102.5) & (x < 537.5) & (y < 131)

    # Fingers are orange inside a green outline, so the holes belong to the frog. The steps are as wide as
    # one and a half and as half a point, however many pixels a point has.
    frog = ndimage.binary_closing(arms | head | chin, iterations=int(1.5 * scale))
    for (left, right), (top, bottom) in SPECKS:
        frog &= ~((x >= left) & (x < right) & (y >= top) & (y < bottom) & (red > green))
    frog = ndimage.binary_fill_holes(frog)
    parts, count = ndimage.label(frog)
    sizes = ndimage.sum(frog, parts, range(1, count + 1))
    frog = ndimage.binary_opening(parts == 1 + int(np.argmax(sizes)), iterations=scale // 2)

    # The log was painted over the lowest rows of the chin, a little differently in each picture.
    # Colour is carried down from just above to one straight line, the same for both.
    for column in range(CHIN_LEFT * scale, CHIN_RIGHT * scale):
        for row in range(CHIN_TOP * scale, CHIN_END * scale):
            if not frog[row, column] and frog[row - 1, column]:
                pixels[row, column] = pixels[row - 1, column]
                frog[row, column] = True
    frog[CHIN_END * scale:, CHIN_LEFT * scale:CHIN_RIGHT * scale] = False

    rim = np.clip(ndimage.gaussian_filter(frog.astype(float), 0.45 * scale) * 1.25 - 0.12, 0, 1)
    pixels[..., 3] *= rim
    return pixels[: HEIGHT * scale, LEFT * scale:(LEFT + WIDTH) * scale]


def main():
    for name, asset in (("frog-open@2x.png", "FrogEdgeOpen"), ("frog-close@2x.png", "FrogEdgeAsleep")):
        write(lambda scale: cut(name, scale), asset, SCALES, "App/Rim")
        # A widget shows him at most 176 points wide, and iOS stops one that takes more than 30 MB.
        write(lambda scale: cut(name, scale), asset, SCALES[:1], "Widgets/WidgetFrog")


if __name__ == "__main__":
    main()
