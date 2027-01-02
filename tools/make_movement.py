"""Jumping, landing, climbing over things, going prone, ladders, doors, the bunker door and searching (0.43): Bloxov's own, picked by the owner
by ear (2027-01-01). Most keep the body of the sound before them (art_source/sounds/, from make_sounds.py) with real cloth, boots, wood and
metal on it; jumping, landing and going prone are heavier and come in two parts.

The beats inside each are the old ones, and so is the loudness (A-weighted, loudest 60 ms).
Recordings: art_source/sounds/recordings (CC0). Same files every run.

Run from the repo root:  python3 tools/make_movement.py
"""
import numpy as np

import bloxov_sound_kit as kit
import bloxov_sound_recordings as rec
import make_gun_handling as G
import make_hifi_sounds as H

P = kit.P
norm, n_of, times, mix, SR = P.norm, P.n_of, P.times, kit.mix, H.SR
VARY = (1, 1.06, .94)


def hit(tape, i, secs, decay, pitch=1., lo=150, hi=8000): return G.piece(tape, i, secs, decay, pitch, lo, hi, .004)
def body(name, hi=900): return G.body("world/" + name, hi)
def bag(v, decay, pitch=1.): return hit("canvas-bag", v % 3, .2, decay, pitch, 60, 5000)
def boots(v, decay, pitch=.9): return hit("running-hard", v % 3, .13, decay, pitch, 120, 6000)
def palm(v): return hit("hand-slap", v, .07, 60, .5, 150, 3000)
def heel(v, pitch=1.): return hit("running-hard", v, .1, 45, pitch, 150, 6000)
def latch(q=1.): return hit("door-lock", 1, .07, 45, q)
def clack(q=1.): return G.piece("door-lock", 0, .09, 32, q)


def thump(f, decay, secs=.14):
    """Weight, with overtones so small speakers still play it."""
    return G.thump(f, decay, secs)


def along(tape, at, secs, pitch, lo, hi, peak):
    """A stretch of a recording, swelling up and away."""
    x = rec.cut(tape, at, secs, pitch, lo, hi, False)
    return norm(x * P.swell(len(x), peak))


def cloth(at, secs, pitch=.42, hi=2500):
    """A real jacket rubbed, slowed down to heavy canvas."""
    return along("coat", at - .5, secs, pitch, 250, hi, .35)


def groan(x):
    """A creak with its sharp notes rounded off, so it groans instead of squeaking."""
    return norm(np.tanh(1.8 * norm(x)))


def ring(rng, strike, base, decay=14):
    """A dull steel rung, struck."""
    return norm(kit.conv(strike[:n_of(.05)], kit.struck(rng, .4, base, decay, 7, 24, .0005, .62, .05, 0))[:n_of(.42)])


def jump(v):
    """A heavy push off, and your jacket."""
    return mix(.34, (boots(v, 30, .8), 0, .7), (thump(120 * VARY[v], 45), 0, .5), (cloth(3.5 + v, .28, .36), .02, .8))


def land(v):
    """Heel, then toe and everything you carry."""
    return mix(.5, (thump(84 * VARY[v], 20, .3), 0, 1), (boots(v, 24, .7), 0, .7), (boots(v + 1, 30, .8), .07, .5), (bag(v, 14, .8), .05, .6),
               (hit("door-lock", 1, .07, 50, 1.3), .09, .12))


def vault(v):
    """A palm on top at 0, over it, boots down at .25 s."""
    return mix(.5, (body("vault", 700), 0, .6), (palm(v), 0, .7), (cloth(1.5 + v, .32), .05, .75), (boots(v, 34), .25, .5))


def prone():
    return mix(.6, (cloth(3.5, .36, .34), 0, .7), (bag(1, 15, .8), .12, .9), (thump(90, 26, .22), .12, .6), (bag(2, 24), .24, .5))


def rung(v):
    r = np.random.default_rng(5040 + v)
    strike = heel(v, VARY[v])
    return mix(.34, (body("rung", 500), 0, .9), (ring(r, strike, 330 * VARY[v], 15), 0, .55), (strike, 0, .25))


def ladder_grab():
    r = np.random.default_rng(5110)
    return mix(.62, (body("ladder_grab", 700), 0, .6), (palm(0), 0, .5), (ring(r, palm(0), 260, 10), 0, .5), (ring(r, heel(0), 330, 15), .22, .45))


def ladder_off():
    r = np.random.default_rng(5100)
    return mix(.6, (body("ladder_off", 700), 0, .7), (ring(r, heel(0), 290, 9), 0, .4), (boots(1, 28), .2, .6), (cloth(1.5, .2), .18, .25))


def door_open():
    """The latch at 0, then it swings for half a second."""
    return mix(.66, (latch(1.05), 0, .7), (clack(1.2), .03, .35), (body("door_open", 1400), 0, .22),
               (groan(along("closet-creak", .05, .55, .62, 250, 2600, .45)), .05, .6))


def door_close():
    return mix(.55, (groan(along("closet-creak", .05, .18, .7, 250, 2600, .45)), 0, .35), (body("door_close", 600), 0, .6),
               (hit("door-slam", 0, .25, 20, 1.1, 45, 4000), .17, .9), (latch(1.1), .2, .6))


def heavy_door():
    """It grinds for 1.3 s, then shuts home."""
    return mix(1.95, (body("heavy_door"), 0, .8), (along("tombstone", 0, 1.35, 1., 70, 2500, .5), 0, .5),
               (groan(along("metal-door", 0, 1.25, .4, 150, 1800, .5)), .1, .25), (hit("barn-bolt", 1, .12, 26, .7), 1.3, .8),
               (hit("car-door", 0, .25, 12, 1.2, 40, 3000), 1.3, .7))


def rummage(v):
    """A second and a bit of hands in a box: cloth, and small things knocking."""
    r = np.random.default_rng(5070 + v)
    bits = [lambda: hit("door-lock", 1, .07, 50, r.uniform(1., 1.5)), lambda: bag(int(r.integers(3)), 45, 1.3),
            lambda: hit("barn-bolt", 2, .05, 60, r.uniform(.9, 1.3)), lambda: norm(rec.cut("flipper", 2.151, .08, r.uniform(.8, 1.3), 150, 8000) * P.env(n_of(.08), .0005, 38))]
    parts = [(cloth(r.uniform(.6, 7), r.uniform(.12, .24), .46, 3600), i * 1.05 / 7 + r.uniform(0, .05), r.uniform(.4, .8)) for i in range(7)]
    for i in range(5):
        at = .08 + i * 1.05 / 5 + r.uniform(0, .07)
        parts.append((bits[i % 4](), at, r.uniform(.25, .5)))
    return mix(1.4, *parts)


# file: (how it is made, the sounds before it, whose loudness it gets)
MADE = {n.__name__: (n, [n.__name__]) for n in (prone, ladder_grab, ladder_off, door_open, door_close, heavy_door)}
for _v in range(3):
    for _make in (jump, land, vault):
        MADE[f"{_make.__name__}{_v + 1}"] = (lambda m=_make, v=_v: m(v), [_make.__name__])
    MADE["rung" + ("", "2", "3")[_v]] = (lambda v=_v: rung(v), ["rung", "rung2", "rung3"])
for _v in range(2):
    MADE[f"rummage{_v + 1}"] = (lambda v=_v: rummage(v), ["rummage"])


if __name__ == "__main__":
    for name, (make, was) in MADE.items():
        want = float(np.mean([H.loudness(G.before("world/" + n)) for n in was]))
        H.save("world/" + name + ".wav", H.match(rec.soft(make(), 1.2), want))
    print("built", len(MADE), "sounds")
