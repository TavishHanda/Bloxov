"""Draws a blocky model and paints ONE texture for the whole of it.

The game's other models are boxes sharing small tiles of one colour with random specks. Here every face gets its own patch
of a per-model picture, painted texel by texel from what is really there: which way the face looks, how deep in a corner it is
(ray traced), where its edges are and what it is made of. Colours come from short ramps (dark to light, shifting in hue), so it
stays pixel art: a texel is one of five to eight colours of its material, never a blur.

A model ends up as one material (one draw call a part) however many things it is made of.
"""
import ctypes
import io
import json
import math
import os
import struct
import subprocess

import numpy as np
from PIL import Image

HERE = os.path.dirname(os.path.abspath(__file__))


# ------------------------------------------------------------------------------------------------ ray tracing
def _lib():
    so = "/tmp/bloxov_tracer.so"
    src = os.path.join(HERE, "tracer.c")
    if not os.path.exists(so) or os.path.getmtime(so) < os.path.getmtime(src):
        subprocess.check_call(["cc", "-O3", "-march=native", "-fopenmp", "-shared", "-fPIC", src, "-o", so, "-lm"])
    lib = ctypes.CDLL(so)
    f = np.ctypeslib.ndpointer(np.float32, flags="C")
    lib.scene.argtypes = [f, ctypes.c_int]
    lib.openness.argtypes = [f, f, ctypes.c_int, ctypes.c_int, ctypes.c_float, ctypes.c_float, f]
    lib.cast.argtypes = [f, f, ctypes.c_int, f, np.ctypeslib.ndpointer(np.int32, flags="C")]
    return lib


LIB = _lib()


def cast(o, d):
    """Per ray: how far to the first triangle and its number (-1: none)."""
    o = np.ascontiguousarray(np.asarray(o, np.float32).reshape(-1, 3))
    d = np.ascontiguousarray(np.asarray(d, np.float32).reshape(-1, 3))
    t, i = np.empty(len(o), np.float32), np.empty(len(o), np.int32)
    LIB.cast(o, d, len(o), t, i)
    return t, i


def set_scene(tris):
    t = np.ascontiguousarray(np.array(tris, np.float32).reshape(-1, 9))
    LIB.scene(t, len(t))


def openness(p, n, reach, rays=48, lift=0.0005):
    p = np.ascontiguousarray(np.asarray(p, np.float32).reshape(-1, 3))
    n = np.ascontiguousarray(np.asarray(n, np.float32).reshape(-1, 3))
    out = np.empty(len(p), np.float32)
    LIB.openness(p, n, len(p), rays, reach, lift, out)
    return out


# ------------------------------------------------------------------------------------------------ noise on the texel grid
def h(iu, iv, seed=0):
    """A fixed random number 0..1 for each texel."""
    x = (np.asarray(iu, np.int64) * 374761393 + np.asarray(iv, np.int64) * 668265263 + int(seed) * 1442695040888963407 % (1 << 61))
    x = (x ^ (x >> 13)) * 1274126177 & 0xFFFFFFFF
    x = (x ^ (x >> 16)) * 2246822519 & 0xFFFFFFFF
    return ((x ^ (x >> 13)) & 0xFFFFFF) / float(1 << 24)


def smooth(u, v, size, seed=0):
    """Soft lumps `size` texels across, 0..1."""
    a, b = np.asarray(u, float) / size, np.asarray(v, float) / size
    i, j = np.floor(a), np.floor(b)
    s, t = a - i, b - j
    s, t = s * s * (3 - 2 * s), t * t * (3 - 2 * t)
    return ((h(i, j, seed) * (1 - s) + h(i + 1, j, seed) * s) * (1 - t)
            + (h(i, j + 1, seed) * (1 - s) + h(i + 1, j + 1, seed) * s) * t)


# ------------------------------------------------------------------------------------------------ materials
def rgb(hx):
    return np.array([int(hx[i:i + 2], 16) for i in (0, 2, 4)], np.uint8)


class Mat:
    """ramp: colours dark to light. base: where on it a plain, open, flat face sits. paint(c): steps up or down the ramp, texel by
    texel (c: see Texels). edge: steps up on worn edges. ao: how many steps a deep corner takes away. rough, metal: the finish;
    `bare`: (rough, metal) where the paint is worn to metal (steps above `base` + 1.5)."""

    def __init__(self, ramp, base=None, paint=None, edge=1.0, ao=2.6, rough=0.95, metal=0.0, bare=None, up=0.4, grain=0.35,
                 glow=False):
        self.ramp = np.array([rgb(c) for c in ramp])
        self.base = (len(ramp) - 1) / 2 if base is None else base
        self.paint, self.edge, self.ao, self.rough, self.metal, self.bare, self.up, self.grain = paint, edge, ao, rough, metal, bare, up, grain
        self.glow = glow                          # lights up by itself


class Texels:
    """What a material's painter gets: iu, iv the texel grid (iu runs along the part), u, v the same in metres, pos, n, ed (texels
    to the face's nearest edge), w, hh (the face's size in texels), a, b (texels from its low corner)."""


# ------------------------------------------------------------------------------------------------ shapes
def _norm(v):
    v = np.asarray(v, float)
    return v / (np.linalg.norm(v) or 1.0)


def rot3(yaw=0.0, pitch=0.0, roll=0.0):
    y, p, r = (math.radians(a) for a in (yaw, pitch, roll))
    Ry = np.array([[math.cos(y), 0, math.sin(y)], [0, 1, 0], [-math.sin(y), 0, math.cos(y)]])
    Rx = np.array([[1, 0, 0], [0, math.cos(p), -math.sin(p)], [0, math.sin(p), math.cos(p)]])
    Rz = np.array([[math.cos(r), -math.sin(r), 0], [math.sin(r), math.cos(r), 0], [0, 0, 1]])
    return Ry @ Rx @ Rz


def ear_clip(poly):
    """Triangles (index triples) of a simple 2D polygon."""
    p = [tuple(map(float, q)) for q in poly]
    idx = list(range(len(p)))
    area = sum(p[i - 1][0] * p[i][1] - p[i][0] * p[i - 1][1] for i in range(len(p)))
    if area < 0:
        idx.reverse()
    cr = lambda a, b, c: (b[0] - a[0]) * (c[1] - a[1]) - (b[1] - a[1]) * (c[0] - a[0])
    out, guard = [], 0
    while len(idx) > 3 and guard < 1000:
        guard += 1
        for k in range(len(idx)):
            a, b, c = idx[k - 1], idx[k], idx[(k + 1) % len(idx)]
            if cr(p[a], p[b], p[c]) <= 1e-12:
                continue
            if any(cr(p[a], p[b], p[q]) >= 0 and cr(p[b], p[c], p[q]) >= 0 and cr(p[c], p[a], p[q]) >= 0
                   for q in idx if q not in (a, b, c)):
                continue
            out.append((a, b, c))
            idx.pop(k)
            break
        else:
            break
    out.append(tuple(idx[:3]))
    return out


def inset(poly, d):
    """A 2D outline moved in by d (counter-clockwise in, counter-clockwise out)."""
    p = [np.array(q, float) for q in poly]
    out = []
    for i in range(len(p)):
        a, b, c = p[i - 1], p[i], p[(i + 1) % len(p)]
        e1, e2 = _norm(b - a), _norm(c - b)
        n1, n2 = np.array([-e1[1], e1[0]]), np.array([-e2[1], e2[0]])
        m = n1 + n2
        k = 1.0 / max(0.35, 1.0 + float(n1 @ n2))
        out.append(tuple(b + m * k * d))
    return out


def ccw(poly):
    a = sum(poly[i - 1][0] * poly[i][1] - poly[i][0] * poly[i - 1][1] for i in range(len(poly)))
    return list(poly) if a > 0 else list(reversed(poly))


def chamfer(w, hh, c, bottom=None):
    """A w x hh rectangle with its corners cut by c (bottom: another cut for the lower two), centred, counter-clockwise."""
    b = c if bottom is None else bottom
    x, y = w / 2, hh / 2
    out = []
    for cx, cy, k, order in ((-1, -1, b, 0), (1, -1, b, 1), (1, 1, c, 0), (-1, 1, c, 1)):
        if k <= 0:
            out.append((cx * x, cy * y))
        else:
            q = [(cx * x, cy * (y - k)), (cx * (x - k), cy * y)]
            out += q if order == 0 else q[::-1]
    return out


class Model:
    def __init__(self, name="model", along=(0, 0, 1)):
        self.name, self.along = name, np.array(along, float)
        self.polys, self.marks = [], {}
        self.parts = {"Body": (0.0, 0.0, 0.0)}
        self.cur = "Body"
        self.M, self.T = np.eye(3), np.zeros(3)

    # -- where things go
    def part(self, name, origin=(0, 0, 0)):
        self.parts.setdefault(name, tuple(origin))
        self.cur = name
        return self

    def at(self, t=(0, 0, 0), yaw=0.0, pitch=0.0, roll=0.0):
        """Everything after this is drawn in a frame moved to t and turned; at() puts it back."""
        self.M, self.T = rot3(yaw, pitch, roll), np.array(t, float)
        return self

    def mark(self, name, pos):
        self.marks[name] = tuple(pos)

    # -- faces
    def face(self, pts, n, mat, edge=False, along=None, two=False):
        p = np.array(pts, float) @ self.M.T + self.T
        n = self.M @ _norm(n)
        cr = np.zeros(3)
        for i in range(len(p)):
            cr += np.cross(p[i - 1], p[i])
        if np.linalg.norm(cr) < 1e-12:
            return
        if cr @ n < 0:
            p = p[::-1]
        real = _norm(cr if cr @ n > 0 else -cr)
        al = self.M @ np.array(along if along is not None else self.along, float)
        self.polys.append({"p": p, "n": real, "mat": mat, "part": self.cur, "edge": edge, "al": al})
        if two:
            self.polys.append({"p": p[::-1], "n": -real, "mat": mat, "part": self.cur, "edge": edge, "al": al})

    def extrude(self, profile, axis, lo, hi, mat, bevel=0.0, cap=None, along=None, caps=(True, True)):
        """A 2D outline pushed along an axis. Axis 'z': outline is (x, y); 'x': (z, y); 'y': (x, z). bevel: the ends' edges cut."""
        prof = ccw(profile)
        bevel = bevel if bevel >= DETAIL["bevel"] else 0.0
        bevel = bevel if bevel >= 0.0018 * SCALE[0] else 0.0      # (too small to see: only triangles)
        put = {"z": lambda a, b, t: (a, b, t), "x": lambda a, b, t: (t, b, a), "y": lambda a, b, t: (a, t, b)}[axis]
        ax = {"z": 2, "x": 0, "y": 1}[axis]
        cap = cap or mat
        lo, hi = min(lo, hi), max(lo, hi)
        inn = inset(prof, bevel) if bevel else prof
        L, H = (lo + bevel if caps[0] else lo), (hi - bevel if caps[1] else hi)
        k = len(prof)
        lens = [math.dist(prof[i], prof[(i + 1) % k]) for i in range(k)]
        big = max(lens)
        for i in range(k):
            a, b = prof[i], prof[(i + 1) % k]
            e = (b[0] - a[0], b[1] - a[1])
            nn = put(e[1], -e[0], 0.0)
            small = lens[i] < big * 0.3 and lens[i] < 0.012 * SCALE[0]
            self.face([put(*a, L), put(*b, L), put(*b, H), put(*a, H)], nn, mat, edge=small, along=along)
            if bevel:
                a2, b2 = inn[i], inn[(i + 1) % k]
                for t0, t1, sg, on in ((L, lo, -1, caps[0]), (H, hi, 1, caps[1])):
                    if on:
                        up = np.array(put(e[1], -e[0], 0.0)) / (math.hypot(*e) or 1)
                        up[ax] = sg
                        self.face([put(*a, t0), put(*b, t0), put(*b2, t1), put(*a2, t1)], up, mat, edge=True, along=along)
        for t, sg, on in ((lo, -1, caps[0]), (hi, 1, caps[1])):
            if on:
                nn = [0, 0, 0]
                nn[ax] = sg
                if is_convex(inn):
                    self.face([put(*q, t) for q in inn], nn, cap, along=along)
                else:
                    for tri in ear_clip(inn):
                        self.face([put(*inn[j], t) for j in tri], nn, cap, along=along)

    def box(self, c, s, mat, b=0.0, yaw=0.0, pitch=0.0, roll=0.0, along=None, cap=None, axis=None):
        """A box, every edge cut by b. axis: which way it runs (its long side by default)."""
        s = [abs(v) for v in s]
        if max(s) < DETAIL["drop"] or sorted(s)[1] < DETAIL["thin"]:
            return
        b = min(b, min(s) * 0.45) if b >= DETAIL["chamfer"] else 0.0
        ax = axis or "xyz"[int(np.argmax(s))]
        M0, T0 = self.M, self.T
        self.M, self.T = M0 @ rot3(yaw, pitch, roll), M0 @ np.array(c, float) + T0
        w, hh, L = {"z": (s[0], s[1], s[2]), "x": (s[2], s[1], s[0]), "y": (s[0], s[2], s[1])}[ax]
        al = along if along is not None else {"z": (0, 0, 1), "x": (1, 0, 0), "y": (0, 1, 0)}[ax]
        self.extrude(chamfer(w, hh, b), ax, -L / 2, L / 2, mat, bevel=b, cap=cap, along=al)
        self.M, self.T = M0, T0

    def tube(self, x, y, z0, z1, r, mat, sides=8, bevel=0.0, cap=None, r1=None, axis="z", hole=None):
        """A round-ish bar along z (axis 'x', 'y': x, y are then its other two places). r1: another radius at z1."""
        if max(r, r1 or 0) * 2 < DETAIL["drop"] and abs(z1 - z0) < DETAIL["drop"]:
            return
        sides = min(sides, DETAIL["sides"])
        a0 = 90 + 180 / sides
        ring = lambda q: [(x + q * math.cos(math.radians(a0 + 360 * k / sides)), y + q * math.sin(math.radians(a0 + 360 * k / sides)))
                          for k in range(sides)]
        if r1 is None or r1 == r:
            self.extrude(ring(r), axis, z0, z1, mat, bevel=bevel, cap=cap)
        else:
            A, B = ring(r), ring(r1)
            put = {"z": lambda a, b, t: (a, b, t), "x": lambda a, b, t: (t, b, a), "y": lambda a, b, t: (a, t, b)}[axis]
            ax = {"z": 2, "x": 0, "y": 1}[axis]
            for k in range(sides):
                j = (k + 1) % sides
                mid = np.array(put((A[k][0] + A[j][0]) / 2 - x, (A[k][1] + A[j][1]) / 2 - y, 0.0))
                mid[ax] = (r - r1) / (z1 - z0) * np.linalg.norm(mid)
                self.face([put(*A[k], z0), put(*A[j], z0), put(*B[j], z1), put(*B[k], z1)], mid, mat)
            for t, R, sg in ((z0, A, -1 if z1 > z0 else 1), (z1, B, 1 if z1 > z0 else -1)):
                nn = [0, 0, 0]
                nn[ax] = sg
                self.face([put(*q, t) for q in R], nn, cap or mat)

    def tris(self):
        return sum(len(q["p"]) - 2 for q in self.polys)


# How finely shapes are cut. chamfer: thinner edge cuts than this are left square; bevel: thinner cuts than this don't go round
# the ends; drop: boxes with no side as long as this are left out; sides: most sides on a round bar; ring: a loft's ring that is
# this close to the straight line between its neighbours is left out; square: lofts have four corners, not eight.
FINE = {"chamfer": 0.0, "bevel": 0.0, "drop": 0.0, "thin": 0.0, "sides": 99, "ring": 0.0, "square": False}
DETAIL = dict(FINE)


def detail(**k):
    DETAIL.update(FINE)
    DETAIL.update(k)


SCALE = [1.0]          # (bigger things: a cut this many times wider still counts as an edge)


def is_convex(poly):
    s = 0
    for i in range(len(poly)):
        a, b, c = poly[i - 2], poly[i - 1], poly[i]
        z = (b[0] - a[0]) * (c[1] - b[1]) - (b[1] - a[1]) * (c[0] - b[0])
        if abs(z) < 1e-12:
            continue
        if s and (z > 0) != (s > 0):
            return False
        s = z
    return True


# ------------------------------------------------------------------------------------------------ baking
def bake(model, mats, ppm, reach, extra=(), rays=48, cull=0.02, decals=None, ground=None, dirt=0.0, pad=1, seed=1):
    """Paints the model's picture. ppm: texels a metre. reach: metres a corner's shadow spreads. extra: more triangles that cast
    it. decals(texels, rgb, poly): paints on top. ground: y of the floor (shadow there), dirt: steps dirtier near it.
    Returns (image, finish image, uvs per poly); drops the faces nobody can see."""
    tris = []
    for q in model.polys:
        p = q["p"]
        for k in range(1, len(p) - 1):
            tris.append((p[0], p[k], p[k + 1]))
    tris += list(extra)
    if ground is not None:
        g = 50.0
        tris += [((-g, ground, -g), (g, ground, -g), (g, ground, g)), ((-g, ground, -g), (g, ground, g), (-g, ground, g))]
    set_scene(tris)
    charts, P, N = [], [], []
    for q in model.polys:
        n = q["n"]
        al = q["al"] - n * (q["al"] @ n)
        if np.linalg.norm(al) < 0.3:
            al = np.array([1.0, 0, 0]) - n * n[0]
            if np.linalg.norm(al) < 0.3:
                al = np.array([0, 1.0, 0]) - n * n[1]
        U = _norm(al)
        V = np.cross(n, U)
        if (abs(V[1]) > 0.3 and V[1] < 0) or (abs(V[1]) <= 0.3 and V[int(np.argmax(np.abs(V)))] < 0):
            V = -V
        pu, pv = q["p"] @ U * ppm, q["p"] @ V * ppm
        iu0, iv0 = math.floor(pu.min() + 1e-4) - pad, math.floor(pv.min() + 1e-4) - pad
        w, hh = math.ceil(pu.max() - 1e-4) + pad - iu0, math.ceil(pv.max() - 1e-4) + pad - iv0
        iu, iv = np.meshgrid(np.arange(iu0, iu0 + w), np.arange(iv0, iv0 + hh))
        # texels to each edge of the outline (inside: positive)
        ed = np.full(iu.shape, 1e9)
        c = np.array([pu.mean(), pv.mean()])
        for k in range(len(pu)):
            a, b = np.array([pu[k - 1], pv[k - 1]]), np.array([pu[k], pv[k]])
            e = b - a
            L = np.linalg.norm(e)
            if L < 1e-6:
                continue
            nn = np.array([-e[1], e[0]]) / L
            if (c - a) @ nn < 0:
                nn = -nn
            ed = np.minimum(ed, (iu + 0.5 - a[0]) * nn[0] + (iv + 0.5 - a[1]) * nn[1])
        d0 = q["p"][0] @ n
        cu, cv = np.clip(iu + 0.5, pu.min() + 0.1, pu.max() - 0.1), np.clip(iv + 0.5, pv.min() + 0.1, pv.max() - 0.1)
        # (texels outside the outline look from the nearest place towards the middle)
        for _ in range(3):
            bad = ed < 0
            cu = np.where(bad & (ed < -0.4), cu + (c[0] - cu) * 0.12, cu)
            cv = np.where(bad & (ed < -0.4), cv + (c[1] - cv) * 0.12, cv)
        pos = (cu[..., None] * U + cv[..., None] * V) / ppm + n * d0
        t = Texels()
        t.iu, t.iv, t.u, t.v, t.pos, t.n, t.ed = iu, iv, (iu + 0.5) / ppm, (iv + 0.5) / ppm, pos, n, ed
        t.a, t.b, t.w, t.hh, t.edge, t.part, t.ppm = iu - iu0 - pad, iv - iv0 - pad, w - 2 * pad, hh - 2 * pad, q["edge"], q["part"], ppm
        t.uv = np.stack([pu - iu0, pv - iv0], 1)
        charts.append(t)
        P.append(pos.reshape(-1, 3))
        N.append(np.tile(n, (pos.shape[0] * pos.shape[1], 1)))
    op = openness(np.concatenate(P), np.concatenate(N), reach, rays, lift=reach * 0.004)
    at, keep = 0, []
    for q, t in zip(model.polys, charts):
        k = t.iu.size
        t.open = op[at:at + k].reshape(t.iu.shape).astype(float)
        at += k
        inside = t.ed > -0.5
        if (t.open[inside].max() if inside.any() else t.open.max()) >= cull:
            keep.append((q, t))
    model.polys = [q for q, _t in keep]
    charts = [t for _q, t in keep]
    # colours
    for q, t in zip(model.polys, charts):
        m = mats[q["mat"]]
        tone = np.full(t.iu.shape, m.base, float)
        t.rough, t.metal = np.full(t.iu.shape, m.rough), np.full(t.iu.shape, m.metal)
        t.over = None
        t.glow = np.full(t.iu.shape, m.glow)
        if m.paint:
            got = m.paint(t)
            tone = tone + got
        tone += m.up * t.n[1]
        rnd = h(t.iu, t.iv, seed + 11)
        lum = smooth(t.iu, t.iv, 5, seed + 5)
        if t.edge:
            tone += m.edge * np.where(lum + rnd * 0.5 > 0.45, 1.0, 0.35) * np.clip(t.open * 1.4, 0, 1)
        else:
            worn = (t.ed < 1.0) & (t.open > 0.62) & (lum + rnd * 0.4 > 0.72)
            tone += np.where(worn, m.edge * 0.8, 0.0)
        tone -= m.ao * np.clip(0.86 - t.open, 0, 1) ** 1.15
        if ground is not None and dirt:
            tone -= dirt * np.clip(1.0 - (t.pos[..., 1] - ground) / (reach * 1.5), 0, 1) * (0.6 + 0.8 * lum)
        tone += (rnd - 0.5) * m.grain
        k = np.clip(np.floor(tone + 0.5), 0, len(m.ramp) - 1).astype(int)
        t.rgb = m.ramp[k]
        if t.over is not None:                    # (a painter's own colours: rgb and where)
            col, where = t.over
            t.rgb = np.where(where[..., None], col, t.rgb)
        if m.bare is not None:
            b = tone > m.base + 1.5
            t.rough, t.metal = np.where(b, m.bare[0], t.rough), np.where(b, m.bare[1], t.metal)
        if decals:
            decals(t, q)
    # one sheet
    order = sorted(range(len(charts)), key=lambda i: (-charts[i].iu.shape[0], -charts[i].iu.shape[1]))
    area = sum(t.iu.size for t in charts)
    best = None
    for W in (32, 64, 128, 256, 512, 1024, 2048):
        if max(t.iu.shape[1] for t in charts) > W:
            continue
        x = y = row = 0
        spots = {}
        for i in order:
            hh, w = charts[i].iu.shape
            if x + w > W:
                x, y, row = 0, y + row, 0
            spots[i] = (x, y)
            x, row = x + w, max(row, hh)
        H = y + row
        H2 = 4 * math.ceil(H / 4)
        if H2 <= W * 2 and (best is None or W * H2 < best[0] * best[1]):
            best = (W, H2, spots)
    W, H, spots = best
    img, fin, lit = (np.zeros((H, W, 3), np.uint8) for _ in range(3))
    fin[..., 1] = 255
    uvs = []
    for i, t in enumerate(charts):
        x, y = spots[i]
        hh, w = t.iu.shape
        img[y:y + hh, x:x + w] = t.rgb
        fin[y:y + hh, x:x + w, 1] = np.clip(t.rough * 255, 0, 255)
        fin[y:y + hh, x:x + w, 2] = np.clip(t.metal * 255, 0, 255)
        lit[y:y + hh, x:x + w] = np.where(t.glow[..., None], t.rgb, 0)
        uvs.append((t.uv + (x, y)) / (W, H))
    model.lit = lit if lit.any() else None
    model.stats = {"triangles": model.tris(), "sheet": "%dx%d" % (W, H), "filled": round(area / (W * H), 2)}
    return img, fin, uvs


def png(arr):
    im = Image.fromarray(arr)
    if len(np.unique(arr.reshape(-1, arr.shape[-1]), axis=0)) <= 256:
        im = im.quantize(256, method=Image.Quantize.MEDIANCUT, dither=Image.Dither.NONE) if arr.shape[-1] == 3 else im
    f = io.BytesIO()
    im.save(f, "PNG", optimize=True)
    return f.getvalue()


def write(path, model, img, fin, uvs, material="ov_model", finish=True, parents=None):
    """The .glb: a mesh a part, one material, one picture (and one small one for shine and metal)."""
    blob, views, accs = bytearray(), [], []

    def view(data, target=None):
        while len(blob) % 4:
            blob.append(0)
        views.append({"buffer": 0, "byteOffset": len(blob), "byteLength": len(data), **({"target": target} if target else {})})
        blob.extend(data)
        return len(views) - 1

    def acc(arr, kind, ctype, target, mm=False):
        a = {"bufferView": view(arr.tobytes(), target), "componentType": ctype, "count": len(arr), "type": kind}
        if mm:
            a["min"], a["max"] = arr.min(0).tolist(), arr.max(0).tolist()
        accs.append(a)
        return len(accs) - 1
    images = [{"bufferView": view(png(img)), "mimeType": "image/png", "name": material}]
    mat = {"name": material, "pbrMetallicRoughness": {"baseColorTexture": {"index": 0}, "metallicFactor": 0.0, "roughnessFactor": 1.0}}
    if finish:
        images.append({"bufferView": view(png(fin)), "mimeType": "image/png", "name": material + "_finish"})
        mat["pbrMetallicRoughness"].update({"metallicRoughnessTexture": {"index": 1}, "metallicFactor": 1.0})
    if getattr(model, "lit", None) is not None:                # (the texels that light up, gun skins)
        images.append({"bufferView": view(png(model.lit)), "mimeType": "image/png", "name": material + "_glow"})
        mat.update({"emissiveTexture": {"index": len(images) - 1}, "emissiveFactor": [1.0, 1.0, 1.0]})
    nodes, meshes, roots = [], [], []
    for part, origin in model.parts.items():
        pos, nrm, uv, idx = [], [], [], []
        for q, t in zip(model.polys, uvs):
            if q["part"] != part:
                continue
            base = len(pos)
            pos += (q["p"] - origin).tolist()
            nrm += [q["n"].tolist()] * len(q["p"])
            uv += t.tolist()
            conv = [(0, k, k + 1) for k in range(1, len(q["p"]) - 1)]
            for tri in conv:
                idx += [base + j for j in tri]
        node = {"name": part, "translation": [float(v) for v in origin]}
        if pos:
            big = len(pos) > 65535
            prim = {"attributes": {"POSITION": acc(np.array(pos, "<f4"), "VEC3", 5126, 34962, True),
                                   "NORMAL": acc(np.array(nrm, "<f4"), "VEC3", 5126, 34962),
                                   "TEXCOORD_0": acc(np.array(uv, "<f4"), "VEC2", 5126, 34962)},
                    "indices": acc(np.array(idx, "<u4" if big else "<u2"), "SCALAR", 5125 if big else 5123, 34963), "material": 0}
            meshes.append({"name": part, "primitives": [prim]})
            node["mesh"] = len(meshes) - 1
        nodes.append(node)
    for name, p in model.marks.items():
        nodes.append({"name": name, "translation": [float(v) for v in p]})
    names = [n["name"] for n in nodes]
    kids = set()
    for child, parent in (parents or {}).items():
        a, b = nodes[names.index(parent)], names.index(child)
        a.setdefault("children", []).append(b)
        kids.add(b)
    # (children are written relative to their parent)
    world = [np.array(n["translation"]) for n in nodes]
    for child, parent in (parents or {}).items():
        i = names.index(child)
        nodes[i]["translation"] = (world[i] - world[names.index(parent)]).tolist()
    gltf = {"asset": {"version": "2.0", "generator": "Bloxov gun kit"}, "scene": 0,
            "scenes": [{"nodes": [i for i in range(len(nodes)) if i not in kids]}], "nodes": nodes, "meshes": meshes, "materials": [mat],
            "textures": [{"source": i, "sampler": 0} for i in range(len(images))], "images": images,
            "samplers": [{"magFilter": 9728, "minFilter": 9984, "wrapS": 33071, "wrapT": 33071}],
            "accessors": accs, "bufferViews": views, "buffers": [{"byteLength": 0}]}
    while len(blob) % 4:
        blob.append(0)
    gltf["buffers"][0]["byteLength"] = len(blob)
    js = json.dumps(gltf, separators=(",", ":")).encode()
    js += b" " * ((4 - len(js) % 4) % 4)
    data = struct.pack("<III", 0x46546C67, 2, 28 + len(js) + len(blob)) + struct.pack("<II", len(js), 0x4E4F534A) + js \
        + struct.pack("<II", len(blob), 0x004E4942) + bytes(blob)
    os.makedirs(os.path.dirname(path), exist_ok=True)
    with open(path, "wb") as f:
        f.write(data)
    model.stats["kb"] = round(len(data) / 1024, 1)
    return model.stats
