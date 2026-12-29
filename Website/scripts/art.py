# /// script
# requires-python = ">=3.11"
# dependencies = ["pillow", "numpy", "pillow-heif"]
# ///
"""Rebuilds every picture of the website from `raw/`: `uv run scripts/art.py`.

The frog is the original art, only cropped, scaled and compressed. It prints how far the layers are from the frames
they were cut from, and the size of every file.
"""

import io
import json
import re
from pathlib import Path

import numpy as np
import pillow_heif
from PIL import Image, ImageCms, ImageDraw, ImageFilter

pillow_heif.register_heif_opener()

ROOT = Path(__file__).resolve().parent.parent
RAW = ROOT / "raw"
ASSETS = ROOT / "src" / "assets"
PUBLIC = ROOT / "public"


def load(path: str) -> Image.Image:
    return Image.open(RAW / path).convert("RGBA")


def save(image: Image.Image, path: Path, **options) -> None:
    path.parent.mkdir(parents=True, exist_ok=True)
    image.save(path, **options)


def lossy(image: Image.Image, path: Path) -> None:
    """WebP that keeps the colour profile of the source. The RGB of what is fully transparent is thrown away."""
    profile = image.info.get("icc_profile")
    extra = {"icc_profile": profile} if profile else {}
    save(image, path, quality=88, alpha_quality=90, method=6, exact=False, **extra)


# MARK: The frog on the edge


def dilate(mask: np.ndarray, reach: int) -> np.ndarray:
    picture = Image.fromarray(mask.astype(np.uint8) * 255).filter(ImageFilter.MaxFilter(2 * reach + 1))
    return np.array(picture) > 0


def differs(one: np.ndarray, other: np.ndarray) -> np.ndarray:
    seen = (one[..., 3] > 0) | (other[..., 3] > 0)
    return seen & (one != other).any(axis=2)


def bounds(mask: np.ndarray, margin: int) -> tuple[int, int, int, int]:
    """The box around a mask with a margin, on even pixels, where WebP keeps its colour samples."""
    rows, columns = np.nonzero(mask)
    height, width = mask.shape
    return (
        max(0, int(columns.min()) - margin) // 2 * 2,
        max(0, int(rows.min()) - margin) // 2 * 2,
        min(width, (int(columns.max()) + 2 + margin) // 2 * 2),
        min(height, (int(rows.max()) + 2 + margin) // 2 * 2),
    )


def edge_frog() -> tuple[dict, tuple[int, int]]:
    """A frame may be transparent where the open frog is not: a lid or a lifted finger uncovers what was behind. So the
    base lacks the pixels that differ between the frames, and 2 px around them, and every state, the resting one too,
    is an overlay with all of its box. Where both hold the same (nearly) opaque pixels no gap can open at any scale.
    The half transparent outline that the base keeps is left out of the overlays, or it would come twice."""
    folder = ASSETS / "frog"
    frames = {name: np.array(load(f"frog-edge/{name}.png")) for name in ["open", "half", "closed"]}
    frames |= {f"finger-{i}": np.array(load(f"frog-edge/finger-{i}.png")) for i in range(1, 6)}
    opened = frames["open"]
    groups = {
        "eyes": {"eyes-open": "open", "eyes-half": "half", "eyes-closed": "closed"},
        "finger": {"finger-0": "open"} | {f"finger-{i}": f"finger-{i}" for i in range(1, 6)},
    }
    base = opened.copy()
    layers, cuts = {}, {}
    for group, states in groups.items():
        cuts[group] = dilate(np.logical_or.reduce([differs(opened, frames[source]) for source in states.values()]), 2)
        box = bounds(cuts[group], 8)
        base[cuts[group]] = 0
        for name in states:
            layers[name] = box
    eyes, finger = layers["eyes-open"], layers["finger-0"]
    assert eyes[2] <= finger[0] or finger[2] <= eyes[0] or eyes[3] <= finger[1] or finger[3] <= eyes[1], "boxes meet"

    pictures = {"edge": opened, "edge-asleep": frames["closed"], "edge-base": base}
    for group, states in groups.items():
        for name, source in states.items():
            left, top, right, bottom = layers[name]
            # The drawing is not quite opaque inside: from 250 on a pixel may lie over its twin.
            twice = ~cuts[group] & (frames[source][..., 3] < 250)
            overlay = np.where(twice[..., None], 0, frames[source]).astype(np.uint8)
            pictures[name] = overlay[top:bottom, left:right]
    for name, pixels in pictures.items():
        lossy(Image.fromarray(pixels), folder / f"{name}.webp")
    prove_edge(folder, frames, groups, layers, cuts, pictures)

    moving = sum((folder / f"{name}.webp").stat().st_size for name in [*layers, "edge-base"])
    print(f"  the moving frog (base, {len(layers)} overlays): {moving / 1024:.1f} KB")
    return layers, (opened.shape[1], opened.shape[0])


def weights(length: int, size: int, scale: float, start: float) -> np.ndarray:
    """A triangle filter from `length` pixels onto `size` pixels, the picture beginning at `start` of them. What lies
    outside the picture counts as transparent, the worst a browser could do at an edge."""
    centres = (np.arange(size) + 0.5 - start) / scale
    reach = max(1, 1 / scale)
    offsets = np.arange(-int(reach) - 2, length + int(reach) + 2)
    table = np.clip(1 - np.abs(offsets + 0.5 - centres[:, None]) / reach, 0, None)
    total = table.sum(axis=1, keepdims=True)
    table /= np.where(total > 0, total, 1)
    return table[:, (offsets >= 0) & (offsets < length)]


def scaled(pixels: np.ndarray, box: tuple, frame: tuple[int, int], scale: float) -> np.ndarray:
    """One layer on its own, resampled where it lies on the page, premultiplied and in 8 bits."""
    width, height = frame
    size = int(np.ceil(width * scale)) + 1, int(np.ceil(height * scale)) + 1
    across = weights(box[2] - box[0], size[0], scale, 0.3 + box[0] * scale)
    down = weights(box[3] - box[1], size[1], scale, 0.7 + box[1] * scale)
    values = premultiplied(pixels)
    return np.rint(np.einsum("yj,jic,xi->yxc", down, values, across, optimize=True))


def over(below: np.ndarray, above: np.ndarray) -> np.ndarray:
    """Both premultiplied."""
    return above + below * (1 - above[..., 3:] / 255)


def prove_edge(folder: Path, frames: dict, groups: dict, layers: dict, cuts: dict, cut_pictures: dict) -> None:
    opened = frames["open"]
    height, width = opened.shape[:2]
    whole = (0, 0, width, height)
    stored = {name: np.array(Image.open(folder / f"{name}.webp").convert("RGBA")) for name in cut_pictures}
    for scale in [1, 0.61, 0.37]:
        # Without compression only the cutting can differ, with it what a visitor gets.
        for label, pictures in [("cut only", cut_pictures), ("as webp", stored)]:
            largest, at_edges, means = 0.0, 0.0, []
            if scale == 1:
                base = premultiplied(pictures["edge-base"])
                parts = {n: premultiplied(pictures[n]) for n in layers}
            else:
                base = scaled(pictures["edge-base"], whole, (width, height), scale)
                parts = {n: scaled(pictures[n], layers[n], (width, height), scale) for n in layers}
            for eyes, eye_source in groups["eyes"].items():
                for finger, finger_source in groups["finger"].items():
                    wanted = opened.copy()
                    wanted[cuts["eyes"]] = frames[eye_source][cuts["eyes"]]
                    wanted[cuts["finger"]] = frames[finger_source][cuts["finger"]]
                    built = base.copy()
                    for name in [eyes, finger]:
                        if scale == 1:
                            left, top, right, bottom = layers[name]
                            built[top:bottom, left:right] = over(built[top:bottom, left:right], parts[name])
                        else:
                            built = over(built, parts[name])
                    goal = premultiplied(wanted) if scale == 1 else scaled(wanted, whole, (width, height), scale)
                    delta = np.abs(built - goal)
                    largest, means = max(largest, delta.max()), means + [delta.mean()]
                    for name in [eyes, finger]:
                        left, top, right, bottom = (int(round(v * scale)) for v in layers[name])
                        ring = np.zeros(delta.shape[:2], bool)
                        ring[max(0, top - 3) : bottom + 4, max(0, left - 3) : right + 4] = True
                        ring[top + 4 : bottom - 3, left + 4 : right - 3] = False
                        at_edges = max(at_edges, delta[ring].max())
            print(
                f"edge frog x{scale}, {label}, {len(means)} states: largest {largest:.1f}, "
                f"at the box edges {at_edges:.1f}, mean {np.mean(means):.3f} (of 255)"
            )


def premultiplied(pixels: np.ndarray) -> np.ndarray:
    values = pixels.astype(np.float64)
    values[..., :3] *= values[..., 3:] / 255
    return values


# MARK: The waiting frog


def shown(image: Image.Image, screen: ImageCms.ImageCmsProfile) -> Image.Image:
    """As a browser shows it on a Display P3 screen. A picture without a profile is sRGB."""
    profile = image.info.get("icc_profile")
    source = ImageCms.ImageCmsProfile(io.BytesIO(profile)) if profile else ImageCms.createProfile("sRGB")
    colour = ImageCms.profileToProfile(image.convert("RGB"), source, screen, outputMode="RGB")
    colour.putalpha(image.getchannel("A"))
    return colour


def waiting_frog() -> tuple[dict, tuple[int, int]]:
    """The Adobe RGB profile stays embedded and no value is converted. The lids have none, they are sRGB.

    The base lacks the four fingers. Each is a layer of its own, all four lie on the base, and they drum by turning
    about their knuckles (`App/Views/Frog/WaitingFrog.swift`). The lids come on top."""
    folder = ASSETS / "frog"
    whole = load("frog-waiting/waiting.png")
    base = load("frog-waiting/base.png")
    lossy(whole, folder / "waiting.webp")
    lossy(base, folder / "waiting-base.webp")
    names = [f"finger-{i}" for i in range(1, 5)] + ["lids-half", "lids-closed"]
    sources = {name: load(f"frog-waiting/{name}.png") for name in names}
    layers = {}
    for name, source in sources.items():
        # The two lids in one box, so that one can take the place of the other.
        group = [sources[other] for other in names if other.startswith("lids")] if name.startswith("lids") else [source]
        alpha = np.logical_or.reduce([np.array(member)[..., 3] > 0 for member in group])
        box = bounds(alpha, 2)
        crop = source.crop(box)
        crop.info = dict(source.info)
        lossy(crop, folder / f"waiting-{name}.webp")
        layers[name] = box

    screen = ImageCms.ImageCmsProfile(io.BytesIO(Image.open(RAW / "icon/day.png").info["icc_profile"]))
    worst, means = 0.0, []

    def built(name: str) -> Image.Image:
        return shown(open_tagged(folder / f"{name}.webp"), screen)

    for lids in [None, "lids-half", "lids-closed"]:
        result, wanted = built("waiting-base"), shown(base, screen)
        for name in [f"finger-{i}" for i in range(1, 5)] + ([lids] if lids else []):
            result.alpha_composite(built(f"waiting-{name}"), layers[name][:2])
            wanted.alpha_composite(shown(sources[name], screen))
        delta = np.abs(premultiplied(np.array(result)) - premultiplied(np.array(wanted)))
        worst, means = max(worst, delta.max()), means + [delta.mean()]
    print(f"waiting frog, {len(means)} states: largest difference {worst:.1f}, mean {np.mean(means):.3f} (of 255)")
    rest = built("waiting-base")
    for i in range(1, 5):
        rest.alpha_composite(built(f"waiting-finger-{i}"), layers[f"finger-{i}"][:2])
    delta = np.abs(premultiplied(np.array(rest)) - premultiplied(np.array(shown(whole, screen))))
    print(f"  base + 4 fingers against the whole frog: largest {delta.max():.1f}, mean {delta.mean():.3f}")
    print(f"  waiting-base: {(folder / 'waiting-base.webp').stat().st_size / 1024:.1f} KB")
    return layers, whole.size


def open_tagged(path: Path) -> Image.Image:
    image = Image.open(path)
    result = image.convert("RGBA")
    result.info = dict(image.info)
    return result


# MARK: What the page needs to know about the frogs


def number(value: float) -> str:
    return f"{value:.4f}".rstrip("0").rstrip(".")


def camel(name: str) -> str:
    first, *rest = name.split("-")
    return first + "".join(part.capitalize() for part in rest)


def layers_ts(edge: tuple[dict, tuple[int, int]], waiting: tuple[dict, tuple[int, int]]) -> None:
    frogs = [
        ("edgeFrog", "", edge, {"whole": "edge", "asleep": "edge-asleep", "base": "edge-base"}),
        ("waitingFrog", "waiting-", waiting, {"whole": "waiting", "base": "waiting-base"}),
    ]
    imports, blocks = [], []
    for constant, prefix, (layers, (width, height)), pictures in frogs:
        lines = [f"export const {constant} = {{", f"  width: {width},", f"  height: {height},"]
        for key, file in pictures.items():
            imports.append((camel(file), file))
            lines.append(f"  {key}: {camel(file)},")
        lines.append("  layers: {")
        for name, (left, top, right, bottom) in layers.items():
            file = prefix + name
            imports.append((camel(file), file))
            lines += [
                f"    {camel(name)}: {{",
                f"      src: {camel(file)},",
                f"      left: {number(100 * left / width)},",
                f"      top: {number(100 * top / height)},",
                f"      width: {number(100 * (right - left) / width)},",
                f"      height: {number(100 * (bottom - top) / height)},",
                "    },",
            ]
        lines += ["  },", "} as const"]
        blocks.append("\n".join(lines))
    head = "// Written by scripts/art.py, do not edit. The boxes are percentages of the whole picture.\n"
    head += "".join(f"import {name} from './{file}.webp'\n" for name, file in sorted(imports, key=lambda i: i[1]))
    (ASSETS / "frog" / "layers.ts").write_text(head + "\n" + "\n\n".join(blocks) + "\n")


# MARK: Clouds


def lit(source: str, lights: tuple[int, int, int, int], width: int | None, wraps: bool = False) -> Image.Image:
    """`rgb = base + R*sun + G*open + B*back` on straight sRGB values, alpha unchanged."""
    pixels = np.array(load(f"sky/{source}.heic")).astype(np.float64)
    base, sun, opened, back = (np.array([c >> 16, c >> 8 & 255, c & 255], np.float64) for c in lights)
    light = pixels[..., :3] / 255
    colour = base + light[..., :1] * sun + light[..., 1:2] * opened + light[..., 2:] * back
    pixels[..., :3] = np.clip(colour, 0, 255)
    image = Image.fromarray(np.rint(pixels).astype(np.uint8))
    if width is None or width == image.width:
        return image
    height = round(image.height * width / image.width)
    if not wraps:
        return image.resize((width, height), Image.LANCZOS)
    # One that repeats sideways is scaled with its other end beside it, or a line would show where they meet.
    pad = 16
    wide = np.pad(np.array(image), ((0, 0), (pad, pad), (0, 0)), mode="wrap")
    return Image.fromarray(wide).resize((width, height), Image.LANCZOS, box=(pad, 0, pad + image.width, image.height))


def cloud(image: Image.Image, name: str, step: int = 1) -> None:
    """With `step` the alpha is rounded to multiples of it, which is off by 1 at most for 3."""
    if step > 1:
        image.putalpha(image.getchannel("A").point(lambda a: min(255, (a + step // 2) // step * step)))
    save(image, ASSETS / "sky" / f"{name}.webp", quality=80, alpha_quality=100, method=4)


def clouds() -> None:
    near = {
        "night": (0x0F1730, 0x2A3654, 0x12141C, 0x101624),
        "dim": (0x2E608E, 0x25272C, 0x0A0C12, 0x000000),
        "day": (0x9EBADB, 0x585040, 0x141618, 0x5A4C34),
    }
    middle = {
        "night": (0x151B38, 0x222C48, 0x10121A, 0x0C1018),
        "dim": (0x2E608E, 0x25272C, 0x0A0C12, 0x8C6C40),
        "day": (0xA4C0DE, 0x443A2C, 0x101214, 0x241E14),
    }
    far = {
        "night": (0x241F38, 0x262640, 0x18141C, 0x080810),
        "dim": (0x3F74A4, 0x24262A, 0x080A0C, 0x000000),
        "day": (0xB3CDE6, 0x3C342A, 0x0C0C0C, 0x100C08),
    }
    ice = {"night": (0x5A688C, 0, 0, 0), "dim": (0x9CC0E0, 0, 0, 0), "day": (0xFFFFFF, 0, 0, 0)}
    kinds = [
        ("great", "SkyAirCumulus", near, 900),
        ("wide", "SkyAirCumulusWide", middle, 900),
        ("small", "SkyAirCumulusSmall", middle, 540),
        ("far", "SkyAirCumuliFar", far, 1200),
        ("ice", "SkyAirCirrus", ice, 900),
    ]
    for mood in ["day", "dim", "night"]:
        for name, source, tones, width in kinds:
            cloud(lit(source, tones[mood], width), f"{mood}-{name}")
    covers = {
        "rain": ((0x1A2629, 0x2A3132, 0x0A0E0E, 0x0A1010), (0x4C6160, 0x0E1210, 0x060808, 0x040404)),
        "frost": ((0x232F47, 0x262B33, 0x0C1016, 0x0E121A), (0x4A5677, 0x121114, 0x0C0C10, 0x040404)),
    }
    for weather, (roof, mist) in covers.items():
        for suffix, share in [("", 1), ("-dark", 0.78)]:
            def dimmed(lights):
                return tuple(sum(int((c >> s & 255) * share + 0.5) << s for s in (16, 8, 0)) for c in lights)

            cloud(lit("SkyAirStormLarge", dimmed(roof), 1600, wraps=True), f"{weather}-roof{suffix}")
            cloud(lit("SkyAirFog", dimmed(mist), 1600, wraps=True), f"{weather}-mist{suffix}", step=3)


# MARK: Icons


def rounded(image: Image.Image) -> Image.Image:
    over = 4
    mask = Image.new("L", (image.width * over, image.height * over), 0)
    corner = 0.225 * image.width * over
    ImageDraw.Draw(mask).rounded_rectangle((0, 0, mask.width - 1, mask.height - 1), corner, fill=255)
    result = image.convert("RGBA")
    result.putalpha(mask.resize(image.size, Image.LANCZOS))
    return result


def gradient(stops: list[str], top: int, bottom: int, profile: ImageCms.ImageCmsProfile) -> Image.Image:
    """From the first colour at `top` to the second at `bottom`, over a square of 1024."""
    first, second = (np.array([float(v) for v in s.split(":")[1].split(",")[:3]]) * 255 for s in stops)
    share = np.clip((np.arange(1024) + 0.5 - top) / (bottom - top), 0, 1)[:, None]
    column = np.rint(first + (second - first) * share).astype(np.uint8)
    picture = Image.fromarray(np.repeat(column[:, None], 1024, axis=1))
    return ImageCms.profileToProfile(picture, ImageCms.createProfile("sRGB"), profile).convert("RGBA")


def icons() -> None:
    """The light appearance of the app's icon, flat, in the Display P3 of its layers."""
    recipe = json.loads((RAW / "icon/icon.json").read_text())
    p3 = Image.open(RAW / "icon/day.png").info["icc_profile"]
    profile = ImageCms.ImageCmsProfile(io.BytesIO(p3))
    sky = recipe["fill-specializations"][0]["value"]["linear-gradient"]
    sun_group = next(group for group in recipe["groups"] if group["name"] == "Sun")
    sun_fill = sun_group["layers"][0]["fill-specializations"][0]["value"]["linear-gradient"]

    svg = (RAW / "icon/sun.svg").read_text()
    x, y, r = (int(re.search(rf'\b{key}="(\d+)"', svg).group(1)) for key in ("cx", "cy", "r"))
    over = 4
    disc = Image.new("L", (1024 * over, 1024 * over), 0)
    ImageDraw.Draw(disc).ellipse([(x - r) * over, (y - r) * over, (x + r) * over, (y + r) * over], fill=255)

    icon = gradient(sky, 0, 1024, profile)
    icon.alpha_composite(load("icon/day.png"))
    sun = gradient(sun_fill, y - r, y + r, profile)
    sun.putalpha(disc.resize((1024, 1024), Image.LANCZOS))
    icon.alpha_composite(sun)
    icon.alpha_composite(load("icon/frog.png"))
    icon = icon.convert("RGB")

    save(icon.resize((180, 180), Image.LANCZOS), PUBLIC / "apple-touch-icon.png", icc_profile=p3, optimize=True)
    favicon = rounded(icon.resize((64, 64), Image.LANCZOS))
    save(favicon, PUBLIC / "favicon.png", icc_profile=p3, optimize=True)
    small = rounded(icon.resize((256, 256), Image.LANCZOS))
    save(small, ASSETS / "icon.webp", quality=92, alpha_quality=100, method=6, icc_profile=p3)

    old = Image.open(RAW / "icon/iTunesArtwork-512.png")
    adobe = old.info["icc_profile"]
    old = rounded(old.convert("RGB").resize((256, 256), Image.LANCZOS))
    save(old, ASSETS / "icon-2012.webp", quality=92, alpha_quality=100, method=6, icc_profile=adobe)


def main() -> None:
    edge = edge_frog()
    waiting = waiting_frog()
    layers_ts(edge, waiting)
    clouds()
    icons()
    total = 0
    for path in sorted([*ASSETS.rglob("*.webp"), *ASSETS.rglob("layers.ts"), *PUBLIC.glob("*.png")]):
        size = path.stat().st_size
        total += size
        print(f"{size / 1024:7.1f} KB  {Image.open(path).size if path.suffix != '.ts' else ''}  {path.relative_to(ROOT)}")
    print(f"{total / 1024:7.1f} KB  in all")


if __name__ == "__main__":
    main()
