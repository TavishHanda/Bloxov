"""Bloxov gun skins (0.40.63; the owner OK'd all 12 on 2026-12-22): assets/models/guns/skins/<gun>_<skin>.glb.

A skin takes the gun's real model from make_gun.py, repaints its materials and, from epic up, adds a few looks-only
parts. The iron sights keep their own look, and nothing may reach the sight line or stick out enough to change the
gun's outline much. Materials whose name starts with "glow" light up. Every node stays where the plain gun has it.

A new skin: here, then GunSkins.SKINS (on the END of the gun's list), WalletRules.SHOP, and its picture
(tools/gen_gun_skin_pictures.gd). Textures: art_source/textures/guns/skins/.
Run: python3 art_source/scripts/make_gun_skins.py
"""
import math
import os
import random
import sys

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import make_gun as mg  # noqa: E402
from make_building import Canvas, Texture  # noqa: E402

mb = mg.mb
S = 64          # 64 px over make_gun's 0.5 m tile: twice the plain guns' detail, so a pattern reads on a thin gun

mb.PALETTE.update({
    "k_snow": "dcdfdc", "k_snow2": "c3c9ca", "k_snow3": "9aa3a8",
    "k_dust": "a8925f", "k_dust2": "7f6b42", "k_dust3": "c2ad7c",
    "k_navy": "27344f", "k_navy2": "1d273d", "k_navy3": "34466a",
    "k_orange": "c8641f", "k_orange2": "a34d17", "k_char": "232428",
    "k_purple": "56357c", "k_purple2": "3f2560", "k_lime": "8fce3c",
    "k_rust": "8c4a24", "k_leaf": "b8762c", "k_brown": "4d3220",
    "k_gold": "c9992f", "k_gold2": "9a7220", "k_gold3": "e6c25c",
    "k_haz": "dd7424", "k_haz2": "bd5e1a", "k_yel": "e0b62a",
    "k_fur": "c8b48c", "k_fur2": "a8936b", "k_fur3": "ded0b0", "k_red": "a8392b", "k_red2": "842a20",
    "k_bark": "4a3424", "k_bark2": "33241a", "k_bark3": "614631", "k_moss": "4d7032", "k_moss2": "3a5727",
    "k_moss3": "6b9142", "k_antler": "d5c7a3",
    "k_space": "1a1f3d", "k_space2": "121630", "k_space3": "2a3160", "k_white": "e8ecf4",
    "k_scale": "7e2119", "k_scale2": "551510", "k_scale3": "a83524",
    "k_g_green": "7dff6a", "k_g_cyan": "66e6f7", "k_g_fire": "ff8a2a", "k_g_fire2": "ffc84a",
})


def spk(base, dark, light=None, d=0.1, li=0.05):
    def paint(rng):
        c = Canvas(S, S, base)
        c.noise(0, 0, S, S, [dark], d, rng)
        if light:
            c.noise(0, 0, S, S, [light], li, rng)
        return c
    return paint


def camo(base, *cols, n=9, r=(5, 10)):
    """Pixel camouflage: chunky patches that wrap round the tile."""
    def paint(rng):
        c = Canvas(S, S, base)
        for col in cols:
            for _ in range(n):
                x, y = rng.randrange(S), rng.randrange(S)
                for _ in range(rng.randrange(*r)):
                    w, h = rng.randrange(3, 9), rng.randrange(2, 4)
                    for yy in range(y, y + h):
                        for xx in range(x, x + w):
                            c.put(xx % S, yy % S, col)
                    x += rng.randrange(-4, 5)
                    y += rng.randrange(-2, 3)
        return c
    return paint


def tiger(rng):
    c = Canvas(S, S, "k_orange")
    c.noise(0, 0, S, S, ["k_orange2"], 0.12, rng)
    for x0 in range(0, S, 8):
        for y in range(S):
            wob = int(round(2 * math.sin(y * math.pi / 8 + x0)))
            for k in range(3 if (y + x0) % 16 < 9 else 1):
                c.put((x0 + wob + k + y // 4) % S, y, "k_char")
    return c


def splat(rng):
    c = Canvas(S, S, "k_purple")
    c.noise(0, 0, S, S, ["k_purple2"], 0.16, rng)
    for _ in range(75):
        x, y, rad = rng.randrange(S), rng.randrange(S), rng.choice((0, 0, 0, 1, 1, 2))
        for dy in range(-rad, rad + 1):
            for dx in range(-rad, rad + 1):
                if dx * dx + dy * dy <= rad * rad + 1:
                    c.put((x + dx) % S, (y + dy) % S, "k_lime")
    return c


def hazard(rng):
    c = Canvas(S, S, "k_yel")
    for y in range(S):
        for x in range(S):
            if (x + y) % 8 < 4:
                c.put(x, y, "k_char")
    return c


def bark(rng):
    c = Canvas(S, S, "k_bark")
    for y in range(S):
        x = rng.randrange(S)
        for k in range(rng.randrange(10, 34)):
            c.put((x + k) % S, y, "k_bark2" if y % 3 == 0 else "k_bark")
        if rng.random() < 0.5:
            x = rng.randrange(S)
            for k in range(rng.randrange(4, 14)):
                c.put((x + k) % S, y, "k_bark3")
    return c


def stars(rng):
    c = camo("k_space", "k_space2", "k_space3", n=5)(rng)
    for _ in range(46):
        c.put(rng.randrange(S), rng.randrange(S), rng.choice(("k_white", "k_white", "k_g_cyan", "k_gold3")))
    return c


def scales(rng):
    c = Canvas(S, S, "k_scale")
    for row in range(16):
        for col in range(16):
            x, y = col * 4 + (2 if row % 2 else 0), row * 4
            for k in range(4):
                c.put((x + k) % S, y, "k_scale2")
            c.put(x % S, y + 1, "k_scale2")
            c.put((x + 2) % S, y + 2, "k_scale3")
            if rng.random() < 0.3:
                c.put((x + 1) % S, y + 2, "k_scale3")
    return c


def fur(rng):
    c = Canvas(S, S, "k_fur")
    c.noise(0, 0, S, S, ["k_fur2"], 0.28, rng)
    c.noise(0, 0, S, S, ["k_fur3"], 0.22, rng)
    return c


PAINT = {
    "winter": camo("k_snow", "k_snow2", "k_snow3", n=15), "winter_metal": spk("k_snow3", "k_snow2", None, 0.2),
    "dust": camo("k_dust", "k_dust2", "k_dust3", "k_brown", n=13), "dust_dark": spk("k_dust2", "k_brown", "k_dust"),
    "night": spk("k_navy", "k_navy2", "k_navy3", 0.2, 0.08), "night_dark": spk("k_navy2", "k_char"),
    "tiger": tiger, "char": spk("k_char", "black"),
    "toxic": splat, "purple": spk("k_purple2", "k_purple"),
    "autumn": camo("k_rust", "k_leaf", "k_brown", "k_orange2", n=11), "brown": spk("k_brown", "k_bark2"),
    "lacquer": spk("k_navy2", "k_navy", None, 0.06), "gold": spk("k_gold", "k_gold2", "k_gold3", 0.12, 0.12),
    "haz": spk("k_haz", "k_haz2", None, 0.1), "hazard": hazard,
    "polar": spk("k_snow", "k_snow2", None, 0.12), "fur": fur, "ribbon": spk("k_red", "k_red2", None, 0.12),
    "bark": bark, "moss": spk("k_moss", "k_moss2", "k_moss3", 0.3, 0.2), "antler": spk("k_antler", "k_fur2"),
    "stars": stars, "scales": scales, "claw": spk("k_char", "k_bark2"), "glow_green": spk("k_g_green", "k_g_green"),
    "glow_cyan": spk("k_g_cyan", "k_g_cyan"), "glow_fire": spk("k_g_fire", "k_g_fire2", None, 0.3),
}


def repaint(b, swap):
    """Builder `b`'s materials become `swap`'s; two that become the same one are joined."""
    names = [swap.get(name, name) for name in b.mat_names]
    b.mat_names[:] = list(dict.fromkeys(names))
    b.mats[:] = [b.mat_names.index(names[i]) for i in b.mats]


def pix(m, x, y, z, rows, mats, px=0.007, part="Body"):
    """Pixel art laid on both sides of the gun at +-x: `rows` top to bottom, first column nearest the muzzle."""
    for sx in (-1, 1):
        for r, row in enumerate(rows):
            for k, ch in enumerate(row):
                if ch in mats:
                    m.box((sx * x, y - r * px, z + k * px), (0.003, px, px), mats[ch], part=part)


# ------------------------------------------------------------------------------------------------ epic and legendary parts
def commander(m):
    """Hound, matches VOSS COMMANDER: navy lacquer, gold bands, a gold crest and a medal ribbon."""
    for z in (-0.225, -0.37):
        m.box((0, -0.005, z), (0.074, 0.07, 0.012), "gold")
        m.box((0, 0.05, z), (0.054, 0.036, 0.012), "gold")
    m.box((0, 0.0, -0.172), (0.07, 0.092, 0.008), "gold")
    m.box((0, 0.03, 0.02), (0.0675, 0.004, 0.3), "gold")
    m.box((0, -0.036, 0.02), (0.0675, 0.004, 0.3), "gold")
    pix(m, 0.034, 0.018, -0.05, ["#.#.#", "#####", ".###.", "..#..", ".###."], {"#": "gold"})
    m.prism([(0.19, 0.047), (0.19, 0.037), (0.405, 0.037), (0.405, 0.047)], 0.0275, "gold")
    m.box((0, -0.025, 0.411), (0.057, 0.147, 0.013), "gold")
    pix(m, 0.0275, 0.015, 0.27, ["rgr", "rgr", "rgr", ".G."], {"r": "ribbon", "g": "polar", "G": "gold"}, 0.009)


def hazmat(m):
    """Wasp, matches PATCH HAZMAT: safety orange, hazard tape, green cross and a glowing green vial."""
    m.box((0, 0.0, -0.075), (0.057, 0.071, 0.022), "hazard")
    m.box((0, 0.0, 0.135), (0.057, 0.071, 0.02), "hazard")
    m.box((0, -0.012, -0.226), (0.057, 0.053, 0.02), "hazard")
    pix(m, 0.028, 0.02, 0.005, ["..#..", "..#..", "#####", "..#..", "..#.."], {"#": "glow_green"}, 0.0065)
    for sx in (-1, 1):                                                       # vials either side of the handguard
        m.box((sx * 0.031, -0.008, -0.17), (0.01, 0.014, 0.05), "glow_green")
        for z in (-0.198, -0.142):
            m.box((sx * 0.031, -0.008, z), (0.014, 0.018, 0.008), "steel")


def polar(m):
    """Lancer, matches VEGA POLAR: white stock, fur wrap, red ribbons, frost on the barrel."""
    m.box((0, -0.014, -0.3), (0.074, 0.044, 0.07), "fur")
    m.box((0, -0.04, 0.33), (0.068, 0.108, 0.075), "fur")
    for z in (-0.258, -0.342):
        m.box((0, -0.013, z), (0.07, 0.042, 0.01), "ribbon")
    for z in (0.287, 0.373):
        m.box((0, -0.04, z), (0.065, 0.112, 0.01), "ribbon")
    for sx in (-1, 1):
        m.box((sx * 0.037, -0.05, -0.258), (0.004, 0.06, 0.014), "ribbon", pitch=14)
        m.box((sx * 0.037, -0.042, -0.24), (0.004, 0.045, 0.012), "ribbon", pitch=28)
    for z, h in ((-0.46, 0.02), (-0.49, 0.03), (-0.525, 0.016), (-0.56, 0.026)):
        m.box((0, 0.002 - h / 2, z), (0.012, h, 0.012), "winter")


def wildwood(m):
    """Hound, matches SABLE WILDWOOD: bark all over, moss, antler tines and glowing green runes."""
    for z, w in ((-0.26, 0.05), (-0.35, 0.03)):
        m.box((0, 0.062, z), (0.056, 0.014, w), "moss")
        m.box((0, 0.045, z), (0.058, 0.03, w * 0.6), "moss")
    m.box((0, 0.045, 0.29), (0.056, 0.014, 0.17), "moss")
    for z, h in ((0.24, 0.03), (0.28, 0.05), (0.33, 0.025), (0.36, 0.045)):
        m.box((0, 0.045 - h / 2, z), (0.056, h, 0.022), "moss")
    m.box((0, -0.043, -0.29), (0.05, 0.012, 0.1), "moss")
    for sx in (-1, 1):                                                       # antlers sweeping back off the front
        for (y0, z0), (y1, z1), t in (((-0.02, -0.4), (-0.04, -0.46), 0.011), ((-0.04, -0.46), (-0.035, -0.53), 0.009),
                                      ((-0.04, -0.46), (-0.075, -0.49), 0.008), ((-0.037, -0.5), (-0.065, -0.535), 0.007)):
            ln = math.hypot(y1 - y0, z1 - z0)
            m.box((sx * 0.026, (y0 + y1) / 2, (z0 + z1) / 2), (t, t, ln + t), "antler",
                  pitch=math.degrees(math.atan2(-(y1 - y0), z1 - z0)) + (180 if z1 < z0 else 0))
    pix(m, 0.0335, 0.03, -0.1, ["..#..#..#..", ".#...#...#.", "#..#####..#", ".#...#...#.", "..#..#..#.."], {"#": "glow_green"}, 0.0075)
    pix(m, 0.0265, 0.005, 0.2, ["..#", ".##", "##.", ".##", "..#"], {"#": "glow_green"}, 0.008)
    pix(m, 0.0355, 0.014, -0.35, ["#..#..#", ".##.##.", "#..#..#"], {"#": "glow_green"}, 0.008)


def starfall(m):
    """Wasp, matches NINE STARFALL: night sky, gold trim, glowing cyan lines and a big star."""
    for z in (-0.147, 0.147):
        m.box((0, 0.0, z), (0.058, 0.072, 0.009), "gold")
    m.box((0, -0.012, -0.245), (0.05, 0.046, 0.014), "gold")
    for sx in (-1, 1):
        m.box((sx * 0.027, 0.024, 0.0), (0.004, 0.005, 0.28), "glow_cyan")
        m.box((sx * 0.027, -0.012, -0.18), (0.004, 0.005, 0.1), "glow_cyan")
        m.box((sx * 0.027, -0.024, -0.18), (0.004, 0.005, 0.07), "glow_cyan")
        m.box((sx * 0.0265, 0.0, 0.235), (0.004, 0.005, 0.15), "glow_cyan")
        for y, z in ((-0.065, -0.063), (-0.115, -0.073), (-0.165, -0.09)):
            m.box((sx * 0.0135, y, z), (0.003, 0.03, 0.006), "glow_cyan", pitch=8, part="Mag")
    pix(m, 0.028, 0.012, -0.085, ["...#...", "...#...", ".#####.", "...#...", "...#..."], {"#": "gold"}, 0.006)
    for k, h in enumerate((0.03, 0.022, 0.014)):                             # a comet tail behind the star
        m.box((0, -0.002, -0.025 + k * 0.028), (0.0575, 0.004, h), "glow_cyan")
    m.box((0, -0.01, 0.329), (0.06, 0.074, 0.006), "gold")


def dragon(m):
    """Lancer, its own set: red scales, gold belly, back spikes and a dragon's head breathing round the barrel."""
    m.box((0, 0.01, -0.475), (0.06, 0.056, 0.11), "scales")                  # head round the barrel
    m.box((0, 0.022, -0.555), (0.046, 0.024, 0.07), "scales")                  # snout, over the barrel
    m.box((0, -0.014, -0.54), (0.042, 0.012, 0.08), "scales", pitch=-10)       # lower jaw
    for sx in (-1, 1):
        m.box((sx * 0.0305, 0.02, -0.5), (0.004, 0.012, 0.018), "glow_fire")   # eyes
        m.box((sx * 0.015, 0.035, -0.582), (0.007, 0.004, 0.007), "claw")         # nostrils
        m.box((sx * 0.025, 0.03, -0.405), (0.012, 0.014, 0.07), "gold", pitch=8)   # horns, below the sight line
        for z in (-0.535, -0.555, -0.575):
            m.box((sx * 0.02, 0.006, z), (0.004, 0.01, 0.006), "antler")        # teeth
    m.box((0, 0.012, -0.6), (0.027, 0.027, 0.06), "glow_fire")                # fire down the barrel
    m.box((0, 0.012, -0.565), (0.03, 0.02, 0.03), "glow_fire")
    m.prism([(-0.4, -0.022), (-0.4, -0.03), (-0.1, -0.05), (0.05, -0.05), (0.05, -0.04), (-0.1, -0.04)], 0.0335, "gold")
    for z, h in ((0.17, 0.014), (0.21, 0.02), (0.36, 0.018), (0.395, 0.012)):  # spikes on the stock
        top = 0.012 if z < 0.3 else 0.01
        m.prism([(z - 0.014, top - 0.01), (z + 0.018, top - 0.01), (z + 0.018, top + h)], 0.006, "gold")
    for z in (-0.33, -0.26, -0.19):                                           # glowing cracks between the scales
        for sx in (-1, 1):
            m.box((sx * 0.032, -0.012, z), (0.003, 0.006, 0.035), "glow_fire", pitch=24)
    m.box((0, -0.047, 0.425), (0.061, 0.121, 0.015), "gold")


# gun -> skin -> (what each of the gun's own materials becomes, extra parts)
SKINS = {
    "hound": {
        "winter": ({"wood_red": "winter", "bakelite": "winter_metal"}, None),
        "tiger": ({"wood_red": "tiger", "bakelite": "tiger", "blued": "char"}, None),
        "commander": ({"wood_red": "lacquer", "bakelite": "lacquer", "blued": "night"}, commander),
        "wildwood": ({"wood_red": "bark", "bakelite": "bark", "blued": "bark"}, wildwood),
    },
    "wasp": {
        "dust": ({"stipple": "dust_dark", "black": "dust"}, None),
        "toxic": ({"stipple": "purple", "black": "toxic"}, None),
        "hazmat": ({"black": "haz", "stipple": "char"}, hazmat),
        "starfall": ({"black": "stars", "stipple": "lacquer", "steel": "gold"}, starfall),
    },
    "lancer": {
        "night": ({"olive": "night", "olive_dark": "night_dark"}, None),
        "autumn": ({"olive": "autumn", "olive_dark": "brown", "park": "brown"}, None),
        "polar": ({"olive": "polar", "olive_dark": "polar", "park": "winter_metal"}, polar),
        "dragon": ({"olive": "scales", "olive_dark": "scales", "park": "claw", "steel": "gold"}, dragon),
    },
}


def main():
    out = os.path.join(mg.OUT, "skins")
    os.makedirs(os.path.join(mb.ROOT, "art_source", "textures", "guns", "skins"), exist_ok=True)
    textures = {name: Texture("gun_" + name, os.path.join("art_source", "textures", "guns", sub, name + ".png"), painter,
                              random.Random("gun_" + name))
                for sub, paints in (("", mg.MATS), ("skins", PAINT)) for name, painter in paints.items()}
    for gun, skins in SKINS.items():
        for skin, (swap, extra) in skins.items():
            m = mg.Model(gun)
            mg.GUNS[gun](m, mg.PICKED[gun])
            plain = m.tris()
            if gun == "wasp":       # its handguard sits level with the receiver it runs into: flickers once they're two colours
                body = m.parts["Body"][0]
                guard = body.mat_names.index("stipple")
                for i in {i for f, mat in zip(body.faces, body.mats) if mat == guard for i in f}:
                    body.verts[i] = (body.verts[i][0] * 0.975, *body.verts[i][1:])
            for part, (b, _) in m.parts.items():
                if part != "Irons":
                    repaint(b, swap)
            if extra:
                extra(m)
            mg.write_model(os.path.join(out, f"{gun}_{skin}.glb"), m, textures)
            print(f"{gun}_{skin}: {m.tris()} triangles (plain {plain})")


if __name__ == "__main__":
    main()
