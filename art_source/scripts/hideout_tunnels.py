"""The hideout's tunnel openings and ribs (0.42.1, owner 2026-12-27 picked "steel bunker" of three looks: the big openings
were smooth, bare plaster and all alike): a riveted steel beam round every mouth, bulkhead lamps on it, a sign with the
tunnel's name, feet in the tunnel's own colour (hazard stripes on the garage), steel ribs down the tunnel, and pipes,
cables and posters on the range's and the garage's long bare walls. The openings are as big as they were.

make_hideout.py calls it: `add_decals` for the pictures (the kit sheet is nearly full) and `dress(mh, ctx, t)` per tunnel.
"""
import math
import random

import bake_light

NAMES = {"range": ("RANGE", "b5442e"), "garage": ("GARAGE", "d9a02c"), "market": ("MARKET", "2f7f80"),
         "armory": ("ARMORY", "3f5f94"), "mess": ("MESS", "6d8f45")}
DEPTH = 0.28                        # how far the beam stands out of the concrete
WIDTH = 0.74                        # ... and how wide it is
BEAM_H = 2.6                        # its legs stop you up to here
BOARD_OUT = DEPTH + 0.02            # the quests and stats boards hang in front of it
RIB = 0.3                           # how far a rib stands in from the tunnel's wall
SIGN_W, SIGN_H = 3.0, 0.85
FOOT = 1.9                          # the ribs are painted in the tunnel's colour up to here


# ------------------------------------------------------------------------------------------------ pictures
def _shade(col, k):
    return "%02x%02x%02x" % tuple(min(255, int(int(col[i:i + 2], 16) * k)) for i in (0, 2, 4))


def _flat(col):
    return lambda c: c.rect(0, 0, c.w, c.h, col)


def _plate(col, light, dark, spots, stripes=False):
    """A steel plate with a row of rivets down each end."""
    def paint(c):
        c.rect(0, 0, c.w, c.h, col)
        if stripes:
            for y in range(c.h):
                for x in range(c.w):
                    c.put(x, y, "tn_hazard" if ((x + y) // 6) % 2 else "tn_black")
        else:
            c.blotch([spots], 3, random.Random(3), size=(2, 5))
        c.rect(0, 0, 1, c.h, light)
        c.rect(c.w - 1, 0, c.w, c.h, dark)
        for x in (3, c.w - 5):
            for y in (3, c.h // 2 - 1, c.h - 5):
                c.rect(x, y, x + 2, y + 2, "tn_edge")
                c.put(x + 1, y + 1, "tn_dark")
    return paint


def _sign(name, text):
    def paint(c):
        w, h = c.w, c.h
        c.rect(0, 0, w, h, "tn_black")
        c.frame(0, 0, w, h, "tn_edge")
        c.rect(4, 2, w - 4, 4, "tn_" + name)
        c.rect(4, h - 4, w - 4, h - 2, "tn_" + name)
        c.ctext(0, w, 6, text, "tn_lamp", 3)
    return paint


def _poster_aim(c):
    c.rect(0, 0, c.w, c.h, "tn_paper")
    c.frame(0, 0, c.w, c.h, "tn_paper_d")
    for y in range(c.h):
        for x in range(c.w):
            r = math.hypot(x - c.w / 2 + 0.5, y - 13.5)
            if r < 9 and int(r / 2.3) % 2 == 0:
                c.put(x, y, "tn_range")
    c.ctext(0, c.w, c.h - 9, "AIM", "tn_range_d")


def _poster_go(c):
    c.rect(0, 0, c.w, c.h, "cz_navy")
    c.frame(0, 0, c.w, c.h, "tn_paper_d")
    c.rect(4, 14, 22, 21, "tn_mess")
    c.rect(4, 9, 12, 14, "tn_mess")
    c.rect(6, 10, 10, 13, "lp_teal")
    for x in (7, 17):
        c.rect(x - 1, 20, x + 3, 24, "tn_black")
    c.ctext(0, c.w, c.h - 9, "GO", "tn_garage")


def _poster_rest(c):
    c.rect(0, 0, c.w, c.h, "tn_mess_d")
    c.frame(0, 0, c.w, c.h, "tn_paper_d")
    c.rect(8, 8, 18, 20, "tn_paper")
    c.rect(18, 10, 21, 17, "tn_paper")
    c.rect(18, 12, 19, 15, "tn_mess_d")
    for x in (10, 13, 16):
        c.rect(x, 3, x + 1, 7, "tn_paper")
    c.ctext(0, c.w, c.h - 9, "REST", "tn_paper")


def add_decals(mb, a):
    mb.PALETTE.update(tn_steel="565e62", tn_steel2="646d71", tn_edge="868f92", tn_dark="33393d", tn_black="26292b", tn_hazard="e0a92e",
                      tn_lamp="fff3cf", tn_paper="ece2cb", tn_paper_d="b9a987")
    for name, (text, col) in NAMES.items():
        mb.PALETTE.update({"tn_" + name: col, "tn_%s_d" % name: _shade(col, 0.78), "tn_%s_l" % name: _shade(col, 1.18)})
        a.add("tn_plate_" + name, 24, 24, _plate("tn_" + name, "tn_%s_l" % name, "tn_%s_d" % name, "tn_%s_d" % name))
        a.add("tn_foot_" + name, 6, 6, _flat("tn_" + name))
        a.add("tn_sign_" + name, 92, 26, _sign(name, text))
    a.add("tn_plate", 24, 24, _plate("tn_steel", "tn_edge", "tn_dark", "tn_steel2"))
    a.add("tn_hazard", 24, 24, _plate("tn_hazard", "tn_edge", "tn_dark", "tn_hazard", stripes=True))
    for col in ("steel", "edge", "black", "lamp"):
        a.add("tn_flat_" + col, 6, 6, _flat("tn_" + col))
    for name, painter in (("aim", _poster_aim), ("go", _poster_go), ("rest", _poster_rest)):
        a.add("tn_poster_" + name, 26, 36, painter)


# ------------------------------------------------------------------------------------------------ steel
class Arch:
    """A tunnel's outline as a line to walk along: the same flat-sided arch the tunnel is drawn with, floor to floor."""

    def __init__(self, t):
        self.t, pts = t, t.profile()
        self.p = [p for k, p in enumerate(pts) if k == 0 or p != pts[k - 1]]
        self.s = [0.0]
        for a, b in zip(self.p, self.p[1:]):
            self.s.append(self.s[-1] + math.hypot(b[0] - a[0], b[1] - a[1]))
        self.length = self.s[-1]

    def _seg(self, d):
        return max(0, min(len(self.p) - 2, next((k for k, v in enumerate(self.s) if v >= d), 1) - 1))

    def at(self, d, out=0.0):
        """The point (u, y) d along the arch, `out` outwards from it."""
        d = max(0.0, min(self.length, d))
        i = self._seg(d)
        a, b = self.p[i], self.p[i + 1]
        k = (d - self.s[i]) / (self.s[i + 1] - self.s[i])
        x, y = a[0] + (b[0] - a[0]) * k, a[1] + (b[1] - a[1]) * k
        if y < 0.01:
            return (x + math.copysign(1.0, x) * out, y)
        nx = ny = 0.0
        for e in (-0.25, -0.12, 0.0, 0.12, 0.25):                      # (which way is out, smoothed round the corners)
            j = self._seg(max(0.001, min(self.length, d + e)))
            q, r = self.p[j], self.p[j + 1]
            ln = math.hypot(r[0] - q[0], r[1] - q[1])
            nx, ny = nx - (r[1] - q[1]) / ln, ny + (r[0] - q[0]) / ln
        ln = math.hypot(nx, ny)
        return (x + nx / ln * out, y + ny / ln * out)


class Steel:
    def __init__(self, mh, ctx, t):
        self.mh, self.ctx, self.t, self.b, self.arch = mh, ctx, t, ctx.b, Arch(t)
        self.front = t.a0 - t.lip                                      # where the concrete's face is

    def face(self, pts, inside, name):
        """A quad of points (u, y, a) facing away from `inside`, showing the whole of picture `name`, first edge at its foot."""
        q = [self.t.P(*p) for p in pts]
        u0, v0, u1, v1 = self.ctx.decals.regions[name]
        uv = dict(zip(q, ((u0, v0), (u1, v0), (u1, v1), (u0, v1))))
        self.mh.quad(self.b, q, self.t.P(*inside), "decals", lambda ps, n: [uv[tuple(p)] for p in ps], away=True)

    def strip(self, d0, d1, o0, o1, a0, a1, name, edge, sides="front in out"):
        """A piece of a beam: d0..d1 along the arch, o0..o1 out from it, a0..a1 along the tunnel (only the faces you see)."""
        p, q = self.arch.at(d0, o0), self.arch.at(d1, o0)
        r, s = self.arch.at(d1, o1), self.arch.at(d0, o1)
        mid = ((p[0] + r[0]) / 2, (p[1] + r[1]) / 2, (a0 + a1) / 2)
        if "front" in sides:
            self.face([p + (a0,), q + (a0,), r + (a0,), s + (a0,)], mid, name)
        if "back" in sides:
            self.face([p + (a1,), q + (a1,), r + (a1,), s + (a1,)], mid, name)
        if "in" in sides.split():
            self.face([p + (a0,), q + (a0,), q + (a1,), p + (a1,)], mid, edge)
        if "out" in sides:
            self.face([s + (a0,), r + (a0,), r + (a1,), s + (a1,)], mid, edge)

    def box(self, u, y, a, size, name, glow=False):
        self.b.group = bake_light.GLOW if glow else None
        self.b.box(self.t.P(u, y, a), size, yaw=self.t.yaw(), style=lambda n, m, q: ("decals", self.ctx.d(name)))
        self.b.group = None

    def on_wall(self, side, y, a, w, h, name):
        u = side * (self.t.hw - 0.02)
        pts = [self.t.P(u, y + dy, a + da) for da, dy in ((-w / 2, -h / 2), (w / 2, -h / 2), (w / 2, h / 2), (-w / 2, h / 2))]
        self.mh.quad(self.b, pts, self.t.P(0.0, y, a), "decals", self.ctx.d(name))

    # -------------------------------------------------------------------------------------------- the mouth
    def mouth(self):
        t, arch, f = self.t, self.arch, self.front
        foot = "tn_hazard" if t.name == "garage" else "tn_plate_" + t.name
        n = max(17, int(arch.length / 0.72) | 1)
        for k in range(n * 2):                                         # the two raised edges
            d0, d1 = arch.length * k / n / 2, arch.length * (k + 1) / n / 2
            for o0, o1 in ((-0.02, 0.1), (WIDTH - 0.12, WIDTH)):
                self.strip(d0, d1, o0, o1, f - DEPTH, f + 0.3, "tn_flat_edge", "tn_flat_steel")
        for k in range(n):                                             # the riveted plates between them
            d0, d1 = arch.length * k / n, arch.length * (k + 1) / n
            leg = max(arch.at(d0)[1], arch.at(d1)[1]) < t.spring - 0.1
            self.strip(d0, d1, 0.09, WIDTH - 0.11, f - 0.1, f, foot if leg else "tn_plate", "tn_flat_steel", "front")
        for s in (-1, 1):
            self.box(s * (t.hw + WIDTH / 2), 0.1, f - 0.15, (WIDTH + 0.1, 0.2, DEPTH + 0.1), "tn_plate")
            x, _, z = t.P(s * (t.hw + WIDTH / 2), 0.0, f - DEPTH / 2)
            self.mh.block(x, 0.0, z, WIDTH, BEAM_H, DEPTH, yaw=t.yaw())
        for k in (-2, -1, 1, 2):                                       # bulkhead lamps
            u, y = arch.at(arch.length * (0.5 + k * 0.13), 0.36)
            self.box(u, y, f - 0.16, (0.26, 0.26, 0.12), "tn_flat_black")
            self.box(u, y, f - 0.23, (0.17, 0.17, 0.06), "tn_flat_lamp", glow=True)
            self.mh.LAMPS.append(self.t.P(u, y, f - 0.5) + (0.35, 2.0))
        self.sign()

    def sign(self):
        """The tunnel's name over the opening. (Lower on the wide halls: the tent's cloth hangs over the top of theirs.)"""
        t = self.t
        y, a = t.crown + 0.56, self.front - DEPTH - 0.04
        if t.hw > 4.0:
            y, a = y - 0.75, a - 0.1
        for s in (-1, 1):                                              # what holds it on the beam
            self.box(s * SIGN_W * 0.3, t.crown + 0.3, (a + self.front) / 2, (0.12, 0.3, self.front - a), "tn_flat_steel")
        self.box(0.0, y, a + 0.05, (SIGN_W + 0.12, SIGN_H + 0.12, 0.1), "tn_flat_black")
        q = [t.P(u * SIGN_W / 2, y + v * SIGN_H / 2, a - 0.012) for u, v in ((-1, -1), (1, -1), (1, 1), (-1, 1))]
        self.b.group = bake_light.GLOW
        self.mh.quad(self.b, q, t.P(0.0, y, a + 1.0), "decals", self.ctx.d("tn_sign_" + t.name), away=True)
        self.b.group = None

    def board_back(self, s):
        """A steel cabinet behind the board's outer half, where there's no beam for it to hang on."""
        u0, u1 = self.t.hw + WIDTH + 0.01, self.t.hw + 2.2
        self.box(s * (u0 + u1) / 2, 1.65, self.front - DEPTH / 2, (u1 - u0, 1.6, DEPTH), "tn_flat_steel")

    # -------------------------------------------------------------------------------------------- inside
    def ribs(self):
        """A steel rib where every concrete one was, as wide and as deep."""
        t, arch = self.t, self.arch
        every = t.ribs[1]
        foot = "tn_hazard" if t.name == "garage" else "tn_foot_" + t.name
        a = t.a0 + every
        while a < t.a1 - 1.0:
            for d0, d1 in zip(arch.s, arch.s[1:]):
                low = max(arch.at(d0)[1], arch.at(d1)[1]) < t.spring + 0.01
                cuts = [d0, d1]
                if low and d1 - d0 > 1.0:                              # (the wall over the band: painted up to FOOT)
                    cuts.insert(1, FOOT if d0 < arch.length / 2 else arch.length - FOOT)
                for e0, e1 in zip(cuts, cuts[1:]):
                    painted = max(arch.at(e0)[1], arch.at(e1)[1]) < FOOT + 0.01
                    self.strip(e0, e1, -RIB, -RIB + 0.05, a - 0.12, a + 0.12, "tn_flat_edge", foot if painted else "tn_flat_steel", "front back in")
                    self.strip(e0, e1, -RIB + 0.05, 0.0, a - 0.05, a + 0.05, "tn_plate", "tn_plate", "front back")
            a += every

    def pipes(self, end):
        """Water pipes and cables along the walls, out of a box by the mouth."""
        mh, t, a0 = self.mh, self.t, self.t.a0 - self.t.lip + 0.5
        for s, runs in ((-1, ((2.3, 0.12, "bk_tube", 0.12), (2.08, 0.1, "cz_brick", 0.09), (2.47, 0.06, "bk_cable", 0.04))),
                        (1, ((2.35, 0.06, "bk_cable", 0.04), (2.43, 0.06, "bk_cable", 0.04)))):
            for y, off, mat, thick in runs:
                mh.pipe(self.b, t.P(s * (t.hw - off), y, a0), t.P(s * (t.hw - off), y, end), mat, thick)
            self.box(s * (t.hw - 0.1), sum(r[0] for r in runs) / len(runs), a0, (0.2, 0.62 if s < 0 else 0.36, 0.42), "tn_flat_steel")


def dress(mh, ctx, t):
    """Everything on one of the hall's tunnels, after it's drawn (without its concrete ribs)."""
    steel = Steel(mh, ctx, t)
    steel.mouth()
    steel.ribs()
    middle = t.a0 + t.ribs[1] * 1.5                                    # (halfway between two ribs)
    if t.name == "range":
        for s in (-1, 1):
            steel.board_back(s)
        steel.pipes(t.a1 - 0.3)
        for k, name in enumerate(("aim", "rest", "go", "aim", "rest", "aim")):
            s = 1 if k % 2 else -1
            steel.on_wall(s, 1.45 if s < 0 else 1.6, middle + (k - 1) * t.ribs[1], 0.85, 1.18, "tn_poster_" + name)
        for k, (a, u) in enumerate(((17.2, 2.6), (17.95, 2.62), (24.5, -2.6), (31.0, 2.6))):
            mh.crate(ctx.b, *t.P(u, 0.0, a), 0.62, 0.5, 0.62, yaw=k * 7.0 - 8.0, mat=("olive", "olive_dark")[k % 2])
    elif t.name == "garage":
        steel.pipes(t.a1 - 0.5)
        steel.on_wall(1, 1.6, middle, 0.85, 1.18, "tn_poster_go")
        steel.on_wall(-1, 1.45, middle + t.ribs[1], 0.85, 1.18, "tn_poster_rest")
