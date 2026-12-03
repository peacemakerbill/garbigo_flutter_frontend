#!/usr/bin/env python3
"""Draws the Garbigo app icon (a waste bin with a leaf on a flat green tile) and writes every size the platforms need.

    python3 tool/app_icons.py          needs Pillow: pip install pillow

Writes: web favicon and icons, Android launcher icons, iOS and macOS app icon sets, the Windows icon and the
Flatpak icon. Run it again after changing the drawing below. Existing files are replaced, same names and sizes.
"""
import math
from pathlib import Path

from PIL import Image, ImageDraw

ROOT = Path(__file__).resolve().parent.parent
TILE = (12, 122, 91)  # Mintwave primary, the same flat green as the in-app mark
TOP = TILE
PAPER = (251, 253, 252, 255)
LEAF = TILE + (255,)


def draw(size, shape="rounded", glyph=1.0):
    """shape: 'rounded' for a tile with soft corners and clear corners, 'square' for a full bleed opaque tile.
    glyph: how big the bin is, 1.0 is the normal size, smaller leaves a safe margin for masks."""
    k = 4
    big = size * k
    tile = Image.new("RGBA", (big, big), TILE + (255,))
    mask = Image.new("L", (big, big), 0)
    radius = int(big * 0.22) if shape == "rounded" else 0
    ImageDraw.Draw(mask).rounded_rectangle((0, 0, big - 1, big - 1), radius=radius, fill=255)
    img = Image.new("RGBA", (big, big), (0, 0, 0, 0))
    img.paste(tile, (0, 0), mask)

    u = big / 512 * glyph
    off = (big - 512 * u) / 2  # keeps the drawing centred when it is scaled down

    def P(x, y):
        return (off + x * u, off + y * u)

    d = ImageDraw.Draw(img)
    d.rounded_rectangle((*P(120, 150), *P(392, 182)), radius=14 * u, fill=PAPER)
    d.rounded_rectangle((*P(210, 118), *P(302, 160)), radius=14 * u, fill=PAPER)
    d.polygon([P(142, 200), P(370, 200), P(348, 404), P(164, 404)], fill=PAPER)
    d.rounded_rectangle((*P(164, 392), *P(348, 418)), radius=12 * u, fill=PAPER)
    # the leaf: two arcs between a tip and a base
    tip, base = (306, 200), (206, 400)
    dx, dy = tip[0] - base[0], tip[1] - base[1]
    ln = math.hypot(dx, dy)
    nx, ny = -dy / ln, dx / ln
    pts, n = [], 60
    for sgn in (1, -1):
        for i in (range(n + 1) if sgn == 1 else range(n, -1, -1)):
            t = i / n
            off_l = sgn * 62 * math.sin(math.pi * t)
            pts.append(P(base[0] + dx * t + nx * off_l, base[1] + dy * t + ny * off_l))
    d.polygon(pts, fill=LEAF)
    d.line([P(*base), P(278, 252)], fill=PAPER, width=max(1, int(9 * u)))
    return img.resize((size, size), Image.LANCZOS)


def save(img, path, opaque=False):
    path.parent.mkdir(parents=True, exist_ok=True)
    if opaque:
        flat = Image.new("RGB", img.size, TOP)
        flat.paste(img, (0, 0), img)
        flat.save(path, optimize=True)
    else:
        img.save(path, optimize=True)
    print("wrote", path.relative_to(ROOT))


def existing_sizes(folder, pattern):
    """The icons already in a folder, so every file keeps its name and size."""
    return {p: Image.open(p).size[0] for p in sorted(folder.glob(pattern))}


def main():
    # web
    save(draw(16), ROOT / "web/favicon.png")
    save(draw(192), ROOT / "web/icons/Icon-192.png")
    save(draw(512), ROOT / "web/icons/Icon-512.png")
    save(draw(192, "square", 0.80), ROOT / "web/icons/Icon-maskable-192.png")
    save(draw(512, "square", 0.80), ROOT / "web/icons/Icon-maskable-512.png")
    # android
    for p, s in existing_sizes(ROOT / "android/app/src/main/res", "mipmap-*/ic_launcher.png").items():
        save(draw(s), p)
    # iOS: opaque squares, the system rounds them
    for p, s in existing_sizes(ROOT / "ios/Runner/Assets.xcassets/AppIcon.appiconset", "*.png").items():
        save(draw(s, "square", 0.86), p, opaque=True)
    # macOS
    for p, s in existing_sizes(ROOT / "macos/Runner/Assets.xcassets/AppIcon.appiconset", "*.png").items():
        save(draw(s), p)
    # windows
    ico = ROOT / "windows/runner/resources/app_icon.ico"
    ico.parent.mkdir(parents=True, exist_ok=True)
    draw(256).save(ico, format="ICO", sizes=[(16, 16), (24, 24), (32, 32), (48, 48), (64, 64), (128, 128), (256, 256)])
    print("wrote", ico.relative_to(ROOT))
    # linux flatpak
    save(draw(512), ROOT / "linux/flatpak/com.garbigo.garbigo_frontend.png")


if __name__ == "__main__":
    main()
