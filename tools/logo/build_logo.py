#!/usr/bin/env python3
"""Kistenknacker – VHS / Hotline-Miami-Logo-Generator.

Erzeugt:
  assets/logo_wordmark.svg     Menu-Wortmarke (1200x700, dunkle VHS-Titelkarte, transparente Ecken)
  assets/icon.svg              App-Icon (512x512)
  assets/adaptive_foreground.svg / adaptive_background.svg  (Android Adaptive Icon, 432x432)

Schrift wird per fontTools in SVG-Pfade umgewandelt (kein <text>), damit die SVG
überall identisch rendert. Rasterung mit rsvg-convert/magick (siehe tools/logo/render.sh).
"""
from __future__ import annotations

import math
import os
import sys

from fontTools.pens.boundsPen import BoundsPen
from fontTools.pens.svgPathPen import SVGPathPen
from fontTools.pens.transformPen import TransformPen
from fontTools.ttLib import TTFont

ROOT = os.path.dirname(os.path.dirname(os.path.dirname(os.path.abspath(__file__))))
FONT = os.path.join(ROOT, "assets", "fonts", "TitanOne-Regular.ttf")

INK = "#160522"
PINK = "#ff2e8a"
HOTPINK = "#ff4fb0"
CYAN = "#35f2ff"
YELLOW = "#ffe45e"
ORANGE = "#ffb12e"
CREAM = "#fff7ff"
DEEP = "#1a0733"

_font = TTFont(FONT)
_gs = _font.getGlyphSet()
_cmap = _font.getBestCmap()
_upm = _font["head"].unitsPerEm


def text_path(text: str, size: float, anchor_x: float, center_y: float, slant: float = 0.0,
              tracking: float = 0.0, target_width: float | None = None, anchor: str = "center"):
    """Glyph-Umrisse als SVG-Pfad. Gibt (d, dx, dy, w, h) zurück."""
    advs = [_gs[_cmap[ord(ch)]].width / _upm for ch in text]
    total_em = sum(advs) + tracking * max(0, len(text) - 1)
    if target_width is not None:
        sx = target_width / (total_em * size)
        width = target_width
    else:
        sx = 1.0
        width = total_em * size
    uy = size / _upm
    ux = uy * sx
    spen = SVGPathPen(_gs)
    minx = 1e9
    maxx = -1e9
    miny = 1e9
    maxy = -1e9
    cursor_em = 0.0
    for ch, adv in zip(text, advs):
        g = _gs[_cmap[ord(ch)]]
        ex = cursor_em * size * sx
        g.draw(TransformPen(spen, (ux, 0.0, slant * uy, -uy, ex, 0.0)))
        bp = BoundsPen(_gs)
        g.draw(bp)
        if bp.bounds:
            x0, y0, x1, y1 = bp.bounds
            for fx in (x0, x1):
                for fy in (y0, y1):
                    X = ux * fx + slant * uy * fy + ex
                    Y = -uy * fy
                    minx = min(minx, X)
                    maxx = max(maxx, X)
                    miny = min(miny, Y)
                    maxy = max(maxy, Y)
        cursor_em += adv + tracking
    d = spen.getCommands()
    if anchor == "left":
        tx = anchor_x - minx
    elif anchor == "right":
        tx = anchor_x - maxx
    else:
        tx = anchor_x - (minx + maxx) / 2.0
    ty = center_y - (miny + maxy) / 2.0
    return d, tx, ty, (maxx - minx), (maxy - miny)


def P(d: str, tx: float, ty: float, fill: str, stroke: str | None = None, sw: float = 0.0,
      opacity: float | None = None, extra: str = "") -> str:
    s = f'<path d="{d}" transform="translate({tx:.2f},{ty:.2f})" fill="{fill}"'
    if stroke:
        s += f' stroke="{stroke}" stroke-width="{sw}" stroke-linejoin="round" stroke-linecap="round"'
    if opacity is not None:
        s += f' opacity="{opacity}"'
    if extra:
        s += " " + extra
    return s + "/>"


def star_points(cx: float, cy: float, n: int, r_out: float, r_in: float, rot_deg: float = 0.0) -> str:
    pts = []
    for i in range(n * 2):
        r = r_out if i % 2 == 0 else r_in
        a = math.radians(rot_deg + i * 180.0 / n)
        pts.append(f"{cx + math.cos(a) * r:.2f},{cy + math.sin(a) * r:.2f}")
    return " ".join(pts)


def rays(cx: float, cy: float, n: int, radius: float, col_a: str, col_b: str, op: float = 0.12) -> str:
    out = []
    for i in range(n):
        a0 = math.radians(i * 360.0 / n)
        a1 = math.radians((i + 0.46) * 360.0 / n)
        x0, y0 = cx + math.cos(a0) * radius, cy + math.sin(a0) * radius
        x1, y1 = cx + math.cos(a1) * radius, cy + math.sin(a1) * radius
        col = col_a if i % 2 == 0 else col_b
        out.append(f'<polygon points="{cx:.1f},{cy:.1f} {x0:.1f},{y0:.1f} {x1:.1f},{y1:.1f}" fill="{col}" opacity="{op}"/>')
    return "\n".join(out)


def scanlines(x: float, y: float, w: float, h: float, step: float = 8.0, op: float = 0.11) -> str:
    out = []
    yy = y + 3.0
    while yy < y + h:
        out.append(f'<rect x="{x:.1f}" y="{yy:.1f}" width="{w:.1f}" height="3" fill="#05010a" opacity="{op}"/>')
        yy += step
    return "\n".join(out)


def shard(x: float, y: float, s: float, rot: float, col: str) -> str:
    pts = [(-1.4, 0.4), (0.2, -1.1), (1.5, 0.2), (0.3, 1.0)]
    rr = math.radians(rot)
    cs, sn = math.cos(rr), math.sin(rr)
    out = []
    for px, py in pts:
        qx = (px * cs - py * sn) * s + x
        qy = (px * sn + py * cs) * s + y
        out.append(f"{qx:.1f},{qy:.1f}")
    return f'<polygon points="{" ".join(out)}" fill="{col}" stroke="{INK}" stroke-width="6" stroke-linejoin="round"/>'


def confetti(x: float, y: float, s: float, col: str, rot: float, circle: bool = False) -> str:
    if circle:
        return f'<circle cx="{x:.1f}" cy="{y:.1f}" r="{s:.1f}" fill="{col}"/>'
    return (f'<rect x="{-s:.1f}" y="{-s * 0.55:.1f}" width="{s * 2:.1f}" height="{s * 1.1:.1f}" rx="{s * 0.22:.1f}" '
            f'fill="{col}" stroke="{INK}" stroke-width="4" transform="translate({x:.1f},{y:.1f}) rotate({rot:.1f})"/>')


def crate(cx: float, cy: float, scale: float, rot: float, with_burst: bool = True,
          burst_scale: float = 1.0, shards: bool = True) -> str:
    """Geknackte Present-Kiste + optional Starburst dahinter, um (cx,cy)."""
    s = []
    s.append(f'<g transform="translate({cx:.1f},{cy:.1f}) rotate({rot:.1f}) scale({scale:.3f})">')
    if with_burst:
        s.append(f'<polygon points="{star_points(0, -2, 12, 142 * burst_scale, 84 * burst_scale, 15)}" fill="{YELLOW}" stroke="{INK}" stroke-width="11" stroke-linejoin="round"/>')
        s.append(f'<polygon points="{star_points(0, -2, 12, 104 * burst_scale, 60 * burst_scale, 30)}" fill="{PINK}" stroke="{INK}" stroke-width="9" stroke-linejoin="round"/>')
    if shards:
        s.append(shard(-132, -66, 13, -24, YELLOW))
        s.append(shard(128, -74, 12, 33, CYAN))
        s.append(shard(118, 70, 13, -18, YELLOW))
        s.append(shard(-120, 64, 11, 42, PINK))
        s.append(shard(28, -96, 10, 12, WHITE if False else "#ffffff"))
    # Glow gap between lid and body
    s.append(f'<rect x="-84" y="-46" width="168" height="26" rx="10" fill="{YELLOW}" stroke="{INK}" stroke-width="8"/>')
    # Body
    s.append(f'<rect x="-90" y="-34" width="180" height="122" rx="16" fill="url(#gBox)" stroke="{INK}" stroke-width="11"/>')
    # Ribbon (horizontal)
    s.append(f'<rect x="-90" y="20" width="180" height="28" fill="url(#gRib)" stroke="{INK}" stroke-width="7"/>')
    # Highlight
    s.append('<rect x="-74" y="-26" width="34" height="12" rx="6" fill="#ffffff" opacity="0.55"/>')
    # Crack zigzag
    crack = "M -6 -34 L 12 -8 L -10 8 L 14 28 L 0 46 L 18 70 L 8 88"
    s.append(f'<path d="{crack}" fill="none" stroke="{YELLOW}" stroke-width="14" stroke-linejoin="round" stroke-linecap="round"/>')
    s.append(f'<path d="{crack}" fill="none" stroke="{ORANGE}" stroke-width="7" stroke-linejoin="round" stroke-linecap="round"/>')
    # Popped lid (rotated around left edge) + bow
    s.append(f'<g transform="translate(6,-18) rotate(-11 -92 -40)">')
    s.append(f'<rect x="-104" y="-62" width="208" height="48" rx="15" fill="url(#gLid)" stroke="{INK}" stroke-width="11"/>')
    s.append(f'<rect x="-19" y="-62" width="38" height="48" fill="url(#gRib)" stroke="{INK}" stroke-width="6"/>')
    s.append(f'<path d="M 0 -64 C -30 -102 -60 -74 -6 -58 Z" fill="url(#gRib)" stroke="{INK}" stroke-width="8" stroke-linejoin="round"/>')
    s.append(f'<path d="M 0 -64 C 30 -102 60 -74 6 -58 Z" fill="url(#gRib)" stroke="{INK}" stroke-width="8" stroke-linejoin="round"/>')
    s.append(f'<circle cx="0" cy="-63" r="13" fill="{YELLOW}" stroke="{INK}" stroke-width="7"/>')
    s.append('</g>')
    s.append('</g>')
    return "\n".join(s)


DEFS = f"""<defs>
  <linearGradient id="gPlate" x1="0" y1="0" x2="0" y2="1">
    <stop offset="0" stop-color="#2a0b4d"/><stop offset="0.55" stop-color="#180632"/><stop offset="1" stop-color="#0d0218"/>
  </linearGradient>
  <linearGradient id="gFaceW" x1="0" y1="0" x2="0" y2="1">
    <stop offset="0" stop-color="#ffffff"/><stop offset="0.55" stop-color="#ffe9ff"/><stop offset="1" stop-color="#ffbfe8"/>
  </linearGradient>
  <linearGradient id="gFaceY" x1="0" y1="0" x2="0" y2="1">
    <stop offset="0" stop-color="#fffbd1"/><stop offset="0.5" stop-color="{YELLOW}"/><stop offset="1" stop-color="{ORANGE}"/>
  </linearGradient>
  <linearGradient id="gSun" x1="0" y1="0" x2="0" y2="1">
    <stop offset="0" stop-color="#fff07a"/><stop offset="0.55" stop-color="{YELLOW}"/><stop offset="1" stop-color="{PINK}"/>
  </linearGradient>
  <linearGradient id="gBox" x1="0" y1="0" x2="0" y2="1">
    <stop offset="0" stop-color="#ff8cc4"/><stop offset="0.5" stop-color="#ff4fa0"/><stop offset="1" stop-color="#e81f7e"/>
  </linearGradient>
  <linearGradient id="gLid" x1="0" y1="0" x2="0" y2="1">
    <stop offset="0" stop-color="#ffa6d2"/><stop offset="1" stop-color="#ff3f9c"/>
  </linearGradient>
  <linearGradient id="gRib" x1="0" y1="0" x2="0" y2="1">
    <stop offset="0" stop-color="#b7fdff"/><stop offset="1" stop-color="#22dcff"/>
  </linearGradient>
</defs>"""


def wordmark_layers(d: str, tx: float, ty: float, w: float, h: float, kind: str) -> str:
    """Hotline/VHS-Schichtung: Glow, Cyan/Pink-Ghosts, Extrusion, Face."""
    out = []
    face_grad = "url(#gFaceW)" if kind == "top" else "url(#gFaceY)"
    ext_col = "#7a1157" if kind == "top" else "#9c1c4a"
    # 1) Neon-Glow (weiche breite Strokes, ohne Filter)
    out.append(P(d, tx, ty, "none", PINK, 96, 0.14))
    out.append(P(d, tx, ty, "none", CYAN, 58, 0.14))
    # 2) Chromatic Ghosts
    out.append(P(d, tx - 17, ty + 2, CYAN, INK, 24, 0.96))
    out.append(P(d, tx + 17, ty - 2, PINK, INK, 24, 0.96))
    # 3) Extrusion (blockiger 3D-Versatz nach unten)
    for dy in (10, 19, 28, 37):
        out.append(P(d, tx, ty + dy, ext_col, INK, 24, 1.0))
    # 4) Face
    out.append(P(d, tx, ty, face_grad, INK, 24, 1.0))
    # duenne Glanzkante oben (nur Kontur-Linie in weiss, leicht transparent)
    out.append(P(d, tx, ty - 3, "none", "#ffffff", 5, 0.35))
    return "\n".join(out)


def build_wordmark() -> str:
    W, H = 1200, 700
    body = []
    # Titel-Karte
    body.append(f'<rect x="18" y="18" width="{W - 36}" height="{H - 36}" rx="50" fill="url(#gPlate)"/>')
    body.append(f'<g clip-path="url(#plateClip)">')
    # Sonnenstrahlen + Retro-Sonne
    body.append(rays(600, 360, 22, 900, PINK, CYAN, 0.13))
    body.append(f'<circle cx="600" cy="360" r="166" fill="url(#gSun)" stroke="{INK}" stroke-width="10"/>')
    for i, yy in enumerate((372, 396, 420, 444, 468, 492)):
        body.append(f'<rect x="420" y="{yy}" width="360" height="{12 + i}" rx="6" fill="#140428"/>')
    # Wörter
    kd, ktx, kty, kw, kh = text_path("KISTEN", 222, 600, 204, slant=0.17, tracking=0.0, target_width=1000)
    nd, ntx, nty, nw, nh = text_path("KNACKER", 186, 600, 506, slant=0.17, tracking=0.0, target_width=1024)
    body.append('<g transform="rotate(-2.4 600 204)">')
    body.append(wordmark_layers(kd, ktx, kty, kw, kh, "top"))
    body.append('</g>')
    body.append('<g transform="rotate(2.0 600 506)">')
    body.append(wordmark_layers(nd, ntx, nty, nw, nh, "bottom"))
    body.append('</g>')
    # Starburst + geknackte Present-Kiste mittig dazwischen
    body.append(crate(600, 366, 1.0, -7.0, with_burst=True, burst_scale=1.0, shards=True))
    # Konfetti
    conf = [
        (214, 322, 11, CYAN, 24, False), (246, 452, 8, YELLOW, -18, False),
        (880, 296, 10, CYAN, 38, False), (936, 444, 11, YELLOW, -14, False),
        (824, 494, 8, HOTPINK, 26, False), (368, 380, 8, "#ffffff", 10, False),
        (430, 318, 7, YELLOW, 30, True), (778, 396, 8, YELLOW, 0, True),
        (318, 466, 7, CYAN, 0, True), (894, 362, 7, "#ffffff", 0, True),
        (286, 214, 8, HOTPINK, 36, False), (918, 220, 8, CYAN, -26, False),
        (154, 520, 7, YELLOW, 0, True), (1048, 540, 8, CYAN, 20, False),
    ]
    for x, y, sz, col, rot, circ in conf:
        body.append(confetti(x, y, sz, col, rot, circ))
    # VHS-OSD: PLAY ▶ / SP
    pd, ptx, pty, pw, ph = text_path("PLAY", 34, 64, 78, slant=0.12, anchor="left")
    body.append(P(pd, ptx, pty, CYAN, None, 0, 0.95))
    tri_x = 64 + pw + 16
    body.append(f'<polygon points="{tri_x:.1f},59 {tri_x + 28:.1f},78 {tri_x:.1f},97" fill="{CYAN}" opacity="0.95"/>')
    sd, stx, sty, sw_, sh_ = text_path("SP", 34, 1136, 78, slant=0.12, anchor="right")
    body.append(P(sd, stx, sty, HOTPINK, None, 0, 0.95))
    body.append(f'<circle cx="{1136 - sw_ - 30:.1f}" cy="78" r="8" fill="{HOTPINK}" opacity="0.95"/>')
    # VHS-Pegelbalken unten
    heights = [14, 24, 34, 18, 28, 40, 22, 16, 32, 20, 36, 26, 14, 30, 38, 22, 18, 34, 24, 16, 28, 36, 20, 12, 26, 18, 30, 22]
    colors = [CYAN, PINK, YELLOW, HOTPINK]
    x0 = 600 - (len(heights) * 18) / 2.0
    for i, hh in enumerate(heights):
        body.append(f'<rect x="{x0 + i * 18:.1f}" y="{644 - hh}" width="12" height="{hh}" rx="3" fill="{colors[i % 4]}" opacity="0.82"/>')
    # Scanlines über alles
    body.append(scanlines(34, 34, W - 68, H - 68, 8.0, 0.11))
    # Vignette-Rahmen Linien
    body.append(f'<rect x="34" y="34" width="{W - 68}" height="{H - 68}" rx="40" fill="none" stroke="{CYAN}" stroke-width="4" opacity="0.7"/>')
    body.append('</g>')
    # Neon-Rahmen der Karte (ausserhalb Clip)
    body.append(f'<rect x="18" y="18" width="{W - 36}" height="{H - 36}" rx="50" fill="none" stroke="{PINK}" stroke-width="10"/>')
    body.append(f'<rect x="27" y="27" width="{W - 54}" height="{H - 54}" rx="43" fill="none" stroke="#ffffff" stroke-width="2.5" opacity="0.35"/>')
    clip = f'<clipPath id="plateClip"><rect x="34" y="34" width="{W - 68}" height="{H - 68}" rx="40"/></clipPath>'
    return (f'<svg xmlns="http://www.w3.org/2000/svg" width="{W}" height="{H}" viewBox="0 0 {W} {H}">\n'
            f'{DEFS}\n{clip}\n' + "\n".join(body) + "\n</svg>\n")


def build_icon() -> str:
    W = H = 512
    body = []
    body.append(f'<rect x="6" y="6" width="{W - 12}" height="{H - 12}" rx="96" fill="url(#gPlate)"/>')
    body.append('<g clip-path="url(#iconClip)">')
    body.append(rays(256, 262, 20, 520, PINK, CYAN, 0.16))
    body.append(f'<circle cx="256" cy="262" r="164" fill="url(#gSun)" stroke="{INK}" stroke-width="10"/>')
    for i, yy in enumerate((286, 308, 330, 352, 374, 396)):
        body.append(f'<rect x="120" y="{yy}" width="272" height="{10 + i}" rx="5" fill="#140428"/>')
    body.append(crate(256, 268, 1.32, -8.0, with_burst=True, burst_scale=1.0, shards=True))
    conf = [
        (96, 150, 9, CYAN, 22, False), (422, 172, 9, YELLOW, -20, False),
        (88, 372, 9, YELLOW, 34, False), (420, 366, 9, CYAN, 12, False),
        (168, 96, 7, HOTPINK, 0, True), (356, 424, 7, "#ffffff", 0, True),
        (80, 260, 6, HOTPINK, 0, True), (438, 268, 6, YELLOW, 0, True),
    ]
    for x, y, sz, col, rot, circ in conf:
        body.append(confetti(x, y, sz, col, rot, circ))
    body.append(scanlines(10, 10, W - 20, H - 20, 9.0, 0.11))
    body.append('</g>')
    body.append(f'<rect x="6" y="6" width="{W - 12}" height="{H - 12}" rx="96" fill="none" stroke="{PINK}" stroke-width="12"/>')
    body.append(f'<rect x="20" y="20" width="{W - 40}" height="{H - 40}" rx="82" fill="none" stroke="{CYAN}" stroke-width="4" opacity="0.8"/>')
    clip = f'<clipPath id="iconClip"><rect x="18" y="18" width="{W - 36}" height="{H - 36}" rx="84"/></clipPath>'
    return (f'<svg xmlns="http://www.w3.org/2000/svg" width="{W}" height="{H}" viewBox="0 0 {W} {H}">\n'
            f'{DEFS}\n{clip}\n' + "\n".join(body) + "\n</svg>\n")


def build_adaptive_foreground() -> str:
    W = H = 432
    body = []
    body.append(crate(216, 218, 0.92, -8.0, with_burst=True, burst_scale=0.94, shards=False))
    conf = [
        (86, 150, 7, CYAN, 22, False), (348, 160, 7, YELLOW, -20, False),
        (92, 318, 7, YELLOW, 30, False), (342, 310, 7, CYAN, 14, False),
        (160, 90, 5, HOTPINK, 0, True), (288, 348, 5, "#ffffff", 0, True),
    ]
    for x, y, sz, col, rot, circ in conf:
        body.append(confetti(x, y, sz, col, rot, circ))
    return (f'<svg xmlns="http://www.w3.org/2000/svg" width="{W}" height="{H}" viewBox="0 0 {W} {H}">\n'
            f'{DEFS}\n' + "\n".join(body) + "\n</svg>\n")


def build_adaptive_background() -> str:
    W = H = 432
    body = []
    body.append(f'<rect x="0" y="0" width="{W}" height="{H}" fill="url(#gPlate)"/>')
    body.append('<g clip-path="url(#abClip)">')
    body.append(rays(216, 218, 20, 520, PINK, CYAN, 0.15))
    body.append(f'<circle cx="216" cy="218" r="150" fill="url(#gSun)" opacity="0.9"/>')
    for i, yy in enumerate((238, 258, 278, 298, 318, 338)):
        body.append(f'<rect x="90" y="{yy}" width="252" height="{9 + i}" rx="5" fill="#140428"/>')
    body.append(scanlines(0, 0, W, H, 8.0, 0.12))
    body.append('</g>')
    clip = f'<clipPath id="abClip"><rect x="0" y="0" width="{W}" height="{H}"/></clipPath>'
    return (f'<svg xmlns="http://www.w3.org/2000/svg" width="{W}" height="{H}" viewBox="0 0 {W} {H}">\n'
            f'{DEFS}\n{clip}\n' + "\n".join(body) + "\n</svg>\n")


def main() -> None:
    assets = os.path.join(ROOT, "assets")
    os.makedirs(os.path.join(assets, "launcher_icons"), exist_ok=True)
    files = {
        os.path.join(assets, "logo_wordmark.svg"): build_wordmark(),
        os.path.join(assets, "icon.svg"): build_icon(),
        os.path.join(assets, "adaptive_foreground.svg"): build_adaptive_foreground(),
        os.path.join(assets, "adaptive_background.svg"): build_adaptive_background(),
    }
    for path, content in files.items():
        with open(path, "w", encoding="utf-8") as f:
            f.write(content)
        print("WROTE", os.path.relpath(path, ROOT), len(content), "bytes")


if __name__ == "__main__":
    sys.exit(main())
