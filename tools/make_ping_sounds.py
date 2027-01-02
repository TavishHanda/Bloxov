"""The two ping sounds (PingHUD): a soft wood-and-glass "tok-ting" for a spot or loot, and a lower, tighter double knock
for an enemy. Short and quiet enough to sit under gunfire. Same format and helpers as make_polish_sounds.py.

Since 0.43 the game plays make_small_sounds.py's radio tones instead; these are kept in art_source/sounds/ui.

Run from the repo root:  python3 tools/make_ping_sounds.py
"""
import numpy as np

from make_polish_sounds import band, n_of, times, write


def knock(seconds, partials, decay, noise, seed):
    """Something struck once: damped partials [(Hz, level)] and a puff of noise at the start."""
    t = times(n_of(seconds))
    x = sum(level * np.sin(2 * np.pi * hz * t) * np.exp(-t * decay * (1 + i * 0.6)) for i, (hz, level) in enumerate(partials))
    puff = band(np.random.default_rng(seed).standard_normal(len(t)), 500, 3500) * np.exp(-t * 160)
    return x + puff * noise


def put(out, x, at):
    start = n_of(at)
    end = min(len(out), start + len(x))
    out[start:end] += x[: end - start]


def spot():
    out = np.zeros(n_of(0.42))
    put(out, knock(0.12, [(620, 0.8), (1510, 0.25)], 45, 0.5, 1), 0.0)
    put(out, knock(0.34, [(1245, 0.7), (2495, 0.2), (3740, 0.07)], 13, 0.1, 2), 0.065)
    return band(out, 200, 6500)


def enemy():
    out = np.zeros(n_of(0.4))
    for at, level, seed in [(0.0, 0.8, 3), (0.11, 1.0, 4)]:
        put(out, level * knock(0.26, [(415, 0.9), (622, 0.5), (1330, 0.2)], 19, 0.7, seed), at)
    return band(out, 150, 5500)


if __name__ == "__main__":
    write("ui/ping.wav", spot())
    write("ui/ping_enemy.wav", enemy())
