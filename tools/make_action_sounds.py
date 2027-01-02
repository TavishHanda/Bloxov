"""The Wasp, the Mauler and the Lancer, the grenade, being hit, the knife, throwing, getting a med out, dropping things, and water (0.43):
Bloxov's own, picked by the owner by ear (2027-01-01). The Mauler and the Lancer are real guns slowed down, with a boom under them and an echo;
the Wasp is a tight block punch; the rest keep the sound before them (art_source/sounds/) with a real recording in it. The Hound, the Stinger,
the Reaper, glass and the looting sounds stayed as they were (owner).

As loud and as long as before (A-weighted, loudest 60 ms). Recordings: art_source/sounds/recordings (CC0). Same files every run.

Run from the repo root:  python3 tools/make_action_sounds.py
Then the guns' other versions:  python3 tools/make_sound_variants.py --only wasp,mauler,lancer  and  python3 tools/make_far_shots.py
"""
import numpy as np

import bloxov_sound_kit as kit
import bloxov_sound_recordings as rec
import make_gun_handling as G
import make_hifi_sounds as H
import make_movement as V
from make_small_sounds import rip

P = kit.P
norm, env, n_of, times, mix, SR = P.norm, P.env, P.n_of, P.times, kit.mix, H.SR
hit, along, cloth, bag, clack, body, press = V.hit, V.along, V.cloth, V.bag, V.clack, G.body, G.press
# Where each thing starts in its recording.
SMG, SHOTGUN, SHOTGUN_2, RIFLE = .065, .555, 1.655, 2.465      # (gunshots.wav)


def shot(at, secs, pitch, hi, decay):
    """A real gun, from just before its crack; its tail let die a little sooner."""
    x = rec.cut("gunshots", at - .004, secs, pitch, 60, hi)
    return norm(np.tanh(1.6 * norm(x * env(len(x), .0003, decay))))


def boom(f, decay, secs, drop=2.2):
    """Weight that falls in pitch, with overtones so small speakers still play it."""
    t = times(n_of(secs))
    ph = 2 * np.pi * np.cumsum(f * (1 + (drop - 1) * np.exp(-t * 55))) / SR
    return norm(np.tanh(1.5 * (np.sin(ph) + .35 * np.sin(2 * ph + .5) * np.exp(-t * 20)) * np.exp(-t * decay)) * np.minimum(1, t / .001))


def one(tape, at, secs, decay, pitch, lo, hi):
    """One hit in a recording, its tail closed down."""
    x = rec.cut(tape, at - .004, secs, pitch, lo, hi)
    return norm(x * env(len(x), .0005, decay))


def far(x, hi): return P.band(x, None, hi, 2)
def punch(): return hit("hand-slap", 0, .14, 30, .5, 80, 3000)


def heavy(at, secs, pitch, decay, note, action):
    """The Mauler and the Lancer."""
    return mix(secs, (shot(at, secs, pitch * .78, 7000, decay * .8), 0, .9), (boom(note * .8, decay * 2.4, .5), 0, .8),
               (far(shot(SHOTGUN, secs, .6, 2500, decay), 1500), .018, .35), (clack(.8), action, .1))


def shot_mauler(): return heavy(SHOTGUN, 1.1, .8, 5, 70, .09)
def shot_lancer(): return heavy(RIFLE, 1.7, .85, 3, 78, .1)


def shot_wasp():
    return mix(.55, (press(118 * 2.6, .12, 32), 0, .8), (boom(118 * 1.1, 44, .25, 3), 0, .8), (shot(SMG, .3, 1.25, 4500, 33), 0, .4),
               (G.plastic(1.1), .038, .12))


def explosion():
    """A real blast under it, a low rumble of stone, and bits coming back down."""
    r = np.random.default_rng(9090)
    bits = [(hit("stone-falling", i % 4, .06, 60, 1.2 * r.uniform(.7, 1.3), 300, 5000), .35 + r.gamma(2.2, .24), r.uniform(.05, .2)) for i in range(22)]
    return mix(2.4, (body("hifi/explosion", 1500), 0, .9), (shot(SHOTGUN_2, 1.4, .5, 6000, 3), 0, .5),
               (far(along("tombstone-long", 0, 1.8, .5, 70, 900, .15), 800), .08, .4), *bits)


def hurt():
    return mix(.42, (body("hifi/hurt", 700), 0, .9), (punch(), 0, .4), (cloth(1.5, .2), .03, .35), (bag(0, 30), .02, .25))


def air(name, secs, pitch, v=0):
    """A blade through the air, and your sleeve."""
    return mix(secs + .05, (along("sword-swing", .05, secs, pitch, 180, 4500, .5), 0, .8), (cloth(1.5 + v, .2), .02, .45), (body(name, 1200), 0, .3))


def knife_stab():
    """Into someone: a thump and cloth, nothing wet."""
    return mix(.34, (body("items/knife_stab", 500), 0, .9), (punch(), 0, .4), (rip(0, .12, .6), .01, .3))


def knife_hit_soft():
    return mix(.28, (body("items/knife_hit_soft", 900), 0, .7), (hit("log-axe", 0, .12, 32, 1.1, 120, 5000), 0, .7))


def knife_hit_hard():
    return mix(.4, (one("knife-table", .05, .3, 14, 1, 300, 7000), 0, .8), (hit("stone-falling", 2, .08, 45, 1.2, 300, 7000), 0, .5), (G.slide(.1, 1.1), .02, .2))


def pouch():
    """A velcro flap, then cloth."""
    return mix(.46, (along("velcro", 0, .24, .35, 250, 4500, .6), 0, .7), (cloth(1.5, .26), .14, .6))


def drop():
    return mix(.56, (body("items/drop", 700), 0, .8), (cloth(1.5, .12), 0, .35), (bag(0, 18), .08, .7), (bag(2, 36, 1.2), .2, .25))


def swim(v):
    return mix(.68, (body(f"world/swim{v + 1}", 2500), 0, .5), (along("bathtub", (.05, .85, 1.2)[v], .62, .9, 250, 5000, .4), 0, .8))


def splash(name, secs, decay):
    return mix(secs, (body(name, 3000), 0, .7), (rec_splash(secs, decay), 0, .8), (one("splash-step", .05, .3, 12, .8, 150, 5000), 0, .3))


def rec_splash(secs, decay):
    x = rec.cut("bathtub", .121, secs, .8, 150, 6000)
    return norm(x * env(len(x), .004, decay))


def water_out():
    """Water running off you, your clothes, the last drops."""
    r = np.random.default_rng(9150)
    return mix(1.6, (body("world/water_out", 4000), 0, .6), (along("bathtub", .8, 1.3, .9, 250, 5000, .2), 0, .7), (cloth(1.5, .4), .05, .3),
               *[(one("drop-water", .05, .12, 40, r.uniform(1.1, 1.7), 250, 5000), .6 + .13 * i, .2) for i in range(6)])


# file: (how it is made, the sounds before it, whose loudness it gets)
MADE = {n.__name__: (n, [f"hifi/{n.__name__}"]) for n in (shot_wasp, shot_mauler, shot_lancer, explosion, hurt)}
MADE.update({f"items/{n.__name__}": (n, [f"items/{n.__name__}"]) for n in (knife_stab, knife_hit_soft, knife_hit_hard, pouch, drop)})
MADE["swing"] = (lambda: air("swing", .22, .75), ["swing"])
MADE["throw"] = (lambda: air("throw", .25, .85), ["throw"])
MADE["world/splash_big"] = (lambda: splash("world/splash_big", 1.1, 5), ["world/splash_big"])
MADE["world/splash_small"] = (lambda: splash("world/splash_small", .7, 8), ["world/splash_small"])
MADE["world/water_out"] = (water_out, ["world/water_out"])
for _v in range(2):
    MADE[f"items/knife_swing{_v + 1}"] = (lambda v=_v: air(f"items/knife_swing{v + 1}", .28, (1.05, .92)[v], v), ["items/knife_swing1", "items/knife_swing2"])
for _v in range(3):
    MADE[f"world/swim{_v + 1}"] = (lambda v=_v: swim(v), ["world/swim1", "world/swim2", "world/swim3"])


if __name__ == "__main__":
    for name, (make, was) in MADE.items():
        want = float(np.mean([H.loudness(G.before(n)) for n in was]))
        H.save(name + ".wav", H.match(rec.soft(make(), 1.2), want))
    print("built", len(MADE), "sounds")
