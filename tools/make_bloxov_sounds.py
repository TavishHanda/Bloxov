"""Bloxov's own sounds (0.41.29, picked by the owner 2026-12-25 after hearing them next to the plain beeps they replace).

Made out of things from the game's world: wood block, steel plate, brass casings, a field radio, a hand whistle and a
battered steel string. Struck things ring on dense, uneven sets of modes (wood dies fast, steel rings), hit by a short
contact pulse, in a small hard room; nothing is a bare sine or square wave. No samples. Each sound has its own seed, so
re-running gives the same files, and its loudness is the replaced sound's (kept in MADE), so nothing carries further.

Run from the repo root:  python3 tools/make_bloxov_sounds.py
"""
import numpy as np

import make_hifi_sounds as H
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


def headshot():
    r = rnd(8002)
    bowl = struck(r, 0.42, 1180, 11, 3.2, 16, 0.00012, 0.41, 0.02, 0.5)          # (a steel helmet)
    return room(mix(0.45, (wood(r, 1080, 0.1, 0.5), 0, 0.8), (bowl, 0.004, 0.9), (low(r, 260, 0.09, 40), 0, 0.4)), r, 0.1, 0.08, tail=0.5)


def gear_break():
    r = rnd(8006)
    out = mix(0.75, (H.hiss(r, n_of(0.09), 900, 15000, 65), 0, 0.8), (struck(r, 0.2, 480, 26, 14, 26, 0.0002, 0.66, 0.08, 0.9), 0, 0.9),
              (low(r, 140, 0.22, 20), 0, 0.8), (cloth(r, 0.22, 700, 7000, 0.15), 0.03, 0.3))
    for k in range(9):                                                          # (ceramic plate falling to bits)
        place(out, struck(r, 0.09, r.uniform(900, 2600), 55, 18, 10, 0.0002, 0.7, 0.1, 0.6), 0.1 + r.gamma(2, 0.075), r.uniform(0.12, 0.4))
    return out


def teammate_down():
    r = rnd(8007)
    call = mix(0.62, (whistle(r, 0.12), 0, 1), (whistle(r, 0.3, 2250), 0.17, 1))
    out = mix(1.0, (steel(r, 1500, 0.05, 80, 0.8), 0, 0.35), (squelch(r, 0.07), 0.012, 0.5), (radio(call, r, 2.2, 0.05), 0.09, 0.9),
              (squelch(r, 0.11), 0.69, 0.55), (steel(r, 1300, 0.05, 80, 0.8), 0.8, 0.3))
    return room(out, r, 0.12, 0.08, tail=0.95)


def repair():
    r = rnd(8024)
    parts = [(struck(r, 0.05, 1500 * r.uniform(0.95, 1.06), 80, 14, 14, 0.0002, 0.6, 0.04, 0.6), 0.03 + 0.042 * k + 0.0015 * k * (k % 2), 0.45) for k in range(7)]
    hammer = [(steel(r, 700 * k, 0.3, 17, 0.6), at, g) for at, k, g in ((0.42, 1.0, 0.8), (0.58, 1.02, 1.0))]
    weight = [(low(r, 210, 0.1, 40), at, g) for at, g in ((0.42, 0.5), (0.58, 0.65))]
    return room(mix(0.92, *parts, *hammer, *weight), r, 0.12, 0.08, tail=0.95)


def start():
    r = rnd(8025)
    bar = band(r.uniform(-1, 1, n_of(0.22)), 250, 3000) * swell(n_of(0.22), 0.8)
    return room(mix(1.25, (squelch(r, 0.09), 0, 0.3), (norm(bar), 0.08, 0.3), (steel(r, 300, 0.7, 8, 0.5), 0.3, 0.75), (low(r, 105, 0.5, 9, 2), 0.3, 0.6),
                    (string(r, D3, 0.9, 0.35), 0.3, 0.4), (low(r, 125, 0.35, 13, 1.8), 0.56, 0.5), (string(r, A3, 0.7, 0.4), 0.56, 0.45)), r, 0.3, 0.16, tail=1.5)


def box_drop():
    r = rnd(8040)
    return room(mix(0.55, (low(r, 105, 0.3, 14, 1.9, 0.6), 0, 1), (wood(r, 260, 0.25, 0.6), 0, 0.95), (wood(r, 340, 0.2, 0.4), 0.075, 0.4), (wood(r, 300, 0.2, 0.4), 0.13, 0.22),
                    (casing(r, 2300, 3, 0.3, 0.05), 0.03, 0.14)), r, 0.15, 0.12, tail=0.65)


def key_break():
    r = rnd(8051)
    return mix(0.42, (struck(r, 0.08, 1700, 60, 9, 16, 0.0001, 0.5, 0.05, 1.0), 0, 1), (low(r, 380, 0.05, 70), 0, 0.3), (casing(r, 3100, 4, 0.32, 0.07), 0.09, 0.4))


def grenade_bounce():
    r = rnd(8052)
    return mix(0.42, (low(r, 210, 0.12, 36), 0, 0.9), (struck(r, 0.2, 980, 30, 9, 22, 0.0003, 0.66, 0.04, 0.5), 0, 0.8),
               (struck(r, 0.15, 1010, 34, 9, 18, 0.0003, 0.66, 0.04, 0.4), 0.13, 0.35), (H.hiss(r, n_of(0.16), 500, 4000, 22, 0.02), 0.14, 0.12))


def locked():
    r = rnd(8054)
    parts = []
    for at, g in ((0, 0.7), (0.085, 1.0), (0.15, 0.6), (0.255, 0.85)):
        parts += [(struck(r, 0.12, 610 * r.uniform(0.94, 1.06), 36, 13, 22, 0.0004, 0.63, 0.05, 0.4), at, g), (low(r, 190, 0.08, 42), at, 0.5 * g)]
    return mix(0.42, *parts, (steel(r, 1500, 0.08, 45, 0.4), 0.262, 0.25))


def unlock():
    r = rnd(8055)
    parts = [(struck(r, 0.05, 2300 * r.uniform(0.9, 1.1), 85, 12, 10, 0.00012, 0.5, 0.05, 0.6), 0.02 * k, 0.28) for k in range(4)]
    return mix(0.55, *parts, (struck(r, 0.07, 1100, 60, 14, 16, 0.0003, 0.6, 0.05, 0.5), 0.17, 0.5), (steel(r, 560, 0.2, 26, 0.6), 0.3, 0.9), (low(r, 170, 0.14, 30), 0.3, 0.9))


def alarm():
    """The sub bay's klaxon: a motor kicking a steel diaphragm through a horn, winding up and sagging off."""
    r = rnd(8056)
    n = n_of(1.6)
    t = times(n)
    f = np.interp(t, [0, 0.16, 0.95, 1.15, 1.6], [90, 335, 372, 330, 140]) * (1 + 0.6 * band(r.uniform(-1, 1, n), None, 25))
    ph = np.cumsum(f) / SR
    kick = np.exp(-(ph % 1.0) * 7) - 0.14                                        # (each tooth of the motor's wheel)
    kick *= 1 + 0.22 * np.sin(2 * np.pi * ph / 9) + 0.8 * band(r.uniform(-1, 1, n), None, 300)
    horn = band(kick, 280, 3600)
    for fc, w, g in ((560, 160, 1.6), (1240, 260, 1.3), (2150, 380, 0.7)):
        horn += g * band(kick, fc - w, fc + w)
    x = np.tanh(2.2 * norm(horn)) * np.minimum(1, t / 0.05) * np.interp(t, [0, 1.0, 1.6], [1, 1, 0])
    return room(x, r, 0.7, 0.3, hi=2600, tail=1.95)


def power_on():
    r = rnd(8057)
    n = n_of(1.9)
    t = times(n)
    up = np.clip((t - 0.12) / 1.0, 0, 1) ** 0.7
    ph = 2 * np.pi * np.cumsum(28 + 92 * up) / SR
    motor = sum(np.sin(k * ph + k) * a for k, a in ((1, .5), (2, .8), (3, .55), (5, .35), (7, .22), (11, .12)))
    buzz = np.tanh(3 * np.sin(2 * np.pi * 120 * t)) * (0.7 + 0.3 * norm(band(r.uniform(-1, 1, n), None, 30)))
    hum = (0.5 * motor + 0.35 * band(buzz, 200, 2500)) * up * np.interp(t, [0, 1.4, 1.9], [1, 1, 0])
    parts = [(steel(r, 340, 0.4, 15, 0.8), 0, 0.9), (low(r, 110, 0.3, 14), 0, 0.9), (H.hiss(r, n_of(0.09), 1500, 14000, 50), 0.03, 0.35)]
    for at in (0.28, 0.33, 0.46, 0.7, 0.75):                                     # (relays, then the tubes catching)
        parts.append((struck(r, 0.06, r.uniform(1100, 1700), 60, 14, 12, 0.0002, 0.55, 0.05, 0.6), at, 0.3))
    return room(mix(1.9, (norm(hum), 0, 0.6), *parts), r, 0.5, 0.2, hi=3000, tail=2.1)


def voice_box(r, seconds, f0, f1, open_, buzz=0.5):
    """The robot dog's throat: a geared motor's buzz pushed through a tin mouth that opens and shuts."""
    n = n_of(seconds)
    u = np.linspace(0, 1, n)
    f = np.interp(u, [0, 0.25, 1], [f0, f1, f0 * 0.75])
    ph = np.cumsum(f) / SR
    src = np.exp(-(ph % 1.0) * 5) - 0.2 + buzz * 0.3 * np.sign(np.sin(2 * np.pi * ph * 3.02))
    src = src + 0.15 * r.uniform(-1, 1, n)
    y = sweep(src, open_ * 0.6, open_, 3, lambda v: np.sin(np.pi * v)) + 0.6 * sweep(src, open_ * 1.8, open_ * 2.6, 4, lambda v: np.sin(np.pi * v))
    return norm(np.tanh(2 * norm(y)) * swell(n, 0.25))


def robot_hello():
    r = rnd(8060)
    return mix(0.62, (voice_box(r, 0.16, 190, 330, 950), 0, 0.8), (voice_box(r, 0.22, 210, 420, 1150), 0.21, 1), (struck(r, 0.05, 1500, 70, 14, 10, 0.0002, 0.6, 0.05, 0.5), 0.44, 0.35),
               (struck(r, 0.05, 1300, 70, 14, 10, 0.0002, 0.6, 0.05, 0.5), 0.5, 0.25))


def robot_happy():
    """Its tail motor going: a warm geared whirr, wagging twice a second, with a tick at each end (a 2 s loop)."""
    r = rnd(8061)
    n = n_of(2.0)
    t = times(n)
    wag = np.sin(2 * np.pi * 2 * t)
    ph = 2 * np.pi * (118 * t - 7 / (2 * np.pi * 2) * np.cos(2 * np.pi * 2 * t))   # (whole turns, so the ends meet)
    x = sum(np.sin(k * ph + k * k) * a for k, a in ((1, .5), (2, .6), (3, .45), (4, .3), (6, .22), (9, .14)))
    spec = np.fft.rfft(r.uniform(-1, 1, n))
    fr = np.fft.rfftfreq(n, 1 / SR)
    air = norm(np.fft.irfft(spec * np.exp(-((fr - 1300) / 600) ** 2), n))          # (filtered round the loop)
    out = (0.7 * norm(x) + 0.22 * air) * (0.62 + 0.38 * np.abs(wag))
    for k in range(8):
        tick_ = struck(r, 0.05, 1400 if k % 2 else 1650, 80, 14, 10, 0.0003, 0.6, 0.03, 0.4)
        at = n_of(0.125 + 0.25 * k)
        out[at:at + len(tick_)] += 0.18 * tick_
    return out


# name: (how it is made, how loud: H.loudness of the sound it replaced)
MADE = {
    "headshot": (headshot, 0.33522),
    "alert": (teammate_down, 0.67996),
    "world/gear_break": (gear_break, 0.10046),
    "world/grenade_bounce": (grenade_bounce, 0.13574),
    "ui/repair": (repair, 0.17364),
    "ui/start": (start, 0.32981),
    "ui/box_drop": (box_drop, 0.09009),
    "world/key_break": (key_break, 0.23208),
    "world/locked": (locked, 0.15727),
    "world/unlock": (unlock, 0.12283),
    "world/alarm": (alarm, 0.48819),
    "world/power_on": (power_on, 0.25438),
    "world/pet_beep": (robot_hello, 0.64763),
    "world/pet_hum": (robot_happy, 0.17604),
}
LOOPS = {"world/pet_hum"}


def main():
    for name, (make, loud) in MADE.items():
        x = make()
        if name in LOOPS:                                                        # (its end runs into its start: no fades)
            y = x * min(loud / H.loudness(x), 0.95 / np.max(np.abs(x)))
        else:
            y = H.match(x, loud)
        H.save(name + ".wav", y)
        print(f"{name:22s} {len(y)/SR:.2f}s  loudness {H.loudness(y):.4f} (wanted {loud})  peak {np.max(np.abs(y)):.2f}")


if __name__ == "__main__":
    main()
