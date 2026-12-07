"""Generate DiDa's passenger and driver app icons and Android/iOS exports.

The icons use the shared dark fintech palette:
  background #0A0E17, lime accent #C8F31D.

Run from the repository root:
    python assets/app_icons/generate_icons.py
"""

from __future__ import annotations

import json
import math
from pathlib import Path

from PIL import Image, ImageDraw, ImageFilter

ROOT = Path(__file__).resolve().parents[2]
SOURCE_DIR = ROOT / "assets" / "app_icons"

SCALE = 2
SIZE = 1024

BG_TOP = (14, 21, 34)
BG_BOTTOM = (6, 9, 15)
DARK = (10, 14, 23)
LIME_TOP = (217, 255, 87)
LIME_BOTTOM = (155, 232, 11)
LIME = (200, 243, 29)
WHITE = (245, 247, 250)


def px(value: float) -> int:
    return int(round(value * SCALE))


def box(values: tuple[float, float, float, float]) -> tuple[int, int, int, int]:
    return tuple(px(v) for v in values)  # type: ignore[return-value]


def vertical_gradient(
    size: tuple[int, int],
    top: tuple[int, int, int],
    bottom: tuple[int, int, int],
) -> Image.Image:
    width, height = size
    strip = Image.new("RGB", (1, height))
    pixels = strip.load()
    for y in range(height):
        t = y / max(1, height - 1)
        pixels[0, y] = (
            round(top[0] + (bottom[0] - top[0]) * t),
            round(top[1] + (bottom[1] - top[1]) * t),
            round(top[2] + (bottom[2] - top[2]) * t),
        )
    return strip.resize((width, height), Image.Resampling.BILINEAR)


def rounded_mask(
    size: tuple[int, int],
    values: tuple[float, float, float, float],
    radius: float,
) -> Image.Image:
    mask = Image.new("L", size, 0)
    ImageDraw.Draw(mask).rounded_rectangle(
        box(values), radius=px(radius), fill=255
    )
    return mask


def gradient_fill(
    size: tuple[int, int],
    mask: Image.Image,
    top: tuple[int, int, int] = LIME_TOP,
    bottom: tuple[int, int, int] = LIME_BOTTOM,
) -> Image.Image:
    layer = vertical_gradient(size, top, bottom).convert("RGBA")
    layer.putalpha(mask)
    return layer


def add_glow(
    image: Image.Image,
    center: tuple[float, float],
    radius: float,
    color: tuple[int, int, int, int],
    blur: float,
) -> None:
    glow = Image.new("RGBA", image.size, (0, 0, 0, 0))
    ImageDraw.Draw(glow).ellipse(
        box(
            (
                center[0] - radius,
                center[1] - radius,
                center[0] + radius,
                center[1] + radius,
            )
        ),
        fill=color,
    )
    glow = glow.filter(ImageFilter.GaussianBlur(px(blur)))
    image.alpha_composite(glow)


def draw_base() -> Image.Image:
    size = (SIZE * SCALE, SIZE * SCALE)
    image = vertical_gradient(size, BG_TOP, BG_BOTTOM).convert("RGBA")

    # Soft lime halo behind the emblem and a cooler light in the top-left.
    add_glow(image, (512, 470), 390, (200, 243, 29, 16), 170)
    add_glow(image, (270, 230), 320, (74, 120, 92, 18), 210)
    return image


def draw_bus(image: Image.Image) -> None:
    draw = ImageDraw.Draw(image)

    # Side mirrors sit behind the body so they read as part of the bus.
    for values in ((232, 380, 280, 448), (744, 380, 792, 448)):
        mask = rounded_mask(image.size, values, 16)
        image.alpha_composite(gradient_fill(image.size, mask))

    # Wheels, mostly hidden behind the body.
    wheel = rounded_mask(image.size, (238, 586, 326, 748), 36)
    image.alpha_composite(gradient_fill(image.size, wheel, (20, 28, 42), (8, 11, 18)))
    wheel = rounded_mask(image.size, (698, 586, 786, 748), 36)
    image.alpha_composite(gradient_fill(image.size, wheel, (20, 28, 42), (8, 11, 18)))

    # Main bus body.
    body = rounded_mask(image.size, (260, 230, 764, 780), 92)
    image.alpha_composite(gradient_fill(image.size, body))

    # Roof route display.
    route = rounded_mask(image.size, (390, 288, 634, 350), 20)
    image.alpha_composite(gradient_fill(image.size, route, (12, 18, 30), (10, 14, 23)))
    draw.rounded_rectangle(
        box((430, 310, 538, 328)),
        radius=px(9),
        fill=(*LIME, 255),
    )
    draw.rounded_rectangle(
        box((558, 310, 596, 328)),
        radius=px(9),
        fill=(*LIME, 125),
    )

    # Windshield.
    windshield = rounded_mask(image.size, (330, 386, 694, 620), 48)
    image.alpha_composite(
        gradient_fill(image.size, windshield, (15, 22, 35), (8, 12, 20))
    )
    # Subtle glass highlight.
    draw.rounded_rectangle(
        box((356, 410, 448, 432)),
        radius=px(11),
        fill=(245, 247, 250, 28),
    )

    # Headlights and bumper.
    for cx in (354, 670):
        draw.ellipse(
            box((cx - 27, 655, cx + 27, 709)),
            fill=(*DARK, 255),
        )
        draw.ellipse(
            box((cx - 9, 673, cx + 9, 691)),
            fill=(*WHITE, 235),
        )
    bumper = rounded_mask(image.size, (322, 716, 702, 758), 18)
    image.alpha_composite(
        gradient_fill(image.size, bumper, (20, 27, 41), (9, 13, 21))
    )
    draw.rounded_rectangle(
        box((466, 728, 558, 744)),
        radius=px(8),
        fill=(*LIME, 185),
    )


def draw_contactless(image: Image.Image) -> None:
    draw = ImageDraw.Draw(image)
    center = (478, 500)
    draw.ellipse(
        box((center[0] - 15, center[1] - 15, center[0] + 15, center[1] + 15)),
        fill=(*LIME, 255),
    )
    for radius, width in ((52, 16), (86, 16), (120, 16)):
        draw.arc(
            box(
                (
                    center[0] - radius,
                    center[1] - radius,
                    center[0] + radius,
                    center[1] + radius,
                )
            ),
            start=-52,
            end=52,
            fill=(*LIME, 255),
            width=px(width),
        )


def draw_steering_wheel(image: Image.Image) -> None:
    draw = ImageDraw.Draw(image)
    center = (500, 500)
    outer = 98
    ring_width = px(20)

    # Spokes first so the rim and hub sit cleanly on top of them.
    for angle in (0, 180, 270):
        radians = math.radians(angle)
        end = (
            center[0] + math.cos(radians) * (outer - 6),
            center[1] + math.sin(radians) * (outer - 6),
        )
        draw.line(
            box((center[0], center[1], end[0], end[1])),
            fill=(*LIME, 255),
            width=px(18),
        )

    draw.ellipse(
        box(
            (
                center[0] - outer,
                center[1] - outer,
                center[0] + outer,
                center[1] + outer,
            )
        ),
        outline=(*LIME, 255),
        width=ring_width,
    )
    draw.ellipse(
        box((center[0] - 32, center[1] - 32, center[0] + 32, center[1] + 32)),
        fill=(*LIME, 255),
    )
    draw.ellipse(
        box((center[0] - 12, center[1] - 12, center[0] + 12, center[1] + 12)),
        fill=(*DARK, 255),
    )


def draw_emblem(kind: str) -> Image.Image:
    """Render just the bus emblem on transparency for adaptive icons."""
    image = Image.new("RGBA", (SIZE * SCALE, SIZE * SCALE), (0, 0, 0, 0))
    draw_bus(image)
    if kind == "passenger":
        draw_contactless(image)
    else:
        draw_steering_wheel(image)
    bounds = image.getbbox()
    if bounds is None:
        return image
    return image.crop(bounds)


def draw_icon(kind: str) -> Image.Image:
    image = draw_base()
    draw_bus(image)
    if kind == "passenger":
        draw_contactless(image)
    else:
        draw_steering_wheel(image)
    return image.resize((SIZE, SIZE), Image.Resampling.LANCZOS)


def export_android(source: Image.Image, app: str, kind: str) -> None:
    res = ROOT / f"{app}-phone" / "android" / "app" / "src" / "main" / "res"
    legacy = {
        "mipmap-mdpi": 48,
        "mipmap-hdpi": 72,
        "mipmap-xhdpi": 96,
        "mipmap-xxhdpi": 144,
        "mipmap-xxxhdpi": 192,
    }
    foreground = {
        "mipmap-mdpi": 108,
        "mipmap-hdpi": 162,
        "mipmap-xhdpi": 216,
        "mipmap-xxhdpi": 324,
        "mipmap-xxxhdpi": 432,
    }
    emblem = draw_emblem(kind)
    for folder, size in legacy.items():
        target = res / folder / "ic_launcher.png"
        target.parent.mkdir(parents=True, exist_ok=True)
        source.resize((size, size), Image.Resampling.LANCZOS).save(target)

        round_icon = source.resize((size, size), Image.Resampling.LANCZOS)
        mask = Image.new("L", (size, size), 0)
        ImageDraw.Draw(mask).ellipse((0, 0, size - 1, size - 1), fill=255)
        round_icon.putalpha(mask)
        round_icon.save(res / folder / "ic_launcher_round.png")

    # Adaptive icons use a transparent foreground inside the 66% safe zone so
    # launchers can mask it without clipping the bus.
    for folder, size in foreground.items():
        target = res / folder / "ic_launcher_foreground.png"
        target.parent.mkdir(parents=True, exist_ok=True)
        canvas = Image.new("RGBA", (size, size), (0, 0, 0, 0))
        inner = max(1, round(size * 0.64))
        scale = min(inner / emblem.width, inner / emblem.height)
        resized = emblem.resize(
            (
                max(1, round(emblem.width * scale)),
                max(1, round(emblem.height * scale)),
            ),
            Image.Resampling.LANCZOS,
        )
        canvas.alpha_composite(
            resized,
            ((size - resized.width) // 2, (size - resized.height) // 2),
        )
        canvas.save(target)


def export_ios(source: Image.Image, app: str) -> None:
    icons = ROOT / f"{app}-phone" / "ios" / "Runner" / "Assets.xcassets" / "AppIcon.appiconset"
    contents = json.loads((icons / "Contents.json").read_text(encoding="utf-8"))
    for entry in contents.get("images", []):
        filename = entry.get("filename")
        size = entry.get("size")
        scale = entry.get("scale")
        if not filename or not size or not scale:
            continue
        points = float(size.split("x")[0])
        factor = float(scale.replace("x", ""))
        pixels = int(round(points * factor))
        # iOS rejects app icons that carry an alpha channel.
        source.convert("RGB").resize(
            (pixels, pixels), Image.Resampling.LANCZOS
        ).save(icons / filename)


def main() -> None:
    SOURCE_DIR.mkdir(parents=True, exist_ok=True)
    for kind, app in (("passenger", "passenger"), ("driver", "driver")):
        icon = draw_icon(kind)
        source_path = SOURCE_DIR / f"{kind}_icon.png"
        icon.save(source_path)
        export_android(icon, app, kind)
        export_ios(icon, app)
        print(f"generated {source_path}")


if __name__ == "__main__":
    main()
