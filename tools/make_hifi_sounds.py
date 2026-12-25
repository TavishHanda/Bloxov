"""The remade sounds (0.40.42): full-quality (48 kHz) versions of the oldest placeholder sounds, picked by the owner
(2026-12-21) after hearing old and new side by side. The reload, pump, bolt and footsteps stay as they were (owner).

Each one starts from the sound it replaces (kept in art_source/sounds/) and adds what that couldn't hold: the crisp top
end, moving metal, early echoes and a natural tail. Loudness is matched to the old file, so nothing gets louder or
carries further. Every sound has its own seed, so re-running gives the same files.

Run from the repo root:  python3 tools/make_hifi_sounds.py
Then the guns' distance variants:  python3 tools/make_sound_variants.py
"""
import wave
from pathlib import Path

import numpy as np

import make_polish_sounds as P

REPO = Path(__file__).resolve().parent.parent
OUT = REPO / "audio"
BEFORE = REPO / "art_source" / "sounds"   # the 22 kHz sounds from make_sounds.py these are built on

SR = P.SR = 48000
band, place, norm, partials, times, n_of = P.band, P.place, P.norm, P.partials, P.times, P.n_of


def before(name, seconds=None):
    """The sound before the remake, resampled to 48 kHz, padded with silence to `seconds`."""
    with wave.open(str(BEFORE / name), "rb") as w:
        rate = w.getframerate()
        x = np.frombuffer(w.readframes(w.getnframes()), dtype="<i2") / 32768.0
    m = int(round(len(x) * SR / rate))
    pad = np.concatenate([x, np.zeros(len(x))])          # (padding keeps the end from wrapping to the start)
    spec = np.fft.rfft(pad)
    y = np.fft.irfft(np.concatenate([spec, np.zeros(m + 1 - len(spec))]), 2 * m)[:m] * (m / len(x))
    return np.concatenate([y, np.zeros(max(0, n_of(seconds) - m))]) if seconds else y


def loudness(x):
    """Loudest 60 ms after an ear-shaped (A) weighting: what the player judges a short sound by."""
    def a_curve(f):
        f2 = np.maximum(f, 1.0) ** 2
        return 1.26 * 12194**2 * f2**2 / ((f2 + 20.6**2) * np.sqrt((f2 + 107.7**2) * (f2 + 737.9**2)) * (f2 + 12194**2))
    y = P.spectral(np.concatenate([x, np.zeros(n_of(0.06))]), a_curve) ** 2
    c = np.cumsum(y)
    w = n_of(0.06)
    return float(np.sqrt(np.max(c[w:] - c[:-w]) / w))


def match(x, ref):
    """Same loudness as `ref` (a sound, or its loudness as a number). Peaks are rounded off, never clipped."""
    x = x - np.mean(x)
    fade = n_of(0.02)
    x[-fade:] *= np.linspace(1, 0, fade)
    x[:24] *= np.linspace(0, 1, 24)
    want, gain = ref if isinstance(ref, float) else loudness(ref), 1.0
    for _ in range(12):
        y = x * gain
        over = np.abs(y) > 0.7
        y[over] = np.sign(y[over]) * (0.7 + 0.27 * np.tanh((np.abs(y[over]) - 0.7) / 0.27))
        gain *= want / loudness(y)
    return y


def hiss(rng, n, lo, hi, decay, attack=0.0):
    return norm(band(rng.uniform(-1, 1, n), lo, hi)) * P.env(n, attack, decay)


def metal(rng, base, decay, seconds=0.12, grit=0.5):
    """Two gun parts meeting: a small burst of contact noise and a handful of out-of-tune, quickly dying modes."""
    n = n_of(seconds)
    ratio = np.array([1, 1.58, 2.24, 2.87, 3.91, 5.3, 7.1]) * rng.uniform(0.97, 1.03, 7)
    modes = partials(n, base * ratio, decay * (1 + 0.35 * np.arange(7)), list(1 / (1 + 0.45 * np.arange(7))), rng)
    contact = hiss(rng, n, 1500, 14000, 260) + 0.5 * hiss(rng, n, 300, 2500, 120)
    knock = np.sin(2 * np.pi * base * 0.28 * times(n)) * P.env(n, 0.0008, 75)
    return norm(modes) * 0.6 + contact * grit + knock * 0.6


def gun(name, seed, seconds, air, body, tail, tail_decay, action_at, action_base, action):
    rng = np.random.default_rng(seed)
    base = before(name, seconds)
    n = len(base)
    t = times(n)
    x = base.copy()
    x += air * hiss(rng, n, 6500, 19000, 75)                                    # the crack the old file cuts off
    x += 0.5 * air * hiss(rng, n, 2500, 16000, 500)                             # the snap at the very front
    x += body * hiss(rng, n, 180, 1400, 26, 0.0015)                             # gas and chest
    early = band(base, 250, 5000)
    for at, g in ((0.013, 0.20), (0.029, 0.15), (0.047, 0.12), (0.076, 0.09), (0.118, 0.06)):
        place(x, early, at, g * rng.choice([-1, 1]))                            # ground and walls near you
    dark = np.minimum(1, t / 0.03)
    x += tail * dark * (hiss(rng, n, 1200, 5000, tail_decay * 2.4) * 0.6 + hiss(rng, n, 160, 1300, tail_decay))
    place(x, metal(rng, action_base, 60), action_at, action)                     # the action cycling
    return x


def explosion():
    rng = np.random.default_rng(5030)
    x = before("explosion.wav", 2.4)
    n = len(x)
    x *= np.interp(times(n), [0.8, 1.39], [1, 0])                                # (the old file stops dead; let it die away)
    t = times(n)
    x += 0.7 * hiss(rng, n, 3000, 19000, 45) + 0.35 * hiss(rng, n, 150, 900, 7, 0.004)
    x += 0.3 * np.sin(2 * np.pi * np.cumsum(52 + 70 * np.exp(-t * 7)) / SR) * np.exp(-t * 4)
    x += np.minimum(1, t / 0.08) * (0.16 * hiss(rng, n, 120, 700, 2.0) + 0.07 * hiss(rng, n, 700, 3500, 3.6))
    for _ in range(90):                                                          # dirt and bits coming back down
        m = n_of(0.03)
        f = rng.uniform(500, 3500)
        bit = band(rng.uniform(-1, 1, m), f, f * 3) * P.env(m, 0.0006, rng.uniform(120, 350))
        place(x, norm(bit), 0.3 + rng.gamma(2.2, 0.26), 0.09 * rng.uniform(0.15, 1.0) ** 1.5)
    return x


def marker(name, freqs, starts, decays, seed):
    """Hit ticks stay clean and in tune (they are game feedback); they get a soft contact and lose the test-tone edge."""
    rng = np.random.default_rng(seed)
    x = np.concatenate([before(name), np.zeros(n_of(0.1))]) * 0.5
    for f, at, d in zip(freqs, starts, decays):
        m = n_of(0.28)
        place(x, partials(m, [f, f * 2.01, f * 2.76, f * 4.1], [d, d * 1.5, d * 2.2, d * 3], [1, .45, .25, .12], rng)
              * np.minimum(1, times(m) / 0.0012), at, 0.35)
        place(x, hiss(rng, n_of(0.02), 2500, 12000, 380), at, 0.22)
    return x


def hurt():
    rng = np.random.default_rng(5050)
    x = np.concatenate([before("hurt.wav"), np.zeros(n_of(0.06))])
    n = len(x)
    x += 0.5 * hiss(rng, n, 180, 1100, 30, 0.002) + 0.22 * hiss(rng, n, 1500, 9000, 85, 0.001)
    m = n_of(0.16)
    flutter = 0.6 + 0.4 * band(rng.uniform(-1, 1, m), None, 90) * 12
    straps = norm(band(rng.uniform(-1, 1, m), 900, 6000) * np.clip(flutter, 0, 2) * P.swell(m, 0.5))
    return place(x, straps, 0.05, 0.1)                                           # cloth and straps


def glass():
    rng = np.random.default_rng(5060)
    x = before("glass.wav", 1.25) * 0.55
    n = len(x)
    x += 0.5 * hiss(rng, n, 2500, 20000, 70)
    for at in (0.0, 0.011, 0.027, 0.05):                                         # the pane lets go in cracks, not all at once
        place(x, hiss(rng, n_of(0.05), 1500, 18000, 190), at, rng.uniform(0.3, 0.6))
    for _ in range(75):
        at = 0.02 + rng.gamma(1.8, 0.15)
        f, m = np.exp(rng.uniform(np.log(1900), np.log(7000))), n_of(0.14)
        d = rng.uniform(35, 110)
        shard = partials(m, [f, f * 1.47, f * 2.09, f * 2.56], [d, d * 1.3, d * 1.7, d * 2], [1, .7, .5, .3], rng)
        place(x, shard + 0.6 * hiss(rng, m, 3000, 18000, 600), at, 0.16 * rng.uniform(0.15, 1) * np.exp(-at * 1.6))
    return x


def save(name, x):
    p = OUT / name
    p.parent.mkdir(parents=True, exist_ok=True)
    with wave.open(str(p), "wb") as w:
        w.setnchannels(1), w.setsampwidth(2), w.setframerate(SR)
        w.writeframes((np.clip(x, -1, 1) * 32767).astype("<i2").tobytes())


def main():
    made = {
        "shot": gun("shot.wav", 5001, 0.85, .38, .30, .10, 6.5, .055, 900, .10),
        "shot_pistol": gun("shot_pistol.wav", 5002, 0.6, .42, .26, .07, 9.0, .045, 1300, .12),
        "shot_wasp": gun("shot_wasp.wav", 5003, 0.55, .36, .26, .06, 10.0, .038, 1150, .13),
        "shot_mauler": gun("shot_mauler.wav", 5004, 1.1, .34, .45, .14, 5.0, .09, 500, .04),
        "shot_lancer": gun("shot_lancer.wav", 5005, 1.7, .50, .34, .15, 3.0, .10, 700, .03),
        "explosion": explosion(),
        "hit": marker("hit.wav", [1600], [0.0], [60], 5040),
        "headshot": marker("headshot.wav", [2200], [0.0], [22], 5041),
        "kill": marker("kill.wav", [880, 1320], [0.0, 0.09], [28, 15], 5042),
        "hurt": hurt(), "glass": glass(),
    }
    for name, x in made.items():
        ref = before(name + ".wav")
        y = match(x, ref)
        save(name + ".wav", y)
        spec = lambda s: np.sum(np.abs(np.fft.rfft(s)[int(11000 * len(s) / SR):]) ** 2) / np.sum(np.abs(np.fft.rfft(s)) ** 2)
        print(f"{name:12s} {len(ref)/SR:.2f}s -> {len(y)/SR:.2f}s  loud {20*np.log10(loudness(y)/loudness(ref)):+.2f} dB"
              f"  peak {np.max(np.abs(y)):.2f}  above 11 kHz {100*spec(ref):.2f}% -> {100*spec(y):.2f}%")


if __name__ == "__main__":
    main()
