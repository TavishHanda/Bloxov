"""The gun kit's materials: colour ramps and painters."""
import numpy as np

from paintkit import Mat, h, rgb, smooth


def brushed(amount=0.5, scratches=0.985, seed=3, along=7):
    """Worked metal: faint streaks along the part, a few bright scratches, soft uneven patches."""
    def paint(t):
        s = (smooth(t.iu / along, t.iv * 3.1, 1.6, seed) - 0.5) * amount * 1.6
        s += (smooth(t.iu, t.iv, 9, seed + 1) - 0.5) * amount * 1.5
        run = h(t.iu // 5, t.iv, seed + 2) * 0.7 + h(t.iu // 5, t.iv // 9, seed + 4) * 0.3
        return s + np.where(run > scratches, 1.3, 0.0)
    return paint


def grain(step=0.8, layers=0, seed=5, knots=True):
    """Wood: long wavering grain lines along the part; `layers`: laminate, a dark line every so many texels."""
    def paint(t):
        warp = smooth(t.iu, t.iv, 23, seed) * 5.0 + smooth(t.iu, t.iv, 9, seed + 6) * 1.6
        v = t.iv + warp
        g = (h(np.zeros_like(t.iu), np.floor(v * 0.8), seed + 1) - 0.5) * 1.7 * step
        g += (smooth(t.iu / 6.0, t.iv * 1.7, 2.0, seed + 2) - 0.5) * 1.2 * step
        if layers:
            g += np.where(np.floor(t.iv + warp * 0.25) % layers == 0, -0.9, 0.0) * step
        pore = (h(t.iu // 4, t.iv, seed + 3) > 0.94)
        return g - np.where(pore, 0.8 * step, 0.0)
    return paint


def grit(amount=0.7, spots=0.03, seed=9, size=4):
    """Cast or moulded: small even lumps and pits."""
    def paint(t):
        s = (smooth(t.iu, t.iv, size, seed) - 0.5) * amount * 2
        return s - np.where(h(t.iu, t.iv, seed + 1) < spots, 0.9, 0.0)
    return paint


def checker(pitch=3, amount=0.9, border=3, seed=13):
    """A cut checkered panel (a grip), plain round its edge."""
    def paint(t):
        inn = (t.ed > border) & (min(t.w, t.hh) > 2 * border + 3)
        k = np.where((t.iu + t.iv) % pitch == 0, -1.0, 0.0) + np.where((t.iu - t.iv) % pitch == 0, -0.6, 0.0) + 0.6
        line = (t.ed > border - 1) & (t.ed <= border) & (min(t.w, t.hh) > 2 * border + 3)
        return np.where(inn, k * amount, 0.0) - np.where(line, 1.0, 0.0) + (smooth(t.iu, t.iv, 6, seed) - 0.5) * 0.7
    return paint


def rail(pitch=3):
    """An optics rail: slots across it, every so many texels."""
    def paint(t):
        across = abs(t.n[2]) < 0.5
        return np.where(across & (t.iu % pitch == 0), -1.6, 0.0)
    return paint


def rusty(seed=61):
    """Bare sheet metal gone rusty in patches."""
    base = grit(0.5, 0.02, seed + 3, 5)
    dark, mid = rgb("6b3218"), rgb("8a3f1f")

    def paint(t):
        lump = smooth(t.iu, t.iv, 4, seed) * 0.6 + smooth(t.iu, t.iv, 1.6, seed + 1) * 0.4
        t.over = (np.where((lump > 0.74)[..., None], mid, dark).astype(np.uint8), lump > 0.68)
        return base(t)
    return paint


GUN = {
    "blued": Mat(["101218", "191c24", "232833", "303745", "424c5c", "5f6b7a", "8d989f", "b9c0c0"], 2.7, brushed(0.14, 0.9985), edge=1.1, ao=1.7, grain=0.15,
                 rough=0.66, metal=0.3, bare=(0.5, 0.6), up=0.35),
    "park": Mat(["15171a", "202327", "2d3136", "3d4247", "535a5f", "757c80", "a0a5a4"], 2.7, grit(0.6, 0.03), edge=1.3, rough=0.62,
                metal=0.35, bare=(0.45, 0.7)),
    "steel": Mat(["2b2f35", "454b53", "646c74", "858d93", "a7adb0", "c9cccb", "e6e4dc"], 3.3, brushed(0.8, 0.97), edge=1.0, rough=0.42,
                 metal=0.75),
    "wood_red": Mat(["2a120b", "3f1c10", "582a17", "713a1f", "8b4d2a", "a66539", "c08450", "d6a672"], 3.1, grain(0.85, 6), edge=1.2,
                    ao=2.4, rough=0.72, up=0.2),
    "bakelite": Mat(["260c0a", "3a1410", "521d15", "6c2a1c", "883a26", "a55335", "c27a50"], 2.9, grit(0.8, 0.0, 41, 6), edge=1.2, rough=0.5,
                    up=0.2),
    "grip": Mat(["260c0a", "3a1410", "521d15", "6c2a1c", "883a26", "a55335", "c27a50"], 2.7, checker(), edge=1.1, rough=0.58, up=0.2),
    "hole": Mat(["08090b", "0d0f12", "14161a"], 0.6, None, edge=0, rough=0.95),
    "dot": Mat(["b8b4a6", "e2dccb", "f2eee2"], 1, None, edge=0, ao=0.5, rough=0.8),
    "brass": Mat(["4b3413", "6c4d1c", "8f6a28", "b08a3a", "cda95a", "e6cd8c"], 3.0, brushed(0.5, 0.98, 51), edge=0.9, rough=0.42, metal=0.6),
    "black": Mat(["0b0c0e", "131417", "1b1c1f", "25272b", "33363b", "484c52", "666b71"], 2.2, grit(0.16, 0.002, 71, 8), edge=1.1, ao=1.2, grain=0.05, rough=0.72, metal=0.15, up=0.35),
    "stipple": Mat(["0b0c0e", "131417", "1b1c1f", "25272b", "33363b", "484c52", "666b71"], 2.3, checker(3, 0.8, 1, 73), edge=0.9, ao=1.5, grain=0.2, rough=0.95, up=0.3),
    "rail": Mat(["0b0c0e", "131417", "1b1c1f", "25272b", "33363b", "484c52", "666b71"], 2.6, rail(), edge=0.8, ao=1.2, grain=0.1, rough=0.75, metal=0.15, up=0.4),
    "gunmetal": Mat(["111214", "1a1c1f", "25282c", "31353a", "42474d", "5f656b", "8d9397", "b9bcbb"], 2.8, brushed(0.14, 0.9985), edge=1.1, ao=1.7,
                    grain=0.15, rough=0.66, metal=0.3, bare=(0.5, 0.6), up=0.35),
    "grey": Mat(["202327", "2d3136", "3d4247", "4b5057", "5b6168", "71777d", "8f959a"], 2.8, grit(0.25, 0.006, 75, 7), edge=1.1, ao=1.7, grain=0.15,
                rough=0.66, metal=0.25, bare=(0.5, 0.5), up=0.35),
    "slide": Mat(["33383d", "454b52", "5a6168", "6f767d", "848b91", "9aa1a6", "bcc1c2"], 2.9, brushed(0.16, 0.9985, 77), edge=1.2, ao=2.0, grain=0.15,
                 rough=0.55, metal=0.35, bare=(0.45, 0.6), up=0.35),
    "tan": Mat(["4f4430", "655739", "7c6a48", "8b784f", "9a855c", "ad9a70", "c4b38c"], 3.7, grit(0.25, 0.008, 79, 7), edge=1.0, ao=2.4, grain=0.2,
               rough=0.85, up=0.3),
    "tan_grip": Mat(["4f4430", "655739", "7c6a48", "8b784f", "9a855c", "ad9a70", "c4b38c"], 2.8, checker(3, 0.8, 1, 81), edge=1.0, ao=2.2, grain=0.2,
                    rough=0.95, up=0.3),
    "olive": Mat(["2a2f18", "3d4228", "4c522f", "5b6236", "6c7443", "7d8450", "979d6a"], 2.9, grit(0.25, 0.008, 83, 7), edge=1.0, ao=2.2, grain=0.2,
                 rough=0.85, up=0.3),
    "olive_grip": Mat(["2a2f18", "3d4228", "4c522f", "5b6236", "6c7443", "7d8450", "979d6a"], 2.2, checker(3, 0.8, 1, 85), edge=1.0, ao=2.0, grain=0.2,
                      rough=0.95, up=0.3),
    "wood": Mat(["2f1d10", "422a18", "58381f", "6e4628", "80552e", "965f34", "b07a45", "c99a5e"], 3.7, grain(0.8, 6, 87), edge=1.2, ao=2.4, rough=0.72,
                up=0.2),
    "worn": Mat(["23262a", "31353a", "3e4349", "4b5057", "5d636a", "757b82", "9aa1a6"], 3.0, rusty(), edge=1.2, ao=2.0, grain=0.25, rough=0.8,
                metal=0.2, bare=(0.55, 0.45), up=0.3),
    "shell": Mat(["5e1f1a", "7c2a22", "963228", "b03a2e", "c4564a", "d98070"], 2.8, None, edge=0.8, ao=1.8, grain=0.2, rough=0.6, up=0.3),
    "volt": Mat(["7a5c10", "a8801a", "c89c1f", "e8b923", "f2cf52", "f8e08a"], 2.8, grit(0.2, 0.004, 89, 7), edge=0.8, ao=1.8, grain=0.15, rough=0.6, up=0.25),
}
