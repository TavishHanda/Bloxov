"""The hideout's living room look (owner 2026-12-25: "change the hideout to layout C, that living room layout", with the
lantern market's lights and new rugs; it was the campfire of 0.41.20 before): cream plaster and stone over a teal band,
terracotta tiles, sofas round a low table in the hall's south-west corner, bookshelves, plants, a tent of cloth under
the rock, and paper lanterns. The lanterns glow in their own colours but the room's light stays warm white (his ask).

make_hideout.py calls it: `paint(mb)` for the textures, `dress(mh, ctx)` for the furniture, `shade` for the light. The
glow round every bulb and lantern is drawn by scripts/hideout_glow.gd from what `glow_rows` lists.
"""
import math
import random

import numpy as np

SHADOW = (0.27, 0.215, 0.18)        # what a spot no lamp reaches still gets
BULB = (1.0, 0.85, 0.66)            # the lamps' colour
GAIN = 1.15
LOUNGE = (-6.1, 6.4)                # the low table's middle (x, z)
SOFAS = []                          # (x, z, yaw, width): the lounge's sofas and the one by the pillar, for the seats
TABLES = []                         # (x, y, z) of the low table's lantern: it stays lit with the lights off
LANTERNS = []                       # (x, y, z, size, r, g, b): the paper lanterns' glow
STANDING = []                       # (what, x, y, z, how far it reaches): lanterns and plants, for the buried check
UNSEEN = set()                      # lamps with no bulb of their own to glow (the light the hall's old bulb strings gave)
PAPER = (("red", "ff6a4a", (1.0, 0.36, 0.24)), ("yellow", "ffcf5a", (1.0, 0.78, 0.32)), ("teal", "57d0c4", (0.32, 0.85, 0.8)),
         ("orange", "ff9d3c", (1.0, 0.55, 0.2)), ("pink", "ff8fb0", (1.0, 0.5, 0.66)), ("violet", "b08cff", (0.62, 0.5, 1.0)))


# ------------------------------------------------------------------------------------------------ light
def lamp_colours(lamps):
    return np.array([BULB] * len(lamps)).reshape(-1, 3)


def shade(v):
    """Lamp light (r, g, b) to a vertex colour: bright spots ease off towards white instead of clipping."""
    return tuple(1.0 - math.exp(-(s * 1.1 + GAIN * float(x))) for s, x in zip(SHADOW, v))


# ------------------------------------------------------------------------------------------------ textures
def _stone(mb, base, hi, lo, seam, big):
    """Big blocks of rock close in tone, with thin wandering seams (the old ones read as static, owner: "off")."""
    def paint(rng):
        pts = [(rng.uniform(0, 64), rng.uniform(0, 64), rng.choice((base, base, hi, lo))) for _ in range(big)]
        c = mb.Canvas(64, 64, base)
        for y in range(64):
            for x in range(64):
                ds = sorted((min(abs(x - px), 64 - abs(x - px)) ** 2 + (min(abs(y - py), 64 - abs(y - py)) * 1.3) ** 2, k)
                            for px, py, k in pts)
                c.put(x, y, seam if math.sqrt(ds[1][0]) - math.sqrt(ds[0][0]) < 0.9 else ds[0][1])
        return c
    return paint


def _plaster(mb, base, hi, lo, seam=None):
    def paint(rng):
        c = mb.Canvas(64, 64, base)
        c.blotch([hi], 10, rng, size=(5, 11))
        c.blotch([lo], 5, rng, size=(4, 8))
        if seam:
            for k in range(64):
                c.put(k, 0, seam)
                c.put(0, k, seam)
                c.put(k, 32, seam)
        return c
    return paint


def _weave(mb, a, b):
    def paint(rng):
        c = mb.Canvas(64, 64, a)
        for y in range(64):
            for x in range(64):
                if (x // 2 + y // 2) % 4 == 0:
                    c.put(x, y, b)
        return c
    return paint


def _patchwork(mb, cols):
    def paint(rng):
        c = mb.Canvas(64, 64, cols[0])
        for i in range(8):
            for j in range(8):
                c.rect(i * 8, j * 8, i * 8 + 8, j * 8 + 8, cols[(i * 3 + j * 5 + (i * j) % 3) % len(cols)])
                if (i + j) % 2:
                    c.rect(i * 8 + 3, j * 8 + 3, i * 8 + 5, j * 8 + 5, cols[(i + j + 1) % len(cols)])
        return c
    return paint


def _tiles(mb, a, b, grout, n=8):
    def paint(rng):
        c = mb.Canvas(64, 64, a)
        for i in range(64 // n):
            for j in range(64 // n):
                c.rect(i * n, j * n, i * n + n, j * n + n, rng.choice((a, a, b)))
                for k in range(n):
                    c.put(i * n + k, j * n, grout)
                    c.put(i * n, j * n + k, grout)
        return c
    return paint


# The rugs (0.41.26, owner: "i just don't like the way they look right now" about four loud kilims with the same big
# diamonds). Each is after a real kind of rug, in dusty colours, with one quiet idea: a braided round, a Turkish Oushak
# with a medallion, an overdyed blue with a plain field, a Moroccan Beni Ourain, a striped wool runner, a bordered wool.
def rug_braided(c):
    """Round: rings of braid, mostly oatmeal, with a few in colour."""
    rings = ("rg_rust", "rg_oat", "rg_gold", "rg_oat", "rg_oat2", "rg_oat", "rg_sage", "rg_oat", "rg_oat2", "rg_oat", "rg_rust", "rg_oat2",
             "rg_oat", "rg_oat2", "rg_sage", "rg_sage")
    m = c.w / 2 - 0.5
    for y in range(c.h):
        for x in range(c.w):
            r = math.hypot(x - m, y - m)
            k = min(len(rings) - 1, int(r / (c.w / 2) * len(rings)))
            turn = (math.atan2(y - m, x - m) / (2 * math.pi)) % 1.0 * max(6, int(r * 1.6))
            col = rings[k]
            c.put(x, y, col + "_d" if (turn + k * 0.5) % 1.0 < 0.3 else col)       # (the plait's twist)


def rug_oushak(c):
    w, h = c.w, c.h
    c.rect(0, 0, w, h, "rg_ivory")
    for k in range(9):                                                 # the border: rust, then sage with small flowers
        c.frame(k, k, w - k, h - k, "rg_rust" if k < 2 else ("rg_ivory" if k in (2, 8) else "rg_sage"))
    for x in range(8, w - 6, 8):
        for y in (5, h - 6):
            for dx, dy in ((0, 0), (1, 0), (-1, 0), (0, 1), (0, -1)):
                c.put(x + dx, y + dy, "rg_gold" if dx == dy == 0 else "rg_ivory")
    for y in range(12, h - 9, 8):
        for x in (5, w - 6):
            for dx, dy in ((0, 0), (1, 0), (-1, 0), (0, 1), (0, -1)):
                c.put(x + dx, y + dy, "rg_gold" if dx == dy == 0 else "rg_ivory")
    mx, my = w / 2 - 0.5, h / 2 - 0.5
    for y in range(9, h - 9):
        for x in range(9, w - 9):
            dx, dy = abs(x - mx) * 1.3, abs(y - my)
            a = math.atan2(dy, dx)
            r = math.hypot(dx, dy) * (1.0 + 0.09 * math.cos(a * 8))    # (a scalloped medallion)
            if r < 3:
                c.put(x, y, "rg_gold")
            elif r < 7:
                c.put(x, y, "rg_ivory")
            elif r < 13:
                c.put(x, y, "rg_sage")
            elif r < 14.5:
                c.put(x, y, "rg_gold")
            elif r < 21:
                c.put(x, y, "rg_rust")
            elif 22.5 < r < 23.7:
                c.put(x, y, "rg_rust")
            cx, cy = min(x - 9, w - 10 - x), min(y - 9, h - 10 - y)    # the corners
            q = math.hypot(cx, cy)
            if q < 8:
                c.put(x, y, "rg_blue")
            elif 9 < q < 10.2:
                c.put(x, y, "rg_gold")


def rug_overdyed(c):
    w, h = c.w, c.h
    c.rect(0, 0, w, h, "rg_blue")
    c.blotch(["rg_blue_d"], 26, random.Random("overdyed"), size=(4, 12))
    for k in range(13):
        c.frame(k, k, w - k, h - k, "rg_blue_d" if k < 3 or k in (4, 11) else ("rg_oat" if k in (3, 12) else "rg_mist"))
    for i, x in enumerate(range(20, w - 14, 12)):                      # a sparse field of small stars
        for j, y in enumerate(range(20, h - 14, 12)):
            if (i + j) % 2 == 0:
                for dx, dy in ((0, 0), (1, 0), (-1, 0), (0, 1), (0, -1)):
                    c.put(x + dx, y + dy, "rg_mist")


def rug_beni(c):
    """Cream wool with a thin, hand-drawn lattice of tall diamonds."""
    w, h = c.w, c.h
    rng = random.Random("beni")
    c.rect(0, 0, w, h, "rg_cream")
    c.blotch(["rg_ivory"], 14, rng, size=(3, 8))
    for lean in (1, -1):
        for start in range(-h, w + h, 20):
            wob = 0
            for y in range(h):
                if y % 5 == 0:
                    wob = rng.choice((-1, 0, 0, 0, 1))
                c.put(int(start + lean * y * 0.7 + (h * 0.7 if lean < 0 else 0) + wob), y, "rg_bark")
    for x in range(w):
        c.put(x, 0, "rg_cream")
        c.put(x, h - 1, "rg_cream")


def rug_runner(c):
    """Oatmeal wool with bands of colour woven across both ends and a fine pair of lines between."""
    w, h = c.w, c.h
    c.rect(0, 0, w, h, "rg_oat")
    for x in range(w):
        e = min(x, w - 1 - x)
        col = None
        if e in (3, 4, 5, 6):
            col = "rg_rust"
        elif e in (9, 10, 17, 18):
            col = "rg_sage"
        elif e in (13, 14):
            col = "rg_gold"
        elif e > 22 and e % 9 == 0:
            col = "rg_oat2"
        if col:
            c.rect(x, 0, x + 1, h, col)
    for x in range(w):
        for y in (0, h - 1):
            c.put(x, y, "rg_oat_d")


def rug_bordered(c):
    w, h = c.w, c.h
    c.rect(0, 0, w, h, "rg_sage")
    for y in range(h):
        for x in range(w):
            if (x + y) % 4 == 0 and (x - y) % 4 == 0:
                c.put(x, y, "rg_sage_d")
    for k in range(6):
        c.frame(k, k, w - k, h - k, "rg_sage_d" if k < 3 else ("rg_oat" if k in (3, 5) else "rg_sage"))


RUGS = {"rug_braided": (96, 96, rug_braided), "rug_oushak": (56, 84, rug_oushak), "rug_overdyed": (128, 96, rug_overdyed),
        "rug_beni": (64, 48, rug_beni), "rug_runner": (84, 36, rug_runner), "rug_bordered": (72, 44, rug_bordered)}
SWATCH = 8                          # px: a square of plain colour in the decal sheet (the kit sheet is nearly full)


def add_decals(a):
    """The rugs and the lanterns' paper, in the hideout's own picture sheet."""
    for name, (w, h, painter) in RUGS.items():
        a.add(name, w, h, painter)
    for name, _, _ in PAPER:
        a.add("paper_" + name, SWATCH, SWATCH, lambda c, col="lp_" + name: c.rect(0, 0, c.w, c.h, col))
    a.add("soil", SWATCH, SWATCH, lambda c: c.rect(0, 0, c.w, c.h, "cz_soil"))


def paint(mb):
    """The kit textures. (The sheet they all share is nearly full, so the rugs are in the hideout's own picture sheet.)"""
    mb.PALETTE.update({
        "cz_r0": "cdbd9d", "cz_r1": "d5c6a8", "cz_r2": "c4b393", "cz_r3": "b5a483",                    # rock
        "cz_g0": "a5674a", "cz_g1": "ad7052", "cz_g2": "8d573f",                                      # floor tiles
        "cz_w0": "d2c3a5", "cz_w1": "d9cbaf", "cz_w2": "c9b999",                                      # plaster
        "cz_n0": "456b62", "cz_n1": "3d6058",                                                        # its teal band
        "cz_mustard": "c9952f", "cz_mustard2": "b5842a", "cz_brick": "a8492f", "cz_brick2": "8f3c27",
        "cz_teal": "2f6f70", "cz_teal2": "285f60", "cz_cream": "e4d6b8", "cz_cream2": "d6c6a4",
        "cz_navy": "33415f", "cz_navy2": "2a3650", "cz_rose": "c46a5c", "cz_rose2": "b25b4e",
        "cz_soil": "4a3527", "cz_leaf": "5f8a3a", "cz_leaf2": "4a7030",
        "rg_ivory": "e0d2b4", "rg_cream": "e9dfc9", "rg_oat": "d6c5a2", "rg_oat_d": "bfab86", "rg_oat2": "c8b48e", "rg_oat2_d": "b29d78",
        "rg_rust": "a9624a", "rg_rust_d": "93523d", "rg_gold": "c2984f", "rg_gold_d": "aa8340", "rg_sage": "77896f", "rg_sage_d": "66775f",
        "rg_blue": "4f6780", "rg_blue_d": "435870", "rg_mist": "8196a3", "rg_bark": "5c4a3e"})
    mb.PALETTE.update({"lp_" + name: col for name, col, _ in PAPER})
    tiles = _tiles(mb, "cz_g0", "cz_g1", "cz_g2")
    mb.KIT.update({
        "bk_rock": _stone(mb, "cz_r0", "cz_r1", "cz_r2", "cz_r3", 20), "bk_ground": tiles, "bk_dirt": tiles,
        "bk_old": _plaster(mb, "cz_w0", "cz_w1", "cz_w2"), "bk_old_ceiling": _plaster(mb, "cz_w0", "cz_w1", "cz_w2"),
        "bk_band": _plaster(mb, "cz_n0", "cz_n0", "cz_n1"),
        "cz_mustard": _weave(mb, "cz_mustard", "cz_mustard2"), "cz_brick": _weave(mb, "cz_brick", "cz_brick2"),
        "cz_teal": _weave(mb, "cz_teal", "cz_teal2"), "cz_cream": _weave(mb, "cz_cream", "cz_cream2"),
        "cz_navy": _weave(mb, "cz_navy", "cz_navy2"), "cz_rose": _weave(mb, "cz_rose", "cz_rose2"),
        "cz_leaf": mb.paint_flat("cz_leaf"), "cz_leaf2": mb.paint_flat("cz_leaf2"),
        "cz_patch": _patchwork(mb, ("cz_brick", "cz_mustard", "cz_teal", "cz_cream", "cz_navy"))})


# ------------------------------------------------------------------------------------------------ furniture
def facing(x, z, tx, tz):
    """The yaw that turns a piece's front (+z) from (x, z) to (tx, tz)."""
    return math.degrees(math.atan2(tx - x, tz - z))


class Room:
    def __init__(self, mh, ctx):
        self.mh, self.mb, self.b, self.ctx = mh, mh.mb, ctx.b, ctx
        self.rng = random.Random("living room")

    def lamp(self, x, y, z, strength, reach):
        self.mh.LAMPS.append((x, y, z, strength, reach))

    def box(self, x, z, yaw, at, size, mat, turn=0.0, pitch=0.0):
        """A box in a piece's own frame: the piece stands at (x, z) turned by yaw, `at` is from its middle."""
        r = self.mb.rot((at[0], 0, at[2]), yaw, 0)
        self.b.box((x + r[0], at[1], z + r[2]), size, yaw=yaw + turn, pitch=pitch, style=self.mb._solid(mat))

    def rug(self, x, z, w, d, name, yaw=0.0, y=0.014):
        mb, (u0, v0, u1, v1) = self.mb, self.ctx.decals.regions[name]
        pts = [mb.v_add(mb.rot((sx * w / 2, 0, sz * d / 2), yaw, 0), (x, y, z)) for sx, sz in ((-1, -1), (1, -1), (1, 1), (-1, 1))]

        def uv(ps, n):
            out = []
            for p in ps:
                q = mb.rot((p[0] - x, 0, p[2] - z), -yaw, 0)
                out.append((u0 + (u1 - u0) * (q[0] / w + 0.5), v0 + (v1 - v0) * (q[2] / d + 0.5)))
            return out
        self.b.poly(pts, (0, 1, 0), "decals", uv)

    def sofa(self, x, z, yaw, mat, cushions, w=2.2, throw=False):
        mb, b = self.mb, self.b

        def box(px, py, pz, sx, sy, sz, m, turn=0.0, pitch=0.0):
            self.box(x, z, yaw, (px, py, pz), (sx, sy, sz), m, turn, pitch)
        box(0, 0.2, 0, w, 0.28, 0.9, mat)
        box(0, 0.62, -0.38, w, 0.66, 0.22, mat)
        for s in (-1, 1):
            box(s * (w / 2 - 0.1), 0.42, 0, 0.22, 0.42, 0.92, mat)
            for e in (-1, 1):
                box(s * (w / 2 - 0.12), 0.03, e * 0.36, 0.08, 0.06, 0.08, "bk_cable")
        half = (w - 0.44) / 2
        for k in range(2):
            cx = -w / 2 + 0.22 + half * (k + 0.5)
            box(cx, 0.41, 0.07, half - 0.03, 0.16, 0.7, mat)
            box(cx * 1.35, 0.68, -0.16, 0.42, 0.4, 0.14, cushions[k % len(cushions)], turn=8 - 16 * k, pitch=-16)
        if throw:                                                      # a patchwork blanket over the back
            box(0, 0.96, -0.38, 0.7, 0.03, 0.27, "cz_patch")
            box(0, 0.72, -0.255, 0.7, 0.48, 0.03, "cz_patch")
        self.mh.block(x, 0.0, z, w, 0.5, 0.9, yaw)
        r = mb.rot((0, 0, -0.38), yaw, 0)
        self.mh.block(x + r[0], 0.0, z + r[2], w, 0.95, 0.22, yaw)
        SOFAS.append((x, z, yaw, w))

    def pouf(self, x, z, mat, r=0.36, h=0.36):
        self.mh.prism(self.b, x, z, [(0.0, r * 0.85), (h * 0.3, r), (h * 0.7, r), (h, r * 0.8)], mat, sides=10)
        self.mh.block(x, 0.0, z, r * 1.6, h, r * 1.6)

    def picture(self, x, z, yaw, out, y, w, h, name):
        """A picture from the hideout's sheet on the wall behind something at (x, z): `out` along its front (below 0: behind)."""
        rot, v_add = self.mb.rot, self.mb.v_add
        pts = [v_add(rot((sx * w / 2, 0, out + 0.006), yaw, 0), (x, y + sy * h / 2, z)) for sx, sy in ((-1, -1), (1, -1), (1, 1), (-1, 1))]
        self.b.poly(pts, rot((0, 0, 1), yaw, 0), "decals", self.ctx.d(name))

    def round_rug(self, x, z, r, name, y=0.014, sides=32):
        """A round rug, in rings so the lamps' light can change across it."""
        u0, v0, u1, v1 = self.ctx.decals.regions[name]

        def uv(ps, n):
            return [(u0 + (u1 - u0) * ((p[0] - x) / r / 2 + 0.5), v0 + (v1 - v0) * ((p[2] - z) / r / 2 + 0.5)) for p in ps]
        rings = (0.0, 0.34, 0.67, 1.0)
        for r0, r1 in zip(rings, rings[1:]):
            for k in range(sides):
                a, a1 = 2 * math.pi * k / sides, 2 * math.pi * (k + 1) / sides
                pts = [(x + math.cos(q) * r * e, y, z + math.sin(q) * r * e) for q, e in ((a, r0), (a, r1), (a1, r1), (a1, r0))]
                self.b.poly(pts if r0 else pts[:3], (0, 1, 0), "decals", uv)

    def paper(self, x, y, z, k, size=0.34, halo=4.0):
        paper(self.mh, self.ctx.decals, self.b, x, y, z, k, size, halo)

    def low_table(self, x, z, r=0.8):
        self.mh.prism(self.b, x, z, [(0.0, r * 0.5), (0.34, r * 0.45)], "bk_iron", sides=8)
        self.mh.prism(self.b, x, z, [(0.34, r * 0.95), (0.40, r)], "hd_steel", sides=12)
        for k, m in enumerate(("cz_teal", "cz_cream", "cz_brick")):
            a = math.radians(k * 120 + 20)
            self.b.box((x + math.sin(a) * r * 0.65, 0.455, z + math.cos(a) * r * 0.65), (0.09, 0.11, 0.09), style=self.mb._solid(m))
        self.paper(x, 0.58, z, 1, 0.26)
        TABLES.append((x, 0.62, z))
        for k in range(4):                                             # (eight-sided: room to walk round it)
            self.mh.block(x, 0.0, z, r * 1.95, 0.4, r * 0.81, k * 45.0)

    def plant(self, x, z, y=0.0, h=1.3, pot="cz_brick", leaves=11):
        solid = self.mb._solid
        STANDING.append(("plant", x, y + 0.5, z, 0.21))
        self.b.box((x, y + 0.17, z), (0.36, 0.34, 0.36), style=solid(pot))
        self.b.box((x, y + 0.35, z), (0.42, 0.06, 0.42), style=solid(pot))
        u0, v0, u1, v1 = self.ctx.decals.regions["soil"]
        soil = ((u0 + u1) / 2, (v0 + v1) / 2)
        self.b.box((x, y + 0.375, z), (0.34, 0.03, 0.34), style=lambda n, m, q: ("decals", lambda ps, nn: [soil] * len(ps)))
        # (0.41.46, owner: "what in the plant": the leaves hung in the air round the pot. Each one grows out of the
        # soil now: up its stalk, then bent over outwards.)
        foot = y + 0.37
        for k in range(leaves):
            a, t = k * 137.5, 0.35 + 0.65 * self.rng.random()
            mat = solid(("cz_leaf", "cz_leaf2")[k % 2])
            lean, at = self.rng.uniform(58, 78), (x, foot, z)
            for part, (ln, wide) in enumerate(((h * 0.42 * t, 0.07), (h * 0.3 * t, 0.11))):
                d = self.mb.rot((0.0, 0.0, 1.0), a, -lean)
                mid = tuple(at[i] + d[i] * ln / 2 for i in range(3))
                self.b.box(mid, (wide, 0.035, ln + 0.03), yaw=a, pitch=-lean, style=mat)
                at = tuple(at[i] + d[i] * ln for i in range(3))
                lean -= self.rng.uniform(28, 48)
        if y == 0.0:
            self.mh.block(x, 0.0, z, 0.42, 0.45, 0.42)

    def shelf(self, x, z, yaw, w=1.8, h=1.9):
        """A steel bookshelf with a plant on top."""
        rng = self.rng
        for s in (-1, 1):
            self.box(x, z, yaw, (s * w / 2, h / 2, 0), (0.05, h, 0.34), "bk_iron")
        for k in range(5):
            y = 0.08 + k * (h - 0.1) / 4
            self.box(x, z, yaw, (0, y, 0), (w, 0.04, 0.34), "hd_steel")
            u = -w / 2 + 0.08
            while k < 4 and u < w / 2 - 0.12:
                if rng.random() < 0.14:
                    u += 0.22
                    continue
                t, tall = rng.uniform(0.06, 0.12), rng.uniform(0.22, 0.34)
                self.box(x, z, yaw, (u + t / 2, y + 0.02 + tall / 2, 0.02), (t, tall, 0.24),
                         rng.choice(("cz_brick", "cz_teal", "cz_mustard", "cz_cream", "cz_navy", "cz_rose")))
                u += t + 0.006
        self.plant(x, z, y=h, h=0.5, pot="cz_cream", leaves=8)
        self.mh.block(x, 0.0, z, w + 0.05, h, 0.34, yaw)

    def cloth(self, a1, a2, c1, c2, sag, mat, n=8):
        """A length of cloth hung from edge a1-a2 to edge c1-c2, sagging, drawn from both sides."""
        mb = self.mb
        for k in range(n):
            q = [_sag(a1, c1, k / n, sag), _sag(a2, c2, k / n, sag), _sag(a2, c2, (k + 1) / n, sag), _sag(a1, c1, (k + 1) / n, sag)]
            nrm = mb.norm(mb.cross(mb.v_sub(q[1], q[0]), mb.v_sub(q[3], q[0])))
            for side in (1, -1):
                self.b.poly(list(q), mb.v_scale(nrm, side), mat, mb.uv_world(2.0))

    def rope(self, a, c, sag, n=12):
        pts = [_sag(a, c, k / n, sag) for k in range(n + 1)]
        for p, q in zip(pts, pts[1:]):
            self.mh.pipe(self.b, p, q, "bk_cable", 0.015)

    def bunting(self, a, c, sag=0.5):
        mb, n = self.mb, max(4, int(math.dist(a, c) / 0.45))
        self.rope(a, c, sag)
        side = mb.norm((c[2] - a[2], 0.0, -(c[0] - a[0])))
        for k in range(n):
            p, q = _sag(a, c, (k + 0.12) / n, sag), _sag(a, c, (k + 0.88) / n, sag)
            tip = ((p[0] + q[0]) / 2, (p[1] + q[1]) / 2 - 0.36, (p[2] + q[2]) / 2)
            for s in (1, -1):
                self.b.poly([p, q, tip], mb.v_scale(side, s), ("cz_brick", "cz_mustard", "cz_teal", "cz_cream")[k % 4], mb.uv_world(1.0))

    def hung(self, x, y, z, k, size=0.42):
        """A paper lantern on a cord from the tunnel's roof."""
        self.paper(x, y, z, k, size)
        self.mh.pipe(self.b, (x, y + size * 0.55, z), (x, (self.mh.tunnel_roof(x, z) or 5.4) + 0.05, z), "bk_cable", 0.012)


def _sag(a, c, t, s):
    return (a[0] + (c[0] - a[0]) * t, a[1] + (c[1] - a[1]) * t - s * 4 * t * (1 - t), a[2] + (c[2] - a[2]) * t)


def paper(mh, decals, b, x, y, z, k, size=0.34, halo=4.0):
    """A paper lantern (the lantern market's, owner's pick): two crossed boxes in one colour under a black cap. It glows
    in its colour (hideout_glow.gd) but bakes no light: the room keeps its warm white."""
    name, _, rgb = PAPER[k % len(PAPER)]
    u0, v0, u1, v1 = decals.regions["paper_" + name]
    middle = ((u0 + u1) / 2, (v0 + v1) / 2)
    b.group = mh.bake_light.GLOW
    for yaw, e in ((0.0, (size, size * 0.62, size)), (45.0, (size * 0.72, size, size * 0.72))):
        b.box((x, y, z), e, yaw=yaw, style=lambda n, m, q: ("decals", lambda ps, nn: [middle] * len(ps)))
    b.group = None
    b.box((x, y + size * 0.55, z), (size * 0.4, 0.04, size * 0.4), style=mh.mb._solid("bk_cable"))
    LANTERNS.append((x, y, z, size * halo) + rgb)


def out_from_wall(mh, x, z):
    """Which way (unit x, z) is out over the floor from a post by a wall: a tunnel's middle line, or the hall's middle."""
    for t in mh.LAY.tunnels:
        u, a = t.local((x, 0.0, z))
        if abs(u) <= t.hw and t.a0 <= a <= t.a1:
            return (-t.U[0], -t.U[1]) if u > 0 else (t.U[0], t.U[1])
    ln = math.hypot(x, z)
    return -x / ln, -z / ln


def lantern_post(mh, ctx, x, z, strength=1.1, reach=3.0, y0=0.0, k=0):
    """A paper lantern hung off a post in a stone. Its arm reaches out over the floor (0.41.23, owner: "this light in the
    hideout is like backwards"). These do light the room, warm white like the rest."""
    mb, b = mh.mb, ctx.b
    dx, dz = out_from_wall(mh, x, z)
    lx, lz = x + dx * 0.36, z + dz * 0.36
    mh.pipe(b, (x, y0, z), (x, y0 + 1.95, z), "bk_iron", 0.06)
    mh.pipe(b, (x, y0 + 1.95, z), (x + dx * 0.38, y0 + 1.95, z + dz * 0.38), "bk_iron", 0.04)
    mh.pipe(b, (lx, y0 + 1.95, lz), (lx, y0 + 1.8, lz), "bk_cable", 0.015)
    b.box((x, y0 + 0.05, z), (0.4, 0.1, 0.4), yaw=-math.degrees(math.atan2(dz, dx)), style=mb._solid("bk_iron"))
    paper(mh, ctx.decals, b, lx, y0 + 1.62, lz, k, 0.34)
    lamp = (lx, y0 + 1.62, lz, strength, reach)
    STANDING.extend([("lantern post", x, y0 + 0.5, z, 0.2), ("lantern", lx, y0 + 1.62, lz, 0.17)])
    mh.LAMPS.append(lamp)
    UNSEEN.add(lamp)


def forget():
    """Before a build: nothing placed yet."""
    for kept in (SOFAS, TABLES, LANTERNS, STANDING, UNSEEN):
        kept.clear()


def string_light(mh, a, c, sag, every, strength, reach=2.6):
    """The light of a string of bulbs from a to c, without the string: paper lanterns hang there instead."""
    n = max(2, int(math.dist(a, c) / every))
    for k in range(1, n):
        p = _sag(a, c, k / n, sag)
        lamp = (p[0], p[1] - 0.15, p[2], strength, reach)
        mh.LAMPS.append(lamp)
        UNSEEN.add(lamp)


def dress(mh, ctx):
    """The lounge, the war table's rug, the seat by the pillar, plants, the tent, the lanterns and the rugs."""
    c = Room(mh, ctx)
    px, pz = LOUNGE

    def wall(y, deg):
        return mh.wall_at(y, math.radians(deg))

    def round_table(deg, r):
        a = math.radians(deg)
        return px + math.cos(a) * r, pz + math.sin(a) * r
    c.round_rug(px, pz, 2.75, "rug_braided")
    c.low_table(px, pz)
    # (0.41.46, owner: "couch and da bookshelf in the wall": the tunnel mouths' concrete stands 2.4 m out from the rock
    # here, and the yellow sofa and both shelves were in it. mh.buried() says so when something is.)
    for deg, mat, cushions, throw in ((124, "cz_teal", ("cz_cream", "cz_patch"), True), (180, "cz_mustard", ("cz_cream", "cz_brick"), False),
                                      (255, "cz_rose", ("cz_cream", "cz_patch"), True)):
        x, z = round_table(deg, {124: 2.6, 180: 2.72}.get(deg, 3.0))          # (the walls are right behind those two)
        c.sofa(x, z, facing(x, z, px, pz), mat, cushions, throw=throw)
    for deg, mat in ((320, "cz_brick"), (25, "cz_mustard")):
        c.pouf(*round_table(deg, 2.4), mat)
    lantern_post(mh, ctx, px - 3.2, pz + 1.95, 1.5, 3.6, k=1)
    lantern_post(mh, ctx, px - 2.6, pz - 2.7, 1.3, 3.2, k=0)
    mess, market = mh.LAY.tunnels[3], mh.LAY.tunnels[1]
    # (0.43.4: both shelves beside the mouths' steel beams, not in them)
    c.shelf(-6.2, mess.a0 - mess.lip - 0.19, 180.0, w=0.7)
    # A reading corner on the other side of the market's mouth, where the stats board stood.
    rx = -(market.a0 - market.lip)
    c.shelf(rx + 0.19, -6.62, 90.0, w=1.5)
    c.rug(rx + 1.5, -6.2, 2.6, 1.95, "rug_beni", 90.0)
    c.sofa(rx + 2.6, -7.3, facing(rx + 2.6, -7.3, rx + 1.2, -5.6), "cz_navy", ("cz_mustard", "cz_cream"), w=1.5)
    lantern_post(mh, ctx, rx + 0.45, -7.7, 1.3, 3.2, k=1)
    c.rug(mh.LAY.war_table[0], mh.LAY.war_table[1], 8.0, 6.0, "rug_overdyed")
    c.rug(0.0, 6.6, 3.0, 4.5, "rug_oushak")
    c.sofa(9.0, 4.15, 250.0, "cz_brick", ("cz_mustard", "cz_cream"), throw=True)
    c.rug(7.95, 3.8, 3.0, 2.25, "rug_beni", 70.0)
    lantern_post(mh, ctx, 9.1, 6.3, 1.3, 3.2, k=2)
    for k, (x, z) in enumerate(((-3.2, 9.8), (4.5, 10.6), (-10.9, 3.4), (-10.6, -4.4), (8.8, -5.4), (5.95, -10.75), (-5.95, -10.75),
                                (4.4, 12.6), (-4.4, 21.6), (4.4, 17.4))):
        c.plant(x, z, pot=("cz_brick", "cz_cream", "cz_teal")[k % 3])
    # A tent of cloth under the rock.
    top = (0.0, 8.4, -1.5)

    def rim(deg):
        return top[0] + math.cos(math.radians(deg)) * 0.8, top[1], top[2] + math.sin(math.radians(deg)) * 0.8
    for k in range(12):
        q0, q1 = k * 30 + 4, k * 30 + 26
        c.cloth(rim(q0), rim(q1), wall(6.6, q0), wall(6.6, q1), 1.1, ("cz_cream", "cz_mustard", "cz_cream", "cz_rose")[k % 4])
    # The lantern market's lanterns: on ropes across the hall, and in rows down the traders' tunnel and over the mess.
    k, sizes = 0, random.Random("lanterns")
    for q0, q1, y in ((15, 165, 5.4), (50, 230, 5.9), (75, 285, 5.6), (130, 320, 6.0), (195, 345, 5.4), (100, 200, 5.0), (350, 60, 5.0)):
        a, e = wall(y, q0), wall(y, q1)
        n = max(4, int(math.dist(a, e) / 1.9))
        c.rope(a, e, 1.0)
        for i in range(1, n):
            p = _sag(a, e, i / n, 1.0)
            if math.hypot(p[0], p[2] + 1.5) < 2.0 or in_concrete(mh, p):       # (clear of the war table's own lamps)
                continue
            c.paper(p[0], p[1] - 0.3, p[2], k, sizes.choice((0.34, 0.44, 0.56)))
            k += 1
    for x in (-15.2, -19.8, -24.4, -29.0, -33.6):
        for i, z in enumerate((-1.7, 0.0, 1.7)):
            c.hung(x, 3.9 + 0.25 * (i == 1), z, int(1.2 - x) + i * 2)
    for z in (15.2, 17.9, 20.9, 23.9):
        for i, x in enumerate((-1.8, 1.8)):
            c.hung(x, 3.5, z, int(z) + i * 2, 0.4)
    # (0.41.46: the armory had none of this and felt like a corridor: lanterns down it, towards the hidden door)
    for x in (14.6, 19.2, 23.8, 28.4):
        for i, z in enumerate((-1.6, 1.6)):
            c.hung(x, 3.7, z, int(x) + i * 2, 0.4)
    for k in range(3):
        c.rug(15.4 + k * 4.9, 0.0, 4.6, 2.0, "rug_runner")
    your_room(mh, c)
    crew_things(mh, c)
    for x in (-13.6, -22.1, -31.3):
        c.bunting((x, 4.5, -4.2), (x, 4.5, 4.2))
    # Runners down the traders' tunnel, and rugs under the mess tables and by the TV.
    for k in range(4):
        c.rug(-16.5 - k * 4.9, 0.0, 4.6, 2.0, "rug_runner")
    for x, z in mh.mess_tables():
        c.rug(x, z, 4.0, 2.4, "rug_bordered")
    c.rug(-2.9, 24.75, 3.4, 2.7, "rug_beni")


def your_room(mh, c):
    """Your room's front, unlike any other door down here (0.41.46): a red frame, a sign with your name on it
    (scripts/hideout_decor.gd writes it), a lantern and a plant each side and a mat. Inside: your_loft()."""
    mb, b, solid = mh.mb, c.b, mh.mb._solid
    x, (d0, d1), out = mh.ROOM_E, mh.ROOM_DOOR, mh.ROOM_E + 0.06
    for z in (d0 - 0.07, d1 + 0.07):
        b.box((x, 1.13, z), (0.2, 2.26, 0.14), style=solid("cz_brick"))
        mh.block(x, 0.0, z, 0.2, 2.26, 0.14)
    b.box((x, 2.3, (d0 + d1) / 2), (0.22, 0.14, d1 - d0 + 0.36), style=solid("cz_brick"))
    b.box((out + 0.02, 2.58, (d0 + d1) / 2), (0.04, 0.34, 1.7), style=solid("cz_brick"))              # the name's board
    for k, z in enumerate((d0 - 0.45, d1 + 0.45)):
        mh.pipe(b, (out, 2.15, z), (out + 0.32, 2.15, z), "bk_iron", 0.035)
        c.paper(out + 0.3, 1.9, z, 1, 0.3, halo=2.2)     # (a small glow: a bigger one came through the wall into the room)
        c.lamp(out + 0.3, 1.9, z, 0.5, 2.2)
        UNSEEN.add(mh.LAMPS[-1])
        c.plant(out + 0.3, z, pot=("cz_teal", "cz_cream")[k], h=1.0)
    c.round_rug(out + 0.75, (d0 + d1) / 2, 0.6, "rug_braided", sides=20)
    your_loft(mh, c)


def desk(mh, c, x, z, yaw, w=1.5):
    """A steel desk, its back to the wall: papers, a mug, books, a paper lantern."""
    def box(at, size, mat, turn=0.0):
        c.box(x, z, yaw, at, size, mat, turn)
    box((0, 0.76, 0), (w, 0.05, 0.66), "hd_steel")
    for sx in (-1, 1):
        for sz in (-0.27, 0.27):
            box((sx * (w / 2 - 0.07), 0.37, sz), (0.05, 0.74, 0.05), "bk_iron")
    mh.block(x, 0.0, z, w, 0.8, 0.66, yaw)
    r = c.mb.rot((-w / 2 + 0.22, 0, -0.12), yaw, 0)
    c.paper(x + r[0], 0.92, z + r[2], 3, 0.22)
    box((0.1, 0.79, 0.06), (0.42, 0.01, 0.3), "bone", 6.0)
    box((w / 2 - 0.22, 0.835, 0.15), (0.09, 0.1, 0.09), "cz_teal")
    for k, mat in enumerate(("cz_brick", "cz_navy", "cz_mustard")):
        box((w / 2 - 0.24, 0.805 + k * 0.045, -0.16), (0.26, 0.04, 0.19), mat, k * 9.0 - 8.0)


def bed(mh, c, x, z, yaw, w, y=0.0):
    """A bed with its head at its -z end (x, z: its middle), 2.05 m long: a steel frame, a mattress, a pillow. Its
    blanket is Decor's (scripts/hideout_decor.gd)."""
    ln = 2.05
    c.box(x, z, yaw, (0, y + 0.29, 0), (w, 0.1, ln), "bk_iron")
    c.box(x, z, yaw, (0, y + 0.43, 0.04), (w - 0.06, 0.18, ln - 0.14), "cz_cream")
    c.box(x, z, yaw, (0, y + 0.57, -ln / 2 + 0.34), (0.58, 0.12, 0.36), "bone", 5.0)


def fairy_lights(mh, c, z, sag, every):
    """A string of them across the room at z (they stay on with the lights off)."""
    n = len(mh.LAMPS)
    mh.string_lights(c.b, (mh.ROOM_E - 0.06, 2.62, z), (-mh.HALL_HW + 0.06, 2.62, z), sag=sag, every=every, strength=0.22, reach=1.9)
    mh.DARK_GLOWS.extend(lamp[:3] for lamp in mh.LAMPS[n:])


def nightstand(mh, c, x, z):
    c.b.box((x, 0.25, z), (0.44, 0.5, 0.44), style=c.mb._solid("cz_brick"))
    c.b.box((x, 0.515, z), (0.48, 0.03, 0.48), style=c.mb._solid("hd_steel"))
    mh.block(x, 0.0, z, 0.44, 0.53, 0.44)


def your_loft(mh, c):
    """Inside your room (owner, 2027-01-02: "the layout for the room is really weird"; the bunk stood in front of the door
    and cut it in two; picked the loft of three). A loft: the bed up high across the end with the desk under it, steps of crates up to it, a lounge in the rest."""
    zn, zs = mh.ROOM_N + 0.06, 32.34
    bed(mh, c, -3.9, zs - 0.58, 90.0, 1.1, y=1.24)
    for x in (-4.89, -2.9):
        for z in (zs - 0.05, zs - 1.1):
            mh.pipe(c.b, (x, 0.0, z), (x, 2.3, z), "cz_brick", 0.07)
    for y in (2.0, 2.27):
        mh.pipe(c.b, (-4.89, y, zs - 1.1), (-3.45, y, zs - 1.1), "cz_brick", 0.04)
    mh.pipe(c.b, (-3.45, 1.55, zs - 1.1), (-3.45, 2.27, zs - 1.1), "cz_brick", 0.04)
    mh.block(-3.9, 1.5, zs - 0.58, 2.05, 0.28, 1.1)
    desk(mh, c, -3.9, zs - 0.35, 180.0, w=1.8)
    c.pouf(-3.9, zs - 1.0, "cz_mustard", r=0.26, h=0.44)
    for z, h in ((zs - 0.35, 1.12), (zs - 1.0, 0.56)):
        mh.crate(c.b, -2.45, 0.0, z, 0.62, h, 0.62, mat="olive")
        mh.block(-2.45, 0.0, z, 0.64, h + 0.02, 0.64)
    c.rug(-3.3, 28.3, 2.5, 2.2, "rug_beni")
    c.sofa(-3.75, zn + 0.5, 0.0, "cz_teal", ("cz_mustard", "cz_cream"), w=2.1, throw=True)
    c.shelf(-2.1, zn + 0.18, 0.0, w=0.9)
    nightstand(mh, c, -4.68, 29.3)
    c.pouf(-2.4, 27.9, "cz_brick")
    fairy_lights(mh, c, 30.95, 0.15, 0.7)
    mh.hang((-3.2, 2.45, 28.55), 1.0, 0.9, 3.2, shaded=True)
    c.lamp(-3.9, 1.1, zs - 0.6, 0.35, 1.6)
    UNSEEN.add(mh.LAMPS[-1])


def crew_things(mh, c):
    """Something of their own in each of the crew's four rooms (each was a bunk between two bare walls): a reader, a
    tinkerer, one who trains and one who plays the guitar."""
    b, solid = c.b, mh.mb._solid
    n1, n2 = 32.46, 34.96                                              # the rooms' north walls
    c.shelf(-4.2, n1 + 0.18, 0.0, w=1.2)
    c.plant(-3.3, n1 + 0.28, pot="cz_teal", h=0.9)
    c.round_rug(-2.75, n1 + 0.95, 0.6, "rug_braided", sides=20)
    x, z = -3.9, n2 + 0.33                                             # a workbench: a toolbox, a radio in bits
    b.box((x, 0.8, z), (1.4, 0.06, 0.6), style=solid("hd_steel"))
    for sx in (-0.64, 0.64):
        for sz in (-0.24, 0.24):
            b.box((x + sx, 0.385, z + sz), (0.05, 0.77, 0.05), style=solid("bk_iron"))
    mh.block(x, 0.0, z, 1.4, 0.83, 0.6)
    b.box((x - 0.4, 0.94, z - 0.05), (0.46, 0.22, 0.24), style=solid("cz_brick"))
    b.box((x - 0.4, 1.085, z - 0.05), (0.3, 0.07, 0.04), style=solid("bk_iron"))
    b.box((x + 0.15, 0.9, z - 0.08), (0.32, 0.14, 0.18), yaw=12.0, style=solid("bk_iron"))
    for k, mat in enumerate(("cz_mustard", "steel_light", "cz_teal", "steel_light")):
        b.box((x + 0.35 + 0.07 * k, 0.845, z + 0.12 - 0.05 * (k % 2)), (0.05, 0.03, 0.09), yaw=k * 35.0, style=solid(mat))
    c.picture(x, z, 0.0, -0.33, 1.7, 0.72, 1.0, "tn_poster_go")
    c.rug(-2.8, n2 + 0.75, 1.5, 1.0, "rug_bordered")
    b.box((3.3, 0.012, n1 + 0.72), (2.2, 0.024, 1.1), style=solid("bk_cable"))             # a mat and weights
    for k, (x, r) in enumerate(((3.9, 0.13), (4.25, 0.11), (4.55, 0.09))):
        for s in (-1, 1):
            b.box((x, r + 0.024, n1 + 0.3 + s * 0.14), (r * 2, r * 2, 0.1), style=solid("bk_cable"))
        b.box((x, r + 0.024, n1 + 0.3), (0.035, 0.035, 0.2), style=solid("steel_light"))
    c.picture(3.2, n1, 0.0, 0.0, 1.7, 0.72, 1.0, "tn_poster_aim")
    x, z = 4.3, n2 + 0.22                                              # an amp and the guitar against it
    b.box((x, 0.33, z), (0.62, 0.62, 0.34), style=solid("bk_iron"))
    b.box((x, 0.28, z + 0.175), (0.52, 0.42, 0.02), style=solid("cz_rose"))
    for k in range(4):
        b.box((x - 0.18 + k * 0.12, 0.58, z + 0.178), (0.04, 0.04, 0.02), style=solid("bone"))
    mh.block(x, 0.0, z, 0.62, 0.64, 0.34)
    gx, gz = 3.62, n2 + 0.2
    for y, w, h, mat in ((0.24, 0.38, 0.34, "cz_mustard"), (0.5, 0.29, 0.24, "cz_mustard"), (0.88, 0.06, 0.6, "bk_iron"), (1.22, 0.1, 0.14, "bk_iron")):
        b.box((gx, y, gz - (y - 0.24) * 0.13), (w, h, 0.09 if w > 0.2 else 0.04), pitch=7.5, style=solid(mat))
    b.box((gx, 0.42, gz + 0.03), (0.11, 0.11, 0.02), pitch=7.5, style=solid("bk_cable"))
    c.picture(2.7, n2, 0.0, 0.0, 1.7, 0.72, 1.0, "tn_poster_rest")
    c.round_rug(3.0, n2 + 0.75, 0.55, "rug_braided", sides=20)


def in_concrete(mh, p):
    """Is p inside the concrete round a tunnel's mouth (out of sight)?"""
    for t in mh.LAY.tunnels:
        u, a = t.local(p)
        if (a > t.a0 - t.lip - 0.4 and abs(u) < t.hw + 2.4 and p[1] < t.crown + 2.6
                and not (abs(u) < t.hw and p[1] - t.off(a) < t.arch(u))):
            return True
    return False


def seat_rows():
    """Two places on each sofa: (x, y, z, the way you face as Godot's yaw)."""
    out = []
    for x, z, yaw, w in SOFAS:
        a = math.radians(yaw)
        for e in (-0.45, 0.45):
            out.append((x + math.cos(a) * e + math.sin(a) * 0.05, 0.49, z - math.sin(a) * e + math.cos(a) * 0.05, yaw + 180.0))
    return out


def glow_rows(mh, kept_lit):
    """The soft glow round every bulb and lantern: x, y, z, size, r, g, b, and 1 if it stays with the lights off
    (`kept_lit`: the fairy lights over the bunks; and the lantern on the low table)."""
    out = []
    keep = {tuple(round(v, 2) for v in p) for p in kept_lit}
    for l in mh.LAMPS:
        if tuple(l) in UNSEEN or l[3:5] == (0.5, 2.4) or in_concrete(mh, l):       # (no bulb there, the TV, buried)
            continue
        out.append((l[0], l[1] + 0.05, l[2], 0.55 + l[3] * 0.8) + BULB + (1.0 if tuple(round(v, 2) for v in l[:3]) in keep else 0.0,))
    tables = {(t[0], t[2]) for t in TABLES}
    for x, y, z, size, r, g, b in LANTERNS:
        out.append((x, y, z, size, r, g, b, 1.0 if (x, z) in tables else 0.0))
    return out
