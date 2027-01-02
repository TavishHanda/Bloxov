"""The gun skins (0.40.65; the owner OK'd the 12 on 2026-12-22), on the guns of hound.py and guns.py: assets/models/guns/skins/<gun>_<skin>.glb.

A skin is the gun itself with other materials (SKINS: which of the gun's become what), patterns and marks painted on it, and, from
epic up, a few looks-only parts. The same pressings, screws, worn edges and corner shadows as the plain gun. The iron sights keep their own
look, and nothing may reach the sight line or change the gun's outline much. Every node stays where the plain gun has it.

A new skin: here, then GunSkins.SKINS (on the END of the gun's list), WalletRules.SHOP. A changed gun: run this too.
Run: python3 art_source/scripts/gun_kit/skins.py [hound_tiger wasp ...]   then import, tools/gen_layered.gd, tools/gen_shader_warm.gd and
tools/gen_gun_skin_pictures.gd (all with a real renderer)."""
import colorsys
import math
import os
import sys

import numpy as np

import guns
import hound as hound_gun
import shapes
from materials import GUN, brushed, checker, grain, grit
from paintkit import Mat, bake, chamfer, detail, h, smooth, write

OUT = os.path.join(guns.ROOT, "assets", "models", "guns", "skins")


# ------------------------------------------------------------------------------------------------ colours
def ramp(mid, dark=0.34, light=1.75):
    """Seven colours round `mid` (the fourth): cooler and richer in the dark, warmer and paler in the light."""
    r, g, b = (int(mid[i:i + 2], 16) / 255 for i in (0, 2, 4))
    hue, sat, val = colorsys.rgb_to_hsv(r, g, b)
    out = []
    for k in range(7):
        f = dark + (1 - dark) * k / 3 if k < 3 else 1 + (light - 1) * (k - 3) / 3
        v = val * f
        s = sat * (1 + 0.08 * (3 - k)) if k < 3 else sat
        if v > 0.96:
            s *= max(0.25, 1 - (v - 0.96) * 1.1)
            v = 0.96
        c = colorsys.hsv_to_rgb(hue, min(1, s), v)
        out.append("%02x%02x%02x" % tuple(int(x * 255 + 0.5) for x in c))
    return out


def paint_mat(mid, tone=None, light=1.6, dark=0.34, **k):
    k = {"edge": 1.1, "ao": 1.9, "grain": 0.2, "rough": 0.7, "metal": 0.05, "up": 0.3, **k}
    return Mat(ramp(mid, dark, light), 3, tone or grit(0.25, 0.006, 75, 7), **k)


def scaly(t):
    """Overlapping scales: a dark line under each, its tip lit."""
    u, v = across(t)
    row = v // 4
    a, b = (u + (row % 2) * 2) % 4, v % 4
    return np.where((b == 0) | ((b == 1) & (a == 0)), -1.3, 0.0) + np.where((b == 2) & (a == 2), 1.0, 0.0) + (h(u // 4, row, 31) - 0.5) * 0.9


def furry(t):
    u, v = across(t)
    return (h(u, v // 3, 41) - 0.5) * 2.6 + (smooth(u, v, 5, 42) - 0.5) * 1.6


def mossy(t):
    return (h(t.iu, t.iv, 51) - 0.5) * 2.2 + (smooth(t.iu, t.iv, 4, 52) - 0.5) * 2.0


LACQ = dict(rough=0.42, metal=0.2, edge=0.9)
METAL = dict(rough=0.42, metal=0.55, edge=1.1, light=1.45)
MATS = {
    "snow": paint_mat("c9cfd0", light=1.25, dark=0.42), "snow2": paint_mat("9fabb2"), "snow3": paint_mat("6f7d87"),
    "frost": paint_mat("94a1aa", brushed(0.2, 0.998, 91), rough=0.5, metal=0.3, light=1.4),
    "frost_grip": paint_mat("94a1aa", checker(3, 0.8, 1, 92), light=1.4), "iron": paint_mat("41464c", brushed(0.14, 0.9985), rough=0.66, metal=0.3),
    "sand": paint_mat("b29a68"), "sand2": paint_mat("84704a"), "sand3": paint_mat("cdb98c", light=1.3), "sand4": paint_mat("5d4630"),
    "sand_grip": paint_mat("84704a", checker(3, 0.8, 1, 93)),
    "orange": paint_mat("cf6a22", light=1.45), "char": paint_mat("2b2c31"), "char_grip": paint_mat("2b2c31", checker(3, 0.8, 1, 94)),
    "purple": paint_mat("5d3a86"), "purple2": paint_mat("452a68"), "purple_grip": paint_mat("452a68", checker(3, 0.8, 1, 95)),
    "lime": paint_mat("8fce3c", light=1.3, rough=0.45),
    "navy": paint_mat("263452"), "navy2": paint_mat("212c47"), "navy_grip": paint_mat("263452", checker(3, 0.8, 1, 96)),
    "nightsteel": paint_mat("323a4c", brushed(0.14, 0.9985), rough=0.55, metal=0.35),
    "rust": paint_mat("9a5228"), "leaf": paint_mat("c78230", light=1.4), "brown": paint_mat("573a26"), "ember": paint_mat("b5531c", light=1.5),
    "gold_leaf": paint_mat("dfae45", light=1.25), "brown_grip": paint_mat("573a26", checker(3, 0.8, 1, 97)),
    "brown_steel": paint_mat("4c3a2e", brushed(0.14, 0.9985), rough=0.6, metal=0.3),
    "lacquer": paint_mat("26365c", brushed(0.1, 0.9995), light=1.9, **LACQ), "lacquer2": paint_mat("1c2743", brushed(0.1, 0.9995), light=1.9, **LACQ),
    "lacquer_grip": paint_mat("26365c", checker(3, 0.8, 1, 98), rough=0.5),
    "gold": paint_mat("c9992f", brushed(0.4, 0.985, 99), **METAL), "red": paint_mat("ab3a2c"), "white": paint_mat("d3d6d4", light=1.2),
    "haz": paint_mat("dd7424", light=1.35), "yellow": paint_mat("e0b62a", light=1.25),
    "polar": paint_mat("cdd3d4", light=1.25, dark=0.42), "polar_grip": paint_mat("b3bcc0", checker(3, 0.8, 1, 100), light=1.3),
    "fur": paint_mat("bfa97f", furry, ao=1.4, rough=1.0, edge=0.3), "ice": paint_mat("a9cbe0", rough=0.25, light=1.3),
    "bark": paint_mat("573d2b", grain(1.1, 4, 101), rough=0.95), "bark2": paint_mat("3e2b1f", grain(1.1, 5, 102), rough=0.95),
    "moss": paint_mat("527a35", mossy, rough=1.0), "antler": paint_mat("cdbd97", grain(0.5, 0, 103), light=1.25),
    "space": paint_mat("1e2450", light=2.0, rough=0.45), "space2": paint_mat("14183a", light=2.0, rough=0.45), "space3": paint_mat("3a3a80", rough=0.45),
    "violet": paint_mat("5b3f8f", rough=0.45), "scales": paint_mat("93271d", scaly, light=1.65, rough=0.5, metal=0.15),
    "scales2": paint_mat("611812", scaly, light=1.8, rough=0.5, metal=0.15), "claw": paint_mat("2d2a2c", brushed(0.2, 0.998, 104), rough=0.45, metal=0.3),
}
for _name, _mid in (("glow_green", "7dff6a"), ("glow_cyan", "66e6f7"), ("glow_fire", "ff8a2a"), ("glow_fire2", "ffc84a"), ("glow_white", "e8ecf4")):
    MATS[_name] = Mat(ramp(_mid, 0.8, 1.15), 3, None, edge=0.4, ao=0.4, grain=0.3, up=0.0, rough=0.6, glow=True)
MATS = {**GUN, **MATS}


# ------------------------------------------------------------------------------------------------ patterns: texels -> which material
def across(t):
    """A grid that runs on round the gun's corners: along it, and up its sides and over the top."""
    p = t.pos * t.ppm
    return np.floor(p[..., 2] + p[..., 0] * 0.35 + 1e-4).astype(int), np.floor(p[..., 1] + p[..., 0] + 1e-4).astype(int)


def camo(base, *others, size=6, cut=0.6, seed=0, px=2):
    """Pixel camouflage: patches of each of `others` over `base`, in blocks of px texels, longer than they are tall."""
    def pick(t):
        u, v = across(t)
        u, v = u // px, v // px
        out = [(np.ones(u.shape, bool), base)]
        for i, name in enumerate(others):
            s = seed + i * 17
            out.append((smooth(u / 1.7, v, size / px, s) * 0.72 + smooth(u / 1.5, v, size / px * 0.45, s + 5) * 0.28 > cut, name))
        return out
    return pick


def tiger(t):
    """Stripes that lean, waver and taper to points."""
    u, v = across(t)
    s = u + v * 0.35 + (smooth(u, v, 7, 3) - 0.5) * 9
    n = np.floor(s / 7.0)
    wide = 0.20 + 0.50 * smooth(n * 9.0, v, 6, 4)
    return [(np.ones(u.shape, bool), "orange"), (s / 7.0 - n < wide - 0.1, "char")]


def splat(t):
    """Blobs of slime, each with a run of it below, and drops between."""
    u, v = across(t)
    blob = np.zeros(u.shape, bool)
    N = 11
    for du in (-1, 0, 1):
        for dv in (-1, 0, 1):
            a, b = u // N + du, v // N + dv
            cu, cv = a * N + 2 + h(a, b, 1) * 8, b * N + 3 + h(a, b, 2) * 7
            r = np.where(h(a, b, 3) > 0.22, 1.0 + h(a, b, 4) * 2.6, 0)
            x, y = u + 0.5 - cu, v + 0.5 - cv
            wob = 1 + 0.25 * np.sin(np.arctan2(y, x) * 3 + h(a, b, 5) * 6)
            blob |= np.hypot(x, y) < r * wob
            blob |= (r > 2) & (np.abs(x) < 0.8) & (y < 0) & (y > -r - 1 - h(a, b, 6) * 5)
    return [(np.ones(u.shape, bool), "purple"), (smooth(u, v, 6, 9) > 0.62, "purple2"), (blob | (h(u, v, 7) > 0.985), "lime")]


def hazard(t):
    u, v = across(t)
    return [(np.ones(u.shape, bool), "yellow"), ((u + v) % 6 < 3, "char")]


LEAF = ["..#..", "#.#.#", "#####", ".###.", "..#.."]


def autumn(t):
    """Fallen leaves, over and under each other."""
    u, v = across(t)
    out = camo("rust", "brown", "ember", size=9, cut=0.58, seed=20)(t)
    g = np.array([[c == "#" for c in r] for r in LEAF[::-1]])
    for k, (name, N) in enumerate((("leaf", 9), ("gold_leaf", 13))):
        a, b = (u + k * 4) // N, (v + k * 5) // N
        x = (u + k * 4) % N - np.floor(h(a, b, 30 + k) * (N - 4)).astype(int)
        y = (v + k * 5) % N - np.floor(h(a, b, 32 + k) * (N - 4)).astype(int)
        turn = h(a, b, 34 + k)
        y = np.where(turn > 0.5, 4 - y, y)
        x, y = np.where(turn * 10 % 1 > 0.5, y, x), np.where(turn * 10 % 1 > 0.5, x, y)
        ok = (x >= 0) & (x < 5) & (y >= 0) & (y < 5) & (h(a, b, 36 + k) > 0.3)
        out.append((ok & g[np.clip(y, 0, 4), np.clip(x, 0, 4)], name))
    return out


def stars(t):
    u, v = across(t)
    out = camo("space", "space2", "space3", size=9, cut=0.58, seed=40, px=1)(t)
    out.append((smooth(u / 1.6, v, 10, 97) > 0.7, "violet"))
    r = h(u, v, 47)
    return out + [(r > 0.984, "glow_white"), ((r > 0.978) & (r <= 0.984), "glow_cyan")]


def barky(t):
    """Bark, darker in patches."""
    u, v = across(t)
    return [(np.ones(u.shape, bool), "bark"), (smooth(u / 2.5, v, 4, 60) > 0.66, "bark2")]


SNOW = camo("snow", "snow2", "snow3", size=7, cut=0.61, seed=7)
DUST = camo("sand", "sand2", "sand3", "sand4", size=5, cut=0.63, seed=12)


# ------------------------------------------------------------------------------------------------ marks: (where(t, q), material)
def span(z0, z1, y0=-9.0, y1=9.0, part="Body", x=0.0):
    """Everything from z0 to z1 and y0 to y1 (x: on faces that look this far sideways or more)."""
    def where(t, q):
        p, e = t.pos, 1e-4
        ok = q["part"] == part and abs(t.n[0]) >= x
        return ok & (p[..., 2] > z0 - e) & (p[..., 2] < z1 + e) & (p[..., 1] > y0 - e) & (p[..., 1] < y1 + e)
    return where


def made_of(was, part="Body"):
    """Everything in that part that is `was` on the plain gun."""
    return lambda t, q: np.full(t.iu.shape, q["part"] == part and q["was"] == was)


def drawn(z, y, rows, ch="#", part="Body", way=0):
    """Pixel art on both sides of the gun (way: -1 the left only, 1 the right), a texel a letter: its front top corner at (z, y)."""
    g = np.array([[c == ch for c in r] for r in rows])

    def where(t, q):
        if q["part"] != part or abs(t.n[0]) < 0.75 or t.n[0] * way < 0:
            return np.zeros(t.iu.shape, bool)
        a = np.floor(t.pos[..., 2] * t.ppm + 1e-4).astype(int) - int(round(z * t.ppm))
        b = int(round(y * t.ppm)) - 1 - np.floor(t.pos[..., 1] * t.ppm + 1e-4).astype(int)
        ok = (a >= 0) & (a < g.shape[1]) & (b >= 0) & (b < g.shape[0])
        return ok & g[np.clip(b, 0, g.shape[0] - 1), np.clip(a, 0, g.shape[1] - 1)]
    return where


def growing(top, seed=70, part="Body", deep=0.02, much=0.5):
    """Moss: from `top` (y) down, in tongues, and on top of things there."""
    def where(t, q):
        if q["part"] != part:
            return np.zeros(t.iu.shape, bool)
        u, _v = across(t)
        down = top - t.pos[..., 1]
        patch = smooth(u, u * 0, 11, seed)
        return (patch > 1 - much) & (down < deep * (0.25 + 1.2 * h(u // 2, u * 0, seed + 1)) * (patch - 1 + much) / much * 2)
    return where


# ------------------------------------------------------------------------------------------------ the epic and legendary parts
def both(f):
    for sx in (-1, 1):
        f(sx)


def commander(m):
    """Navy lacquer, gold bands and edges, a crest and a medal ribbon."""
    for z in (-0.232, -0.372):
        low = [(-0.025, -0.0395), (0.025, -0.0395), (0.0345, -0.028), (0.0375, -0.012), (0.0375, 0.018), (0.0305, 0.0315), (-0.0305, 0.0315),
               (-0.0375, 0.018), (-0.0375, -0.012), (-0.0345, -0.028)]
        m.extrude(low, "z", z - 0.006, z + 0.006, "gold", bevel=0.002)
    m.extrude([(-0.0255, 0.036), (0.0255, 0.036), (0.0265, 0.048), (0.020, 0.062), (0.0095, 0.0675), (-0.0095, 0.0675), (-0.020, 0.062), (-0.0265, 0.048)],
              "z", -0.378, -0.366, "gold", bevel=0.002)


def wildwood(m):
    """Bark, moss, antler tines and glowing runes."""
    for z, w, d in ((-0.262, 0.050, 0.030), (-0.350, 0.046, 0.022)):                            # cushions of moss
        m.at((0, 0.064, z)).extrude(chamfer(0.034, 0.010, 0.0035, 0.0), "z", -w / 2, w / 2, "moss", bevel=0.0035)
    m.at((0, 0.0455, 0.315)).extrude(chamfer(0.050, 0.010, 0.004, 0.0), "z", -0.075, 0.075, "moss", bevel=0.004)
    m.at()

    def antler(sx):
        for (y0, z0, x0), (y1, z1, x1), a, b in (((-0.012, -0.385, 0.030), (-0.030, -0.455, 0.034), 0.0075, 0.0062),
                                                 ((-0.030, -0.455, 0.034), (-0.020, -0.535, 0.028), 0.0062, 0.0030),
                                                 ((-0.026, -0.440, 0.033), (-0.062, -0.478, 0.036), 0.0052, 0.0022),
                                                 ((-0.029, -0.492, 0.031), (-0.058, -0.528, 0.032), 0.0046, 0.0020)):
            limb(m, (sx * x0, y0, z0), (sx * x1, y1, z1), a, b, "antler")
    both(antler)


def limb(m, a, b, r0, r1, mat, sides=6):
    """A round bar from a to b, thinner at b."""
    a, b = np.array(a, float), np.array(b, float)
    d = b - a
    L = np.linalg.norm(d)
    yaw, pitch = math.degrees(math.atan2(-d[0], -d[2])), math.degrees(math.asin(d[1] / L))
    m.at(tuple(a), yaw=yaw, pitch=pitch)
    m.tube(0, 0, -L, 0.0, r1, mat, sides=sides, r1=r0)
    m.at()


def hazmat(m):
    """Safety orange, hazard tape and glowing vials in clamps."""
    def vial(sx):
        x = sx * 0.0335
        m.tube(x, -0.014, -0.212, -0.150, 0.0068, "glow_green", sides=8)
        for z in (-0.212, -0.150):
            m.tube(x, -0.014, z - 0.005, z + 0.005, 0.0088, "steel", sides=8, bevel=0.002)
        m.tube(x, -0.014, -0.184, -0.179, 0.0078, "char", sides=8)
    both(vial)


def starfall(m):
    """Night sky, gold trim, glowing lines and a big star."""
    for z in (-0.143, 0.143):
        m.at((0, 0.0, z)).extrude(chamfer(0.0575, 0.0715, 0.0145, 0.0095), "z", -0.005, 0.005, "gold", bevel=0.002)
    m.at()


def polar(m):
    """A white stock, fur wraps, red ribbons, ice on the barrel."""
    m.side([(-0.335, 0.014), (-0.335, -0.033), (-0.268, -0.040), (-0.268, 0.019)], 0.0355, "fur", bevel=0.006)
    m.at((0, -0.042, 0.33)).extrude(chamfer(0.065, 0.118, 0.010), "z", -0.036, 0.036, "fur", bevel=0.006)
    for z, y, w, hh in ((-0.341, -0.0085, 0.065, 0.046), (-0.262, -0.0115, 0.0665, 0.064), (0.290, -0.040, 0.0615, 0.112), (0.370, -0.043, 0.0615, 0.114)):
        m.at((0, y, z)).extrude(chamfer(w, hh, 0.008), "z", -0.0045, 0.0045, "red", bevel=0.0018)
    m.at()

    def tails(sx):
        m.box((sx * 0.0345, -0.058, -0.258), (0.003, 0.050, 0.012), "red", pitch=12)
        m.box((sx * 0.0355, -0.052, -0.243), (0.003, 0.040, 0.010), "red", pitch=30)
        m.box((sx * 0.0345, -0.036, -0.262), (0.006, 0.012, 0.013), "red", b=0.0035)
    both(tails)
    for z, L in ((-0.425, 0.020), (-0.452, 0.034), (-0.478, 0.014), (-0.520, 0.028), (-0.548, 0.018), (-0.600, 0.022)):       # icicles
        limb(m, (0, 0.003, z), (0, 0.003 - L, z), 0.0052, 0.0012, "ice", sides=6)
    for z0, z1 in ((-0.560, -0.415), (-0.625, -0.585)):                                         # snow lying on the barrel
        m.at((0, 0.0235, 0)).extrude(chamfer(0.017, 0.007, 0.003, 0.0), "z", z0, z1, "snow", bevel=0.003)
    m.at()


def dragon(m):
    """Red scales, a gold belly, spikes down the back and a dragon's head breathing fire round the barrel."""
    head = [(-0.027, -0.012), (0.027, -0.012), (0.031, 0.002), (0.029, 0.020), (0.018, 0.034), (-0.018, 0.034), (-0.029, 0.020), (-0.031, 0.002)]
    m.extrude(head, "z", -0.520, -0.415, "scales", bevel=0.007)
    m.extrude([(x * 1.08, y * 1.06) for x, y in head], "z", -0.425, -0.405, "gold", bevel=0.003)  # a collar behind it
    # snout: narrows to the nose; the lower jaw hangs open
    m.side([(-0.598, 0.014), (-0.510, 0.008), (-0.510, 0.033), (-0.540, 0.031), (-0.580, 0.031), (-0.596, 0.026)], 0.0205, "scales", bevel=0.005)
    m.side([(-0.575, -0.030), (-0.505, -0.013), (-0.505, -0.003), (-0.573, -0.021)], 0.0175, "scales2", bevel=0.004)

    def face(sx):
        m.side([(-0.505, 0.022), (-0.478, 0.018), (-0.474, 0.026), (-0.500, 0.029)], 0.0015, "glow_fire2", bevel=0, x=sx * 0.0285)     # eye
        m.side([(-0.515, 0.030), (-0.470, 0.027), (-0.462, 0.033), (-0.505, 0.0365)], 0.004, "gold", bevel=0, x=sx * 0.0245)            # brow
        m.box((sx * 0.011, 0.0325, -0.586), (0.006, 0.004, 0.008), "claw")                       # nostrils
        limb(m, (sx * 0.020, 0.026, -0.450), (sx * 0.0315, 0.040, -0.372), 0.0068, 0.0020, "gold")     # horns, below the sight line
        limb(m, (sx * 0.028, 0.006, -0.440), (sx * 0.040, 0.008, -0.390), 0.0050, 0.0016, "gold")
        for z, L in ((-0.590, 0.014), (-0.572, 0.009), (-0.556, 0.009), (-0.540, 0.007)):       # teeth
            limb(m, (sx * 0.0175, 0.014, z), (sx * 0.0165, 0.014 - L, z), 0.0032, 0.0010, "antler", sides=4)
        for z in (-0.566, -0.548):
            limb(m, (sx * 0.0145, -0.021, z), (sx * 0.0140, -0.011, z), 0.0028, 0.0010, "antler", sides=4)
    both(face)
    m.tube(0, 0.012, -0.600, -0.512, 0.0142, "glow_fire", sides=8)                              # fire down the barrel
    for z in (0.150, 0.184, 0.218):                                                             # spikes down the back
        m.side([(z - 0.013, 0.000), (z + 0.016, 0.000), (z + 0.019, 0.024 - (z - 0.184) * 0.1)], 0.005, "gold", bevel=0)
    for z, top in ((0.272, 0.014), (0.302, 0.016), (0.332, 0.013)):
        m.side([(z - 0.012, 0.032), (z + 0.013, 0.032), (z + 0.016, 0.034 + top)], 0.0045, "gold", bevel=0)


# ------------------------------------------------------------------------------------------------ the skins
# skin -> (which of the gun's materials becomes what: a name or a pattern; its parts; its marks)
CREST = ["#.#.#.#", "#######", ".#####.", "..###..", "...#...", ".#####."]
RUNE = ["...#...#...", ".##..#..##.", "#...###...#", "#.#######.#", "#...###...#", ".##..#..##.", "...#...#..."]
STAR = ["....#....", "....#....", "...###...", "#########", "...###...", "....#....", "....#...."]
SKINS = {
    "hound": {
        "winter": ({"wood_red": SNOW, "bakelite": "frost", "grip": "frost_grip", "blued": "iron"}, None, []),
        "tiger": ({"wood_red": tiger, "bakelite": tiger, "grip": tiger, "blued": "char"}, None, []),
        "commander": ({"wood_red": "lacquer", "bakelite": "lacquer", "grip": "lacquer_grip", "blued": "lacquer2", "steel": "gold"}, commander, [
            (span(0.400, 0.420), "gold"), (span(-0.184, -0.1722, -0.05, 0.05), "gold"), (span(0.168, 0.186), "gold"),
            (span(-0.165, 0.166, 0.0315, 0.0392, x=0.9), "gold"), (span(-0.165, 0.166, -0.0392, -0.0315, x=0.9), "gold"),
            (span(0.190, 0.404, 0.0315, 0.0392, x=0.9), "gold"),
            (drawn(-0.0235, 0.0235, CREST, way=-1), "gold"), (drawn(0.0300, 0.0000, ["..#..", ".###.", "..#.."], way=1), "gold"),
            (made_of("blued", "Mag"), "gold"), (span(0, 0.2, -0.16, -0.1245), "gold"),
            (drawn(0.300, 0.0160, ["r...r", "r...r", "r...r", "....."], "r"), "red"), (drawn(0.300, 0.0160, [".www.", ".www.", ".www.", "....."], "w"), "white"),
            (drawn(0.300, -0.0075, ["..g..", ".ggg.", "ggggg", ".ggg.", "..g.."], "g"), "gold")]),
        "wildwood": ({"wood_red": barky, "bakelite": barky, "grip": barky, "blued": barky, "steel": "bark2"}, wildwood, [
            (growing(0.066, 70, deep=0.030, much=0.62), "moss"), (growing(0.046, 80, deep=0.026, much=0.5), "moss"),
            (drawn(-0.0315, 0.0240, RUNE), "glow_green"), (drawn(-0.3437, 0.0160, ["#..#..#..#", ".##.##.##.", "#..#..#..#"]), "glow_green"),
            (drawn(0.2344, 0.0080, ["..#", ".##", "##.", ".##", "..#"]), "glow_green"), (drawn(0.3050, 0.0080, ["..#", ".##", "##.", ".##", "..#"]), "glow_green"),
            (drawn(-0.0940, -0.0940, ["#.#", ".#.", "#.#", "...", ".#.", "#.#"], part="Mag"), "glow_green")]),
    },
    "wasp": {
        "dust": ({"black": DUST, "stipple": "sand_grip", "grey": "sand4"}, None, []),
        "toxic": ({"black": splat, "stipple": "purple_grip", "grey": "purple2"}, None, []),
        "hazmat": ({"black": "haz", "stipple": "char_grip", "grey": "char"}, hazmat, [
            (span(-0.095, -0.064), "HAZARD"), (span(0.118, 0.1445, -0.04, 0.04), "HAZARD"), (span(-0.252, -0.238), "HAZARD"),
            (drawn(-0.0078, 0.0240, ["..###..", "..#.#..", "###.###", "#.....#", "###.###", "..#.#..", "..###.."]), "white"),
            (drawn(-0.0078, 0.0240, [".......", "...#...", "...#...", ".#####.", "...#...", "...#...", "......."]), "glow_green"),
            (span(-0.3, 0.1, -0.175, -0.160, "Mag"), "HAZARD")]),
        "starfall": ({"black": stars, "stipple": "navy_grip", "grey": "gold", "steel": "gold"}, starfall, [
            (span(-0.252, -0.238), "gold"), (span(0.311, 0.3205), "gold"), (span(-0.136, 0.136, 0.0235, 0.0312, x=0.6), "glow_cyan"),
            (span(-0.232, -0.158, 0.0000, 0.0078, x=0.6), "glow_cyan"), (drawn(-0.0780, 0.0160, STAR), "gold"),
            (drawn(-0.0078, 0.0080, ["####.#....", "..........", "#######.#.", "..........", "####.#...."]), "glow_cyan"), (span(0.165, 0.305, -0.0035, 0.0035, x=0.9), "glow_cyan"),
            (drawn(-0.0703, -0.0780, ["#", "#", "#", ".", ".", "#", "#", "."], part="Mag"), "glow_cyan"),
            (drawn(-0.0781, -0.1400, ["#", "#", "#", "."], part="Mag"), "glow_cyan")]),
    },
    "lancer": {
        "night": ({"olive": "navy", "olive_grip": "navy_grip", "grey": "nightsteel", "black": "navy2"}, None, []),
        "autumn": ({"olive": autumn, "olive_grip": "brown", "grey": "brown_steel", "black": "brown"}, None, []),
        "polar": ({"olive": "polar", "olive_grip": "polar_grip", "grey": "frost", "black": "snow3"}, polar, []),
        "dragon": ({"olive": "scales", "olive_grip": "scales2", "grey": "claw", "steel": "gold", "slide": "gold", "black": "gold"}, dragon, [
            (span(-0.372, 0.050, -0.06, -0.0313, x=0.0), "gold"),
            (drawn(-0.3359, 0.0000, ["##......##......##......##...", "..##......##......##......##.", "....#.......#.......#.......#"]), "glow_fire"),
            (drawn(0.2188, -0.0156, ["#....#....#", ".#..##...#.", "..##..#.#..", "..#....#..."]), "glow_fire")]),
    },
}
PATTERNS = {"HAZARD": hazard}                                                                   # (marks that are a pattern)
FIRST = {SNOW: "snow", tiger: "orange", barky: "bark", DUST: "sand", splat: "purple", stars: "space", autumn: "rust"}    # a pattern's first material


def main():
    for gun, skins in SKINS.items():
        for skin, (swap, extra, marks) in skins.items():
            name = gun + "_" + skin
            if len(sys.argv) > 1 and not {gun, name} & set(sys.argv[1:]):
                continue
            detail(chamfer=.0032, bevel=.0032, sides=6 if gun == "hound" else 8)                # (as the plain guns are cut)
            if gun == "hound":
                m = hound_gun.build()
                m.side = lambda profile, hw, mat, bevel=0.0035, x=0.0, m=m: m.extrude(profile, "x", x - hw, x + hw, mat, bevel=bevel)
            else:
                m = getattr(guns, gun)()
            plain = m.tris()
            # A pattern is baked as its first material; the texels then move to the others' colours, as light or dark as they were.
            first = lambda mat, swap=swap: FIRST.get(swap.get(mat), swap.get(mat, mat))
            for q in m.polys:
                if q["part"] != "Irons":
                    q["was"], q["mat"] = q["mat"], first(q["mat"])
            n = len(m.polys)
            if extra:
                m.part("Body")
                extra(m)
            for q in m.polys[n:]:
                q["extra"] = True
            m.swap = lambda kind, q: first(kind)
            plain_details = hound_gun.details(MATS) if gun == "hound" else shapes.details(m, MATS)

            def paint(t, q):
                if q["part"] == "Irons" or q.get("extra"):
                    return
                plain_details(t, q)
                base = MATS[q["mat"]]
                step = (t.rgb[..., None, :] == base.ramp).all(-1)
                own, k = step.any(-1), step.argmax(-1)                                          # (not the slots cut through it)

                def put(where, mat):
                    where = where & own
                    t.rgb = np.where(where[..., None], MATS[mat].ramp[k], t.rgb)
                    t.rough, t.metal = np.where(where, MATS[mat].rough, t.rough), np.where(where, MATS[mat].metal, t.metal)
                    t.glow = np.where(where, MATS[mat].glow, t.glow)
                pattern = swap.get(q["was"])
                if callable(pattern):
                    for where, mat in pattern(t):
                        put(where, mat)
                for where, mat in marks:
                    on = where(t, q)
                    for also, one in (PATTERNS[mat](t) if mat in PATTERNS else [(True, mat)]):
                        put(on & also, one)
            img, fin, uvs = bake(m, MATS, guns.PPM, reach=0.035, decals=paint, rays=64, cull=0.05)
            print(name, "plain", plain, write(os.path.join(OUT, name + ".glb"), m, img, fin, uvs, "gun_" + name))


if __name__ == "__main__":
    main()
