"""The game's music (sound polish, owner-approved 2026-12): original, made here from scratch, no samples.

  audio/music/title.ogg          the title/menu theme: moody, gritty, a bit melancholic, military (D minor, 70 bpm).
                                 A seamless loop.
  audio/music/hideout.ogg        the hideout's bed: quiet slow strings and a felt piano, no drums. A seamless loop.
  audio/music/sting_raid.ogg     a raid starting: short and tense.
  audio/music/sting_extract.ogg  you made it out.
  audio/music/sting_death.ogg    killed or missing in action.
  audio/music/expedition.ogg     the expedition's ending, written to its shots (scripts/expedition_cutscene.gd SHOTS).

Loops are rendered round a circle (notes and the reverb's tail that run past the end come back in at the start), so
the last sample leads straight into the first. Instruments are wavetable strings and horn (band-limited, brightness
following the envelope), a felt piano, timpani, a field snare and a low boom, through a convolution hall and a
little tape grit. Written as 32 kHz stereo Ogg Vorbis (ffmpeg with libvorbis) to stay small for the web build.

Since 0.43 this makes only sting_raid and sting_death; tools/make_band_music.py plays the rest with other instruments.

Run from the repo root:  python3 tools/make_music.py
"""
import subprocess
import tempfile
import wave
from pathlib import Path

import numpy as np

SR = 32000
OUT = Path(__file__).resolve().parent.parent / "audio" / "music"
TABLE = 2048


def hz(midi):
    return 440.0 * 2 ** ((midi - 69) / 12)


def n_of(seconds):
    return int(round(SR * seconds))


def times(n):
    return np.arange(n) / SR


class Track:
    """A stereo buffer. `loop`: anything placed past the end wraps round to the start."""

    def __init__(self, seconds, loop):
        self.n = n_of(seconds)
        self.loop = loop
        self.buf = np.zeros((2, self.n + (0 if loop else n_of(8.0))))

    def add(self, mono, at, gain=1.0, pan=0.0, width=0.0):
        """Mono `mono` at `at` seconds, panned -1..1; `width` > 0 delays one side a little (a wider sound)."""
        start = n_of(at)
        angle = (pan + 1) * np.pi / 4
        sides = (np.cos(angle) * gain, np.sin(angle) * gain)
        for ch, g in enumerate(sides):
            shift = n_of(width * 0.012) if (width > 0 and ch == 1) else 0
            idx = start + shift + np.arange(len(mono))
            if self.loop:
                np.add.at(self.buf[ch], idx % self.n, mono * g)
            else:
                keep = idx < self.buf.shape[1]
                self.buf[ch, idx[keep]] += mono[keep] * g


def smooth_env(n, attack, release, hold_n):
    """Rises over `attack` s (a sine curve), holds, then falls over `release` s from `hold_n` samples on."""
    t = times(n)
    a = np.sin(0.5 * np.pi * np.clip(t / max(attack, 1e-4), 0, 1)) ** 2
    rel = np.clip((np.arange(n) - hold_n) / max(n_of(release), 1), 0, 1)
    return a * np.cos(0.5 * np.pi * rel) ** 2


def table(amps):
    ph = np.arange(TABLE) / TABLE * 2 * np.pi
    rng = np.random.default_rng(len(amps))
    out = np.zeros(TABLE)
    for k, a in enumerate(amps, start=1):
        if a:
            out += a * np.sin(k * ph + rng.uniform(0, 2 * np.pi))
    return out / (np.max(np.abs(out)) or 1)


def lookup(tab, cycles):
    pos = (cycles % 1.0) * TABLE
    i = pos.astype(np.int64)
    frac = pos - i
    return tab[i] * (1 - frac) + tab[(i + 1) % TABLE] * frac


def saw_amps(freq, cutoff, slope=4):
    top = int(min(60, (SR * 0.45) / freq))
    return [(1 / k) / np.sqrt(1 + (k * freq / cutoff) ** slope) for k in range(1, top + 1)]


def strings(midi, seconds, rng, attack=1.0, release=1.6, dark=700, bright=2200, voices=3, cents=9, vib=0.0025):
    """An ensemble note: detuned band-limited saws, darker at the start and the end (brightness follows the level)."""
    f = hz(midi)
    n = n_of(seconds + release)
    e = smooth_env(n, attack, release, n_of(seconds))
    t = times(n)
    lo, hi = table(saw_amps(f, dark)), table(saw_amps(f, bright))
    out = np.zeros(n)
    for v in range(voices):
        detune = 2 ** (((v - (voices - 1) / 2) * cents / max(1, voices - 1) * 2) / 1200)
        wobble = 1 + vib * np.sin(2 * np.pi * rng.uniform(4.5, 5.5) * t + rng.uniform(0, 6)) * np.clip(t / 1.2, 0, 1)
        cyc = np.cumsum(f * detune * wobble) / SR + rng.uniform(0, 1)
        out += lookup(lo, cyc) * (1 - e) + lookup(hi, cyc) * e
    return out * e / voices


def horn(midi, seconds, rng, attack=0.12, release=0.5):
    """A muted brass line: a few strong low harmonics, a brighter edge as it swells, vibrato coming in late."""
    f = hz(midi)
    n = n_of(seconds + release)
    e = smooth_env(n, attack, release, n_of(seconds))
    swell = e * (0.75 + 0.25 * np.clip(times(n) / max(seconds, 0.1), 0, 1))
    t = times(n)
    formant = lambda k, c: np.exp(-((k * f - 520) / 900) ** 2) * 0.6 + 1 / k ** (1.6 if c else 2.6)
    top = int(min(30, SR * 0.4 / f))
    lo = table([formant(k, False) / np.sqrt(1 + (k * f / 900) ** 4) for k in range(1, top + 1)])
    hi = table([formant(k, True) / np.sqrt(1 + (k * f / 2600) ** 4) for k in range(1, top + 1)])
    vib = 1 + 0.004 * np.sin(2 * np.pi * 5.2 * t) * np.clip((t - 0.35) / 0.6, 0, 1)
    cyc = np.cumsum(f * vib) / SR
    breath = np.convolve(rng.uniform(-1, 1, n), np.ones(6) / 6, "same") * 0.03
    return (lookup(lo, cyc) * (1 - swell) + lookup(hi, cyc) * swell + breath) * e


def piano(midi, rng, seconds=3.5, soft=0.6):
    """A felt piano: slightly stretched partials, the high ones dying first, a soft hammer thump."""
    f = hz(midi)
    n = n_of(seconds)
    t = times(n)
    out = np.zeros(n)
    for k in range(1, 9):
        fk = f * k * np.sqrt(1 + 0.0004 * k * k)
        if fk > SR * 0.45:
            break
        amp = (soft ** (k - 1)) / k
        out += amp * np.sin(2 * np.pi * fk * t + rng.uniform(0, 6)) * np.exp(-t * (0.9 + 0.7 * k) * (f / 260) ** 0.3)
    thump = np.convolve(rng.uniform(-1, 1, n_of(0.03)), np.ones(12) / 12, "same") * np.exp(-times(n_of(0.03)) * 120)
    out[: len(thump)] += thump * 0.4
    a = np.clip(t / 0.004, 0, 1)
    tail = np.clip((seconds - t) / 0.3, 0, 1)
    return out * a * tail


def timpani(midi, rng, seconds=3.0, hard=0.5):
    f = hz(midi)
    n = n_of(seconds)
    t = times(n)
    bend = 1 + 0.02 * np.exp(-t * 8)
    out = np.zeros(n)
    for ratio, amp, dec in ((1.0, 1.0, 1.8), (1.5, 0.5, 2.6), (1.98, 0.35, 3.2), (2.44, 0.2, 4.5), (2.9, 0.12, 6)):
        out += amp * np.sin(2 * np.pi * np.cumsum(f * ratio * bend) / SR) * np.exp(-t * dec)
    hit = np.convolve(rng.uniform(-1, 1, n_of(0.08)), np.ones(5) / 5, "same") * np.exp(-times(n_of(0.08)) * 60)
    out[: len(hit)] += hit * hard
    return out * np.clip(t / 0.002, 0, 1)


def boom(rng, seconds=3.0, f0=62, f1=34):
    """A low cinematic hit: a falling sub sine and a dark thump of noise."""
    n = n_of(seconds)
    t = times(n)
    freq = f1 + (f0 - f1) * np.exp(-t * 6)
    body = np.sin(2 * np.pi * np.cumsum(freq) / SR) * np.exp(-t * 1.6)
    dirt = np.convolve(rng.uniform(-1, 1, n), np.ones(40) / 40, "same") * np.exp(-t * 9) * 3
    return (body + dirt) * np.clip(t / 0.003, 0, 1)


def snare(rng, velocity=1.0, seconds=0.5):
    """A field snare, a little loose: the skin's tone, the wires' rattle."""
    n = n_of(seconds)
    t = times(n)
    tone = (np.sin(2 * np.pi * 185 * t) + 0.5 * np.sin(2 * np.pi * 330 * t)) * np.exp(-t * 28)
    wires = rng.uniform(-1, 1, n)
    wires = wires - np.convolve(wires, np.ones(4) / 4, "same")           # (high-passed)
    wires = np.convolve(wires, np.ones(2) / 2, "same") * np.exp(-t * (16 - 4 * velocity))
    return (0.6 * tone + 0.9 * wires) * velocity * np.clip(t / 0.001, 0, 1)


def roll(track, rng, start, seconds, rate, v0, v1, pan=0.15, gain=1.0):
    """A snare roll (`rate` strokes a second) swelling from `v0` to `v1`."""
    k = 0
    while k / rate < seconds:
        u = k / max(1, rate * seconds)
        v = v0 + (v1 - v0) * u
        track.add(snare(rng, v * rng.uniform(0.85, 1.0), 0.25), start + k / rate + rng.uniform(0, 0.006), gain, pan)
        k += 1


def hall(n, seconds, rng, rt_low=3.2, rt_mid=2.3, rt_high=1.2):
    """A stereo hall's impulse: decaying noise, the highs dying first, a short pre-delay and a few early echoes."""
    m = n_of(seconds)
    t = times(m)
    irs = []
    for ch in range(2):
        noise = rng.normal(0, 1, m)
        spec = np.fft.rfft(noise)
        freqs = np.fft.rfftfreq(m, 1 / SR)
        lo = np.fft.irfft(spec * (freqs < 600), m) * np.exp(-t * 6.9 / rt_low)
        mid = np.fft.irfft(spec * ((freqs >= 600) & (freqs < 3000)), m) * np.exp(-t * 6.9 / rt_mid)
        high = np.fft.irfft(spec * (freqs >= 3000), m) * np.exp(-t * 6.9 / rt_high)
        ir = (lo + 0.8 * mid + 0.35 * high) * np.clip((t - 0.02) / 0.03, 0, 1)
        for d, g in ((0.011, 0.5), (0.019, 0.35), (0.027 + 0.004 * ch, 0.3)):
            ir[n_of(d)] += g * 8
        irs.append(ir / np.sqrt(np.sum(ir ** 2)))
    return irs


def reverb(track, rng, wet=0.3, seconds=4.0, **kw):
    buf = track.buf
    size = buf.shape[1]
    irs = hall(size, min(seconds, size / SR), rng, **kw)
    out = np.zeros_like(buf)
    for ch in range(2):
        if track.loop:
            spec = np.fft.rfft(buf[ch]) * np.fft.rfft(irs[ch], size)          # (a circle: the tail wraps)
            out[ch] = np.fft.irfft(spec, size)
        else:
            m = size + len(irs[ch])
            out[ch] = np.fft.irfft(np.fft.rfft(buf[ch], m) * np.fft.rfft(irs[ch], m), m)[:size]
    track.buf = buf * (1 - wet * 0.5) + out * wet


def master(track, rng, rms_db, grit=0.0, cut=9000):
    buf = track.buf
    if grit > 0:                                    # tape hiss, a little warmth
        hiss = rng.normal(0, 1, buf.shape)
        buf = buf + grit * np.cumsum(hiss, axis=1) * 0.0 + grit * hiss * 0.02
    # A gentle low cut (rumble) and high roll-off (the old-tape top end).
    for ch in range(2):
        spec = np.fft.rfft(buf[ch])
        freqs = np.fft.rfftfreq(buf.shape[1], 1 / SR)
        gain = 1 / np.sqrt(1 + (cut / np.maximum(freqs, 1)) ** -4) / np.sqrt(1 + (28 / np.maximum(freqs, 1)) ** 4)
        buf[ch] = np.fft.irfft(spec * gain, buf.shape[1])
    rms = np.sqrt(np.mean(buf[:, : track.n] ** 2))
    buf = buf * (10 ** (rms_db / 20) / max(rms, 1e-9))
    buf = np.tanh(buf * 1.4) / 1.4                  # (soft saturation, the grit)
    peak = np.max(np.abs(buf))
    if peak > 0.89:
        buf *= 0.89 / peak
    track.buf = buf


def finish(track, name, quality, fade_out=0.0):
    buf = track.buf[:, : track.n] if track.loop else track.buf
    if not track.loop:
        # Trim the silence after the tail, fade the last bit.
        level = np.max(np.abs(buf), axis=0)
        last = int(np.nonzero(level > 0.0015)[0][-1]) if np.any(level > 0.0015) else buf.shape[1]
        buf = buf[:, : min(buf.shape[1], last + n_of(0.1))]
        fade = min(buf.shape[1], n_of(max(fade_out, 0.3)))
        buf[:, -fade:] *= np.linspace(1, 0, fade) ** 2
        buf[:, : n_of(0.003)] *= np.linspace(0, 1, n_of(0.003))
    OUT.mkdir(parents=True, exist_ok=True)
    with tempfile.TemporaryDirectory() as tmp:
        wav_path = Path(tmp) / "x.wav"
        with wave.open(str(wav_path), "wb") as w:
            w.setnchannels(2)
            w.setsampwidth(2)
            w.setframerate(SR)
            w.writeframes((np.clip(buf.T, -1, 1) * 32767).astype("<i2").tobytes())
        subprocess.run(["ffmpeg", "-y", "-loglevel", "error", "-i", str(wav_path), "-c:a", "libvorbis",
                        "-q:a", str(quality), "-map_metadata", "-1", str(OUT / name)], check=True)
    print(f"{name}: {buf.shape[1] / SR:.1f} s, {(OUT / name).stat().st_size / 1024:.0f} KB")


# --- The title theme ---------------------------------------------------------------------------------------------

BPM = 70
BEAT = 60 / BPM
BAR = 4 * BEAT
# (bass, [pad notes]) a bar each. A: the slow build; B: the horn's tune.
CHORDS = [
    (38, [50, 57, 65]), (36, [50, 57, 65]), (34, [50, 58, 65]), (34, [50, 58, 65]),       # Dm  Dm/C  Bb  Bb
    (31, [50, 58, 67]), (31, [50, 58, 67]), (33, [50, 57, 64]), (33, [49, 57, 64]),       # Gm  Gm    Asus A
    (38, [50, 57, 65]), (41, [48, 57, 65]), (36, [48, 55, 64]), (31, [50, 58, 67]),       # Dm  F     C    Gm
    (34, [50, 58, 65]), (33, [48, 57, 65]), (31, [50, 58, 67]), (33, [49, 57, 64]),       # Bb  F/A   Gm   A
]
# The horn's tune over B: (beat from the start of bar 9, midi, beats long).
TUNE = [(0, 69, 2), (2, 65, 1), (3, 67, 1), (4, 69, 3), (7, 72, 1), (8, 67, 2), (10, 64, 2), (12, 62, 4),
        (16, 65, 2), (18, 62, 1), (19, 65, 1), (20, 69, 2), (22, 67, 1), (23, 65, 1), (24, 67, 2), (26, 70, 1),
        (27, 69, 1), (28, 69, 3.6)]


def title():
    rng = np.random.default_rng(5000)
    tr = Track(BAR * len(CHORDS), loop=True)
    for i, (bass, pad) in enumerate(CHORDS):
        at = i * BAR
        section_b = i >= 8
        # Strings: the chord, a bar long, overlapping the next a little.
        for j, m in enumerate(pad):
            note = strings(m, BAR + 0.25, rng, attack=1.1, release=1.4, dark=600, bright=1700 if section_b else 1300)
            tr.add(note, at - 0.1, 0.16, pan=(j - 1) * 0.5, width=0.5)
        # Cellos and basses an octave apart under it.
        tr.add(strings(bass + 12, BAR + 0.2, rng, attack=0.5, release=1.2, dark=300, bright=900), at, 0.2, -0.1, 0.3)
        tr.add(strings(bass, BAR + 0.2, rng, attack=0.4, release=1.2, dark=200, bright=500, cents=5), at, 0.22, 0.1)
        # The felt piano, alone and high in A, softer under the horn in B.
        top, fifth, third = pad[2] + 12, pad[1] + 12, pad[0] + 12
        for b, m in enumerate((top, fifth, third, fifth)):
            if section_b and b % 2 == 1:
                continue
            tr.add(piano(m, rng, 3.0), at + b * BEAT + rng.uniform(0, 0.015), 0.09 if section_b else 0.13,
                   pan=0.35 - 0.2 * b, width=0.3)
        # Timpani on the root: every other bar in A, every bar in B with a soft answer on beat 3.
        root = bass + 12 if bass < 36 else bass
        if i % 2 == 0 or section_b:
            tr.add(timpani(root, rng, 2.8, 0.6), at, 0.3, -0.2)
        if section_b:
            tr.add(timpani(root, rng, 2.0, 0.3), at + 2 * BEAT, 0.14, -0.2)
        # The field snare: a pick-up roll into bars 5-8, a slow march through B.
        if 4 <= i < 8:
            roll(tr, rng, at + 3 * BEAT, BEAT * 0.9, 14, 0.15, 0.4, gain=0.12)
        if section_b:
            for beat, v in ((0, 0.5), (1.5, 0.25), (2, 0.7), (2.75, 0.3), (3, 0.35)):
                tr.add(snare(rng, v), at + beat * BEAT + rng.uniform(0, 0.008), 0.13, 0.2)
            if i % 4 == 3:
                roll(tr, rng, at + 3 * BEAT, BEAT, 16, 0.2, 0.6, gain=0.12)
    # Low booms where B starts and where the loop comes round.
    tr.add(boom(rng, 3.5), 8 * BAR, 0.45)
    tr.add(boom(rng, 3.5, 55, 30), 0.0, 0.35)
    # The horn's tune (doubled an octave down, softly).
    for beat, m, length in TUNE:
        at = 8 * BAR + beat * BEAT
        tr.add(horn(m, length * BEAT - 0.05, rng), at, 0.2, -0.15, 0.2)
        tr.add(horn(m - 12, length * BEAT - 0.05, rng), at, 0.08, 0.15)
    reverb(tr, rng, wet=0.42, seconds=4.5)
    master(tr, rng, -19.0, grit=0.004, cut=8500)
    finish(tr, "title.ogg", 2)


# --- The hideout's bed -------------------------------------------------------------------------------------------

HIDEOUT_CHORDS = [
    (38, [53, 57, 60, 64]),   # Dm9
    (34, [50, 53, 57, 62]),   # Bbmaj7
    (36, [48, 53, 57, 64]),   # Fmaj7/C
    (31, [50, 53, 58, 62]),   # Gm9 (no root up top)
    (38, [50, 53, 57, 64]),   # Dm9
    (34, [50, 57, 58, 65]),   # Bbmaj7 (open)
    (31, [46, 52, 55, 62]),   # Gm6
    (33, [52, 57, 59, 64]),   # Asus2
]


def hideout():
    rng = np.random.default_rng(5100)
    step = 9.0
    tr = Track(step * len(HIDEOUT_CHORDS), loop=True)
    for i, (bass, pad) in enumerate(HIDEOUT_CHORDS):
        at = i * step
        for j, m in enumerate(pad):
            tr.add(strings(m, step + 1.0, rng, attack=3.0, release=3.5, dark=350, bright=900, cents=7, vib=0.0015),
                   at - 0.5 + 0.15 * j, 0.11, pan=(j - 1.5) * 0.35, width=0.6)
        tr.add(strings(bass, step + 1.0, rng, attack=2.5, release=3.0, dark=180, bright=320, cents=4), at - 0.3, 0.2, 0.0)
        # A few felt piano notes, far apart (chord tones, an octave up).
        for _ in range(int(rng.integers(1, 3))):
            m = int(rng.choice(pad)) + 12
            tr.add(piano(m, rng, 4.0, 0.5), at + rng.uniform(1.0, step - 2.0), 0.07, rng.uniform(-0.5, 0.5), 0.4)
    reverb(tr, rng, wet=0.5, seconds=5.0, rt_low=4.0, rt_mid=3.0, rt_high=1.5)
    master(tr, rng, -23.0, grit=0.002, cut=5000)
    finish(tr, "hideout.ogg", 0)


# --- Stings ------------------------------------------------------------------------------------------------------

def sting_raid():
    """Into the raid: a low hit, strings crawling up in a tight cluster, a snare roll building, a final stab."""
    rng = np.random.default_rng(5200)
    tr = Track(5.5, loop=False)
    tr.add(boom(rng, 3.0), 0.0, 0.5)
    tr.add(timpani(38, rng, 2.5, 0.8), 0.0, 0.45)
    for j, m in enumerate((50, 51, 57, 62, 63)):              # (D, Eb, A, D, Eb: minor seconds rubbing)
        tr.add(strings(m, 2.6, rng, attack=2.4, release=0.25, dark=500, bright=3200, cents=14), 0.15, 0.13,
               pan=(j - 2) * 0.35, width=0.5)
    roll(tr, rng, 1.0, 1.75, 18, 0.1, 0.9, gain=0.16)
    hit = 2.8
    tr.add(boom(rng, 2.5, 70, 36), hit, 0.55)
    tr.add(timpani(38, rng, 2.5, 1.0), hit, 0.5)
    tr.add(snare(rng, 1.0, 0.6), hit, 0.22, 0.15)
    for j, m in enumerate((38, 45, 50, 53, 57)):              # (a short Dm stab, low brass and strings)
        tr.add(horn(m + 12 if m < 45 else m, 0.35, rng, 0.02, 0.6), hit, 0.14, (j - 2) * 0.3)
        tr.add(strings(m, 0.4, rng, attack=0.03, release=1.2, dark=800, bright=2500), hit, 0.1, (2 - j) * 0.3, 0.4)
    reverb(tr, rng, wet=0.45, seconds=3.5)
    master(tr, rng, -17.0, grit=0.003)
    finish(tr, "sting_raid.ogg", 2, 0.8)


def sting_extract():
    """Made it out: a horn calls up to the home note, the strings open into a warm G major (as the end screen's
    chime), a light snare tap and a soft timpani."""
    rng = np.random.default_rng(5300)
    tr = Track(6.5, loop=False)
    tr.add(timpani(43, rng, 3.0, 0.4), 0.0, 0.3)
    tr.add(snare(rng, 0.35), 0.0, 0.12, 0.2)
    for at, m, length in ((0.0, 62, 0.5), (0.5, 67, 0.5), (1.0, 71, 2.6)):
        tr.add(horn(m, length, rng), at, 0.22, -0.1)
        tr.add(horn(m - 12, length, rng), at, 0.08, 0.15)
    for j, m in enumerate((43, 55, 59, 62, 67)):              # Gsus4 resolving to G
        tr.add(strings(m, 1.0, rng, attack=0.6, release=0.3, dark=500, bright=1600), 0.4, 0.12, (j - 2) * 0.3, 0.4)
    for j, m in enumerate((43, 55, 59, 62, 67, 71)):
        tr.add(strings(m, 2.4, rng, attack=0.8, release=1.8, dark=500, bright=1900), 1.0, 0.12, (j - 2.5) * 0.3, 0.5)
    tr.add(piano(79, rng, 3.0), 1.0, 0.1, 0.4)
    tr.add(piano(74, rng, 3.0), 1.35, 0.08, -0.3)
    reverb(tr, rng, wet=0.45, seconds=4.0)
    master(tr, rng, -19.0, grit=0.003)
    finish(tr, "sting_extract.ogg", 2, 1.2)


def sting_death():
    """Killed or missing: a muffled drum, a low drone, D minor sinking to B-flat and back down, a horn falling."""
    rng = np.random.default_rng(5400)
    tr = Track(7.5, loop=False)
    tr.add(boom(rng, 4.0, 50, 28), 0.0, 0.5)
    tr.add(timpani(38, rng, 3.5, 0.3), 0.0, 0.3)
    tr.add(strings(26, 6.0, rng, attack=0.8, release=1.5, dark=150, bright=260, cents=4), 0.0, 0.3)
    for j, m in enumerate((38, 50, 53, 57)):
        tr.add(strings(m, 2.1, rng, attack=0.8, release=0.6, dark=400, bright=1000), 0.1, 0.12, (j - 1.5) * 0.35, 0.5)
    for j, m in enumerate((34, 50, 53, 58)):
        tr.add(strings(m, 1.6, rng, attack=0.5, release=0.6, dark=400, bright=900), 2.2, 0.12, (j - 1.5) * 0.35, 0.5)
    for j, m in enumerate((26, 45, 50, 53)):
        tr.add(strings(m, 2.5, rng, attack=0.6, release=2.0, dark=300, bright=700), 3.8, 0.12, (j - 1.5) * 0.35, 0.5)
    for at, m, length in ((0.6, 69, 1.4), (2.2, 65, 1.4), (3.8, 62, 2.6)):
        tr.add(horn(m, length, rng, 0.25, 0.9), at, 0.17, -0.1, 0.2)
    reverb(tr, rng, wet=0.5, seconds=4.5)
    master(tr, rng, -20.0, grit=0.004, cut=6000)
    finish(tr, "sting_death.ogg", 2, 1.5)


# --- The expedition's ending -------------------------------------------------------------------------------------

def expedition():
    """43 s to the picture: leaving in D minor (0), the splash (8.35), the horn over open water (10.5), the harbour
    opening into D major (16.5), an easy walk through the market (22), the strings lifting off over the lights
    (28.8), and home under the end card (35)."""
    rng = np.random.default_rng(5500)
    tr = Track(43.0, loop=False)
    # (start, seconds, bass, pad, how loud, how bright)
    for at, sec, bass, pad, loud, bright in (
            (0.0, 3.2, 38, (50, 57, 65), 0.10, 900), (3.0, 3.2, 34, (50, 58, 65), 0.12, 1000),
            (6.0, 2.5, 31, (50, 58, 67), 0.14, 1400), (8.35, 2.3, 33, (52, 57, 61), 0.16, 1800),
            (10.5, 3.0, 34, (53, 58, 62, 65), 0.16, 2000), (13.5, 3.0, 36, (52, 55, 60, 67), 0.17, 2200),
            (16.5, 2.8, 38, (54, 57, 62, 69), 0.18, 2500), (19.3, 2.8, 31, (55, 59, 62, 67), 0.16, 2200),
            (22.0, 3.4, 38, (54, 57, 62), 0.07, 1000), (25.4, 3.4, 35, (54, 59, 62), 0.08, 1100),
            (28.8, 3.1, 31, (55, 59, 62, 67, 71), 0.14, 1900), (31.9, 3.2, 33, (55, 57, 61, 64, 69), 0.17, 2300),
            (35.0, 6.0, 38, (54, 57, 62, 66, 69), 0.12, 1300)):
        for j, m in enumerate(pad):
            tr.add(strings(m, sec, rng, attack=0.8, release=1.5, dark=500, bright=bright), at, loud, (j - len(pad) / 2) * 0.32, 0.5)
        tr.add(strings(bass, sec, rng, attack=0.5, release=1.3, dark=200, bright=500, cents=5), at, loud * 1.5, 0.0)
        tr.add(strings(bass + 12, sec, rng, attack=0.5, release=1.3, dark=300, bright=900), at, loud, -0.1, 0.3)
    # leaving: a few low piano notes and a drum far off, a roll into the water
    for at, m in ((0.8, 74), (1.6, 69), (2.4, 65), (3.8, 74), (4.6, 70), (5.4, 65), (6.4, 79), (7.0, 74), (7.6, 70)):
        tr.add(piano(m, rng, 3.0), at, 0.14, rng.uniform(-0.3, 0.3), 0.3)
    for at in (0.0, 3.0, 6.0):
        tr.add(timpani(38, rng, 2.8, 0.4), at, 0.22, -0.2)
    roll(tr, rng, 7.1, 1.2, 14, 0.1, 0.6, gain=0.1)
    tr.add(boom(rng, 3.2), 8.35, 0.45)
    tr.add(timpani(33, rng, 3.0, 0.9), 8.35, 0.38, -0.2)
    # open water: the horn's call, a march under it, climbing to the harbour
    for at, m, length in ((10.5, 65, 0.7), (11.25, 70, 0.7), (12.0, 74, 1.4), (13.5, 72, 0.7), (14.25, 67, 0.7), (15.0, 76, 1.4),
                          (16.5, 78, 1.9), (18.5, 76, 0.7), (19.3, 74, 1.3), (20.7, 71, 1.1)):
        tr.add(horn(m, length, rng), at, 0.2, -0.12, 0.2)
        tr.add(horn(m - 12, length, rng), at, 0.1, 0.15)
    for k in range(8):
        tr.add(timpani((34, 36, 38, 31)[k // 2], rng, 1.8, 0.5), 10.5 + k * 1.5 if k < 4 else 16.5 + (k - 4) * 1.4, 0.24, -0.2)
        for off, v in ((0.0, 0.45), (0.56, 0.2), (0.75, 0.55), (1.12, 0.25)):
            if k < 4:
                tr.add(snare(rng, v), 10.5 + k * 1.5 + off, 0.11, 0.2)
    roll(tr, rng, 15.5, 1.0, 16, 0.15, 0.7, gain=0.12)
    tr.add(boom(rng, 3.0), 16.5, 0.35)
    # the market: a light turning figure on the piano, a tune over it
    beat = 3.4 / 8
    for bar, chord in enumerate(((50, 57, 62, 66), (47, 54, 59, 62))):
        for k in range(8):
            tr.add(piano(chord[(0, 2, 3, 2, 1, 3, 2, 3)[k]] + 12, rng, 1.8, 0.55), 22.0 + bar * 3.4 + k * beat + rng.uniform(0, 0.012),
                   0.13, 0.3 - 0.08 * k, 0.3)
    for at, m in ((22.0, 78), (22.85, 81), (23.7, 83), (24.55, 81), (25.4, 78), (26.25, 76), (27.1, 74), (27.95, 76)):
        tr.add(piano(m, rng, 2.6, 0.5), at, 0.12, -0.25, 0.3)
    # up over the lights: the tune again, everyone on it
    for at, m, length in ((28.8, 74, 0.7), (29.6, 79, 0.7), (30.4, 83, 1.4), (31.9, 81, 1.0), (33.0, 76, 0.8), (33.9, 81, 1.0), (35.0, 78, 3.0)):
        tr.add(horn(m - 12, length, rng), at, 0.15, -0.12, 0.2)
        tr.add(strings(m, length, rng, attack=0.35, release=0.9, dark=900, bright=3000), at, 0.13, 0.15, 0.5)
    for at, m in ((28.8, 43), (31.9, 45), (35.0, 38)):
        tr.add(timpani(m, rng, 3.0, 0.4), at, 0.28, -0.2)
    # home
    for at, m in ((35.0, 74), (35.9, 78), (36.8, 81), (37.7, 86), (39.4, 81), (40.3, 78)):
        tr.add(piano(m, rng, 3.5), at, 0.12, rng.uniform(-0.3, 0.3), 0.3)
    reverb(tr, rng, wet=0.45, seconds=4.5)
    master(tr, rng, -20.0, grit=0.003, cut=9000)
    finish(tr, "expedition.ogg", 1, 2.0)


if __name__ == "__main__":
    # (the other four are played by Bloxov's own bands since 0.43: make_band_music.py, from the tunes here)
    sting_raid()
    sting_death()
