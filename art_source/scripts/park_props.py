"""The park's generic props, drawn the same way in every model (map 3, The Park, art step 2): the rockwork that
stands as cover all over the park, crates, planters, bushes, hedges, benches, tables, fences, posts, the cars, vans,
buses, lorries and containers. make_park.py adds STYLES here to every model's (a zone's own STYLES win).

Every prop stays inside its gray box (the box is the collision):
- rock: the gray box's rockwork is three overlapping turned boxes. On lawn (the ground mask's lawn channel under the
  group) it is sculpted faux rock: a lofted, ledged boulder in one of three painted-concrete tints, moss on what
  faces up. On paving or asphalt it is park junk stacked as cover: crate stacks, tarp-covered pallets, plywood
  crates. Each box varies by its own seed, so nothing repeats.
- bush: leafy clumps (walk-through, see-through-ish lumps, not a block); hedge: a lumpy clipped hedge (solid).
- vehicles: real car / van / bus / lorry shapes with wheels, glass, lights; containers with corner posts, rails and
  door bars.
- fences: hoarding panels between steel posts (opaque like the gray box: a see-through fence would change what you
  can see), barbed wire over the staff yard's; the kiddie land's low fence is a real picket railing.
"""
import math
import os
import random
import sys

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import make_building as mb   # noqa: E402
import park_kit as K         # noqa: E402
from park_kit import Canvas, C, shade   # noqa: E402
from make_building import rot, v_sub, v_add, v_scale, cross, dot, norm   # noqa: E402

ROOT = mb.ROOT


# ------------------------------------------------------------------------------------------------ kit textures
def rockwork(base, moss=0.0):
    def paint(rng):
        """Sculpted rockwork, painted concrete: uneven strata with dark cracks, chisel facets, damp streaks."""
        c = Canvas(64, 64, C(base))
        y = 0
        while y < 64:
            h = rng.randint(3, 8)
            col = rng.choice([shade(base, 0.9), C(base), shade(base, 1.07), shade(base, 0.95)])
            for yy in range(y, min(64, y + h)):
                for x in range(64):
                    c.put(x, yy, col)
            wob = 0
            for x in range(64):
                wob = max(-1, min(1, wob + rng.choice((-1, 0, 0, 1))))
                c.put(x, (y + h - 1 + wob) % 64, shade(base, 0.6))
            y += h
        c.noise(0, 0, 64, 64, [shade(base, 0.85), shade(base, 1.1)], 0.22, rng)
        for _ in range(10):                      # vertical cracks
            x, yy = rng.randrange(64), rng.randrange(64)
            for k in range(rng.randint(3, 9)):
                c.put(x % 64, yy % 64, shade(base, 0.52))
                x += rng.choice((-1, 0, 0, 1))
                yy += 1
        K.streaks(c, [shade(base, 0.76), C("4f5a37")], 10, rng)
        if moss:
            c.blotch([C("55663a"), C("4b5a33"), C("627043")], int(30 * moss), rng, size=(2, 6))
        return c
    return paint


def moss_top(rng):
    """The tops of the rockwork: moss and grass grown over the paint, bare rock showing through."""
    base = "5d6a3d"
    c = Canvas(64, 64, C(base))
    c.noise(0, 0, 64, 64, [C("4f5c33"), C("6a7746"), C("7a6c57"), C("6e6250")], 0.4, rng)
    c.blotch([C("756855"), C("6a5e4c")], 10, rng, size=(3, 7))
    c.blotch([C("4a5631")], 10, rng, size=(2, 5))
    return c


def tarp(base):
    def paint(rng):
        """A faded tarpaulin pulled over a stack: folds, eyelets, grime in the creases."""
        c = Canvas(64, 64, C(base))
        c.noise(0, 0, 64, 64, [shade(base, 0.9), shade(base, 1.08)], 0.15, rng)
        for _ in range(9):
            x = rng.randrange(64)
            for y in range(64):
                if rng.random() < 0.8:
                    c.put((x + y // 9) % 64, y, shade(base, 0.72))
        for x in range(2, 64, 8):
            c.put(x, 62, C("8c8a80"))
        K.soot_bottom(c, base, rng, rows=12, strength=0.45)
        return c
    return paint


def plywood(rng):
    """Weathered plywood sheets (1.2 x 2.4 m), screw lines, grey and stained."""
    base = "6b5d4a"
    c = Canvas(64, 64, C(base))
    c.noise(0, 0, 64, 64, [shade(base, 0.88), shade(base, 1.05), C("66625a")], 0.3, rng)
    for x in range(0, 64, 19):
        for y in range(64):
            c.put(x, y, shade(base, 0.6))
    for y in (0, 38):
        for x in range(64):
            c.put(x, y, shade(base, 0.6))
    K.streaks(c, [shade(base, 0.75)], 14, rng)
    K.soot_bottom(c, base, rng, rows=10, strength=0.5)
    return c


def pallet(rng):
    """The side of stacked pallets: slats and dark gaps, 14 cm a pallet."""
    base = "7b6a50"
    c = Canvas(64, 64, C("2e2a25"))
    for y0 in range(0, 64, 2):
        if (y0 // 2) % 3 == 0:
            continue
        col = rng.choice([C(base), shade(base, 0.9), shade(base, 1.08)])
        for x in range(64):
            c.put(x, y0, col)
            c.put(x, y0 + 1, col)
    for x in range(0, 64, 16):
        for y in range(64):
            if (y // 2) % 3 == 0:
                c.put(x, y, shade(base, 0.8))
                c.put(x + 1, y, shade(base, 0.8))
    return c


def crate_b(rng):
    """A painted (army-green) supply crate: frame boards, stencil band, chipped."""
    base = "5c6447"
    c = Canvas(64, 64, C(base))
    c.noise(0, 0, 64, 64, [shade(base, 0.9), shade(base, 1.07)], 0.15, rng)
    for y in range(0, 64, 5):
        for x in range(64):
            c.put(x, y, shade(base, 0.72))
    for x0, y0, x1, y1 in ((0, 0, 64, 4), (0, 60, 64, 64), (0, 0, 4, 64), (60, 0, 64, 64)):
        c.rect(x0, y0, x1, y1, shade(base, 0.85))
    c.rect(14, 28, 50, 34, C("8f8a72"))
    K.chips(c, [C(K.WOOD), C("4c3b2b")], 14, rng)
    return c


def hoarding(rng):
    """Site hoarding: painted plywood boards, faded park green, peeling, a stencil line and grime."""
    base = "52624c"
    c = Canvas(64, 64, C(base))
    c.noise(0, 0, 64, 64, [shade(base, 0.92), shade(base, 1.07)], 0.15, rng)
    for x in range(0, 64, 19):
        for y in range(64):
            c.put(x, y, shade(base, 0.65))
    K.chips(c, [C("7d6c55"), C("6e5d48")], 30, rng, size=(1, 4))
    K.streaks(c, [shade(base, 0.75), C(K.RUST)], 12, rng)
    K.soot_bottom(c, base, rng, rows=14, strength=0.55)
    return c


def car_grille(rng):
    c = Canvas(64, 64, C("3a3b3c"))
    for y in range(0, 64, 3):
        for x in range(64):
            c.put(x, y, C("232425"))
    return c


def lamp_lens(base):
    def paint(rng):
        c = Canvas(64, 64, C(base))
        c.noise(0, 0, 64, 64, [shade(base, 0.85), shade(base, 1.1)], 0.3, rng)
        return c
    return paint


def wheel_hub(rng):
    """A wheel seen side on (fitted to the face): tyre, a dull steel rim, the hub."""
    c = Canvas(64, 64, C("2c2c2e"))
    for y in range(64):
        for x in range(64):
            r = math.hypot(x - 31.5, y - 31.5)
            if r < 20:
                c.put(x, y, C("6f7272") if r > 7 else C("4a4c4d"))
            if 19 <= r < 21 or 6 <= r < 8:
                c.put(x, y, C("3f4142"))
    return c


def barbed(rng):
    c = Canvas(64, 64, C("4a4b4c"))
    c.noise(0, 0, 64, 64, [C(K.RUST), C("3a3b3c")], 0.3, rng)
    return c


KIT_ADD = {
    "pk_rockwork_sand": rockwork("7b6c58"), "pk_rockwork_grey": rockwork("767370", moss=0.6),
    "pk_rockwork_red": rockwork("735c4c"), "pk_rock_moss": moss_top,
    "pk_tarp_blue": tarp("435568"), "pk_tarp_green": tarp("56603f"), "pk_plywood": plywood, "pk_pallet": pallet,
    "pk_crate_b": crate_b, "pk_hoarding": hoarding, "pk_grille": car_grille, "pk_lamp_lens": lamp_lens("a8a28a"),
    "pk_tail_lens": lamp_lens("7a3a30"), "pk_wheel": wheel_hub, "pk_barbed": barbed,
}
for _k, _v in KIT_ADD.items():
    K.KIT.setdefault(_k, _v)


# ------------------------------------------------------------------------------------------------ a local frame
class Frame:
    """Draws in a box's own frame: x across, y up from the box's bottom, z along (the box's yaw, plus 90 when
    turn=True so local z runs along world x)."""

    def __init__(self, m, c, yaw, turn=False):
        self.m, self.c, self.yaw = m, c, yaw + (90.0 if turn else 0.0)

    def p(self, x, y, z):
        o = rot((x, 0.0, z), self.yaw, 0.0)
        return (self.c[0] + o[0], self.c[1] + y, self.c[2] + o[2])

    def box(self, x, y, z, sx, sy, sz, mat, yaw=0.0, bottom=False, top=True):
        """A box (centre x, y, z local) of one material, or style(n) -> name."""
        def st(n, mid, q):
            if n[1] < -0.7 and not bottom:
                return None
            if n[1] > 0.7 and not top:
                return None
            return mat(n) if callable(mat) else mat
        self.m.box(self.p(x, y, z), (sx, sy, sz), st, yaw=self.yaw + yaw, cull=False)

    def poly(self, pts, mat, inside=None, tile=None):
        """A flat polygon (local corners); its normal faces away from `inside` (local), else by winding."""
        w = [self.p(*q) for q in pts]
        n = norm(cross(v_sub(w[1], w[0]), v_sub(w[2], w[0])))
        if inside is not None:
            ci = self.p(*inside)
            mid = tuple(sum(q[k] for q in w) / len(w) for k in range(3))
            if dot(n, v_sub(mid, ci)) < 0:
                n = v_scale(n, -1.0)
        name = mat(n) if callable(mat) else mat
        if isinstance(name, tuple):
            self.m.b.poly(w, n, name[0], name[1])
        else:
            self.m.b.poly(w, n, name, self.m.uv() if tile is None else self.m.uv(tile))

    def cyl(self, x, y, z, r, h, mat, axis="y", sides=8, cap=None, caps=(True, True)):
        ring = [(math.cos(2 * math.pi * (k + 0.5) / sides), math.sin(2 * math.pi * (k + 0.5) / sides)) for k in range(sides)]

        def pt(e, u, v):
            if axis == "y":
                return (x + u * r, y + e * h / 2, z + v * r)
            if axis == "x":
                return (x + e * h / 2, y + v * r, z + u * r)
            return (x + u * r, y + v * r, z + e * h / 2)
        ctr = (x, y, z)
        for e, on in zip((-1, 1), caps):
            if on:
                self.poly([pt(e, u, v) for u, v in ring], cap or mat, inside=ctr)
        for k in range(sides):
            (u0, v0), (u1, v1) = ring[k], ring[(k + 1) % sides]
            self.poly([pt(-1, u0, v0), pt(-1, u1, v1), pt(1, u1, v1), pt(1, u0, v0)], mat, inside=ctr)

    def bar(self, a, b, w, mat):
        """A thin square bar between two local points (four sides)."""
        p0, p1 = self.p(*a), self.p(*b)
        d = norm(v_sub(p1, p0))
        u = norm(cross(d, (0.0, 1.0, 0.0) if abs(d[1]) < 0.9 else (1.0, 0.0, 0.0)))
        v = norm(cross(d, u))
        h = w / 2
        for aa, bb in ((u, v), (v, v_scale(u, -1.0)), (v_scale(u, -1.0), v_scale(v, -1.0)), (v_scale(v, -1.0), u)):
            off, side = v_scale(aa, h), v_scale(bb, h)
            pts = [v_add(v_add(p0, off), v_scale(side, -1.0)), v_add(v_add(p0, off), side),
                   v_add(v_add(p1, off), side), v_add(v_add(p1, off), v_scale(side, -1.0))]
            self.m.b.poly(pts, aa, mat, self.m.uv())

    def extrude_x(self, prof, x0, x1, mat_side, mat_strip, inside_y):
        """A side profile [(z, y)...] (convex, in order) extruded across x0..x1: two sides and the strips round it.
        mat_strip(k) -> material of the strip from point k to k+1."""
        ctr = ((x0 + x1) / 2, inside_y, sum(q[0] for q in prof) / len(prof))
        for xx in (x0, x1):
            self.poly([(xx, y, z) for z, y in prof], mat_side, inside=ctr)
        for k in range(len(prof)):
            (za, ya), (zb, yb) = prof[k], prof[(k + 1) % len(prof)]
            mat = mat_strip(k)
            if mat:
                self.poly([(x0, ya, za), (x1, ya, za), (x1, yb, zb), (x0, yb, zb)], mat, inside=ctr)


def row_frame(m, row, turn_long=False, c=None):
    c = c or row["pos"]
    s = row["size"]
    turn = turn_long and s[0] > s[2]
    f = Frame(m, (c[0], c[1] - s[1] / 2, c[2]), row["yaw"], turn)
    W, L = (s[2], s[0]) if turn else (s[0], s[2])
    return f, W, s[1], L


def seed(m, row, salt=""):
    c = row["pos"]
    return random.Random("%s:%.2f:%.2f:%.2f:%s" % (m.name, c[0], c[1], c[2], salt))


# ------------------------------------------------------------------------------------------------ lofts
def chamfer_ring(hx, hz, ch, step):
    """Points round a rectangle with its corners cut (ch: metres), every `step` metres along the long sides."""
    corners = [(hx, -hz + ch), (hx, hz - ch), (hx - ch, hz), (-hx + ch, hz), (-hx, hz - ch), (-hx, -hz + ch),
               (-hx + ch, -hz), (hx - ch, -hz)]
    pts = []
    for k in range(8):
        a, b = corners[k], corners[(k + 1) % 8]
        L = math.hypot(b[0] - a[0], b[1] - a[1])
        n = max(1, int(L / step)) if k % 2 == 0 else 1
        for i in range(n):
            t = i / n
            pts.append((a[0] + (b[0] - a[0]) * t, a[1] + (b[1] - a[1]) * t))
    return pts


def loft(f, base, rings, apex, mat_side, mat_top, rng, jit=0.12, inside_r=None, jit_max=None):
    """Lofts rings over one template ring `base` [(x, z)]: rings [(y, scale, (dx, dz))]; each point pulled in by up
    to `jit` (never out: the result stays inside the template's box). apex (x, y, z) or None (a flat top)."""
    N = len(base)
    made = []
    for y, sc, (dx, dz) in rings:
        ring = []
        sx, sz = sc if isinstance(sc, tuple) else (sc, sc)
        for x, z in base:
            j = rng.uniform(0.0, jit)
            if jit_max is not None:           # (pulled in by at most jit_max metres)
                j = min(j, jit_max / max(math.hypot(x, z), 1e-3))
            ring.append((x * sx * (1.0 - j) + dx, y, z * sz * (1.0 - j) + dz))
        made.append(ring)
    H = (apex[1] if apex else rings[-1][0])
    ctr_y = H * 0.45

    def m_of(n):
        return mat_top if n[1] > 0.55 else mat_side
    for i in range(len(made) - 1):
        r0, r1 = made[i], made[i + 1]
        for k in range(N):
            a0, a1, b0, b1 = r0[k], r0[(k + 1) % N], r1[k], r1[(k + 1) % N]
            ins = (0.0, (a0[1] + b0[1]) / 2, 0.0)
            f.poly([a0, a1, b1], m_of, inside=ins)
            f.poly([a0, b1, b0], m_of, inside=ins)
    top = made[-1]
    if apex:
        for k in range(N):
            f.poly([top[k], top[(k + 1) % N], apex], m_of, inside=(apex[0], top[k][1] - 0.5, apex[2]))
    else:
        f.poly(top, m_of, inside=(0.0, ctr_y, 0.0))


# ------------------------------------------------------------------------------------------------ ground lookup
_MASK = []


def ground_at(m, x, z):
    """What the ground is under a model point: 'lawn', 'asphalt', 'path' or 'paving' (the ground mask)."""
    if not _MASK:
        path = os.path.join(ROOT, "assets", "textures", "park_ground_mask.png")
        _MASK.append(mb.read_png(path) if os.path.exists(path) else None)
    got = _MASK[0]
    if got is None:
        return "lawn"
    w, h, rows = got
    wx, wz = x + m.origin[0], z + m.origin[1]
    px = max(0, min(w - 1, int((wx + 180.0) * 2)))
    pz = max(0, min(h - 1, int((wz + 180.0) * 2)))
    c = rows[h - 1 - pz][px]
    if c[2] > 128:
        return "lawn"
    if c[1] > 128:
        return "asphalt"
    if c[0] > 128:
        return "path"
    return "paving"


_GROUP_GROUND = {}


def group_ground(m, row):
    key = (m.name, row.get("gid"))
    if key not in _GROUP_GROUND:
        rs = [r for r in m.data["boxes"] if r.get("gid") == row.get("gid") and r.get("kind") == "rock"]
        votes = [ground_at(m, r["pos"][0], r["pos"][2]) == "lawn" for r in rs] or [True]
        _GROUP_GROUND[key] = sum(votes) * 2 >= len(votes)
    return _GROUP_GROUND[key]


# ------------------------------------------------------------------------------------------------ rock
TINTS = ("pk_rockwork_sand", "pk_rockwork_grey", "pk_rockwork_red")
# (height fraction, inset in metres): the rockwork hugs its gray box (within ~0.35 m of every face, so what you bump
# into is drawn), the shape comes from ledges, lean and the chipped corners.
PROFILES = (
    [(0.0, 0.06), (0.3, 0.0), (0.62, 0.04), (0.92, 0.14)],                    # a boulder
    [(0.0, 0.04), (0.42, 0.0), (0.47, 0.18), (0.84, 0.14), (0.93, 0.2)],       # a ledge half way up
    [(0.0, 0.0), (0.28, 0.04), (0.33, 0.18), (0.72, 0.12), (0.9, 0.2)],        # stepped, a narrower top
)


def rock(m, row):
    rng = seed(m, row)
    f, W, H, L = row_frame(m, row)
    if group_ground(m, row):
        tint = TINTS[(row.get("gid") or 0) % 3]
        prof = PROFILES[rng.randrange(3)]
        hx, hz = W / 2, L / 2
        ch = min(min(hx, hz) * rng.uniform(0.3, 0.5), 0.26)
        base = chamfer_ring(hx, hz, ch, 0.7)
        rings = []
        c, s = row["pos"], row["size"]
        # (on the ground: sunk 10 cm, no hairline gap on rough ground; on a box: sat on its top)
        foot = -0.1 if c[1] - s[1] / 2 < 0.2 else 0.0
        for r in m.rows_of("rock"):           # (stacked on another rock: reach down into it, no gap under the overhang)
            if r is not row and abs(r["pos"][1] + r["size"][1] / 2 - (c[1] - s[1] / 2)) < 0.15 and \
                    abs(r["pos"][0] - c[0]) < (max(r["size"][0], r["size"][2]) + max(s[0], s[2])) / 2 and \
                    abs(r["pos"][2] - c[2]) < (max(r["size"][0], r["size"][2]) + max(s[0], s[2])) / 2:
                foot = -min(0.6, r["size"][1] * 0.4)
        for t, d in prof:
            y = foot if t == 0.0 else H * t
            lean = d * 0.5 if t else 0.0      # (an inset ring may lean a little, still inside)
            rings.append((y, (max(0.3, 1.0 - d / hx), max(0.3, 1.0 - d / hz)),
                          (rng.uniform(-lean, lean), rng.uniform(-lean, lean))))
        lx, lz = rings[-1][2]
        apex = (lx + rng.uniform(-0.2, 0.2) * hx * 0.4, H, lz + rng.uniform(-0.2, 0.2) * hz * 0.4)
        loft(f, base, rings, apex, tint, "pk_rock_moss", rng, jit=0.18, jit_max=0.08)
        return True
    junk(m, row, f, W, H, L, rng)
    return True


def crate_box(f, x, y0, z, sx, sy, sz, mat="pk_crate", yaw=0.0):
    f.box(x, y0 + sy / 2, z, sx, sy, sz, mat, yaw=yaw)


def junk(m, row, f, W, H, L, rng):
    """Park junk stacked as cover (the rockwork boxes that stand on paving or asphalt)."""
    kind = rng.choice(("crates", "crates", "tarp", "ply"))
    if kind == "crates":
        nx, nz = max(1, round(W / 1.4)), max(1, round(L / 1.4))
        nl = max(1, round(H / 1.25))
        cw, cd, ch = W / nx, L / nz, H / nl
        for i in range(nx):
            for j in range(nz):
                mat = rng.choice(("pk_crate", "pk_crate", "pk_crate_b", "pk_plywood"))
                for k in range(nl):
                    ins = rng.uniform(0.04, 0.12)
                    crate_box(f, -W / 2 + cw * (i + 0.5), ch * k, -L / 2 + cd * (j + 0.5), cw - ins, ch,
                              cd - ins, mat)          # (stacked flush: a gap between layers showed light through)
        return
    # (pallets under, then a tarp or a plywood crate over the stack)
    ph = 0.15 * rng.randint(1, 2)
    f.box(0.0, ph / 2, 0.0, W - 0.12, ph, L - 0.12, lambda n: "pk_pallet" if abs(n[1]) < 0.7 else "pk_planks_dark")
    if kind == "tarp":
        tex = rng.choice(("pk_tarp_blue", "pk_tarp_green"))
        base = chamfer_ring(W / 2, L / 2, min(W, L) * 0.12, 1.5)
        rings = [(ph, 0.97, (0, 0)), (H * 0.55, 1.0, (0, 0)), (H * 0.94, 0.95, (0, 0)), (H, 0.78, (0, 0))]
        loft(f, base, rings, None, tex, tex, rng, jit=0.05)
    else:
        f.box(0.0, ph + (H - ph) / 2, 0.0, W - 0.1, H - ph, L - 0.1, "pk_plywood")
        for sx in (-1, 1):                    # corner battens
            for sz in (-1, 1):
                f.box(sx * (W / 2 - 0.05), ph + (H - ph + 0.01) / 2, sz * (L / 2 - 0.05), 0.1, H - ph + 0.01, 0.1,
                      "pk_wood_dark")             # (1 cm over the crate's top: not in its plane)


# ------------------------------------------------------------------------------------------------ small props
def crate(m, row):
    f, W, H, L = row_frame(m, row)
    f.box(0.0, H / 2, 0.0, W - 0.08, H - 0.04, L - 0.08, "pk_crate")
    b = 0.06
    for sx in (-1, 1):                         # the edge battens, 4 cm proud
        for sz in (-1, 1):
            f.box(sx * (W / 2 - b / 2), H / 2, sz * (L / 2 - b / 2), b, H, b, "pk_wood_dark")
    for y in (b / 2, H - b / 2):
        for sz in (-1, 1):
            f.box(0.0, y, sz * (L / 2 - b / 2), W - 2 * b, b, b, "pk_wood_dark")
        for sx in (-1, 1):
            f.box(sx * (W / 2 - b / 2), y, 0.0, b, b, L - 2 * b, "pk_wood_dark")
    return True


def planter(m, row):
    f, W, H, L = row_frame(m, row)
    f.box(0.0, H / 2, 0.0, W, H, L, "pk_conc_dark", top=False)
    r = 0.14
    y = H
    f.poly([(-W / 2, y, -L / 2), (W / 2, y, -L / 2), (W / 2, y, -L / 2 + r), (-W / 2, y, -L / 2 + r)], "pk_coping", inside=(0, 0, 0))
    f.poly([(-W / 2, y, L / 2 - r), (W / 2, y, L / 2 - r), (W / 2, y, L / 2), (-W / 2, y, L / 2)], "pk_coping", inside=(0, 0, 0))
    f.poly([(-W / 2, y, -L / 2 + r), (-W / 2 + r, y, -L / 2 + r), (-W / 2 + r, y, L / 2 - r), (-W / 2, y, L / 2 - r)], "pk_coping", inside=(0, 0, 0))
    f.poly([(W / 2 - r, y, -L / 2 + r), (W / 2, y, -L / 2 + r), (W / 2, y, L / 2 - r), (W / 2 - r, y, L / 2 - r)], "pk_coping", inside=(0, 0, 0))
    f.poly([(-W / 2 + r, y, -L / 2 + r), (W / 2 - r, y, -L / 2 + r), (W / 2 - r, y, L / 2 - r), (-W / 2 + r, y, L / 2 - r)], "pk_soil", inside=(0, 0, 0))
    return True


def bush(m, row):
    """Leafy clumps along the box (walk-through by design: lumps of leaves, not a block)."""
    rng = seed(m, row)
    f, W, H, L = row_frame(m, row)
    long_z = L >= W
    n = max(1, round(max(W, L) / 1.3))
    cell = max(W, L) / n
    for k in range(n):
        a = -max(W, L) / 2 + cell * (k + 0.5)
        bw = min(W, L) * rng.uniform(0.85, 1.0)
        bl = cell * rng.uniform(1.0, 1.2)
        bl = min(bl, max(W, L) - abs(a) * 2 + cell) if n > 1 else min(W, L) if n == 1 and W == L else bl
        hx, hz = (bw / 2, bl / 2) if long_z else (bl / 2, bw / 2)
        hx, hz = min(hx, W / 2), min(hz, L / 2)
        cx, cz = (0.0, a) if long_z else (a, 0.0)
        cx = max(-W / 2 + hx, min(W / 2 - hx, cx))
        cz = max(-L / 2 + hz, min(L / 2 - hz, cz))
        h = H * rng.uniform(0.8, 1.0)
        base = [(cx + x, z + cz) for x, z in chamfer_ring(hx, hz, min(hx, hz) * 0.6, 9.0)]
        rings = [(0.0, 0.8, (0, 0)), (h * 0.45, 1.0, (0, 0)), (h * 0.82, 0.78, (0, 0))]
        sub = Frame(m, f.p(0, 0, 0), f.yaw)
        local = [(x - cx, z - cz) for x, z in base]
        sub.c = f.p(cx, 0, cz)
        loft(sub, local, rings, (rng.uniform(-0.1, 0.1) * hx, h, rng.uniform(-0.1, 0.1) * hz), "pk_bush", "pk_bush",
             rng, jit=0.18)
    return True


def hedge(m, row):
    rng = seed(m, row)
    f, W, H, L = row_frame(m, row)
    base = chamfer_ring(W / 2, L / 2, min(W, L) * 0.18, 1.0)
    rings = [(0.0, 0.95, (0, 0)), (0.2, 1.0, (0, 0)), (H - 0.18, 1.0, (0, 0)), (H, 0.9, (0, 0))]
    loft(f, base, rings, None, "pk_hedge", "pk_hedge", rng, jit=0.05)
    return True


def bench(m, row):
    f, W, H, L = row_frame(m, row, turn_long=True)
    for z in (-L / 2 + 0.12, L / 2 - 0.12):     # cast iron ends
        f.box(0.0, 0.2, z, W - 0.1, 0.06, 0.07, "pk_iron")
        f.box(-W / 2 + 0.12, (H - 0.05) / 2, z, 0.07, H - 0.05, 0.07, "pk_iron")
        f.box(W / 2 - 0.12, (H - 0.05) / 2, z, 0.07, H - 0.05, 0.07, "pk_iron")
    for z in (-L / 2 + 0.12, L / 2 - 0.12):     # the bearers the slats rest on, over the ends' legs
        f.box(0.0, H - 0.07, z, W - 0.1, 0.05, 0.05, "pk_iron")
    for k in range(4):
        x = -W / 2 + 0.06 + k * (W - 0.12) / 3.0
        x = max(-W / 2 + 0.05, min(W / 2 - 0.05, x))
        f.box(x, H - 0.025, 0.0, 0.1 if k in (0, 3) else 0.14, 0.05, L, "pk_planks", bottom=True)
    return True


def table(m, row):
    f, W, H, L = row_frame(m, row, turn_long=True)
    if abs(W - L) < 0.3:                       # a square patio table: top, four legs
        f.box(0.0, H - 0.03, 0.0, W, 0.06, L, "pk_planks", bottom=True)
        for sx in (-1, 1):
            for sz in (-1, 1):
                f.box(sx * (W / 2 - 0.12), (H - 0.05) / 2, sz * (L / 2 - 0.12), 0.08, H - 0.05, 0.08, "pk_wood_dark")
        return True
    for k in range(3):                         # a picnic table: three boards, A-frame legs
        x = -W / 2 + W / 6 + k * W / 3
        f.box(x, H - 0.03, 0.0, W / 3 - 0.03, 0.06, L, "pk_planks", bottom=True)
    for z in (-L / 2 + 0.3, L / 2 - 0.3):
        for sx in (-1, 1):
            f.bar((sx * (W / 2 - 0.05), 0.0, z), (sx * 0.08, H - 0.06, z), 0.08, "pk_wood_dark")
        f.box(0.0, H - 0.08, z, W - 0.1, 0.06, 0.08, "pk_wood_dark")      # (1 cm into the boards)
    return True


def post(m, row):
    if row.get("group") in ("coaster_station",):
        return False
    f, W, H, L = row_frame(m, row)
    if row["colour"] == "wood":
        f.box(0.0, 0.1, 0.0, W, 0.2, L, "pk_concrete")
        f.box(0.0, 0.2 + (H - 0.2) / 2, 0.0, W - 0.06, H - 0.2, L - 0.06, "pk_wood_dark")
        return True
    if row["colour"] == "concrete":
        f.box(0.0, (H - 0.15) / 2, 0.0, W - 0.08, H - 0.15, L - 0.08, "pk_concrete")
        f.box(0.0, H - 0.075, 0.0, W, 0.15, L, "pk_coping")
        return True
    return False


# ------------------------------------------------------------------------------------------------ fences
def fence(m, row):
    f, W, H, L = row_frame(m, row, turn_long=True)
    y0 = 0.0
    if row["colour"] == "teal" and H <= 1.5:   # the kiddie land's low picket railing
        n = max(1, round(L / 2.0))
        for k in range(n + 1):
            z = -L / 2 + 0.04 + (L - 0.08) * k / n
            f.box(0.0, H / 2, z, min(W, 0.08), H, 0.08, "pk_steel_teal")
        for y in (0.15, H - 0.12):
            f.box(0.0, y, 0.0, 0.05, 0.05, L - 0.02, "pk_steel_teal")
        np_ = int(L / 0.18)
        for k in range(np_):
            z = -L / 2 + 0.09 + k * 0.18
            if z > L / 2 - 0.05:
                break
            f.bar((0.0, 0.0, z), (0.0, H - 0.06, z), 0.03, "pk_steel_teal")
        return True
    # hoarding between steel posts (opaque, like the gray box), the bottom of tall lake fences under water
    if row["pos"][1] - H / 2 < -0.5:
        y0 = row["pos"][1] - H / 2
    n = max(1, round(L / 2.5))
    seg = L / n
    rng = seed(m, row)
    for k in range(n + 1):
        z = -L / 2 + 0.06 + (L - 0.12) * k / n
        f.box(0.0, (H - 0.02) / 2, z, W, H - 0.02, 0.12, "pk_steel_grey")   # (its top 2 cm under the rail's)
    for k in range(n):
        z = -L / 2 + seg * (k + 0.5)
        mat = "pk_hoarding" if rng.random() < 0.8 else rng.choice(("pk_corr_fence", "pk_plywood"))
        f.box(0.0, (H - 0.05) / 2, z, W - 0.06, H - 0.05, seg - 0.12, mat)     # (down to the ground: no slit)
    f.box(0.0, H - 0.03, 0.0, W - 0.04, 0.06, L - 0.02, "pk_steel_grey", bottom=True)   # (2 cm in from the posts)
    if row.get("group") == "fence" and m.name == "park_backlot":
        wire(f, H, L, n)
    return True


def wire(f, H, L, n):
    """Barbed wire on cranked arms over the staff yard's fence (above reach)."""
    for k in range(n + 1):
        z = -L / 2 + 0.06 + (L - 0.12) * k / n
        f.bar((0.0, H - 0.05, z), (0.0, H + 0.45, z), 0.04, "pk_iron")
    for y in (H + 0.15, H + 0.3, H + 0.43):
        f.bar((0.0, y, -L / 2 + 0.06), (0.0, y, L / 2 - 0.06), 0.02, "pk_barbed")


# ------------------------------------------------------------------------------------------------ vehicles
def wheels(f, W, zs, r, wid, inset=0.0):
    for z in zs:
        for sx in (-1, 1):
            x = sx * (W / 2 - wid / 2 - inset)
            f.cyl(x, r, z, r, wid, "pk_rubber", axis="x", sides=10)
            f.cyl(x, r, z, r * 0.6, wid + 0.02, "pk_steel_grey", axis="x", sides=8)    # the rim, 1 cm proud
            f.cyl(x, r, z, r * 0.2, wid + 0.05, "pk_iron", axis="x", sides=6)          # the hub


def car(m, row):
    """A car from its body row (the cabin row above draws nothing itself)."""
    s = row["size"]
    cab = None
    for q in m.data["boxes"]:
        if q.get("gid") == row.get("gid") and q.get("kind") == "car_cabin":
            cab = q
    f, W, H, L = row_frame(m, row, turn_long=True)
    paint = {"car_a": "pk_car_red", "car_b": "pk_car_blue", "wall": "pk_car_white", "metal": "pk_car_white",
             "yellow": "pk_car_yellow", "teal": "pk_car_teal"}.get(row["colour"], "pk_car_red")
    rng = seed(m, row)
    if rng.random() < 0.4:
        paint = rng.choice(("pk_car_white", "pk_car_blue", "pk_car_teal", "pk_car_yellow", paint))
    # which end is the front: the cabin sits back from the middle
    off = 0.0
    if cab:
        d = (cab["pos"][0] - row["pos"][0], cab["pos"][2] - row["pos"][2])
        ax = rot((0.0, 0.0, 1.0), f.yaw, 0.0)
        off = d[0] * ax[0] + d[1] * ax[2]
    fz = -1.0 if off > 0 else 1.0
    hw = W / 2 - 0.02
    zf, zr = fz * (L / 2 - 0.02), -fz * (L / 2 - 0.02)
    cab_len = cab["size"][2] if cab and abs(cab["yaw"] - row["yaw"]) < 1 and cab["size"][2] > cab["size"][0] else (
        cab["size"][0] if cab else 2.2)
    cz0, cz1 = off - cab_len / 2, off + cab_len / 2
    cfront = cz1 if fz > 0 else cz0
    cback = cz0 if fz > 0 else cz1
    prof = [(zr, 0.3), (zf, 0.3), (zf, 0.62), (zf - fz * 0.15, 0.8), (cfront + fz * 0.1, H - 0.04),
            (cback - fz * 0.05, H), (zr + fz * 0.12, 0.92), (zr, 0.82)]
    f.extrude_x(prof, -hw, hw, paint, lambda k: paint, 0.6)
    wheels(f, W, (zf - fz * 0.78, zr + fz * 0.8), 0.31, 0.2, inset=-0.01)
    # the glasshouse: glass up to the roof band, the roof painted
    if cab:
        ch = cab["size"][1]
        cw = min(cab["size"][0], cab["size"][2]) / 2 - 0.02
        y0 = H
        cf, cb = cfront - fz * 0.05, cback + fz * 0.02
        lo = [(-cw, cb), (cw, cb), (cw, cf), (-cw, cf)]
        hi_f, hi_b = cf - fz * cab_len * 0.32, cb + fz * cab_len * 0.12
        rings = []
        for ring_y, ins, za, zb in ((y0, 0.0, cf, cb), (y0 + ch - 0.07, 0.14, hi_f, hi_b), (y0 + ch, 0.17, hi_f - fz * 0.04, hi_b + fz * 0.03)):
            rings.append([(-(cw - ins), ring_y, zb), (cw - ins, ring_y, zb), (cw - ins, ring_y, za), (-(cw - ins), ring_y, za)])
        ctr = (0.0, y0 + ch * 0.4, (cf + cb) / 2)
        for i, mat in ((0, "pk_glass_dark"), (1, paint)):
            r0, r1 = rings[i], rings[i + 1]
            for k in range(4):
                f.poly([r0[k], r0[(k + 1) % 4], r1[(k + 1) % 4], r1[k]], mat, inside=ctr)
        f.poly(rings[2], paint, inside=ctr)
    # lights and grille on the nose, tail lights on the back (1 cm proud)
    zl = zf + fz * 0.008
    for sx in (-1, 1):
        f.poly([(sx * (hw - 0.08), 0.6, zl), (sx * (hw - 0.34), 0.6, zl), (sx * (hw - 0.34), 0.72, zl), (sx * (hw - 0.08), 0.72, zl)],
               "pk_lamp_lens", inside=(0.0, 0.6, 0.0))
        zt = zr - fz * 0.008
        f.poly([(sx * (hw - 0.06), 0.62, zt), (sx * (hw - 0.3), 0.62, zt), (sx * (hw - 0.3), 0.76, zt), (sx * (hw - 0.06), 0.76, zt)],
               "pk_tail_lens", inside=(0.0, 0.6, 0.0))
    f.poly([(-0.4, 0.42, zl), (0.4, 0.42, zl), (0.4, 0.56, zl), (-0.4, 0.56, zl)], "pk_grille", inside=(0.0, 0.6, 0.0))
    return True


def car_cabin(m, row):
    return any(q.get("gid") == row.get("gid") and q.get("kind") == "car_body" for q in m.data["boxes"])


def van(m, row):
    rng = seed(m, row)
    f, W, H, L = row_frame(m, row, turn_long=True)
    paint = {"car_a": "pk_car_red", "car_b": "pk_car_blue", "wall": "pk_car_white", "metal": "pk_car_white"}.get(
        row["colour"], "pk_car_white")
    fz = rng.choice((-1.0, 1.0))
    hw = W / 2 - 0.03
    zf, zr = fz * (L / 2 - 0.02), -fz * (L / 2 - 0.02)
    ws0 = (zf - fz * 0.14, 1.02)               # windscreen bottom (a short nose: the van fills its box)
    ws1 = (zf - fz * 0.52, H - 0.04)           # windscreen top
    prof = [(zr, 0.32), (zf, 0.32), (zf, 0.92), ws0, ws1, (zr + fz * 0.06, H), (zr, H - 0.08)]
    strips = {3: "pk_glass_dark", 2: paint}
    f.extrude_x(prof, -hw, hw, paint, lambda k: strips.get(k, paint), 1.0)
    # cab side windows (1 cm proud), the sliding door's line
    for sx in (-1, 1):
        x = sx * (hw + 0.008)
        zb = zf - fz * 1.95
        za = zf - fz * 1.0
        f.poly([(x, 1.1, zb), (x, 1.1, za + fz * 0.0), (x, H - 0.25, ws1[0] + fz * 0.0 - fz * 0.12), (x, H - 0.25, zb)],
               "pk_glass_dark", inside=(0.0, 1.0, 0.0))
        zd = zf - fz * 2.05
        f.poly([(x, 0.4, zd), (x, 0.4, zd - fz * 0.04), (x, H - 0.3, zd - fz * 0.04), (x, H - 0.3, zd)], "pk_rubber",
               inside=(0.0, 1.0, 0.0))
    zl = zf + fz * 0.008
    for sx in (-1, 1):
        f.poly([(sx * (hw - 0.1), 0.62, zl), (sx * (hw - 0.4), 0.62, zl), (sx * (hw - 0.4), 0.76, zl), (sx * (hw - 0.1), 0.76, zl)],
               "pk_lamp_lens", inside=(0.0, 0.6, 0.0))
        zt = zr - fz * 0.008
        f.poly([(sx * (hw - 0.05), 0.6, zt), (sx * (hw - 0.2), 0.6, zt), (sx * (hw - 0.2), 1.0, zt), (sx * (hw - 0.05), 1.0, zt)],
               "pk_tail_lens", inside=(0.0, 0.6, 0.0))
    f.poly([(-0.45, 0.4, zl), (0.45, 0.4, zl), (0.45, 0.58, zl), (-0.45, 0.58, zl)], "pk_grille", inside=(0.0, 0.6, 0.0))
    zt = zr - fz * 0.008
    f.poly([(-0.008, 0.45, zt), (0.008, 0.45, zt), (0.008, H - 0.15, zt), (-0.008, H - 0.15, zt)], "pk_rubber",
           inside=(0.0, 0.6, 0.0))
    wheels(f, W, (zf - fz * 0.85, zr + fz * 0.9), 0.34, 0.22, inset=-0.02)
    return True


def bus(m, row):
    rng = seed(m, row)
    f, W, H, L = row_frame(m, row, turn_long=True)
    paint = {"yellow": "pk_car_yellow", "teal": "pk_car_teal", "wall": "pk_car_white"}.get(row["colour"], "pk_car_white")
    fz = rng.choice((-1.0, 1.0))
    hw = W / 2 - 0.02
    zf, zr = fz * (L / 2 - 0.02), -fz * (L / 2 - 0.02)
    lo, hi = min(zf, zr), max(zf, zr)
    y0 = 0.38
    sec = [(-hw, y0), (hw, y0), (hw, H - 0.28), (hw - 0.18, H - 0.02), (-(hw - 0.18), H - 0.02), (-hw, H - 0.28)]
    ctr = (0.0, H / 2, 0.0)
    # ends
    for z in (lo, hi):
        f.poly([(x, y, z) for x, y in sec], paint, inside=ctr)
    # roof and bottom strips
    for k in (2, 3, 4):
        (xa, ya), (xb, yb) = sec[k], sec[(k + 1) % 6]
        f.poly([(xa, ya, lo), (xb, yb, lo), (xb, yb, hi), (xa, ya, hi)], paint, inside=ctr)
    f.poly([(-hw, y0, lo), (hw, y0, lo), (hw, y0, hi), (-hw, y0, hi)], "pk_rubber", inside=ctr)
    # sides in bands: skirt, windows with pillars, the band over them
    for sx in (-1, 1):
        x = sx * hw

        def quad(za, zb, ya, yb, mat):
            f.poly([(x, ya, za), (x, ya, zb), (x, yb, zb), (x, yb, za)], mat, inside=ctr)
        quad(lo, hi, y0, 1.25, paint)
        quad(lo, hi, 2.45, H - 0.28, paint)
        z = lo
        pitch = 1.3
        while z < hi - 0.01:
            z1 = min(hi, z + 0.14)
            quad(z, z1, 1.25, 2.45, paint)
            z2 = min(hi, z1 + pitch - 0.14)
            if z2 > z1:
                quad(z1, z2, 1.25, 2.45, "pk_glass_dark")
            z = z2
    # the front: a big windscreen, the door on the right side, lights; the destination sign over the screen
    zl = zf + fz * 0.008
    f.poly([(-hw + 0.12, 1.15, zl), (hw - 0.12, 1.15, zl), (hw - 0.12, H - 0.55, zl), (-hw + 0.12, H - 0.55, zl)],
           "pk_glass_dark", inside=ctr)
    f.poly([(-0.8, H - 0.48, zl), (0.8, H - 0.48, zl), (0.8, H - 0.3, zl), (-0.8, H - 0.3, zl)], (sign_tex("SHUTTLE"), sign_uv("SHUTTLE")),
           inside=ctr)
    for sx in (-1, 1):
        f.poly([(sx * (hw - 0.1), 0.6, zl), (sx * (hw - 0.4), 0.6, zl), (sx * (hw - 0.4), 0.78, zl), (sx * (hw - 0.1), 0.78, zl)],
               "pk_lamp_lens", inside=ctr)
    xd = hw + 0.008
    f.poly([(xd, 0.42, zf - fz * 0.5), (xd, 0.42, zf - fz * 1.6), (xd, 2.45, zf - fz * 1.6), (xd, 2.45, zf - fz * 0.5)],
           "pk_glass_dark", inside=ctr)
    wheels(f, W, (zf - fz * 2.2, zr + fz * 2.8), 0.5, 0.3, inset=-0.01)
    return True


def truck(m, row):
    c, s = list(row["pos"]), row["size"]
    bottom = c[1] - s[1] / 2
    decks = [r["pos"][1] + r["size"][1] / 2 for r in m.rows_of("highway_deck")
             if abs(c[0] - r["pos"][0]) <= r["size"][0] / 2 and abs(c[2] - r["pos"][2]) <= r["size"][2] / 2
             and 0.05 < bottom - (r["pos"][1] + r["size"][1] / 2) < 1.5]
    if decks:
        c[1] -= bottom - max(decks)
    f, W, H, L = row_frame(m, row, turn_long=True, c=c)
    rng = seed(m, row)
    body = {"red": "pk_cont_red", "teal": "pk_cont_teal", "metal": "pk_cont_grey", "steel": "pk_cont_blue",
            "car_a": "pk_cont_red", "car_b": "pk_cont_blue", "yellow": "pk_cont_grey"}.get(row["colour"], "pk_cont_grey")
    cabp = rng.choice(("pk_car_white", "pk_car_red", "pk_car_blue", "pk_car_yellow"))
    fz = rng.choice((-1.0, 1.0))
    hw = W / 2 - 0.02
    zf, zr = fz * (L / 2 - 0.02), -fz * (L / 2 - 0.02)
    cab_l = min(2.2, L * 0.3)
    zc = zf - fz * cab_l                       # the back of the cab
    ch = min(H - 0.05, 2.9)
    # the cab: a sloped screen
    prof = [(zc, 0.55), (zf, 0.55), (zf, 1.45), (zf - fz * 0.25, ch - 0.1), (zc, ch)]
    strips = {2: "pk_glass_dark"}
    f.extrude_x(prof, -hw + 0.05, hw - 0.05, cabp, lambda k: strips.get(k, cabp), 1.2)
    for sx in (-1, 1):
        x = sx * (hw - 0.05 + 0.008)
        f.poly([(x, 1.5, zc + fz * 0.25), (x, 1.5, zf - fz * 0.45), (x, ch - 0.35, zf - fz * 0.5), (x, ch - 0.35, zc + fz * 0.25)],
               "pk_glass_dark", inside=(0.0, 1.2, zc))
    zl = zf + fz * 0.008
    f.poly([(-0.5, 0.7, zl), (0.5, 0.7, zl), (0.5, 1.2, zl), (-0.5, 1.2, zl)], "pk_grille", inside=(0.0, 1.0, zc))
    for sx in (-1, 1):
        f.poly([(sx * (hw - 0.15), 0.75, zl), (sx * (hw - 0.5), 0.75, zl), (sx * (hw - 0.5), 0.95, zl), (sx * (hw - 0.15), 0.95, zl)],
               "pk_lamp_lens", inside=(0.0, 1.0, zc))
    # the chassis and the box body (a gap behind the cab)
    zb0 = zc - fz * 0.15
    zmid = (zb0 + zr) / 2
    f.box(0.0, 0.62, (zf + zr) / 2, W - 0.5, 0.25, L - 0.2, "pk_iron")
    f.box(0.0, 0.85 + (H - 0.85) / 2, zmid, W - 0.02, H - 0.85, abs(zr - zb0), body)
    f.box(0.0, 0.79, zmid, W - 0.08, 0.12, abs(zr - zb0), "pk_iron")
    ax = [zf - fz * 1.1, zr + fz * 1.2]
    if L > 7:
        ax.append(zr + fz * 2.3)
    wheels(f, W, ax, 0.5, 0.3, inset=0.01)
    return True


def container(m, row):
    f, W, H, L = row_frame(m, row, turn_long=True)
    body = {"red": "pk_cont_red", "teal": "pk_cont_teal", "metal": "pk_cont_grey", "steel": "pk_cont_blue",
            "car_a": "pk_cont_red", "car_b": "pk_cont_blue", "yellow": "pk_cont_grey"}.get(row["colour"], "pk_cont_grey")
    p = 0.14
    f.box(0.0, H / 2, 0.0, W - 0.06, H - 0.04, L - 0.06, body)
    for sx in (-1, 1):                         # corner posts
        for sz in (-1, 1):
            f.box(sx * (W / 2 - p / 2), H / 2, sz * (L / 2 - p / 2), p, H, p, "pk_steel_grey")
    for y in (0.08, H - 0.08):                 # top and bottom rails
        for sx in (-1, 1):
            f.box(sx * (W / 2 - 0.05), y, 0.0, 0.1, 0.16, L - 2 * p, "pk_steel_grey")
        for sz in (-1, 1):
            f.box(0.0, y, sz * (L / 2 - 0.05), W - 2 * p, 0.16, 0.1, "pk_steel_grey")
    z = L / 2 - 0.02                            # the doors' locking bars
    for x in (-0.75, -0.35, 0.35, 0.75):
        f.box(x * W / 2.44, H / 2, z, 0.04, H - 0.35, 0.03, "pk_iron")
    f.box(0.0, H / 2, z - 0.005, 0.03, H - 0.3, 0.03, "pk_rubber")
    return True


# ------------------------------------------------------------------------------------------------ signs
SIGN_ROWS = ("SHUTTLE", "STAFF ONLY", "BOAT HIRE", "CONTROL ROOM", "WORKSHOP", "WAREHOUSE", "OFFICES", "SPLASH ZONE",
             "CHANGING ROOMS", "FIRST AID", "PRIZE SHOP", "NO DIVING", "SLIDES", "BOATHOUSE", "PICNIC AREA", "DEPOT")
SIGN_BG = ("3a4a46", "5a3a32", "3c4652", "4a4436", "4d5a3c", "5a3a32", "3c4652", "3f5c66")


def sign_sheet(first):
    def paint(rng):
        """Painted sign boards, one 8 px row each (64 px = 4 m wide): pale letters on faded paint, a darker rim."""
        c = Canvas(64, 64, C("2f3a3a"))
        for i, t in enumerate(SIGN_ROWS[first:first + 8]):
            y0 = 64 - 8 * (i + 1)
            bg = SIGN_BG[(first + i) % len(SIGN_BG)]
            c.rect(0, y0, 64, y0 + 8, C(bg))
            c.noise(0, y0, 64, y0 + 8, [shade(bg, 0.9), shade(bg, 1.08)], 0.2, rng)
            c.ctext(0, 64, y0 + 1, t, C("c2bba2"))
        return c
    return paint


K.KIT.setdefault("pk_sign_e", sign_sheet(0))
K.KIT.setdefault("pk_sign_e2", sign_sheet(8))


def sign_tex(text):
    return "pk_sign_e" if SIGN_ROWS.index(text) < 8 else "pk_sign_e2"


def sign_uv(text):
    """uv_fit of one sign row, trimmed to its letters plus a 2 px margin."""
    i = SIGN_ROWS.index(text) % 8
    w = Canvas.text_width(text) + 4
    u0 = (64 - w) // 2
    v0 = 1.0 - 8 * (i + 1) / 64.0
    return mb.uv_fit((u0 / 64.0, v0 + 0.5 / 64, (u0 + w) / 64.0, v0 + 7.5 / 64))


def sign_width(text, height):
    return height * (Canvas.text_width(text) + 4) / 7.0


def sign_board(m, c, yaw, text, height, depth=0.04):
    """A sign board (its centre c, model coords) facing local +z of yaw: the letters on the front, wood round it."""
    w = sign_width(text, height)
    f = Frame(m, (c[0], c[1] - height / 2, c[2]), yaw)
    face = (sign_tex(text), sign_uv(text))
    fwd = rot((0.0, 0.0, 1.0), yaw, 0.0)
    f.box(0.0, height / 2, 0.0, w, height, depth,
          lambda n: face if dot(n, fwd) > 0.9 else "pk_wood_dark", bottom=True)
    return w


def sign_over_door(m, o, text, height=0.32, lift=0.14):
    """A sign over an opening (from the model's openings), on the wall's outside face."""
    mid = (o["a0"] + o["a1"]) / 2
    for sg in (-1, 1):
        probe = (mid, 1.2, o["at"] + sg * (o["t"] / 2 + 0.5)) if o["axis"] == "x" else (o["at"] + sg * (o["t"] / 2 + 0.5), 1.2, mid)
        if not m.in_room(probe):
            break
    d = o["t"] / 2 + 0.02
    y = o["y1"] + 0.1 + lift + height / 2
    if o["axis"] == "x":
        c = (mid, y, o["at"] + sg * d)
        yaw = 0.0 if sg > 0 else 180.0
    else:
        c = (o["at"] + sg * d, y, mid)
        yaw = 90.0 if sg > 0 else -90.0
    return sign_board(m, c, yaw, text, height)


def marking(m, row):
    """Parking bay lines, worn: painted on the ground 1.2 cm up, in pieces where the paint has gone."""
    c, s = row["pos"], row["size"]
    if not (0.0 <= c[1] - s[1] / 2 < 0.05) or row["colour"] == "pool":
        return False
    rng = seed(m, row)
    f, W, H, L = row_frame(m, row, turn_long=True)
    z = -L / 2
    while z < L / 2 - 0.05:
        seg = rng.uniform(0.6, 2.2)
        z1 = min(L / 2, z + seg)
        f.poly([(-W / 2, 0.012, z), (W / 2, 0.012, z), (W / 2, 0.012, z1), (-W / 2, 0.012, z1)], "pk_line_worn",
               inside=(0.0, -1.0, (z + z1) / 2))
        z = z1 + (rng.uniform(0.15, 0.7) if rng.random() < 0.45 else 0.0)
    return True


def line_worn(rng):
    base = "9a978c"
    c = Canvas(64, 64, C(base))
    c.noise(0, 0, 64, 64, [C("85827a"), C("6f6e6a"), C("a29f94")], 0.35, rng)
    c.blotch([C("5b5c5c"), C("666664")], 14, rng, size=(1, 3))
    return c


K.KIT.setdefault("pk_line_worn", line_worn)


def stairs(m, row):
    """A stairwell's ramp drawn as a flight of stairs (park sweep, 2026-12-22, as Riptide's `stair_flight`, 0.40.55, owner:
    "make stairs where it makes sense"). People still walk the smooth ramp: each tread sits where the ramp passes
    through its middle, so feet are never more than half a step off. Gentle ramps (under 1 in 3) stay ramps."""
    c, s, yaw, pitch = row["pos"], row["size"], row["yaw"], row["pitch"]
    ends = [v_add(c, rot((0.0, s[1] / 2, e * s[2] / 2), yaw, pitch)) for e in (-1, 1)]
    lo, hi = sorted(ends, key=lambda p: p[1])                     # the walked line, foot to top
    run, rise = math.hypot(hi[0] - lo[0], hi[2] - lo[2]), hi[1] - lo[1]
    if rise / run < 0.33:
        return False
    wood = row["colour"] == "wood"
    steel = row["colour"] == "steel"                              # (The Works' open stairs)
    tread, riser, nosing = ("pk_planks", "pk_wood_dark", "pk_wood_dark") if wood else \
        ("pk_deck_steel", "pk_steel_grey", "pk_line_yellow") if steel else ("pk_conc_floor", "pk_conc_dark", "pk_line_yellow")
    fx, fz = (hi[0] - lo[0]) / run, (hi[2] - lo[2]) / run         # the way up
    rx, rz = -fz, fx                                              # across
    n = max(2, round(rise / 0.19))
    deep, step, w, nose = run / n, rise / n, s[0] / 2, 0.05

    def quad(a, b, n_, mt):                                       # a, b: (along, y) of its near and far (or low and high) edge
        pts = [(lo[0] + fx * al + rx * side, y, lo[2] + fz * al + rz * side)
               for al, y, side in ((*a, -w), (*a, w), (*b, w), (*b, -w))]
        m.b.poly(pts, n_, mt, m.uv())
    for k in range(n):
        y, a0 = lo[1] + step * (k + 0.5), deep * k
        quad((a0, lo[1] if k == 0 else y - step), (a0, y - 0.03), (-fx, 0.0, -fz), riser)
        quad((a0, y - 0.03), (a0, y), (-fx, 0.0, -fz), nosing)
        quad((a0, y), (a0 + nose, y), (0.0, 1.0, 0.0), nosing)
        quad((a0 + nose, y), (a0 + deep, y), (0.0, 1.0, 0.0), tread)
    # (the last step up is the landing's own edge)
    under = "pk_wood_dark" if wood else "pk_steel_grey" if steel else "pk_concrete"
    m.box(c, s, lambda nn, mid, q: under if nn[1] < -0.5 else None, yaw=yaw, pitch=pitch)
    side_n = [(-rx, 0.0, -rz), (rx, 0.0, rz)]
    for side, nn in zip((-1, 1), side_n if wood or steel else ()):         # (the stairwells' flights have walls both sides) the open sides, from the steps down to the slope under them
        t = s[1] / math.cos(math.radians(pitch))
        for k in range(n):
            y, a0, a1 = lo[1] + step * (k + 0.5), deep * k, deep * (k + 1)
            base = [lo[1] + rise * a / run - t for a in (a0, a1)]
            pts = [(lo[0] + fx * al + rx * w * side, yy, lo[2] + fz * al + rz * w * side)
                   for al, yy in ((a0, base[0]), (a1, base[1]), (a1, y), (a0, y))]
            m.b.poly(pts, nn, under, m.uv())
    return True


def stair_rail(m, row):
    """The rail at a stairwell's top: a solid steel panel (the gray box is solid) with a handrail on it."""
    f, W, H, L = row_frame(m, row, turn_long=True)
    f.box(0.0, (H - 0.06) / 2, 0.0, W - 0.08, H - 0.06, L, "pk_steel_grey")
    f.box(0.0, H - 0.03, 0.0, W, 0.06, L, "pk_line_yellow", bottom=True)
    return True


def coaster_wreck(m, row):
    """A coaster car that left the track: the tub, its nose, two rows of seats with the lap bars up, on its bogies."""
    f, W, H, L = row_frame(m, row, turn_long=True)
    paint = {"red": "pk_steel_red", "yellow": "pk_steel_yellow", "teal": "pk_steel_teal"}.get(row["colour"], "pk_steel_red")
    trim = "pk_steel_yellow" if paint != "pk_steel_yellow" else "pk_steel_red"
    hw, hl = W / 2, L / 2
    for sz in (-0.75, 0.75):                                      # the bogies
        f.box(0.0, 0.14, sz * hl, W - 0.3, 0.16, 0.5, "pk_iron")
        for sx in (-1, 1):
            f.cyl(sx * (hw - 0.12), 0.18, sz * hl, 0.18, 0.12, "pk_iron", axis="x", sides=8)
    f.box(0.0, 0.42, 0.0, W, 0.3, L, paint, bottom=True)
    f.box(0.0, 0.42, 0.0, W + 0.02, 0.06, L + 0.02, trim)
    for sx in (-1, 1):                                            # the tub's sides
        f.box(sx * (hw - 0.05), 0.8, 0.0, 0.1, 0.46, L, paint)
    f.box(0.0, 0.88, hl - 0.2, W - 0.2, 0.62, 0.4, paint)          # the nose
    f.box(0.0, 0.92, hl + 0.005, W * 0.5, 0.2, 0.02, trim)
    for z in (-hl + 0.3, 0.1):                                    # the seats
        f.box(0.0, 0.7, z + 0.42, W - 0.2, 0.26, 0.6, "pk_rubber")
        f.box(0.0, 0.57 + (H - 0.57) / 2, z, W - 0.2, H - 0.57, 0.24, "pk_rubber")
        for x in (-0.36, 0.36):
            f.box(x, H - 0.06, z + 0.3, 0.05, 0.05, 0.62, trim, bottom=True)
    return True


def bus_side(m, row):
    """The tour bus's shell: teal paint with a white band, dull steel inside the frame."""
    h, low = row["size"][1], row["pos"][1] - row["size"][1] / 2 < 0.1
    post = min(row["size"][0], row["size"][2]) < 0.13 and max(row["size"][0], row["size"][2]) < 0.13

    def style(n, mid, q):
        if abs(n[1]) > 0.7:
            return "pk_steel_grey"
        if post:
            return "pk_iron"
        if low:
            return [(0.0, 1e3, 0.0, 0.3, "pk_rubber"), (0.0, 1e3, 0.3, 0.8, "pk_car_teal"), (0.0, 1e3, 0.8, h, "pk_car_white")]
        return "pk_car_teal"
    m.box(row["pos"], row["size"], style)
    return True


def bus_roof(m, row):
    m.box(row["pos"], row["size"], lambda n, mid, q: "pk_car_white" if n[1] > -0.7 else "pk_steel_grey")
    f, W, H, L = row_frame(m, row, turn_long=True)                # and its wheels, flat on the ground
    for sx in (-1, 1):
        for z in (-L / 2 + 1.0, L / 2 - 0.55) if sx > 0 else (-L / 2 + 0.55, L / 2 - 1.0):
            f.cyl(sx * (W / 2 + 0.02), 0.4 - row["pos"][1] + H / 2, z, 0.42, 0.14, "pk_rubber", axis="x", sides=10)
            f.cyl(sx * (W / 2 + 0.06), 0.4 - row["pos"][1] + H / 2, z, 0.2, 0.1, "pk_steel_grey", axis="x", sides=8)
    return True


def bus_seat(m, row):
    f, W, H, L = row_frame(m, row)
    f.box(0.0, 0.18, 0.0, W - 0.1, 0.36, L - 0.2, "pk_iron")
    f.box(0.0, 0.45, 0.0, W, 0.18, L, "pk_rubber")
    f.box(-W / 2 + 0.07, 0.5 + (H - 0.5) / 2, 0.0, 0.14, H - 0.5, L, "pk_steel_red")
    return True


def queue_panel(m, row):
    """A queue shelter's back: a low boarded wall, or a tall poster panel in a steel frame."""
    h = row["size"][1]
    if h < 2.0:
        m.box(row["pos"], row["size"], lambda n, mid, q: "pk_steel_grey" if n[1] > 0.7 else "pk_siding_teal")
        return True
    m.box(row["pos"], row["size"], lambda n, mid, q: "pk_steel_grey" if abs(n[1]) > 0.7 else
          [(0.0, 1e3, 0.0, 0.5, "pk_steel_grey"), (0.0, 1e3, 0.5, h - 0.4, "pk_siding_yellow"), (0.0, 1e3, h - 0.4, h, "pk_steel_red")])
    return True


STYLES = {
    "coaster_wreck": coaster_wreck, "bus_side": bus_side, "bus_roof": bus_roof, "bus_seat": bus_seat, "queue_panel": queue_panel,
    "ramp": stairs, "stair_rail": stair_rail, "rock": rock, "crate": crate, "planter": planter, "bush": bush, "hedge": hedge, "bench": bench, "table": table,
    "post": post, "fence": fence, "car_body": car, "car_cabin": car_cabin, "van": van, "bus": bus, "truck": truck,
    "container": container, "marking": marking,
}


class PFrame(Frame):
    """A turned and pitched box's own frame, about its centre (x across, y up, z along)."""

    def __init__(self, m, row, c=None):
        Frame.__init__(self, m, c or row["pos"], row["yaw"])
        self.pitch = row["pitch"]

    def p(self, x, y, z):
        o = rot((x, y, z), self.yaw, self.pitch)
        return (self.c[0] + o[0], self.c[1] + o[1], self.c[2] + o[2])


def sweep(f, sec, z0, z1, mat, closed=True, caps=None, ctr=(0.0, 0.0)):
    """A cross-section [(x, y)] swept along local z from z0 to z1 (outward faces), optional end caps."""
    n = len(sec)
    rng_ = range(n) if closed else range(n - 1)
    for k in rng_:
        (xa, ya), (xb, yb) = sec[k], sec[(k + 1) % n]
        f.poly([(xa, ya, z0), (xb, yb, z0), (xb, yb, z1), (xa, ya, z1)], mat, inside=(ctr[0], ctr[1], (z0 + z1) / 2))
    if caps:
        for z, sg in ((z0, -1), (z1, 1)):
            f.poly([(x, y, z) for x, y in sec], caps, inside=(ctr[0], ctr[1], z - sg))


def keep_apart(m, row):
    """make_park's draw_row nudge for curved channels (neighbouring segments overlap in one plane): the same
    centre and size it would draw, so the zone hooks keep the no-flicker fix."""
    kind, c, s = row["kind"], row["pos"], row["size"]
    salt = ((1 if kind == "flume_water" else 2) if m.name == "park_lake" else 0)
    k = ([r for r in m.data["boxes"] if r.get("kind") == kind].index(row) + salt) % 3
    if k and kind == "flume_water":
        return (c[0], c[1] - 0.007 * k, c[2]), s
    if k:
        return (c[0], c[1] - 0.006 * k, c[2]), (s[0] - 0.016 * k, s[1] - 0.012 * k, s[2] - 0.016 * k)
    return c, s


def water_tex(name, base, algae):
    def paint(rng):
        """Standing water left in an abandoned ride: dark green-teal, algae drifts, leaves, a pale ripple."""
        c = Canvas(64, 64, C(base))
        c.noise(0, 0, 64, 64, [shade(base, 0.9), shade(base, 1.1)], 0.3, rng)
        c.blotch([C(algae), shade(algae, 0.85)], 16, rng, size=(2, 7))
        for _ in range(10):
            x, y = rng.randrange(64), rng.randrange(64)
            for k in range(rng.randint(3, 8)):
                c.put((x + k) % 64, y, shade(base, 1.3))
        for _ in range(14):
            c.put(rng.randrange(64), rng.randrange(64), C("6a5236"))
        return c
    K.KIT.setdefault(name, paint)


water_tex("pk_water_pool", "2f5a5a", "4d6a3c")
water_tex("pk_water_flume", "2f5560", "445f42")


# ------------------------------------------------------------------------------------------------ the highway
def highway_marks(m):
    """Lane lines on the highway deck (1.2 cm up): worn white dashes down the middle, yellow edge lines, and the
    girders under the deck between the pier caps (above reach)."""
    for r in m.rows_of("highway_deck"):
        c, s = r["pos"], r["size"]
        top = c[1] + s[1] / 2 + 0.012
        x0, x1 = c[0] - s[0] / 2, c[0] + s[0] / 2
        z0, z1 = c[2] - s[2] / 2, c[2] + s[2] / 2
        f = Frame(m, (0.0, 0.0, 0.0), 0.0)

        def strip(xa, xb, za, zb, mat):
            f.poly([(xa, top, za), (xb, top, za), (xb, top, zb), (xa, top, zb)], mat, inside=(xa, top - 1, za))
        for zz in (z0 + 0.9, z1 - 1.05):
            strip(x0, x1, zz, zz + 0.15, "pk_line_yellow")
        x = x0 + 2.0
        while x < x1 - 4.0:
            strip(x, x + 3.0, c[2] - 0.075, c[2] + 0.075, "pk_line_worn")
            x += 9.0
        bottom = c[1] - s[1] / 2
        for zz in (z0 + 3.0, c[2], z1 - 3.0):         # the girders (their tops against the deck: not drawn)
            mb_box = Frame(m, ((x0 + x1) / 2, bottom - 0.6, zz), 0.0)
            mb_box.box(0.0, 0.3, 0.0, 0.5, 0.6, x1 - x0 - 0.1, "pk_concrete", yaw=90.0, bottom=True, top=False)


def pier(m, row):
    """A highway pier: a column with its corners chamfered, board-marked concrete."""
    if row["colour"] != "concrete" or row["size"][1] < 3.0 or row["size"][0] > 3.0 or row["size"][2] > 3.0:
        return False
    f, W, H, L = row_frame(m, row)
    base = chamfer_ring(W / 2, L / 2, min(W, L) * 0.18, 9.0)
    top = H
    c, s = row["pos"], row["size"]
    for r in m.rows_of("pier_cap"):           # (stop under the cap it holds up: no faces inside its sides)
        rc, rs = r["pos"], r["size"]
        if abs(rc[0] - c[0]) < (rs[0] + s[0]) / 2 and abs(rc[2] - c[2]) < (rs[2] + s[2]) / 2 and \
                c[1] - s[1] / 2 < rc[1] - rs[1] / 2 < c[1] + s[1] / 2:
            top = min(top, rc[1] - rs[1] / 2 - (c[1] - s[1] / 2))
    rings = [(0.0, 1.0, (0, 0)), (top, 1.0, (0, 0))]
    loft(f, base, rings, None, "pk_concrete", "pk_coping", random.Random(0), jit=0.0)
    return True


STYLES["pier"] = pier
