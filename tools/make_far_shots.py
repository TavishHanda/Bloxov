"""Far gunfire you can recognise and place (0.43.0): what each gun sounds like past GunSounds.BAND_FAR metres.

Until now a far shot was the near one cut to its lowest notes, with one deep boom shared by every gun on top, so a
fight across the map was a row of the same explosion. A real far shot keeps its crack: the air only dulls it. So each
gun gets a crack or a pop, a short body of its own and a quick, soft tail, with nothing under about 110 Hz:

- field         the shooter is out in the open, in front or to the side
- field_behind  ... behind you: the head takes the top off (the only front-or-behind cue plain stereo has)
- field_wall    a building, a hill or a floor in between: the crack comes round it dulled

The war stays, apart from the shots: far_roll1/2 are the echo of a burst rolling off between the buildings, with no
start you could take for a shot (Hearing plays one per burst, quietly).

Loudness: every file is matched by ear-weighted loudness to the same gun's `mid` file (what you hear just inside
BAND_FAR), so the guns keep their order and nothing jumps as you cross it. Each is short enough for a full-auto burst
to keep its rhythm: Hearing lets four far shots sound at once, so an automatic's file lasts no more than four of its
shots.

Made from the guns' own files in audio/ plus seeded noise; no outside recordings, and re-running gives the same files.

Run from the repo root:  python3 tools/make_far_shots.py        (after make_sound_variants.py, which makes `mid`)
A fuller, warmer set:    python3 tools/make_far_shots.py --fuller   (more chest and echo, less crack; same files)
Check the levels:        python3 tools/make_far_shots.py --check
"""
import sys
import wave
from pathlib import Path

import numpy as np

import make_hifi_sounds as H
import make_polish_sounds as P

OUT = Path(__file__).resolve().parent.parent / "audio"
RATE = 32000   # (nothing here above 9 kHz: a third less to download than 48 kHz)
SR = H.SR      # (built at 48 kHz)
band, place, norm, times, n_of, hiss = P.band, P.place, P.norm, P.times, P.n_of, H.hiss

# crack: (level, low Hz, high Hz, decay a second); snap: the same, the very first instant.
# body: (level, low, high, decay, attack s, starts at s). own: how much of the gun's own file (above 200 Hz) is in it.
# tail: (level, low, high, decay). slap: one echo off a building (s, level).
GUNS = {
    # The Hound: a hard crack and a solid chest behind it.
    "default": dict(base="shot.wav", seconds=0.43, crack=(1.0, 1300, 7000, 150), body=(0.80, 190, 950, 34, 0.0015, 0.004),
        own=0.55, tail=(0.16, 300, 2200, 13), slap=(0.075, 0.16)),
    # The Reaper: tighter and brighter than the Hound.
    "reaper": dict(base="shot_reaper.wav", seconds=0.36, crack=(1.1, 2000, 8500, 210), body=(0.60, 330, 1500, 55, 0.001, 0.003),
        own=0.45, tail=(0.13, 450, 2800, 16), slap=(0.058, 0.13)),
    # The Wasp: a dry, light tap.
    "wasp": dict(base="shot_wasp.wav", seconds=0.32, crack=(0.8, 2300, 7500, 300), body=(0.70, 520, 1900, 85, 0.001, 0.002),
        own=0.40, tail=(0.09, 500, 2600, 21), slap=(0.05, 0.10)),
    # The Stinger: a hollow pop, more body than crack.
    "pistol": dict(base="shot_pistol.wav", seconds=0.34, crack=(0.55, 1300, 4200, 260), body=(0.90, 380, 1050, 60, 0.0012, 0.0),
        own=0.40, tail=(0.10, 350, 1900, 17), slap=(0.066, 0.13)),
    # The Mauler: no crack to speak of, a wide low clap.
    "mauler": dict(base="shot_mauler.wav", seconds=0.60, crack=(0.35, 700, 2600, 95), body=(1.0, 130, 720, 17, 0.003, 0.0),
        own=0.50, tail=(0.22, 200, 1400, 8.5), slap=(0.11, 0.20)),
    # The Lancer: the bullet's crack first, then the gun's thump, then a long tail.
    "lancer": dict(base="shot_lancer.wav", seconds=0.72, crack=(1.25, 1200, 8000, 120), body=(0.75, 140, 760, 20, 0.006, 0.062),
        own=0.35, tail=(0.22, 260, 2400, 6.0), slap=(0.16, 0.20)),
}
KINDS = ("field", "field_behind", "field_wall")
EXTRA_DB = {"field": 0.0, "field_behind": -1.0, "field_wall": 0.5}
ROLLS = 2
# --fuller: (crack, body, how far down the body reaches, tail, the echo in dB).
CRISP, FULLER = (1.0, 1.0, 1.0, 1.0, 0.0), (0.55, 1.25, 0.72, 1.7, 5.0)
STYLE = FULLER if "--fuller" in sys.argv else CRISP


def read(name):
    with wave.open(str(OUT / name), "rb") as w:
        rate = w.getframerate()
        x = np.frombuffer(w.readframes(w.getnframes()), dtype="<i2") / 32768.0
    return resample(x, rate, SR)


def resample(x, rate, to):
    if rate == to:
        return x
    m = int(round(len(x) * to / rate))
    spec = np.fft.rfft(np.concatenate([x, np.zeros(len(x))]))
    size = m + 1
    spec = spec[:size] if len(spec) >= size else np.concatenate([spec, np.zeros(size - len(spec))])
    return np.fft.irfft(spec, 2 * m)[:m] * (m / len(x))


def field(key, seed):
    g = GUNS[key]
    rng = np.random.default_rng(seed)
    n = n_of(g["seconds"])
    x = np.zeros(n)
    level, lo, hi, decay = g["crack"]
    level *= STYLE[0]
    x += level * hiss(rng, n, lo, hi, decay, 0.0004)
    x += 0.45 * level * hiss(rng, n, lo * 1.6, hi * 1.2, 900)                 # the very front of it
    level, lo, hi, decay, attack, at = g["body"]
    level *= STYLE[1]
    place(x, hiss(rng, n - n_of(at), lo * STYLE[2], hi, decay, attack), at, level)
    own = band(read(g["base"]), 220, 5000, 3)[:n]                             # this gun, without its boom
    own = own * P.env(len(own), 0.0, 9)
    x[:len(own)] += g["own"] * norm(own)
    level, lo, hi, decay = g["tail"]
    x += level * STYLE[3] * np.minimum(1, times(n) / 0.03) * hiss(rng, n, lo, hi, decay)
    at, level = g["slap"]
    place(x, band(x.copy(), 250, 1800), at, level)
    x = np.tanh(1.6 * x / np.max(np.abs(x[:n_of(0.05)])))     # (a gun overloads the air: a fuller hit)
    x = band(x, 115, 8500, 2)                                                 # the air: no rumble, a little less top
    out = n_of(0.09)
    x[-out:] *= 0.5 + 0.5 * np.cos(np.linspace(0, np.pi, out))                # (dies away, never stops dead)
    return x


def shaped(x, kind):
    if kind == "field_behind":
        return P.spectral(x, lambda f: 1.0 - 0.62 / (1.0 + (2400 / np.maximum(f, 1.0)) ** 3))   # up to -8 dB above 2.4 kHz
    if kind == "field_wall":
        round_it = band(x, 115, 1500, 1)
        return place(round_it.copy(), round_it, 0.021, 0.35)                  # (comes round two sides)
    return x


def roll(seed):
    """The echo of a burst between the buildings: swells in, wanders, dies away. No attack, nothing under 90 Hz."""
    rng = np.random.default_rng(seed)
    n = n_of(1.7)
    t = times(n)
    x = np.zeros(n)
    for at in np.sort(rng.uniform(0.0, 0.75, 7)):
        m = n_of(0.9)
        piece = norm(band(rng.uniform(-1, 1, m), 90, rng.uniform(420, 800), 2)) * P.env(m, 0.12, 5.5)
        place(x, piece, at, np.exp(-at * 1.6) * rng.uniform(0.6, 1.0))
    x += 0.10 * norm(band(rng.uniform(-1, 1, n), 700, 1800)) * np.minimum(1, t / 0.2) * np.exp(-t * 2.6)
    return x * np.cos(np.linspace(0, np.pi / 2, n)) ** 0.7


def save(name, x):
    y = resample(x, SR, RATE)
    with wave.open(str(OUT / name), "wb") as w:
        w.setnchannels(1), w.setsampwidth(2), w.setframerate(RATE)
        w.writeframes((np.clip(y, -1, 1) * 32767).astype("<i2").tobytes())


def main():
    for i, key in enumerate(GUNS):
        made = field(key, 6101 + i)
        want = H.loudness(read(f"guns/{key}_mid.wav"))
        for kind in KINDS:
            save(f"guns/{key}_{kind}.wav", H.match(shaped(made, kind), want * 10 ** (EXTRA_DB[kind] / 20)))
    want = H.loudness(read("guns/default_mid.wav")) * 10 ** ((STYLE[4] - 6) / 20)
    for i in range(ROLLS):
        save(f"far_roll{i + 1}.wav", H.match(roll(6201 + i), want))
    check()


def check():
    db = lambda v: 20 * np.log10(max(v, 1e-9))
    for key in GUNS:
        want = H.loudness(read(f"guns/{key}_mid.wav"))
        for kind in KINDS:
            x = read(f"guns/{key}_{kind}.wav")
            print(f"{key + '_' + kind:22} {len(x) / SR:5.2f}s  loud vs mid {db(H.loudness(x) / want):+5.1f} dB  peak {np.max(np.abs(x)):.2f}")
    for i in range(ROLLS):
        x = read(f"far_roll{i + 1}.wav")
        print(f"far_roll{i + 1:<14} {len(x) / SR:5.2f}s  peak {np.max(np.abs(x)):.2f}")


if __name__ == "__main__":
    check() if "--check" in sys.argv else main()
