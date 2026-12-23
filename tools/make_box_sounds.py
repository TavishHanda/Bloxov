"""The sounds of opening one of Ming's boxes (scripts/box_opening.gd): the box landing, the note the light plays as it
climbs a rarity (the game plays it higher each step), and what bursts out, bigger the rarer the item. New files only;
each sound has its own seed, so re-running gives the same files. Same format as make_polish_sounds.py (22 050 Hz, mono).

Run from the repo root:  python3 tools/make_box_sounds.py
"""
import numpy as np

import make_polish_sounds as P

band, place, norm, partials, times, n_of, env, thud = P.band, P.place, P.norm, P.partials, P.times, P.n_of, P.env, P.thud


def bell(freq, seconds, decay, rng):
    """A soft mallet note: a warm fundamental and a few quicker, quieter partials."""
    n = n_of(seconds)
    x = partials(n, [freq, freq * 2, freq * 3.01, freq * 5.4], [decay, decay * 1.7, decay * 2.6, decay * 5], [1.0, 0.35, 0.16, 0.08], rng)
    return x * np.minimum(1.0, times(n) / 0.003)


def drop():
    rng = np.random.default_rng(7100)
    out = np.zeros(n_of(0.5))
    place(out, norm(thud(0.45, 130, 48, 22, 13, rng, 0.5, 1400, 30)), 0.0, 1.0)
    for at, f in ((0.012, 420), (0.02, 690), (0.075, 510)):   # (the latches and what's inside jump)
        place(out, norm(partials(n_of(0.12), [f, f * 2.3, f * 3.9], [45, 60, 80], [1, 0.5, 0.3], rng)), at, 0.22)
    return out


def step():
    rng = np.random.default_rng(7101)
    out = np.zeros(n_of(0.55))
    place(out, bell(523.25, 0.55, 9, rng), 0.0, 1.0)
    place(out, bell(784.0, 0.45, 11, rng), 0.03, 0.4)
    return out


def win(notes, gap, seconds, decay, sparkle, boom, seed):
    """`notes` up one after the other over a burst of air; `sparkle` tiny high bells falling after, `boom` a low hit."""
    rng = np.random.default_rng(seed)
    n = n_of(seconds)
    out = np.zeros(n)
    air = band(rng.uniform(-1, 1, n), 500, 5000) * env(n, 0.01, 9)
    out += 0.28 * norm(air)
    if boom:
        place(out, norm(thud(0.7, 110, 42, 14, 7, rng, 0.2)), 0.0, boom)
    for i, f in enumerate(notes):
        last = i == len(notes) - 1
        place(out, bell(f, seconds - i * gap, decay * (0.6 if last else 1.0), rng), 0.02 + i * gap, 0.55 if last else 0.42)
    for _ in range(sparkle):
        at = 0.15 + rng.uniform(0, seconds * 0.55)
        place(out, partials(n_of(0.3), [rng.choice([2093.0, 2637.0, 3136.0, 4186.0])], [16], rng=rng), at, rng.uniform(0.04, 0.1))
    return out


C, E, G, C2, E2, G2, C3 = 523.25, 659.25, 783.99, 1046.5, 1318.5, 1568.0, 2093.0
P.write("ui/box_drop.wav", drop())
P.write("ui/box_step.wav", step(), 0.7)
P.write("ui/box_win_1.wav", win([C, G], 0.09, 0.8, 7, 0, 0.0, 7110), 0.7)
P.write("ui/box_win_2.wav", win([C, E, G, C2], 0.08, 1.3, 5, 10, 0.5, 7111), 0.8)
P.write("ui/box_win_3.wav", win([C, E, G, C2, E2, G2, C3], 0.085, 2.2, 3.4, 34, 0.9, 7112), 0.9)
