#!/usr/bin/env python3
"""Erzeugt 3 hochaufloesende Crack-Decal-Texturen (Wachstumsstufen 1..3) fuer die Kisten.

512x512 RGBA, transparent, 3x Supersampling. Statt dicker gelber "Wurm"-Linien:
scharfe, spitz zulaufende Spinnennetz-Risse mit dunkler Tiefe (Indigo-Outline),
neon-cyanem Koerper, weissem Glutkern, weichem Glow und kleinen Splitter-Chips.

Stufe 1 = kleiner Impact-Stern (5 Hauptrisse + kurze Abzweige)
Stufe 2 = mittleres Netz (7 Hauptrisse + Abzweige + Querverbindungen)
Stufe 3 = grosser Shatter (9 Hauptrisse + Abzweige + Netz + Splitter)
"""
from __future__ import annotations

import math
import os
import random

from PIL import Image, ImageDraw, ImageFilter

ROOT = os.path.dirname(os.path.dirname(os.path.dirname(os.path.abspath(__file__))))
OUT = os.path.join(ROOT, "assets", "decals")
SIZE = 512
SS = 3
W = SIZE * SS
C = W * 0.5
HALF = W * 0.47

INK = (34, 7, 58, 255)
CYAN = (70, 231, 255, 255)
CORE = (255, 252, 255, 255)
GLOW = (86, 236, 255, 255)


def _ribbon(pts: list[tuple[float, float]], widths: list[float], mult: float) -> list[tuple[float, float]]:
    """Baut ein spitz zulaufendes Polygon um eine Polylinie (variierende Halbbreiten)."""
    n = len(pts)
    if n < 2:
        return []
    left: list[tuple[float, float]] = []
    right: list[tuple[float, float]] = []
    for i in range(n):
        p = pts[i]
        if i == 0:
            tx, ty = pts[1][0] - p[0], pts[1][1] - p[1]
        elif i == n - 1:
            tx, ty = p[0] - pts[n - 2][0], p[1] - pts[n - 2][1]
        else:
            tx, ty = pts[i + 1][0] - pts[i - 1][0], pts[i + 1][1] - pts[i - 1][1]
        ln = math.hypot(tx, ty) or 1.0
        nx, ny = -ty / ln, tx / ln
        w = widths[i] * mult
        left.append((p[0] + nx * w, p[1] + ny * w))
        right.append((p[0] - nx * w, p[1] - ny * w))
    return left + right[::-1]


def _widths(w0: float, n: int) -> list[float]:
    out: list[float] = []
    for i in range(n):
        t = i / float(max(1, n - 1))
        # breit am Ursprung, spitz zulaufend zur Spitze
        out.append(w0 * ((1.0 - t) ** 0.85))
    return out


def _jagged(rng: random.Random, start: tuple[float, float], angle: float, length: float, steps: int, max_r: float) -> list[tuple[float, float]]:
    pts = [start]
    cur = start
    a = angle
    for i in range(steps):
        seg = (length / steps) * rng.uniform(0.72, 1.28)
        a += rng.uniform(-0.34, 0.34)
        nxt = (cur[0] + math.cos(a) * seg, cur[1] + math.sin(a) * seg)
        dx, dy = nxt[0] - C, nxt[1] - C
        r = math.hypot(dx, dy)
        if r > max_r:
            dx *= max_r / r
            dy *= max_r / r
            nxt = (C + dx, C + dy)
        pts.append(nxt)
        cur = nxt
    return pts


def _build_cracks(rng: random.Random, stage: int) -> list[dict]:
    """Erzeugt die Riss-Geometrie (Hauptrisse, Abzweige, Querverbindungen)."""
    cfg = {
        1: {"mains": 5, "main_w": 0.0092, "len": 0.44, "branches": 1, "web": 0, "shards": 4},
        2: {"mains": 7, "main_w": 0.0100, "len": 0.61, "branches": 2, "web": 2, "shards": 7},
        3: {"mains": 9, "main_w": 0.0112, "len": 0.77, "branches": 3, "web": 6, "shards": 12},
    }[stage]
    cracks: list[dict] = []
    mains: list[dict] = []
    base_angle = rng.uniform(0.0, math.tau)
    for i in range(cfg["mains"]):
        ang = base_angle + (i / cfg["mains"]) * math.tau + rng.uniform(-0.22, 0.22)
        length = HALF * cfg["len"] * rng.uniform(0.78, 1.06)
        # Start leicht vom Zentrum versetzt (Krater)
        start = (C + math.cos(ang) * W * 0.004, C + math.sin(ang) * W * 0.004)
        steps = 6 + stage
        pts = _jagged(rng, start, ang, length, steps, HALF * 0.985)
        w0 = cfg["main_w"] * W * rng.uniform(0.82, 1.1)
        main = {"pts": pts, "widths": _widths(w0, len(pts)), "w0": w0, "kind": "main"}
        mains.append(main)
        cracks.append(main)
        # Abzweige: spitz von einem Punkt auf dem Hauptriss nach aussen
        for _b in range(cfg["branches"]):
            idx = rng.randint(max(1, len(pts) // 4), max(1, len(pts) - 2))
            p = pts[idx]
            # Mutterwinkel an dieser Stelle schaetzen
            prev = pts[idx - 1]
            mother = math.atan2(p[1] - prev[1], p[0] - prev[0])
            side = 1.0 if rng.random() < 0.5 else -1.0
            b_ang = mother + side * rng.uniform(0.55, 1.05)
            b_len = length * rng.uniform(0.30, 0.48)
            b_steps = 3 + stage
            b_pts = _jagged(rng, p, b_ang, b_len, b_steps, HALF * 0.985)
            b_w = w0 * rng.uniform(0.48, 0.64) * max(0.35, 1.0 - idx / float(len(pts)))
            cracks.append({"pts": b_pts, "widths": _widths(b_w, len(b_pts)), "w0": b_w, "kind": "branch"})
    # Querverbindungen zwischen benachbarten Hauptrissen (Spinnennetz)
    for k in range(cfg["web"]):
        i = k % len(mains)
        j = (i + 1) % len(mains)
        ti = rng.uniform(0.38, 0.78)
        tj = min(0.88, max(0.3, ti + rng.uniform(-0.14, 0.14)))
        pi = mains[i]["pts"][int(round(ti * (len(mains[i]["pts"]) - 1)))]
        pj = mains[j]["pts"][int(round(tj * (len(mains[j]["pts"]) - 1)))]
        mid = ((pi[0] + pj[0]) * 0.5, (pi[1] + pj[1]) * 0.5)
        # leichte Biegung nach innen
        mid = (mid[0] + (C - mid[0]) * 0.10 + rng.uniform(-W * 0.01, W * 0.01),
               mid[1] + (C - mid[1]) * 0.10 + rng.uniform(-W * 0.01, W * 0.01))
        pts = [pi, mid, pj]
        w0 = cfg["main_w"] * W * 0.42
        cracks.append({"pts": pts, "widths": _widths(w0, 3), "w0": w0, "kind": "web"})
    return cracks


def _draw_chips(d: ImageDraw.ImageDraw, rng: random.Random, stage: int, cracks: list[dict]) -> None:
    """Kleine dunkle Splitter + Glanzkanten rund um die Bruchstellen."""
    count = {1: 4, 2: 7, 3: 12}[stage]
    for _ in range(count):
        # Position entlang eines Hauptrisses
        cr = cracks[rng.randrange(min(len(cracks), {1: 5, 2: 7, 3: 9}[stage]))]
        pts = cr["pts"]
        p = pts[rng.randint(1, len(pts) - 1)]
        ang = rng.uniform(0, math.tau)
        dist = W * rng.uniform(0.018, 0.05)
        cx = p[0] + math.cos(ang) * dist
        cy = p[1] + math.sin(ang) * dist
        size = W * rng.uniform(0.007, 0.013)
        rot = rng.uniform(0, math.tau)
        tri = []
        for k in range(3):
            a = rot + k * math.tau / 3 + rng.uniform(-0.25, 0.25)
            rr = size * rng.uniform(0.65, 1.25)
            tri.append((cx + math.cos(a) * rr, cy + math.sin(a) * rr))
        d.polygon(tri, fill=INK)
        # kleine helle Kante
        inner = [(cx + (x - cx) * 0.48, cy + (y - cy) * 0.48) for x, y in tri]
        d.line([inner[0], inner[1]], fill=CYAN, width=max(1, int(W * 0.0022)))


def _draw_paths(d: ImageDraw.ImageDraw, cracks: list[dict], mult: float, color: tuple[int, int, int, int]) -> None:
    for cr in cracks:
        poly = _ribbon(cr["pts"], cr["widths"], mult)
        if poly:
            d.polygon(poly, fill=color)


def build_stage(stage: int) -> Image.Image:
    rng = random.Random(4200 + stage * 131)
    cracks = _build_cracks(rng, stage)
    main_w = {1: 0.0092, 2: 0.0100, 3: 0.0112}[stage] * W

    # 1) weicher Neon-Glow (breit, geblurrt, hinter allem)
    glow = Image.new("RGBA", (W, W), (0, 0, 0, 0))
    gd = ImageDraw.Draw(glow)
    _draw_paths(gd, cracks, 2.9, GLOW)
    # Krater-Glow
    gr = main_w * 3.6
    gd.ellipse([C - gr, C - gr, C + gr, C + gr], fill=GLOW)
    glow = glow.filter(ImageFilter.GaussianBlur(radius=7.0 * SS))
    glow.putalpha(glow.getchannel("A").point(lambda a: int(a * 0.62)))
    out = Image.new("RGBA", (W, W), (0, 0, 0, 0))
    out = Image.alpha_composite(out, glow)

    # 2) dunkle Indigo-Outline (gibt Tiefe auf jedem Kistenmaterial)
    ink_layer = Image.new("RGBA", (W, W), (0, 0, 0, 0))
    d = ImageDraw.Draw(ink_layer)
    _draw_paths(d, cracks, 2.35, INK)
    # Krater: unregulaeres dunkles Loch mit Risszacken
    crater = []
    n_cr = 11
    cr_r = main_w * 3.3
    for k in range(n_cr):
        a = k / n_cr * math.tau + rng.uniform(-0.18, 0.18)
        rr = cr_r * rng.uniform(0.72, 1.25)
        crater.append((C + math.cos(a) * rr, C + math.sin(a) * rr))
    d.polygon(crater, fill=INK)
    _draw_chips(d, rng, stage, cracks)
    out = Image.alpha_composite(out, ink_layer)

    # 3) Neon-cyaner Risskoerper
    body_layer = Image.new("RGBA", (W, W), (0, 0, 0, 0))
    d = ImageDraw.Draw(body_layer)
    _draw_paths(d, cracks, 1.0, CYAN)
    cr_inner = [(C + (x - C) * 0.62, C + (y - C) * 0.62) for x, y in crater]
    d.polygon(cr_inner, fill=CYAN)
    out = Image.alpha_composite(out, body_layer)

    # 4) weiss-heisser Kern (duenn, spitz)
    core_layer = Image.new("RGBA", (W, W), (0, 0, 0, 0))
    d = ImageDraw.Draw(core_layer)
    _draw_paths(d, cracks, 0.42, CORE)
    cr_core = [(C + (x - C) * 0.30, C + (y - C) * 0.30) for x, y in crater]
    d.polygon(cr_core, fill=CORE)
    out = Image.alpha_composite(out, core_layer)

    return out.resize((SIZE, SIZE), Image.Resampling.LANCZOS)


def main() -> None:
    os.makedirs(OUT, exist_ok=True)
    for stage in (1, 2, 3):
        img = build_stage(stage)
        path = os.path.join(OUT, f"crack_stage{stage}.png")
        img.save(path)
        print("WROTE", os.path.relpath(path, ROOT))


if __name__ == "__main__":
    main()
