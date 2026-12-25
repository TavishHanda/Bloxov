"""The sounds the owner picked from the second round: little tuned blocks struck with a hard stick, each overtone a
slightly uneven pair so it shimmers, with a knock from a hollow cube on the front. Two voices: "ringy" (a glockenspiel
bar's glassy overtones, dying away smoothly) and "blocky" (a xylophone's woodier ones, coming down in square steps).
"""
import numpy as np

import bloxov_sound_kit as K

H, P = K.H, K.P
SR = K.SR
mix, low, wood, room, rnd = K.mix, K.low, K.wood, K.room, K.rnd
n_of, times, norm = P.n_of, P.times, P.norm


def cube(r, f, seconds=0.05):
    """The knock: the air inside a small hollow box, its three sides nearly equal."""
    n = n_of(seconds)
    x = P.partials(n, [f, f * 1.19, f * 1.41, f * 1.98, f * 2.7], [70, 85, 95, 130, 170], [1, .7, .6, .35, .2], r)
    x[: n_of(0.004)] += 0.5 * H.hiss(r, n_of(0.004), 1500, 12000, 900)
    return norm(x)


def block(r, f, B, seconds=0.5, ring=11.0, knock=0.35):
    n = n_of(seconds)
    t = times(n)
    x = np.zeros(n)
    for k, a, d in (((1, 1, 1), (3.0, .5, 2.2), (6.27, .22, 5)) if B else ((1, 1, 1), (2.756, .42, 1.9), (5.404, .2, 3.4), (8.933, .08, 5.5))):
        if f * k > 16000:
            continue
        ph = r.uniform(0, 6.28)                                                  # (the pair starts together, so the hit is sharp)
        for g, det in ((0.72, 1.0), (0.28, 1 + r.uniform(0.0025, 0.005))):
            x += a * g * np.sin(2 * np.pi * f * k * det * t + ph) * (np.exp(-t * ring * d) if not B else np.exp(-t * ring * (d - 1)))
    if B:
        level = np.floor(t / min(0.075, 0.55 / ring))                            # (square steps, corners just rounded)
        stairs = np.where(level < 6, 0.55 ** level, 0.0)
        w = n_of(0.0025)
        stairs = np.convolve(np.concatenate([np.full(w, stairs[0]), stairs]), np.ones(w) / w)[w: w + n]
        x *= stairs
    x *= np.minimum(1, t / 0.0008) * np.minimum(1, (seconds - t) / min(0.06, seconds / 3))
    x = norm(x)
    c = cube(r, np.clip(f * 0.5, 420, 1000))
    m = min(n, len(c))
    x[:m] += (knock * (2.6 if B else 1.0)) * c[:m]
    return norm(x)


def run(r, B, notes, seconds, ring=11.0, each=0.5, extra=(), wet=0.1, size=0.16, tail=None):
    parts = [(block(r, f, B, min(each, seconds - at), ring), at, g) for f, at, g in notes]
    return room(mix(seconds, *parts, *extra), r, size, wet, hi=8000, tail=tail or seconds + 0.1)


def armor_hit(B):
    r = rnd(9004)
    return mix(0.32, (low(r, 210, 0.13, 34, 1.8, .4), 0, .6), (block(r, 1720, B, 0.3, 20, .6), 0, .8), (block(r, 2630, B, 0.24, 26, .1), 0.004, .4))


def extracted(B):
    r = rnd(9023)
    up = [(784, 0), (988, .11), (1175, .22), (1568, .33)]
    return run(r, B, [(f, at, .8) for f, at in up] + [(784, .335, .5), (1175, .34, .5), (2350, .45, .4), (3136, .56, .3)], 1.7, 4.2, 1.35, wet=.16, size=.35, tail=2.0)


def box(B):
    r = rnd(9025)
    return run(r, B, [(1046.5, .06, .7), (1318.5, .14, .7), (1568, .22, .9)], 0.8, 8, .55, [(wood(r, 420, .16, .6), 0, .8), (low(r, 160, .2, 22), 0, .45)])


def win(tier):
    C, E, G = 1046.5, 1318.5, 1568.0
    notes = [[C, G], [C, E, G, 2 * C], [C / 2, G / 2, C, E, G, 2 * C, 2 * E]][tier]
    gap, secs, ring = [(.09, .8, 7), (.08, 1.4, 5), (.08, 2.3, 3.2)][tier]

    def make(B):
        r = rnd(9031 + tier)
        seq = [(f, .02 + i * gap, .6 + .4 * (i == len(notes) - 1)) for i, f in enumerate(notes)]
        extra = [(wood(r, 420 - 50 * tier, .16, .6), 0, .4 + .15 * tier)]
        if tier:
            extra.append((low(r, 150 - 15 * tier, .4, 13), 0, .25 * tier))
            for k in range(5 + 9 * (tier - 1)):                                  # (tiny blocks raining down, all in the chord)
                f = r.choice([2 * C, 2 * E, 2 * G, 4 * C])
                extra.append((block(r, f, B, .22, 18, .2), .35 + tier * .1 + .075 * k + r.uniform(0, .03), .22 * .93 ** k))
        if tier == 2:
            seq += [(f, .72, .5) for f in (C / 2, C, E, G, 2 * C)]
            extra.append((low(r, 110, .5, 8), .72, .6))
        return run(r, B, seq, secs, ring, secs * .75, extra, wet=.13, size=.2 + .1 * tier, tail=secs + .3)
    return make
