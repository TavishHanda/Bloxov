"""Voices for Riptide's enemies (owner 2026-12-25: "giving them special voices would be way better"). Still cartoony
gibberish, never real words (owner, 0.12.27), but each one is made its own way, so you know who's shouting before you
see them:
  raijin   the storm: very low and slow, a growl an octave under it, a big drum on the beat, a hall's echo
  ace      the show-off: quick, high, swooping, laughs a lot, signs off with a two-note whistle
  orbit    mission control: flat and calm through a radio, a beep to open the channel and a lower one to close it
  soldier  the Troopers and the bosses' guards: short barks inside a gas mask, with a breath through the filter
Each callout keeps the shape players know (scav_senses.gd VOICE; gen_voice_placeholders.py KINDS): spotted rises, hurt
yelps, lost asks. Three takes each, loudness matched to the everyday voice so nobody carries further than before.

Needs numpy and scipy. Run from the repo root:  python3 tools/make_boss_voices.py [raijin ace orbit soldier] [out=dir]
"""
import sys
import wave
import zlib
from concurrent.futures import ProcessPoolExecutor
from pathlib import Path

import numpy as np
from scipy.signal import butter, lfilter, sosfilt

REPO = Path(__file__).resolve().parent.parent
SR = 32000
TAKES = 3
# (F1, F2, F3) of each vowel, a man's
VOWELS = {"a": (760, 1250, 2550), "e": (530, 1800, 2500), "i": (300, 2200, 2950), "o": (520, 900, 2450), "u": (330, 900, 2300),
          "@": (500, 1450, 2450)}
# kind: (syllables, pitch start, pitch end, syllable seconds, gap seconds, loudness)
KINDS = {
    "spotted": ((2, 2), 1.0, 1.55, 0.13, 0.02, 1.0), "lost": ((3, 3), 1.0, 1.3, 0.13, 0.04, 0.7),
    "cover": ((2, 2), 1.2, 0.9, 0.10, 0.02, 0.85), "flank": ((3, 3), 1.0, 1.2, 0.10, 0.02, 0.8),
    "hurt": ((1, 1), 1.6, 0.95, 0.27, 0.0, 1.0), "man_down": ((3, 3), 1.25, 0.75, 0.15, 0.03, 0.95),
    "help": ((3, 3), 1.1, 1.45, 0.15, 0.03, 1.0), "push": ((3, 3), 1.1, 1.4, 0.10, 0.015, 0.95),
    "heal": ((2, 3), 0.95, 0.8, 0.14, 0.05, 0.55), "grenade": ((3, 3), 1.45, 1.75, 0.08, 0.01, 1.0),
    "taunt": ((3, 4), 1.1, 0.85, 0.13, 0.03, 0.85), "idle": ((3, 5), 0.95, 0.88, 0.12, 0.06, 0.45),
}
# What each says: [(consonant, vowel, vowel it slides to)], picked from per syllable place (first, middle, last).
SAYS = {
    "raijin": (["go", "do", "ho", "zu", "ra"], ["ra", "go", "do", "ga", "ru"], ["ao", "ou", "ah", "oa"]),
    "ace": (["ya", "we", "ka", "hi", "ta"], ["bi", "da", "ki", "la", "po"], ["ai", "ei", "ia", "au"]),
    "orbit": (["ko", "te", "si", "de"], ["ta", "ne", "ko", "li"], ["en", "on", "ek", "at"]),
    "soldier": (["ha", "ba", "ko", "ga"], ["du", "ka", "to", "gu"], ["ah", "uh", "ot", "ak"]),
}


def band(x, lo, hi, order=2):
    return sosfilt(butter(order, [lo, min(hi, SR * 0.49)], "band", fs=SR, output="sos"), x)


def low(x, hz, order=2):
    return sosfilt(butter(order, hz, "low", fs=SR, output="sos"), x)


def high(x, hz, order=2):
    return sosfilt(butter(order, hz, "high", fs=SR, output="sos"), x)


def ramp(n, a=0.008, b=0.03):
    a, b = max(int(a * SR), 1), max(int(b * SR), 1)
    env = np.ones(n)
    a, b = min(a, n // 2), min(b, n // 2)
    env[:a] = np.linspace(0, 1, a) ** 0.7
    env[n - b:] = np.linspace(1, 0, b) ** 1.3
    return env


def throat(f0, rng, sub=0.0, rough=0.02, breath=0.05, tilt=0.6):
    """The vocal cords: pulses at f0 (an array, Hz). sub = every other pulse weaker (a growl an octave under),
    rough = how unsteady, breath = air let through."""
    n = len(f0)
    slow = np.interp(np.arange(n), np.arange(0, n + 200, 200), rng.normal(0, 1, len(np.arange(0, n + 200, 200))))
    phase = np.cumsum(f0 * (1 + rough * slow)) / SR
    p = phase % 1.0
    beat = np.floor(phase).astype(int)
    size = 1 + rough * 4 * rng.normal(0, 1, beat[-1] + 2)[beat] - sub * (beat % 2)
    flow = np.where(p < tilt, 0.5 - 0.5 * np.cos(np.pi * p / (tilt * 0.66)), 0.0) * (p < tilt)   # open, then snap shut
    x = np.diff(flow * size, prepend=0.0)
    x /= np.abs(x).max() + 1e-9
    air = rng.normal(0, 1, n) * (0.35 + 0.65 * (p < tilt))
    return x + breath * air


def mouth(x, tracks, widths, gains):
    """Moving formants: `tracks` = one array of Hz per formant. In 4 ms steps, each filter carrying on from the last."""
    step = int(0.004 * SR)
    out = np.zeros(len(x))
    for f, w, g in zip(tracks, widths, gains):
        zi = np.zeros(2)
        y = np.zeros(len(x))
        for i in range(0, len(x), step):
            hz = f[i]
            r = np.exp(-np.pi * w / SR)
            c = 2 * r * np.cos(2 * np.pi * hz / SR)
            y[i:i + step], zi = lfilter([1 - r], [1, -c, r * r], x[i:i + step], zi=zi)
        out += g * y
    return out


def consonant(c, rng, f2):
    """The noise in front of a vowel."""
    def burst(ms, lo, hi, loud, fade=3.0):
        n = int(ms * SR / 1000)
        return band(rng.normal(0, 1, n) * np.exp(-np.linspace(0, fade, n)), lo, hi) * loud
    if c in "bdg":
        return burst(16, *{"b": (150, 700), "d": (1500, 4200), "g": (f2 * 0.8, f2 * 1.6)}[c], 0.7)
    if c in "ptk":
        return np.concatenate([burst(14, *{"p": (300, 1500), "t": (2500, 7500), "k": (f2 * 0.9, f2 * 1.9)}[c], 1.0), burst(26, 900, 5000, 0.22)])
    if c == "s":
        return burst(75, 3800, 9000, 0.4, 1.0)
    if c == "h":
        return burst(45, 400, 3500, 0.3, 0.5)
    if c == "z":
        return burst(40, 2500, 7000, 0.35, 1.0)
    return np.zeros(int(0.006 * SR))


def say(who, kind, rng, base, spec, scale, stretch, sub, rough, breath, swing=0.0, flat=0.0, laugh=False, tense=0.6):
    """A line of gibberish: [samples, where each syllable starts]. swing = how far pitch jumps between syllables,
    flat = how much of the callout's own tune is ironed out."""
    (lo, hi), p0, p1, syl, gap, _ = spec
    count = int(rng.integers(lo, hi + 1))
    first, middle, last = SAYS[who]
    out, starts = [], []
    at = 0
    chuckle = rng.choice(["ha", "he"]) if laugh else ""
    for k in range(count):
        word = str(rng.choice(first if k == 0 and count > 1 else (last if k == count - 1 else middle)))
        if laugh:
            word = chuckle
        head = word[0] if word[0] not in VOWELS else ""
        vowels = [c for c in word if c in VOWELS] or ["a"]
        tail = word[-1] if word[-1] not in VOWELS else ""
        t0, t1 = k / count, (k + 1) / count
        tune = lambda t: 1 + (p0 + (p1 - p0) * t - 1) * (1 - flat)
        jump = 1 + swing * rng.uniform(-1, 1)
        n = int(syl * stretch * rng.uniform(0.88, 1.15) * (1.25 if k == count - 1 and not laugh else 1.0) * SR)
        t = np.linspace(0, 1, n)
        f0 = base * jump * np.interp(t, [0, 0.25, 1], [tune(t0) * (1 - 0.06 * (1 - flat)), tune((t0 * 0.7 + t1 * 0.3)), tune(t1)])
        a, b = np.array(VOWELS[vowels[0]]) * scale, np.array(VOWELS[vowels[-1]]) * scale
        slide = np.clip((t - 0.35) / 0.45, 0, 1)
        locus = {"b": 0.75, "p": 0.75, "d": 1.15, "t": 1.15, "g": 1.25, "k": 1.25, "w": 0.6, "l": 0.85, "r": 0.8, "y": 1.45, "n": 1.1}.get(head, 1.0)
        into = 1 + (locus - 1) * np.exp(-t * n / SR / 0.022)
        tracks = [(a[0] + (b[0] - a[0]) * slide) * (0.55 + 0.45 * np.clip(t * n / SR / 0.03, 0, 1) if head and head not in "hszy" else 1),
                  (a[1] + (b[1] - a[1]) * slide) * into, a[2] + (b[2] - a[2]) * slide, np.full(n, 3500 * scale), np.full(n, 4500 * scale)]
        x = throat(f0, rng, sub, rough, breath, tense)
        x = mouth(x, tracks, (90, 120, 170, 260, 350), (1.0, 0.9, 0.55, 0.4, 0.25)) * ramp(n, 0.012, 0.05 if tail else 0.07)
        x = x / (np.abs(x).max() + 1e-9)
        pre = consonant(head, rng, a[1]) if head else np.zeros(0)
        end = np.concatenate([np.zeros(int(0.018 * SR)), consonant(tail, rng, b[1]) * 0.6]) if tail and tail in "ptks" else np.zeros(0)
        if tail == "n":
            m = int(0.07 * SR)
            end = low(throat(np.full(m, f0[-1]), rng, sub, rough, breath * 0.4), 420) * ramp(m, 0.004, 0.05)
            end = end / (np.abs(end).max() + 1e-9) * 0.45
        piece = np.concatenate([pre, x, end, np.zeros(int(gap * stretch * SR))])
        starts.append(at + len(pre))
        at += len(piece)
        out.append(piece)
    return np.concatenate(out), starts


def lay(parts, tail=0.0):
    """Sounds laid over each other: [(samples, start)]."""
    out = np.zeros(max(s + len(x) for x, s in parts) + int(tail * SR))
    for x, s in parts:
        out[s:s + len(x)] += x
    return out


def room(x, rng, seconds, wet, bright=3000):
    n = int(seconds * SR)
    ir = rng.normal(0, 1, n) * np.exp(-np.linspace(0, 6.5, n))
    ir = low(ir, bright)
    ir[: int(0.012 * SR)] = 0
    ir /= np.sqrt((ir ** 2).sum())
    m = len(x) + n
    size = 1 << int(np.ceil(np.log2(m)))
    w = np.fft.irfft(np.fft.rfft(x, size) * np.fft.rfft(ir, size), size)[:m]
    return np.concatenate([x, np.zeros(n)]) + wet * w


# ---------------------------------------------------------------- the four

def drum(rng, hz=92.0, hard=1.0):
    """A big barrel drum: a skin that drops in pitch, its overtones, the wood of the stick. (Loud from 90 to 400 Hz, so
    it's there on a laptop's speakers too.)"""
    n = int(0.42 * SR)
    t = np.arange(n) / SR
    out = np.zeros(n)
    for ratio, amp, die in ((1, 1.0, 9), (1.59, 0.75, 13), (2.14, 0.6, 16), (2.65, 0.42, 20), (3.5, 0.3, 26)):
        f = hz * ratio * (1 + 0.45 * np.exp(-t * 38))
        out += amp * np.sin(2 * np.pi * np.cumsum(f) / SR + rng.uniform(0, 1)) * np.exp(-t * die)
    out += band(rng.normal(0, 1, n) * np.exp(-t * 90), 500, 3200) * 1.3 * hard
    return np.tanh(out * 1.3)


def raijin(kind, take, rng, look="A"):
    spec = KINDS[kind]
    quiet = kind in ("idle", "heal")
    x, starts = say("raijin", kind, rng, 82.0 * rng.uniform(0.96, 1.04), spec, 0.80, 1.45, 0.45, 0.035, 0.10, 0.05, 0.1,
                    laugh=kind == "taunt", tense=0.5)
    growl = band(np.tanh(x * 5), 180, 1500) * (0.6 + 0.4 * np.sign(np.sin(2 * np.pi * 27 * np.arange(len(x)) / SR)))
    x = np.tanh((x + 0.35 * growl) * 1.8)
    x = x + 0.5 * band(x, 160, 420)
    if look == "B":   # a second voice a fifth under and one an octave over, no drum: a crowd in one throat
        rng2 = np.random.default_rng(rng.integers(1 << 30))
        i = np.arange(0, len(x), 1.0)
        under = np.interp(i * 0.94, i, x)
        over = np.interp(np.clip(i * 1.06 - 300, 0, len(x) - 1), i, x)
        x = room(np.tanh(x + 0.7 * under + 0.6 * over) + 0.04 * rng2.normal(0, 1, len(x)) * np.abs(x), rng, 0.7, 0.55, 2200)
        return x
    beats = [starts[0]] if kind in ("hurt", "cover", "flank", "lost") else [starts[0], starts[-1]]
    if kind in ("push", "spotted", "grenade", "taunt"):
        beats = starts
    parts = [(x, 0)]
    for k, s in enumerate(beats):
        if not quiet:
            parts.append((drum(rng, 92.0 * (1.0 if k % 2 == 0 else 1.19)) * (0.75 if k < len(beats) - 1 else 1.0), s))
    return room(lay(parts), rng, 0.5, 0.35, 2600)


def whistle(rng, notes, each=0.09):
    """A whistle through the teeth, sliding between `notes` (Hz)."""
    n = int(each * len(notes) * SR * 1.15)
    t = np.linspace(0, len(notes) - 1, n)
    f = np.interp(t + 0.18 * np.sin(2 * np.pi * t), np.arange(len(notes)), notes) * (1 + 0.006 * np.sin(2 * np.pi * 6 * np.arange(n) / SR))
    x = np.sin(2 * np.pi * np.cumsum(f) / SR) + 0.08 * np.sin(4 * np.pi * np.cumsum(f) / SR)
    x += 0.5 * band(rng.normal(0, 1, n), notes[0] * 0.85, notes[-1] * 1.2)
    return x * ramp(n, 0.02, 0.05)


def ace(kind, take, rng, look="A"):
    spec = KINDS[kind]
    x, starts = say("ace", kind, rng, 172.0 * rng.uniform(0.95, 1.06), spec, 1.10, 0.86, 0.0, 0.012, 0.09, 0.16, -0.35,
                    laugh=kind == "taunt", tense=0.66)
    x = np.tanh(x * 1.5)
    x = x + 0.6 * band(x, 1800, 5200)   # bright, a bit through the nose
    if look == "B":   # no whistle: talking into his oxygen mask, sucking in air first
        x = band(x, 260, 3800) + 0.8 * band(x, 620, 900)
        n = int(0.15 * SR)
        air = band(rng.normal(0, 1, n), 700, 3600) * np.sin(np.linspace(0, np.pi, n)) ** 1.5 * 0.35
        return np.concatenate([x, np.zeros(int(0.03 * SR)), air]) if kind != "hurt" else x
    sign = {"spotted": (1500, 2150), "push": (1500, 1900, 2400), "taunt": (2100, 1450, 1900), "flank": (1700, 2200), "idle": (1450, 1800, 1600, 2050),
            "lost": (2000, 1450)}.get(kind)
    if sign and (kind in ("spotted", "taunt", "push") or take != 2):
        w = whistle(rng, [f * rng.uniform(0.97, 1.03) for f in sign], 0.075 if kind != "idle" else 0.12)
        x = lay([(x, 0), (w * 0.34, len(x) + int(0.015 * SR))])
    return room(x, rng, 0.12, 0.12, 6000)


def beep(hz, ms):
    n = int(ms * SR / 1000)
    t = np.arange(n) / SR
    return (np.sin(2 * np.pi * hz * t) + 0.25 * np.sin(6 * np.pi * hz * t)) * ramp(n, 0.003, 0.006)


def radio(x, rng, hiss=0.02):
    """A small speaker: narrow, a bit overdriven, static under it."""
    x = band(x, 420, 3000, 3)
    x = np.tanh(x / (np.abs(x).max() + 1e-9) * 3.2)
    return band(x + hiss * rng.normal(0, 1, len(x)), 380, 3300, 2)


def orbit(kind, take, rng, look="A"):
    spec = KINDS[kind]
    x, starts = say("orbit", kind, rng, 118.0 * rng.uniform(0.98, 1.02), spec, 0.98, 1.0, 0.0, 0.004, 0.03, 0.0, 0.72,
                    laugh=False, tense=0.6)
    t = np.arange(len(x)) / SR
    if look == "B":   # a machine's voice: the words ride on a buzzing chord
        chord = sum(((f * t) % 1.0) - 0.5 for f in (118.0, 148.5, 177.0))
        bands = np.geomspace(250, 5200, 15)
        y = np.zeros(len(x))
        for a, b in zip(bands[:-1], bands[1:]):
            y += band(chord, a, b) * low(np.abs(band(x, a, b)), 35) * 6
        n = int(0.05 * SR)
        click = band(rng.normal(0, 1, n), 800, 3200) * np.exp(-np.linspace(0, 4, n)) * 0.5
        y = y / (np.abs(y).max() + 1e-9)
        return np.concatenate([click, y, click * 0.7])
    x = x * (0.72 + 0.28 * np.sin(2 * np.pi * 62 * t))   # a little metal in it
    y = radio(x, rng)
    y = y / (np.abs(y).max() + 1e-9)
    gap = np.zeros(int(0.02 * SR))
    n = int(0.045 * SR)
    squelch = band(rng.normal(0, 1, n), 600, 3200) * np.exp(-np.linspace(0, 3, n)) * 0.4
    # (Apollo's radio opened and closed with 250 ms tones near 2,500 Hz; ours are lower, shorter and its own two notes.)
    if kind in ("hurt", "grenade"):   # (no time for procedure)
        return np.concatenate([y, squelch])
    return np.concatenate([beep(1318, 60) * 0.32, gap, y, squelch, beep(988, 70) * 0.3])


def soldier(kind, take, rng, look="A"):
    spec = KINDS[kind]
    x, starts = say("soldier", kind, rng, 128.0 * rng.uniform(0.92, 1.08), spec, 0.94, 0.88, 0.0, 0.02, 0.12, 0.05, 0.15,
                    laugh=kind == "taunt", tense=0.58)
    # Inside a rubber mask: dull, hollow (a short echo off the inside), a buzz at the outlet.
    y = low(np.tanh(x * 2.2), 1900, 3) + 0.9 * band(x, 480, 700) + 0.45 * band(x, 1150, 1500)
    d = int(0.0021 * SR)
    for k in range(3):
        y[d:] += 0.35 * y[:-d]
    y = y / (np.abs(y).max() + 1e-9)
    y += 0.10 * band(np.tanh(y * 8), 2200, 4200)
    n = int(0.2 * SR)
    breath = band(rng.normal(0, 1, n), 500, 1700) * np.sin(np.linspace(0, np.pi, n)) ** 2
    breath += 0.6 * band(rng.normal(0, 1, n), 2400, 3600) * np.sin(np.linspace(0, np.pi, n)) ** 4
    if take != 2 and kind not in ("grenade", "hurt"):
        return np.concatenate([y, np.zeros(int(0.04 * SR)), breath * 0.35])
    return y


WHO = {"raijin": raijin, "ace": ace, "orbit": orbit, "soldier": soldier}


# ---------------------------------------------------------------- loudness, writing

def loudness(x, sr=SR):
    """Loudest 120 ms after an ear-shaped (A) weighting."""
    size = 1 << int(np.ceil(np.log2(len(x) + 1)))
    f = np.fft.rfftfreq(size, 1 / sr)
    f2 = f * f
    a = 12194.0 ** 2 * f2 * f2 / ((f2 + 20.6 ** 2) * np.sqrt((f2 + 107.7 ** 2) * (f2 + 737.9 ** 2)) * (f2 + 12194.0 ** 2) + 1e-9) * 1.2589
    y = np.fft.irfft(np.fft.rfft(x, size) * a, size)[: len(x)]
    w = min(int(0.12 * sr), len(y))
    s = np.cumsum(np.concatenate([[0.0], y * y]))
    return np.sqrt(((s[w:] - s[:-w]) / w).max())


def everyday(kind):
    """How loud the everyday voice's takes of this callout are."""
    got = []
    for name in (kind, kind + "_2", kind + "_3"):
        with wave.open(str(REPO / "audio" / "voice" / (name + ".wav")), "rb") as w:
            got.append(loudness(np.frombuffer(w.readframes(w.getnframes()), "<i2") / 32768.0, w.getframerate()))
    return float(np.mean(got))


def soft_limit(x, top=0.95):
    knee = top * 0.7
    a = np.abs(x)
    return np.where(a > knee, np.sign(x) * (knee + (top - knee) * np.tanh((a - knee) / (top - knee))), x)


def make(job):
    who, kind, take, look, out = job
    rng = np.random.default_rng(zlib.crc32(f"{who} {kind} {take} {look}".encode()))
    x = high(WHO[who](kind, take, rng, look), 70)
    keep = np.nonzero(np.abs(x) > 0.004 * np.abs(x).max())[0]
    x = x[keep[0]: keep[-1] + 1]
    x[-64:] *= np.linspace(1, 0, 64)
    want = everyday(kind)
    for _ in range(6):   # (the limiter takes a little off, so go again)
        x = soft_limit(x * want / loudness(x))
    path = Path(out) / f"{kind}{'' if take == 1 else '_%d' % take}.wav"
    path.parent.mkdir(parents=True, exist_ok=True)
    with wave.open(str(path), "wb") as w:
        w.setnchannels(1)
        w.setsampwidth(2)
        w.setframerate(SR)
        w.writeframes((np.clip(x, -1, 1) * 32767).astype("<i2").tobytes())
    return who, look, kind, take, len(x) / SR, float(np.abs(x).max()), 20 * np.log10(loudness(x) / want)


def main():
    names = [a for a in sys.argv[1:] if a in WHO] or list(WHO)
    out = next((a[4:] for a in sys.argv[1:] if a.startswith("out=")), str(REPO / "audio" / "voice"))
    looks = next((a[6:].split(",") for a in sys.argv[1:] if a.startswith("looks=")), ["A"])
    jobs = [(who, kind, take, look, Path(out) / (who if looks == ["A"] else who + look))
            for who in names for look in looks for kind in KINDS for take in range(1, TAKES + 1)]
    with ProcessPoolExecutor() as pool:
        for who, look, kind, take, seconds, peak, off in pool.map(make, jobs):
            if take == 1:
                print("%-8s %s %-9s %.2f s  peak %.2f  loudness %+.1f dB" % (who, look, kind, seconds, peak, off))


if __name__ == "__main__":
    main()
