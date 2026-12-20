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


def build_crit() -> list[float]:
	## Satterer, belohnender Crit-Klang statt hohem Ping:
	## 1) tiefer Sub-Thump (Sweep ~163 -> 48 Hz), 2) dunkler Crunch-Transient,
	## 3) warmer G-Dur-Akkord mit gestaffeltem Aufblitzen (G3/G4/B4/D5/G5, max ~784 Hz),
	## 4) leiser hoher Schimmer (nur ~1568/1976 Hz, sehr leise). Kein Kreischen.
	dur = 0.62
	n = int(SR * dur)
	samples = [0.0] * n
	# 1) Sub-Punch
	phase = 0.0
	for i in range(n):
		t = i / SR
		freq = 48.0 + 115.0 * math.exp(-t * 26.0)
		phase += 2.0 * math.pi * freq / SR
		env = (1.0 - math.exp(-t * 500.0)) * math.exp(-t * 12.0)
		samples[i] += math.sin(phase) * env * 0.85
	# 2) Dunkler Crunch (Tiefpass, kein schrilles Rauschen)
	lp = 0.0
	for i in range(int(SR * 0.14)):
		t = i / SR
		white = rng.uniform(-1.0, 1.0)
		lp += (white - lp) * 0.18
		env = math.exp(-t * 28.0)
		samples[i] += lp * env * 0.45
	# 3) Warmer G-Dur-Akkord, Töne blitzen nacheinander auf
	notes = [
		(196.00, 0.000, 0.24, 9.0),   # G3
		(392.00, 0.000, 0.34, 7.5),   # G4
		(493.88, 0.035, 0.30, 7.0),   # B4
		(587.33, 0.070, 0.26, 6.5),   # D5
		(783.99, 0.110, 0.21, 6.0),   # G5
	]
	for freq, delay, amp, decay in notes:
		start = int(SR * delay)
		for i in range(start, n):
			t = (i - start) / SR
			env = (1.0 - math.exp(-t * 350.0)) * math.exp(-t * decay)
			s = (
				math.sin(2.0 * math.pi * freq * t) * 0.78
				+ math.sin(2.0 * math.pi * freq * 2.0 * t) * 0.12
				+ math.sin(2.0 * math.pi * freq * 3.0 * t) * 0.04
			)
			samples[i] += s * env * amp
	# 4) Sehr leiser Glitzer-Schimmer (kurz, stark gedämpft)
	for freq, delay, amp in [(1567.98, 0.12, 0.055), (1975.53, 0.16, 0.035)]:
		start = int(SR * delay)
		for i in range(start, n):
			t = (i - start) / SR
			env = (1.0 - math.exp(-t * 220.0)) * math.exp(-t * 11.0)
			samples[i] += math.sin(2.0 * math.pi * freq * t) * env * amp
	# 5) Sanftes Ein-/Ausblenden gegen Klicks + Normalisierung
	fade_in = int(SR * 0.004)
	for i in range(min(fade_in, n)):
		samples[i] *= i / fade_in
	fade_out = int(SR * 0.07)
	for i in range(fade_out):
		samples[n - 1 - i] *= i / fade_out
	peak = max(1e-9, max(abs(s) for s in samples))
	return [s / peak * 0.90 for s in samples]


def write_wav(path: str, samples: list[float]) -> None:
    os.makedirs(os.path.dirname(path), exist_ok=True)
    with wave.open(path, "wb") as w:
        w.setnchannels(1)
        w.setsampwidth(2)
        w.setframerate(SR)
        frames = b"".join(struct.pack("<h", int(max(-1.0, min(1.0, s)) * 32767)) for s in samples)
        w.writeframes(frames)


def main() -> None:
	rng.seed = 1337
	out = os.path.join(ROOT, "assets", "sfx", "crack_hit.wav")
	write_wav(out, build_crack_hit())
	print("WROTE", os.path.relpath(out, ROOT))
	out_crit = os.path.join(ROOT, "assets", "sfx", "crit.wav")
	write_wav(out_crit, build_crit())
	print("WROTE", os.path.relpath(out_crit, ROOT))


if __name__ == "__main__":
    main()
