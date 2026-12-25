"""Bloxov's sounds cut from real recordings (owner, 2026-12-25: "realistic sounds like it's made for a game"). The recordings
are in art_source/sounds/recordings (CC0, listed in its README). Used by tools/make_bloxov_sounds.py.
"""
import wave

import numpy as np

import bloxov_sound_kit as kit
import make_hifi_sounds as H

P = kit.P
SR = H.SR
TAPES = H.OUT.parent / "art_source" / "sounds" / "recordings"
_tapes = {}


def tape(name):
    if name not in _tapes:
        with wave.open(str(TAPES / (name + ".wav"))) as w:
            _tapes[name] = np.frombuffer(w.readframes(w.getnframes()), "<i2") / 32768.0
    return _tapes[name]


def cut(name, at, seconds, pitch=1.0, lo=None, hi=None, snap=True):
    """`seconds` of a recording from `at`, played at `pitch` speed. `snap` starts it 1 ms before its first sharp edge."""
    x = tape(name)
    i = P.n_of(at)
    if snap:
        near = np.abs(x[i: i + P.n_of(0.05)])
        i += max(0, int(np.argmax(near > 0.3 * near.max())) - 48)
    want = P.n_of(seconds)
    need = int(want * pitch) + 4
    piece = x[i: i + need]
    piece = np.concatenate([piece, np.zeros(need - len(piece))])
    if pitch > 1:
        piece = P.band(piece, None, 21000 / pitch, 4)       # (nothing folds back when it is sped up)
    y = np.interp(np.arange(want) * pitch, np.arange(need), piece)
    if lo or hi:
        y = P.band(y, lo, hi, 3)
    f = P.n_of(min(0.04, seconds * 0.4))
    y[-f:] *= np.cos(np.linspace(0, np.pi / 2, f))
    y[:40] *= np.linspace(0, 1, 40)
    return P.norm(y)


def glue(x, drive, air=0.08):
    """Pressed together a little, with some sparkle back on top."""
    x = P.norm(x)
    y = np.tanh(drive * x) / np.tanh(drive)
    return P.norm(y + air * P.band(np.tanh(4 * P.band(x, 3500)), 5000, 17000))


def alert():
    """A teammate is down: a walkie-talkie's call tone, twice, the second higher, then the key let go."""
    r = np.random.default_rng(9907)
    return glue(kit.mix(.75, (cut("walkie-conv", .235, .03), 0, .5), (cut("walkie-start", .70, .16, 1.32), .03, .7),
                        (cut("walkie-start", .70, .26, 1.76), .22, .8), (kit.squelch(r, .08), .52, .35),
                        (cut("clicks-pen", 1.655, .04), .61, .5)), 1.3)


def locked():
    """A locked door: a heavy latch that will not give, three times."""
    parts = []
    for flipper, switch, at, loud in ((.355, 1.855, 0, .8), (2.155, 5.705, .1, 1), (3.205, 1.855, .25, .75)):
        parts += [(cut("flipper", flipper, .09, 1.25), at, loud), (cut("electric-switch", switch, .04, .9), at, .5 * loud)]
    x = glue(kit.mix(.4, *parts), 1.6)
    return kit.room(x, np.random.default_rng(4), .12, .1, hi=9000, tail=len(x) / SR + .1)


def pet_hum():
    """The robot dog is happy: a real dog panting, through a small motor. 2 s, its end running into its start."""
    n, lap = P.n_of(2.0), P.n_of(.25)
    fade = np.linspace(0, 1, lap)
    pant = cut("dogs-breathing", 4.3, 2.25, 1.2, 250, 9000, False)[:n]
    after = cut("dogs-breathing", 4.3, 2.6, 1.2, 250, 9000, False)[n:]
    pant[:lap] = pant[:lap] * np.sqrt(fade) + after[:lap] * np.sqrt(1 - fade)
    pant = P.norm(pant)
    t = P.times(n)
    hum = np.sin(2 * np.pi * 90 * t) + .5 * np.sin(2 * np.pi * 180 * t + 1)
    return P.norm(pant * (1 + .5 * np.sin(2 * np.pi * 90 * t))) + .24 * hum * np.abs(pant).clip(0, .5)


# Hits, kills and the countdown keep the notes they always had (owner: "I like today's noises and the pitch"): hit 1600 Hz,
# headshot 2200, kill 880 then 1320, countdown 660 then 990. Only what they are made of is Bloxov's own.

def main_note(x, lo, hi):
    """The strongest frequency in `x` between `lo` and `hi`."""
    size = 1 << 17
    spec = np.abs(np.fft.rfft(x * np.hanning(len(x)), size))
    f = np.fft.rfftfreq(size, 1 / SR)
    spec[(f < lo) | (f > hi)] = 0
    return f[spec.argmax()]


def scoop(hz, seconds, fall, up=.35, quick=130, second=.18):
    """A round note that scoops up into its pitch, like a block popping loose."""
    t = P.times(P.n_of(seconds))
    phase = 2 * np.pi * np.cumsum(hz * (1 - up * np.exp(-t * quick))) / SR
    return P.norm((np.sin(phase) + second * np.sin(2 * phase + .4) * np.exp(-t * fall)) * np.exp(-t * fall) * np.minimum(1, t / .0015))


def plucked(hz, seconds, fall):
    """A thumb piano note retuned to `hz`."""
    pitch = hz / main_note(tape("mbira-3")[P.n_of(.119): P.n_of(.239)], 300, 9000)
    x = cut("mbira-3", .115, seconds, pitch)
    pitch *= hz / main_note(x * np.exp(-P.times(len(x)) * fall), hz * .8, hz * 1.25)
    x = P.band(cut("mbira-3", .115, seconds, pitch), hz * .45, min(9000, hz * 5), 3)
    return P.norm(x * np.exp(-P.times(len(x)) * fall))


def blip(hz, seconds):
    """A walkie-talkie's call tone at `hz`, cut to a short blip."""
    x = cut("walkie-start", .74, seconds, hz / main_note(tape("walkie-start")[P.n_of(.75): P.n_of(.95)], 500, 1000), snap=False)
    x = P.band(x, hz * .6, min(6500, hz * 4.2), 3)
    t = P.times(len(x))
    x = x * np.minimum(1, t / .003) * np.exp(-t * 1.75 / seconds)
    x[-P.n_of(.012):] *= np.linspace(1, 0, P.n_of(.012))
    return P.norm(x)


def soft(x, drive=1.25):
    return P.norm(np.tanh(drive * P.norm(x)))


def near(x):
    """A touch of the small room every Bloxov sound sits in."""
    return kit.room(x, np.random.default_rng(6), .1, .03, hi=8000, tail=len(x) / SR + .06)


def key():
    return cut("walkie-conv", .235, .03, 1, 300, 6000)


def hit():
    """You hit someone: a small block popping loose."""
    return soft(kit.mix(.11, (cut("tongue", 1.555, .025, 1.25, 500, 8000), 0, .45), (scoop(1600, .1, 46), 0, .8),
                        (plucked(1600, .1, 36.8), .003, .5), (scoop(400, .05, 70, .3, 90, 0), 0, .35)))


def headshot():
    """A headshot: a double blip on the field radio."""
    return near(soft(kit.mix(.26, (key(), 0, .4), (blip(2200, .045), .002, .9), (blip(2200, .11), .07, 1),
                             (blip(3300, .09), .075, .22), (scoop(275, .07, 45, .3, 80, 0), 0, .4))))


def kill():
    """A kill: the radio calls it in, two notes going up, and the button lets go."""
    return near(soft(kit.mix(.42, (key(), 0, .4), (blip(880, .07), .002, .9), (blip(1320, .2), .09, 1), (blip(2640, .12), .092, .15),
                             (scoop(165, .12, 26, .4, 60, .2), .09, .5), (kit.squelch(np.random.default_rng(61), .07), .285, .22))))


def beep():
    """The extract countdown: a radio pip a second."""
    return soft(kit.mix(.12, (key(), 0, .3), (blip(660, .075), .002, 1)))


def beep_last():
    """The last three seconds: higher, and doubled."""
    return soft(kit.mix(.24, (key(), 0, .3), (blip(990, .06), .002, 1), (blip(990, .09), .1, 1)))
