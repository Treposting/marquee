#!/usr/bin/env python3
"""Makes Resources/HolidaySound.m4a: "Silent Night" (Franz Gruber, 1818; public domain) as a
quiet music box with a soft bass, for the optional holiday sound. Needs numpy and ffmpeg.

    python3 scripts/make-holiday-sound.py
"""
import os
import subprocess
import sys
import tempfile
import wave

import numpy as np

RATE = 44100
EIGHTH = 0.34  # seconds; a slow, calm 6/8

NOTE = {n: i for i, n in enumerate(["C", "C#", "D", "D#", "E", "F", "F#", "G", "G#", "A", "A#", "B"])}


def freq(name):
    pitch, octave = name[:-1], int(name[-1])
    return 440.0 * 2 ** ((NOTE[pitch] + 12 * (octave + 1) - 69) / 12)


# Melody in eighths: (note, length).
PHRASE_A = [("G4", 3), ("A4", 1), ("G4", 2), ("E4", 6)]
VERSE = (
    PHRASE_A + PHRASE_A
    + [("D5", 4), ("D5", 2), ("B4", 6), ("C5", 4), ("C5", 2), ("G4", 6)]
    + [("A4", 4), ("A4", 2), ("C5", 3), ("B4", 1), ("A4", 2), ("G4", 3), ("A4", 1), ("G4", 2), ("E4", 6)]
    + [("A4", 4), ("A4", 2), ("C5", 3), ("B4", 1), ("A4", 2), ("G4", 3), ("A4", 1), ("G4", 2), ("E4", 6)]
    + [("D5", 4), ("D5", 2), ("F5", 3), ("D5", 1), ("B4", 2), ("C5", 6), ("E5", 6)]
    + [("C5", 3), ("G4", 1), ("E4", 2), ("G4", 3), ("F4", 1), ("D4", 2), ("C4", 12)]
)
# One chord per bar (six eighths): root and fifth, low and soft.
CHORDS = ["C", "C", "C", "C", "G", "G", "C", "C", "F", "F", "C", "C",
          "F", "F", "C", "C", "G", "G", "C", "C", "C", "G", "C", "C"]
BASS = {"C": ("C3", "G3"), "F": ("F2", "C3"), "G": ("G2", "D3")}


def tine(f, length, level):
    """A music-box tine: a bright attack that fades into a pure tone."""
    t = np.arange(int(RATE * length)) / RATE
    body = np.sin(2 * np.pi * f * t) * np.exp(-t / 1.4)
    shimmer = 0.22 * np.sin(2 * np.pi * 2 * f * t) * np.exp(-t / 0.5)
    ping = 0.06 * np.sin(2 * np.pi * 5.4 * f * t) * np.exp(-t / 0.08)
    attack = np.minimum(1, t / 0.004)
    return level * attack * (body + shimmer + ping)


def pad(f, length, level):
    """A soft, slow bass note."""
    t = np.arange(int(RATE * length)) / RATE
    env = np.minimum(1, t / 0.25) * np.exp(-t / 2.2)
    return level * env * (np.sin(2 * np.pi * f * t) + 0.15 * np.sin(2 * np.pi * 2 * f * t))


def reverb(x):
    """A small, warm room: a few feedback delays, mixed in quietly."""
    out = x.copy()
    for delay, gain in [(0.0297, 0.55), (0.0371, 0.5), (0.0411, 0.47), (0.0437, 0.44)]:
        d = int(RATE * delay)
        y = np.zeros_like(x)
        for i in range(0, len(x), d):
            y[i:i + d] = x[i:i + d] + (gain * y[i - d:i][: len(x[i:i + d])] if i >= d else 0)
        out += 0.18 * y
    return out


def main():
    total_eighths = sum(n for _, n in VERSE)
    tail = 3.0
    length = total_eighths * EIGHTH + tail
    mix = np.zeros(int(RATE * length) + RATE)

    at = 0.0
    for note, n in VERSE:
        s = tine(freq(note), 4.0, 0.5)
        i = int(RATE * at)
        mix[i:i + len(s)] += s
        at += n * EIGHTH

    for bar, chord in enumerate(CHORDS):
        root, fifth = BASS[chord]
        start = bar * 6 * EIGHTH
        for offset, note in [(0, root), (3, fifth)]:
            s = pad(freq(note), 3.0, 0.16)
            i = int(RATE * (start + offset * EIGHTH))
            mix[i:i + len(s)] += s

    mix = reverb(mix)[: int(RATE * length)]
    # Fade the very end so the loop restarts without a click.
    fade = int(RATE * 1.5)
    mix[-fade:] *= np.linspace(1, 0, fade)
    mix *= 0.5 / np.max(np.abs(mix))  # about -6 dB: it's background sound

    root = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
    out = os.path.join(root, "Resources", "HolidaySound.m4a")
    with tempfile.TemporaryDirectory() as tmp:
        path = os.path.join(tmp, "sound.wav")
        with wave.open(path, "wb") as w:
            w.setnchannels(1)
            w.setsampwidth(2)
            w.setframerate(RATE)
            w.writeframes((mix * 32767).astype(np.int16).tobytes())
        subprocess.run(["ffmpeg", "-y", "-loglevel", "error", "-i", path, "-c:a", "aac", "-b:a", "96k", out],
                       check=True)
    print(f"Wrote {out} ({length:.0f} s)")


if __name__ == "__main__":
    sys.exit(main())
