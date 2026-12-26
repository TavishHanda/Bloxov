#!/usr/bin/env python3
"""The raid's wind (0.41.101, owner picked "wind in the trees" and wanted it quiet): two loops cut from real
recordings of wind in trees, written to audio/ambience/.
  raid_air.wav  the steady bed (treetops)       wind.wav  the gusts (one tree) over it
The pieces are in art_source/sounds/recordings (see its README). Needs numpy. Run from the repo root:
  python3 tools/make_wind.py"""
import pathlib
import wave

import numpy as np

ROOT = pathlib.Path(__file__).resolve().parent.parent
REC = ROOT / "art_source" / "sounds" / "recordings"
OUT = ROOT / "audio" / "ambience"
RATE = 22050
BED_DB, GUST_DB = -25.0, -22.0   # (what scripts/ambience.gd plays them at)
# How loud each is to the ear (A-weighted RMS of the file). The two together sit 5 dB under the wind they replaced.
# (the old pair, as mixed: 0.008366.)
TARGET = 0.008366
QUIETER_DB = -5.0


def load(name):
    with wave.open(str(REC / name), "rb") as w:
        assert w.getframerate() == RATE and w.getnchannels() == 1
        return np.frombuffer(w.readframes(w.getnframes()), "<i2") / 32768.0


def eq(x, low, high):
    """Rolls off the rumble under `low` Hz and the hiss over `high` Hz."""
    spec = np.fft.rfft(x)
    f = np.fft.rfftfreq(len(x), 1 / RATE) + 1e-9
    return np.fft.irfft(spec / np.sqrt(1 + (low / f) ** 6) / np.sqrt(1 + (f / high) ** 4), len(x))


def a_rms(x):
    spec = np.fft.rfft(x)
    f2 = np.fft.rfftfreq(len(x), 1 / RATE) ** 2
    a = (12194 ** 2 * f2 * f2) / ((f2 + 20.6 ** 2) * np.sqrt((f2 + 107.7 ** 2) * (f2 + 737.9 ** 2))
                                  * (f2 + 12194 ** 2) + 1e-20) * 1.2589
    return np.sqrt(np.mean(np.fft.irfft(spec * a, len(x)) ** 2))


def seamless(x, fade=2.0):
    """The end crossfaded (equal power) into the start, so it loops without a seam."""
    f = int(fade * RATE)
    body = x[:len(x) - f].copy()
    t = np.linspace(0, np.pi / 2, f)
    body[:f] = body[:f] * np.sin(t) + x[len(x) - f:] * np.cos(t)
    return body


def level(x, amount):
    return x * (amount / a_rms(x))


def mix(bed, gust, seconds=24):
    n = int(seconds * RATE)
    return np.resize(bed, n) * 10 ** (BED_DB / 20) + np.resize(gust, n) * 10 ** (GUST_DB / 20)


def save(name, x):
    assert np.abs(x).max() < 0.99, f"{name} clips"
    with wave.open(str(OUT / name), "wb") as w:
        w.setnchannels(1)
        w.setsampwidth(2)
        w.setframerate(RATE)
        w.writeframes((x * 32767).astype("<i2").tobytes())


def main(target):
    bed = seamless(eq(load("wind-treetops.wav"), 150, 6000))
    gust = seamless(eq(load("wind-tree-gusts.wav"), 180, 6500))
    # The gusts 7 dB over the bed as heard, then the pair scaled to the target together.
    bed = level(bed, 10 ** (-7 / 20) / 10 ** (BED_DB / 20))
    gust = level(gust, 1.0 / 10 ** (GUST_DB / 20))
    k = target * 10 ** (QUIETER_DB / 20) / a_rms(mix(bed, gust))
    save("raid_air.wav", bed * k)
    save("wind.wav", gust * k)


if __name__ == "__main__":
    main(TARGET)
