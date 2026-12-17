#!/usr/bin/env python3
"""Erzeugt 3 Crack-Decal-Texturen (Wachstumsstufen 1..3) für die Riss-Kiste.

Transparentes PNG (192x192): dunkle Outline (#3d0d5c), gelber Riss (#ffd24a),
heller Kern (#fff6b8). Stufe 1 = kurzer Riss, Stufe 2 = länger + 1 Abzweig,
Stufe 3 = voller Riss + 2 Abzweige + Splitter.
"""
from __future__ import annotations

import math
import os
import random

from PIL import Image, ImageDraw

ROOT = os.path.dirname(os.path.dirname(os.path.dirname(os.path.abspath(__file__))))
OUT = os.path.join(ROOT, "assets", "decals")
SIZE = 192
SS = 2  # supersampling
W = SIZE * SS

INK = (61, 13, 92, 255)
YELLOW = (255, 214, 74, 255)
CORE = (255, 247, 191, 255)


def stroke(d: ImageDraw.ImageDraw, pts: list[tuple[float, float]], width: float, col) -> None:
    r = width / 2.0
    for i in range(len(pts) - 1):
        d.line([pts[i], pts[i + 1]], fill=col, width=int(round(width)))
    for (x, y) in pts:
        d.ellipse([x - r, y - r, x + r, y + r], fill=col)


def crack_points(rng: random.Random, n: int, start: tuple[float, float], end: tuple[float, float], jitter: float) -> list[tuple[float, float]]:
    pts = []
    for i in range(n):
        t = i / max(1, n - 1)
        x = start[0] + (end[0] - start[0]) * t
        y = start[1] + (end[1] - start[1]) * t
        if 0 < i < n - 1:
            x += rng.uniform(-jitter, jitter)
            y += rng.uniform(-jitter, jitter)
        pts.append((x, y))
    return pts


def build_stage(stage: int) -> Image.Image:
    rng = random.Random(1000 + stage * 17)
    # Koordinaten in 192er-Raum, dann mit SS skalieren
    scale = W / SIZE
    img = Image.new("RGBA", (W, W), (0, 0, 0, 0))
    d = ImageDraw.Draw(img)

    # Haupt-Riss: von unten-links nach oben-rechts, waechst mit Stage
    full_start = (34.0, 154.0)
    full_end = (160.0, 38.0)
    frac = [0.56, 0.80, 1.0][stage - 1]
    end = (full_start[0] + (full_end[0] - full_start[0]) * frac,
           full_start[1] + (full_end[1] - full_start[1]) * frac)
    npts = [5, 7, 9][stage - 1]
    main = crack_points(rng, npts, full_start, end, 15.0)
    # In Grosskoordinaten
    main = [(x * scale, y * scale) for x, y in main]

    paths: list[tuple[list[tuple[float, float]], float]] = [(main, 1.0)]

    # Abzweige
    branches = [0, 1, 2][stage - 1]
    for bi in range(branches):
        idx = 2 + bi * 2
        if idx >= len(main) - 1:
            idx = max(1, len(main) - 2)
        bx, by = main[idx]
        ang = math.radians(-120.0 + bi * 105.0 + rng.uniform(-20, 20))
        blen = (52.0 + 14.0 * stage) * scale
        p1 = (bx + math.cos(ang) * blen * 0.55, by + math.sin(ang) * blen * 0.55)
        p2 = (p1[0] + math.cos(ang + 0.7) * blen * 0.45, p1[1] + math.sin(ang + 0.7) * blen * 0.45)
        p3 = (p2[0] + math.cos(ang - 0.6) * blen * 0.30, p2[1] + math.sin(ang - 0.6) * blen * 0.30)
        paths.append(([ (bx, by), p1, p2, p3 ], 0.68))

    # Splitter (nur Stage 3)
    chips: list[tuple[float, float, float, float]] = []
    if stage == 3:
        for _ in range(4):
            a = rng.uniform(0, math.tau)
            r = rng.uniform(70, 86) * scale
            cx, cy = 96 * scale + math.cos(a) * r, 96 * scale + math.sin(a) * r
            chips.append((cx, cy, rng.uniform(14, 22) * scale, rng.uniform(0, math.pi)))

    # Zeichnen: Outline, Yellow, Core (erst alle Pfade je Schicht, damit Outline ueberall drunter liegt)
    for col, w_out, w_mid, w_core in ((INK, 22.0 * scale, 16.0 * scale, 12.0 * scale),):
        # 1) Outline aller Pfade + Chips
        for pts, wf in paths:
            stroke(d, pts, w_out * wf, INK)
        for cx, cy, sz, rot in chips:
            _chip(d, cx, cy, sz + 8 * scale, rot, INK)
        # 2) Yellow
        for pts, wf in paths:
            stroke(d, pts, w_mid * wf, YELLOW)
        for cx, cy, sz, rot in chips:
            _chip(d, cx, cy, sz, rot, YELLOW)
        # 3) Core (duenn, leicht versetzt -> Glanz)
        for pts, wf in paths:
            stroke(d, pts, w_core * wf, CORE)
        for cx, cy, sz, rot in chips:
            _chip(d, cx, cy, sz * 0.45, rot, CORE)

    img = img.resize((SIZE, SIZE), Image.LANCZOS)
    return img


def _chip(d: ImageDraw.ImageDraw, cx: float, cy: float, sz: float, rot: float, col) -> None:
    pts = []
    for i in range(3):
        a = rot + i * math.tau / 3.0
        pts.append((cx + math.cos(a) * sz, cy + math.sin(a) * sz))
    d.polygon(pts, fill=col)


def main() -> None:
    os.makedirs(OUT, exist_ok=True)
    for stage in (1, 2, 3):
        path = os.path.join(OUT, f"crack_stage{stage}.png")
        build_stage(stage).save(path)
        print("WROTE", os.path.relpath(path, ROOT))


if __name__ == "__main__":
    main()
