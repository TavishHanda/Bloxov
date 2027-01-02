"""Reloads, the shotgun's pump and shells, the sniper's bolt, bullets hitting dirt, wood and concrete, and bullets flying past (0.43): Bloxov's
own, picked by the owner by ear (2027-01-01). Most keep the body of the sound before them (art_source/sounds/, from make_sounds.py) with real
metal or earth on it; wood and concrete are heavier, with bits coming off; shells have a soft block pop; a
bullet flying past is a dry crack and torn air.

The beats inside each reload sound are the old ones (they are timed to the hands), and so is the loudness (A-weighted, loudest 60 ms).
Recordings: art_source/sounds/recordings (CC0), one hit every half second, each 0.05 s in. Same files every run.

Run from the repo root:  python3 tools/make_gun_handling.py
"""
import wave

import numpy as np

import bloxov_sound_kit as kit
import bloxov_sound_recordings as rec
import make_hifi_sounds as H

P = kit.P
SR = H.SR
band, norm, env, n_of, times, mix = P.band, P.norm, P.env, P.n_of, P.times, kit.mix
VARY = (1, 1.07, .94)      # (each bullet hit has three takes)


def before(name):
    """The sound before this one, at 48 kHz."""
    with wave.open(str(H.BEFORE / (name + ".wav"))) as w:
        x = np.frombuffer(w.readframes(w.getnframes()), "<i2") / 32768
        sr = w.getframerate()
    return band(np.interp(np.arange(0, len(x) - 1, sr / SR), np.arange(len(x)), x), None, 10000, 4)


def body(name, hi):
    """Its weight, without the noise on top."""
    return norm(band(before(name), None, hi, 3))


def piece(tape, i, secs, decay=20., pitch=1., lo=150, hi=8000, early=0.):
    """Hit number `i` of a recording (from `early` seconds before it), its tail closed down."""
    x = rec.cut(tape, .05 + .5 * i - early, secs, pitch, lo, hi)
    return norm(x * env(len(x), .0005, decay))


def thump(f, decay, secs=.14):
    """Weight, with overtones so small speakers still play it."""
    t = times(n_of(secs))
    ph = 2 * np.pi * np.cumsum(f * (1 + .6 * np.exp(-t * 55))) / SR
    return norm(np.tanh(1.5 * (np.sin(ph) + .35 * np.sin(2 * ph + .5) * np.exp(-t * 20)) * np.exp(-t * decay)) * np.minimum(1, t / .001))


def press(hz, secs=.1, fall=50):
    """A soft block pressed in: a round note scooping up, and a mouth pop slowed right down."""
    pop = rec.cut("tongue", 1.555, .06, .34, 180, 2600)
    return norm(mix(secs + .01, (rec.scoop(hz, secs, fall, .4, 110, .3), 0, 1), (pop * env(len(pop), .001, 45), .001, .6)))


def slide(secs, pitch=1.):
    """Metal running along metal, before it lands."""
    x = rec.cut("barn-bolt", .05, secs, pitch, 400, 5000, False)
    return norm(x * P.swell(len(x), .6))


def crumbs(rng, count, start, spread, tape, takes, pitch, hi):
    """Bits coming off and landing, quieter and quieter."""
    out = np.zeros(n_of(.45))
    for i in range(count):
        P.place(out, piece(tape, i % takes, .05, 90, pitch * rng.uniform(.8, 1.25), 500, hi), start + spread * (i + rng.uniform(0, .8)) / count, .8 ** i)
    return norm(out)


def clack(q=1.): return piece("door-lock", 0, .09, 32, q)
def knock(q=1.): return piece("door-lock", 1, .07, 45, q)
def seat(q=1.): return piece("barn-bolt", 1, .1, 30, q)
def tick(q=1.): return piece("barn-bolt", 2, .05, 60, q)
def plastic(q=1.): return norm(rec.cut("flipper", 2.151, .08, q, 150, 8000) * env(n_of(.08), .0005, 38))


def mag_out():
    return mix(.15, (body("mag_out", 1500), 0, .8), (clack(), 0, .7), (slide(.1), .02, .25))


def mag_in():
    """Beats at 0, .18 and .30 s: it touches, it seats, the bolt goes home."""
    return mix(.48, (body("mag_in", 1800), 0, .75), (knock(1.05), 0, .5), (slide(.1), .07, .22), (seat(), .18, .8), (clack(1.15), .3, .75))


def shell_in():
    return mix(.15, (tick(1.2), 0, .35), (press(360), .03, .9), (plastic(1.25), .03, .5))


def pump():
    """Back at 0, forward at .16, locked at .23 s."""
    return mix(.42, (body("pump", 1400), 0, .75), (slide(.12), 0, .4), (seat(1.05), .01, .7), (slide(.07, 1.1), .14, .35), (clack(), .165, .65),
               (seat(.9), .23, .9))


def bolt():
    """Lift at 0, back at .09, forward at .26, down at .37 s."""
    return mix(.5, (body("bolt", 1800), 0, .7), (tick(1.3), 0, .6), (slide(.1), .05, .35), (clack(1.05), .09, .8), (slide(.09, 1.1), .2, .35),
               (seat(1.1), .26, .8), (tick(1.15), .37, .75))


def dirt(v):
    return mix(.3, (body("world/impact_dirt", 500), 0, .9), (piece("dirt-shovel", 0 if v < 2 else 1, .14, 26, .9 * VARY[v], 150, 4500), 0, .7),
               (piece("boots-gravel", v, .16, 24, .75 * VARY[v], 250, 4000, .004), .004, .5))


def wood(v):
    """A thick log, splinters off it."""
    r = np.random.default_rng(3170 + v)
    return mix(.34, (piece("log-axe", v, .12, 28, .8, 100, 7000), 0, 1), (thump(135 * VARY[v], 42), 0, .45),
               (piece("paintball-wood", v, .12, 30, .8 * VARY[v], 120, 7000), .002, .5), (piece("steps-twigs", v, .1, 38, .6, 400, 5500), .03, .3),
               (crumbs(r, 3, .1, .12, "steps-twigs", 3, .7, 4500), 0, .12))


def concrete(v):
    """A heavy smack, crumbs falling."""
    r = np.random.default_rng(3210 + v)
    return mix(.46, (piece("stone-falling", (2, 0, 3)[v], .12, 34, .75 * VARY[v], 200, 8000), 0, 1), (thump(140 * VARY[v], 48), 0, .45),
               (crumbs(r, 6, .06, .3, "stone-falling", 4, 1.6, 6000), 0, .4))


def torn_air(r, secs, low, high, rise, fall, dull):
    """Air torn open: real air leaking from a tire, close then gone. It gets duller as it leaves, with no note in it."""
    n = n_of(secs)
    t = times(n)
    x = rec.tape("air-leak")
    x = np.resize(x[int(r.integers(0, len(x) // 3)):], n) * .5 + r.normal(0, x.std(), n)
    near, off = norm(band(x, low, high)), norm(band(x, low * .6, high * dull))
    gone = np.clip(t / (secs * .6), 0, 1)
    return norm((near * (1 - gone) + off * gone) * np.minimum(1, t / rise) ** 2 * np.exp(-np.maximum(0, t - rise) * fall))


def snap(v):
    """A bullet going past: a dry crack, then torn air. Never shrill (owner, 0.20.9), and never a falling or sliding note: the one
    before this had one and sounded "like a laser" (owner, 2027-01-01)."""
    r = np.random.default_rng(7700 + v)
    q = (1, 1.1, .92, 1.05)[v]
    shot = (2.465, .065)[v % 2]      # (a rifle and an SMG in gunshots.wav: only the crack of them)
    x = rec.cut("gunshots", shot - .004, .05, q, 500, 4800)
    crack = norm(np.tanh(2 * norm(x * env(len(x), .0002, 130))))
    return mix(.24, (crack, 0, .9), (torn_air(r, .2, 700 * q, 4200, .006, 24, .45), .004, .5))


# file: (how it is made, the sounds before it, whose loudness it gets)
MADE = {"mag_out": (mag_out, ["mag_out"]), "mag_in": (mag_in, ["mag_in"]), "shell_in": (shell_in, ["shell_in"]), "pump": (pump, ["pump"]),
        "bolt": (bolt, ["bolt"])}
for _v in range(3):
    for _make in (dirt, wood, concrete):
        MADE[f"world/impact_{_make.__name__}{_v + 1}"] = (lambda m=_make, v=_v: m(v), [f"world/impact_{_make.__name__}"])
for _v in range(4):
    MADE[f"snap{_v + 1}"] = (lambda v=_v: snap(v), ["snap1", "snap2"])


if __name__ == "__main__":
    for name, (make, was) in MADE.items():
        want = float(np.mean([H.loudness(before(n)) for n in was]))
        H.save(name + ".wav", H.match(rec.soft(make(), 1.2), want))
    print("built", len(MADE), "sounds")
