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


def cloth(weave=0.5, folds=1.4, seed=17, fold=14):
    """Woven cloth: a faint weave, soft creases."""
    def paint(t):
        s = np.where((t.iu + t.iv) % 2 == 0, 0.5, -0.5) * weave * 0.6
        s += (smooth(t.iu * 1.0, t.iv * 2.2, fold, seed) - 0.5) * folds * 1.5
        s += (smooth(t.iu * 2.0, t.iv * 0.7, fold * 0.6, seed + 1) - 0.5) * folds * 0.7
        return s
    return paint


def leather(seed=21):
    def paint(t):
        s = (smooth(t.iu, t.iv, 4, seed) - 0.5) * 1.3 + (smooth(t.iu, t.iv, 13, seed + 1) - 0.5) * 1.4
        return s - np.where(h(t.iu, t.iv, seed + 2) > 0.95, 0.8, 0.0)
    return paint


def chipped(under, share=0.10, seed=31, size=5, rust=None):
    """Paint worn through at the edges and in a few chips: `under` = the colour below (rust: a ring of it round the chip)."""
    base = brushed(0.5, 0.995, seed + 9)
    u, r = rgb(under), rgb(rust) if rust else None

    def paint(t):
        s = base(t)
        lump = smooth(t.iu, t.iv, size, seed) * 0.6 + smooth(t.iu, t.iv, 2.1, seed + 1) * 0.4
        near = np.clip(1.0 - t.ed / 5.0, 0, 1) * np.clip(t.open * 1.3 - 0.35, 0, 1)
        k = lump + near * 0.33
        chip = k > 1.0 - share * 2.2
        col = np.broadcast_to(u, t.iu.shape + (3,)).copy()
        col = np.where((h(t.iu, t.iv, seed + 3) > 0.6)[..., None], (col * 0.82).astype(np.uint8), col)
        where = chip
        if r is not None:
            ring = (k > 1.0 - share * 3.6) & ~chip
            col = np.where(ring[..., None], r, col)
            where = chip | (ring & (h(t.iu, t.iv, seed + 4) > 0.25))
        t.over = (col.astype(np.uint8), where)
        return s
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
    "cloth_olive": Mat(["1f2215", "2e331f", "40472b", "545c38", "6b7449", "87905f"], 2.6, cloth(0.7, 1.5), edge=0.7, rough=1.0),
    "cloth_red": Mat(["3a100d", "571914", "78231b", "992f25", "b84a38", "cf7358"], 2.8, cloth(0.6, 1.3, 19), edge=0.6, rough=1.0),
    "leather": Mat(["1f110a", "311b10", "462818", "5e3721", "794b2f", "966343", "b08259"], 2.8, leather(), edge=1.2, rough=0.75),
    "cord": Mat(["4a3f2c", "665840", "857555", "a3936e", "bfb08a"], 2.4, cloth(1.4, 0.6, 23), edge=0.5, rough=1.0),
    "brass": Mat(["4b3413", "6c4d1c", "8f6a28", "b08a3a", "cda95a", "e6cd8c"], 3.0, brushed(0.5, 0.98, 51), edge=0.9, rough=0.42, metal=0.6),
}
