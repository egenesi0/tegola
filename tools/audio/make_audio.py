#!/usr/bin/env python3
"""Makes every sound in Tegola from scratch: no samples, only arithmetic.

Writes assets/audio/*.wav (short effects) and *.ogg (the lullaby and the night air).
Needs numpy, and ffmpeg for the two loops. Run it from anywhere:

    python3 tools/audio/make_audio.py
"""
import subprocess
import wave
from pathlib import Path

import numpy as np

RATE = 44100
OUT = Path(__file__).resolve().parents[2] / "assets" / "audio"
rng = np.random.default_rng(7)


def seconds(n):
    return np.arange(int(n * RATE)) / RATE


def hz(midi):
    return 440.0 * 2.0 ** ((midi - 69) / 12.0)


def filtered(x, low, high):
    """Keeps the band between low and high Hz, with soft edges."""
    f = np.fft.rfftfreq(len(x), 1 / RATE)
    keep = 1 / (1 + (low / np.maximum(f, 1e-3)) ** 4) / (1 + (f / high) ** 4)
    return np.fft.irfft(np.fft.rfft(x) * keep, len(x))


def noise(n, low, high):
    x = filtered(rng.standard_normal(int(n * RATE)), low, high)
    return x / np.max(np.abs(x))


def modes(length, parts, attack=0.002):
    """A struck object: a list of (Hz, loudness, seconds to fade)."""
    t = seconds(length)
    x = sum(a * np.sin(2 * np.pi * f * t) * np.exp(-t / d) for f, a, d in parts)
    return x * np.minimum(1, t / attack)


def sweep(length, start, end, fade):
    t = seconds(length)
    f = start * (end / start) ** np.minimum(1, t / fade)
    return np.sin(2 * np.pi * np.cumsum(f) / RATE) * np.exp(-t / fade) * np.minimum(1, t / 0.002)


def layer(*parts):
    """Adds (seconds late, sound) pairs together."""
    size = max(int(late * RATE) + len(x) for late, x in parts)
    out = np.zeros(size)
    for late, x in parts:
        at = int(late * RATE)
        out[at:at + len(x)] += x
    return out


def music_box(midi, length=2.6):
    f = hz(midi)
    return modes(length, [(f, 1, 0.8), (f * 2.0, 0.28, 0.5), (f * 3.01, 0.10, 0.22), (f * 5.4, 0.10, 0.06)], 0.003)


def pluck(midi, length=1.8):
    f = hz(midi)
    return modes(length, [(f, 1, 0.55), (f * 2, 0.4, 0.3), (f * 3, 0.16, 0.18), (f * 4, 0.06, 0.1)], 0.006)


def warm_bass(midi, length=2.4):
    t = seconds(length)
    f = hz(midi)
    x = np.sin(2 * np.pi * f * t) + 0.35 * np.sin(4 * np.pi * f * t) + 0.12 * np.sin(6 * np.pi * f * t)
    return x * np.minimum(1, t / 0.03) * np.exp(-t / 0.95)


def pad(midis, length):
    t = seconds(length)
    x = np.zeros((2, len(t)))
    for k, m in enumerate(midis):
        for side in range(2):
            f = hz(m) * (1 + (0.0014 if side else -0.0014) * (1 + 0.3 * k))
            x[side] += np.sin(2 * np.pi * f * t + k) + 0.25 * np.sin(4 * np.pi * f * t + 2 * k)
    return x * np.sin(np.pi * np.clip(t / length, 0, 1)) ** 0.8


# ---------- effects ----------

def effects():
    wood = modes(0.16, [(620, 1, 0.03), (1210, 0.5, 0.018), (2300, 0.2, 0.01)])
    tin = modes(0.5, [(290, 1, 0.09), (547, 0.6, 0.12), (911, 0.45, 0.10), (1530, 0.25, 0.07), (2410, 0.12, 0.05)])
    glass = modes(0.45, [(1568, 1, 0.11), (3140, 0.3, 0.07), (4710, 0.12, 0.03)])
    puff = noise(0.18, 300, 2400) * np.exp(-seconds(0.18) / 0.035)
    t = seconds(0.22)
    air = noise(0.22, 250, 1500) * np.sin(np.pi * t / 0.22) ** 2
    t = seconds(0.34)
    splinter = noise(0.34, 500, 5200) * np.exp(-t / 0.05) * (0.4 + 0.6 * (np.sin(2 * np.pi * 47 * t + 9 * t * t * 40) > 0))
    cog = lambda f: modes(0.22, [(f, 1, 0.05), (f * 2.76, 0.4, 0.03)])
    return {
        "tok": (0.42, layer((0, wood), (0, 0.25 * puff[: len(wood)]))),
        "bonk": (0.62, layer((0, tin), (0, 0.9 * sweep(0.25, 260, 95, 0.09)), (0, 0.3 * puff))),
        "pop": (0.60, layer((0, 1.1 * sweep(0.2, 330, 1150, 0.06)), (0.02, 0.6 * puff), (0.09, 0.3 * cog(1320)), (0.16, 0.25 * cog(1760)), (0.24, 0.18 * cog(1480)))),
        "crack": (0.50, layer((0, splinter), (0, 0.8 * wood), (0.06, 0.5 * wood), (0.11, 0.3 * wood))),
        "whoosh": (0.20, air),
        "scrap": (0.34, layer((0, glass), (0.045, 0.6 * modes(0.4, [(2349, 1, 0.09), (4700, 0.2, 0.04)])))),
        "chime": (0.50, layer((0, music_box(76, 1.4)), (0.10, 0.9 * music_box(81, 1.6)))),
        "fanfare": (0.62, layer(*[(k * 0.15, (0.8 if k < 5 else 1.0) * music_box(m, 2.6)) for k, m in enumerate([69, 72, 76, 81, 84, 88])], (0.95, 0.7 * music_box(81)), (0.95, 0.5 * music_box(69)))),
        "hover": (0.10, modes(0.07, [(980, 1, 0.012), (1900, 0.3, 0.007)])),
        "press": (0.32, layer((0, wood), (0.0, 0.4 * modes(0.2, [(392, 1, 0.05)])))),
        "back": (0.26, modes(0.16, [(420, 1, 0.035), (830, 0.4, 0.02)])),
    }


# ---------- the lullaby ----------

BEAT = 0.62
# One chord a bar, three beats a bar: (bass, arpeggio).
AM, F, C, G = (45, (57, 60, 64)), (41, (57, 60, 65)), (48, (55, 60, 64)), (43, (55, 59, 62))
DM, E, EM = (50, (57, 62, 65)), (40, (56, 59, 64)), (40, (55, 59, 64))
CHORDS = [AM, F, C, G, AM, F, DM, E, AM, F, C, G, F, E, AM, AM,
          F, G, C, AM, DM, G, C, C, F, G, EM, AM, DM, E, AM, AM]
# The tune, a bar at a time: (beat in the bar, note). Rests are part of it.
TUNE = [
    [(0, 76), (2, 74)], [(0, 72), (2, 69)], [(0, 67), (1, 72), (2, 76)], [(0, 74)],
    [(0, 76), (2, 77)], [(0, 76), (1, 72), (2, 69)], [(0, 74), (2, 72)], [(0, 71)],
    [(0, 76), (2, 74)], [(0, 72), (2, 69)], [(0, 67), (1, 72), (2, 76)], [(0, 79), (2, 74)],
    [(0, 77), (1, 76), (2, 72)], [(0, 74), (2, 71)], [(0, 69)], [],
    [(0, 81), (2, 77)], [(0, 79), (2, 74)], [(0, 76), (1, 79), (2, 84)], [(0, 81)],
    [(0, 77), (2, 81)], [(0, 79), (1, 77), (2, 74)], [(0, 76)], [(2, 72)],
    [(0, 77), (1, 81), (2, 77)], [(0, 74), (2, 79)], [(0, 76), (2, 71)], [(0, 72), (2, 69)],
    [(0, 74), (1, 72), (2, 69)], [(0, 71), (2, 68)], [(0, 69)], [],
]


def lullaby():
    bar = BEAT * 3
    total = int(bar * len(CHORDS) * RATE)
    dry = np.zeros((2, total))

    def put(at, sound, level, pan):
        """Adds a sound; what runs past the end comes back at the start of the loop."""
        where = (int(at * RATE) + np.arange(sound.shape[-1])) % total
        both = sound if sound.ndim == 2 else np.stack([sound, sound])
        for side, amount in enumerate([np.cos(pan * np.pi / 2), np.sin(pan * np.pi / 2)]):
            np.add.at(dry[side], where, both[side] * level * amount)

    for n, (bass, notes) in enumerate(CHORDS):
        at = n * bar
        put(at, warm_bass(bass), 0.30, 0.5)
        put(at - 0.4, pad(notes, bar + 0.9), 0.035, 0.5)
        for k, m in enumerate([notes[0], notes[1], notes[2], notes[1], notes[2], notes[1]]):
            if k == 0 or rng.random() < 0.82:
                late = rng.uniform(0, 0.012)
                put(at + k * BEAT / 2 + late, pluck(m), 0.105 * rng.uniform(0.75, 1.0), 0.32)
        for beat, m in TUNE[n]:
            put(at + beat * BEAT + rng.uniform(0, 0.015), music_box(m), 0.21 * rng.uniform(0.85, 1.0), 0.62)
    # A soft room: noise that fades and darkens, folded round the loop like the notes.
    t = seconds(2.4)
    wet = np.zeros_like(dry)
    for side in range(2):
        room = np.zeros(total)
        room[: len(t)] = filtered(rng.standard_normal(len(t)), 200, 3200) * np.exp(-t / 0.55)
        room /= np.sqrt(np.sum(room ** 2))
        wet[side] = np.fft.irfft(np.fft.rfft(dry[side]) * np.fft.rfft(room), total)
    return dry + 0.30 * wet


def night_air():
    """Twelve seconds of crickets near and far over a breath of wind."""
    length = 12.0
    t = seconds(length)
    out = np.zeros((2, len(t)))
    for f, every, pulses, level, pan in [(4300, 1.5, 3, 0.05, 0.25), (4750, 2.0, 4, 0.03, 0.8), (3900, 1.2, 2, 0.018, 0.6)]:
        chirp = np.zeros(len(t))
        for n in range(round(length / every)):
            for p in range(pulses):
                at = int((n * every + 0.3 + p * 0.055) * RATE)
                k = np.arange(int(0.04 * RATE))
                chirp[at:at + len(k)] += np.sin(2 * np.pi * f * k / RATE) * np.sin(np.pi * k / len(k)) ** 2
        out[0] += chirp * level * np.cos(pan * np.pi / 2)
        out[1] += chirp * level * np.sin(pan * np.pi / 2)
    for side in range(2):
        gust = 0.6 + 0.4 * np.sin(2 * np.pi * t / length * (2 + side) + side)
        out[side] += noise(length, 90, 420) * gust * 0.05
    return out


# ---------- files ----------

def write_wav(path, x, peak):
    x = np.atleast_2d(x)
    x = x / np.max(np.abs(x)) * peak
    fade = min(x.shape[1], int(0.008 * RATE))
    if x.shape[0] == 1:
        x[:, -fade:] *= np.linspace(1, 0, fade)
    with wave.open(str(path), "wb") as f:
        f.setnchannels(x.shape[0])
        f.setsampwidth(2)
        f.setframerate(RATE)
        f.writeframes((x.T * 32767).astype("<i2").tobytes())


def write_loop(name, x, peak):
    raw = OUT / (name + ".tmp")
    write_wav(raw, x, peak)
    subprocess.run(["ffmpeg", "-y", "-loglevel", "error", "-f", "wav", "-i", str(raw), "-c:a", "libvorbis", "-q:a", "5", str(OUT / (name + ".ogg"))], check=True)
    raw.unlink()


if __name__ == "__main__":
    OUT.mkdir(parents=True, exist_ok=True)
    for name, (peak, sound) in effects().items():
        write_wav(OUT / (name + ".wav"), sound, peak)
    write_loop("lullaby", lullaby(), 0.7)
    write_loop("night_air", night_air(), 0.35)
