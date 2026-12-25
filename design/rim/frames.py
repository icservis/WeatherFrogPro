#!/usr/bin/env python3
"""Makes the frames in which the edge frog blinks and lifts a finger.

Usage: uv run --with pillow --with numpy --with scipy design/rim/frames.py

Every frame is FrogEdgeOpen.png, pixel for pixel, except where something moves:
- the eyes come from the half-open and the closed drawing of 2013. Only the eyes, because the nostrils
  and the mouth sit about a pixel apart in the three drawings and would twitch with every blink;
- the finger is bent by moving pixels smoothly about its knuckle, so nothing is torn and no gap opens.
"""
import json
from pathlib import Path

import numpy as np
from PIL import Image, ImageFilter
from scipy import ndimage

ROOT = Path(__file__).resolve().parents[2]
ORIGINALS = ROOT / "design/originals"
ASSETS = ROOT / "App/Assets.xcassets"
# Where the edge picture lies in the drawing at twice its size, as in cut-frog.py.
LEFT, WIDTH, HEIGHT = 214, 848, 256

# Both eyes in the edge picture: middle and half axes of a region that holds the eye in all three
# drawings and whose rim runs through skin that is alike in them, or through empty air.
EYES = [(262, 74, 68, 74), (568, 74, 68, 74)]
FEATHER = 5

# The finger that lifts: its knuckle, its tip, and how far the tip turns, in degrees.
KNUCKLE, TIP, TURN = (690, 180), (814, 236), -6
LEVELS = 5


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


def enlarged(name):
    """The drawing at twice its size and sharpened as the open one was, then cropped to the edge picture."""
    small = load(ORIGINALS / name)
    size = (small.shape[1] * 2, small.shape[0] * 2)
    big = np.dstack([np.asarray(Image.fromarray(small[..., i].astype("float32")).resize(size, Image.LANCZOS))
                     for i in range(4)])
    alpha = big[..., 3:].clip(0, 255)
    colour = np.where(alpha > 1, big[..., :3] * 255 / np.maximum(alpha, 1), 0).clip(0, 255).astype("uint8")
    sharp = np.asarray(Image.fromarray(colour).filter(ImageFilter.UnsharpMask(1.6, 70, 0))).astype(float)
    return np.dstack([sharp * alpha / 255, alpha])[:HEIGHT, LEFT:LEFT + WIDTH]


def with_eyes(still, other):
    y, x = np.mgrid[:HEIGHT, :WIDTH]
    share = np.zeros((HEIGHT, WIDTH))
    for cx, cy, rx, ry in EYES:
        inside = (1 - np.hypot((x - cx) / rx, (y - cy) / ry)) * min(rx, ry)
        share = np.maximum(share, np.clip(inside / FEATHER, 0, 1))
    share = (share * share * (3 - 2 * share))[..., None]
    return still * (1 - share) + other * share


def with_finger(still, lift):
    """Turns the pixels about the knuckle: none of the turn at the knuckle, all of it at the tip."""
    y, x = np.mgrid[:HEIGHT, :WIDTH].astype(float)
    along = np.subtract(TIP, KNUCKLE)
    length = np.hypot(*along)
    dx, dy = x - KNUCKLE[0], y - KNUCKLE[1]
    share = np.clip((dx * along[0] + dy * along[1]) / length ** 2, 0, 1)
    angle = -np.radians(TURN) * lift * share * share * (3 - 2 * share)
    source_x = KNUCKLE[0] + dx * np.cos(angle) - dy * np.sin(angle)
    source_y = KNUCKLE[1] + dx * np.sin(angle) + dy * np.cos(angle)
    bent = np.dstack([ndimage.map_coordinates(still[..., i], [source_y, source_x], order=3, prefilter=True)
                      for i in range(4)]).clip(0, 255)
    bent[..., :3] = np.minimum(bent[..., :3], bent[..., 3:])
    return np.where((angle == 0)[..., None], still, bent)


def main():
    still = load(ROOT / "App/Rim.xcassets/FrogEdgeOpen.imageset/FrogEdgeOpen@2x.png")
    save(with_eyes(still, enlarged("frog-mid@2x.png")), "FrogEdgeHalf")
    save(with_eyes(still, enlarged("frog-close@2x.png")), "FrogEdgeClosed")
    for level in range(1, LEVELS + 1):
        save(with_finger(still, level / LEVELS), f"FrogEdgeFinger{level}")


if __name__ == "__main__":
    main()
