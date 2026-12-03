#!/usr/bin/env python3
"""Draws docs/images/garbigo-banner.svg: the animated banner at the top of the README.

    python3 tool/readme_banner.py          needs fontTools: pip install fonttools

Everything is vector and the animation is plain SVG (SMIL), so it plays on GitHub with no scripts. The words are
converted to outlines from the bundled fonts, so the banner looks the same on every computer.
"""
import math
from pathlib import Path

from fontTools.pens.svgPathPen import SVGPathPen
from fontTools.pens.transformPen import TransformPen
from fontTools.ttLib import TTFont

ROOT = Path(__file__).resolve().parent.parent
FONTS = ROOT / "assets" / "fonts"
W, H = 1280, 360
HERO, ONHERO = "#0A3B30", "#E9F6EF"
PRIMARY, SECONDARY, TERTIARY = "#0C7A5B", "#1B8FA6", "#D9962B"
MINT = "#5CD1AC"


def hash_(n):
    x = math.sin(n * 127.1 + 311.7) * 43758.5453
    return x - math.floor(x)


def text_path(text, font_file, size, x, y, fill, opacity=1.0, tracking=0.0):
    font = TTFont(FONTS / font_file)
    gs, cmap, upm = font.getGlyphSet(), font.getBestCmap(), font["head"].unitsPerEm
    k = size / upm
    pen = SVGPathPen(gs, ntos=lambda v: f"{v:.1f}")
    cx = x
    for ch in text:
        name = cmap.get(ord(ch))
        if name is None:
            continue
        gs[name].draw(TransformPen(pen, (k, 0, 0, -k, cx, y)))
        cx += gs[name].width * k + tracking
    return f'<path d="{pen.getCommands()}" fill="{fill}" fill-opacity="{opacity}"/>', cx - x


def wave_group(rows, speed, color, heavy_color):
    """A set of sine lines whose period divides 640, so sliding the group by 640 loops without a seam."""
    out = []
    for i, (base, amp, op, heavy) in enumerate(rows):
        pts = []
        for x in range(0, 1921, 16):
            y = base + amp * (math.sin(x * 2 * math.pi / 640 + i * 0.7) + 0.5 * math.sin(x * 4 * math.pi / 640 + i * 0.3 + 1.3))
            pts.append(f"{x},{y:.1f}")
        col = heavy_color if heavy else color
        out.append(f'<polyline points="{" ".join(pts)}" fill="none" stroke="{col}" stroke-opacity="{op}" stroke-width="{2.2 if heavy else 1.2}" stroke-linejoin="round"/>')
    return (f'<g><animateTransform attributeName="transform" type="translate" from="0 0" to="-640 0" dur="{speed}s" repeatCount="indefinite"/>'
            + "".join(out) + "</g>")


def bin_(cx, gy, s, body, lid, idx):
    w, h = 64 * s, 84 * s
    top = gy - h
    o = []
    o.append(f'<polygon points="{cx - w / 2:.1f},{top:.1f} {cx + w / 2:.1f},{top:.1f} {cx + w / 2 - 5 * s:.1f},{gy:.1f} {cx - w / 2 + 5 * s:.1f},{gy:.1f}" fill="{body}"/>')
    o.append(f'<rect x="{cx - w / 2 - 5 * s:.1f}" y="{top - 11 * s:.1f}" width="{w + 10 * s:.1f}" height="{12 * s:.1f}" rx="{3 * s:.1f}" fill="{lid}"/>')
    o.append(f'<rect x="{cx - 9 * s:.1f}" y="{top - 17 * s:.1f}" width="{18 * s:.1f}" height="{7 * s:.1f}" rx="{3 * s:.1f}" fill="{lid}"/>')
    for i in (-1, 0, 1):
        o.append(f'<line x1="{cx + i * 17 * s:.1f}" y1="{top + 8 * s:.1f}" x2="{cx + i * 15 * s:.1f}" y2="{gy - 8 * s:.1f}" stroke="{HERO}" stroke-opacity=".28" stroke-width="1.2"/>')
    o.append(f'<rect x="{cx - 14 * s:.1f}" y="{top + 22 * s:.1f}" width="{28 * s:.1f}" height="{34 * s:.1f}" rx="{4 * s:.1f}" fill="{HERO}" fill-opacity=".45"/>')
    lvl = 2 + idx % 2
    for i in range(4):
        on = i < lvl
        col = TERTIARY if i == 3 else MINT
        y = top + 26 * s + (3 - i) * 7 * s
        anim = ""
        if i == lvl - 1:
            anim = f'<animate attributeName="fill-opacity" values="1;.35;1" dur="{2.2 + idx * .5:.1f}s" repeatCount="indefinite"/>'
        o.append(f'<rect x="{cx - 9 * s:.1f}" y="{y:.1f}" width="{18 * s:.1f}" height="{4.6 * s:.1f}" rx="{1.5 * s:.1f}" fill="{col if on else HERO}" fill-opacity="{.95 if on else .4}">{anim}</rect>')
    py = top - 24 * s
    for j in range(3):
        r = 40 * s
        a0, a1 = math.radians(220), math.radians(320)
        d = f"M{r * math.cos(a0):.1f},{r * math.sin(a0):.1f} A{r:.1f},{r:.1f} 0 0 1 {r * math.cos(a1):.1f},{r * math.sin(a1):.1f}"
        begin = f"{-(j / 3) * 2.4 - idx * .8:.2f}s"
        o.append(f'<g transform="translate({cx:.1f},{py:.1f})"><path d="{d}" fill="none" stroke="{SECONDARY if False else "#7FE0F0"}" stroke-width="1.6" stroke-linecap="round" vector-effect="non-scaling-stroke" opacity="0">'
                 f'<animateTransform attributeName="transform" type="scale" values=".28;1" dur="2.4s" begin="{begin}" repeatCount="indefinite"/>'
                 f'<animate attributeName="opacity" values="0;.9;0" dur="2.4s" begin="{begin}" repeatCount="indefinite"/></path></g>')
    o.append(f'<circle cx="{cx:.1f}" cy="{py:.1f}" r="{2.6 * s:.1f}" fill="#7FE0F0"/>')
    return "".join(o)


def pin(x, y, s, col):
    return (f'<polygon points="{x - 6 * s:.1f},{y - 10 * s:.1f} {x:.1f},{y:.1f} {x + 6 * s:.1f},{y - 10 * s:.1f}" fill="{col}"/>'
            f'<circle cx="{x:.1f}" cy="{y - 14 * s:.1f}" r="{8 * s:.1f}" fill="{col}"/><circle cx="{x:.1f}" cy="{y - 14 * s:.1f}" r="{3 * s:.1f}" fill="{HERO}"/>')


def truck(gy, s):
    bw, bh, cw, ch = 118 * s, 62 * s, 44 * s, 48 * s
    bx, by = 0, gy - 16 * s - bh
    o = [f'<rect x="{bx:.1f}" y="{by:.1f}" width="{bw:.1f}" height="{bh:.1f}" rx="{6 * s:.1f}" fill="{PRIMARY}"/>']
    for f in (.33, .66):
        o.append(f'<line x1="{bx + bw * f:.1f}" y1="{by + 6 * s:.1f}" x2="{bx + bw * f:.1f}" y2="{by + bh - 6 * s:.1f}" stroke="#000" stroke-opacity=".18" stroke-width="1.2"/>')
    mx, my, r = bx + bw * .5, by + bh * .5, 13 * s
    arrows = []
    for i in range(3):
        a0 = i * 2 * math.pi / 3 - math.pi / 2 + .35
        a1 = a0 + 1.55
        x0, y0, x1, y1 = mx + r * math.cos(a0), my + r * math.sin(a0), mx + r * math.cos(a1), my + r * math.sin(a1)
        tx, ty = -math.sin(a1), math.cos(a1)
        arrows.append(f'<path d="M{x0:.1f},{y0:.1f} A{r:.1f},{r:.1f} 0 0 1 {x1:.1f},{y1:.1f}" fill="none" stroke="#fff" stroke-width="{3.2 * s:.1f}" stroke-linecap="round"/>'
                      f'<polygon points="{x1 + tx * 6 * s:.1f},{y1 + ty * 6 * s:.1f} {x1 - ty * 4.2 * s:.1f},{y1 + tx * 4.2 * s:.1f} {x1 + ty * 4.2 * s:.1f},{y1 - tx * 4.2 * s:.1f}" fill="#fff"/>')
    o.append(f'<g transform-origin="{mx:.1f} {my:.1f}"><animateTransform attributeName="transform" type="rotate" from="0 {mx:.1f} {my:.1f}" to="360 {mx:.1f} {my:.1f}" dur="9s" repeatCount="indefinite"/>' + "".join(arrows) + "</g>")
    o.append(f'<rect x="{bx - 9 * s:.1f}" y="{by + bh - 22 * s:.1f}" width="{12 * s:.1f}" height="{22 * s:.1f}" rx="{3 * s:.1f}" fill="{TERTIARY}"/>')
    cx, cy = bx + bw + 3 * s, gy - 16 * s - ch
    o.append(f'<polygon points="{cx:.1f},{cy:.1f} {cx + cw * .62:.1f},{cy:.1f} {cx + cw:.1f},{cy + ch * .5:.1f} {cx + cw:.1f},{cy + ch:.1f} {cx:.1f},{cy + ch:.1f}" fill="{SECONDARY}"/>')
    o.append(f'<polygon points="{cx + 5 * s:.1f},{cy + 6 * s:.1f} {cx + cw * .56:.1f},{cy + 6 * s:.1f} {cx + cw - 8 * s:.1f},{cy + ch * .46:.1f} {cx + 5 * s:.1f},{cy + ch * .46:.1f}" fill="{HERO}" fill-opacity=".85"/>')
    o.append(f'<rect x="{cx + 8 * s:.1f}" y="{cy - 7 * s:.1f}" width="{12 * s:.1f}" height="{7 * s:.1f}" rx="{2 * s:.1f}" fill="{TERTIARY}"><animate attributeName="fill-opacity" values="1;1;.35;.35" keyTimes="0;.5;.5;1" dur="1.2s" repeatCount="indefinite"/></rect>')
    o.append(f'<rect x="{bx - 4 * s:.1f}" y="{gy - 20 * s:.1f}" width="{bw + cw + 10 * s:.1f}" height="{6 * s:.1f}" rx="{2 * s:.1f}" fill="{ONHERO}" fill-opacity=".35"/>')
    for wx in (bx + 24 * s, bx + bw - 6 * s, cx + cw - 12 * s):
        wy = gy - 10 * s
        o.append(f'<circle cx="{wx:.1f}" cy="{wy:.1f}" r="{10 * s:.1f}" fill="#0B0B0B"/><circle cx="{wx:.1f}" cy="{wy:.1f}" r="{4.2 * s:.1f}" fill="{ONHERO}" fill-opacity=".8"/>'
                 f'<line x1="{wx - 3 * s:.1f}" y1="{wy:.1f}" x2="{wx + 3 * s:.1f}" y2="{wy:.1f}" stroke="{HERO}" stroke-width="1.2"><animateTransform attributeName="transform" type="rotate" from="0 {wx:.1f} {wy:.1f}" to="360 {wx:.1f} {wy:.1f}" dur=".7s" repeatCount="indefinite"/></line>')
    return "".join(o)


def mark(x, y, size):
    u = size / 512
    P = lambda a, b: (x + a * u, y + b * u)
    tip, base = (306, 200), (206, 400)
    dx, dy = tip[0] - base[0], tip[1] - base[1]
    ln = math.hypot(dx, dy)
    nx, ny = -dy / ln, dx / ln
    pts = []
    for sg in (1, -1):
        for i in (range(41) if sg == 1 else range(40, -1, -1)):
            t = i / 40
            o = sg * 62 * math.sin(math.pi * t)
            q = P(base[0] + dx * t + nx * o, base[1] + dy * t + ny * o)
            pts.append(f"{q[0]:.1f},{q[1]:.1f}")
    a, b = P(206, 400), P(278, 252)
    paper = "#FBFDFC"
    return (f'<rect x="{x}" y="{y}" width="{size}" height="{size}" rx="{size * .22:.1f}" fill="{PRIMARY}"/>'
            f'<g fill="{paper}"><rect x="{P(120, 150)[0]:.1f}" y="{P(120, 150)[1]:.1f}" width="{272 * u:.1f}" height="{32 * u:.1f}" rx="{14 * u:.1f}"/>'
            f'<rect x="{P(210, 118)[0]:.1f}" y="{P(210, 118)[1]:.1f}" width="{92 * u:.1f}" height="{42 * u:.1f}" rx="{14 * u:.1f}"/>'
            f'<polygon points="{" ".join("%.1f,%.1f" % P(*p) for p in [(142, 200), (370, 200), (348, 404), (164, 404)])}"/>'
            f'<rect x="{P(164, 392)[0]:.1f}" y="{P(164, 392)[1]:.1f}" width="{184 * u:.1f}" height="{26 * u:.1f}" rx="{12 * u:.1f}"/></g>'
            f'<polygon points="{" ".join(pts)}" fill="{PRIMARY}"/>'
            f'<line x1="{a[0]:.1f}" y1="{a[1]:.1f}" x2="{b[0]:.1f}" y2="{b[1]:.1f}" stroke="{paper}" stroke-width="{9 * u:.1f}" stroke-linecap="round"/>')


def main():
    gy = 304
    parts = [f'<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 {W} {H}" width="{W}" height="{H}" role="img" aria-label="Garbigo, smart waste collection">',
             f'<title>Garbigo</title><defs><clipPath id="c"><rect width="{W}" height="{H}" rx="14"/></clipPath><clipPath id="r"><rect x="560" width="{W - 560}" height="{H}"/></clipPath></defs>',
             f'<g clip-path="url(#c)"><rect width="{W}" height="{H}" fill="{HERO}"/>']
    rows_a = [(40 + i * 21, 6 + i * 1.5, .16 + i * .012, i % 6 == 0) for i in range(0, 15, 2)]
    rows_b = [(50 + i * 21, 7 + i * 1.6, .14 + i * .012, False) for i in range(1, 15, 2)]
    parts.append(wave_group(rows_a, 52, SECONDARY, MINT))
    parts.append(wave_group(rows_b, 38, SECONDARY, MINT))
    # skyline on the right half
    x, i = 600, 0
    while x < W:
        bw, bh = 30 + hash_(i + 3) * 38, 46 + hash_(i + 9) * 130
        parts.append(f'<rect x="{x:.1f}" y="{gy - bh:.1f}" width="{bw:.1f}" height="{bh:.1f}" fill="{HERO}" fill-opacity=".72"/><rect x="{x:.1f}" y="{gy - bh:.1f}" width="{bw:.1f}" height="{bh:.1f}" fill="{ONHERO}" fill-opacity=".06"/>')
        wy = gy - bh + 8
        while wy < gy - 10:
            wx = x + 6
            while wx < x + bw - 6:
                v = hash_(i * 91 + wx * .13 + wy * .07)
                if v > .8:
                    dur = 3 + hash_(wx + wy) * 5
                    parts.append(f'<rect x="{wx:.1f}" y="{wy:.1f}" width="3" height="4" fill="{TERTIARY}"><animate attributeName="fill-opacity" values=".15;.9;.15" dur="{dur:.1f}s" begin="-{hash_(wx * 3 + wy) * dur:.1f}s" repeatCount="indefinite"/></rect>')
                else:
                    parts.append(f'<rect x="{wx:.1f}" y="{wy:.1f}" width="3" height="4" fill="{ONHERO}" fill-opacity=".08"/>')
                wx += 9
            wy += 11
        x += bw + 4 + hash_(i + 17) * 10
        i += 1
    parts.append(f'<rect x="0" y="{gy}" width="{W}" height="{H - gy}" fill="{HERO}"/><rect x="0" y="{gy}" width="{W}" height="{H - gy}" fill="{ONHERO}" fill-opacity=".07"/>'
                 f'<line x1="0" y1="{gy}" x2="{W}" y2="{gy}" stroke="{ONHERO}" stroke-opacity=".45" stroke-width="1.5"/>'
                 f'<line x1="0" y1="{gy + (H - gy) / 2}" x2="{W}" y2="{gy + (H - gy) / 2}" stroke="{ONHERO}" stroke-opacity=".3" stroke-width="2" stroke-dasharray="16 14"><animate attributeName="stroke-dashoffset" from="0" to="-30" dur=".75s" repeatCount="indefinite"/></line>')
    # moon rings
    for r in range(5):
        parts.append(f'<circle cx="1130" cy="70" r="{22 + r * 14}" fill="none" stroke="{ONHERO}" stroke-opacity="{.22 - r * .04:.2f}" stroke-width="{2 if r == 0 else 1}"/>')
    # route arc, bins, pins
    bx = [800, 930, 1060]
    parts.append(f'<path d="M{bx[0]},{gy - 150} C{bx[0] + 60},{gy - 205} {bx[2] - 60},{gy - 205} {bx[2]},{gy - 150}" fill="none" stroke="{ONHERO}" stroke-opacity=".5" stroke-width="1.4" stroke-dasharray="3 7"><animate attributeName="stroke-dashoffset" from="0" to="-20" dur="1.4s" repeatCount="indefinite"/></path>')
    cols = [(PRIMARY, "#7FE0F0"), (SECONDARY, MINT), (TERTIARY, PRIMARY)]
    for b in range(3):
        sc = [1.15, 1.0, .88][b]
        parts.append(bin_(bx[b], gy - 2, sc, cols[b][0], cols[b][1], b))
    parts.append(pin(bx[0], gy - 135, 1, TERTIARY) + pin(bx[2], gy - 135, 1, TERTIARY))
    parts.append(f'<g clip-path="url(#r)"><g><animateTransform attributeName="transform" type="translate" from="470 0" to="1320 0" dur="14s" repeatCount="indefinite"/>{truck(gy, 1.0)}</g></g>')
    # left: mark, words
    parts.append(mark(64, 52, 64))
    t1, w1 = text_path("Garbigo", "PlusJakartaSans-Bold.ttf", 96, 64, 206, "#FFFFFF", tracking=-2.2)
    parts.append(t1)
    t2, _ = text_path("Smart waste, collected on time.", "Inter-600.ttf", 27, 66, 250, ONHERO, .88)
    parts.append(t2)
    cx = 66
    for label in ("Flutter", "Spring Boot", "M-Pesa", "10 themes"):
        t, w = text_path(label, "Inter-600.ttf", 14, 0, 0, ONHERO, .92)
        pw = w + 26
        parts.append(f'<rect x="{cx}" y="272" width="{pw:.1f}" height="30" rx="6" fill="{ONHERO}" fill-opacity=".1" stroke="{ONHERO}" stroke-opacity=".3"/>')
        parts.append(f'<g transform="translate({cx + 13:.1f},292)">{t}</g>')
        cx += pw + 10
    parts.append("</g></svg>")
    out = ROOT / "docs" / "images" / "garbigo-banner.svg"
    out.parent.mkdir(parents=True, exist_ok=True)
    out.write_text("\n".join(parts), encoding="utf8")
    print("wrote", out.relative_to(ROOT), out.stat().st_size, "bytes")


if __name__ == "__main__":
    main()
