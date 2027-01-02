"""The music Bloxov's own bands play (0.43), picked by the owner by ear (2027-01-01). The tunes, chords, timing and loudness are the old ones
(make_music.py, and the radio and jukebox from make_sounds.py); only who plays them changed:
  Campfire  a steel-string guitar, a harmonica, a few close strings, boots and hands for drums: the title theme, the expedition's ending
  Blocks    soft wooden notes, a round whistle, soft pipes, block knocks: the hideout, making it out, the mess's radio, the jukebox
Going into a raid and dying kept the old orchestra (owner); make_music.py still makes those two.

Needs numpy, scipy and ffmpeg. Recordings: art_source/sounds/recordings (CC0).
Run from the repo root:  python3 tools/make_band_music.py
"""
import wave

import numpy as np
from scipy.signal import butter, lfilter, sosfilt

import bloxov_sound_kit as kit
import make_gun_handling as G
import make_movement as V
import make_music as Mu

SR = Mu.SR
WORLD = Mu.OUT.parent / "world"
hz, n_of, times, env = Mu.hz, Mu.n_of, Mu.times, Mu.smooth_env
old_strings, old_boom = Mu.strings, Mu.boom
SONG_RATE = 16000      # (two small speakers: nothing above 6 kHz in them)


def band(x, lo, hi, order=2):
    return sosfilt(butter(order, [lo, min(hi, SR * .49)], "band", fs=SR, output="sos"), x)


def low(x, top, order=2):
    return sosfilt(butter(order, top, "low", fs=SR, output="sos"), x)


def norm(x):
    return x / (np.abs(x).max() + 1e-9)


def real(x):
    """One of our sounds (48 kHz) at the music's rate."""
    return norm(np.interp(np.arange(0, len(x) - 1, 48000 / SR), np.arange(len(x)), x))


def pluck(f, seconds, rng, ring=3., bright=4000, damp=.3, pick=.18):
    """A string: a pick's worth of noise going round a delay line, losing its top each time round."""
    n = n_of(seconds)
    period = SR / f
    whole = int(period)
    part = period - whole
    pick_noise = np.zeros(n)
    k = min(n, int(period))
    z = rng.uniform(-1, 1, k)
    pick_noise[:k] = z - z.mean()
    at = int(period * pick)
    pick_noise[at:] -= .7 * pick_noise[:n - at].copy()
    pick_noise = low(pick_noise, min(bright, SR * .45), 1)
    loss = .001 ** (1 / (f * ring))
    loop = np.zeros(whole + 3)
    loop[0] = 1
    loop[whole - 1:] -= np.convolve([1 - part, part], [damp / 2, 1 - damp, damp / 2]) * loss
    return norm(lfilter([1], loop, pick_noise)) * np.clip((seconds - times(n)) / .15, 0, 1)


def reed(f, n, rng, hard, wobble=5.5, deep=.004):
    t = times(n)
    ph = np.cumsum(f * (1 + deep * np.sin(2 * np.pi * wobble * t) * np.clip(t / .5, 0, 1))) / SR
    top = int(min(14, SR * .4 / f))
    return norm(np.tanh((1 + hard) * sum(np.sin(2 * np.pi * k * ph + k) / k ** (1.1 if k % 2 else 1.5) for k in range(1, top + 1))))


class Campfire:
    def strings(midi, seconds, rng, attack=1., release=1.6, dark=700, bright=2200, voices=3, cents=9, vib=.0025):
        """Two or three players close by: wooden bodies, a little bow."""
        x = old_strings(midi, seconds, rng, attack, release, dark * 1.2, bright * 1.2, 2, cents * .5, vib * 1.4)
        bow = band(rng.normal(0, 1, len(x)), 900, 3800) * env(len(x), attack, release, n_of(seconds)) * .012
        return .7 * x + .5 * band(x, 230, 330) + .4 * band(x, 420, 620) + .2 * band(x, 1800, 2900) + bow

    def horn(midi, seconds, rng, attack=.12, release=.5):
        """The harmonica, hands opening round it."""
        midi += 12 if midi < 60 else 0
        n = n_of(seconds + .25)
        t = times(n)
        x = reed(hz(midi), n, rng, .4) + .6 * reed(hz(midi) * 1.003, n, rng, .4)
        hand = .5 + .5 * np.sin(2 * np.pi * 4.6 * t - 1.2) * np.clip((t - .3) / .5, 0, 1)
        return .95 * (band(x, 350, 1500) * (1 - .35 * hand) + band(x, 1200, 3600) * .6 * hand) * env(n, .05, .2, n_of(seconds))

    def piano(midi, rng, seconds=3.5, soft=.6):
        """The guitar."""
        x = pluck(hz(midi - 12), seconds, rng, 3.4, 3800, .35)
        return 2.1 * (x + .5 * band(x, 90, 130) + .5 * band(x, 190, 240) + .25 * band(x, 380, 520))

    def timpani(midi, rng, seconds=3., hard=.5):
        """A boot on the ground."""
        return 1.7 * real(kit.mix(.5, (thump(88, 13, .45), 0, 1), (V.boots(0, 26, .7), 0, .5 * hard + .2)))

    def snare(rng, velocity=1., seconds=.5):
        """A hand."""
        return velocity * 1.5 * real(kit.mix(.16, (V.hit("hand-slap", 0, .1, 38, .7 * rng.uniform(.95, 1.05), 200, 5000), 0, 1), (V.boots(1, 40, 1.1), 0, .4)))

    def boom(rng, seconds=3., f0=62, f1=34):
        return old_boom(rng, seconds, f0 * 1.25, f1 * 1.4) * .8


class Blocks:
    def strings(midi, seconds, rng, attack=1., release=1.6, dark=700, bright=2200, voices=3, cents=9, vib=.0025):
        """Soft pipes."""
        n = n_of(seconds + release)
        t = times(n)
        ph = 2 * np.pi * np.cumsum(hz(midi) * (1 + .0015 * np.sin(2 * np.pi * 4.5 * t + rng.uniform(0, 6)))) / SR
        x = np.sin(ph) + .3 * np.sin(2 * ph + 1) + .12 * np.sin(3 * ph) + (.35 * np.sin(4 * ph) if midi < 45 else 0)
        return .55 * x * env(n, attack, release, n_of(seconds))

    def horn(midi, seconds, rng, attack=.12, release=.5):
        """A round whistle."""
        n = n_of(seconds + .3)
        t = times(n)
        bend = 1 + .004 * np.sin(2 * np.pi * 5 * t) * np.clip((t - .3) / .5, 0, 1) - .03 * np.exp(-t * 40)
        ph = 2 * np.pi * np.cumsum(hz(midi) * bend) / SR
        return 1.25 * (.7 * np.sin(ph) + .18 * np.sin(2 * ph) + .05 * band(rng.normal(0, 1, n), 600, 2500)) * env(n, .05, .25, n_of(seconds))

    def piano(midi, rng, seconds=3.5, soft=.6):
        """A wooden block, struck softly."""
        n = n_of(min(seconds, 1.6))
        t = times(n)
        f = hz(midi)
        x = np.sin(2 * np.pi * f * t) * np.exp(-t * 3.6 * (f / 400) ** .5)
        if 3.9 * f < SR * .45:
            x += .25 * np.sin(2 * np.pi * 3.9 * f * t) * np.exp(-t * 22)
        knock = real(G.press(min(700, f), .07, 60))[:n]
        x[:len(knock)] += .35 * knock
        return 1.5 * x * np.clip(t / .002, 0, 1)

    def timpani(midi, rng, seconds=3., hard=.5):
        f = hz(midi + 12)
        return 1.7 * real(kit.mix(.4, (G.press(f, .3, 11), 0, 1), (G.thump(f * .75, 12, .35), 0, .6)))

    def snare(rng, velocity=1., seconds=.5):
        return velocity * 1.5 * real(kit.mix(.12, (G.press(330 * rng.uniform(.97, 1.03), .07, 60), 0, 1), (G.plastic(1.1), 0, .5)))

    def boom(rng, seconds=3., f0=62, f1=34):
        return old_boom(rng, seconds, f0 * 1.4, f1 * 1.7) * .8


def thump(f, decay, seconds):
    return G.thump(f, decay, seconds)


def play(piece, band_):
    """One of make_music.py's pieces, by another band."""
    for name in ("strings", "horn", "piano", "timpani", "snare", "boom"):
        setattr(Mu, name, getattr(band_, name))
    piece()


# --- The two songs in the hideout: eight bars of two seconds, looping ---------------------------------------------

AM, F, C, G7 = (220., 261.6, 329.6), (174.6, 220., 261.6), (130.8, 164.8, 196.), (196., 246.9, 293.7)
RADIO = (AM, F, C, G7), (659.3, 587.3, 523.3, 440., 523.3, 587.3, 523.3, 493.9)
JUKEBOX = ((261.6, 329.6, 392.), AM, F, G7), ((659.3, 784., 659.3, 587.3), (523.3, 587.3, 659.3, 523.3), (523.3, 440., 523.3, 587.3), (587.3, 659.3, 587.3, 493.9))


def ear(x, rate):
    """How loud a loop is to the ear, on average."""
    f2 = np.fft.rfftfreq(len(x), 1 / rate) ** 2
    a = (12194 ** 2 * f2 * f2) / ((f2 + 20.6 ** 2) * np.sqrt((f2 + 107.7 ** 2) * (f2 + 737.9 ** 2)) * (f2 + 12194 ** 2) + 1e-20) * 1.26
    return np.sqrt(np.mean(np.fft.irfft(np.fft.rfft(x) * a, len(x)) ** 2))


def song(name, band_):
    juke = name == "jukebox"
    chords, tune = JUKEBOX if juke else RADIO
    rng = np.random.default_rng(8000 + juke)
    n = n_of(16)
    out = np.zeros(n)

    def put(x, at, gain):
        np.add.at(out, (n_of(at) + np.arange(len(x))) % n, x * gain)      # (past the end comes round to the start)

    def key(f, at, seconds, gain, up=12):
        x = band_.piano(int(round(69 + 12 * np.log2(f / 440))) + up, rng, seconds + .25)
        put(x * env(len(x), .001, .2, n_of(seconds)), at + rng.uniform(0, .008), gain)

    def lead(f, at, seconds, gain):
        put(band_.horn(int(round(69 + 12 * np.log2(f / 440))), seconds, rng), at, gain)

    for b in range(8):
        chord, at = chords[b % 4], b * 2.
        if juke:      # stabs off the beat, a walking bass, the tune
            for k in range(4):
                for j, f in enumerate(chord):
                    key(f, at + k * .5 + .25 + .006 * j, .2, .12)
                key((chord[0], chord[1], chord[2], chord[1])[k] / 2, at + k * .5, .45, .42, 0)
            if b >= 2:
                for k, f in enumerate(tune[b % 4]):
                    lead(f, at + k * .5, .8 if k == 3 else .45, .3)
        else:
            for j, f in enumerate(chord):
                key(f, at + .02 * j, 1.9, .2)
                key(f, at + 1 + .015 * j, .9, .11)
            key(chord[0] / 2, at, .9, .42, 0)
            key(chord[0] / 2, at + 1.5, .45, .3, 0)
            if b >= 2:
                lead(tune[b], at + .5, .95, .24)
                lead(tune[(b + 3) % 8], at + 1.5, .7, .17)
        for beat in range(4):
            if beat % 2 == 0:
                put(band_.timpani(38, rng, 1., .5), at + beat * .5, .3 if juke else .24)
            else:
                put(band_.snare(rng, .7), at + beat * .5, .26 if juke else .16)
            for half in ((0, .5) if juke else (.5,)):
                m = n_of(.05)
                put(band(rng.normal(0, 1, m), 3500, 9000) * np.exp(-times(m) * 90), at + (beat + half) * .5, .025)
    # Each through its own old speaker (three times round, the middle one kept: no edge).
    x = np.concatenate([out] * 3)
    x = band(x, 130, 5200, 1) if juke else norm(np.tanh(1.5 * norm(band(x, 320, 3400))))
    x = norm(x[n:2 * n])
    if not juke:      # a little hiss and crackle
        x += .006 * band(rng.normal(0, 1, n), 1500, 6000)
        x[rng.integers(0, n - 40, 50)] += rng.uniform(-.06, .06, 50)
    x = np.fft.irfft(np.fft.rfft(x)[:16 * SONG_RATE // 2 + 1], 16 * SONG_RATE) * SONG_RATE / SR
    with wave.open(str(G.H.BEFORE / "world" / (name + ".wav"))) as w:
        want = ear(np.frombuffer(w.readframes(w.getnframes()), "<i2") / 32768, w.getframerate())
    for _ in range(8):
        x = np.tanh(x * want / ear(x, SONG_RATE) / .95) * .95
    with wave.open(str(WORLD / (name + ".wav")), "wb") as w:
        w.setnchannels(1)
        w.setsampwidth(2)
        w.setframerate(SONG_RATE)
        w.writeframes((np.clip(x, -1, 1) * 32767).astype("<i2").tobytes())


if __name__ == "__main__":
    play(Mu.title, Campfire)
    play(Mu.expedition, Campfire)
    play(Mu.hideout, Blocks)
    play(Mu.sting_extract, Blocks)
    song("radio", Blocks)
    song("jukebox", Blocks)
