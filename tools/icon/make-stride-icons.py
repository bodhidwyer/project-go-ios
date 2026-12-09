"""Draw Stride's app icons, launch logo and logo tile from the vector mark.

    pip install cairosvg pillow
    python tools/icon/make-stride-icons.py

The source is Resources/Stride/Branding/StrideLogo-transparent.svg, the white
"S" mark the owner supplied. Every PNG is rendered from its paths at the size
it's needed, rather than scaled down from one big bitmap.

What comes out:
- AppIcon.png (light): the mark on black. App Store icons must be opaque, so
  this is the one place the mark gets a background of its own.
- AppIcon-Dark.png and AppIcon-Tinted.png: the mark on transparent. iOS puts
  its own background behind these and, for tinted, its own colour.
- Resources/Stride/AppIcon/Icon-*.png: the light icon at every legacy size.
- LaunchLogo*.png: the icon as a rounded tile for the launch screen, so it
  reads on both the light and the dark system background. Written twice:
  loose files for xtool (copied to the app's root) and LaunchLogo.imageset
  for the Xcode build, which looks launch images up in the asset catalog.
- Branding/StrideLogoTile.png: the same tile, larger, for docs and the store.
"""
import re
from io import BytesIO
from pathlib import Path

import cairosvg
from PIL import Image

ROOT = Path(__file__).resolve().parents[2] / "Resources"
STRIDE = ROOT / "Stride"
BRAND = STRIDE / "Branding"
XCASSETS = ROOT / "Assets.xcassets" / "AppIcon.appiconset"
LAUNCH_SET = ROOT / "Assets.xcassets" / "LaunchLogo.imageset"
LAUNCH_CONTENTS = """{
  "images" : [
    { "filename" : "LaunchLogo.png", "idiom" : "universal", "scale" : "1x" },
    { "filename" : "LaunchLogo@2x.png", "idiom" : "universal", "scale" : "2x" },
    { "filename" : "LaunchLogo@3x.png", "idiom" : "universal", "scale" : "3x" }
  ],
  "info" : { "author" : "xcode", "version" : 1 }
}
"""

# Share of the icon's height the mark fills. Apple's own glyph icons sit
# around this; the supplied SVG has it at about a third, which is right for
# a poster but reads small on a Home Screen.
MARK_HEIGHT = 0.58
TILE_CORNER = 0.2237  # close to the iOS icon corner at small sizes


def mark_paths() -> str:
    svg = (BRAND / "StrideLogo-transparent.svg").read_text()
    paths = re.findall(r'<path[^>]*\bd="([^"]+)"', svg)
    if len(paths) != 3:
        raise SystemExit(f"Expected the 3 paths of the mark, found {len(paths)}")
    return "".join(f'<path fill="#ffffff" d="{d}"/>' for d in paths)


def render(svg: str, px: int) -> Image.Image:
    png = cairosvg.svg2png(bytestring=svg.encode(), output_width=px, output_height=px)
    return Image.open(BytesIO(png)).convert("RGBA")


def mark_bounds(paths: str) -> tuple[float, float, float, float]:
    """The mark's real extent in path units, measured from a large render."""
    pad, span = -200.0, 2500.0
    probe = (f'<svg xmlns="http://www.w3.org/2000/svg" width="{span}" height="{span}" '
             f'viewBox="{pad} {pad} {span} {span}">{paths}</svg>')
    left, top, right, bottom = render(probe, int(span)).getchannel("A").getbbox()
    return left + pad, top + pad, right - left, bottom - top


def icon_svg(paths: str, bounds, background: str | None, corner: float = 0) -> str:
    x, y, w, h = bounds
    size = 1024
    mark_h = size * MARK_HEIGHT
    mark_w = mark_h * w / h
    ox, oy = (size - mark_w) / 2, (size - mark_h) / 2
    bg = ""
    if background:
        r = size * corner
        bg = f'<rect width="{size}" height="{size}" rx="{r}" ry="{r}" fill="{background}"/>'
    return (f'<svg xmlns="http://www.w3.org/2000/svg" width="{size}" height="{size}" '
            f'viewBox="0 0 {size} {size}">{bg}'
            f'<svg x="{ox}" y="{oy}" width="{mark_w}" height="{mark_h}" '
            f'viewBox="{x} {y} {w} {h}">{paths}</svg></svg>')


def main() -> None:
    paths = mark_paths()
    bounds = mark_bounds(paths)

    light = icon_svg(paths, bounds, "#000000")
    clear = icon_svg(paths, bounds, None)
    tile = icon_svg(paths, bounds, "#000000", corner=TILE_CORNER)

    # App Store icons can't carry an alpha channel at all.
    light_1024 = render(light, 1024).convert("RGB")
    light_1024.save(STRIDE / "AppIcon.png", optimize=True)
    light_1024.save(XCASSETS / "AppIcon.png", optimize=True)
    render(clear, 1024).save(XCASSETS / "AppIcon-Dark.png", optimize=True)
    render(clear, 1024).save(XCASSETS / "AppIcon-Tinted.png", optimize=True)

    sizes = {
        "Icon-20@2x.png": 40, "Icon-20@3x.png": 60,
        "Icon-29@2x.png": 58, "Icon-29@3x.png": 87,
        "Icon-38@2x.png": 76, "Icon-38@3x.png": 114,
        "Icon-40@2x.png": 80, "Icon-40@3x.png": 120,
        "Icon-60@2x.png": 120, "Icon-60@3x.png": 180,
        "Icon-64@2x.png": 128, "Icon-64@3x.png": 192,
        "Icon-68@2x.png": 136, "Icon-76@2x.png": 152,
        "Icon-83.5@2x.png": 167, "Icon-1024.png": 1024,
    }
    (STRIDE / "AppIcon").mkdir(exist_ok=True)
    for name, px in sizes.items():
        render(light, px).convert("RGB").save(STRIDE / "AppIcon" / name, optimize=True)

    # 120 points on screen, at 1x, 2x and 3x.
    LAUNCH_SET.mkdir(exist_ok=True)
    (LAUNCH_SET / "Contents.json").write_text(LAUNCH_CONTENTS)
    for suffix, px in (("", 120), ("@2x", 240), ("@3x", 360)):
        image = render(tile, px)
        image.save(STRIDE / f"LaunchLogo{suffix}.png", optimize=True)
        image.save(LAUNCH_SET / f"LaunchLogo{suffix}.png", optimize=True)
    render(tile, 512).save(BRAND / "StrideLogoTile.png", optimize=True)

    print(f"Mark bounds {tuple(round(v, 1) for v in bounds)}; icons written under {ROOT}")


if __name__ == "__main__":
    main()
