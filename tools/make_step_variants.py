"""Makes muffled footsteps (0.36.24) from the footsteps already in audio/: one for a wall, shut door or pane in the
way, one for a floor or ceiling. Baked into WAVs because the web build plays sounds as samples and skips the runtime
low-pass that desktop used, so on web a step behind a wall was only 5 dB quieter and not muffled at all.

Most step energy sits at 100-400 Hz, so the old 900 Hz runtime cutoff barely touched it either: the muffle here cuts
lower (two passes, about -12 dB an octave) and smears the hit a little, but keeps the 150-400 Hz body so a step is
still heard on laptop and phone speakers (see the 0.34.5 low-bass gotcha: nothing below 100 Hz carries).

Each ground's muffled steps are as loud as they were before the steps were remade (0.43): the same recipe run on the old steps
(art_source/sounds/) sets the level, so a step behind a wall is heard exactly as well as before.

Run from the repo root:  python tools/make_step_variants.py   (after tools/make_steps.py)
Check the levels:          python tools/make_step_variants.py --check
Only audio/steps/muffled/ is written; the base files are never touched.
"""
import math
import sys
import wave
import array
from pathlib import Path

sys.path.insert(0, str(Path(__file__).resolve().parent))
import numpy as np  # noqa: E402

import make_hifi_sounds as H  # noqa: E402
import make_sound_variants as V  # noqa: E402
from make_sound_variants import OUT, soft_clip, lowpass, highpass, match_rms, mix, rms  # noqa: E402

MUFFLED = OUT / "steps" / "muffled"
# Every step and rustle the game plays (Surfaces.STEPS, Surfaces.RUSTLES), by their path under audio/.
# ground: (takes before the remake, takes now)
GROUNDS = {"step": (3, 4), "steps/wood": (3, 4), "steps/metal": (3, 4), "steps/concrete": (3, 4), "steps/water": (3, 4),
           "steps/rustle": (2, 3)}
VARIANTS = ("wall", "floor")
# Level against the base (RMS, dB). The runtime -5 dB (Hearing.MUFFLED_DB) still goes on top.
EXTRA_DB = {"wall": 0.0, "floor": -1.0}


def write(name, samples, peak=0.95):
    top = max(1e-9, max(abs(s) for s in samples))
    gain = peak / top if top > peak else 1.0
    data = array.array("h", (int(max(-1.0, min(1.0, s * gain)) * 32767) for s in samples))
    MUFFLED.mkdir(parents=True, exist_ok=True)
    with wave.open(str(MUFFLED / name), "wb") as w:
        w.setnchannels(1)
        w.setsampwidth(2)
        w.setframerate(V.RATE)
        w.writeframes(data.tobytes())


def wall_of(base):
    """Through a wall: the click and scuff gone (two-pole 500 Hz), the thump kept, a short smear as the wall rings."""
    body = highpass(lowpass(lowpass(base, 500), 500), 90)
    return mix(body + [0.0] * int(0.06 * V.RATE), [s * 0.25 for s in lowpass(body, 300)], at=0.018)


def floor_of(base):
    """Through a floor or ceiling: darker still (two-pole 320 Hz), a thud, but nothing under 110 Hz."""
    body = highpass(lowpass(lowpass(base, 320), 320), 110)
    return mix(body + [0.0] * int(0.08 * V.RATE), [s * 0.3 for s in lowpass(body, 220)], at=0.025)


def out_name(base, kind):
    return f"{base.split('/')[-1]}_{kind}.wav"


def read(path):
    """A file's samples; the filters then work at its own rate."""
    with wave.open(str(path), "rb") as w:
        V.RATE = w.getframerate()
        return [v / 32768.0 for v in array.array("h", w.readframes(w.getnframes()))]


def muffle(base, rustle, splash=False):
    """{kind: the sound through it}. `splash`: the water recorded for 0.43, nearly all of it above 1.5 kHz. Cut like a boot only its
    low thump is left, and a step through a wall would be 5 dB harder to hear than before; so it is cut higher, and the thump goes."""
    if splash:
        base = highpass(highpass(base, 350), 350)
        made = {"wall": lowpass(lowpass(base, 1500), 1500), "floor": lowpass(lowpass(base, 1000), 1000)}
        return {kind: match_rms(made[kind], (rms(base), len(base) / V.RATE), EXTRA_DB[kind]) for kind in VARIANTS}
    if rustle:
        # A bush is all highs (most of it above 2.5 kHz): cut it like the steps and nothing is left, so it only dulls.
        made = {"wall": lowpass(lowpass(base, 1400), 1400), "floor": lowpass(lowpass(base, 900), 900)}
        extra = {"wall": -4.0, "floor": -6.0}
    else:
        made = {"wall": wall_of(base), "floor": floor_of(base)}
        extra = EXTRA_DB
    return {kind: match_rms(soft_clip(made[kind]), (rms(base), len(base) / V.RATE), extra[kind]) for kind in VARIANTS}


def loudness(samples):
    """How loud it sounds (A-weighted, loudest 60 ms), at any rate."""
    return H.loudness(np.interp(np.arange(0, len(samples) - 1, V.RATE / H.SR), np.arange(len(samples)), samples))


def build(ground, check=False):
    takes_before, takes = GROUNDS[ground]
    rustle = "rustle" in ground
    was = {kind: [] for kind in VARIANTS}
    for i in range(takes_before):
        for kind, x in muffle(read(H.BEFORE / f"{ground}{i + 1}.wav"), rustle).items():
            was[kind].append(loudness(x))
    for i in range(takes):
        made = None if check else muffle(read(OUT / f"{ground}{i + 1}.wav"), rustle, "water" in ground)
        for kind in VARIANTS:
            want = sum(was[kind]) / len(was[kind])
            name = out_name(f"{ground}{i + 1}", kind)
            if check:
                x = read(MUFFLED / name)
                print(f"{name:22} {len(x) / V.RATE:5.2f}s  {20 * math.log10(loudness(x) / want):+5.2f} dB against before, peak {max(map(abs, x)):.2f}")
            else:
                gain = want / loudness(made[kind])
                write(name, [v * gain for v in made[kind]])


if __name__ == "__main__":
    for g in GROUNDS:
        build(g, "--check" in sys.argv)
