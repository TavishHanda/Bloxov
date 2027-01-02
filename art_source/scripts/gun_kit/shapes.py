"""The gun kit's shared shapes (sights, rails, grips, guards, curved magazines) and small painted details. The sights are the ones
make_gun.py draws, to the millimetre: aiming goes by them."""
import math

import numpy as np

from materials import GUN
from paintkit import Model, chamfer, rgb


class Gun(Model):
    def __init__(self, name):
        super().__init__(name)
        self.part("Irons").part("Body")
        self.painted, self.mags = [], []

    # -- sights
    def notch(self, z, base_top, sight, mat, width=0.03, gap=0.009, depth=0.01, dots=False, base_w=None, floor_drop=0.007):
        back, self.cur = self.cur, "Irons"
        floor = sight - floor_drop
        if floor > base_top:
            self.box((0, (base_top + floor) / 2, z), (base_w or width, floor - base_top, depth), mat)
        ear = (width - gap) / 2
        for sx in (-1, 1):
            self.box((sx * (gap + ear) / 2, (floor + sight) / 2, z), (ear, sight - floor, depth), mat)
            if dots:
                self.quad((sx * (gap + ear) / 2, sight - 0.0035, z + depth / 2 + 0.0008), 0.0032, "dot")
        self.cur = back

    def post(self, z, base_top, sight, mat, guard="ears", width=0.005, base_w=0.02, dot=True, hood=0.0095):
        back, self.cur = self.cur, "Irons"
        stem = sight - 0.012
        if stem > base_top:
            self.box((0, (base_top + stem) / 2, z), (base_w, stem - base_top, 0.012), mat)
        self.box((0, (stem + sight) / 2, z), (width, sight - stem, 0.006), mat)
        if dot:
            self.quad((0, sight - 0.003, z + 0.0038), 0.003, "dot")
        if guard == "ears":
            for sx in (-1, 1):
                self.box((sx * 0.012, (stem + sight + 0.003) / 2, z), (0.004, sight + 0.003 - stem, 0.012), mat)
        elif guard == "hood":
            self.ring(0, sight - 0.004 + (0.0095 - hood), z, hood, 0.0025, 0.014, mat)
        self.cur = back

    def quad(self, c, s, mat):
        """A small square looking back at the shooter (a sight's dot)."""
        x, y, z = c
        h = s / 2
        self.face([(x - h, y - h, z), (x + h, y - h, z), (x + h, y + h, z), (x - h, y + h, z)], (0, 0, 1), mat)

    def ring(self, x, y, z, inner, bar, depth, mat):
        """An eight-sided ring round the line (x, y): an aperture, a sight hood."""
        def eight(r):
            k = r * 0.42
            return [(x + a, y + b) for a, b in ((r, -k), (r, k), (k, r), (-k, r), (-r, k), (-r, -k), (-k, -r), (k, -r))]
        I, O, h = eight(inner), eight(inner + bar), depth / 2
        for i in range(8):
            a, b, c, d = I[i], I[(i + 1) % 8], O[i], O[(i + 1) % 8]
            n = ((a[0] + b[0]) / 2 - x, (a[1] + b[1]) / 2 - y, 0)
            self.face([(*c, z - h), (*d, z - h), (*d, z + h), (*c, z + h)], n, mat)
            self.face([(*a, z - h), (*b, z - h), (*b, z + h), (*a, z + h)], (-n[0], -n[1], 0), mat)
            for s in (-1, 1):
                self.face([(*a, z + s * h), (*b, z + s * h), (*d, z + s * h), (*c, z + s * h)], (0, 0, s), mat)

    # -- parts most guns have
    def rail(self, z0, z1, y, w=0.03, hh=0.012):
        """An optics rail, `y` its middle: wide shoulders, narrower at the top and foot."""
        a, b = w / 2, w / 2 - 0.004
        self.extrude([(-b, y - hh / 2), (b, y - hh / 2), (a, y), (b, y + hh / 2), (-b, y + hh / 2), (-a, y)], "z", z0, z1, "rail")

    def grip(self, y, z, w, d, hh, pitch, mat, foot=None, cut=0.008, foot_h=0.012):
        """A pistol grip of hh along its own length, middle at (y, z)."""
        self.at((0, y, z), pitch=pitch)
        lo = -hh / 2 + (foot_h if foot else 0)
        self.extrude(chamfer(w, d, cut), "y", lo, hh / 2, mat, along=(0, 1, 0))
        if foot:
            self.extrude(chamfer(w + 0.003, d + 0.004, cut), "y", -hh / 2, lo, foot, bevel=0.0035, along=(0, 0, 1))
        self.at()

    def guard(self, z0, z1, top, low, mat, w=0.011, t=0.006, back=False):
        """A trigger guard from z0 (front) to z1, its bar at `low`, its front leg up to `top`."""
        self.extrude([(z0, top), (z0 + t, top), (z0 + t * 1.6, low + t), (z1, low + t), (z1, low), (z0 + t * 0.6, low)], "x", -w / 2, w / 2, mat)
        if back:                                                             # (no grip behind it to close it)
            self.side([(z1 - t, top), (z1 + t, top), (z1, low), (z1 - t, low + t)], w / 2, mat, bevel=0)

    def trigger(self, z, top, hh, mat="steel"):
        self.extrude([(z - 0.004, top), (z + 0.005, top), (z + 0.002, top - hh * 0.55), (z + 0.005, top - hh), (z + 0.001, top - hh),
                      (z - 0.003, top - hh * 0.55)], "x", -0.003, 0.003, mat)

    def side(self, profile, hw, mat, bevel=0.0035, along=(0, 0, 1), x=0.0):
        """A side outline [(z, y), ...] pushed out to hw either side of x."""
        self.extrude(profile, "x", x - hw, x + hw, mat, bevel=bevel, along=along)

    def bar(self, a, b, t, hw, mat):
        """A flat bar in the side view from a = (z, y) to b, t thick."""
        (z0, y0), (z1, y1) = a, b
        n = math.hypot(z1 - z0, y1 - y0)
        oz, oy = -(y1 - y0) / n * t / 2, (z1 - z0) / n * t / 2
        self.extrude([(z0 + oz, y0 + oy), (z1 + oz, y1 + oy), (z1 - oz, y1 - oy), (z0 - oz, y0 - oy)], "x", -hw, hw, mat, along=(0, y1 - y0, z1 - z0))

    def curved(self, top, w, d, seg, angles, mat, ribs=True, foot=None):
        """A curved magazine hanging from `top` (y, z), one length `seg` an angle (degrees, forwards). Returns its low end."""
        pts = [(top[1], top[0] + 0.004)]                                     # (a little up into the gun, as today's boxes)
        for a in angles:
            r = math.radians(a)
            z, y = pts[-1]
            pts.append((z - seg * math.sin(r), y - seg * math.cos(r)))
        front, back = [], []
        for i, (z, y) in enumerate(pts):
            a = math.radians(angles[0] if i == 0 else angles[-1] if i == len(pts) - 1 else (angles[i - 1] + angles[i]) / 2)
            front.append((z - d / 2 * math.cos(a), y + d / 2 * math.sin(a)))
            back.append((z + d / 2 * math.cos(a), y - d / 2 * math.sin(a)))
        self.extrude(front + back[::-1], "x", -w / 2, w / 2, mat, bevel=0.0035, along=(0, 1, 0))
        if ribs:
            self.mags.append((self.cur, mat, pts, d))
        z, y = pts[-1]
        if foot:
            self.at((0, y, z), pitch=angles[-1])
            self.box((0, 0.001, 0), (w + 0.005, 0.010, d + 0.005), foot, b=0.0035)
            self.at()
        return y, z

    # -- painted details: `at` is (z or x, y) spans on faces that look along `way` ("x" both sides, "+x", "-x", "+y", "-y")
    def paint(self, kind, way, u0, u1, v0, v1, part="Body", mat=None):
        self.painted.append((kind, way, u0, u1, v0, v1, part, mat))

    def rivet(self, z, y, way="x", part="Body"):
        self.paint("rivet", way, z, z, y, y, part)


def details(m, mats=GUN):
    """The painter for everything `m.paint` and the magazines asked for. mats: a gun skin's (skins.py), where a face keeps the gun's own
    material's name in "was"."""
    def step(t, where, k, ramp):
        d = np.abs(t.rgb[..., None, :].astype(int) - ramp.astype(int)).sum(-1).argmin(-1)
        t.rgb = np.where(where[..., None], ramp[np.clip(d + k, 0, len(ramp) - 1)], t.rgb)

    def paint(t, q):
        ramp, n, px, was = mats[q["mat"]].ramp, t.n, t.ppm, q.get("was", q["mat"])
        snap = lambda v: np.floor(v * px + 1e-6)
        ax = int(np.argmax(np.abs(n)))
        if abs(n[ax]) > 0.9 and not q["edge"]:
            sign = "+" if n[ax] > 0 else "-"
            u = snap(t.pos[..., 0] if ax == 1 else t.pos[..., 2])
            v = snap(t.pos[..., 2] if ax == 1 else t.pos[..., 1])
            for kind, way, u0, u1, v0, v1, part, mat in m.painted:
                if part != q["part"] or (mat and mat != was) or way[-1] != "xyz"[ax] or (len(way) == 2 and way[0] != sign):
                    continue
                a0, a1, b0, b1 = round(u0 * px), round(u1 * px), round(v0 * px), round(v1 * px)
                if kind == "rivet":
                    step(t, (u == a0) & (v == b0), 3, ramp)
                    step(t, (u == a0) & (v == b0 - 1), -2, ramp)
                    continue
                inn = (u >= a0) & (u < max(a1, a0 + 1)) & (v >= b0) & (v < max(b1, b0 + 1))
                if kind == "slot":                       # cut right through: dark, its low lip catches the light
                    t.rgb = np.where(inn[..., None], rgb("0b0c0e"), t.rgb)
                    step(t, (u >= a0) & (u < a1) & (v == b0 - 1), 2, ramp)
                elif kind == "panel":                    # pressed in
                    step(t, inn, -1, ramp)
                    step(t, inn & (v == b1 - 1), -1, ramp)
                    step(t, (u >= a0) & (u < a1) & (v == b0 - 1), 1, ramp)
                elif kind == "line":
                    step(t, inn, -1, ramp)
                elif kind == "groove":
                    step(t, inn, -3, ramp)
                elif kind == "light":
                    step(t, inn, 1, ramp)
                elif kind == "ribs":                     # upright grooves, a texel each
                    step(t, inn & ((u - a0) % 2 == 0), -2, ramp)
                    step(t, inn & ((u - a0) % 2 == 1), 1, ramp)
                elif kind == "grooves":                  # the same, lying down
                    step(t, inn & ((v - b0) % 2 == 0), -1, ramp)
                else:                                    # another material's middle colour
                    other = mats[m.swap(kind, q) if "was" in q else kind]
                    t.rgb = np.where(inn[..., None], other.ramp[int(round(other.base))], t.rgb)
        for part, mat, pts, d in m.mags:                 # two long thin ribs down a magazine's side, a line near each end
            if part != q["part"] or mat != was or q["edge"] or abs(n[0]) < 0.9:
                continue
            z, y = t.pos[..., 2], t.pos[..., 1]
            best, off, run, total = np.full(z.shape, 1e9), np.zeros(z.shape), np.zeros(z.shape), 0.0
            for (z0, y0), (z1, y1) in zip(pts, pts[1:]):
                L = math.hypot(z1 - z0, y1 - y0)
                ez, ey = (z1 - z0) / L, (y1 - y0) / L
                s = np.clip((z - z0) * ez + (y - y0) * ey, 0, L)
                gap = np.hypot(z - z0 - s * ez, y - y0 - s * ey)
                near = gap < best
                off = np.where(near, (z - z0) * -ey + (y - y0) * ez, off)
                run = np.where(near, total + s, run)
                best = np.minimum(best, gap)
                total += L
            on = (run > 0.034) & (run < total - 0.016)
            for c in (-d * 0.2, d * 0.2):
                step(t, on & (off >= c - 0.5 / px) & (off < c + 0.5 / px), -2, ramp)
            step(t, np.abs(run - total + 0.010) < 0.5 / px, -1, ramp)
    return paint
