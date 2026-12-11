#!/usr/bin/env python3
"""Synthesises the app's chimes into App/Resources/Sounds. Needs only Python and macOS afconvert."""
import math, pathlib, struct, subprocess, tempfile, wave

RATE = 44100
OUT = pathlib.Path(__file__).resolve().parent.parent / "App/Resources/Sounds"

# name: (length in seconds, [(start, frequency, loudness, decay)])
SOUNDS = {
    "nudge": (1.3, [(0.00, 587.33, 0.8, 0.30), (0.14, 880.00, 0.7, 0.36)]),
    "start": (0.8, [(0.00, 440.00, 0.7, 0.22)]),
    "done": (2.0, [(0.00, 587.33, 0.6, 0.42), (0.12, 739.99, 0.6, 0.46), (0.24, 1174.66, 0.5, 0.55)]),
}
# Soft mallet: a strong fundamental with quickly fading overtones.
PARTIALS = [(1.0, 1.0, 1.0), (2.0, 0.18, 0.5), (3.93, 0.07, 0.2)]


def render(length, notes):
    samples = []
    for i in range(int(length * RATE)):
        t, value = i / RATE, 0.0
        for start, frequency, loudness, decay in notes:
            age = t - start
            if age < 0:
                continue
            attack = min(1.0, age / 0.012)
            for ratio, level, life in PARTIALS:
                value += loudness * level * attack * math.exp(-age / (decay * life)) * math.sin(2 * math.pi * frequency * ratio * age)
        samples.append(value * min(1.0, (length - t) / 0.15))
    peak = max(abs(s) for s in samples)
    return [s / peak * 0.5 for s in samples]


OUT.mkdir(parents=True, exist_ok=True)
with tempfile.TemporaryDirectory() as tmp:
    for name, (length, notes) in SOUNDS.items():
        wav = f"{tmp}/{name}.wav"
        with wave.open(wav, "wb") as f:
            f.setnchannels(1); f.setsampwidth(2); f.setframerate(RATE)
            f.writeframes(b"".join(struct.pack("<h", int(s * 32767)) for s in render(length, notes)))
        subprocess.run(["afconvert", "-f", "m4af", "-d", "aac", "-b", "96000", wav, str(OUT / f"{name}.m4a")], check=True)
