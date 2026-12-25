"""The hideout's campfire look (owner 2026-12-23, picked B "Campfire cave" from pictures rendered in the game: "I want
it to be cozy, nice to be in there"): calm stone and flagstones instead of specks, lamp light with a colour, a fire pit
with sofas and rugs in the hall's empty south-west corner, lanterns, and tiny lights like stars on the rock.

make_hideout.py calls it: `paint(mb)` for the textures, `dress(mh, ctx)` for the furniture, `shade` for the light. The
fire itself, its sound and the glow round every bulb are drawn by scripts/hideout_glow.gd from what `glow_rows` lists.
"""
import math
import random

import numpy as np

SHADOW = (0.17, 0.155, 0.20)        # what a spot no lamp reaches still gets: a little cool, so the lamps look warm
BULB = (1.0, 0.77, 0.52)            # the lamps' colour
FIRE = (1.0, 0.58, 0.28)            # the campfire's
GAIN = 1.1
PIT = (-6.6, 6.4)                   # the fire pit's middle (x, z)
SOFAS = []                          # (x, z, yaw, width): sofas by the fire and by the pillar, for the seats
FIRES = []                          # (x, y, z) of the fire pit's flames
COLOURS = {}                        # a lamp's place -> its colour, when it isn't BULB
STARS = []                          # the tiny lights on the rock


# ------------------------------------------------------------------------------------------------ light
def lamp_colours(lamps):
    return np.array([COLOURS.get(tuple(round(v, 2) for v in l[:3]), BULB) for l in lamps]).reshape(-1, 3)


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


def rug_painter(ground, a, b, cream="cz_cream"):
    """A woven rug: a striped edge with a row of tufts, four stepped diamonds in the middle."""
    def paint(c):
        c.rect(0, 0, 64, 64, ground)
        for k, col in enumerate((cream, a, a, cream)):
            c.frame(k, k, 64 - k, 64 - k, col)
        for y in range(4, 60):
            for x in range(4, 60):
                d = abs((x - 4) % 28 - 13.5) + abs((y - 4) % 28 - 13.5)
                if d < 4:
                    c.put(x, y, cream)
                elif d < 8:
                    c.put(x, y, b)
                elif 10 < d < 13:
                    c.put(x, y, a)
        for x in range(4, 60, 2):
            for y in (5, 6, 57, 58):
                c.put(x, y, cream)
    return paint


RUGS = {"rug_red": ("cz_brick", "cz_navy", "cz_mustard"), "rug_navy": ("cz_navy", "cz_brick", "cz_teal"),
        "rug_teal": ("cz_teal", "cz_mustard", "cz_brick"), "rug_plum": ("cz_plum", "cz_teal", "cz_mustard")}


def paint(mb):
    """The kit textures. (The sheet they all share is nearly full, so the rugs are in the hideout's own picture sheet.)"""
    mb.PALETTE.update({
        "cz_r0": "746b64", "cz_r1": "7e746b", "cz_r2": "69615c", "cz_r3": "56504d",                    # rock
        "cz_g0": "7d7060", "cz_g1": "877968", "cz_g2": "6a5f53",                                      # flagstones
        "cz_w0": "8c7f6d", "cz_w1": "938672", "cz_w2": "857866", "cz_w3": "776b5b",                    # concrete
        "cz_n0": "5d5a3c", "cz_n1": "555235",                                                        # its olive band
        "cz_mustard": "c9952f", "cz_mustard2": "b5842a", "cz_brick": "a8492f", "cz_brick2": "8f3c27",
        "cz_teal": "2f6f70", "cz_teal2": "285f60", "cz_cream": "e4d6b8", "cz_cream2": "d6c6a4",
        "cz_navy": "33415f", "cz_navy2": "2a3650", "cz_plum": "6d3b5a"})
    flags = _stone(mb, "cz_g0", "cz_g1", "cz_g0", "cz_g2", 34)
    mb.KIT.update({
        "bk_rock": _stone(mb, "cz_r0", "cz_r1", "cz_r2", "cz_r3", 20), "bk_ground": flags, "bk_dirt": flags,
        "bk_old": _plaster(mb, "cz_w0", "cz_w1", "cz_w2", "cz_w3"), "bk_old_ceiling": _plaster(mb, "cz_w0", "cz_w1", "cz_w2"),
        "bk_band": _plaster(mb, "cz_n0", "cz_n0", "cz_n1"),
        "cz_mustard": _weave(mb, "cz_mustard", "cz_mustard2"), "cz_brick": _weave(mb, "cz_brick", "cz_brick2"),
        "cz_teal": _weave(mb, "cz_teal", "cz_teal2"), "cz_cream": _weave(mb, "cz_cream", "cz_cream2"),
        "cz_navy": _weave(mb, "cz_navy", "cz_navy2"),
        "cz_patch": _patchwork(mb, ("cz_brick", "cz_mustard", "cz_teal", "cz_cream", "cz_navy"))})


# ------------------------------------------------------------------------------------------------ furniture
def facing(x, z, tx, tz):
    """The yaw that turns a piece's front (+z) from (x, z) to (tx, tz)."""
    return math.degrees(math.atan2(tx - x, tz - z))


class Camp:
    def __init__(self, mh, ctx):
        self.mh, self.mb, self.b, self.ctx = mh, mh.mb, ctx.b, ctx
        self.rng = random.Random("campfire")

    def lamp(self, x, y, z, strength, reach, colour=None):
        self.mh.LAMPS.append((x, y, z, strength, reach))
        if colour:
            COLOURS[(round(x, 2), round(y, 2), round(z, 2))] = colour

    def bright(self, c, size, mat, yaw=0.0):
        """A box that lights itself."""
        self.b.group = self.mh.bake_light.GLOW
        self.b.box(c, size, yaw=yaw, style=self.mb._solid(mat))
        self.b.group = None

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
            r = mb.rot((px, 0, pz), yaw, 0)
            b.box((x + r[0], py, z + r[2]), (sx, sy, sz), yaw=yaw + turn, pitch=pitch, style=mb._solid(m))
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

    def lantern(self, x, y, z, strength=0.7, reach=2.4, size=0.24):
        self.bright((x, y, z), (size, size * 1.2, size), "bone")
        for dy in (-0.66, 0.66):
            self.b.box((x, y + dy * size, z), (size * 1.18, size * 0.14, size * 1.18), style=self.mb._solid("bk_cable"))
        self.lamp(x, y, z, strength, reach)

    def fire_pit(self, x, z):
        """A ring of stones, ash and crossed logs (the flames are scripts/hideout_glow.gd's: they move)."""
        mb, b, rng = self.mb, self.b, self.rng
        for k in range(11):
            a = 2 * math.pi * k / 11
            b.box((x + math.cos(a) * 0.82, 0.14, z + math.sin(a) * 0.82), (0.42, 0.32, 0.36),
                  yaw=-math.degrees(a) + 90 + rng.uniform(-8, 8), pitch=rng.uniform(-6, 6), style=mb._solid("bk_rock"))
        self.mh.prism(b, x, z, [(0.0, 0.76), (0.05, 0.72)], "bk_cable", sides=11)
        for k in range(5):
            b.box((x, 0.2, z), (0.13, 0.13, 1.0), yaw=k * 36, pitch=14, style=mb._solid("hd_log"))
        for k in range(4):                                             # (eight-sided: room to walk round it)
            self.mh.block(x, 0.0, z, 2.0, 0.7, 0.83, k * 45.0)
        self.lamp(x, 0.95, z, 2.7, 4.0, FIRE)
        FIRES.append((x, 0.18, z))


def out_from_wall(mh, x, z):
    """Which way (unit x, z) is out over the floor from a post by a wall: a tunnel's middle line, or the hall's middle."""
    for t in mh.LAY.tunnels:
        u, a = t.local((x, 0.0, z))
        if abs(u) <= t.hw and t.a0 <= a <= t.a1:
            return (-t.U[0], -t.U[1]) if u > 0 else (t.U[0], t.U[1])
    ln = math.hypot(x, z)
    return -x / ln, -z / ln


def lantern_post(mh, b, x, z, strength=1.1, reach=3.0, y0=0.0):
    """A lantern hung off a post in a stone, in place of the yellow work lamps on tripods. Its arm reaches out over the
    floor (0.41.23, owner: "this light in the hideout is like backwards": they all pointed the same way, some at the wall)."""
    mb = mh.mb
    dx, dz = out_from_wall(mh, x, z)
    yaw = -math.degrees(math.atan2(dz, dx))
    lx, lz = x + dx * 0.33, z + dz * 0.33
    mh.pipe(b, (x, y0, z), (x, y0 + 1.9, z), "bk_iron", 0.06)
    mh.pipe(b, (x, y0 + 1.9, z), (x + dx * 0.35, y0 + 1.9, z + dz * 0.35), "bk_iron", 0.04)
    mh.pipe(b, (lx, y0 + 1.9, lz), (lx, y0 + 1.78, lz), "bk_cable", 0.015)
    b.box((x, y0 + 0.05, z), (0.4, 0.1, 0.4), yaw=yaw, style=mb._solid("bk_rock"))
    b.group = mh.bake_light.GLOW
    b.box((lx, y0 + 1.62, lz), (0.24, 0.288, 0.24), yaw=yaw, style=mb._solid("bone"))
    b.group = None
    for dy in (-0.16, 0.16):
        b.box((lx, y0 + 1.62 + dy, lz), (0.283, 0.034, 0.283), yaw=yaw, style=mb._solid("bk_cable"))
    mh.LAMPS.append((lx, y0 + 1.62, lz, strength, reach))


def dress(mh, ctx):
    """The hall's corner by the fire, the rugs, the lanterns and the stars."""
    for kept in (SOFAS, FIRES, STARS):
        kept.clear()
    COLOURS.clear()
    c, rng = Camp(mh, ctx), random.Random("campfire stars")
    px, pz = PIT

    def round_pit(deg, r):
        a = math.radians(deg)
        return px + math.cos(a) * r, pz + math.sin(a) * r
    c.fire_pit(px, pz)
    for deg, mat, cushions, throw in ((100, "cz_brick", ("cz_cream", "cz_patch"), False), (180, "cz_navy", ("cz_cream", "cz_mustard"), True),
                                      (250, "cz_mustard", ("cz_cream", "cz_teal"), True)):
        x, z = round_pit(deg, 2.72 if deg == 180 else 3.0)            # (the wall's right behind that one)
        c.sofa(x, z, facing(x, z, px, pz), mat, cushions, throw=throw)
    for k, (deg, name) in enumerate(((60, "rug_red"), (140, "rug_navy"), (215, "rug_teal"), (285, "rug_plum"))):
        x, z = round_pit(deg, 2.05)
        c.rug(x, z, 2.4, 1.7, name, facing(px, pz, x, z), 0.014 + k * 0.004)
    for deg, mat in ((320, "cz_brick"), (8, "cz_mustard"), (47, "cz_teal")):
        c.pouf(*round_pit(deg, 2.8), mat)
    # The war table's rug, and a quiet seat by the pillar on the other side.
    c.rug(mh.LAY.war_table[0], mh.LAY.war_table[1], 7.6, 5.6, "rug_red")
    c.sofa(9.6, 4.2, 250.0, "cz_teal", ("cz_mustard", "cz_cream"), throw=True)
    c.rug(8.4, 3.8, 2.6, 1.9, "rug_teal", 70.0)
    c.lantern(9.35, 0.2, 5.75, 0.9, 2.6)
    for x, z in ((-3.6, 9.2), (3.6, 11.0), (-11.2, 3.4), (11.6, -3.4), (-10.4, -4.6)):
        c.lantern(x, 0.2, z)
    # Rugs down the traders' tunnel and under the mess tables.
    for k, name in enumerate(("rug_navy", "rug_red", "rug_plum", "rug_navy")):
        c.rug(-16.5 - k * 4.9, 0.0, 4.4, 2.2, name)
    for (x, z), name in zip(mh.mess_tables(), ("rug_navy", "rug_teal", "rug_red")):
        c.rug(x, z, 4.0, 2.4, name)
    c.rug(-2.4, 24.75, 3.4, 2.7, "rug_red")
    # Tiny lights on the rock overhead, like stars.
    for deg in (20, 70, 110, 160, 205, 255, 295, 340):
        for _ in range(16):
            p = mh.wall_at(6.2 + 4.6 * rng.random(), math.radians(deg + rng.uniform(-22, 22)))
            p = (p[0] * 0.985, p[1], p[2] * 0.985)
            if in_concrete(mh, p):
                continue
            c.bright(p, (0.05, 0.05, 0.05), "bone")
            STARS.append(p)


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
    """The soft glow round every bulb, lantern and star: x, y, z, size, r, g, b, and 1 if it stays with the lights off
    (`kept_lit`: the fairy lights over the bunks)."""
    out = []
    keep = {tuple(round(v, 2) for v in p) for p in kept_lit}
    for l in mh.LAMPS:
        place = tuple(round(v, 2) for v in l[:3])
        if place in COLOURS or l[3:5] == (0.5, 2.4) or in_concrete(mh, l):         # (the fire's own, the TV, buried)
            continue
        out.append((l[0], l[1] + 0.05, l[2], 0.55 + l[3] * 0.8) + BULB + (1.0 if place in keep else 0.0,))
    for p in STARS:
        out.append(p + (0.36, 1.0, 0.8, 0.5, 1.0))
    return out
