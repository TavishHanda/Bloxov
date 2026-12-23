"""The Leviathan's blast (0.40.96, owner: "maybe even a blasted part of the boat because of the failed science experiment
lore"): Raijin's tank burst in the lab's hall, and it went up through the engine room, the hold and the main deck and out
of the port side. The holes and the bent deck plates are gen_riptide.py's (BLAST_*, BENT); this draws what is torn about
them, for the hull, the two decks below and the lab:

- `bent_deck`: a deck plate folded down out of its deck: buckled sheets with torn sides over its bent beams.
- `torn_holes`: plate teeth curled up round a hole's edge, burnt black round it on both sides, cables hanging out of it.
- `torn_side`: the same round a gap in an upright wall.
- `wreckage`: what came down with it.

Nothing here has a box of its own, so nothing sticks out more than a hand into where people walk.
"""
import math
import random

import make_building as mb
import make_riptide as R
from make_building import uv_world
from make_riptide import mat, cyl, t_item

OX = 48.0
SOOT = 3.2          # how far the burn reaches from an edge


def soot_decal(a):
    """Soot for the see-through sheet: solid black along the bottom, thinning out to nothing at the top."""
    def paint(c):
        rng = random.Random("soot")
        c.rect(0, 0, c.w, c.h, "clear")
        for y in range(c.h):
            near = 1.0 - y / (c.h - 1)
            for x in range(c.w):
                if rng.random() < near ** 1.5 * 1.05 - 0.03:
                    c.put(x, y, "rx_black" if rng.random() < 0.35 + 0.5 * near else "rx_iron")
    a.add("soot", 56, 56, paint)


def _inside(rects, x, z):
    return any(r[0] < x < r[1] and r[2] < z < r[3] for r in rects)


def _far(rects, x, z):
    """How far a point is from the nearest of the holes."""
    return min(math.hypot(max(r[0] - x, 0.0, x - r[1]), max(r[2] - z, 0.0, z - r[3])) for r in rects)


def _soot_quad(m, pts, fars, n):
    """One square of soot: how black each corner is goes by how far it is from the hole."""
    u0, v0, u1, v1 = m.decals.regions["soot"]
    k = random.Random("%.2f%.2f%.2f" % pts[0]).random() * 0.6
    # (the picture's other way runs across the fade, or the grain draws as long stripes)
    across = (2, 3) if abs(fars[1] - fars[0]) + abs(fars[2] - fars[3]) > abs(fars[3] - fars[0]) + abs(fars[2] - fars[1]) else (1, 2)
    flip = {tuple(round(v, 4) for v in p): (d, i) for i, (p, d) in enumerate(zip(pts, fars))}

    def uv(q, _n):
        out = []
        for p in q:
            d, i = flip[tuple(round(v, 4) for v in p)]
            out.append((u0 + (u1 - u0) * (k + (0.4 if i in across else 0.0)), v0 + (v1 - v0) * min(1.0, d / SOOT)))
        return out
    m.b.poly(pts, n, "graffiti", uv)


def _tooth(m, a, b, out, up, rng):
    """A torn point of plate from the edge a-b, leaning `out` (into the hole) and `up`."""
    t = rng.uniform(0.25, 0.75)
    reach, lift = rng.uniform(0.12, 0.42), rng.uniform(0.1, 0.42)
    tip = tuple(a[k] + (b[k] - a[k]) * t + out[k] * reach + up[k] * lift for k in range(3))
    n = mb.norm(mb.cross(mb.v_sub(b, a), mb.v_sub(tip, a)))
    m.b.poly([a, b, tip], n, "rip_iron", uv_world(1.0))
    m.b.poly([a, b, tip], tuple(-v for v in n), "rip_steel_in", uv_world(1.0))


def torn_holes(m, holes, y, floor_at, ramps=(), under=None, thick=0.25, at=(OX, 0.0), teeth=True):
    """Round the holes (world x0, x1, z0, z1) in the deck whose top is at y. floor_at(x, z): is there deck there (model
    x)? ramps: the bent plates' heads (x0, x1, z), where the deck folds down instead of tearing. at: the model's origin.
    teeth False: only the soot (concrete doesn't curl up, riptide_war.py)."""
    holes = [(a - at[0], b - at[0], c - at[1], d - at[1]) for a, b, c, d in holes]
    ramps = [(a - at[0], b - at[0], z - at[1]) for a, b, z in ramps]
    rng = random.Random("torn%.1f" % y)
    t_item(m)
    for x0, x1, z0, z1 in holes if teeth else ():
        for ax, edge, lo, hi, sg in (("z", x0, z0, z1, -1), ("z", x1, z0, z1, 1), ("x", z0, x0, x1, -1), ("x", z1, x0, x1, 1)):
            t = lo
            while t < hi - 0.05:
                e = min(hi, t + rng.uniform(0.35, 0.7))
                mid = (t + e) / 2
                px, pz = (edge + sg * 0.1, mid) if ax == "z" else (mid, edge + sg * 0.1)
                fold = any(a - 0.3 < px < b + 0.3 and abs(pz - z) < 0.5 for a, b, z in ramps)
                if not _inside(holes, px, pz) and floor_at(px, pz) and not fold:
                    p, q = ((edge, y, t), (edge, y, e)) if ax == "z" else ((t, y, edge), (e, y, edge))
                    out = (-sg, 0, 0) if ax == "z" else (0, 0, -sg)
                    if rng.random() < 0.8:
                        _tooth(m, p, q, out, (0, 1, 0) if rng.random() < 0.7 else (0, -1, 0), rng)
                    if rng.random() < 0.18:                       # a cable or a burst pipe hanging out of the deck
                        L, r = rng.uniform(0.6, 1.7), rng.choice((0.03, 0.03, 0.06))
                        cyl(m.b, ((p[0] + q[0]) / 2 - out[0] * 0.05, y - thick - L / 2, (p[2] + q[2]) / 2 - out[2] * 0.05), r, L,
                            "rip_iron" if r < 0.05 else "rip_pipe", "rip_iron", sides=5)
                t = e
    m.b.group = None
    gx0, gx1 = min(h[0] for h in holes) - 3.0, max(h[1] for h in holes) + 3.0
    gz0, gz1 = min(h[2] for h in holes) - 3.0, max(h[3] for h in holes) + 3.0
    xs = _grid(gx0, gx1, [v for h in holes for v in h[:2]])
    zs = _grid(gz0, gz1, [v for h in holes for v in h[2:]])
    for xa, xb in zip(xs, xs[1:]):
        for za, zb in zip(zs, zs[1:]):
            mx, mz = (xa + xb) / 2, (za + zb) / 2
            if _inside(holes, mx, mz) or _far(holes, mx, mz) > SOOT or not all(
                    floor_at(mx + dx * (xb - xa) * 0.49, mz + dz * (zb - za) * 0.49) for dx in (-1, 1) for dz in (-1, 1)):
                continue
            sq = [(xa, za), (xb, za), (xb, zb), (xa, zb)]
            far = [_far(holes, *p) for p in sq]
            _soot_quad(m, [(x, y + 0.014, z) for x, z in sq], far, (0, 1, 0))
            if under is None or under(mx, mz):
                _soot_quad(m, [(x, y - thick - 0.012, z) for x, z in sq], far, (0, -1, 0))


def _grid(lo, hi, stops, step=1.0):
    vals = sorted({lo, hi} | {v for v in stops if lo < v < hi})
    out = []
    for a, b in zip(vals, vals[1:]):
        n = max(1, round((b - a) / step))
        out += [a + (b - a) * k / n for k in range(n)]
    return out + [hi]


def torn_side(m, x, half, z0, z1, y0, y1, seed):
    """Round a gap in an upright wall across x (model x, half its thickness), z0..z1, y0..y1: plate teeth bent outwards
    (away from the ship's middle), burnt round it on both faces."""
    rng = random.Random(seed)
    sg = -1 if x < 0 else 1
    t_item(m)
    edges = [((x, y0, z0), (x, y1, z0), (0, 0, 1)), ((x, y0, z1), (x, y1, z1), (0, 0, -1)), ((x, y0, z0), (x, y0, z1), (0, 1, 0))]
    for a, b, out in edges:
        L = math.dist(a, b)
        t = 0.0
        while t < L - 0.05:
            e = min(L, t + rng.uniform(0.4, 0.8))
            p, q = (tuple(a[k] + (b[k] - a[k]) * v / L for k in range(3)) for v in (t, e))
            if out[1] <= 0 and rng.random() < 0.85 or out[1] > 0 and rng.random() < 0.5:
                _tooth(m, p, q, out, (sg, 0, 0), rng)
            t = e
    m.b.group = None
    ys = _grid(y0 if y0 < -3.9 else y0 - 3.0, y1, [y0, 4.0])
    zs = _grid(z0 - 3.0, z1 + 3.0, [z0, z1, 56.0])
    gap = [(z0, z1, y0, y1 + 99.0)]
    for ya, yb in zip(ys, ys[1:]):
        for za, zb in zip(zs, zs[1:]):
            if _inside(gap, (za + zb) / 2, (ya + yb) / 2) or _far(gap, (za + zb) / 2, (ya + yb) / 2) > SOOT:
                continue
            sq = [(za, ya), (zb, ya), (zb, yb), (za, yb)]
            # (only on plate: a sheet of soot left hanging in the next gap along was a wall to the AI, fit_shapes.py)
            if not all(m.inside((x, y_, z_)) for z_, y_ in ((za + 0.05, ya + 0.05), (zb - 0.05, ya + 0.05), (zb - 0.05, yb - 0.05),
                                                           (za + 0.05, yb - 0.05))):
                continue
            far = [_far(gap, *p) for p in sq]
            for face in (-1, 1):
                xf = x + face * (half + 0.014)
                _soot_quad(m, [(xf, yy, zz) for zz, yy in sq], far, (face, 0, 0))


def bent_deck(m, row, top="rip_deck", edge="rip_iron", beams="rip_steel_in"):
    """A deck plate folded down out of its deck (the box is a smooth ramp, walked as one): sheets a metre and a half
    long, each a finger out of line with the next, torn along both sides, its beams bent under it."""
    c, s, yaw, pitch = row["pos"], row["size"], row["yaw"], row["pitch"]
    rng = random.Random("bent%.1f%.1f" % (c[0], c[2]))
    w, L = s[0] / 2, s[2]

    def at(x, up, z):
        return mb.v_add(c, mb.rot((x, s[1] / 2 + up, z), yaw, pitch))
    n = max(3, round(L / 1.4))
    rows = []
    for k in range(n + 1):
        z = -L / 2 + L * k / n
        end = k in (0, n)
        rows.append([(z, 0.0 if end else rng.uniform(-0.035, 0.02), x) for x in (-w, -w / 3, w / 3, w)])
    nrm = mb.rot((0, 1, 0), yaw, pitch)
    for a, b in zip(rows, rows[1:]):
        for i in range(3):
            pts = [at(a[i][2], a[i][1], a[i][0]), at(a[i + 1][2], a[i + 1][1], a[i + 1][0]),
                   at(b[i + 1][2], b[i + 1][1], b[i + 1][0]), at(b[i][2], b[i][1], b[i][0])]
            for tri in ((pts[0], pts[1], pts[2]), (pts[0], pts[2], pts[3])):
                nn = mb.norm(mb.cross(mb.v_sub(tri[1], tri[0]), mb.v_sub(tri[2], tri[0])))
                if mb.dot(nn, nrm) < 0:
                    nn = tuple(-v for v in nn)
                m.b.poly(list(tri), nn, top, uv_world())
    t_item(m)
    for side in (-1, 1):                                           # the torn sides
        z = -L / 2 + 0.1
        while z < L / 2 - 0.3:
            e = min(L / 2 - 0.05, z + rng.uniform(0.4, 0.9))
            _tooth(m, at(side * w, 0.0, z), at(side * w, 0.0, e), mb.rot((side, 0, 0), yaw, pitch),
                   tuple(-v * rng.uniform(0.2, 1.0) for v in nrm), rng)
            z = e
    m.b.group = None
    m.box(c, s, lambda nn, mid, q: None if nn[1] > 0.5 else (edge, uv_world(1.0)), yaw=yaw, pitch=pitch)
    for x in (-w + 0.35, 0.0, w - 0.35):                           # the beams under it
        m.box(mb.v_add(c, mb.rot((x, -s[1] / 2 - 0.13, 0.0), yaw, pitch)), (0.16, 0.26, L - 0.5), mat(beams),
              yaw=yaw, pitch=pitch, cull=False)
    k = -L / 2 + 0.5                                              # burnt from end to end (darker and lighter by turns:
    dark = 0                                                      # level soot has no grain, it drew as long stripes)
    while k < L / 2 - 0.5:
        for i in range(3):
            xa, xb = -w + 2 * w * i / 3, -w + 2 * w * (i + 1) / 3
            pts = [at(xa, 0.03, k), at(xb, 0.03, k), at(xb, 0.03, k + 1.0), at(xa, 0.03, k + 1.0)]
            _soot_quad(m, pts, [rng.uniform(0.6, 1.2) + (1.5 if dark ^ (j > 1) else 0.0) for j in range(4)], nrm)
        k += 1.0
        dark ^= 1


def wreckage(m, row):
    """What the blast brought down: a heap that fills its box, sheets of deck lying on it every way, beams through it."""
    c, s = row["pos"], row["size"]
    rng = random.Random("wreck%.2f" % s[0])
    y1 = c[1] + s[1] / 2
    m.box(c, s, lambda n, mid, q: None if n[1] < -0.7 else ("rip_deck" if n[1] > 0.7 else "rip_iron", uv_world(1.0)))
    t_item(m)
    for _ in range(7):
        w, d = rng.uniform(0.9, 1.7), rng.uniform(0.9, 1.9)
        x = c[0] + rng.uniform(-1, 1) * (s[0] / 2 - w / 2)
        z = c[2] + rng.uniform(-1, 1) * (s[2] / 2 - d / 2)
        m.box((x, y1 - 0.02, z), (w, 0.08, d), mat(rng.choice(("rip_deck", "rip_iron", "rip_steel_in", "rip_floor_g"))),
              yaw=rng.uniform(-40, 40), pitch=rng.uniform(-6, 6), cull=False)
    for side in (-1, 1):                                          # sheets leaning on its sides
        for ax in (0, 2):
            for _ in range(2):
                a = rng.uniform(-0.6, 0.6) * s[2 - ax] / 2
                p = [c[0], c[1], c[2]]
                p[ax] += side * (s[ax] / 2 - 0.02)
                p[2 - ax] += a
                m.box(p, (0.07, s[1] * 0.9, 1.0) if ax == 0 else (1.0, s[1] * 0.9, 0.07),
                      mat(rng.choice(("rip_deck", "rip_steel_in", "rip_hazard"))), pitch=0.0, yaw=rng.uniform(-7, 7), cull=False)
    m.b.group = None
