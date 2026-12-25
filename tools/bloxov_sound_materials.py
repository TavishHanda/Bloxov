"""The sounds the owner picked from the third round: each one its own material, made in its own way (pipe, stone, iron,
glass, a thumb piano's tongue, a spring, breath, water, a reed), because sounds built from one voice all come out alike.
What ties them together: a hollow cube knock on the front of most, one scale (C D E G A), one small room, a little wear.
"""
import numpy as np

import bloxov_sound_kit as K

H, P = K.H, K.P
SR = K.SR
mix, cloth, rnd, conv = K.mix, K.cloth, K.rnd, K.conv
n_of, times, norm, band, env, sweep, swell = P.n_of, P.times, P.norm, P.band, P.env, P.sweep, P.swell
C3, G3, A3, C4, D4, E4, G4, A4 = 130.8, 196.0, 220.0, 261.6, 293.7, 329.6, 392.0, 440.0


def steps(n, seconds, count=6, fall=0.55):
    """The square-step fade."""
    s = fall ** np.floor(times(n) / (seconds / count))
    w = n_of(0.0025)
    return np.convolve(np.concatenate([np.full(w, s[0]), s]), np.ones(w) / w)[w: w + n]


def cube(r, f=700, seconds=0.05):
    n = n_of(seconds)
    x = P.partials(n, [f, f * 1.19, f * 1.41, f * 1.98, f * 2.7], [70, 85, 95, 130, 170], [1, .7, .6, .35, .2], r)
    x[: n_of(0.004)] += 0.5 * H.hiss(r, n_of(0.004), 1500, 12000, 900)
    return norm(x)


def worn(r, x, drive=1.4, wow=0.0012, hi=12500, tail=0.1, wet=0.09, size=0.13):
    """Played through something real: a hair of drift, a warm overdrive, a dulled top, the family's room."""
    n = len(x)
    slow = band(r.uniform(-1, 1, n + 4000), None, 7)[2000: 2000 + n]
    slow = slow / (np.max(np.abs(slow)) + 1e-9)
    pos = np.arange(n) + np.cumsum(slow) * wow
    x = np.interp(pos, np.arange(n), x)
    x = np.tanh(drive * norm(x) + 0.12) - np.tanh(0.12)
    x = band(x, 60, hi)
    return K.room(x, r, size, wet, hi=7000, tail=n / SR + tail)


def wood(r, f, seconds=0.25, ring=16):
    """A xylophone bar."""
    n = n_of(seconds)
    t = times(n)
    x = sum(a * np.sin(2 * np.pi * f * k * t + r.uniform(0, 6.28)) * np.exp(-t * ring * d) for k, a, d in ((1, 1, 1), (3.0, .5, 2.6), (6.27, .25, 6)))
    return norm(x * np.minimum(1, t / 0.0006))


def pipe(r, f, seconds=0.2, loss=0.9, dull=0.5):
    """A plastic pipe slapped: a puff of noise bouncing up and down inside a tube shut at one end (hollow, breathy)."""
    n = n_of(seconds)
    p = max(8, int(SR / f / 2))
    puff = band(r.uniform(-1, 1, p), 150, 9000)
    y = np.zeros(n + p)
    prev, k = puff, 0
    while k < n:
        y[k:k + p] = prev[: len(y[k:k + p])]
        soft = (1 - dull) * prev + dull * np.concatenate([[prev[-1]], prev[:-1]])
        prev, k = -loss * soft, k + p
    return norm(y[:n])


def clank(r, f, seconds=0.35, ratio=1.41, bite=7.0, ring=9, settle=22):
    """Iron: one wave shaking another, hard at first and then calming, so it starts as a crash and ends as a tone."""
    n = n_of(seconds)
    t = times(n)
    x = np.zeros(n)
    for k, a in ((1.0, 1.0), (1.503, .6), (2.09, .4)):
        idx = bite * np.exp(-t * settle) + 0.5
        x += a * np.sin(2 * np.pi * f * k * t + idx * np.sin(2 * np.pi * f * k * ratio * t + r.uniform(0, 6))) * np.exp(-t * ring * k)
    return norm(x)


def glass(r, f, seconds=0.5, ring=7, rub=0.0):
    """Glass: thin high tones very close together that shiver against each other; `rub` seconds of finger on the rim first."""
    n = n_of(seconds)
    t = times(n)
    x = np.zeros(n)
    for k, a in ((1, 1), (2.32, .6), (4.25, .4), (6.63, .3)):
        for j in range(3):
            x += a * np.sin(2 * np.pi * f * k * (1 + 0.004 * j * r.uniform(.6, 1.4)) * t + r.uniform(0, 6)) / (1 + j)
    if rub:
        shape = np.where(t < rub, (t / rub) ** 2.2, np.exp(-(t - rub) * ring))
        return norm(x * shape * (1 + 0.35 * np.sin(2 * np.pi * 17 * t)) + 0.35 * norm(band(r.uniform(-1, 1, n), f, f * 4)) * shape)
    return norm(x * np.exp(-t * ring))


def tine(r, f, seconds=0.5, ring=6, buzz=0.5):
    """A thumb piano's tongue with a loose rattle on it: the louder it swings the more it buzzes."""
    n = n_of(seconds)
    t = times(n)
    x = np.sin(2 * np.pi * f * t * (1 + 0.004 * np.exp(-t * 30))) * np.exp(-t * ring) + 0.35 * np.sin(2 * np.pi * f * 5.43 * t) * np.exp(-t * ring * 7)
    rattle = np.maximum(0, np.abs(x) - 0.45) * r.uniform(-1, 1, n)
    x = x + 0.3 * np.tanh(4 * x) * np.exp(-t * 16) + buzz * 2.5 * band(rattle, 1800, 9000)
    return norm(x)


def skin(r, f, seconds=0.4, ring=9, bend=0.7, slap=0.5):
    """A drum: the note sags as the skin settles, with a slap of the palm."""
    n = n_of(seconds)
    t = times(n)
    ph = 2 * np.pi * np.cumsum(f * (1 + bend * np.exp(-t * 28))) / SR
    x = sum(a * np.sin(ph * k) * np.exp(-t * ring * d) for k, a, d in ((1, 1, 1), (1.59, .6, 1.8), (2.14, .45, 2.6), (2.65, .3, 3.5)))
    x = norm(np.tanh(1.6 * x))
    x[: n_of(0.05)] += slap * H.hiss(r, n_of(0.05), 500, 6000, 95)
    return norm(x)


def stone(r, count=10, seconds=0.2, lo=700, hi=3200, bunch=1.6):
    """Stone blocks knocking and crumbling: a crowd of tiny dry chips, no tone at all."""
    out = np.zeros(n_of(seconds))
    for k in range(count):
        m = n_of(r.uniform(0.008, 0.03))
        f = np.exp(r.uniform(np.log(lo), np.log(hi)))
        chip = band(r.uniform(-1, 1, m), f * 0.75, f * 1.35, 3) * env(m, 0.0004, r.uniform(120, 320))
        P.place(out, norm(chip), 0 if k < 2 else seconds * 0.8 * r.uniform(0, 1) ** bunch, 1 if k < 2 else r.uniform(.2, .8))
    return norm(out)


def spring(r, seconds=0.3, f_hi=9000, f_lo=300, up=False, ring=9):
    """A coil spring flicked: every pitch travels along it at its own speed, so a click smears into a 'pyew'."""
    n = n_of(seconds)
    m = 1 << int(np.ceil(np.log2(n * 2)))
    f = np.fft.rfftfreq(m, 1 / SR)
    u = np.clip(np.log(np.maximum(f, f_lo) / f_lo) / np.log(f_hi / f_lo), 0, 1)
    delay = seconds * 0.55 * (u if up else 1 - u) ** 1.7
    out = np.zeros(n)
    for echo, g in ((1, 1), (2.1, .35)):
        phase = -2 * np.pi * np.cumsum(delay * echo) * (f[1] - f[0])
        mag = (f > f_lo) * (f < f_hi) / np.maximum(f, 200) ** 0.35
        out += g * norm(np.fft.irfft(mag * np.exp(1j * phase), m)[:n])
    return norm(out * np.exp(-times(n) * ring))


def breath(r, f, seconds=0.25, peak=0.3, q=14):
    """Air across a bottle's neck: only wind, tuned by the bottle. No hit at all."""
    n = n_of(seconds)
    w = r.uniform(-1, 1, n)
    x = sum(a * norm(band(w, f * k * (1 - 1 / q), f * k * (1 + 1 / q), 4)) for k, a in ((1, 1), (3.02, .3), (5.1, .12)))
    return norm((x + 0.1 * band(w, 1500, 7000)) * swell(n, peak))


def drop(r, f, seconds=0.12, rise=1.2):
    """A drop of water: the note jumps up as the bubble shuts."""
    n = n_of(seconds)
    t = times(n)
    return norm(np.sin(2 * np.pi * np.cumsum(f * (1 + rise * (t / seconds) ** 1.6)) / SR) * np.minimum(1, t / 0.004) * np.exp(-t * 32))


def horn(r, f, seconds, open_=1200):
    """A rough reed in a tin horn; `f` is a number or a curve."""
    n = n_of(seconds)
    ph = np.cumsum(np.broadcast_to(f, n) * (1 + 0.5 * band(r.uniform(-1, 1, n), None, 30))) / SR
    k = np.exp(-(ph % 1) * 6) - 0.16 + 0.05 * r.uniform(-1, 1, n)
    x = band(k, 250, 4200)
    for fc, w, g in ((open_ * .5, 140, 1.4), (open_, 240, 1.3), (open_ * 1.9, 380, .8)):
        x = x + g * band(k, fc - w, fc + w)
    return norm(np.tanh(2 * norm(x)))


def zip_(r, count, start, gap, squeeze, make, g0=0.4, g1=1.0):
    parts, at = [], start
    for k in range(count):
        parts.append((make(k), at, g0 + (g1 - g0) * k / max(1, count - 1)))
        at, gap = at + gap, gap * squeeze
    return parts


def empty():                     # a choked spring in an empty box
    r = rnd(9503)
    return worn(r, mix(0.2, (cube(r, 520), 0, 1), (spring(r, .15, 7000, 1100, False, 24), .004, .55), (stone(r, 2, .02, 3000, 7000), .05, .3)), tail=.05)


def heal_start():                # breath and water: the only soft one
    r = rnd(9505)
    return worn(r, mix(0.5, (breath(r, 2 * D4, .3, .55, 7), 0, .8), (cloth(r, .15, 500, 4000), 0, .18), (drop(r, 2 * G4), .17, .75), (drop(r, 2 * D4 * 2), .28, .9)), 1.1, hi=9000, wet=.16)


def impact_metal():              # a hard ping that skids away
    r = rnd(9506)
    return worn(r, mix(0.5, (clank(r, 2350, .3, 1.73, 3.5, 13, 60), 0, 1), (H.hiss(r, n_of(.03), 2500, 15000, 190), 0, .5), (spring(r, .42, 8500, 1500, False, 6), .03, .5)), 1.3, hi=15000)


def equip():                     # a strap zipped through a buckle, and the clip shuts
    r = rnd(9511)
    teeth = zip_(r, 7, 0, .021, .84, lambda k: stone(r, 2, .015, 1500 + 350 * k, 2600 + 500 * k), .2, .6)
    return worn(r, mix(0.26, *teeth, (cloth(r, .12, 400, 3500), 0, .25), (pipe(r, 2 * E4, .09, .72, .4), .125, 1), (cube(r, 760), .125, .7)), tail=.05)


def buy():                       # three loose brass tongues, thrown down unevenly
    r = rnd(9512)
    return worn(r, mix(0.5, (tine(r, 2 * A4, .2, 15, 1), 0, .8), (tine(r, 4 * D4, .2, 14, .9), .052, .65), (tine(r, 4 * G4, .32, 11, .8), .165, 1), (cube(r, 620), 0, .6), (cube(r, 820), .165, .4)), 1.5)


def sell():                      # notes riffled, then one glass ding (the owner's Ringy pick: smooth fade)
    r = rnd(9513)
    flick = zip_(r, 6, 0, .026, .92, lambda k: H.hiss(r, n_of(.02), 1800, 9000, 190), .15, .4)
    return worn(r, mix(0.5, *flick, (glass(r, 4 * A4, .36, 11), .14, 1), (cube(r, 1000), .14, .35)), 1.0, hi=15000)


def died():                      # a music box losing its power: speed and pitch run down to nothing
    r = rnd(9524)
    tune = mix(1.6, *[(tine(r, f, .8, 4, .25), at, .8) for f, at in ((2 * G4, 0), (2 * E4, .15), (2 * D4, .3), (2 * C4, .45), (A4, .6), (G4, .75), (2 * C4, .9), (E4, .905))])
    n = n_of(2.1)
    speed = np.interp(times(n), [0, .25, 1.7, 2.1], [1.0, .95, .12, .03])
    slow = np.interp(np.cumsum(speed), np.arange(len(tune)), tune, right=0) * np.interp(times(n), [0, 1.6, 2.1], [1, .8, 0])
    return worn(r, mix(2.2, (skin(r, C3, .7, 5, 1.0, .5), 0, 1), (stone(r, 14, .4, 400, 2200, 2), .02, .3), (slow, .04, .9)), 1.8, hi=6500, wet=.24, size=.4, tail=.4)


def box_step():                  # one tongue of a music box, and the ratchet that winds it
    r = rnd(9530)
    return worn(r, mix(0.6, (stone(r, 2, .015, 2500, 5000), 0, .3), (stone(r, 2, .015, 2500, 5000), .03, .3), (tine(r, 2 * C4, .55, 7, .3), .05, 1), (glass(r, 4 * G4, .3, 12), .05, .16)), 1.2)


def win_2():                     # a thumb down the whole music box, a spring up, glass rain
    r = rnd(9532)
    strum = [(tine(r, f, .9, 4.5, .45), .1 + .045 * i, .7) for i, f in enumerate((2 * C4, 2 * E4, 2 * G4, 4 * C4, 4 * E4))]
    rain = [(glass(r, float(r.choice([4 * C4, 4 * E4, 4 * G4, 4 * A4])) * 2, .2, 20), .45 + .08 * k + r.uniform(0, .04), .2 * .9 ** k) for k in range(8)]
    return worn(r, mix(1.45, (spring(r, .3, 7000, 250, True, 5), 0, .4), (cube(r, 600), .1, .6), *strum, *rain), 1.4, wet=.14, size=.25, tail=.25)


def loot_valuable():             # a finger round a glass rim, then it sings
    r = rnd(9540)
    return worn(r, mix(0.75, (glass(r, 4 * G4 * 1.5, .7, 9, .17), 0, 1), (tine(r, 8 * D4, .25, 16, .5), .17, .35)), 1.0, hi=15500, wet=.14)


def gear_break():                # the plate goes: stone, then the pieces drop down the scale
    r = rnd(9603)
    bits = [(pipe(r, f, .1, .78, .4), at, g) for f, at, g in ((4 * G4, .13, .7), (4 * E4, .2, .6), (4 * C4, .3, .6), (2 * G4, .42, .5), (2 * E4, .5, .3))]
    return worn(r, mix(0.8, (stone(r, 26, .5, 500, 6000, 2.8), 0, 1), (skin(r, G3, .15, 24, 1), 0, .2), (H.hiss(r, n_of(.07), 1200, 14000, 70), 0, .7), *bits), 2.0)


def grenade_bounce():            # a lump of iron: three hops
    r = rnd(9604)
    hop = lambda k: mix(.2, (clank(r, 1.5 * E4 * (1 + .04 * k), .2, 1.41, 5, 21, 45), 0, 1), (cube(r, 470), 0, .9), (stone(r, 3, .05, 500, 2000), 0, .4))
    return worn(r, mix(0.5, (hop(0), 0, 1), (hop(1), .15, .45), (hop(2), .24, .2), (stone(r, 9, .2, 500, 1800, 1), .26, .1)), 1.8, hi=8000)


def repair():                    # ratchet, then two tuned hammer blows
    r = rnd(9605)
    rat = zip_(r, 7, .02, .046, .97, lambda k: mix(.03, (stone(r, 2, .02, 1800, 3600), 0, 1), (cube(r, 1250 + 60 * (k % 2), .03), 0, .6)), .35, .5)
    return worn(r, mix(0.95, *rat, *[p for at, f, g in ((.42, 2 * G4, .8), (.59, 2 * A4, 1)) for p in
                                    ((clank(r, f, .34, 1.41, 4, 10, 35) * steps(n_of(.34), .34, 6, .6), at, g), (cube(r, 600), at, .8 * g), (skin(r, G3, .12, 24), at, .4 * g))]), 1.6)


def key_break():                 # thin brass: snap, and the bit tinkles off
    r = rnd(9608)
    bits = zip_(r, 5, .09, .085, .7, lambda k: glass(r, 4 * D4 * 2 * r.uniform(.98, 1.02), .12, 30), .6, .12)
    return worn(r, mix(0.45, (clank(r, 4 * D4, .09, 1.93, 9, 45, 80), 0, 1), (H.hiss(r, n_of(.02), 2500, 15000, 260), 0, .7), *bits), 1.3, hi=15000)


def unlock():                    # the key's teeth going up, and the bolt
    r = rnd(9610)
    teeth = [(tine(r, f, .06, 45, .9), .045 * k, .45) for k, f in enumerate((4 * C4, 4 * D4, 4 * E4))]
    return worn(r, mix(0.62, *teeth, (spring(r, .12, 6000, 700, True, 8), .16, .3), (clank(r, 1.5 * G4, .3, 1.41, 5, 13, 40), .3, 1), (cube(r, 480, .07), .3, 1), (skin(r, G3, .1, 28), .3, .25)), 1.5)


def alarm():                     # the klaxon, winding up and down in steps
    r = rnd(9611)
    n = n_of(1.6)
    k = np.array([.35, .5, .67, .84, 1, 1, 1, 1, 1, 1, 1, .84, .67, .5, .4, .35])
    f = np.repeat(k, n // 16 + 1)[:n] * G4
    f = np.convolve(np.pad(f, 300, 'edge'), np.ones(600) / 600, 'same')[300:-300]
    vol = np.interp(times(n), [0, .05, 1.15, 1.6], [0, 1, 1, .0])
    return worn(r, horn(r, f, 1.6, 1150)[:n] * vol, 1.6, wet=.28, size=.6, hi=6000, tail=.35)


def power_on():                  # a big switch, then the hum climbs the scale a block at a time
    r = rnd(9612)
    n = n_of(1.8)
    notes = np.array([C3 / 2, C3 / 2, G3 / 2, A3 / 2, C3, C3, C3, C3, C3])
    f = np.repeat(notes, n // 9 + 1)[:n]
    f = np.convolve(np.pad(f, 700, 'edge'), np.ones(1400) / 1400, 'same')[700:-700]
    ph = np.cumsum(f) / SR
    hum = band(np.tanh(3 * np.sin(2 * np.pi * ph) + 1.2 * np.sin(4 * np.pi * ph + 1) + .5 * np.sin(14 * np.pi * ph)), 70, 2600)
    hum = norm(hum) * np.interp(times(n), [0, .15, .3, 1.3, 1.8], [0, .3, .8, .9, 0])
    relays = [(mix(.06, (cube(r, 900, .05), 0, 1), (stone(r, 2, .02, 2000, 4500), 0, .6)), at, .5) for at in (.2, .4, .6, .8)]
    return worn(r, mix(1.95, (clank(r, G3, .5, 1.41, 7, 9), 0, .9), (cube(r, 380, .08), 0, 1), (H.hiss(r, n_of(.08), 1500, 14000, 55), .02, .4), (hum, .1, .5), *relays,
                       (glass(r, 4 * G4, .5, 7), .8, .1)), 1.4, wet=.16, size=.3, tail=.15)


def pet_beep():                  # two barks from a tin throat, the second a note up
    r = rnd(9613)
    bark = lambda f, s: norm(horn(r, f * np.interp(np.linspace(0, 1, n_of(s)), [0, .3, 1], [.7, 1, .72]), s, 1000) * swell(n_of(s), .25))
    return worn(r, mix(0.62, (cube(r, 700), 0, .5), (bark(E4, .15), 0, .9), (cube(r, 850), .2, .5), (bark(G4, .2), .2, 1), (pipe(r, 4 * C4, .06, .7, .3), .44, .4), (pipe(r, 4 * G4 * .5 * 1.5, .06, .7, .3), .5, .3)), 1.3)
