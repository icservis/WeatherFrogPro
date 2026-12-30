"""The app's icon: the head of the sitting frog, sharp.

The head in the first icon was the drawing of 600 x 400 enlarged 3.35 times. Here it is enlarged the way of
`enlarge.py` and put back at the very same place. The cut of the icon, its alpha, stays as it is. The grey
picture of the tinted icon is made from the new one with the same tone curve as before.
"""
import io

import numpy as np
from PIL import Image, ImageCms
from scipy import ndimage

from enlarge import ORIGINALS, ROOT, sharpened

ASSETS = ROOT / "App/WeatherFrog.icon/Assets"
# Where the drawing lies in the icon: a pixel of it is SIZE times as far from the corner, then moved by SHIFT.
SIZE, SHIFT = 3.346, (-578.96, 187.39)
# The part of the drawing with the head, and pixels to one of it while it is enlarged.
LEFT, TOP, WIDTH, HEIGHT = 168, 32, 320, 224
FINE = 4
# The grey picture: the brightness of a Display P3 colour, then this curve.
BRIGHTNESS = (0.2290, 0.6917, 0.0793)
CURVE = ((0, 32, 64, 96, 128, 160, 192, 224, 255), (0, 13, 70, 125, 179, 207, 235, 245, 255))


def head(profile):
    """The part of the drawing with the head, in the colours of the icon, with no see-through pixels: what
    is not solid takes the colour next to it, as the icon has its own cut."""
    drawing = Image.open(ORIGINALS / "frog-sitting.png")
    colour = ImageCms.profileToProfile(
        drawing.convert("RGB"),
        ImageCms.ImageCmsProfile(io.BytesIO(drawing.info["icc_profile"])),
        ImageCms.ImageCmsProfile(io.BytesIO(profile)),
        renderingIntent=ImageCms.Intent.RELATIVE_COLORIMETRIC)
    solid = np.asarray(drawing.convert("RGBA"))[..., 3] >= 250
    _, (y, x) = ndimage.distance_transform_edt(~solid, return_indices=True)
    pixels = np.asarray(colour).astype(np.float32)[y, x]
    opaque = np.dstack([pixels, np.full(solid.shape, 255, np.float32)])
    return opaque[TOP:TOP + HEIGHT, LEFT:LEFT + WIDTH]


def replace_colour(name, colour):
    """New colours for a picture of the icon, wherever it shows anything."""
    picture = Image.open(ASSETS / name)
    old = np.asarray(picture.convert("RGBA")).astype(float)
    shown = old[..., 3:] > 0
    new = np.dstack([np.where(shown, colour, old[..., :3]), old[..., 3]])
    result = Image.fromarray(new.round().clip(0, 255).astype("uint8"))
    result.save(ASSETS / name, optimize=True, icc_profile=picture.info.get("icc_profile"))
    print(name, result.size, (ASSETS / name).stat().st_size)


def main():
    with Image.open(ASSETS / "frog.png") as icon:
        size, profile = icon.size, icon.info["icc_profile"]
    large = sharpened(head(profile), FINE)
    rows, columns = np.mgrid[:size[1], :size[0]] + 0.5
    at = [((rows - SHIFT[1]) / SIZE - TOP) * FINE - 0.5,
          ((columns - SHIFT[0]) / SIZE - LEFT) * FINE - 0.5]
    colour = np.dstack([ndimage.map_coordinates(large[..., i], at, order=3, mode="nearest")
                        for i in range(3)]).clip(0, 255)
    replace_colour("frog.png", colour)
    grey = np.interp(colour @ np.array(BRIGHTNESS), *CURVE)
    replace_colour("frog-grey.png", np.dstack([grey] * 3))


if __name__ == "__main__":
    main()
