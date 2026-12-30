# /// script
# requires-python = ">=3.11"
# dependencies = ["pillow"]
# ///
"""Puts the app into Apple's own iPhone and iPad: the pictures and films that the pages show.

    uv run scripts/devices.py <Store/Pictures> <folder with films> [today days places night ipad]

Apple's frames ("Product Bezels") stay out of this public repository. Only finished pictures of the app on a device go
in. Apple wants the device as it is: whole, upright, without a shadow, and nothing on top of it. So on the page only the
screen moves. No picture with Apple's map belongs here.

A film is a recording of the app in the iOS simulator (`xcrun simctl io <device> recordVideo --mask=ignored`) named
`today-en.mov`, `night-cs.mov` and so on. `CUTS` says which seconds of it are used, so a new film needs new numbers.

The page says that the weather on the screens is real. The iPad pictures now in `Store/Pictures/Clean` show made-up weather,
so `ipad` is only made when it is asked for, and then with real ones.
"""

import subprocess
import sys
import tempfile
from concurrent.futures import ThreadPoolExecutor
from pathlib import Path

from PIL import Image, ImageDraw

OUT = Path(__file__).parent.parent / "src/assets/app"
if len(sys.argv) < 3:
    sys.exit(__doc__)
STORE, FILMS = Path(sys.argv[1]), Path(sys.argv[2])
WANTED = sys.argv[3:]
LANGS = ("en", "cs")

# The frame, the part of it that is drawn, its opening in it, and how wide it goes to the site. The same numbers in
# relation to each other stand in `styles/device.css`.
PHONE = (STORE / "Frames/iphone-silver.png", (24, 21, 1326, 2738), (72, 69, 1206, 2622), 760)
PAD = (STORE / "Frames/ipad-silver.png", (28, 34, 2273, 2966), (118, 124, 2064, 2752), 1160)

# Name: seconds of the film to use. It begins and ends in the same moment, over which it fades.
CUTS = {
    "today": {"en": (2.5, 9.6), "cs": (2.5, 9.6)},
    "days": {"en": (6.2, 15.2), "cs": (6.6, 14.4)},
    "places": {"en": (0.6, 9.4), "cs": (0.6, 9.4)},
    "night": {"en": (1.3, 10.6), "cs": (1.2, 11.2)},
}
FADE = 0.45
PAD_PAGES = {"blue": "ipad-today-light", "gold": "ipad-places-light", "chart": "ipad-chart-light"}


def report(path):
    print(f"{path.stat().st_size / 1024:6.0f} KB  {path.name}")


def on_device(screen, device):
    frame, drawn, (x, y, w, h), width = device
    whole = Image.open(frame).convert("RGBA")
    page = Image.new("RGBA", whole.size)
    # Under the corners of the opening the frame is thin: nothing of the screen may look out behind it.
    page.paste(screen.convert("RGB").resize((w, h), Image.LANCZOS), (x, y))
    outside = Image.new("L", whole.size, 0)
    outside.paste(rounded((w, h), 186 if device is PHONE else 60), (x, y))
    page.putalpha(outside)
    page.alpha_composite(whole)
    page = page.crop(drawn)
    return page.resize((width, round(page.height * width / page.width)), Image.LANCZOS)


def rounded(size, radius):
    mask = Image.new("L", size, 0)
    ImageDraw.Draw(mask).rounded_rectangle((0, 0, size[0] - 1, size[1] - 1), radius - 14, fill=255)
    return mask


def ffmpeg(*words):
    subprocess.run(["ffmpeg", "-v", "error", "-y", *map(str, words)], check=True)


def film(name, lang, folder):
    source = FILMS / f"{name}-{lang}.mov"
    if not source.exists():
        return print(f"missing  {source.name}")
    start, end = CUTS[name][lang]
    long = end - start
    x, y, w, h = PHONE[2]
    cover = folder / "cover.png"
    Image.open(PHONE[0]).convert("RGBA").crop((x, y, x + w, y + h)).save(cover)
    loop = (
        # The simulator records nothing while nothing moves, so the frames are made even before anything is cut.
        f"[0]fps=30,tpad=stop_mode=clone:stop_duration=3,trim={start}:{end},setpts=PTS-STARTPTS,format=gbrp[f];[f][1]overlay=format=gbrp,split[a][b];"
        f"[a]trim={FADE},setpts=PTS-STARTPTS[main];[b]trim=0:{FADE},setpts=PTS-STARTPTS[again];"
        f"[main][again]xfade=duration={FADE}:offset={long - 2 * FADE}[v]"
    )
    whole = folder / "whole.mkv"
    ffmpeg("-i", source, "-i", cover, "-filter_complex", loop, "-map", "[v]", "-c:v", "libx264rgb", "-qp", 0, "-preset", "ultrafast", whole)
    # The first moment is the still picture, so nothing jumps when the film starts.
    still = folder / "still.png"
    ffmpeg("-i", whole, "-frames:v", 1, "-update", 1, still)
    picture = OUT / f"phone-{name}-{lang}.webp"
    on_device(Image.open(still), PHONE).save(picture, quality=82, method=6)
    report(picture)
    target = OUT / f"film-{name}-{lang}.mp4"
    ffmpeg(
        "-i", whole, "-vf", "scale=640:1392:flags=lanczos:out_color_matrix=bt709:out_range=tv,format=yuv420p",
        "-c:v", "libx264", "-preset", "slow", "-crf", 27, "-profile:v", "high", "-colorspace", "bt709",
        "-color_primaries", "bt709", "-color_trc", "iec61966-2-1", "-color_range", "tv", "-movflags", "+faststart", "-an", target,
    )
    report(target)


def pad(name, lang):
    path = STORE / f"Clean/{PAD_PAGES[name]}-{lang}.png"
    if not path.exists():
        return print(f"missing  {path.name}")
    picture = OUT / f"ipad-{name}-{lang}.webp"
    on_device(Image.open(path), PAD).save(picture, quality=80, method=6)
    report(picture)


def phone(name, lang):
    with tempfile.TemporaryDirectory() as folder:
        film(name, lang, Path(folder))


OUT.mkdir(parents=True, exist_ok=True)
with ThreadPoolExecutor(3) as pool:
    for lang in LANGS:
        for name in CUTS:
            if not WANTED or name in WANTED:
                pool.submit(phone, name, lang).add_done_callback(lambda job: job.result())
        for name in PAD_PAGES:
            if "ipad" in WANTED:
                pool.submit(pad, name, lang).add_done_callback(lambda job: job.result())
