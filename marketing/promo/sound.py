#!/usr/bin/env python3
"""A quiet, original sound bed for the promos: a low pad (A minor → F → C → G), a soft pulse,
and an airy whoosh into each scene cut. Synthesized here, so there is nothing to license.
Usage: sound.py out.wav seconds cut1,cut2,..."""
import sys, wave
import numpy as np

out, secs, cuts = sys.argv[1], float(sys.argv[2]), [float(c) for c in sys.argv[3].split(",") if c]
SR = 44100
t = np.arange(int(SR * secs)) / SR
mix = np.zeros_like(t)
chords = [[220.0, 261.63, 329.63], [174.61, 220.0, 261.63], [130.81, 196.0, 261.63], [196.0, 246.94, 293.66]]
seg = secs / len(chords)
for i, ch in enumerate(chords):
    a, b = i * seg, (i + 1) * seg
    env = np.clip(np.minimum((t - a) / 0.8, (b + 0.6 - t) / 0.8), 0, 1) * ((t >= a - 0.1) & (t < b + 0.6))
    for f in ch:
        for det in (-0.6, 0.6):   # gentle chorus
            mix += 0.045 * env * np.sin(2 * np.pi * (f + det) * t) * (0.7 + 0.3 * np.sin(2 * np.pi * 0.15 * t))
        mix += 0.02 * env * np.sin(2 * np.pi * f / 2 * t)
# soft pulse, 100 bpm
beat = 60 / 100
ph = (t % beat) / beat
mix += 0.10 * np.exp(-ph * 18) * np.sin(2 * np.pi * 55 * t) * (t > 0.3)
# whoosh into each cut: filtered noise swelling for 0.45 s
rng = np.random.default_rng(7)
noise = np.convolve(rng.standard_normal(len(t)), np.ones(40) / 40, mode="same")
for c in cuts:
    w = np.clip(1 - np.abs(t - c) / 0.45, 0, 1) ** 2
    mix += 0.22 * w * noise
# master: fade in/out, normalise
mix *= np.clip(np.minimum(t / 0.6, (secs - t) / 1.2), 0, 1)
mix = mix / (np.max(np.abs(mix)) + 1e-9) * 0.6
pcm = (mix * 32767).astype(np.int16)
with wave.open(out, "wb") as w:
    w.setnchannels(1); w.setsampwidth(2); w.setframerate(SR); w.writeframes(pcm.tobytes())
