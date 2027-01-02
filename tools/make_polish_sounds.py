"""Sound polish (owner-approved list, 2026-12): water, loot by kind, the knife's own sounds, eating and drinking,
ladders, a body falling, the Reaper's own shot and a few more. New files only: nothing the other make_*.py scripts
write is touched, and each sound has its own seed, so re-running gives the same files.

Same format as the rest of audio/: 22 050 Hz, mono, 16-bit WAV, peak-normalised to 0.9 (the game sets the level).
Built with numpy: layered noise bands, damped partials and bubbles, each with its own envelope (no bare beeps).

Run from the repo root:  python3 tools/make_polish_sounds.py
Then the Reaper's distance variants: python3 tools/make_sound_variants.py --only reaper
"""
import wave
from pathlib import Path

import numpy as np

SR = 22050
OUT = Path(__file__).resolve().parent.parent / "audio"
REMADE = {"items/trauma_kit.wav", "world/body_fall.wav", "ui/ping.wav", "ui/ping_enemy.wav"}   # (by make_small_sounds.py and make_background.py: written to art_source/sounds/)
REMADE |= {f"items/{n}.wav" for n in ("knife_swing1", "knife_swing2", "knife_stab", "knife_hit_soft", "knife_hit_hard", "pouch", "drop")}   # (make_action_sounds.py)
REMADE |= {f"world/{n}.wav" for n in ("splash_big", "splash_small", "swim1", "swim2", "swim3", "water_out")}


# --- Building blocks ---------------------------------------------------------------------------------------------

def n_of(seconds):
    return int(SR * seconds)


def times(n):
    return np.arange(n) / SR


def write(name, x, peak=0.9, loop=False):
    x = np.asarray(x, dtype=np.float64)
    x = x - np.mean(x)
    top = np.max(np.abs(x)) or 1.0
    x = x * (peak / top)
    if not loop:                                      # (a loop's end already runs into its start)
        fade = min(len(x), n_of(0.01))
        x[-fade:] *= np.linspace(1.0, 0.0, fade)      # (no click at the end)
        lead = min(len(x), n_of(0.0015))
        x[:lead] *= np.linspace(0.0, 1.0, lead)       # (nor at the start)
    path = (OUT.parent / "art_source" / "sounds" if name in REMADE else OUT) / name
    path.parent.mkdir(parents=True, exist_ok=True)
    with wave.open(str(path), "wb") as w:
        w.setnchannels(1)
        w.setsampwidth(2)
        w.setframerate(SR)
        w.writeframes((np.clip(x, -1, 1) * 32767).astype("<i2").tobytes())


def spectral(x, gain_of_freq):
    """Filters `x` by a gain curve over frequency (zero-phase, through the FFT)."""
    size = 1 << int(np.ceil(np.log2(len(x) + 1024)))
    spec = np.fft.rfft(x, size)
    freqs = np.fft.rfftfreq(size, 1 / SR)
    return np.fft.irfft(spec * gain_of_freq(freqs), size)[: len(x)]


def band(x, lo=None, hi=None, order=2):
    def gain(f):
        g = np.ones_like(f)
        if hi:
            g /= np.sqrt(1 + (f / hi) ** (2 * order))
        if lo:
            g /= np.sqrt(1 + (lo / np.maximum(f, 1e-3)) ** (2 * order))
        return g
    return spectral(x, gain)


def sweep(x, centre_from, centre_to, q=1.5, curve=None):
    """A band-pass whose centre moves from `centre_from` to `centre_to` (Hz) across `x` (block overlap-add)."""
    hop, size = 256, 1024
    window = np.hanning(size)
    pad = np.concatenate([np.zeros(size), x, np.zeros(size)])
    out = np.zeros_like(pad)
    norm = np.zeros_like(pad)
    freqs = np.fft.rfftfreq(size, 1 / SR)
    steps = (len(pad) - size) // hop + 1
    for k in range(steps):
        at = k * hop
        u = np.clip((at - size) / max(1, len(x)), 0.0, 1.0)
        if curve is not None:
            u = curve(u)
        c = centre_from * (centre_to / centre_from) ** u
        g = 1.0 / (1.0 + (q * (freqs / c - c / np.maximum(freqs, 1.0))) ** 2)
        seg = np.fft.irfft(np.fft.rfft(pad[at:at + size] * window) * g, size)
        out[at:at + size] += seg * window
        norm[at:at + size] += window ** 2
    out = out / np.maximum(norm, 1e-6)
    return out[size:size + len(x)]


def env(n, attack, decay, hold=0.0):
    t = times(n)
    a = np.minimum(1.0, t / attack) if attack > 0 else np.ones(n)
    return a * np.exp(-np.maximum(t - hold, 0.0) * decay)


def swell(n, peak=0.3, power=1.0):
    """Up to full at `peak` (0-1 of the way), then down to nothing: a cloth or water swish."""
    u = np.linspace(0, 1, n)
    rise = np.sin(np.pi * 0.5 * np.minimum(u / peak, 1.0))
    fall = np.cos(np.pi * 0.5 * np.clip((u - peak) / (1 - peak), 0.0, 1.0))
    return (rise * fall) ** power


def place(out, x, at, gain=1.0):
    start = n_of(at)
    end = min(len(out), start + len(x))
    if end > start:
        seg = np.array(x[: end - start], dtype=np.float64)
        fade = min(len(seg), n_of(0.006))
        seg[-fade:] *= np.linspace(1.0, 0.0, fade)     # (a piece never stops dead)
        out[start:end] += seg * gain
    return out


def partials(n, freqs, decays, amps=None, rng=None):
    """Damped sine partials (rings, clinks, knocks), each with a random phase."""
    t = times(n)
    amps = amps or [1.0] * len(freqs)
    out = np.zeros(n)
    for f, d, a in zip(freqs, decays, amps):
        ph = rng.uniform(0, 2 * np.pi) if rng is not None else 0.0
        out += a * np.sin(2 * np.pi * f * t + ph) * np.exp(-t * d)
    return out


def thud(seconds, f_from, f_to, drop, decay, rng, grit=0.3, grit_hi=900, grit_decay=40):
    n = n_of(seconds)
    t = times(n)
    freq = f_to + (f_from - f_to) * np.exp(-t * drop)
    phase = 2 * np.pi * np.cumsum(freq) / SR
    body = np.sin(phase) * np.exp(-t * decay)
    dirt = band(rng.uniform(-1, 1, n), hi=grit_hi) * np.exp(-t * grit_decay)
    return body + grit * dirt / (np.max(np.abs(dirt)) or 1)


def bubble(f0, seconds, decay, rise=0.6, rng=None):
    """One bubble: a damped sine whose pitch climbs as it closes (the sound of water)."""
    n = n_of(seconds)
    t = times(n)
    freq = f0 * (1 + rise * t * decay * 0.08)
    phase = 2 * np.pi * np.cumsum(freq) / SR
    a = np.minimum(1.0, t / 0.0015)
    return np.sin(phase) * np.exp(-t * decay) * a


def bubbles(out, rng, count, start, spread, f_lo, f_hi, gain, decay=(40, 90)):
    for _ in range(count):
        f = np.exp(rng.uniform(np.log(f_lo), np.log(f_hi)))
        at = start + rng.uniform(0, spread) ** 1.3 / max(spread, 1e-6) ** 0.3
        place(out, bubble(f, 0.12, rng.uniform(*decay), rng.uniform(0.3, 1.2)), at, gain * rng.uniform(0.4, 1.0))
    return out


def norm(x):
    return x / (np.max(np.abs(x)) or 1.0)


def crackle(n, rng, density, lo, hi):
    """Sparse random ticks (plastic crinkle, velcro, paper), band-limited."""
    x = np.zeros(n)
    hits = rng.random(n) < density / SR
    x[hits] = rng.uniform(-1, 1, hits.sum())
    return band(x, lo, hi)


# --- 1. Water ----------------------------------------------------------------------------------------------------

def splash(big):
    rng = np.random.default_rng(3100 if big else 3101)
    n = n_of(1.1 if big else 0.7)
    out = np.zeros(n)
    t = times(n)
    # The slap on the surface, the sheet of water thrown up, the body going under, the bubbles and what falls back.
    slap = band(rng.uniform(-1, 1, n), 250, 7000) * env(n, 0.002, 45)
    sheet = band(rng.uniform(-1, 1, n), 600, 4000, order=3) * env(n, 0.02, 7 if big else 10) * (1 + 0.5 * np.sin(2 * np.pi * 17 * t))
    plunge = thud(0.5, 120, 45, 18, 9, rng, 0.2) if big else thud(0.3, 150, 70, 25, 16, rng, 0.2)
    out += 0.8 * norm(slap) + 0.55 * norm(sheet)
    place(out, norm(plunge), 0.0, 0.7 if big else 0.45)
    gurgle = band(rng.uniform(-1, 1, n), 120, 600) * env(n, 0.06, 5) * (0.6 + 0.4 * np.sin(2 * np.pi * 7 * t + 1))
    out += 0.3 * norm(gurgle)
    bubbles(out, rng, 22 if big else 12, 0.04, 0.5, 250, 900, 0.35)
    bubbles(out, rng, 30 if big else 16, 0.2, 0.7 if big else 0.45, 900, 3200, 0.2, (60, 140))   # (droplets falling back)
    return out


def swim_stroke(variant):
    rng = np.random.default_rng(3110 + variant)
    n = n_of(0.62)
    t = times(n)
    out = np.zeros(n)
    # An arm pulling through: a swelling swish of water, a soft glug, a few bubbles off the hand.
    swish = sweep(rng.uniform(-1, 1, n), 500 + 120 * variant, 1600 + 200 * variant, 1.2) * swell(n, 0.35 + 0.05 * variant, 1.3)
    out += norm(band(swish, hi=3500))
    churn = band(rng.uniform(-1, 1, n), 150, 700) * swell(n, 0.45, 1.5) * (0.7 + 0.3 * np.sin(2 * np.pi * (9 + variant) * t))
    out += 0.45 * norm(churn)
    bubbles(out, rng, 7, 0.12, 0.35, 300, 1100, 0.18)
    bubbles(out, rng, 6, 0.3, 0.25, 1500, 3500, 0.08, (80, 160))
    return out


def water_out():
    """Hauling yourself out: water pouring off you, then the drips."""
    rng = np.random.default_rng(3120)
    n = n_of(1.6)
    t = times(n)
    out = np.zeros(n)
    pour = band(rng.uniform(-1, 1, n), 400, 4500) * env(n, 0.05, 3.2) * (0.65 + 0.35 * np.sin(2 * np.pi * 23 * t + 2 * np.sin(7 * t)))
    out += norm(pour) * 0.7
    heave = thud(0.3, 120, 70, 20, 14, rng, 0.2)
    place(out, norm(heave), 0.0, 0.35)
    bubbles(out, rng, 14, 0.05, 0.4, 500, 1800, 0.25)
    for k in range(9):                        # the drips, slowing down
        at = 0.45 + 0.12 * k ** 1.25 + rng.uniform(0, 0.05)
        if at < 1.5:
            place(out, bubble(rng.uniform(1300, 2600), 0.06, rng.uniform(70, 120), 1.0), at, 0.25 * (1 - k / 11))
    return out


def impact_water():
    """A bullet into water: a sharp plip and a spray of droplets."""
    rng = np.random.default_rng(3130)
    n = n_of(0.45)
    out = np.zeros(n)
    tick = band(rng.uniform(-1, 1, n), 1500, 9000) * env(n, 0.0005, 160)
    spray = band(rng.uniform(-1, 1, n), 2500, 8000) * env(n, 0.005, 14) * swell(n, 0.05, 1.0)
    out += 0.7 * norm(tick) + 0.35 * norm(spray)
    place(out, bubble(820, 0.18, 26, 1.6), 0.004, 0.9)
    place(out, bubble(1350, 0.1, 45, 1.2), 0.03, 0.35)
    bubbles(out, rng, 10, 0.05, 0.3, 1800, 4500, 0.12, (90, 170))
    return out


# --- 2. Loot, by kind ------------------------------------------------------------------------------------------

def _clack(rng, f, n=None, decay=60):
    n = n or n_of(0.12)
    ring = partials(n, [f, f * 2.32, f * 3.71], [decay, decay * 1.4, decay * 1.9], [1.0, 0.55, 0.3], rng)
    hit = band(rng.uniform(-1, 1, n), f * 0.5, f * 4) * env(n, 0.0005, decay * 3)
    return norm(ring) * 0.7 + norm(hit) * 0.5


def _rustle(rng, seconds, lo=400, hi=3500, peak=0.3):
    n = n_of(seconds)
    x = band(rng.uniform(-1, 1, n), lo, hi) * swell(n, peak, 1.2)
    return norm(x)


def loot_weapon():
    rng = np.random.default_rng(3200)
    out = np.zeros(n_of(0.42))
    place(out, norm(thud(0.25, 170, 95, 40, 22, rng, 0.35)), 0.0, 0.7)
    place(out, _clack(rng, 1150, decay=45), 0.005, 0.6)
    place(out, _clack(rng, 1800, decay=70), 0.09, 0.35)          # (the sling's buckle)
    place(out, _rustle(rng, 0.25, 300, 2000), 0.03, 0.25)
    return out


def loot_ammo():
    rng = np.random.default_rng(3201)
    out = np.zeros(n_of(0.38))
    place(out, norm(thud(0.12, 220, 140, 50, 40, rng, 0.5, 1500)), 0.0, 0.35)   # (the box)
    for k in range(6):
        f = rng.uniform(2600, 4200)
        clink = partials(n_of(0.12), [f, f * 1.47, f * 2.09], [55, 75, 95], [1, 0.5, 0.3], rng)
        place(out, norm(clink), 0.01 + 0.03 * k + rng.uniform(0, 0.02), rng.uniform(0.18, 0.32))
    return out


def loot_med():
    rng = np.random.default_rng(3202)
    n = n_of(0.34)
    out = np.zeros(n)
    out += 0.55 * norm(crackle(n, rng, 900, 2000, 8000)) * swell(n, 0.3, 0.8)
    out += 0.35 * _rustle(rng, 0.34, 800, 5000, 0.25)
    place(out, _clack(rng, 900, decay=90), 0.0, 0.35)              # (a plastic tap)
    return out


def loot_food():
    """A tin: a hollow clunk with a little ring."""
    rng = np.random.default_rng(3203)
    out = np.zeros(n_of(0.35))
    can = partials(n_of(0.3), [610, 1430, 2310, 3350], [22, 30, 42, 55], [1, 0.6, 0.35, 0.2], rng)
    place(out, norm(can), 0.0, 0.55)
    place(out, norm(thud(0.15, 200, 120, 50, 35, rng, 0.4, 1200)), 0.0, 0.5)
    place(out, _rustle(rng, 0.15, 600, 3000), 0.04, 0.15)
    return out


def loot_drink():
    """A plastic bottle: a tap, and the water sloshing inside."""
    rng = np.random.default_rng(3204)
    n = n_of(0.45)
    t = times(n)
    out = np.zeros(n)
    place(out, _clack(rng, 700, decay=80), 0.0, 0.4)
    slosh = band(rng.uniform(-1, 1, n), 200, 1400) * swell(n, 0.2, 1.2) * (0.5 + 0.5 * np.sin(2 * np.pi * 6.5 * t) ** 2)
    out += 0.55 * norm(slosh)
    bubbles(out, rng, 6, 0.03, 0.25, 250, 700, 0.25)
    return out


def loot_key():
    """Keys or tags on a ring: a short jingle."""
    rng = np.random.default_rng(3206)
    out = np.zeros(n_of(0.4))
    for k in range(5):
        f = rng.uniform(3800, 6500)
        clink = partials(n_of(0.15), [f, f * 1.83, f * 2.6], [45, 65, 90], [1, 0.4, 0.2], rng)
        place(out, norm(clink), 0.02 * k ** 1.3 + rng.uniform(0, 0.03), rng.uniform(0.2, 0.4))
    return out


def loot_gear():
    """Armour, a helmet or a bag: heavy cloth and straps, a buckle."""
    rng = np.random.default_rng(3207)
    out = np.zeros(n_of(0.5))
    place(out, _rustle(rng, 0.42, 250, 2500, 0.3), 0.0, 0.6)
    place(out, norm(thud(0.25, 130, 70, 30, 18, rng, 0.5, 900)), 0.05, 0.6)
    place(out, _clack(rng, 2100, decay=80), 0.16, 0.25)
    return out


def loot_part():
    """A gun part, a chip or scrap: a small hard click."""
    rng = np.random.default_rng(3208)
    out = np.zeros(n_of(0.25))
    place(out, _clack(rng, 1650, decay=85), 0.0, 0.55)
    place(out, _clack(rng, 2400, decay=110), 0.045, 0.3)
    place(out, norm(thud(0.1, 240, 160, 60, 45, rng, 0.4, 1800)), 0.0, 0.3)
    return out


def loot_paper():
    rng = np.random.default_rng(3209)
    n = n_of(0.36)
    out = 0.6 * _rustle(rng, 0.36, 1200, 7000, 0.2)
    out += 0.4 * norm(crackle(n, rng, 500, 1500, 6000)) * swell(n, 0.25, 0.7)
    return out


def loot_generic():
    rng = np.random.default_rng(3210)
    out = np.zeros(n_of(0.3))
    place(out, norm(thud(0.22, 160, 90, 40, 25, rng, 0.5, 1100)), 0.0, 0.6)
    place(out, _rustle(rng, 0.2, 400, 2500, 0.3), 0.01, 0.3)
    return out


def drop():
    """Something let go onto the ground: a dull thud, a scuff."""
    rng = np.random.default_rng(3211)
    out = np.zeros(n_of(0.45))
    place(out, _rustle(rng, 0.12, 400, 2500, 0.5), 0.0, 0.25)
    place(out, norm(thud(0.35, 120, 55, 25, 14, rng, 0.6, 700, 30)), 0.08, 0.8)
    place(out, norm(thud(0.15, 150, 90, 40, 30, rng, 0.4, 900)), 0.2, 0.2)    # (a little bounce)
    return out


def pouch():
    """Getting a med out: a velcro rip and a rustle (was the mag-out click)."""
    rng = np.random.default_rng(3212)
    n = n_of(0.4)
    t = times(n)
    rip = crackle(n_of(0.22), rng, 6000, 900, 7000) * swell(n_of(0.22), 0.15, 0.6)
    out = np.zeros(n)
    place(out, norm(rip), 0.0, 0.6)
    place(out, _rustle(rng, 0.3, 500, 3500, 0.3), 0.12, 0.4)
    return out * (0.7 + 0.3 * np.cos(2 * np.pi * 3 * t))


# --- 3. The knife ------------------------------------------------------------------------------------------------

def knife_swing(variant):
    rng = np.random.default_rng(3300 + variant)
    n = n_of(0.3)
    lo, hi = (380, 2600) if variant == 0 else (450, 2200)
    whoosh = sweep(rng.uniform(-1, 1, n), lo, hi, 2.2, curve=lambda u: np.sin(np.pi * u) ** 1.5) * swell(n, 0.45, 1.6)
    air = band(rng.uniform(-1, 1, n), 150, 700) * swell(n, 0.5, 2.0)
    return norm(whoosh) + 0.35 * norm(air)


def knife_stab():
    """Into someone: a dull wet thud and a tear of cloth (not the gun's hit ping)."""
    rng = np.random.default_rng(3310)
    n = n_of(0.34)
    t = times(n)
    out = np.zeros(n)
    place(out, norm(thud(0.3, 130, 60, 35, 20, rng, 0.2)), 0.0, 0.8)
    wet = band(rng.uniform(-1, 1, n), 150, 1300) * env(n, 0.004, 22) * (0.6 + 0.4 * np.sin(2 * np.pi * 37 * t))
    out += 0.55 * norm(wet)
    tear = band(rng.uniform(-1, 1, n_of(0.08)), 1800, 6000) * swell(n_of(0.08), 0.2)
    place(out, norm(tear), 0.0, 0.25)
    return out


def knife_hit(hard):
    """The blade on a wall: metal and stone ring with a scrape; wood and dirt a dull chunk."""
    rng = np.random.default_rng(3320 + int(hard))
    n = n_of(0.4 if hard else 0.28)
    out = np.zeros(n)
    if hard:
        ring = partials(n, [2150, 3380, 5240, 7900], [22, 30, 45, 70], [1, 0.7, 0.45, 0.25], rng)
        scrape = band(rng.uniform(-1, 1, n_of(0.14)), 2500, 7000) * swell(n_of(0.14), 0.1, 0.8)
        out += 0.5 * norm(ring)
        place(out, norm(scrape), 0.01, 0.4)
        place(out, norm(thud(0.08, 400, 250, 60, 60, rng, 0.8, 4000)), 0.0, 0.5)
    else:
        wood = partials(n, [310, 720, 1180], [35, 45, 60], [1, 0.5, 0.25], rng)
        out += 0.6 * norm(wood)
        place(out, norm(thud(0.2, 220, 120, 50, 35, rng, 0.7, 1800)), 0.0, 0.7)
    return out


# --- 4. Using things ---------------------------------------------------------------------------------------------

def _glug(rng, f):
    n = n_of(0.3)
    t = times(n)
    tone = bubble(f, 0.3, 16, 1.4)
    gurgle = band(rng.uniform(-1, 1, n), 120, 900, order=4) * env(n, 0.01, 18)
    return norm(tone) * 0.8 + norm(gurgle) * 0.35 * (0.6 + 0.4 * np.sin(2 * np.pi * 30 * t))


def _chew(rng, count, start, gap):
    out = np.zeros(n_of(start + gap * count + 0.3))
    for k in range(count):
        n = n_of(0.16)
        crunch = band(rng.uniform(-1, 1, n), 200, 1800) * swell(n, 0.25, 1.0) * (0.5 + 0.5 * (rng.random(n) < 0.08))
        mouth = thud(0.16, 110, 80, 20, 25, rng, 0.0)
        place(out, norm(crunch) * 0.6 + norm(mouth) * 0.25, start + gap * k + rng.uniform(0, 0.04), rng.uniform(0.6, 1.0))
    return out


def drink_water():
    """The cap cracked, then three glugs."""
    rng = np.random.default_rng(3400)
    out = np.zeros(n_of(1.6))
    for k in range(7):                                     # the seal's little ratchet
        tick = band(rng.uniform(-1, 1, n_of(0.02)), 1800, 6000) * env(n_of(0.02), 0.0005, 260)
        place(out, norm(tick), 0.01 + 0.022 * k + rng.uniform(0, 0.006), 0.35)
    place(out, _clack(rng, 900, decay=90), 0.2, 0.3)
    for k, f in enumerate((260, 300, 280)):
        place(out, _glug(rng, f), 0.5 + 0.28 * k, 0.9)
    place(out, _rustle(rng, 0.2, 400, 2000), 1.32, 0.15)  # (a breath out)
    return out


def eat_can():
    """Beans: the tin's ring pull, a spoon scraping, chewing."""
    rng = np.random.default_rng(3401)
    out = np.zeros(n_of(1.9))
    place(out, _clack(rng, 1900, decay=60), 0.0, 0.5)
    rip = band(rng.uniform(-1, 1, n_of(0.18)), 1500, 6000) * swell(n_of(0.18), 0.6) * (0.6 + 0.4 * rng.random(n_of(0.18)))
    place(out, norm(rip), 0.04, 0.35)
    can = partials(n_of(0.3), [610, 1430, 2310], [20, 28, 40], [1, 0.5, 0.3], rng)
    place(out, norm(can), 0.22, 0.4)
    for k in range(2):                                     # the spoon
        scrape = sweep(rng.uniform(-1, 1, n_of(0.16)), 2200, 3200, 3.0) * swell(n_of(0.16), 0.3)
        place(out, norm(scrape), 0.45 + 0.2 * k, 0.3)
    place(out, _chew(rng, 4, 0.0, 0.2), 0.9, 0.8)
    return out


def eat_ration():
    """A ration pack: the wrapper torn, then chewing."""
    rng = np.random.default_rng(3402)
    out = np.zeros(n_of(1.7))
    n = n_of(0.35)
    tear = band(rng.uniform(-1, 1, n), 1200, 8000) * swell(n, 0.7, 0.7) * (0.5 + 0.5 * rng.random(n))
    place(out, norm(tear) * 0.6 + 0.4 * norm(crackle(n, rng, 1500, 1500, 7000)), 0.0, 0.6)
    place(out, 0.5 * norm(crackle(n_of(0.3), rng, 600, 1500, 6000)), 0.4, 0.4)
    place(out, _chew(rng, 4, 0.0, 0.19), 0.7, 0.8)
    return out


def med_supplies():
    """Med parts: a bag rummaged, a syringe cap popped."""
    rng = np.random.default_rng(3403)
    n = n_of(1.0)
    out = 0.45 * norm(crackle(n, rng, 700, 2000, 8000)) * swell(n, 0.3)
    place(out, _rustle(rng, 0.6, 600, 4000), 0.0, 0.4)
    place(out, _clack(rng, 1300, decay=110), 0.62, 0.5)
    place(out, _clack(rng, 2500, decay=140), 0.74, 0.3)
    return out


def trauma_kit():
    """The trauma kit: a zip run open, tape torn off, a tourniquet's buckle snapped shut."""
    rng = np.random.default_rng(3404)
    out = np.zeros(n_of(2.4))
    at, gap = 0.0, 0.03                                   # the zip: ticks that speed up
    while at < 0.55:
        tick = band(rng.uniform(-1, 1, n_of(0.015)), 1500, 6000) * env(n_of(0.015), 0.0005, 300)
        place(out, norm(tick), at, 0.35 + 0.15 * rng.random())
        at += gap
        gap = max(0.009, gap * 0.92)
    place(out, _rustle(rng, 0.5, 300, 2500), 0.55, 0.45)
    n = n_of(0.45)                                        # the tape
    t = times(n)
    tape = band(rng.uniform(-1, 1, n), 700, 6000) * swell(n, 0.15, 0.6) * (0.5 + 0.5 * np.abs(np.sin(2 * np.pi * 45 * t)))
    place(out, norm(tape), 1.05, 0.6)
    place(out, _rustle(rng, 0.35, 500, 3000), 1.55, 0.3)
    place(out, _clack(rng, 1400, decay=70), 1.95, 0.55)   # (the buckle)
    place(out, _clack(rng, 2100, decay=90), 2.0, 0.3)
    return out


# --- 5. A body falling -------------------------------------------------------------------------------------------

def body_fall():
    rng = np.random.default_rng(3500)
    out = np.zeros(n_of(0.9))
    place(out, _rustle(rng, 0.2, 300, 2500, 0.6), 0.0, 0.25)
    place(out, norm(thud(0.5, 110, 42, 18, 9, rng, 0.5, 600, 20)), 0.06, 0.9)     # (the body)
    place(out, norm(thud(0.35, 95, 45, 25, 12, rng, 0.4, 600, 25)), 0.22, 0.5)    # (the rest of it settling)
    for k in range(3):                                                               # (kit rattling)
        place(out, _clack(rng, rng.uniform(1100, 2200), decay=70), 0.08 + 0.05 * k + rng.uniform(0, 0.03), 0.18)
    return out


# --- 6. Ladders --------------------------------------------------------------------------------------------------

def rung(variant):
    """A boot on a rung: a knock with a little metal ring, each a bit different (rung.wav stays the first)."""
    rng = np.random.default_rng(3600 + variant)
    f = (1180, 1340)[variant]
    out = np.zeros(n_of(0.2))
    place(out, norm(thud(0.18, 210 - 15 * variant, 140, 60, 45, rng, 0.3, 1500, 80)), 0.0, 0.8)
    place(out, norm(partials(n_of(0.2), [f, f * 2.4], [30, 45], [1, 0.4], rng)), 0.0, 0.22)
    return out


def ladder_grab():
    """Hands onto the rails: a glove slap, the ladder ringing, boots finding a rung."""
    rng = np.random.default_rng(3610)
    out = np.zeros(n_of(0.55))
    slap = band(rng.uniform(-1, 1, n_of(0.05)), 500, 4000) * env(n_of(0.05), 0.001, 90)
    place(out, norm(slap), 0.0, 0.5)
    ring = partials(n_of(0.5), [540, 1310, 2260, 3420], [12, 18, 26, 40], [1, 0.6, 0.35, 0.2], rng)
    place(out, norm(ring), 0.003, 0.35)
    place(out, norm(thud(0.2, 200, 130, 60, 40, rng, 0.4, 1500)), 0.14, 0.6)
    return out


def ladder_off():
    """Letting go: the rail's ring dying away, boots onto the floor."""
    rng = np.random.default_rng(3611)
    out = np.zeros(n_of(0.5))
    ring = partials(n_of(0.4), [560, 1290, 2310], [16, 24, 34], [1, 0.5, 0.3], rng)
    place(out, norm(ring), 0.0, 0.22)
    place(out, _rustle(rng, 0.15, 400, 2500), 0.0, 0.2)
    place(out, norm(thud(0.3, 150, 60, 30, 18, rng, 0.5, 800)), 0.1, 0.8)
    return out


# --- 7. The Reaper -----------------------------------------------------------------------------------------------

def shot_reaper():
    """Site Zero's rifle: a tighter, harder crack than the Hound's, a deeper punch, and a short metallic ring from
    its muzzle brake. Same length and loudness class as shot.wav (RMS-matched below)."""
    rng = np.random.default_rng(3700)
    n = n_of(0.5)
    t = times(n)
    crack = band(rng.uniform(-1, 1, n), 900, 9000) * np.exp(-t * 34)
    freq = 46 + 130 * np.exp(-t * 30)
    thump = np.sin(2 * np.pi * np.cumsum(freq) / SR) * np.exp(-t * 11)
    body = band(rng.uniform(-1, 1, n), 150, 1200) * np.exp(-t * 16)
    ring = partials(n, [1870, 2930, 4410], [9, 13, 19], [1, 0.6, 0.3], rng) * np.minimum(1, t / 0.004)
    tail = band(rng.uniform(-1, 1, n), 200, 2500) * np.exp(-t * 6) * np.minimum(1, t / 0.02)
    snap = band(rng.uniform(-1, 1, n), 3000, 10000) * np.exp(-t * 400)
    x = 1.2 * norm(crack) + 0.8 * norm(snap) + 1.3 * norm(thump) + 0.6 * norm(body) + 0.3 * norm(ring) + 0.2 * norm(tail)
    x = np.tanh(x * 2.2)
    return x


def market():
    """The safe haven's market (0.40.80, the expedition's ending): a crowd murmuring, no words to make out: twenty
    voices each humming syllables through a mouth's shapes, far off and soft, a clink of crockery here and there.
    A seamless 9 s loop (everything is laid round a circle)."""
    rng = np.random.default_rng(6500)
    total = n_of(9.0)
    out = np.zeros(total)

    def lay(x, at, gain):
        np.add.at(out, (n_of(at) + np.arange(len(x))) % total, x * gain)
    vowels = ((700, 1150), (420, 1900), (330, 2250), (480, 850), (560, 1500))
    for _ in range(20):
        pitch, near = rng.uniform(95, 215), rng.uniform(0.25, 1.0) ** 2
        at = rng.uniform(0, 9)
        said = 0.0
        while said < 9.0 * rng.uniform(0.45, 0.7):
            for _ in range(int(rng.integers(3, 10))):               # (a phrase: syllables falling at its end)
                sec = rng.uniform(0.11, 0.24)
                n = n_of(sec)
                f0 = pitch * rng.uniform(0.9, 1.14) * np.linspace(1.03, 0.95, n)
                phase = np.cumsum(f0) / SR
                buzz = sum(np.sin(2 * np.pi * k * phase) / k for k in range(1, 16))
                buzz = buzz + rng.uniform(-1, 1, n) * 0.12
                f1, f2 = vowels[int(rng.integers(len(vowels)))]
                voiced = band(buzz, f1 * 0.75, f1 * 1.3) + 0.45 * band(buzz, f2 * 0.85, f2 * 1.15)
                lay(voiced * np.sin(np.pi * np.arange(n) / n) ** 1.3, at, near)
                at, said = at + sec * rng.uniform(0.85, 1.2), said + sec
            gap = rng.uniform(0.3, 1.4)
            at, said = at + gap, said + gap * 0.5
    out /= np.max(np.abs(out))
    for _ in range(7):
        n = n_of(0.35)
        clink = partials(n, [rng.uniform(2300, 3400), rng.uniform(4300, 5600)], [22, 34], [1, 0.5], rng)
        lay(norm(clink), rng.uniform(0, 9), rng.uniform(0.04, 0.1))
    soft = np.fft.rfft(out)                                         # (across the street: the top end rolled off)
    f = np.fft.rfftfreq(total, 1 / SR)
    return np.fft.irfft(soft / np.sqrt(1 + (f / 2200) ** 4), total)


def rms(x):
    return float(np.sqrt(np.mean(np.square(x))))


def read_wav(name):
    with wave.open(str(OUT / name), "rb") as w:
        return np.frombuffer(w.readframes(w.getnframes()), dtype="<i2") / 32768.0


def main():
    write("world/splash_big.wav", splash(True))
    write("world/splash_small.wav", splash(False))
    for v in range(3):
        write(f"world/swim{v + 1}.wav", swim_stroke(v))
    write("world/water_out.wav", water_out())
    write("world/impact_water.wav", impact_water())
    for name, fn in (("weapon", loot_weapon), ("ammo", loot_ammo), ("med", loot_med), ("food", loot_food),
                     ("drink", loot_drink), ("key", loot_key), ("gear", loot_gear),
                     ("part", loot_part), ("paper", loot_paper), ("generic", loot_generic)):
        write(f"items/loot_{name}.wav", fn())
    write("items/drop.wav", drop())
    write("items/pouch.wav", pouch())
    write("items/knife_swing1.wav", knife_swing(0))
    write("items/knife_swing2.wav", knife_swing(1))
    write("items/knife_stab.wav", knife_stab())
    write("items/knife_hit_hard.wav", knife_hit(True))
    write("items/knife_hit_soft.wav", knife_hit(False))
    write("items/drink_water.wav", drink_water())
    write("items/eat_can.wav", eat_can())
    write("items/eat_ration.wav", eat_ration())
    write("items/med_supplies.wav", med_supplies())
    write("items/trauma_kit.wav", trauma_kit())
    write("world/body_fall.wav", body_fall())
    write("world/rung2.wav", rung(0))
    write("world/rung3.wav", rung(1))
    write("world/ladder_grab.wav", ladder_grab())
    write("world/ladder_off.wav", ladder_off())
    write("world/market.wav", market(), loop=True)
    # The Reaper at the Hound's loudness: its RMS matched to shot.wav's (then peak-limited).
    reaper = shot_reaper()
    hound = read_wav("shot.wav")
    reaper = reaper * (rms(hound) / rms(reaper))
    write("shot_reaper.wav", reaper, peak=min(0.95, float(np.max(np.abs(reaper)))))


if __name__ == "__main__":
    main()
