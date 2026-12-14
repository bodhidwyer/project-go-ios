#!/usr/bin/env python3
"""Turn raw simulator captures into App Store screenshots with a headline.

Each output keeps the exact pixel size of its input (App Store Connect
checks it), has no alpha channel, and puts a short Geist headline above a
scaled-down capture with rounded corners on Stride's dark backdrop.

    python3 tools/appstore/frame_screenshots.py RAW_DIR OUT_DIR

RAW_DIR holds captures named after the keys in CAPTIONS (night-today.png
and so on). Anything without a caption is skipped. Needs Pillow.
"""
from __future__ import annotations

import sys
from pathlib import Path

from PIL import Image, ImageDraw, ImageFilter, ImageFont

ROOT = Path(__file__).resolve().parents[2]
FONT_BOLD = ROOT / "Resources/Fonts/Geist-Bold.ttf"
FONT_MEDIUM = ROOT / "Resources/Fonts/Geist-Medium.ttf"

# Order is the order on the product page. Keep each headline to about five
# words: it has to read at thumbnail size in search results.
CAPTIONS: list[tuple[str, str, str]] = [
    ("night-today", "Know how ready you are", "Sleep, recovery and strain every morning"),
    ("night-recovery", "Scores that explain themselves", "Worked out on your iPhone from Apple Health"),
    ("night-plan", "Walks that fit your day", "A plan that grows with you, around the weather"),
    ("night-coach", "A coach that stays private", "Apple's on-device model. No account, no cloud"),
    ("night-water", "Water in one tap", "From the app, a widget or Control Center"),
    ("night-trends", "See the long run", "Weeks, months and years of steps, sleep and more"),
]

BACKDROP_TOP = (11, 13, 16)
BACKDROP_BOTTOM = (20, 38, 30)
HEADLINE = (245, 247, 246)
SUBLINE = (160, 172, 168)


def backdrop(size: tuple[int, int]) -> Image.Image:
    width, height = size
    image = Image.new("RGB", size, BACKDROP_TOP)
    draw = ImageDraw.Draw(image)
    for y in range(height):
        t = y / max(1, height - 1)
        colour = tuple(round(a + (b - a) * t) for a, b in zip(BACKDROP_TOP, BACKDROP_BOTTOM))
        draw.line([(0, y), (width, y)], fill=colour)
    return image


def fit_font(path: Path, text: str, max_width: int, start: int) -> ImageFont.FreeTypeFont:
    size = start
    while size > 12:
        font = ImageFont.truetype(str(path), size)
        if font.getlength(text) <= max_width:
            return font
        size -= 2
    return ImageFont.truetype(str(path), size)


def frame(raw: Image.Image, headline: str, subline: str) -> Image.Image:
    raw = raw.convert("RGB")
    width, height = raw.size
    canvas = backdrop(raw.size)
    draw = ImageDraw.Draw(canvas)
    margin = round(width * 0.08)

    head_font = fit_font(FONT_BOLD, headline, width - 2 * margin, round(width * 0.085))
    sub_font = fit_font(FONT_MEDIUM, subline, width - 2 * margin, round(width * 0.04))
    top = round(height * 0.06)
    draw.text((width / 2, top), headline, font=head_font, fill=HEADLINE, anchor="mt")
    head_box = draw.textbbox((width / 2, top), headline, font=head_font, anchor="mt")
    sub_top = head_box[3] + round(height * 0.015)
    draw.text((width / 2, sub_top), subline, font=sub_font, fill=SUBLINE, anchor="mt")
    sub_box = draw.textbbox((width / 2, sub_top), subline, font=sub_font, anchor="mt")

    # The capture sits below the text, scaled to fit, bleeding off the bottom.
    shot_top = sub_box[3] + round(height * 0.04)
    scale = 0.82
    shot = raw.resize((round(width * scale), round(height * scale)), Image.LANCZOS)
    radius = round(shot.width * 0.09)
    mask = Image.new("L", shot.size, 0)
    ImageDraw.Draw(mask).rounded_rectangle([0, 0, shot.width - 1, shot.height - 1], radius=radius, fill=255)
    left = (width - shot.width) // 2

    shadow = Image.new("L", canvas.size, 0)
    ImageDraw.Draw(shadow).rounded_rectangle(
        [left, shot_top + 12, left + shot.width, shot_top + shot.height + 12], radius=radius, fill=150
    )
    shadow = shadow.filter(ImageFilter.GaussianBlur(radius=round(width * 0.02)))
    canvas.paste((0, 0, 0), (0, 0), shadow)
    canvas.paste(shot, (left, shot_top), mask)
    return canvas


def main() -> int:
    if len(sys.argv) != 3:
        print(__doc__)
        return 2
    raw_dir, out_dir = Path(sys.argv[1]), Path(sys.argv[2])
    out_dir.mkdir(parents=True, exist_ok=True)
    made = 0
    for index, (name, headline, subline) in enumerate(CAPTIONS, start=1):
        source = raw_dir / f"{name}.png"
        if not source.exists():
            print(f"skip {name}: no capture")
            continue
        with Image.open(source) as raw:
            framed = frame(raw, headline, subline)
            target = out_dir / f"{index:02d}-{name}.png"
            framed.save(target, "PNG")
            print(f"{target} {framed.size[0]}x{framed.size[1]}")
            made += 1
    return 0 if made else 1


if __name__ == "__main__":
    sys.exit(main())
