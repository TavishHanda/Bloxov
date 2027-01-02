"""The everyday voice (scavs, raiders, AI PMCs, Volt: audio/voice/) and Bon's (audio/voice/bon/): Bloxov's own, picked by the owner by ear
(2027-01-01). Still cartoony gibberish, never real words, with the same callouts, tunes and loudness as the barks before them
(art_source/sounds/voice, from gen_voice_placeholders.py):
  everyday  round and hollow, like a block talking: most of the buzz taken out, a small box round it
  bon       a big chest inside a helmet, a touch hoarse
Raiders still play the everyday voice lower (voice_pitch). Built on the throat and mouth in make_boss_voices.py.

Needs numpy and scipy. Run from the repo root:  python3 tools/make_voices.py
"""
import wave
import zlib
from concurrent.futures import ProcessPoolExecutor

import numpy as np

import make_boss_voices as V

OUT = V.REPO / "audio" / "voice"
BEFORE = V.REPO / "art_source" / "sounds" / "voice"
SR = V.SR
V.SAYS.update({
    "scav": (["ha", "bo", "wa", "ga", "mo"], ["da", "go", "ba", "di", "mo"], ["ah", "ou", "ai", "oi"]),
    "bon": (["bo", "go", "do", "ho"], ["bo", "du", "ga", "mo"], ["oh", "ou", "ah", "oa"]),
})


def scav(kind, rng):
    x, _ = V.say("scav", kind, rng, 185 * rng.uniform(.95, 1.05), V.KINDS[kind], 1.08, .95 * .9, 0, .006, .03, .1, 0., kind == "taunt", .68)
    y = V.low(x, 1900, 3) + .8 * V.band(x, 420, 640)
    d = int(.0024 * SR)      # (an echo off the inside of the box)
    y[d:] += .3 * y[:-d]
    return np.tanh(y * 1.3)


def bon(kind, rng):
    x, _ = V.say("bon", kind, rng, 104 * rng.uniform(.95, 1.05), V.KINDS[kind], .82, 1.2, .3, .03, .13, .08, 0., kind == "taunt", .6)
    x = np.tanh(x * 1.9)
    return V.room(V.low(x, 2400) + .45 * V.band(x, 150, 420) + .5 * V.band(x, 380, 560), rng, .18, .25, 2500)


def before(folder, kind):
    """How loud the three old takes of this callout are."""
    got = []
    for end in ("", "_2", "_3"):
        with wave.open(str(BEFORE / folder / f"{kind}{end}.wav"), "rb") as w:
            got.append(V.loudness(np.frombuffer(w.readframes(w.getnframes()), "<i2") / 32768, w.getframerate()))
    return np.mean(got)


def make(job):
    who, folder, kind, take = job
    rng = np.random.default_rng(zlib.crc32(f"{who} {kind} {take} {'A' if who == 'bon' else 'C'}".encode()))
    x = V.high({"scav": scav, "bon": bon}[who](kind, rng), 70)
    keep = np.nonzero(np.abs(x) > .004 * np.abs(x).max())[0]
    x = x[keep[0]: keep[-1] + 1]
    x[-64:] *= np.linspace(1, 0, 64)
    want = before(folder, kind)
    for _ in range(6):       # (the limiter takes a little off, so go again)
        x = V.soft_limit(x * want / V.loudness(x))
    with wave.open(str(OUT / folder / f"{kind}{'' if take == 1 else f'_{take}'}.wav"), "wb") as w:
        w.setnchannels(1)
        w.setsampwidth(2)
        w.setframerate(SR)
        w.writeframes((np.clip(x, -1, 1) * 32767).astype("<i2").tobytes())


if __name__ == "__main__":
    with ProcessPoolExecutor() as pool:
        list(pool.map(make, [(who, folder, kind, take) for who, folder in (("scav", ""), ("bon", "bon")) for kind in V.KINDS for take in (1, 2, 3)]))
