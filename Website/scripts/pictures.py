# /// script
# requires-python = ">=3.11"
# dependencies = ["pillow"]
# ///
"""Makes the web pictures of the app from the clean ones.

    uv run scripts/pictures.py <folder with the clean pictures>

Only pictures without Apple's map belong on the site: the repository is public.
"""

import sys
from pathlib import Path

from PIL import Image

OUT = Path(__file__).parent.parent / "src/assets/app"

# Name on the site: (name of the source without language, width in pixels)
SHOTS = {
    "today-{}-light": ("iphone-today-light-{}", 804),
    "today-{}-dark": ("iphone-today-dark-{}", 804),
    "day-{}-light": ("iphone-days-light-{}", 804),
    "day-{}-dark": ("iphone-days-dark-{}", 804),
    "places-{}-light": ("iphone-places-light-{}", 804),
    "places-{}-dark": ("iphone-places-dark-{}", 804),
    "ipad-{}-light": ("ipad-today-light-{}", 1200),
    "ipad-{}-dark": ("ipad-today-dark-{}", 1200),
    "mac-{}-light": ("mac-today-light-{}", 2000),
    "mac-{}-dark": ("mac-today-dark-{}", 2000),
}

source = Path(sys.argv[1])
OUT.mkdir(parents=True, exist_ok=True)
for lang in ("en", "cs"):
    for name, (wanted, width) in SHOTS.items():
        path = source / f"{wanted.format(lang)}.png"
        if not path.exists():
            print(f"missing  {path.name}")
            continue
        picture = Image.open(path).convert("RGB")
        height = round(picture.height * width / picture.width)
        target = OUT / f"{name.format(lang)}.webp"
        picture.resize((width, height), Image.LANCZOS).save(target, quality=80, method=6)
        print(f"{target.stat().st_size / 1024:6.0f} KB  {target.name}  {width} x {height}")
