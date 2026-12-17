#!/usr/bin/env python3
"""Bereitet das offizielle Kistenknacker-Maskottchen-Logo fürs Spiel auf.

- tools/logo/source.png: Original (2048x2048, weißer Hintergrund)
- entfernt den weißen Hintergrund per Flood-Fill von den Rändern (innere Weißflächen
  wie Augen/Glanzpunkte bleiben erhalten)
- schneidet auf den Inhalt zu und skaliert auf 1024 px -> assets/logo_mascot.png
- erzeugt App-Icon (512), Windows-ICO, Android-Launcher-Icons (192 + Adaptive 432)
"""
from __future__ import annotations

import os
import subprocess
import sys
from collections import deque

from PIL import Image, ImageChops, ImageDraw

ROOT = os.path.dirname(os.path.dirname(os.path.dirname(os.path.abspath(__file__))))
SRC = os.path.join(ROOT, "tools", "logo", "source.png")
OUT_LOGO = os.path.join(ROOT, "assets", "logo_mascot.png")


def is_bg(r: int, g: int, b: int) -> bool:
    return min(r, g, b) >= 205 and (max(r, g, b) - min(r, g, b)) <= 16


def remove_white_bg(im: Image.Image) -> Image.Image:
    w, h = im.size
    px = im.load()
    bg = bytearray(w * h)
    q: deque[tuple[int, int]] = deque()

    def seed(x: int, y: int) -> None:
        i = y * w + x
        if not bg[i]:
            r, g, b, _a = px[x, y]
            if is_bg(r, g, b):
                bg[i] = 1
                q.append((x, y))

    for x in range(w):
        seed(x, 0)
        seed(x, h - 1)
    for y in range(h):
        seed(0, y)
        seed(w - 1, y)
    while q:
        x, y = q.popleft()
        if x > 0:
            i = y * w + x - 1
            if not bg[i]:
                r, g, b, _a = px[x - 1, y]
                if is_bg(r, g, b):
                    bg[i] = 1
                    q.append((x - 1, y))
        if x < w - 1:
            i = y * w + x + 1
            if not bg[i]:
                r, g, b, _a = px[x + 1, y]
                if is_bg(r, g, b):
                    bg[i] = 1
                    q.append((x + 1, y))
        if y > 0:
            i = (y - 1) * w + x
            if not bg[i]:
                r, g, b, _a = px[x, y - 1]
                if is_bg(r, g, b):
                    bg[i] = 1
                    q.append((x, y - 1))
        if y < h - 1:
            i = (y + 1) * w + x
            if not bg[i]:
                r, g, b, _a = px[x, y + 1]
                if is_bg(r, g, b):
                    bg[i] = 1
                    q.append((x, y + 1))
    for y in range(h):
        row = y * w
        for x in range(w):
            if bg[row + x]:
                r, g, b, _a = px[x, y]
                px[x, y] = (r, g, b, 0)
    return im


def drop_specks(im: Image.Image, min_area: int = 350) -> Image.Image:
    """Entfernt winzige, abgetrennte Staub-/Schatten-Reste (Alpha-Inseln)."""
    w, h = im.size
    px = im.load()
    seen = bytearray(w * h)
    for y0 in range(h):
        for x0 in range(w):
            start = y0 * w + x0
            if seen[start] or px[x0, y0][3] <= 16:
                continue
            comp = [(x0, y0)]
            seen[start] = 1
            qi = 0
            while qi < len(comp):
                cx, cy = comp[qi]
                qi += 1
                for dx, dy in ((1, 0), (-1, 0), (0, 1), (0, -1)):
                    nx, ny = cx + dx, cy + dy
                    if 0 <= nx < w and 0 <= ny < h:
                        idx = ny * w + nx
                        if not seen[idx] and px[nx, ny][3] > 16:
                            seen[idx] = 1
                            comp.append((nx, ny))
            if len(comp) < min_area:
                for cx, cy in comp:
                    r, g, b, _a = px[cx, cy]
                    px[cx, cy] = (r, g, b, 0)
    return im


def crop_art(im: Image.Image, pad: int = 18) -> Image.Image:
    bbox = im.split()[3].getbbox()
    if bbox is None:
        return im
    x0 = max(0, bbox[0] - pad)
    y0 = max(0, bbox[1] - pad)
    x1 = min(im.width, bbox[2] + pad)
    y1 = min(im.height, bbox[3] + pad)
    return im.crop((x0, y0, x1, y1))


def rounded_mask(size: int, radius: int) -> Image.Image:
    m = Image.new("L", (size, size), 0)
    d = ImageDraw.Draw(m)
    d.rounded_rectangle((0, 0, size - 1, size - 1), radius=radius, fill=255)
    return m


def vertical_gradient(size: int, top: tuple[int, int, int], bottom: tuple[int, int, int]) -> Image.Image:
    g = Image.new("RGB", (size, size))
    px = g.load()
    for y in range(size):
        t = y / max(1, size - 1)
        col = tuple(int(top[i] + (bottom[i] - top[i]) * t) for i in range(3))
        for x in range(size):
            px[x, y] = col
    return g.convert("RGBA")


def fit_art(art: Image.Image, box: int) -> Image.Image:
    a = art.copy()
    a.thumbnail((box, box), Image.LANCZOS)
    return a


def make_badge_icon(art: Image.Image, size: int, art_ratio: float = 0.92, radius_ratio: float = 0.22) -> Image.Image:
    radius = int(size * radius_ratio)
    mask = rounded_mask(size, radius)
    bg = vertical_gradient(size, (255, 252, 243), (255, 226, 188))
    canvas = Image.new("RGBA", (size, size), (0, 0, 0, 0))
    canvas.paste(bg, (0, 0), mask)
    a = fit_art(art, int(size * art_ratio))
    layer = Image.new("RGBA", (size, size), (0, 0, 0, 0))
    layer.alpha_composite(a, ((size - a.width) // 2, (size - a.height) // 2))
    la = layer.split()[3]
    layer.putalpha(ImageChops.multiply(la, mask))
    canvas.alpha_composite(layer)
    # dünner weißer Rand innen für sauberes App-Icon-Gefühl
    border = Image.new("RGBA", (size, size), (0, 0, 0, 0))
    bd = ImageDraw.Draw(border)
    bw = max(3, size // 52)
    bd.rounded_rectangle((bw // 2, bw // 2, size - 1 - bw // 2, size - 1 - bw // 2), radius=radius - bw // 2,
                         outline=(255, 255, 255, 235), width=bw)
    canvas.alpha_composite(border)
    return canvas


def main() -> None:
    if not os.path.exists(SRC):
        print("missing source:", SRC)
        sys.exit(1)
    im = Image.open(SRC).convert("RGBA")
    im = remove_white_bg(im)
    art = crop_art(im)
    art = drop_specks(art)
    art = crop_art(art, 12)
    print("cropped art:", art.size)
    # Menü-Logo: max. 1024 px, transparent
    logo = art.copy()
    logo.thumbnail((1024, 1024), Image.LANCZOS)
    logo.save(OUT_LOGO)
    print("WROTE", os.path.relpath(OUT_LOGO, ROOT), logo.size)

    assets = os.path.join(ROOT, "assets")
    icons_dir = os.path.join(assets, "launcher_icons")
    os.makedirs(icons_dir, exist_ok=True)
    # App-Icon 512 + 192
    make_badge_icon(art, 512).save(os.path.join(assets, "icon_512.png"))
    make_badge_icon(art, 192).save(os.path.join(icons_dir, "main_192x192.png"))
    # Android Adaptive: Vordergrund transparent (Safe Zone), Hintergrund warmes Candy-Creme
    fg = Image.new("RGBA", (432, 432), (0, 0, 0, 0))
    a = fit_art(art, 300)
    fg.alpha_composite(a, ((432 - a.width) // 2, (432 - a.height) // 2))
    fg.save(os.path.join(icons_dir, "adaptive_foreground_432x432.png"))
    vertical_gradient(432, (255, 252, 243), (255, 224, 184)).save(os.path.join(icons_dir, "adaptive_background_432x432.png"))
    subprocess.run(["magick", os.path.join(assets, "icon_512.png"), "-define", "icon:auto-resize=256,128,64,48,32,16", os.path.join(assets, "icon.ico")], check=True)
    print("WROTE icons + icon.ico")


if __name__ == "__main__":
    main()
