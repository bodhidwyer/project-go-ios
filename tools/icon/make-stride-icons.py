"""Regenerate Stride's app icons and launch logo from the logo PNGs.

    python tools/icon/make-stride-icons.py      (needs Pillow: pip install pillow)

Inputs (Resources/Stride/Branding):
  StrideLogo-transparent.png  white mark on transparent, 2048 x 2048
  StrideLogo-black.png        white mark on black, 2048 x 2048

App Store icons must be opaque, and iOS shows transparent pixels as black,
so the icon is the transparent mark flattened onto black.
"""
from pathlib import Path
from PIL import Image

root = Path(__file__).resolve().parents[2] / "Resources" / "Stride"
brand = root / "Branding"
transparent = Image.open(brand / "StrideLogo-transparent.png").convert("RGBA")
opaque = Image.open(brand / "StrideLogo-black.png").convert("RGB")

master = Image.new("RGBA", transparent.size, (0, 0, 0, 255))
master.alpha_composite(transparent)
master = master.convert("RGB").resize((1024, 1024), Image.LANCZOS)
master.save(root / "AppIcon.png", optimize=True)

xcassets = root.parents[0] / "Assets.xcassets" / "AppIcon.appiconset"
for name in ("AppIcon.png", "AppIcon-Dark.png", "AppIcon-Tinted.png"):
    master.save(xcassets / name, optimize=True)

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
(root / "AppIcon").mkdir(exist_ok=True)
for name, px in sizes.items():
    master.resize((px, px), Image.LANCZOS).save(root / "AppIcon" / name, optimize=True)

opaque.resize((512, 512), Image.LANCZOS).save(brand / "StrideLogoTile.png", optimize=True)
for suffix, px in (("", 300), ("@2x", 600), ("@3x", 900)):
    opaque.resize((px, px), Image.LANCZOS).save(root / f"LaunchLogo{suffix}.png", optimize=True)
print("Icons written to", root)
