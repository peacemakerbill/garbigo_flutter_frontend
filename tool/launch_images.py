#!/usr/bin/env python3
"""Draws the logo for the native launch screens and writes it where Android and iOS look for it.

    python3 tool/launch_images.py          needs Pillow: pip install pillow

The launch screens are a deep green page with the Garbigo bin in the middle. The bin is drawn the same way as the app's
animated splash (lib/core/widgets/garbigo_splash.dart), so the native screen hands over to it without a jump.

Writes the Android splash logo and Android 12 splash icon (drawable-mdpi to drawable-xxxhdpi) and the three iOS launch images.
"""
from pathlib import Path

from PIL import Image, ImageDraw

from app_icons import AMBER, DEEP, PAPER, _bin_body, _quad, _rotate, _round_rect

ROOT = Path(__file__).resolve().parent.parent

# Width of the bin on screen, in dp on Android and points on iOS. The splash animation draws it about this wide.
ART_DP = 150
# The bin art spans 232 units of the 512 unit drawing from side to side.
ART_UNITS = 232


def draw_bin(px_per_dp, canvas_dp, art_dp=ART_DP):
    """The bin, closed, on a transparent square of canvas_dp. The picture is centred on the art, not on the drawing."""
    size = int(canvas_dp * px_per_dp)
    k = 4
    big = size * k
    img = Image.new("RGBA", (big, big), (0, 0, 0, 0))
    d = ImageDraw.Draw(img)
    u = art_dp * px_per_dp * k / ART_UNITS

    # The art runs from the tilted lid (about y 102) to the wheel bottoms (y 429), and sideways from 132 to 394.
    def P(x, y):
        return (big / 2 + (x - 263) * u, big / 2 + (y - 265.5) * u)

    for wx in (196, 316):
        cx, cy = P(wx, 402)
        d.ellipse((cx - 27 * u, cy - 27 * u, cx + 27 * u, cy + 27 * u), fill=PAPER)
        d.ellipse((cx - 10 * u, cy - 10 * u, cx + 10 * u, cy + 10 * u), fill=DEEP)
    d.polygon([P(x, y) for x, y in _bin_body()], fill=PAPER)
    chev = [P(232, 254), P(286, 302), P(232, 350)]
    w = 36 * u
    d.line(chev, fill=DEEP, width=int(w), joint="curve")
    for x, y in chev:
        d.ellipse((x - w / 2, y - w / 2, x + w / 2, y + w / 2), fill=DEEP)
    for rect in ((132, 150, 262, 40, 16), (226, 128, 80, 30, 13)):
        pts = _rotate(_round_rect(*rect), -9, 140, 190)
        d.polygon([P(x, y) for x, y in pts], fill=AMBER)
    return img.resize((size, size), Image.LANCZOS)


def save(img, path):
    path.parent.mkdir(parents=True, exist_ok=True)
    img.save(path, optimize=True)
    print("wrote", path.relative_to(ROOT))


def main():
    # Android: the logo for the pre Android 12 launch screen and the Android 12 splash. Android 12 crops the icon to a
    # circle two thirds of its 288 dp canvas, so the canvas is 288 dp and the bin sits well inside that circle.
    densities = {"mdpi": 1.0, "hdpi": 1.5, "xhdpi": 2.0, "xxhdpi": 3.0, "xxxhdpi": 4.0}
    for name, scale in densities.items():
        save(draw_bin(scale, 288), ROOT / f"android/app/src/main/res/drawable-{name}/splash_logo.png")
        # Android 12 draws the icon inside a circle of 192 dp, so it gets a smaller bin that fits wholly inside it.
        save(draw_bin(scale, 288, 108), ROOT / f"android/app/src/main/res/drawable-{name}/splash_icon.png")
    # iOS: 1x, 2x and 3x of a 240 point square, centred on the screen by the storyboard.
    for suffix, scale in (("", 1), ("@2x", 2), ("@3x", 3)):
        save(draw_bin(scale, 240), ROOT / f"ios/Runner/Assets.xcassets/LaunchImage.imageset/LaunchImage{suffix}.png")


if __name__ == "__main__":
    main()
