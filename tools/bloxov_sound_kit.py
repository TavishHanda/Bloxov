"""Building blocks for Bloxov's own sounds (tools/make_bloxov_sounds.py puts them together): things that are struck, a
steel string, a radio, a small hard room. Also the two sounds the owner kept from the first round: START RAID and
Ming's box landing. No samples; every sound has its own seed, so it comes out the same each time.
"""
import numpy as np

import make_hifi_sounds as H   # (its loudness match and noise bursts)
import make_polish_sounds as P

SR = P.SR = H.SR = 48000
band, place, norm, env, n_of, times, swell, sweep = P.band, P.place, P.norm, P.env, P.n_of, P.times, P.swell, P.sweep
rnd = lambda seed: np.random.default_rng(seed)
D3, A3 = 146.83, 220.0


def conv(x, ir):
    m = len(x) + len(ir) - 1
    size = 1 << int(np.ceil(np.log2(m)))
    return np.fft.irfft(np.fft.rfft(x, size) * np.fft.rfft(ir, size), size)[:m]


def struck(rng, seconds, base, ring, damp, modes=22, contact=0.0006, squash=0.62, spread=0.03, noise=0.25):
    """Something hit. `base` lowest mode (Hz), `ring` slowest decay (1/s), `damp` how much faster high modes die
    (wood high, steel low), `contact` how long the hit touches (longer = duller), `squash` the plate's shape."""
    n = n_of(seconds)
    t = times(n)
    grid = sorted((i * i + (squash * j) ** 2) for i in range(1, 9) for j in range(1, 9))[:modes]
    out = np.zeros(n)
    for g in grid:
        f = base * g / grid[0] * (1 + rng.uniform(-spread, spread))
        if f > 17000:
            continue
        a = rng.uniform(0.35, 1.0) / (1 + (f * contact * 2.2) ** 2) / (g / grid[0]) ** 0.25
        d = ring + damp * f / 1000
        # (each mode is a close pair: real metal and wood are never perfectly even, so it shimmers instead of beeping)
        for k in (1.0, 1 + rng.uniform(0.002, 0.009)):
            out += 0.5 * a * np.sin(2 * np.pi * f * k * t + rng.uniform(0, 6.28)) * np.exp(-t * d * k)
    m = n_of(0.02)
    tick = band(rng.uniform(-1, 1, m), 400, 0.9 / contact) * env(m, 0.0002, 420)
    out = norm(out)
    out[:m] += noise * norm(tick)[: len(out)]
    return norm(out)


def wood(rng, base=520, seconds=0.16, noise=0.35):
    return struck(rng, seconds, base, 38, 26, 14, 0.0004, 0.7, 0.05, noise)


def steel(rng, base=640, seconds=0.5, ring=9, noise=0.3):
    return struck(rng, seconds, base, ring, 2.6, 30, 0.00018, 0.57, 0.03, noise)


def low(rng, f, seconds=0.35, decay=13, drop=1.7, grit=0.35):
    """The weight under a hit: a falling skin-like thump with overtones, so small speakers still play it."""
    n = n_of(seconds)
    t = times(n)
    ph = 2 * np.pi * np.cumsum(f * (1 + (drop - 1) * np.exp(-t * 45))) / SR
    x = np.sin(ph) + 0.55 * np.sin(ph * 1.59) * np.exp(-t * 9) + 0.4 * np.sin(ph * 2.14) * np.exp(-t * 14)
    x = np.tanh(1.8 * x * np.exp(-t * decay))
    return norm(x + grit * norm(band(rng.uniform(-1, 1, n), 120, 1500)) * env(n, 0.001, 45))


def casing(rng, base=2700, bounces=4, seconds=0.45, first=0.1):
    """A brass case dropping: bounces that come quicker and smaller."""
    out, at, gap, g = np.zeros(n_of(seconds)), 0.0, first, 1.0
    for _ in range(bounces):
        place(out, struck(rng, 0.2, base * rng.uniform(0.97, 1.04), 22, 5, 9, 0.0001, 0.45, 0.015, 0.4), at, g)
        at, gap, g = at + gap, gap * 0.62, g * 0.6
    return norm(out)


def cloth(rng, seconds, lo=350, hi=4500, peak=0.35):
    n = n_of(seconds)
    grain = np.clip(0.55 + 9 * band(rng.uniform(-1, 1, n), None, 70), 0, 2)
    return norm(band(rng.uniform(-1, 1, n), lo, hi) * grain * swell(n, peak))


def string(rng, f, seconds, bright=0.5, decay=0.9965, pick=0.17):
    """A plucked steel string (a loop of noise wearing down), two strings a hair apart, through a wooden body."""
    n = n_of(seconds)
    out = np.zeros(n)
    for det, g in ((1.0, 1.0), (1.0035, 0.8)):
        period = SR / (f * det)
        p = int(period - 0.5)
        frac = period - 0.5 - p
        burst = band(rng.uniform(-1, 1, p), None, 1500 + 7000 * bright)
        burst = burst - np.roll(burst, int(p * pick))                  # (where the pick sits)
        y = np.zeros(n + p + 2)
        y[:p] = burst
        # The loop runs a period at a time: each pass is the last one, averaged with its neighbour and a bit quieter.
        prev = burst
        k = p
        while k < n + p:
            older = np.concatenate([[prev[-1]], prev[:-1]])
            soft = decay * (0.5 * prev + 0.5 * older)
            soft = (1 - frac) * soft + frac * np.concatenate([[soft[-1]], soft[:-1]])
            m = min(p, len(y) - k)
            y[k:k + m] = soft[:m]
            prev = soft
            k += p
        out += g * y[:n]
    body = np.zeros(n_of(0.05))
    for fb, q in ((190, 60), (310, 75), (480, 90), (820, 120), (1350, 160)):
        body += np.sin(2 * np.pi * fb * times(len(body)) + rng.uniform(0, 6)) * env(len(body), 0, q)
    x = norm(out) + 0.8 * norm(conv(out, body)[:n])
    x[:n_of(0.012)] += 0.3 * H.hiss(rng, n_of(0.012), 1200, 9000, 300)
    x *= np.minimum(1, times(n) / 0.001) * np.cos(np.pi / 2 * np.clip(np.linspace(-1.2, 1, n), 0, 1))   # (dies away, never cut)
    return norm(x)


def radio(x, rng, drive=3.0, floor=0.02):
    """Through a field handset: narrow, overdriven, a boxy bump and a bit of hiss."""
    y = band(np.tanh(drive * norm(band(x, 420, 2900, 3))), 380, 3300, 3)
    y = y + 0.6 * band(y, 950, 1500)
    return norm(y) + floor * norm(band(rng.uniform(-1, 1, len(x)), 600, 3200))


def squelch(rng, seconds=0.09):
    """The rush of static when a radio lets go of the button."""
    n = n_of(seconds)
    x = band(rng.uniform(-1, 1, n), 700, 3400) * np.clip(1 + 5 * band(rng.uniform(-1, 1, n), None, 160), 0.2, 2)
    return norm(x * np.minimum(1, times(n) / 0.004) * np.minimum(1, (seconds - times(n)) / 0.008))


def whistle(rng, seconds, f=2350):
    """A hand whistle with a pea in it: the pea chops the breath, the note wobbles with it."""
    n = n_of(seconds)
    t = times(n)
    rate = 2 * np.pi * np.cumsum(41 + 3 * np.sin(2 * np.pi * 5 * t)) / SR
    chop = 0.62 + 0.38 * np.tanh(2 * np.sin(rate))
    ph = 2 * np.pi * np.cumsum(f * (1 + 0.022 * np.sin(rate + 0.8) - 0.09 * np.exp(-t * 60))) / SR
    x = (np.sin(ph) + 0.35 * np.sin(1.052 * ph) + 0.18 * np.sin(2 * ph)) * chop
    x += 0.5 * norm(band(rng.uniform(-1, 1, n), f * 0.8, f * 1.5)) * chop
    return norm(x * np.minimum(1, t / 0.008) * np.minimum(1, (seconds - t) / 0.03))


def room(x, rng, size=0.18, wet=0.16, hi=5000, tail=None):
    """A small hard room (a bunker), so a sound sits somewhere instead of on top of the screen."""
    n = n_of(size * 2.2)
    ir = band(rng.normal(0, 1, n), 180, hi) * np.exp(-times(n) * 6.9 / (size * 2))
    ir[: n_of(0.006)] = 0
    for at in (0.007, 0.013, 0.021, 0.034):
        ir[n_of(at)] += rng.choice([-1, 1]) * 6
    y = norm(conv(x, ir))
    out = np.zeros(max(len(x), min(len(y), n_of(tail) if tail else len(y))))
    out[: len(x)] += x
    out += wet * np.max(np.abs(x)) * y[: len(out)]
    return out


def mix(seconds, *parts):
    out = np.zeros(n_of(seconds))
    for x, at, g in parts:
        place(out, x, at, g)
    return out


def start():
    r = rnd(8025)
    bar = band(r.uniform(-1, 1, n_of(0.22)), 250, 3000) * swell(n_of(0.22), 0.8)
    return room(mix(1.25, (squelch(r, 0.09), 0, 0.3), (norm(bar), 0.08, 0.3), (steel(r, 300, 0.7, 8, 0.5), 0.3, 0.75), (low(r, 105, 0.5, 9, 2), 0.3, 0.6),
                    (string(r, D3, 0.9, 0.35), 0.3, 0.4), (low(r, 125, 0.35, 13, 1.8), 0.56, 0.5), (string(r, A3, 0.7, 0.4), 0.56, 0.45)), r, 0.3, 0.16, tail=1.5)


def box_drop():
    r = rnd(8040)
    return room(mix(0.55, (low(r, 105, 0.3, 14, 1.9, 0.6), 0, 1), (wood(r, 260, 0.25, 0.6), 0, 0.95), (wood(r, 340, 0.2, 0.4), 0.075, 0.4), (wood(r, 300, 0.2, 0.4), 0.13, 0.22),
                    (casing(r, 2300, 3, 0.3, 0.05), 0.03, 0.14)), r, 0.15, 0.12, tail=0.65)
