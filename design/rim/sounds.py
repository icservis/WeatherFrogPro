#!/usr/bin/env python3
"""Renders the frog's sounds from the formulas of the study (../frog-animation-prototype/sounds.js).

Usage: uv run --with numpy design/rim/sounds.py

Writes App/Sounds/croak.caf, drip.caf and tick.caf: mono, 44.1 kHz, 16 bit linear PCM, which iOS also
takes as a notification sound. The names below are those of the study; `drip` is its "rain" and `tick`
is one of its three ticks.
"""
import struct
from pathlib import Path

import numpy as np

RATE = 44100
FOLDER = Path(__file__).resolve().parents[2] / "App/Sounds"
LOUDEST = 10 ** (-14.2 / 20)
QUIET = 0.0001


def times(length):
    return np.arange(int(np.ceil(RATE * length))) / RATE


def envelope(t, attack, peak, length):
    """Web Audio's exponential ramps: up to the peak, down again, then as quiet as at the start."""
    rise = QUIET * (peak / QUIET) ** (t / attack)
    fall = peak * (QUIET / peak) ** ((t - attack) / (length - attack))
    return np.where(t < attack, rise, np.where(t < length, fall, QUIET))


def tone(start_pitch, end_pitch, length, peak):
    t = times(length + 0.02)
    pitch = start_pitch * (end_pitch / start_pitch) ** np.minimum(t / (length * 0.7), 1)
    return np.sin(2 * np.pi * np.cumsum(pitch) / RATE) * envelope(t, 0.006, peak, length)


def bandpass(signal, frequency, quality):
    """The biquad of Web Audio with a peak of 0 dB."""
    angle = 2 * np.pi * frequency / RATE
    alpha = np.sin(angle) / (2 * quality)
    b0, a1, a2 = alpha / (1 + alpha), -2 * np.cos(angle) / (1 + alpha), (1 - alpha) / (1 + alpha)
    out = np.zeros(len(signal))
    x1 = x2 = y1 = y2 = 0.0
    for i, x in enumerate(signal):
        y = b0 * (x - x2) - a1 * y1 - a2 * y2
        x1, x2, y1, y2 = x, x1, y, y1
        out[i] = y
    return out


def noise(length, frequency, quality, peak, attack):
    white = np.random.default_rng(2013).uniform(-1, 1, len(times(length)))
    return bandpass(white, frequency, quality) * envelope(times(length), attack, peak, length)


def croak(length, peak):
    """A buzzing throat through two mouth resonances."""
    t = times(length + 0.02)
    pitch = np.interp(t, [0, length * 0.4, length], [74, 96, 66])
    phase = 2 * np.pi * np.cumsum(pitch) / RATE
    # A sawtooth without the overtones that a sampled sound cannot hold.
    count = int(RATE / 2 / 96)
    throat = sum((-1) ** (n + 1) * np.sin(n * phase) / n for n in range(1, count + 1)) * 2 / np.pi
    throat *= 0.848   # Web Audio scales its sawtooth so that the ringing at the jump stays within 1.
    mouth = bandpass(throat, 620, 5) + 0.5 * bandpass(throat, 1500, 7)
    return mouth * envelope(t, 0.02, peak, length)


def together(*parts):
    """Parts as (start in seconds, sound)."""
    out = np.zeros(max(int(start * RATE) + len(sound) for start, sound in parts))
    for start, sound in parts:
        first = int(start * RATE)
        out[first:first + len(sound)] += sound
    return out


SOUNDS = {
    "croak": 2.6 * together((0, croak(0.2, 0.2)), (0.27, croak(0.26, 0.24))),
    "drip": 1.6 * together((0, tone(620, 1500, 0.085, 0.06)), (0.05, tone(1100, 1900, 0.06, 0.02))),
    "tick": 3.6 * noise(0.03, 3200, 6, 0.11, 0.001),
}


def finished(sound):
    """No louder than allowed, and from silence to silence."""
    sound = sound * min(1, LOUDEST / np.abs(sound).max())
    edge = min(int(0.002 * RATE), len(sound) // 8)
    fade = np.linspace(0, 1, edge)
    if np.abs(sound[:edge]).max() > QUIET * 10:
        fade_in = fade[: edge // 4 or 1]
        sound[: len(fade_in)] *= np.linspace(0, 1, len(fade_in))
    sound[0] = 0
    sound[-edge:] *= fade[::-1]
    return sound


def save(name, sound):
    samples = np.round(sound * 32767).astype(">i2").tobytes()
    description = struct.pack(">d4sIIIII", RATE, b"lpcm", 0, 2, 1, 1, 16)
    data = struct.pack(">I", 0) + samples
    with open(FOLDER / f"{name}.caf", "wb") as file:
        file.write(struct.pack(">4sHH", b"caff", 1, 0))
        file.write(struct.pack(">4sq", b"desc", len(description)) + description)
        file.write(struct.pack(">4sq", b"data", len(data)) + data)


if __name__ == "__main__":
    for name, raw in SOUNDS.items():
        sound = finished(raw.copy())
        save(name, sound)
        level = 20 * np.log10([np.abs(raw).max(), np.abs(sound).max()])
        print(f"{name}: {len(sound) / RATE:.3f} s, peak {level[0]:.1f} dB, written with {level[1]:.1f} dB")
