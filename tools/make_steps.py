"""Bloxov's footsteps (0.43): picked by the owner by ear (2027-01-01) from three sets. Each step keeps the low thud it always had
(art_source/sounds/, from make_sounds.py) and swaps the plain noise on top for a real boot on real ground, with a strap creaking
softly as the weight lands. Wood has a soft block pressed under the heel instead (the family of the hit sound).

Heard just as far and as loud as before (gameplay): fit() gives every step the old set's loudness (A-weighted, loudest 60 ms) AND
its total energy. Recordings: art_source/sounds/recordings (CC0), one step every half second, each starting 0.05 s in.
Same files every run.

Run from the repo root:  python3 tools/make_steps.py
Then the steps heard through walls and floors:  python3 tools/make_step_variants.py
"""
import wave
from multiprocessing import Pool

import numpy as np

import bloxov_sound_kit as kit
import bloxov_sound_recordings as rec
import make_hifi_sounds as H

P = kit.P
SR = H.SR
band, norm, env, n_of, times = P.band, P.norm, P.env, P.n_of, P.times

# ground: (file name, how many takes before, how many now)
KINDS = {"dirt": ("step", 3, 4), "wood": ("steps/wood", 3, 4), "metal": ("steps/metal", 3, 4),
         "concrete": ("steps/concrete", 3, 4), "water": ("steps/water", 3, 4), "rustle": ("steps/rustle", 2, 3)}
PITCH = (1, 1.05, .95, 1.02)      # (each take a little different)


def before(name):
    """A step as it was before, at 48 kHz."""
    with wave.open(str(H.BEFORE / (name + ".wav"))) as w:
        x = np.frombuffer(w.readframes(w.getnframes()), "<i2") / 32768
        sr = w.getframerate()
    return band(np.interp(np.arange(0, len(x) - 1, sr / SR), np.arange(len(x)), x), None, 10000, 4)


def low(name, v, hi=420):
    """The old step's thud, without the noise on top."""
    return norm(band(before(f"{name}{v % 3 + 1}"), None, hi, 3))


def boot(name, v, secs, decay, pitch=1., lo=None, hi=None, attack=.0008):
    """One real footstep, its tail closed down so the recording's background never shows."""
    x = rec.cut(name, .05 + .5 * v, secs, pitch, lo, hi)
    return norm(x * env(len(x), attack, decay))


def thump(f, decay, secs=.16):
    """A little weight under the water, with overtones so small speakers still play it."""
    t = times(n_of(secs))
    ph = 2 * np.pi * np.cumsum(f * (1 + .6 * np.exp(-t * 55))) / SR
    return norm(np.tanh(1.5 * (np.sin(ph) + .3 * np.sin(2 * ph + .5) * np.exp(-t * 20)) * np.exp(-t * decay)) * np.minimum(1, t / .0012))


def strap(v):
    """A leather strap taking the weight, just after the foot lands."""
    x = rec.cut("belt-buckle", .05 + .5 * v, .09, .55, 500, 3200)
    return norm(x * P.swell(len(x), .4))


def press(hz):
    """A soft block pressed under the heel: a round low note scooping up, and a mouth pop slowed right down."""
    pop = rec.cut("tongue", 1.555, .06, .34, 180, 2200)
    return norm(kit.mix(.11, (rec.scoop(hz, .1, 48, .4, 110, .3), 0, 1), (pop * env(len(pop), .001, 45), .001, .55)))


def plate(rng, hit, base, ring):
    """A metal tread struck by the real boot: dull, uneven modes that die quickly, so no clean ringing note."""
    ir = kit.struck(rng, .3, base, ring, 9, 26, .0005, .66, .06, 0)
    return norm(kit.conv(hit[:n_of(.05)], ir)[:n_of(.34)])


def make(kind, v, g=1.):
    """Take `v` of a step; `g`: how loud the real ground is against the thud."""
    r = np.random.default_rng(20000 + 10 * len(kind) + v)
    p = PITCH[v]
    s = (strap(v), .035, .07)
    if kind == "dirt":       # (the gravel slowed and darkened: soft grit, no crunch)
        return kit.mix(.2, (low("step", v), 0, 1), (boot("boots-gravel", v, .17, 26, .8 * p, 250, 3800), 0, .3 * g),
                       (boot("boots-grass", v, .2, 18, .8 * p, 250, 5000), .012, .16 * g), s)
    if kind == "wood":
        return kit.mix(.24, (low("steps/wood", v), 0, .9), (press(142 * (1, 1.12, .92, 1.05)[v] * 1.9), .002, .6),
                       (boot("boots-pontoon", v, .2, 28, p, 90, 6000), 0, .4 * g))
    if kind == "metal":
        hard = lambda d: boot("running-concrete", v, .15, d, 1.05 * p, 150, 9000)
        return kit.mix(.36, (low("steps/metal", v, 300), 0, 1), (plate(r, hard(40), 300 * p, 15), 0, .5 * g), (hard(60), 0, .2 * g), s)
    if kind == "concrete":   # (with the hard little click of a heel)
        return kit.mix(.18, (low("steps/concrete", v), 0, 1), (boot("shoes-stone-stairs", v, .15, 38, p, 150, 9000), 0, .5 * g),
                       (boot("boots-gravel", v, .05, 75, 1.05 * p, 2200, 9500), 0, .2 * g), s)
    if kind == "water":
        return kit.mix(.36, (boot("shoes-water", v, .33, 10, .85 * p, 250, 8000, .006), 0, 1),
                       (thump(105 * (1, 1.12, .92, 1.05)[v], 30), 0, .13 / g))
    tall = boot("boots-tall-grass", v, .36, 5, .85, 500, 8000, .03)
    return kit.mix(.4, (tall * P.swell(len(tall), .35), 0, 1), (boot("steps-twigs", v, .12, 30, .7, 400, 6000), .05, .3))


def power(x):
    return float(np.sqrt((x ** 2).sum() / SR))


def fit(kind, v, want, weight):
    """A step at the old loudness AND the old total energy: more ground, less boom, until both agree."""
    lo, hi = .5, 12.
    for _ in range(1 if kind == "rustle" else 9):      # (a bush has no thud to balance)
        g = (lo * hi) ** .5
        y = H.match(rec.soft(make(kind, v, g), 1.15), want)
        lo, hi = (g, hi) if power(y) > weight else (lo, g)
    return y


def build(kind):
    name, old, count = KINDS[kind]
    was = [before(f"{name}{i + 1}") for i in range(old)]
    want, weight = float(np.mean([H.loudness(x) for x in was])), float(np.mean([power(x) for x in was])) * 1.06
    for v in range(count):
        H.save(f"{name}{v + 1}.wav", fit(kind, v, want, weight))


if __name__ == "__main__":
    with Pool() as pool:
        pool.map(build, KINDS, 1)
    print("built", sum(k[2] for k in KINDS.values()), "steps")
