"""The 2013 drawings of the branch frog, sharp at three times their size.

No larger drawing of him exists than 640 x 173, one pixel to a point of the edge picture. A screen with three
pixels to a point needs more. Nothing is redrawn and no model guesses anything: of all large pictures that give
the drawing again when they are scaled down, the one is sought whose areas of colour are the calmest, so that
its edges come out steep (total variation). Then every outline is smoothed along itself, and the steps of the
small drawing go. `cut-frog.py` and `frames.py` take all their pictures from here, and `icon.py` enlarges the icon's frog the
same way.
"""
import json
from functools import lru_cache
from pathlib import Path

import numpy as np
from PIL import Image
from scipy import ndimage

ROOT = Path(__file__).resolve().parents[2]
ORIGINALS = ROOT / "design/originals"

# Pixels to a point of the sharpest picture. The others are made smaller from it.
MOST = 3
# The part of the drawing that is worked on, in points: all that the edge picture shows, with air around it.
LEFT, WIDTH, HEIGHT = 96, 448, 140
# Neighbours whose difference is smoothed, and how much each counts. Eight ways and more, or slanted edges
# would come out ragged.
AROUND = [((0, 1), 1.0), ((1, 0), 1.0), ((1, 1), 0.7), ((1, -1), 0.7),
          ((1, 2), 0.35), ((2, 1), 0.35), ((1, -2), 0.35), ((2, -1), 0.35)]


def read(path):
    """Colours multiplied by their alpha, so that averages near an edge stay clean."""
    return premultiplied(np.asarray(Image.open(path).convert("RGBA")).astype(float))


def premultiplied(pixels):
    result = pixels.copy()
    result[..., :3] *= result[..., 3:] / 255
    return result


def straight(pixels):
    alpha = pixels[..., 3:].clip(0, 255)
    colour = np.where(alpha > 0.5, pixels[..., :3] * 255 / np.maximum(alpha, 1e-6), 0)
    return np.dstack([colour.clip(0, 255), alpha])


def possible(pixels):
    """No colour brighter than its alpha, nothing below black or above white."""
    pixels = pixels.clip(0, 255)
    pixels[..., :3] = np.minimum(pixels[..., :3], pixels[..., 3:])
    return pixels.astype(np.float32)


def resized(pixels, size, how):
    return np.dstack([np.asarray(Image.fromarray(pixels[..., i].astype("float32")).resize(size, how))
                      for i in range(4)]).astype(np.float32)


def scaled_down(pixels, factor):
    height, width, channels = pixels.shape
    return pixels.reshape(height // factor, factor, width // factor, factor, channels).mean((1, 3))


def towards(large, small, share):
    """A step towards a large picture that gives `small` again when it is scaled down."""
    missing = small - scaled_down(large, large.shape[0] // small.shape[0])
    return possible(large + share * resized(missing, (large.shape[1], large.shape[0]), Image.BICUBIC))


def calming(pixels, soft):
    """The way to less total variation, over all four channels as one, so that their edges stay together."""
    height, width = pixels.shape[:2]
    around = np.pad(pixels, ((2, 2), (2, 2), (0, 0)), "edge")
    total = np.zeros_like(pixels)
    for (down, right), weight in AROUND:
        difference = around[2 + down:2 + down + height, 2 + right:2 + right + width] - pixels
        length = np.hypot(down, right)
        squared = np.einsum("ijk,ijk->ij", difference, difference) / np.float32(length ** 2)
        difference *= (np.float32(weight / length) / np.sqrt(squared + np.float32(soft ** 2)))[..., None]
        total += difference
        back = np.pad(difference, ((2, 2), (2, 2), (0, 0)))
        total -= back[2 - down:2 - down + height, 2 - right:2 - right + width]
    return total * np.float32(2 / sum(weight for _, weight in AROUND))


def along_the_outlines(pixels, length=1.2):
    """Mixes every pixel with its two neighbours along the outline it lies on, never with those across it."""
    y, x = np.mgrid[:pixels.shape[0], :pixels.shape[1]].astype(np.float32)
    slope_x = ndimage.gaussian_filter(pixels, (0.7, 0.7, 0), order=(0, 1, 0))
    slope_y = ndimage.gaussian_filter(pixels, (0.7, 0.7, 0), order=(1, 0, 0))
    xx, yy, xy = (ndimage.gaussian_filter((a * b).sum(2), 1.6)
                  for a, b in ((slope_x, slope_x), (slope_y, slope_y), (slope_x, slope_y)))
    # A quarter turn from the way in which the picture changes most.
    angle = 0.5 * np.arctan2(2 * xy, xx - yy) + np.pi / 2
    step_x, step_y = np.cos(angle) * length, np.sin(angle) * length
    ahead, behind = (
        np.dstack([ndimage.map_coordinates(pixels[..., i], [y + side * step_y, x + side * step_x],
                                           order=3, mode="nearest") for i in range(4)])
        for side in (1, -1))
    return possible(0.5 * pixels + 0.25 * (ahead + behind))


# Beside both cheeks a trace of the white background that the drawing once had is left: a faint glow and
# whitish pixels along the outline, seen on a dark sky. In points of the drawing, from and to.
GHOSTS = [((211.5, 224.5), (65, 79.5)), ((410.5, 422), (67, 79))]


def without_white_rim(pixels):
    """In the two places, what is not yet solid and not green: the faint of it goes, and the rest of it takes
    the colour of the nearest solid skin, so that the outline keeps its shape. `pixels` are premultiplied."""
    plain = straight(pixels)
    red, green, blue, alpha = (plain[..., i] for i in range(4))
    pale = np.zeros(alpha.shape, bool)
    for (left, right), (top, bottom) in GHOSTS:
        pale[int(top):round(bottom), int(left):round(right)] = True
    pale &= (alpha > 0) & (alpha < 250) & (green - np.minimum(red, blue) <= 99)
    _, (y, x) = ndimage.distance_transform_edt(alpha < 250, return_indices=True)
    plain[..., :3] = np.where(pale[..., None], plain[y, x, :3], plain[..., :3])
    plain[..., 3] = np.where(pale & (alpha <= 50), 0, alpha)
    return premultiplied(plain).astype(np.float32)


def sharpened(small, factor):
    """`small` at `factor` times its size, its edges steep."""
    height, width = small.shape[:2]
    large = possible(resized(small, (width * factor, height * factor), Image.BICUBIC))
    steps = 250
    for step in range(steps):
        large = large + np.float32(2.2 * (1 - 0.7 * step / steps)) * calming(large, soft=6.0)
        large = towards(large, small, 0.8)
    for _ in range(3):
        large = towards(along_the_outlines(large), small, 0.5)
    return large


@lru_cache
def rebuilt(name):
    """The part of an original drawing that is worked on, at `MOST` pixels to a point."""
    return sharpened(without_white_rim(read(ORIGINALS / name))[:HEIGHT, LEFT:LEFT + WIDTH], MOST)


def drawing(name, scale):
    """The whole drawing at `scale` pixels to a point, of which only the part above is filled."""
    size = Image.open(ORIGINALS / name).size
    whole = np.zeros((size[1] * MOST, size[0] * MOST, 4), np.float32)
    large = rebuilt(name)
    whole[:large.shape[0], LEFT * MOST:LEFT * MOST + large.shape[1]] = large
    if scale == MOST:
        return whole
    return possible(resized(whole, (size[0] * scale, size[1] * scale), Image.LANCZOS))


def write(pixels, asset, scales, catalogue, profile=None):
    """One imageset with a picture for each scale. `pixels` is a function of the scale."""
    folder = ROOT / "App" / f"{catalogue}.xcassets" / f"{asset}.imageset"
    folder.mkdir(exist_ok=True)
    images = []
    for scale in scales:
        file = folder / f"{asset}@{scale}x.png"
        picture = Image.fromarray(pixels(scale).round().clip(0, 255).astype("uint8"))
        picture.save(file, optimize=True, icc_profile=profile)
        images.append({"filename": file.name, "idiom": "universal", "scale": f"{scale}x"})
        print(file.name, picture.size, file.stat().st_size)
    contents = {"images": images, "info": {"author": "xcode", "version": 1}}
    (folder / "Contents.json").write_text(json.dumps(contents, indent=2) + "\n")
