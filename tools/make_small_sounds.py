"""The safe, healing items, going down and getting up, swapping guns and aiming, empty shells, cans and bottles, curtains and lamps, the heartbeat and the pings (0.43):
Bloxov's own, picked by the owner by ear (2027-01-01). Most keep the body of the sound before them (art_source/sounds/, from make_sounds.py
and make_polish_sounds.py) with real cloth, metal, tin and glass on it; the medkit is a hard case now, and the safe is all new: four slow clicks
of the dial, the handle, the door letting go, and no creak.

The beats inside each are the old ones (except the safe's), and so is the loudness (A-weighted, loudest 60 ms).
Recordings: art_source/sounds/recordings (CC0). Same files every run.

Run from the repo root:  python3 tools/make_small_sounds.py
"""
import numpy as np

import bloxov_sound_kit as kit
import bloxov_sound_recordings as rec
import make_gun_handling as G
import make_hifi_sounds as H
import make_movement as V

P = kit.P
norm, n_of, times, mix, SR = P.norm, P.n_of, P.times, kit.mix, H.SR
hit, along, cloth, bag, clack = V.hit, V.along, V.cloth, V.bag, V.clack


def tick(q=1.): return hit("barn-bolt", 2, .05, 60, q)
def buckle(q=.6): return hit("seatbelt", 0, .05, 60, q, 250, 5000)
def zipper(secs, pitch): return along("zip", 0, secs, pitch, 250, 4500, .6)
def case(i, q): return hit("plastic-case", i, .14, 22, q, 70, 5000)
def tin(i, q, decay): return hit("metal-bucket", i, .2, decay, q, 200, 5000)


def rip(v, secs, pitch=.5):
    """Cloth torn, slowed so it is thick, not a hiss."""
    return along("fabric-tear", .3 * v, secs, pitch, 250, 4500, .35)


def gulp(hz):
    """A swallow: a mouth pop slowed down, falling."""
    pop = rec.cut("tongue", 1.555, .1, .3, 120, 1800)
    t = times(n_of(.12))
    f = hz * (1 + .6 * np.exp(-t * 30)) * np.exp(-t * 2)
    low = norm(np.sin(2 * np.pi * np.cumsum(f) / SR) * np.exp(-t * 32) * np.minimum(1, t / .006))
    return norm(mix(.14, (low, 0, .8), (pop * P.env(len(pop), .004, 30), .004, .7)))


def safe():
    """Four slow clicks, each a little lower; it drops in, the handle turns, the door lets go."""
    dial = [(mix(.07, (tick(.95 - .06 * k), 0, .8), (V.thump(300 - 20 * k, 90, .05), 0, .3)), .15 * k, .45) for k in range(4)]
    slide = norm(along("barn-bolt", .05, .16, .7, 400, 3500, .6))
    return mix(1.5, *dial, (clack(.75), .62, .6), (slide, .74, .35), (hit("barn-bolt", 1, .12, 26, .75), .92, .9),
               (hit("car-door", 0, .3, 11, 1., 40, 2500), .98, .8))


def bandage():
    """Three pulls: 0, .28 and .55 s."""
    return mix(1., *[(rip(k, .2), at, .8) for k, at in enumerate((0, .28, .55))], (G.body("items/bandage", 4000), 0, .3), (cloth(2., .25), .68, .4))


def medkit():
    """A hard case: two latches, the lid, hands in it."""
    return mix(1.3, (buckle(.5), 0, .5), (case(0, .8), 0, .7), (buckle(.45), .14, .5), (case(1, .75), .3, .9), (cloth(4., .35, .34), .5, .7),
               (bag(1, 40, 1.2), .66, .35), (along("paper", 0, .3, .5, 250, 3000, .5), .85, .4))


def trauma_kit():
    """A zip to .55 s, hands, tape from 1.05 s, hands, the buckle at 1.95 s."""
    return mix(2.3, (zipper(.56, .7), 0, .7), (cloth(2., .45), .55, .5), (along("velcro", 0, .45, .35, 250, 4000, .6), 1.05, .6),
               (cloth(4., .35), 1.55, .4), (buckle(.7), 1.95, .5), (clack(1.1), 2., .7))


def drink():
    """The can cracks open at 0, gulps at .5, .8 and 1.1 s."""
    fizz = along("air-leak", 0, .42, .6, 700, 6000, .1)
    fizz = norm(fizz * np.exp(-times(len(fizz)) * 7))
    return mix(1.3, (hit("soda-can", 0, .07, 40, .9, 250, 7000), 0, .7), (fizz, .03, .3), (G.body("items/drink", 500), 0, .5),
               *[(gulp(230 * k), at, .75) for k, at in ((1, .5), (1.06, .8), (.93, 1.1))])


def draw():
    """Cloth, then it lands in your hands at .15 s."""
    return mix(.34, (G.body("items/draw", 1500), 0, .6), (cloth(1.5, .2), 0, .6), (clack(1.1), .15, .7), (tick(1.1), .2, .35))


def aim():
    return mix(.2, (G.body("items/aim", 1800), 0, .6), (cloth(1.5, .17), 0, .8))


def casing(v):
    """A brass case landing: it clinks lower and duller than a bell."""
    r = np.random.default_rng(7130 + v)
    strike = hit("bottle-cap", 0, .03, 90, .6, 300, 9000)
    return mix(.34, *[(V.ring(r, strike, (1750, 1950, 1600)[v] * k, 30), at, g)
                      for k, at, g in ((1, 0, 1), (1.05, .07 + .02 * v, .5), (1.1, .14 + .02 * v, .25))])


def can():
    return mix(.34, (V.body("can", 2000), 0, .4), (tin(0, 1.3, 26), 0, .8), (tin(1, 1.4, 40), .09, .45), (tin(2, 1.5, 45), .16, .25))


def bottle():
    def clink(q, decay): return hit("bottle-table", 0, .18, decay, q, 150, 5000)
    return mix(.36, (clink(1.4, 26), 0, .9), (hit("bottles-clink", 0, .16, 34, .5, 300, 7000), 0, .35), (clink(1.55, 36), .09, .5), (clink(1.7, 42), .16, .3))


def downed():
    """Cloth, the body lands at .12 s, your kit after."""
    return mix(.6, (V.body("downed", 500), 0, .8), (cloth(1.5, .26), 0, .6), (bag(0, 18), .12, .6), (buckle(.5), .2, .25), (clack(1.1), .27, .25))


def reviving():
    return mix(.95, (V.body("reviving", 3000), 0, .3), (cloth(1.5, .32), 0, .6), (rip(0, .2), .3, .7), (cloth(4., .3), .55, .6))


def get_up():
    """Cloth, then a boot plants at .3 s."""
    return mix(.55, (V.body("get_up", 1200), 0, .5), (cloth(1.5, .34), 0, .8), (buckle(.55), .15, .2), (V.boots(0, 28), .3, .7))


def curtain():
    """A heavy one."""
    return mix(.6, (cloth(3.5, .5, .3, 1900), 0, .9), (bag(0, 30, .8), .12, .25), (cloth(5., .25, .34), .3, .5))


def lamp_creak():
    r = np.random.default_rng(7160)
    return mix(.6, (clack(.9), 0, .5), (V.groan(along("swing-creak", 0, .42, .4, 250, 1600, .45)), .03, .8), (V.ring(r, tick(.9), 300, 12), 0, .3))


def heartbeat():
    """Lub-dub: the old one a little fuller, so small speakers carry it, and a hint of your jacket."""
    return mix(.46, (V.body("heartbeat", 400), 0, .8), (V.thump(105, 26, .2), 0, .5), (V.thump(92, 26, .2), .17, .35), (cloth(1.5, .2), 0, .06))


def blip(hz, secs, buzz):
    """A field radio's tone, through its small speaker."""
    n = n_of(secs)
    edge = np.minimum(1, np.arange(n) / 200) * np.minimum(1, (n - np.arange(n)) / 700)
    return kit.P.band(np.tanh(buzz * np.sin(2 * np.pi * hz * times(n))) * edge, 350, 3200)


def ping():
    """A spot: the radio's key, then two tones going up."""
    return mix(.4, (clack(.9), 0, .5), (blip(587, .09, 2.5), .03, .6), (blip(880, .12, 2.5), .14, .6))


def ping_enemy():
    """An enemy: three quick low ones."""
    return mix(.44, (clack(.7), 0, .5), *[(blip(466, .07, 4), .03 + .11 * i, .7) for i in range(3)])


# file: (how it is made, the sounds before it, whose loudness it gets)
MADE = {f"items/{n.__name__}": (n, [f"items/{n.__name__}"]) for n in (bandage, medkit, trauma_kit, drink, draw, aim)}
MADE.update({f"world/{n.__name__}": (n, [f"world/{n.__name__}"]) for n in (safe, can, bottle, downed, reviving, get_up, curtain, lamp_creak, heartbeat)})
MADE.update({f"ui/{n.__name__}": (n, [f"ui/{n.__name__}"]) for n in (ping, ping_enemy)})
for _v in range(3):
    MADE[f"world/casing{_v + 1}"] = (lambda v=_v: casing(v), ["world/casing1", "world/casing2", "world/casing3"])


if __name__ == "__main__":
    for name, (make, was) in MADE.items():
        want = float(np.mean([H.loudness(G.before(n)) for n in was]))
        H.save(name + ".wav", H.match(rec.soft(make(), 1.2), want))
    print("built", len(MADE), "sounds")
