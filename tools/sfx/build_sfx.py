#!/usr/bin/env python3
"""Synthetisiert zusätzliche Soundeffekte (100 % lizenzfrei, keine Samples).

Erzeugt assets/sfx/crack_hit.wav: sattiger Impact beim Klick auf die Riss-Zelle
(Tiefton-Thump + knuspriges Knistern + heller Ping). Wird im Spiel pro Hit
höher gepitcht, damit jeder weitere Treffer belohnender klingt.
"""
from __future__ import annotations

import math
import os
import random
import struct
import wave

ROOT = os.path.dirname(os.path.dirname(os.path.dirname(os.path.abspath(__file__))))
SR = 44100
rng = random.Random(1337)


def build_crack_hit() -> list[float]:
    dur = 0.34
    n = int(SR * dur)
    samples = [0.0] * n
    # 1) Tiefton-Thump (Sinus-Sweep 160 -> 55 Hz, schneller Abfall)
    phase = 0.0
    for i in range(n):
        t = i / SR
        freq = 55.0 + 110.0 * math.exp(-t * 38.0)
        phase += 2.0 * math.pi * freq / SR
        env = math.exp(-t * 20.0)
        samples[i] += math.sin(phase) * env * 0.75
    # 2) Knuspriges Knistern/Crunch: kurze Noise-Bursts mit Hüllkurve + Band-Filter
    lp = 0.0
    for i in range(int(SR * 0.16)):
        t = i / SR
        white = rng.uniform(-1.0, 1.0)
        lp += (white - lp) * 0.35  # Tiefpass
        # mehrere Gatelücken wie geplatzte Späne
        gate = 0.35 + 0.65 * (1.0 if math.sin(t * 210.0 + math.sin(t * 73.0)) > -0.2 else 0.15)
        env = math.exp(-t * 15.0)
        samples[i] += (lp * 0.85 + (white - lp) * 0.25) * env * gate * 0.55
    # 3) Heller Holz-Ping (1320 Hz + 1980 Hz) — kurzer "Reward"-Glitzer
    for i in range(int(SR * 0.24)):
        t = i / SR
        env = math.exp(-t * 26.0) * (1.0 - math.exp(-t * 900.0))
        samples[i] += (math.sin(2.0 * math.pi * 1320.0 * t) * 0.26 + math.sin(2.0 * math.pi * 1980.0 * t) * 0.12) * env
    # 4) Kurzer Fade-out + Normalisierung
    fade = int(SR * 0.03)
    for i in range(fade):
        samples[n - 1 - i] *= i / fade
    peak = max(1e-9, max(abs(s) for s in samples))
    return [s / peak * 0.92 for s in samples]


def write_wav(path: str, samples: list[float]) -> None:
    os.makedirs(os.path.dirname(path), exist_ok=True)
    with wave.open(path, "wb") as w:
        w.setnchannels(1)
        w.setsampwidth(2)
        w.setframerate(SR)
        frames = b"".join(struct.pack("<h", int(max(-1.0, min(1.0, s)) * 32767)) for s in samples)
        w.writeframes(frames)


def main() -> None:
    out = os.path.join(ROOT, "assets", "sfx", "crack_hit.wav")
    write_wav(out, build_crack_hit())
    print("WROTE", os.path.relpath(out, ROOT))


if __name__ == "__main__":
    main()
