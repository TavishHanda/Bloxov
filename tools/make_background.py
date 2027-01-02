"""The background and the hideout (0.43): rain, water, birds, crows, far shelling, flags, bodies falling, the bunker's air, generator, drips and
pipes, a shell landing overhead, switches, the clock, the punching bag, darts, the bench, snoring, and painkillers. Bloxov's own, picked by the
owner by ear (2027-01-01). Nearly all keep the sound before them (art_source/sounds/) with a real recording in it; drips and pipes are deeper,
flags slow and soft.

As loud as before: loops by their A-weighted average, the rest by their loudest 60 ms. Loops are 24 kHz and run their end into their start.
Recordings: art_source/sounds/recordings (CC0). Same files every run.

Run from the repo root:  python3 tools/make_background.py
"""
import wave

import numpy as np

import bloxov_sound_kit as kit
import bloxov_sound_recordings as rec
import make_gun_handling as G
import make_hifi_sounds as H
import make_movement as V
from make_small_sounds import tick

P = kit.P
band, norm, env, n_of, times, mix, SR = P.band, P.norm, P.env, P.n_of, P.times, kit.mix, H.SR
hit, cloth, body = V.hit, V.cloth, G.body
STONES = 4


def tape24(name):
    """A 24 kHz recording, at 48 kHz."""
    with wave.open(str(rec.TAPES / (name + ".wav"))) as w:
        assert w.getframerate() == SR // 2
        x = np.frombuffer(w.readframes(w.getnframes()), "<i2") / 32768
    return np.fft.irfft(np.concatenate([np.fft.rfft(x), np.zeros(len(x) // 2)]), 2 * len(x)) * 2


def a_rms(x):
    """How loud a loop is to the ear, on average."""
    f2 = np.fft.rfftfreq(len(x), 1 / SR) ** 2
    a = (12194 ** 2 * f2 * f2) / ((f2 + 20.6 ** 2) * np.sqrt((f2 + 107.7 ** 2) * (f2 + 737.9 ** 2)) * (f2 + 12194 ** 2) + 1e-20) * 1.2589
    return np.sqrt(np.mean(np.fft.irfft(np.fft.rfft(x) * a, len(x)) ** 2))


def seamless(x, fade=.8):
    """The end crossfaded (equal power) into the start."""
    f = n_of(fade)
    y = x[:len(x) - f].copy()
    t = np.linspace(0, np.pi / 2, f)
    y[:f] = y[:f] * np.sin(t) + x[len(x) - f:] * np.cos(t)
    return y


def over(name, old, tape, real, secs, pitch, lo, hi):
    """Today's loop with a real recording over it."""
    n = n_of(secs + .8)
    rec._tapes[tape] = tape24(tape)
    parts = ((np.resize(G.before(name), n), old), (norm(rec.cut(tape, 0, secs + .8, pitch, lo, hi, False)), real))
    return seamless(sum(x / a_rms(x) * g for x, g in parts))


def flag():
    """A big one, slow and soft."""
    r = np.random.default_rng(8001)
    out, at = np.zeros(n_of(6.8)), .05
    while at < 6.3:
        P.place(out, cloth(r.uniform(.6, 6.5), .3, .3, 1400), at, r.uniform(.4, 1))
        at += r.uniform(.2, .45)
    return seamless(out, .3)


LOOPS = {
    "ambience/rain": lambda: over("ambience/rain", .5, "rain-terrace", .8, 10, 1., 200, 7000),
    "ambience/creek": lambda: over("ambience/creek", .4, "stream", .8, 10, 1., 250, 6000),
    "ambience/waterfall": lambda: over("ambience/waterfall", .5, "cascade", .8, 8, 1., 120, 6000),
    "ambience/woods": lambda: over("ambience/woods", .25, "forest", .9, 16, .9, 700, 7000),
    "ambience/bunker_air": lambda: over("ambience/bunker_air", .7, "exhaust-fan", .6, 12, .6, 60, 900),
    "world/generator": lambda: over("world/generator", .7, "generator-1kw", .6, 6, .8, 80, 1800),
    "world/flag": flag,
}


def rumble(v):
    """Shelling, far off: stone in it."""
    stone = band(hit("tombstone-drag", 0, 1.2, 2.5, .5, 60, 900), None, 700, 2)
    return mix(3.2, (body(f"ambience/rumble{v + 1}", 900)[:n_of(3.2)], 0, .9), (stone, .02, .3))


def crow(v):
    """One caw, or two: a throat buzzing, falling, through a beak's own ring."""
    r = np.random.default_rng(8210 + v)

    def caw(f, secs=.24):
        t = times(n_of(secs))
        u = t / secs
        ph = np.cumsum(f * (1.06 - .28 * u ** 1.4) * (1 + .012 * band(r.uniform(-1, 1, len(t)), None, 60) * 4)) / SR
        x = (ph % 1) ** 2 - .33
        x = band(x, 500, 3500) + .5 * band(x, f * 1.9, f * 3.1)
        return norm(x * np.minimum(1, u / .1) * (1 - u) ** .6)
    return mix((1 + v) * .38, *[(caw(560 * (1 + .04 * i)), i * .35, 1 - .1 * i) for i in range(1 + v)], (body(f"world/crow{v + 1}", 3000), 0, .25))


def body_fall():
    return mix(.9, (body("world/body_fall", 600), 0, .9), (cloth(1.5, .24), 0, .35), (V.bag(0, 18), .19, .55), (V.boots(1, 34, .8), .33, .3))


def drip(v):
    """A drop into a deep, hollow place."""
    return hit("drops-pan", v, .35, 14, .6 * (1, .8)[v], 200, 4000)


def pipe_knock():
    r = np.random.default_rng(8260)
    seat = lambda q: hit("barn-bolt", 1, .12, 26, q)
    return mix(.8, (V.ring(r, seat(.7), 120, 6), 0, .9), (V.thump(95, 20), 0, .5), (V.ring(r, seat(.65), 112, 6), .28, .5))


def shell_far():
    """A shell landing overhead. (100 to 400 Hz stays in it, or phones play nothing.)"""
    return mix(3.1, (body("world/shell_far", 700), 0, 1), (band(V.along("tombstone", 0, 1.3, .6, 100, 900, .2), None, 800, 2), .1, .3))


def grit():
    """Dust and bits coming down after it."""
    r = np.random.default_rng(8200)
    parts = []
    for i in range(34):
        at = min(1.5, r.gamma(1.3, .33))
        parts.append((hit("stone-falling", i % STONES, .06, 70, 1.3 * r.uniform(.8, 1.4), 400, 5000), at, r.uniform(.15, .8) * np.exp(-at)))
    return mix(1.8, *parts, (body("world/grit", 5000), 0, .25))


def switch():
    return mix(.12, (body("world/switch", 4000), 0, .5), (hit("desk-switch", 0, .05, 60, .7, 200, 7000), 0, .8))


def radio_on():
    """The knob, then a breath of static."""
    r = np.random.default_rng(8240)
    knob = mix(.2, (body("world/radio_on", 4000), 0, .5), (hit("desk-switch", 1, .05, 60, .7, 200, 6000), 0, .8))
    static = norm(r.uniform(-1, 1, n_of(.3)) * np.exp(-times(n_of(.3)) * 9))
    return mix(.42, (knob, 0, .9), (band(static, None, 3000, 2), .03, .25))


def clock_tick(v):
    return mix(.12, (body(f"world/clock_tick{v + 1}", 5000), 0, .4), (hit("clock", v, .07, 55, .75 * (1, .84)[v], 250, 6000), 0, .8))


def bag_hit():
    return mix(.34, (body("world/bag_hit", 500), 0, .9), (hit("hand-slap", 1, .07, 50, .45, 120, 2500), 0, .5), (tick(.8), .05, .12))


def dart():
    return mix(.18, (body("world/dart", 1500), 0, .7), (hit("arrow-target", 0, .12, 40, 1.3, 150, 5000), 0, .7))


def wrench():
    """A few clicks, then it goes down on the bench."""
    r = np.random.default_rng(8220)
    return mix(.75, *[(tick(1.1), .09 * i, .35) for i in range(4)], (body("world/wrench", 3000), 0, .35), (V.clack(1.), .42, .9),
               (V.ring(r, tick(1.), 420, 16), .42, .3))


def snore():
    return mix(1.3, (V.along("snoring", 0, 1.25, .9, 80, 1800, .5), 0, 1), (body("world/snore", 1500), 0, .3))


def pills():
    """Shaken twice, the cap at .58 s, two tipped out."""
    r = np.random.default_rng(8210)
    pill = lambda: hit("door-lock", 1, .035, 100, r.uniform(1.3, 1.7), 300, 6000)
    shakes = [(pill(), at + r.uniform(0, .015), r.uniform(.35, .7)) for at in (.04, .1, .16, .32, .38, .44)]
    cap = mix(.1, (G.piece("door-lock", 0, .06, 50, 1.3), 0, .8), (V.thump(260, 70), 0, .4))
    return mix(1., *shakes, (cap, .58, .9), (pill(), .74, .5), (pill(), .83, .4))


# file: (how it is made, the sounds before it, whose loudness it gets)
MADE = {f"world/{n.__name__}": (n, [f"world/{n.__name__}"]) for n in (body_fall, pipe_knock, shell_far, grit, switch, radio_on, bag_hit, dart, wrench, snore)}
MADE["items/pills"] = (pills, ["items/pills"])
for _name, _make, _count in (("ambience/rumble", rumble, 3), ("world/crow", crow, 2), ("world/drip", drip, 2), ("world/clock_tick", clock_tick, 2)):
    for _v in range(_count):
        MADE[f"{_name}{_v + 1}"] = (lambda m=_make, v=_v: m(v), [f"{_name}{i + 1}" for i in range(_count)])


def save_loop(name, x):
    """As loud as the loop before it; single big drops are held down until it is."""
    want = a_rms(G.before(name))
    x = x * want / a_rms(x)
    for _ in range(60):
        top = np.abs(x).max() * .9
        if top <= .95 * .9:
            break
        x = top * np.tanh(x / top)
        x = x * want / a_rms(x)
    n = len(x) // 4 * 4
    y = np.fft.irfft(np.fft.rfft(x[:n])[:n // 4 + 1], n // 2) / 2
    with wave.open(str(H.OUT / (name + ".wav")), "wb") as w:
        w.setnchannels(1), w.setsampwidth(2), w.setframerate(SR // 2)
        w.writeframes((np.clip(y, -1, 1) * 32767).astype("<i2").tobytes())


if __name__ == "__main__":
    for name, (make, was) in MADE.items():
        want = float(np.mean([H.loudness(G.before(n)) for n in was]))
        H.save(name + ".wav", H.match(rec.soft(make(), 1.2), want))
    for name, make in LOOPS.items():
        save_loop(name, make())
    print("built", len(MADE) + len(LOOPS), "sounds")
