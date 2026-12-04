#!/usr/bin/env python3
"""Draws the Garbigo app icon (a wheeled bin with an amber lid on a flat green tile) and writes every size the platforms need.

    python3 tool/app_icons.py          needs Pillow: pip install pillow

Writes: web favicon and icons, Android launcher icons, iOS and macOS app icon sets, the Windows icon and the
Flatpak icon. Run it again after changing the drawing below. Existing files are replaced, same names and sizes.
"""
import math
from pathlib import Path

from PIL import Image, ImageDraw

ROOT = Path(__file__).resolve().parent.parent
TILE = (12, 122, 91)  # Garbigo green, the same flat tile as the in-app mark
TOP = TILE
PAPER = (243, 248, 245, 255)  # mist, the colour of the bin
AMBER = (217, 150, 43, 255)  # the lid
DEEP = (10, 59, 48, 255)


def _quad(p0, p1, p2, n=14):
    return [((1 - t) ** 2 * p0[0] + 2 * (1 - t) * t * p1[0] + t * t * p2[0],
             (1 - t) ** 2 * p0[1] + 2 * (1 - t) * t * p1[1] + t * t * p2[1]) for t in [i / n for i in range(1, n + 1)]]


def _bin_body():
    """The bin body of the logo, as points in the 512 unit drawing."""
    pts = [(150, 204), (362, 204)]
    pts += _quad((362, 204), (372, 204), (371, 214))
    pts += [(348, 384)]
    pts += _quad((348, 384), (346, 398), (332, 398))
    pts += [(180, 398)]
    pts += _quad((180, 398), (166, 398), (164, 384))
    pts += [(141, 214)]
    pts += _quad((141, 214), (140, 204), (150, 204))
    return pts


def _round_rect(x, y, w, h, r, n=10):
    pts = []
    for cx, cy, a0 in ((x + w - r, y + r, -90), (x + w - r, y + h - r, 0), (x + r, y + h - r, 90), (x + r, y + r, 180)):
        for i in range(n + 1):
            a = math.radians(a0 + 90 * i / n)
            pts.append((cx + r * math.cos(a), cy + r * math.sin(a)))
    return pts


def _rotate(pts, deg, cx, cy):
    a = math.radians(deg)
    c, s = math.cos(a), math.sin(a)
    return [(cx + (x - cx) * c - (y - cy) * s, cy + (x - cx) * s + (y - cy) * c) for x, y in pts]


def draw(size, shape="rounded", glyph=1.0):
    """The Garbigo mark: a wheeled bin with an amber lid and a forward chevron, on a flat green tile.
    shape: 'rounded' for a tile with soft corners and clear corners, 'square' for a full bleed opaque tile.
    glyph: how big the bin is, 1.0 is the normal size, smaller leaves a safe margin for masks."""
    k = 4
    big = size * k
    tile = Image.new("RGBA", (big, big), TILE + (255,))
    mask = Image.new("L", (big, big), 0)
    radius = int(big * 0.22) if shape == "rounded" else 0
    ImageDraw.Draw(mask).rounded_rectangle((0, 0, big - 1, big - 1), radius=radius, fill=255)
    img = Image.new("RGBA", (big, big), (0, 0, 0, 0))
    img.paste(tile, (0, 0), mask)

    u = big / 512 * 0.9 * glyph

    def P(x, y):
        return (big / 2 + (x - 256) * u, big / 2 + (y - 267) * u)

    d = ImageDraw.Draw(img)
    for wx in (196, 316):
        cx, cy = P(wx, 402)
        d.ellipse((cx - 27 * u, cy - 27 * u, cx + 27 * u, cy + 27 * u), fill=PAPER)
        d.ellipse((cx - 10 * u, cy - 10 * u, cx + 10 * u, cy + 10 * u), fill=TILE + (255,))
    d.polygon([P(x, y) for x, y in _bin_body()], fill=PAPER)
    for rect in ((132, 150, 262, 40, 16), (226, 128, 80, 30, 13)):
        pts = _rotate(_round_rect(*rect), -9, 140, 190)
        d.polygon([P(x, y) for x, y in pts], fill=AMBER)
    chev = [P(232, 254), P(286, 302), P(232, 350)]
    w = 36 * u
    d.line(chev, fill=TILE + (255,), width=int(w), joint="curve")
    for x, y in chev:
        d.ellipse((x - w / 2, y - w / 2, x + w / 2, y + w / 2), fill=TILE + (255,))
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
