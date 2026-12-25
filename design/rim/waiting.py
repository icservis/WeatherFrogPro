#!/usr/bin/env python3
"""Cuts the waiting frog of the app into layers, so that he can drum his fingers and blink.

Usage: uv run --with pillow --with numpy --with scipy design/rim/waiting.py

The study in ../frog-animation-prototype already freed the four fingers, rebuilt the rim of the watch
behind them and fitted the painted lids of the branch frog (source/waiting.py). It worked on the
largest original. This brings its layers onto the picture the app shows, which stays as it is
everywhere else: the red hands, the dial, the feet and the hand at his cheek are not touched. With all
fingers down the layers give that picture again, so that nothing jumps when the drumming starts or ends.
"""
import io

import numpy as np
from PIL import Image, ImageCms
from scipy import ndimage

from frames import ASSETS, ROOT, load, save

STUDY = ROOT / "design/frog-animation-prototype/img"
WIDTH, HEIGHT = 474, 653
# Where the app's picture lies in the large original (768 x 1024), found by comparing the two.
SCALE, LEFT, TOP = 1.21322, 90.483, 137.653

# Each finger: its corner in the large original, as in frogs.js, and as the study cut it: a point inside
# the palm and the way from there to the tip.
FINGERS = {
    "f1": ((312, 357), (430, 369), (-1, -0.05)),
    "f2": ((319, 369), (428, 379), (-1, 0.02)),
    "f3": ((357, 384), (446, 391), (-0.97, 0.22)),
    "f4": ((395, 395), (468, 402), (-0.9, 0.42)),
}
# Each eye: layer and its corner; middle, half axes and turn of the eye; the same eye of the branch
# frog, whose lids these are: middle, half axes and three points of the seam between the lids.
LIDS = [
    ("lidl", (157, 143), (212, 204), (51.5, 59.5), 0.27, (237.4, 38), (27, 31),
     [(209, 36.5), (230, 30.5), (264, 41.5)]),
    ("lidr", (365, 145), (413.5, 201), (48, 55.5), -0.25, (392, 38), (28, 31),
     [(365, 41.5), (398, 30.5), (421, 36.5)]),
]
HALF_OPEN = 0.45
# How far the layers at rest may be from the still picture, in steps of 255.
TOLERANCE = 3
# How far a finger may be from its own colour where it touches the next one.
SEAM = 45


def grid():
    """The point of the large original under every pixel of the app's picture."""
    y, x = np.mgrid[:HEIGHT, :WIDTH].astype(float)
    return x * SCALE + LEFT, y * SCALE + TOP


def placed(name, corner=(0, 0)):
    x, y = grid()
    layer = load(STUDY / f"{name}.webp")
    # A little softer first, or the fine lines would flicker in the smaller picture.
    layer = ndimage.gaussian_filter(layer, (0.35, 0.35, 0))
    return np.dstack([ndimage.map_coordinates(layer[..., i], [y - corner[1], x - corner[0]], order=1)
                      for i in range(4)])


def app_picture():
    """In its own Adobe RGB, whose green sRGB cannot hold, and in sRGB like the layers of the study."""
    picture = Image.open(ASSETS / "WaitingFrog.imageset/waiting-frog@2x.png")
    profile = picture.info["icc_profile"]
    pixels = np.asarray(picture).astype(float)
    alpha = pixels[..., 3:]
    in_srgb = converted(pixels[..., :3], profile, None)
    return np.dstack([pixels[..., :3] * alpha / 255, alpha]), np.dstack([in_srgb * alpha / 255, alpha]), profile


def converted(colour, source, target):
    """Colours, not multiplied by alpha, from one profile to another. None is sRGB."""
    source, target = (ImageCms.ImageCmsProfile(io.BytesIO(profile)) if profile else ImageCms.createProfile("sRGB")
                      for profile in (source, target))
    colour = Image.fromarray(colour.round().clip(0, 255).astype("uint8"))
    return np.asarray(ImageCms.profileToProfile(colour, source, target)).astype(float)


def opening(eye, share):
    """How much of the lid is left when the eye is open by `share`: 0 in the gap between the lids."""
    _, _, (cx, cy), (rx, ry), turn, (bx, by), (brx, bry), seam = eye
    x, y = grid()
    dx, dy = x - cx, y - cy
    u = bx + (dx * np.cos(turn) + dy * np.sin(turn)) / rx * brx
    v = by + (-dx * np.sin(turn) + dy * np.cos(turn)) / ry * bry
    middle = np.polyval(np.polyfit(*zip(*seam), 2), u)
    half = np.sqrt(np.clip(1 - ((u - bx) / brx) ** 2, 0, 1)) * bry
    upper = middle + (np.minimum(by - half, middle) - middle) * share
    lower = middle + (np.maximum(by + half, middle) - middle) * share
    # From the branch frog's measure back to pixels, for an edge one pixel wide.
    depth = np.minimum(v - upper, lower - v) * ry / bry / SCALE
    return depth


def with_gap(lid, depth):
    """The lid with its gap, and the dark line along the gap that the painted half-open lids have."""
    lid = lid * (1 - np.clip(depth + 0.5, 0, 1))[..., None]
    line = np.clip(1.1 - np.abs(depth + 0.6), 0, 1) * 0.55 * lid[..., 3] / 255
    lid[..., :3] *= (1 - line)[..., None]
    return lid


def evened(fill, still, hole):
    """Shifts the colours of the fill until they meet the picture all around the hole, so no patch shows."""
    ring = ndimage.binary_dilation(hole, iterations=2) & ~hole
    # Not from the hand's own orange or the red tip of the watch hand: their colour would run into the grey.
    is_warm = (still[..., 0] - still[..., 2] > 25) & (still[..., 0] > still[..., 1] + 4)
    is_warm = ndimage.binary_dilation(is_warm, iterations=2)
    hole = hole | (ring & is_warm)
    ring &= ~is_warm
    off = np.where(ring[..., None], still[..., :3] - fill[..., :3], 0)
    for _ in range(3000):
        spread = np.stack([ndimage.uniform_filter(off[..., i], 3) for i in range(3)], -1)
        off = np.where(hole[..., None], spread, off)
    return fill[..., :3] + off


def beyond_palm(name):
    """From 0 in the palm, which stays, to 1 where the finger alone covers what is behind."""
    _, (px, py), (dx, dy) = FINGERS[name]
    x, y = grid()
    return (((x - px) * dx + (y - py) * dy) / np.hypot(dx, dy) - 9).clip(0, 7) / 7


def gaps(shares, near, still, fill):
    """For each finger, how far the picture behind it has to be carried on: under the finger, and in the pixels
    around it that are warmer or darker than the fill, which are its edge. On the dial the dark ones are its marks,
    which stay."""
    is_warm = still[..., 0] - still[..., 2] > 8
    x, y = grid()
    is_dark = ((fill - still[..., :3]).min(2) > TOLERANCE) & (np.hypot(x - 355.5, y - 627) > 200)
    is_covered = [(share > 0.9) | ((share > 0.02) & (is_warm | is_dark)) for share in shares]
    distances = [ndimage.distance_transform_edt(~covered) for covered in is_covered]
    nearest = np.argmin(distances, axis=0)
    return [np.where(covered | (near & (is_warm | is_dark) & (nearest == number)), beyond_palm(name), 0)
            for number, (name, covered) in enumerate(zip(FINGERS, is_covered))]


def seen_through(still, shares, fill):
    """The fill, lightened where the still picture shows something lighter through the outermost edge of a finger.
    The fingers hold little blue, so whatever is bluer there than the fill lies behind them."""
    share = np.max(shares, axis=0)
    lighter = (still[..., 2] - fill[..., 2]).clip(0, 60) * (1 - share / 0.3).clip(0, 1)
    return (fill + lighter[..., None]).clip(0, 255)


def beyond_srgb(colour):
    """How far a colour in Adobe RGB lies outside sRGB, where a screen without wide colour cuts it off."""
    linear = (colour / 255).clip(0, 1) ** 2.2
    red, green, blue = (linear[..., i] for i in range(3))
    in_srgb = np.stack([1.3984 * red - 0.3984 * green, green, -0.0429 * green + 1.0429 * blue], -1)
    return np.maximum(-in_srgb, in_srgb - 1).max(-1).clip(0)


def lifted_off(share, gap, still, under, seam, own_colour):
    """The finger that gives the still picture again when it lies on `under`, to within `TOLERANCE`.
    Where its share of a pixel is too small for that, it gets the smallest one that is enough. In the seam
    between two fingers it keeps close to its own colour instead, or it would take a bit of the other along."""
    below = under[..., :3]
    wanted = below.clip(still[..., :3] - TOLERANCE, still[..., :3] + TOLERANCE)
    above = wanted - below
    enough = np.maximum(above / np.maximum(255 - below, 1), -above / np.maximum(below, 1)).max(2)
    enough = np.where((gap > 0) & ~seam, enough, 0)
    share = np.maximum(share, enough).clip(0, 1)
    allowed = beyond_srgb(still[..., :3]) + 0.004
    for _ in range(50):
        share = np.ceil(share * 255) / 255
        target = np.where(share[..., None] > 0.6, still[..., :3], wanted)
        colour = (target - (1 - share[..., None]) * below).clip(0, share[..., None] * 255)
        is_cut = beyond_srgb(colour / np.maximum(share[..., None], 0.01)) > allowed
        # More of the finger, and with it a milder colour, until every screen can show it.
        share = np.where(is_cut & (share > 0) & (gap > 0) & ~seam, share + 0.02, share).clip(0, 1)
    share = share[..., None]
    own = np.clip(colour, (own_colour - SEAM) * share, (own_colour + SEAM) * share)
    return np.dstack([np.where(seam[..., None], own, colour), share * 255])


def covering(lid, eye, still):
    """The lid drawn out over the last pixels of the eye that it leaves bare, up to the finger on its rim."""
    _, _, (cx, cy), (rx, ry), turn, *_ = eye
    x, y = grid()
    dx, dy = x - cx, y - cy
    distance = np.hypot((dx * np.cos(turn) + dy * np.sin(turn)) / rx, (-dx * np.sin(turn) + dy * np.cos(turn)) / ry)
    red, green, blue = (still[..., i] for i in range(3))
    is_warm = (red > 110) & (red - blue > 22) & (red > green + 4)
    is_finger = is_warm & ((np.hypot(x - 154.5, y - 233) < 15) | ((x < 161) & (y > 240)) | (y > 252))
    finger = ndimage.gaussian_filter(is_finger.astype(float), 0.5)
    is_skin = (green > red + 14) & (green > blue + 40)
    bare = (distance < 1.12) & ~is_skin & (still[..., 3] > 0)
    parts, _ = ndimage.label(ndimage.binary_opening(bare & ~is_finger, iterations=1))
    middle = parts[int((cy - TOP) / SCALE), int((cx - LEFT) / SCALE)]
    bare = ndimage.binary_dilation(parts == middle, iterations=1) & (distance < 1.16)

    solid = (lid[..., 3:] > 200).astype(float)
    weight = ndimage.gaussian_filter(solid, (2, 2, 0))
    drawn_out = ndimage.gaussian_filter(lid[..., :3] / np.maximum(lid[..., 3:], 1) * 255 * solid, (2, 2, 0))
    drawn_out = np.where(weight > 1e-4, drawn_out / np.maximum(weight, 1e-4), 0)
    colour = np.where(solid > 0, lid[..., :3] / np.maximum(lid[..., 3:], 1) * 255, drawn_out)
    share = np.maximum(lid[..., 3] / 255, ndimage.gaussian_filter(bare.astype(float), 0.4))
    share = share * (1 - finger) * still[..., 3] / 255 * (weight[..., 0] > 1e-4)
    return np.dstack([colour * share[..., None], share * 255])


def main():
    still, still_srgb, profile = app_picture()
    study = [placed(name, corner) for name, (corner, *_) in FINGERS.items()]
    shares = [finger[..., 3] / 255 for finger in study]
    colours = [converted(finger[..., :3] / np.maximum(finger[..., 3:], 1) * 255, None, profile) for finger in study]
    palms = [beyond_palm(name) == 0 for name in FINGERS]
    x, y = grid()
    covered = np.max(shares, axis=0) > 0.01
    # The red hand and the mark beside it begin right next to the last finger, and stay.
    near = ndimage.binary_dilation(covered & ~np.all(palms, axis=0), iterations=4)
    near &= ~((x > 426) & (y > 430) & ~covered)
    fill = converted(evened(placed("watch"), still_srgb, near), None, profile)
    each = gaps(shares, near, still, fill)
    shares = [np.where(((own > 0) | in_palm) & (still[..., 3] == 255), share, 0)
              for share, own, in_palm in zip(shares, each, palms)]
    # The light in the narrow gaps between two fingers belongs to the watch.
    is_light = (still_srgb[..., 0] - still_srgb[..., 2] < 60) & (still[..., 2] > fill[..., 2] + 10)
    is_light &= (x > 400) & (y > 392) & (y < 420)
    each = [np.where(is_light, 0, own) for own in each]
    shares = [np.where(is_light, 0, share) for share in shares]
    gap = np.max(each, axis=0)
    behind = seen_through(still, shares, fill)
    base = still.copy()
    base[..., :3] += (behind - still[..., :3]) * gap[..., None]
    # Beside the fingers no more than the eye can miss.
    beside = near & (gap == 0) & (np.min(palms, axis=0) == 0) & (still[..., 3] == 255)
    close = fill.clip(still[..., :3] - TOLERANCE, still[..., :3] + TOLERANCE)
    base[..., :3] = np.where(beside[..., None], close, base[..., :3])
    save(base, "FrogWaitingBase", profile)
    touching = [np.zeros_like(gap, bool) for _ in shares]
    is_orange = (still_srgb[..., 0] - still_srgb[..., 2] > 110) & (still_srgb[..., 0] > still_srgb[..., 1] + 4)
    for lower in range(3):
        lies_near = [ndimage.binary_dilation(share > 0.05, np.ones((3, 3))) for share in shares[lower:lower + 2]]
        seam = is_orange & lies_near[0] & lies_near[1] & (gap > 0)
        touching[lower] |= seam
        touching[lower + 1] |= seam
        # One of the two closes the seam, so that nothing behind them shines through.
        both = (shares[lower] + shares[lower + 1]).clip(0, 1)
        is_lower = shares[lower] > shares[lower + 1]
        shares[lower] = np.where(seam & is_lower, both, shares[lower])
        shares[lower + 1] = np.where(seam & ~is_lower & (both > 0.6), 1, shares[lower + 1])
    rest = base
    for number, layer in enumerate(zip(shares, each, touching, colours), 1):
        share, own, seam, colour = layer
        finger = lifted_off(share, own, still, rest, seam, colour)
        save(finger, f"FrogWaitingFinger{number}", profile)
        rest = finger + rest * (1 - finger[..., 3:] / 255)

    lids = [covering(placed(eye[0], eye[1]), eye, still_srgb) for eye in LIDS]
    save(sum(lids), "FrogWaitingLidsClosed")
    save(sum(with_gap(lid, opening(eye, HALF_OPEN)) for lid, eye in zip(lids, LIDS)), "FrogWaitingLidsHalf")

    off = np.abs(rest - still).max(2)
    print("fingers down against the app's picture: mean", off.mean().round(3), "largest", off.max().round(),
          "pixels off by more than 24:", int((off > 24).sum()))


if __name__ == "__main__":
    main()
