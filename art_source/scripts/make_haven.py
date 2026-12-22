"""The expedition's ending (0.40.75, owner 2026-12-22: "that whole cutscene is properly made", "show a little bit of
that safe haven... a bunch of NPCs there... a market"): the two sets scripts/expedition_cutscene.gd films.

  haven_shore.glb   the shore below the hideout: the garage's mouth in the cliff, its apron, the ramp into the sea.
  haven_town.glb    the safe haven: a walled harbour town. The slipway and the quay with its boats, the gate in the
                    wall, the market street behind it (ten stalls, homes over them, strings of lights), the square
                    with its tables and tree, houses stepping up the hill and the lighthouse on top.

Both are drawn with the park's kit textures (park_kit.py's sheet, read as it is: nothing here repaints or adds to it).
Lamps, bulbs and lit windows are a separate "Glow" part: the cutscene gives it a glowing material. Looks only: no
collision. They live in assets/models/props/, not buildings/: on the web those only arrive for raids (split_pck.LATE).

Metres, y up; the truck drives toward +z in both. Sea level is y 0. Where people stand is in haven_people.gd, which
follows the numbers in the "layout" block below.

    python3 art_source/scripts/make_haven.py [shore|town]
"""
import json
import math
import os
import random
import sys

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import make_building as mb          # noqa: E402
import make_park as P               # noqa: E402
import park_shops as S              # noqa: E402
from make_building import Builder   # noqa: E402
from make_riptide import drop_buried   # noqa: E402

OUT_DIR = os.path.join(mb.ROOT, "assets", "models", "props", "haven")

# ---------------------------------------------------------------- layout (haven_people.gd and the cutscene follow it)
QUAY_Y = 1.2                       # the quay's and the market's ground
SLIP_HW = 4.2                      # the slipway's half width; it climbs from z -7 (y -1.6) to z 9 (the quay)
GATE_Z = 22.0
STALL_X = 5.6                      # a stall's middle, either side of the street
STALL_Z = (28.0, 33.4, 38.8, 44.2, 49.6)
HOME_X = 9.2                       # the homes' fronts
SQUARE_Z = (54.0, 74.0)
SHORE_Y = 2.4                      # the garage's apron at the shore (its mouth at z -20)


class Set:
    """One model being built: its boxes (kept for the light bake) and its glowing part."""

    def __init__(self, name):
        self.name = name
        self.m = P.ParkModel(name, {"origin": [0.0, 0.0, 0.0], "boxes": []})
        self.b = self.m.b
        self.glow = Builder()
        self.rows = []
        self.rng = random.Random(name)

    def box(self, c, s, mat, top=None, yaw=0.0, pitch=0.0, front=None, under=True):
        """A box: `mat` on its sides, `top` on top, `front` = {(nx, nz): mat} for single sides."""
        def st(n, mid, q):
            if n[1] > 0.7:
                return top or mat
            if n[1] < -0.7 and not under:
                return None
            for d, fm in (front or {}).items():
                if n[0] * d[0] + n[2] * d[1] > 0.9:
                    return fm
            return mat
        self.m.box(c, s, st, yaw=yaw, pitch=pitch, cull=False, ground=False)
        if not yaw % 90 and not pitch and min(s) > 0.25:
            self.rows.append({"pos": list(c), "size": list(s), "yaw": yaw, "pitch": 0.0, "colour": "wall"})

    def span(self, x0, x1, y0, y1, z0, z1, mat, **kw):
        self.box(((x0 + x1) / 2, (y0 + y1) / 2, (z0 + z1) / 2), (x1 - x0, y1 - y0, z1 - z0), mat, **kw)

    def slope(self, x0, x1, a, b, thick, mat, top):
        """A ramp from a (z, y) to b (z, y) on its top face, `thick` deep."""
        (za, ya), (zb, yb) = a, b
        run = [(za, ya), (zb, yb), (zb, yb - thick), (za, ya - thick)]
        for x, n in ((x0, -1.0), (x1, 1.0)):
            self.b.poly([(x, y, z) for z, y in run], (n, 0.0, 0.0), mat, self.m.uv())
        d = math.hypot(zb - za, yb - ya)
        self.b.poly([(x0, ya, za), (x1, ya, za), (x1, yb, zb), (x0, yb, zb)], (0.0, (zb - za) / d, -(yb - ya) / d),
                    top, self.m.uv())
        self.b.poly([(x0, ya, za), (x1, ya, za), (x1, ya - thick, za), (x0, ya - thick, za)], (0, 0, -1), mat, self.m.uv())

    def lamp(self, c, s):
        """A glowing box."""
        self.glow.box(tuple(c), tuple(s), style=lambda n, mid, q: ("pk_lamp_lens", self.m.uv()))

    def cyl(self, x, y, z, r, h, mat, r1=None, sides=8, cap=None):
        S.frustum(self.m, (x, y, z), r, r if r1 is None else r1, h, mat, sides=sides, cap_mat=cap)

    def rod(self, a, b, w, mat):
        S.rod(self.m, a, b, w, mat)

    def tri(self, pts, n, mat):
        self.b.poly(pts, n, mat, self.m.uv())
        S.back_poly(self.m, pts, n, mat)

    def save(self):
        drop_buried(self.b, {})
        self.m.data["boxes"] = self.rows
        P.bake(self.m)
        self.glow.colors = [[(1.0, 1.0, 1.0)] * len(f) for f in self.glow.faces]
        cells = {}
        for i, name in enumerate(json.load(open(P.K.ATLAS_ORDER))):   # (the park's sheet as it is)
            cx, cy = mb.atlas_cell(i)
            cells[name] = (cx / 8, cy / 8)
        missing = sorted({n for n in self.b.mat_names if n not in cells})
        assert not missing, "not on the park's sheet: %s" % missing
        os.makedirs(OUT_DIR, exist_ok=True)
        out = os.path.join(OUT_DIR, "haven_%s.glb" % self.name)
        parts = [{"name": "Glow", "builder": self.glow}] if self.glow.faces else []
        mb.write_glb(out, self.b, {}, {}, atlas=cells, atlas_name="park_atlas", parts=parts)
        mb.set_import_script(out)
        print("haven_%s: %d triangles" % (self.name, sum(len(f) - 2 for f in self.b.faces + self.glow.faces)))


# ------------------------------------------------------------------------------------------------ shared pieces
def rocks(s, x0, x1, z0, z1, y, height, step=1.6, mat="pk_rock"):
    """Broken rock over an area: columns of uneven height, `height(x, z)` metres over y."""
    rng = s.rng
    x = x0
    while x < x1 - 0.1:
        w = min(step * rng.uniform(0.8, 1.5), x1 - x)
        z = z0
        while z < z1 - 0.1:
            d = min(step * rng.uniform(0.8, 1.5), z1 - z)
            h = height(x + w / 2, z + d / 2) * rng.uniform(0.8, 1.12)
            if h > 0.1:
                s.box((x + w / 2 + rng.uniform(-0.1, 0.1), y + h / 2, z + d / 2 + rng.uniform(-0.1, 0.1)),
                      (w + 0.3, h, d + 0.3), mat, top="pk_rock_moss" if rng.random() < 0.6 and h > 1.5 else mat, under=False)
            z += d
        x += w


def crate(s, x, y, z, k=0.8, yaw=0.0, mat="pk_crate"):
    s.box((x, y + k / 2, z), (k, k, k), mat, yaw=yaw, under=False)


def barrel(s, x, y, z, mat="pk_steel_blue"):
    s.cyl(x, y, z, 0.3, 0.9, mat, sides=10, cap="pk_iron")
    for h in (0.28, 0.6):
        s.cyl(x, y + h, z, 0.32, 0.04, "pk_iron", sides=10)


def lamp_post(s, x, y, z, h=3.6, arm=(0.0, 0.0)):
    s.cyl(x, y, z, 0.14, 0.3, "pk_iron")
    s.cyl(x, y + 0.3, z, 0.06, h - 0.3, "pk_iron", sides=6)
    if arm != (0.0, 0.0):
        s.rod((x, y + h - 0.05, z), (x + arm[0], y + h - 0.05, z + arm[1]), 0.07, "pk_iron")
    lx, lz = x + arm[0], z + arm[1]
    s.box((lx, y + h + 0.03, lz), (0.36, 0.08, 0.36), "pk_iron")
    s.lamp((lx, y + h - 0.16, lz), (0.24, 0.28, 0.24))


def tree(s, x, y, z, h=4.0, r=1.5):
    rng = s.rng
    s.cyl(x, y, z, 0.24, h * 0.62, "pk_wood_dark", r1=0.14)
    for k in range(9):
        a, d = rng.uniform(0, 6.28), r * rng.uniform(0.15, 0.75)
        k_s = r * rng.uniform(0.6, 1.0)
        s.box((x + d * math.cos(a), y + h * rng.uniform(0.58, 1.0), z + d * math.sin(a)), (k_s, k_s * 0.8, k_s),
              rng.choice(("pk_bush", "pk_hedge")), yaw=rng.uniform(0, 80))


def planter(s, x, y, z, w=1.4, d=0.5, flowers=True):
    rng = s.rng
    s.box((x, y + 0.22, z), (w, 0.44, d), "pk_planks_dark", top="pk_soil", under=False)
    n = int(max(w, d) / 0.28)
    for k in range(n):
        t = (k + 0.5) / n - 0.5
        px, pz = (x + t * w * 0.9, z) if w >= d else (x, z + t * d * 0.9)
        s.box((px, y + 0.55, pz), (0.26, 0.24, 0.26), "pk_bush", yaw=rng.uniform(0, 80))
        if flowers and rng.random() < 0.8:
            s.box((px, y + 0.71, pz), (0.13, 0.12, 0.13), rng.choice(("pk_plush_pink", "pk_plush_yellow", "pk_cloth_cream")),
                  yaw=rng.uniform(0, 80))


def boat(s, x, z, yaw, paint, L=6.4, cabin=True):
    """A fishing boat at its mooring: a hull of three lofted rings, a deck, a wheelhouse, a mast."""
    c, sn = math.cos(math.radians(yaw)), math.sin(math.radians(yaw))

    def W(px, py, pz):
        return (x + px * c + pz * sn, py, z - px * sn + pz * c)
    ring = [(-0.85, -L / 2), (0.85, -L / 2), (1.15, -L * 0.1), (1.0, L * 0.25), (0.0, L / 2 + 0.4), (-1.0, L * 0.25), (-1.15, -L * 0.1)]
    levels = [(-0.4, 0.7), (0.25, 0.92), (0.95, 1.0)]
    for (y0, k0), (y1, k1), mat in zip(levels, levels[1:], ("pk_steel_red", paint)):
        for i in range(len(ring)):
            a, b = ring[i], ring[(i + 1) % len(ring)]
            pts = [W(a[0] * k0, y0, a[1] * k0), W(b[0] * k0, y0, b[1] * k0), W(b[0] * k1, y1, b[1] * k1), W(a[0] * k1, y1, a[1] * k1)]
            mx, mz = (a[0] + b[0]) / 2, (a[1] + b[1]) / 2
            n = P.norm((mx * c + mz * sn + 1e-6, -0.15, -mx * sn + mz * c))
            s.b.poly(pts, n, mat, s.m.uv())
    s.b.poly([W(a[0], 0.72, a[1]) for a in ring], (0.0, 1.0, 0.0), "pk_planks", s.m.uv())
    for i in range(len(ring)):                         # the gunwale, both sides of it
        a, b = ring[i], ring[(i + 1) % len(ring)]
        s.rod(W(a[0] * 0.99, 0.95, a[1] * 0.99), W(b[0] * 0.99, 0.95, b[1] * 0.99), 0.12, "pk_wood_dark")
    if cabin:
        s.box(W(0, 1.45, -L * 0.16), (1.3, 1.5, 1.6), "pk_siding_white", top="pk_roof_red", yaw=yaw)
        s.box(W(0, 2.24, -L * 0.16), (1.55, 0.1, 1.9), "pk_fascia_red", yaw=yaw)
        s.box(W(0, 1.75, -L * 0.16 + 0.8), (1.0, 0.45, 0.06), "pk_glass_dark", yaw=yaw)
        for sx in (-1, 1):
            s.box(W(sx * 0.65, 1.75, -L * 0.16), (0.06, 0.45, 0.9), "pk_glass_dark", yaw=yaw)
    p = W(0, 0.72, L * 0.18)
    s.cyl(p[0], 0.72, p[2], 0.07, 3.0, "pk_wood_dark", r1=0.04, sides=6)
    s.rod(W(0, 3.6, L * 0.18), W(0, 1.0, L / 2 + 0.2), 0.025, "pk_iron")
    s.rod(W(0, 3.6, L * 0.18), W(0, 2.3, -L * 0.16), 0.025, "pk_iron")
    s.box(W(0.3, 0.95, L * 0.02), (0.5, 0.45, 0.6), "pk_crate", yaw=yaw + 8)


def bulbs(s, a, b, sag=0.7, n=11, bunting=False):
    """A string of lights (or little flags) hung from a to b."""
    pts = []
    for k in range(n + 1):
        t = k / n
        pts.append((a[0] + (b[0] - a[0]) * t, a[1] + (b[1] - a[1]) * t - sag * 4 * t * (1 - t), a[2] + (b[2] - a[2]) * t))
    for p, q in zip(pts, pts[1:]):
        s.rod(p, q, 0.025, "pk_iron")
    cloth = ("pk_cloth_red", "pk_cloth_cream", "pk_cloth_teal", "pk_cloth_yellow")
    for k, p in enumerate(pts[1:-1]):
        if bunting:
            d = P.norm((b[0] - a[0], 0.0, b[2] - a[2]))
            s.tri([(p[0] - d[0] * 0.17, p[1], p[2] - d[2] * 0.17), (p[0] + d[0] * 0.17, p[1], p[2] + d[2] * 0.17),
                   (p[0], p[1] - 0.4, p[2])], (d[2], 0.0, -d[0]), cloth[k % 4])
        else:
            s.rod(p, (p[0], p[1] - 0.09, p[2]), 0.03, "pk_iron")
            s.lamp((p[0], p[1] - 0.16, p[2]), (0.13, 0.15, 0.13))


# ------------------------------------------------------------------------------------------------ the shore
def shore():
    s = Set("shore")
    rng = s.rng
    Y = SHORE_Y
    # the apron out of the garage, the ramp into the water
    s.span(-7.0, 7.0, -2.0, Y, -20.0, -4.0, "pk_quay", top="pk_t_conc_aged")
    s.slope(-4.0, 4.0, (-4.0, Y), (9.5, -2.2), 1.6, "pk_quay", "pk_t_conc_aged")
    for sx in (-1, 1):
        for k in range(5):                               # kerbs down the ramp, painted
            z0 = -4.0 + k * 2.3
            y0, y1 = Y - (z0 + 4.0) * 4.6 / 13.5, Y - (z0 + 6.2) * 4.6 / 13.5
            s.box((sx * 3.85, (y0 + y1) / 2 + 0.1, z0 + 1.1), (0.3, 0.3, 2.2), ("pk_hazard", "pk_concrete")[k % 2],
                  pitch=math.degrees(math.atan2(4.6, 13.5)))
        for z in (-18.0, -13.0, -8.0):                   # bollards and a chain along the apron
            s.cyl(sx * 6.6, Y, z, 0.16, 0.9, "pk_iron")
            s.box((sx * 6.6, Y + 0.72, z), (0.36, 0.12, 0.36), "pk_steel_yellow")
        for z in (-18.0, -13.0):
            for a, b, c, d in ((0.0, 0.75, 2.5, 0.45), (2.5, 0.45, 5.0, 0.75)):
                s.rod((sx * 6.6, Y + b, z + a), (sx * 6.6, Y + d, z + c), 0.05, "pk_iron")
    # the garage's mouth: a concrete portal set in the cliff, the shutter rolled up in its housing, strip lights inside
    for sx in (-1, 1):
        s.span(min(sx * 2.9, sx * 4.3), max(sx * 2.9, sx * 4.3), Y - 0.5, Y + 5.4, -21.6, -19.6, "pk_conc_block")
        s.span(min(sx * 2.7, sx * 2.9), max(sx * 2.7, sx * 2.9), Y, Y + 4.3, -20.9, -20.5, "pk_steel_yellow")
        s.span(min(sx * 3.0, sx * 3.4), max(sx * 3.0, sx * 3.4), Y - 0.5, Y + 4.6, -36.0, -21.6, "pk_conc_dark")
        s.lamp((sx * 3.6, Y + 4.55, -19.45), (0.4, 0.22, 0.2))
        s.box((sx * 3.6, Y + 4.75, -19.4), (0.56, 0.1, 0.4), "pk_iron")
    s.span(-4.3, 4.3, Y + 4.3, Y + 5.8, -21.5, -19.7, "pk_conc_block", top="pk_coping")
    s.span(-4.6, 4.6, Y + 5.8, Y + 6.05, -21.7, -19.4, "pk_coping")
    s.span(-2.7, 2.7, Y + 3.7, Y + 4.3, -20.9, -20.4, "pk_shutter_grey")
    s.span(-2.7, 2.7, Y + 3.55, Y + 3.7, -20.8, -20.5, "pk_hazard")
    s.span(-3.4, 3.4, Y + 4.6, Y + 4.9, -36.0, -21.6, "pk_conc_dark")
    s.span(-3.4, 3.4, Y - 0.4, Y, -36.0, -20.0, "pk_conc_dark", top="pk_conc_floor")
    s.span(-3.4, 3.4, Y, Y + 4.6, -36.3, -36.0, "pk_iron")
    for z in (-24.0, -28.0, -32.0):
        s.lamp((0.0, Y + 4.55, z), (1.6, 0.08, 0.2))
    # the cliff: rock stepping up and back from the apron, either side and over the portal
    for sx in (-1, 1):
        x0, x1 = (4.2, 46.0) if sx > 0 else (-46.0, -4.2)
        rocks(s, x0, x1, -44.0, -20.4, -1.5, lambda x, z: 8.5 + (-20.4 - z) * 0.75 + 2.4 * math.sin(x * 0.35)
              + 1.5 * math.sin(x * 0.9 + z), step=2.6)
        x0, x1 = (7.0, 46.0) if sx > 0 else (-46.0, -7.0)
        rocks(s, x0, x1, -20.4, -2.0, -1.5, lambda x, z: max(0.0, 6.5 - (z + 20.4) * 0.36 + 1.6 * math.sin(x * 0.6 + z * 0.4)
              - 0.03 * abs(x)), step=2.0)
        rocks(s, x0 + (1.0 if sx > 0 else 0), x1 - (1.0 if sx < 0 else 0), -2.0, 8.0, -1.5,
              lambda x, z: rng.choice((0.0, 0.0, 1.2, 1.9, 2.4)) - z * 0.08, step=1.5)
    rocks(s, -5.2, 5.2, -44.0, -21.6, Y + 4.9, lambda x, z: 2.2 + (-21.6 - z) * 0.55 + 1.1 * math.sin(x * 1.3), step=2.2)
    for x, z in ((-12.0, -25.0), (15.0, -27.0), (-20.0, -30.0), (24.0, -26.0), (4.0, -30.0)):   # pines on the cliff
        h = 8.0 + (-20.4 - z) * 0.75
        s.cyl(x, h - 1.5, z, 0.3, 4.5, "pk_wood_dark", r1=0.18)
        for k in range(4):
            s.cyl(x, h + 0.9 + k * 1.15, z, 1.9 - 0.42 * k, 1.5, "pk_hedge", r1=0.3 if k < 3 else 0.0)
    # what's stacked by the apron: crates, drums, tyres, a lamp each side
    for x, z, k in ((5.6, -16.6, 1.0), (5.5, -15.4, 0.8), (-5.7, -9.4, 0.9)):
        crate(s, x, Y, z, k, yaw=rng.uniform(-10, 10), mat=rng.choice(("pk_crate", "pk_crate_b")))
    crate(s, 5.6, Y + 1.0, -16.5, 0.7, yaw=20.0, mat="pk_crate_b")
    for x, z in ((-5.9, -17.6), (-5.3, -17.0), (-5.9, -16.7)):
        barrel(s, x, Y, z, rng.choice(("pk_steel_blue", "pk_rust")))
    for k in range(3):
        s.cyl(5.9, Y + 0.24 * k, -6.2, 0.45, 0.22, "pk_rubber", sides=10)
    lamp_post(s, -6.3, Y, -5.0, arm=(0.7, 0.0))
    lamp_post(s, 6.3, Y, -11.0, arm=(-0.7, 0.0))
    # an old jetty beside the ramp, a rowing boat's worth of piles
    s.span(-10.6, -8.2, 0.55, 0.75, -3.0, 11.0, "pk_planks_dark", top="pk_planks")
    for z in (-1.0, 3.0, 7.0, 10.6):
        for x in (-10.5, -8.3):
            s.cyl(x, -2.0, z, 0.15, 3.3, "pk_wood_dark")
    s.save()


# ------------------------------------------------------------------------------------------------ the town
def stall(s, side, z, kind, cloth, k):
    """A market stall on the street's `side` (-1 / 1), open to the street: its counter at the front, shelves at the
    back, a striped canvas roof on four posts, a lantern. The keeper stands between the two."""
    rng, Y = s.rng, QUAY_Y
    X = lambda d: side * (STALL_X + d)                    # d: metres away from the street
    hw = 1.9
    for dz in (-hw, hw):
        for d, h in ((-1.15, 2.55), (1.15, 3.1)):
            s.box((X(d), Y + h / 2, z + dz), (0.1, h, 0.1), "pk_wood_dark")
    # the roof: canvas falling to the street, a scalloped edge
    ends = [(X(1.35), Y + 3.12), (X(-1.45), Y + 2.52)]
    n = P.norm((-side * 0.21, 1.0, 0.0))
    s.tri([(ends[0][0], ends[0][1], z - hw - 0.15), (ends[0][0], ends[0][1], z + hw + 0.15),
           (ends[1][0], ends[1][1], z + hw + 0.15), (ends[1][0], ends[1][1], z - hw - 0.15)], n, cloth)
    S.valance(s.m, (ends[1][0], ends[1][1], z - hw - 0.15), (ends[1][0], ends[1][1], z + hw + 0.15), 0.3, (-side, 0.0, 0.0), cloth)
    # counter and back shelves
    s.box((X(-0.85), Y + 0.44, z), (0.7, 0.88, 2 * hw - 0.2), "pk_planks_dark", under=False)
    s.box((X(-0.88), Y + 0.91, z), (0.86, 0.06, 2 * hw), "pk_planks")
    for h in (0.5, 1.15, 1.8):
        s.box((X(1.0), Y + h, z), (0.42, 0.05, 2 * hw - 0.12), "pk_wood_dark")
    s.box((X(1.2), Y + 1.2, z), (0.05, 2.2, 2 * hw - 0.1), "pk_plywood")
    s.rod((X(-0.6), Y + 2.7, z + 0.9), (X(-0.6), Y + 2.42, z + 0.9), 0.03, "pk_iron")
    s.lamp((X(-0.6), Y + 2.3, z + 0.9), (0.2, 0.26, 0.2))
    s.box((X(-0.6), Y + 2.45, z + 0.9), (0.26, 0.05, 0.26), "pk_iron")
    top = Y + 0.94

    def shelf(mats, lo=0.12, hi=0.34):
        for h in (0.525, 1.175, 1.825):
            a = -hw + 0.2
            while a < hw - 0.3:
                w = rng.uniform(0.18, 0.42)
                hh = rng.uniform(lo, hi)
                s.box((X(1.0), Y + h + hh / 2, z + a + w / 2), (0.26, hh, w - 0.05), rng.choice(mats))
                a += w

    def tray(a, w, mats, r=0.14, heap=2):
        """A shallow crate on the counter, tipped to the street, heaped with something."""
        s.box((X(-0.88), top + 0.07, z + a), (0.66, 0.14, w), "pk_planks")
        for i in range(heap):
            m = 3 - i
            for ix in range(m):
                for iz in range(max(1, int(w / (r * 1.25)) - i)):
                    s.box((X(-0.88) + (ix - (m - 1) / 2) * 0.19 + rng.uniform(-0.02, 0.02), top + 0.17 + i * r * 0.75,
                           z + a - w / 2 + r * 0.7 + (iz + i * 0.5) * r * 1.2), (r, r, r), rng.choice(mats), yaw=rng.uniform(0, 80))
    if kind == "greens":
        for a, mats in ((-1.35, ("pk_plush_green", "pk_bush")), (-0.45, ("pk_steel_red", "pk_cloth_red")),
                        (0.45, ("pk_ride_yellow", "pk_plush_yellow")), (1.35, ("pk_plush_brown", "pk_ride_purple"))):
            tray(a, 0.8, mats)
        shelf(("pk_plush_green", "pk_crate", "pk_fu_sack", "pk_hedge"))
    elif kind == "fish":
        for a in (-1.3, -0.45, 0.4):
            s.box((X(-0.88), top + 0.06, z + a), (0.66, 0.12, 0.74), "pk_steel_white")
            for i in range(4):
                s.box((X(-0.88), top + 0.15, z + a - 0.25 + i * 0.17), (0.46, 0.08, 0.1), ("pk_ride_grey", "pk_steel_blue")[i % 2],
                      yaw=rng.uniform(-12, 12))
        s.box((X(-0.88), top + 0.2, z + 1.35), (0.4, 0.4, 0.4), "pk_steel_grey")
        for i in range(5):
            s.box((X(-1.25), Y + 2.2, z - 1.3 + i * 0.4), (0.06, 0.42, 0.13), ("pk_ride_grey", "pk_steel_blue")[i % 2])
        shelf(("pk_steel_white", "pk_crate", "pk_ride_grey"))
    elif kind == "bread":
        for a in (-1.3, -0.4, 0.5):
            tray(a, 0.8, ("pk_planks", "pk_horse_bay", "pk_cloth_yellow"), r=0.2, heap=2)
        s.box((X(-0.88), top + 0.25, z + 1.4), (0.5, 0.5, 0.5), "pk_t_basket")
        shelf(("pk_planks", "pk_horse_bay", "pk_cloth_cream", "pk_fu_sack"))
    elif kind == "cloth":
        colours = ("pk_cloth_red", "pk_cloth_teal", "pk_cloth_yellow", "pk_cloth_purple", "pk_cloth_blue", "pk_cloth_green", "pk_cloth_cream")
        for i in range(9):
            s.box((X(-0.88), top + 0.1 + (i % 2) * 0.17, z - 1.5 + i * 0.36), (0.62, 0.17, 0.33), colours[i % 7])
        for i in range(4):
            s.box((X(-1.2), Y + 2.02, z - 1.35 + i * 0.52), (0.05, 0.75, 0.42), colours[(i * 3 + 1) % 7])
        shelf(colours, 0.2, 0.42)
    elif kind == "soup":
        s.box((X(-0.88), top + 0.09, z - 0.9), (0.6, 0.18, 1.3), "pk_iron")
        for a in (-1.2, -0.6):
            s.cyl(X(-0.88), top + 0.18, z + a, 0.25, 0.34, "pk_steel_grey", sides=10, cap="pk_plush_brown")
        for i in range(6):
            s.cyl(X(-0.72 - 0.26 * (i % 2)), top, z + 0.25 + i * 0.2, 0.09, 0.09, "pk_cloth_cream", r1=0.12)
        shelf(("pk_fu_goods", "pk_steel_white", "pk_fu_drinks"))
    elif kind == "lamps":
        for i in range(6):
            a = -1.5 + i * 0.58
            s.cyl(X(-0.88), top, z + a, 0.11, 0.06, "pk_brass")
            s.lamp((X(-0.88), top + 0.17, z + a), (0.14, 0.2, 0.14))
            s.cyl(X(-0.88), top + 0.27, z + a, 0.12, 0.1, "pk_brass", r1=0.03)
        shelf(("pk_brass", "pk_steel_grey", "pk_glass_dark", "pk_steel_teal"))
    elif kind == "flowers":
        for i in range(7):
            a = -1.55 + i * 0.52
            s.cyl(X(-0.88), top, z + a, 0.13, 0.24, "pk_brick", r1=0.17)
            for j in range(4):
                s.box((X(-0.88) + rng.uniform(-0.12, 0.12), top + 0.36 + rng.uniform(0, 0.14), z + a + rng.uniform(-0.1, 0.1)),
                      (0.14, 0.14, 0.14), rng.choice(("pk_plush_pink", "pk_plush_yellow", "pk_cloth_red", "pk_bush")), yaw=rng.uniform(0, 80))
        shelf(("pk_bush", "pk_brick", "pk_plush_pink", "pk_hedge"))
    else:   # tools and salvage
        for i, mat in enumerate(("pk_steel_red", "pk_iron", "pk_steel_grey", "pk_crate_b", "pk_steel_teal")):
            s.box((X(-0.88), top + 0.12, z - 1.4 + i * 0.7), (0.4, 0.24, 0.5), mat, yaw=rng.uniform(-14, 14))
        shelf(("pk_iron", "pk_steel_grey", "pk_steel_red", "pk_crate_b", "pk_rubber"))
    # stock on the ground by it
    crate(s, X(-0.75), Y, z + hw + 0.55, 0.62, yaw=rng.uniform(-15, 15), mat=("pk_crate", "pk_t_basket")[k % 2])
    if k % 3 == 0:
        barrel(s, X(0.2), Y, z + hw + 0.6, "pk_planks_dark")


def home(s, side, x_front, z, w, depth, floors, y, skin, rng, door=True):
    """A home facing the street (toward -side x): block or container floors, lit windows with frames and boxes of
    flowers, a balcony, a door, a pitched or flat roof."""
    fh = 2.9
    x_back = x_front + side * depth
    x0, x1 = min(x_front, x_back), max(x_front, x_back)
    nrm = (-side, 0.0)
    for f in range(floors):
        jut = 0.0 if f == 0 else rng.choice((0.0, 0.35, -0.25))
        a, b = (x0 - jut, x1) if side > 0 else (x0, x1 + jut)
        mat = skin[f % len(skin)]
        yb = y + f * fh
        s.span(a, b, yb, yb + fh - 0.12, z - w / 2, z + w / 2, mat, under=f > 0 and jut > 0)
        s.span(a - 0.1, b + 0.1, yb + fh - 0.12, yb + fh, z - w / 2 - 0.1, z + w / 2 + 0.1, "pk_wood_dark")
        face = a if side > 0 else b
        n = max(1, int(w / 2.4))
        for i in range(n):
            zc = z - w / 2 + (i + 0.5) * w / n
            if f == 0 and door and i == 0:
                s.box((face - side * 0.03, yb + 1.05, zc), (0.1, 2.1, 1.0), "pk_frame", front={nrm: "pk_siding_teal"})
                continue
            window(s, face, yb + 1.45, zc, side, lit=rng.random() < 0.72, box=rng.random() < 0.5)
        if f > 0 and rng.random() < 0.6:                 # a balcony with washing or plants on it
            bx = face - side * 0.55
            s.box((bx, yb + 0.05, z), (1.1, 0.1, w * 0.8), "pk_planks", under=True)
            for t in (-0.4, 0.4):
                s.box((face - side * 1.05, yb + 0.55, z + w * t), (0.07, 1.0, 0.07), "pk_iron")
            for h in (0.55, 1.05):
                s.box((face - side * 1.05, yb + h, z), (0.05, 0.05, w * 0.8), "pk_iron")
            for i in range(4):
                if rng.random() < 0.7:
                    s.box((face - side * 1.05, yb + 0.72, z - w * 0.3 + i * w * 0.2), (0.09, 0.6, 0.5),
                          rng.choice(("pk_cloth_red", "pk_cloth_teal", "pk_cloth_cream", "pk_cloth_yellow", "pk_fu_blue")))
    top = y + floors * fh
    cx = (x0 + x1) / 2
    if rng.random() < 0.6:                               # a pitched roof, its ridge along the street
        rise = depth * 0.32
        for sx in (-1, 1):
            pts = [(cx + sx * (depth / 2 + 0.35), top - 0.05, z - w / 2 - 0.25), (cx + sx * (depth / 2 + 0.35), top - 0.05, z + w / 2 + 0.25),
                   (cx, top + rise, z + w / 2 + 0.25), (cx, top + rise, z - w / 2 - 0.25)]
            nn = P.norm((sx * rise, depth / 2, 0.0))
            s.b.poly(pts, nn, "pk_roof_red" if floors % 2 else "pk_shingles", s.m.uv())
        for sz in (-1, 1):
            zz = z + sz * w / 2
            s.b.poly([(cx - depth / 2, top, zz), (cx + depth / 2, top, zz), (cx, top + rise * 0.94, zz)], (0, 0, sz), "pk_siding_wood", s.m.uv())
    else:                                                # a flat one with a tank, a garden or a mast on it
        s.span(x0 - 0.05, x1 + 0.05, top, top + 0.35, z - w / 2 - 0.05, z + w / 2 + 0.05, "pk_fascia", top="pk_roof_tar")
        if rng.random() < 0.5:
            s.cyl(cx, top + 0.35, z, 0.9, 1.5, "pk_corr", sides=10, cap="pk_roof_corr")
        else:
            planter(s, cx, top + 0.35, z, w=0.8, d=w * 0.7)
    s.cyl(cx + side * depth * 0.3, top, z + w * 0.3, 0.2, 1.9, "pk_brick", sides=4, cap="pk_iron")


def window(s, face, y, z, side, lit=True, box=False, w=0.95, h=1.1):
    """A window on an x-facing wall (side: which way the wall lies from the street)."""
    x = face - side * 0.03
    s.box((x, y, z), (0.1, h + 0.16, w + 0.16), "pk_coping")
    pane = (0.04, h, w)
    if lit:
        s.lamp((face - side * 0.075, y, z), pane)
    else:
        s.box((face - side * 0.075, y, z), pane, "pk_glass_dark")
    s.box((face - side * 0.105, y, z), (0.03, h, 0.05), "pk_wood_dark")
    s.box((face - side * 0.105, y + 0.1, z), (0.03, 0.05, w), "pk_wood_dark")
    if box:
        s.box((face - side * 0.2, y - h / 2 - 0.12, z), (0.26, 0.2, w), "pk_planks_dark", top="pk_soil")
        for k in range(3):
            s.box((face - side * 0.2, y - h / 2 + 0.05, z + (k - 1) * w * 0.3), (0.2, 0.18, 0.22),
                  s.rng.choice(("pk_bush", "pk_plush_pink", "pk_plush_yellow", "pk_cloth_red")), yaw=k * 25.0)


def hill_house(s, x, y, z, w, d, floors, skin, rng):
    """A house on the hill, facing the sea (-z)."""
    fh = 2.8
    s.span(x - w / 2, x + w / 2, y - 3.0, y + floors * fh, z, z + d, skin, under=False)
    for f in range(floors):
        n = max(1, int(w / 2.2))
        for i in range(n):
            wx = x - w / 2 + (i + 0.5) * w / n
            yc = y + f * fh + 1.5
            s.box((wx, yc, z - 0.03), (1.05, 1.2, 0.1), "pk_coping")
            if rng.random() < 0.7:
                s.lamp((wx, yc, z - 0.075), (0.85, 1.0, 0.04))
            else:
                s.box((wx, yc, z - 0.075), (0.85, 1.0, 0.04), "pk_glass_dark")
            s.box((wx, yc, z - 0.105), (0.06, 1.0, 0.03), "pk_wood_dark")
    top = y + floors * fh
    rise = d * 0.34
    for sz in (-1, 1):
        zc = z + d / 2
        pts = [(x - w / 2 - 0.3, top - 0.05, zc + sz * (d / 2 + 0.35)), (x + w / 2 + 0.3, top - 0.05, zc + sz * (d / 2 + 0.35)),
               (x + w / 2 + 0.3, top + rise, zc), (x - w / 2 - 0.3, top + rise, zc)]
        s.b.poly(pts, P.norm((0.0, d / 2, sz * rise)), rng.choice(("pk_roof_red", "pk_shingles")), s.m.uv())
    for sx in (-1, 1):
        xx = x + sx * w / 2
        s.b.poly([(xx, top, z), (xx, top, z + d), (xx, top + rise * 0.94, z + d / 2)], (sx, 0, 0), skin, s.m.uv())
    s.cyl(x + w * 0.28, top, z + d * 0.7, 0.24, 1.9, "pk_brick", sides=4, cap="pk_iron")


def town():
    s = Set("town")
    rng, Y = s.rng, QUAY_Y
    # ---- the quay: two aprons with the slipway between, a coping along the water, tyres hung for fenders
    for sx in (-1, 1):
        x0, x1 = (SLIP_HW, 48.0) if sx > 0 else (-48.0, -SLIP_HW)
        s.span(x0, x1, -2.5, Y, 0.0, GATE_Z, "pk_quay", top="pk_t_cobbles_b")
        s.span(x0, x1, Y, Y + 0.16, 0.0, 0.6, "pk_coping")
        s.span(min(sx * SLIP_HW, sx * (SLIP_HW + 0.35)), max(sx * SLIP_HW, sx * (SLIP_HW + 0.35)), Y, Y + 0.16, 0.6, 9.0, "pk_coping")
        for k in range(9):
            x = sx * (6.5 + k * 4.4)
            s.box((x, 0.55, -0.12), (0.8, 0.8, 0.24), "pk_rubber")
            s.box((x, 0.55, -0.26), (0.36, 0.36, 0.04), "pk_iron")
            if k % 2 == 0:
                s.cyl(x + 1.6, Y + 0.1, 0.9, 0.2, 0.45, "pk_iron", sides=8)
                s.cyl(x + 1.6, Y + 0.55, 0.9, 0.3, 0.12, "pk_iron", sides=8)
    s.slope(-SLIP_HW, SLIP_HW, (-7.0, -1.6), (9.0, Y), 1.5, "pk_quay", "pk_t_conc_aged")
    s.span(-SLIP_HW, SLIP_HW, -2.5, Y, 9.0, GATE_Z, "pk_quay", top="pk_t_cobbles_b")
    # ---- the breakwater's two arms, a beacon on each end
    for sx in (-1, 1):
        for k in range(17):
            t = k / 16.0
            x, z = sx * (48.0 - 30.0 * t ** 1.6), 2.0 - 52.0 * t
            for j in range(3):
                h = rng.uniform(2.6, 4.4)
                s.box((x + rng.uniform(-1.8, 1.8), h / 2 - 2.0, z + rng.uniform(-1.6, 1.6)), (rng.uniform(2.4, 3.8), h, rng.uniform(2.4, 3.8)),
                      "pk_rockwork_grey", yaw=rng.uniform(0, 80), under=False)
        ex, ez = sx * 18.0, -50.0
        s.cyl(ex, 0.0, ez, 1.5, 2.4, "pk_conc_block", sides=8, cap="pk_coping")
        s.cyl(ex, 2.4, ez, 0.85, 3.6, ("pk_steel_red", "pk_frame")[sx > 0], r1=0.65, sides=8)
        s.cyl(ex, 6.0, ez, 1.0, 0.15, "pk_iron", sides=8)
        s.lamp((ex, 6.55, ez), (0.7, 0.8, 0.7))
        s.cyl(ex, 7.0, ez, 0.8, 0.6, "pk_iron", r1=0.0, sides=8)
    # ---- the boats, and what's on the quay
    boat(s, -9.0, -2.1, 92.0, "pk_steel_teal")
    boat(s, -18.5, -2.2, 88.0, "pk_steel_blue", L=7.6)
    boat(s, 10.5, -2.1, -91.0, "pk_steel_white")
    boat(s, 20.5, -2.3, -86.0, "pk_steel_yellow", L=7.2)
    for x, z in ((-8.0, 4.0), (-8.9, 4.3), (-8.3, 5.0), (9.5, 14.0), (10.5, 13.6), (12.0, 5.5), (-13.0, 12.0)):
        crate(s, x, Y, z, rng.choice((0.8, 0.95)), yaw=rng.uniform(-20, 20), mat=rng.choice(("pk_crate", "pk_crate_b")))
    crate(s, -8.5, Y + 0.95, 4.3, 0.7, yaw=30.0)
    crate(s, 10.0, Y + 0.95, 13.8, 0.75, yaw=-14.0)
    for x, z in ((7.6, 4.4), (8.3, 4.9), (7.7, 5.4), (-12.0, 5.0)):
        barrel(s, x, Y, z, rng.choice(("pk_steel_blue", "pk_steel_teal", "pk_steel_red")))
    for x, z in ((-11.0, 8.0), (13.5, 9.0)):               # fish racks: nets drying on poles
        for dz in (-1.6, 1.6):
            s.cyl(x, Y, z + dz, 0.07, 2.2, "pk_wood_dark", sides=6)
        s.rod((x, Y + 2.15, z - 1.8), (x, Y + 2.15, z + 1.8), 0.08, "pk_wood_dark")
        s.tri([(x + 0.05, Y + 2.1, z - 1.5), (x + 0.05, Y + 2.1, z + 1.5), (x + 0.7, Y + 0.5, z + 1.6), (x + 0.7, Y + 0.5, z - 1.6)],
              P.norm((1.6, 0.65, 0.0)), "pk_tarp_green")
    for x in (-6.2, 6.2):
        lamp_post(s, x, Y, 2.0)
        lamp_post(s, x, Y, 15.0)
    for x in (-20.0, 22.0):
        lamp_post(s, x, Y, 9.0)
    # a hand crane on the right of the slipway
    s.cyl(15.0, Y, 3.0, 0.7, 0.5, "pk_concrete")
    s.box((15.0, Y + 2.6, 3.0), (0.4, 4.4, 0.4), "pk_steel_yellow")
    s.rod((15.0, Y + 4.6, 3.0), (15.0, Y + 6.2, -2.6), 0.28, "pk_steel_yellow")
    s.rod((15.0, Y + 6.2, -2.6), (15.0, Y + 2.6, -2.6), 0.05, "pk_iron")
    crate(s, 15.0, Y + 1.6, -2.6, 1.0, yaw=20.0)
    # ---- the wall, with the gate in it: container towers either side, a walkway over, the sign under its rail
    for sx in (-1, 1):
        x0, x1 = (4.4, 48.0) if sx > 0 else (-48.0, -4.4)
        s.span(x0, x1, Y - 1.0, Y + 3.4, GATE_Z, GATE_Z + 0.9, "pk_conc_block", top="pk_coping")
        a = 7.4
        while a < 47.0:
            s.box((sx * (a + 1.6), Y + 4.3, GATE_Z + 0.45), (3.15, 1.8, 0.14), rng.choice(("pk_corr", "pk_cont_teal", "pk_cont_red", "pk_cont_grey", "pk_cont_blue")))
            s.box((sx * a, Y + 4.4, GATE_Z + 0.45), (0.18, 2.2, 0.3), "pk_iron")
            a += 3.25
        for f, mat in enumerate(("pk_cont_blue", "pk_cont_red") if sx < 0 else ("pk_cont_teal", "pk_cont_grey")):
            s.span(min(sx * 4.0, sx * 6.6), max(sx * 4.0, sx * 6.6), Y + f * 2.65, Y + f * 2.65 + 2.6, GATE_Z - 1.6, GATE_Z + 4.4, mat, under=f > 0)
            for dz in (-1.6, 4.4):
                for dx in (4.0, 6.6):
                    s.box((sx * dx, Y + f * 2.65 + 1.3, GATE_Z + dz), (0.2, 2.6, 0.2), "pk_iron")
        s.box((sx * 5.3, Y + 5.45, GATE_Z + 1.4), (3.0, 0.16, 6.4), "pk_planks_dark", top="pk_planks")
        for dx in (3.9, 6.7):                              # the watch post on top: posts and a tin roof
            for dz in (-1.5, 1.4):
                s.box((sx * dx, Y + 6.75, GATE_Z + dz), (0.12, 2.5, 0.12), "pk_wood_dark")
        s.box((sx * 5.3, Y + 8.05, GATE_Z - 0.05), (3.6, 0.14, 3.7), "pk_roof_corr", pitch=5.0)
        for i in range(4):                                 # sandbags along its front
            s.box((sx * (4.2 + i * 0.72), Y + 5.7, GATE_Z - 1.5), (0.68, 0.34, 0.4), "pk_fu_sack", yaw=rng.uniform(-6, 6))
            if i < 3:
                s.box((sx * (4.55 + i * 0.72), Y + 6.03, GATE_Z - 1.5), (0.68, 0.32, 0.38), "pk_fu_sack", yaw=rng.uniform(-6, 6))
        # the open gate leaf, swung back against the tower
        s.box((sx * 3.86, Y + 2.0, GATE_Z - 3.3), (0.14, 4.0, 3.4), "pk_steel_grey", front={(-sx, 0.0): "pk_corr_fence"})
        s.lamp((sx * 3.7, Y + 4.35, GATE_Z - 1.75), (0.34, 0.24, 0.24))
        bulbs(s, (sx * 4.0, Y + 8.0, GATE_Z - 1.8), (sx * 6.2, Y + 3.4, 15.0), sag=0.5, n=7)
    s.box((0.0, Y + 5.45, GATE_Z + 0.4), (8.0, 0.16, 1.8), "pk_planks_dark", top="pk_planks")
    for dz in (-0.45, 1.25):
        s.box((0.0, Y + 6.5, GATE_Z + dz), (8.0, 0.08, 0.08), "pk_iron")
        for k in range(5):
            s.box((-3.2 + k * 1.6, Y + 6.0, GATE_Z + dz), (0.06, 1.0, 0.06), "pk_iron")
    s.box((0.0, Y + 4.75, GATE_Z - 0.6), (6.2, 1.15, 0.16), "pk_wood_dark")       # (the sign: its words are a Label3D)
    s.box((0.0, Y + 4.75, GATE_Z - 0.69), (5.95, 0.92, 0.04), "pk_siding_teal")
    # ---- the market street
    s.span(-48.0, 48.0, -2.5, Y, GATE_Z, SQUARE_Z[1] + 4.0, "pk_quay", top="pk_t_cobbles")
    cloths = ("pk_awning_red", "pk_awning_teal", "pk_awning_yellow", "pk_awning_purple")
    kinds = (("bread", "greens", "lamps", "cloth", "soup"), ("fish", "flowers", "tools", "greens", "bread"))
    for si, sx in enumerate((-1, 1)):
        for k, z in enumerate(STALL_Z):
            stall(s, sx, z, kinds[si][k], cloths[(k + si * 2) % 4], k + si)
    skins = (("pk_block_sand", "pk_siding_white"), ("pk_cont_blue", "pk_cont_red", "pk_siding_wood"), ("pk_brick", "pk_siding_yellow"),
             ("pk_cont_teal", "pk_siding_wood"), ("pk_block_buff", "pk_siding_teal", "pk_cont_grey"), ("pk_siding_red", "pk_siding_white"))
    for si, sx in enumerate((-1, 1)):
        z = GATE_Z + 6.4
        k = si * 2
        while z < SQUARE_Z[1] - 2.0:
            w = rng.uniform(5.2, 7.0)
            home(s, sx, sx * (HOME_X + rng.uniform(0.0, 0.5) + (4.5 if z > SQUARE_Z[0] - 1.0 else 0.0)), z + w / 2, w - 0.3, 6.4,
                 rng.choice((2, 3, 3)), Y, skins[k % len(skins)], rng)
            z += w
            k += 1
    for i, z in enumerate((26.0, 30.7, 36.1, 41.5, 46.9, 52.4)):
        bulbs(s, (-8.9, Y + 5.6, z), (8.9, Y + 5.4, z + (1.2 if i % 2 else -1.2)), sag=0.9, n=16)
        if i < 5:
            bulbs(s, (-8.9, Y + 6.6, z + 2.6), (8.9, Y + 6.8, z + 2.2), sag=0.8, n=20, bunting=True)
    # ---- the square: a big tree in a round bed, tables and benches, planters, lights out to the tree
    cz = 65.0
    s.cyl(0.0, Y, cz, 2.6, 0.55, "pk_t_cutstone", sides=12, cap="pk_lawn")
    s.cyl(0.0, Y + 0.5, cz, 0.55, 4.2, "pk_wood_dark", r1=0.32)
    for k in range(26):
        a, d = rng.uniform(0, 6.28), rng.uniform(0.3, 3.0)
        q = rng.uniform(1.5, 2.4)
        s.box((d * math.cos(a), Y + 5.2 + rng.uniform(-0.6, 2.3) - d * 0.35, cz + d * math.sin(a)), (q, q * 0.75, q),
              rng.choice(("pk_bush", "pk_hedge", "pk_bush")), yaw=rng.uniform(0, 80))
    for k in range(8):
        a = k * math.pi / 4 + 0.3
        bulbs(s, (1.6 * math.cos(a), Y + 4.6, cz + 1.6 * math.sin(a)), (9.0 * math.cos(a), Y + 4.0, cz + 8.0 * math.sin(a)), sag=0.6, n=9)
        s.cyl(9.0 * math.cos(a), Y, cz + 8.0 * math.sin(a), 0.08, 4.0, "pk_wood_dark", sides=6)
    for x, z in TABLES:
        s.box((x, Y + 0.74, z), (0.9, 0.08, 2.0), "pk_planks")
        for dz in (-0.8, 0.8):
            s.box((x, Y + 0.35, z + dz), (0.6, 0.7, 0.1), "pk_wood_dark")
        for dx in (-0.85, 0.85):
            s.box((x + dx, Y + 0.43, z), (0.36, 0.07, 2.0), "pk_planks_dark")
            for dz in (-0.8, 0.8):
                s.box((x + dx, Y + 0.2, z + dz), (0.3, 0.4, 0.08), "pk_wood_dark")
        for dz in (-0.45, 0.45):
            for dx in (-0.2, 0.2):
                s.cyl(x + dx, Y + 0.78, z + dz, 0.09, 0.06, "pk_cloth_cream", r1=0.13)
        s.lamp((x, Y + 0.88, z), (0.12, 0.18, 0.12))
    for x, z, w, d in ((-8.6, 55.6, 0.6, 2.4), (8.6, 55.6, 0.6, 2.4), (-3.2, 73.5, 2.6, 0.6), (3.2, 73.5, 2.6, 0.6)):
        planter(s, x, Y, z, w, d)
    # ---- the hill: terraces with houses, steps up the middle, the lighthouse on top
    for t in range(4):
        z0, y0 = 78.0 + t * 11.0, Y + 3.2 * (t + 1)
        s.span(-60.0 + t * 5, 60.0 - t * 5, -2.5, y0, z0, z0 + 11.0 if t < 3 else z0 + 26.0, "pk_block_grey", top="pk_lawn", under=False)
        s.span(-60.0 + t * 5, 60.0 - t * 5, y0, y0 + 0.5, z0, z0 + 0.35, "pk_coping")
        n = 10
        for i in range(n):                                # (the steps, cut across each terrace's face)
            h = 3.2 * (i + 1) / n
            s.span(-1.6, 1.6, y0 - 3.2, y0 - 3.2 + h, z0 - 3.0 + i * 0.3, z0 - 3.0 + (i + 1) * 0.3 if i < n - 1 else z0, "pk_t_cutstone", under=False)
        x = -52.0 + t * 5
        while x < 50.0 - t * 5:
            w = rng.uniform(5.0, 7.5)
            if abs(x + w / 2) > w / 2 + 2.4 and not (t == 3 and abs(x + w / 2) < 9.0):
                hill_house(s, x + w / 2, y0, z0 + rng.uniform(3.0, 4.5), w - 0.8, rng.uniform(4.6, 5.6), rng.choice((1, 2, 2)),
                           rng.choice(("pk_block_sand", "pk_siding_white", "pk_brick", "pk_siding_yellow", "pk_block_buff", "pk_siding_teal", "pk_siding_red")), rng)
            elif abs(x + w / 2) > 2.6:
                tree(s, x + w / 2, y0, z0 + 3.0, 3.6, 1.3)
            x += w + rng.uniform(0.2, 1.4)
        for sx in (-1, 1):
            lamp_post(s, sx * 2.3, y0, z0 + 1.2, h=2.8)
    ly, lz = Y + 12.8, 122.0
    s.cyl(0.0, ly, lz, 4.2, 1.2, "pk_conc_block", sides=12, cap="pk_coping")
    for k in range(5):
        r0, r1 = 2.7 - k * 0.24, 2.7 - (k + 1) * 0.24
        s.cyl(0.0, ly + 1.2 + k * 3.0, lz, r0, 3.0, ("pk_steel_white", "pk_steel_red")[k % 2], r1=r1, sides=12)
    s.cyl(0.0, ly + 16.2, lz, 2.3, 0.3, "pk_iron", sides=12)
    for k in range(12):
        a = k * math.pi / 6
        s.box((2.15 * math.cos(a), ly + 17.0, lz + 2.15 * math.sin(a)), (0.07, 1.0, 0.07), "pk_iron")
    s.lamp((0.0, ly + 17.8, lz), (1.8, 2.2, 1.8))
    s.cyl(0.0, ly + 19.0, lz, 1.7, 1.6, "pk_roof_red", r1=0.0, sides=12)
    s.save()


TABLES = ((-5.2, 58.6), (5.2, 58.6), (-6.4, 63.4), (6.4, 63.4))   # (haven_people.gd sits people at these)

if __name__ == "__main__":
    want = sys.argv[1:] or ["shore", "town"]
    for name in want:
        {"shore": shore, "town": town}[name]()
