"""Makes Sound 2.0's shot variants from the shots already in audio/ (no outside recordings, no new synth).

The near sound stays the file the game already plays; this only adds mid, far, room, room_far, floor and behind
versions of it, so a shot at 30 m, a shot at 80 m, a shot indoors, one through a floor and one from behind you sound
different, and the difference is baked into the WAV (the web build skips bus effects, so reverb and muffle cannot be
done at runtime there).

Run from the repo root:  python tools/make_sound_variants.py
Check the levels:          python tools/make_sound_variants.py --check
One base only:             python tools/make_sound_variants.py --only reaper

Rules (see docs/SOUND_2_PLAN.md §3.2):
- Same rate as the base file (48 kHz for the remade shots, 22 050 Hz for the Reaper), mono, 16-bit.
- Never peak-normalise a variant: match the base file's RMS instead, or distance attenuation would quieten it twice.
- A remade shot's variants (0.40.42) keep the level and, for the ones heard from afar, the length they had before the
  remake: the length decides how long a far shot holds one of Hearing's FAR_AT_ONCE places, so a longer tail there
  would mean fewer far shots heard.
- Soft-clip before writing so an added tail cannot wrap around.
- Only audio/guns/ is written; the base files in audio/ are never touched.
"""
import array
import math
import sys
import wave
from pathlib import Path

RATE = 22050   # (build() sets it to the base file's own rate)
OUT = Path(__file__).resolve().parent.parent / "audio"
GUNS = OUT / "guns"
BEFORE = OUT.parent / "art_source" / "sounds"   # the shots before the remake (see make_hifi_sounds.py)

# The base sound each gun uses (ak -> the original shot.wav; the pistol got its own in 0.30.0).
BASES = {
    "default": "shot.wav",
    "pistol": "shot_pistol.wav",
    "wasp": "shot_wasp.wav",
    "mauler": "shot_mauler.wav",
    "lancer": "shot_lancer.wav",
    "reaper": "shot_reaper.wav",   # (sound polish: the Reaper's own, tools/make_polish_sounds.py)
}
# 0.30.0: distance and room; 0.30.1: floor (the blocker is a floor/ceiling) and behind (the shooter is behind you).
VARIANTS = ("mid", "far", "room", "room_far", "floor", "behind")
# The level each variant is made at, in dB against its base. Everything else is level-matched; these two carry their
# own quieter level because the effect is meant to be a step back (plan §3.2).
EXTRA_DB = {"floor": -2.0, "behind": -1.5}
# The three guns remade in 0.43 (make_action_sounds.py) have their weight in other notes, so the same RMS isn't the same loudness to the ear. Their
# variants are matched by ear instead (A-weighted, loudest 60 ms, in dB) to what they were, so no gun is heard from further away than before.
HEARD = {
    "wasp": {"mid": -15.3, "far": -18.9, "room": -13.7, "room_far": -19.5, "floor": -23.6, "behind": -15.2},
    "mauler": {"mid": -15.3, "far": -18.1, "room": -14.4, "room_far": -19.0, "floor": -22.8, "behind": -15.4},
    "lancer": {"mid": -14.5, "far": -17.8, "room": -13.2, "room_far": -18.2, "floor": -21.2, "behind": -14.6},
}
MAX_SECONDS = 2.0
# Heard past Hearing.DISTANT_FROM: these keep the length they had before the remake.
FAR_KINDS = ("mid", "far", "room_far", "floor")


def read(name):
    with wave.open(str(OUT / name), "rb") as w:
        if w.getnchannels() != 1 or w.getsampwidth() != 2:
            raise SystemExit(f"{name}: expected mono 16-bit, got {w.getnchannels()}ch {w.getsampwidth() * 8}bit")
        rate = w.getframerate()
        raw = w.readframes(w.getnframes())
    samples = array.array("h")
    samples.frombytes(raw)
    return [s / 32768.0 for s in samples], rate


def write(name, samples, peak=0.95):
    top = max(1e-9, max(abs(s) for s in samples))
    gain = peak / top if top > peak else 1.0
    data = array.array("h", (int(max(-1.0, min(1.0, s * gain)) * 32767) for s in samples))
    GUNS.mkdir(parents=True, exist_ok=True)
    with wave.open(str(GUNS / name), "wb") as w:
        w.setnchannels(1)
        w.setsampwidth(2)
        w.setframerate(RATE)
        w.writeframes(data.tobytes())


def soft_clip(samples):
    return [math.tanh(s) for s in samples]


def lowpass(xs, cutoff):
    """One-pole low-pass: -6 dB an octave, enough to take the crack off a shot without a filter library."""
    a = 1.0 - math.exp(-2.0 * math.pi * cutoff / RATE)
    out, y = [], 0.0
    for x in xs:
        y += a * (x - y)
        out.append(y)
    return out


def highpass(xs, cutoff):
    low = lowpass(xs, cutoff)
    return [x - l for x, l in zip(xs, low)]


def shelf_cut(xs, cutoff, amount):
    """Take `amount` (0..1) of the top off above `cutoff`: a duller copy without changing the level much."""
    high = highpass(xs, cutoff)
    return [x - amount * h for x, h in zip(xs, high)]


def rms(xs):
    return math.sqrt(sum(s * s for s in xs) / max(1, len(xs)))


def match_rms(variant, level, extra_db=0.0):
    """Scale `variant` so its opening, as long as the sound before the remake, has that sound's RMS (`level` is
    (rms, seconds)), then apply `extra_db`. Never peak-normalise: the 3D distance attenuation must stay the only thing deciding loudness."""
    head = variant[: int(level[1] * RATE)]
    want = level[0] * (10.0 ** (extra_db / 20.0))
    have = rms(head)
    return [s * (want / have) for s in variant] if have > 1e-9 else variant


def mix(a, b, at=0.0, gain=1.0):
    """`a` plus `b` starting `at` seconds in, `gain` times as loud."""
    shift = int(at * RATE)
    out = list(a)
    if len(out) < shift + len(b):
        out += [0.0] * (shift + len(b) - len(out))
    for i, s in enumerate(b):
        out[shift + i] += s * gain
    return out


def pad(xs, seconds):
    return list(xs) + [0.0] * int(seconds * RATE)


def allpass(xs, delay, g=0.5):
    n = max(1, int(delay * RATE))
    buf, idx, out = [0.0] * n, 0, []
    for x in xs:
        y = buf[idx]
        buf[idx] = x + g * y
        idx = (idx + 1) % n
        out.append(y - g * x)
    return out


def reverb(xs, rt60=0.5, wet=0.18):
    """A small room: three damped comb filters into two all-passes (Schroeder). Mono, like everything else."""
    combs = (0.0297, 0.0371, 0.0411)
    acc = [0.0] * len(xs)
    for delay in combs:
        n = max(1, int(delay * RATE))
        feedback = 10.0 ** (-3.0 * delay / rt60)
        buf, idx, damped = [0.0] * n, 0, 0.0
        for i, x in enumerate(xs):
            y = buf[idx]
            damped = 0.7 * y + 0.3 * damped
            buf[idx] = x + damped * feedback
            idx = (idx + 1) % n
            acc[i] += y
    acc = [v / len(combs) for v in acc]
    for delay in (0.0050, 0.0017):
        acc = allpass(acc, delay)
    return [x + wet * r for x, r in zip(xs, acc)]


def room_of(base, wet):
    tail = 0.35
    body = reverb(pad(base, tail), rt60=0.5, wet=wet)
    early = [s * 0.5 for s in lowpass(base, 2500)]
    return mix(body, early, at=0.012)


def mid_of(base):
    body = lowpass(base, 3000)
    return mix(body, [s * 0.12 for s in lowpass(base, 1200)], at=0.04)


def far_of(base):
    body = lowpass(base, 900)
    boom = [math.sin(2.0 * math.pi * 55.0 * i / RATE) * math.exp(-i / RATE * 9.0) * 0.35
            for i in range(int(0.30 * RATE))]
    body = mix(body, boom, at=0.02)
    return mix(body, [s * 0.15 for s in lowpass(base, 500)], at=0.12)


def floor_of(base):
    """A shot heard through a floor or ceiling (0.30.1): no crack left, just a low thud under your feet."""
    body = lowpass(base, 400)
    thump = [math.sin(2.0 * math.pi * 52.0 * i / RATE) * math.exp(-i / RATE * 7.0) * 0.55
             for i in range(int(0.28 * RATE))]
    body = mix(body, thump, at=0.01)
    return mix(body, [s * 0.12 for s in lowpass(base, 220)], at=0.06)


def behind_of(base):
    """A shot from behind you (0.30.1): the same shot with about 4 dB taken off above 4 kHz (the head blocks the top)."""
    return shelf_cut(base, 4000.0, 0.37)


def level_of(name):
    """(RMS, seconds) every variant of `name` is matched to: the shot before the remake, or the base if it has none."""
    path = BEFORE / BASES[name]
    samples, rate = read(path if path.exists() else BASES[name])
    return rms(samples), len(samples) / rate


def trim(samples, seconds):
    """Cut to `seconds` with a short fade, so a tail never stops dead."""
    out = samples[: int(seconds * RATE)]
    fade = min(len(out), int(0.06 * RATE))
    if len(out) < len(samples):
        for i in range(fade):
            out[-1 - i] *= i / fade
    return out


def heard(samples, db):
    """Exactly `db` loud to the ear (only these files need numpy)."""
    import numpy as np
    import make_hifi_sounds as H
    assert RATE == H.SR
    return list(H.match(np.array(samples), float(10 ** (db / 20))))


def build(name):
    global RATE
    base, RATE = read(BASES[name])
    level = level_of(name)
    longer = len(base) / RATE - level[1]
    made = {
        "mid": mid_of(base),
        "far": far_of(base),
        "room": room_of(base, 0.18),
        "room_far": room_of(far_of(base), 0.22),
        "floor": floor_of(base),
        "behind": behind_of(base),
    }
    for kind in VARIANTS:
        # Soft-clip first, then match: tanh takes about a decibel off the RMS, and matching before it would leave
        # every variant quieter than its base.
        samples = match_rms(soft_clip(made[kind]), level, EXTRA_DB.get(kind, 0.0))
        length = len(samples) / RATE - (longer if kind in FAR_KINDS else 0.0)
        samples = trim(samples, min(length, MAX_SECONDS))
        if name in HEARD:
            samples = heard(samples, HEARD[name][kind])
        write(f"{name}_{kind}.wav", samples, 0.98 if name in HEARD else 0.95)


def check():
    print(f"{'file':22} {'length':>7} {'rms dB vs base':>15} {'peak':>6}")
    for name in BASES:
        level = level_of(name)
        for kind in VARIANTS:
            path = GUNS / f"{name}_{kind}.wav"
            if not path.exists():
                print(f"{path.name:22} missing")
                continue
            samples, rate = read(f"guns/{path.name}")
            ratio = 20.0 * math.log10(max(1e-9, rms(samples[: int(level[1] * rate)]) / max(1e-9, level[0])))
            print(f"{path.name:22} {len(samples) / rate:6.2f}s {ratio:+14.2f}  {max(abs(s) for s in samples):5.2f}")


if __name__ == "__main__":
    if "--check" in sys.argv:
        check()
    else:
        only = sys.argv[sys.argv.index("--only") + 1].split(",") if "--only" in sys.argv else list(BASES)
        for base_name in only:
            build(base_name)
            print(f"built {base_name}: {', '.join(VARIANTS)}")
        print(f"written to {GUNS}")
