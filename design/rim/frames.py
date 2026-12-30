#!/usr/bin/env python3
"""Makes the frames in which the edge frog blinks and lifts a finger.

Usage: uv run --with pillow --with numpy --with scipy design/rim/frames.py

Every frame is FrogEdgeOpen.png of the same scale, pixel for pixel, except where something moves:
- the eyes come from the half-open and the closed drawing of 2013. Only the eyes, because the nostrils
  and the mouth sit about a pixel apart in the three drawings and would twitch with every blink;
- the finger is bent by moving pixels smoothly about its knuckle, so nothing is torn and no gap opens.
"""
import json

import numpy as np
from PIL import Image
from scipy import ndimage

from enlarge import ROOT, drawing, read, straight, write

ASSETS = ROOT / "App/Assets.xcassets"
# The part of the drawing that is kept, in points, as in cut-frog.py.
LEFT, WIDTH, HEIGHT = 107, 424, 128

# Both eyes in the edge picture, in points: middle and half axes of a region that holds the eye in all
# three drawings and whose rim runs through skin that is alike in them, or through empty air.
EYES = [(131, 37, 34, 37), (284, 37, 34, 37)]
FEATHER = 2.5

# The finger that lifts: its knuckle and its tip in points, and how far the tip turns, in degrees.
KNUCKLE, TIP, TURN = (345, 90), (407, 118), -6
LEVELS = 5
SCALES = (2, 3)


def load(path):
    """Colours multiplied by their alpha, so that averages near an edge stay clean."""
    pixels = np.asarray(Image.open(path).convert("RGBA")).astype(float)
    pixels[..., :3] *= pixels[..., 3:] / 255
    return pixels


def save(pixels, asset, profile=None):
    alpha = pixels[..., 3:].clip(0, 255)
    colour = np.where(alpha > 0, pixels[..., :3] * 255 / np.maximum(alpha, 1), 0)
    folder = ASSETS / f"{asset}.imageset"
    folder.mkdir(exist_ok=True)
    picture = Image.fromarray(np.dstack([colour, alpha]).round().clip(0, 255).astype("uint8"))
    picture.save(folder / f"{asset}@2x.png", optimize=True, icc_profile=profile)
    contents = {
        "images": [{"filename": f"{asset}@2x.png", "idiom": "universal", "scale": "2x"}],
        "info": {"author": "xcode", "version": 1},
    }
    (folder / "Contents.json").write_text(json.dumps(contents, indent=2) + "\n")


def eyes_of(name, scale):
    """The drawing of 2013 with these eyes, cut to the edge picture like the open one."""
    return drawing(name, scale)[: HEIGHT * scale, LEFT * scale:(LEFT + WIDTH) * scale]


def with_eyes(still, other, scale):
    y, x = np.mgrid[: still.shape[0], : still.shape[1]] / scale
    share = np.zeros(still.shape[:2])
    for cx, cy, rx, ry in EYES:
        inside = (1 - np.hypot((x - cx) / rx, (y - cy) / ry)) * min(rx, ry)
        share = np.maximum(share, np.clip(inside / FEATHER, 0, 1))
    share = (share * share * (3 - 2 * share))[..., None]
    return still * (1 - share) + other * share


def with_finger(still, lift, scale):
    """Turns the pixels about the knuckle: none of the turn at the knuckle, all of it at the tip."""
    y, x = np.mgrid[: still.shape[0], : still.shape[1]].astype(float)
    knuckle = np.multiply(KNUCKLE, scale)
    along = np.subtract(TIP, KNUCKLE) * scale
    length = np.hypot(*along)
    dx, dy = x - knuckle[0], y - knuckle[1]
    share = np.clip((dx * along[0] + dy * along[1]) / length ** 2, 0, 1)
    angle = -np.radians(TURN) * lift * share * share * (3 - 2 * share)
    source_x = knuckle[0] + dx * np.cos(angle) - dy * np.sin(angle)
    source_y = knuckle[1] + dx * np.sin(angle) + dy * np.cos(angle)
    bent = np.dstack([ndimage.map_coordinates(still[..., i], [source_y, source_x], order=3, prefilter=True)
                      for i in range(4)]).clip(0, 255)
    bent[..., :3] = np.minimum(bent[..., :3], bent[..., 3:])
    return np.where((angle == 0)[..., None], still, bent)


def main():
    def still(scale):
        return read(ROOT / f"App/Rim.xcassets/FrogEdgeOpen.imageset/FrogEdgeOpen@{scale}x.png")

    for name, asset in (("frog-mid@2x.png", "FrogEdgeHalf"), ("frog-close@2x.png", "FrogEdgeClosed")):
        write(lambda scale: straight(with_eyes(still(scale), eyes_of(name, scale), scale)), asset, SCALES, "App/Assets")
    for level in range(1, LEVELS + 1):
        write(lambda scale: straight(with_finger(still(scale), level / LEVELS, scale)),
              f"FrogEdgeFinger{level}", SCALES, "App/Assets")


if __name__ == "__main__":
    main()
