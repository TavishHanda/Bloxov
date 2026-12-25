"""The war on Riptide's shore (0.41.0, owner: "war torn shore for riptide makes sense a lot"): draws the pieces that
gen_riptide.py's war_shore(), Harbor Tower's shot-away corner and the shelled shed make (kinds "war_*"), for whichever
of the shore's models they are in. The builders call `draw` first for every row; it says whether it drew it.

- the fallen quay crane: `boom` (a girder you walk on), its bent side plates, leg stumps, the machinery house;
- `rim`, `crater`: a shell crater and the paving thrown up round it; `bags`: a sandbag wall; `burnt` lorries;
- `rubble`: a heap of broken concrete; `jagged`: the broken edge of a wall or a floor, rods sticking out of it.

Only what has a box stands where people walk; the rest sticks out less than a hand.
"""
import math
import random

import make_building as mb
import riptide_blast as B
from make_building import uv_world
from make_riptide import mat, t_item


def draw(m, row):
    kind = row.get("kind") or ""
    if not kind.startswith("war_"):
        return False
    rng = random.Random("%s%.1f%.1f" % (kind, row["pos"][0], row["pos"][2]))
    {"war_slab": lambda: B.bent_deck(m, row, "rq_conc", "rq_conc", "rip_iron"),
     "war_boom": lambda: boom(m, row, rng), "war_plate": lambda: plate(m, row, rng),
     "war_stump": lambda: stump(m, row, rng), "war_leg": lambda: leg(m, row), "war_house": lambda: house(m, row, rng),
     "war_rim": lambda: rim(m, row, rng), "war_crater": lambda: crater(m, row, rng), "war_bags": lambda: bags(m, row, rng),
     "war_truck": lambda: burnt(m, row, rng), "war_cab": lambda: burnt_cab(m, row),
     "war_rubble": lambda: rubble(m, row, rng), "war_heap": lambda: None, "war_beam": lambda: m.box(row["pos"], row["size"], mat("rip_iron"))}[kind]()
    return True


def _at(row):
    c, yaw, pitch = row["pos"], row["yaw"], row["pitch"]
    return lambda x, y, z: mb.v_add(c, mb.rot((x, y, z), yaw, pitch))


def _part(m, row, at, x, y, z, sx, sy, sz, style, yaw=0.0, pitch=0.0):
    m.box(at(x, y, z), (sx, sy, sz), mat(style) if isinstance(style, str) else style, yaw=row["yaw"] + yaw,
          pitch=row["pitch"] + pitch, cull=False)


def _soot(m, at, w, L, y, n, rng, step=1.0, black=(0.6, 2.8)):
    """Burnt patches over a flat face of a piece (its own x across w, z along L, at height y)."""
    nx, nz = max(1, round(w / step)), max(1, round(L / step))
    lo, hi = black                             # (dark and light rows by turns: level soot has no grain, it draws as stripes)
    far = [[rng.uniform(lo, lo + 0.5) if k % 2 else rng.uniform(hi - 0.5, hi) for k in range(nz + 1)] for _ in range(nx + 1)]
    for i in range(nx):
        for k in range(nz):
            xs, zs = [-w / 2 + w * (i + d) / nx for d in (0, 1)], [-L / 2 + L * (k + d) / nz for d in (0, 1)]
            pts = [at(xs[0], y, zs[0]), at(xs[1], y, zs[0]), at(xs[1], y, zs[1]), at(xs[0], y, zs[1])]
            B._soot_quad(m, pts, [far[i][k], far[i + 1][k], far[i + 1][k + 1], far[i][k + 1]], n)


def boom(m, row, rng):
    """The girder: a plated top with flanges, web panels either side, stiffeners, a cross of bracing under it."""
    at, s = _at(row), row["size"]
    w, h, L = s
    m.box(row["pos"], s, lambda n, mid, q: "rip_deck" if n[1] > 0.7 else "rq_crane", yaw=row["yaw"], pitch=row["pitch"])
    if L < 20.0:
        return
    t_item(m)
    for side in (-1, 1):
        _part(m, row, at, side * (w / 2 + 0.03), h / 2 - 0.06, 0, 0.12, 0.1, L - 0.6, "rip_iron")
        _part(m, row, at, side * (w / 2 + 0.03), -h / 2 + 0.06, 0, 0.12, 0.1, L - 0.6, "rip_iron")
        z = -L / 2 + 1.5
        while z < L / 2 - 1.5:
            _part(m, row, at, side * (w / 2 + 0.02), 0, z, 0.08, h - 0.2, 0.12, "rq_crane")
            z += 2.0
        for _ in range(9):                       # torn lattice hanging off its sides, over the water
            z, d = rng.uniform(-L / 2 + 6.0, L / 2 - 5.0), rng.uniform(0.9, 2.0)
            _part(m, row, at, side * (w / 2 - 0.05), -h / 2 - d / 2 + 0.05, z, 0.14, d, 0.14, "rq_crane", pitch=rng.uniform(-30, 30))
    m.b.group = None
    up = mb.rot((0, 1, 0), row["yaw"], row["pitch"])
    _soot(m, at, w, L - 1.0, h / 2 + 0.015, up, rng, black=(1.3, 3.6))


def plate(m, row, rng):
    """A piece of the boom's side truss still standing: a bent plate on two posts."""
    at, (w, h, L) = _at(row), row["size"]
    m.box(row["pos"], (0.1, h, L), mat("rq_crane"), yaw=row["yaw"], cull=False)
    for z in (-L / 2 + 0.12, 0.0, L / 2 - 0.12):
        _part(m, row, at, 0, 0, z, w, h, 0.18, "rq_crane")
    _part(m, row, at, 0, h / 2 - 0.08, 0, w, 0.16, L, "rip_iron")
    t_item(m)
    for k in range(4):
        z = -L / 2 + L * (k + 0.5) / 4
        a, b = at(0, h / 2, z - 0.3), at(0, h / 2, z + 0.3)
        B._tooth(m, a, b, (0, 0.5, 0), (0, 0.4, 0), rng)
    m.b.group = None


def _hazard(row):
    def style(n, mid, q):
        if n[1] < -0.7:
            return None
        if n[1] > 0.7:
            return "rip_iron"
        return ("rip_hazard", uv_world(1.0)) if mid[1] < 3.7 else "rq_crane"
    return style


def stump(m, row, rng):
    c, s = row["pos"], row["size"]
    m.box(c, s, _hazard(row))
    top = c[1] + s[1] / 2
    t_item(m)
    for sx, sz in ((-1, 0), (1, 0), (0, -1), (0, 1)):           # torn off, the plate peeled outwards
        for k in (-0.4, 0.4):
            p = (c[0] + sx * 0.8 + (0 if sx else k - 0.35), top, c[2] + sz * 0.8 + (0 if sz else k - 0.35))
            q = (p[0] + (0 if sx else 0.7), top, p[2] + (0 if sz else 0.7))
            B._tooth(m, p, q, (sx * 0.4, 0, sz * 0.4), (0, 1.6, 0), rng)
    m.b.group = None


def leg(m, row):
    at, (w, h, L) = _at(row), row["size"]
    m.box(row["pos"], row["size"], lambda n, mid, q: None if n[1] < -0.7 else "rq_crane", yaw=row["yaw"], cull=False)
    for z in (-L / 2 + 0.3, -L / 6, L / 6, L / 2 - 0.3):
        _part(m, row, at, 0, 0, z, w + 0.08, h + 0.08, 0.16, "rip_iron")


def house(m, row, rng):
    """The machinery house, come down on the quay: white sheeting stove in, its doors sprung, burnt."""
    at, (w, h, L) = _at(row), row["size"]
    m.box(row["pos"], row["size"], lambda n, mid, q: None if n[1] < -0.7 else ("rip_roof" if n[1] > 0.7 else "rip_white"),
          yaw=row["yaw"], cull=False)
    _part(m, row, at, 0, -h / 2 + 0.25, 0, w + 0.06, 0.5, L + 0.06, "rq_crane")
    for side in (-1, 1):
        _part(m, row, at, side * w / 2, 0.1, -0.4, 0.06, 1.7, 1.1, "rip_iron")
        _part(m, row, at, 0.4, 0.2, side * L / 2, 1.6, 1.1, 0.06, "rip_iron")
    _soot(m, at, w, L, h / 2 + 0.02, (0, 1, 0), rng)


def rim(m, row, rng):
    """A slab of the quay's paving, thrown up on edge: broken along the top, rods out of it."""
    at, (w, h, d) = _at(row), row["size"]
    m.box(row["pos"], row["size"], mat("rq_quay"), yaw=row["yaw"], pitch=row["pitch"], cull=False)
    t_item(m)
    x = -w / 2 + 0.15
    while x < w / 2 - 0.3:
        e = min(w / 2 - 0.05, x + rng.uniform(0.3, 0.6))
        up = rng.uniform(0.05, 0.28)
        _part(m, row, at, (x + e) / 2, h / 2 + up / 2 - 0.02, 0, e - x, up, d * rng.uniform(0.55, 0.95), "rq_conc")
        if rng.random() < 0.5:
            _part(m, row, at, x + 0.1, h / 2 + 0.18, 0, 0.035, 0.45, 0.035, "rip_iron", pitch=rng.uniform(-35, 35))
        x = e
    m.b.group = None


def crater(m, row, rng):
    """The hole itself, as flat as the ground (nobody trips on it): churned dirt, black in the middle, burnt round it."""
    c, r = row["pos"], row["size"][0] / 2 / 0.72
    y = c[1] + row["size"][1] / 2 - 0.01
    n = 14
    ring = [(c[0] + math.sin(2 * math.pi * k / n) * r * f, y, c[2] + math.cos(2 * math.pi * k / n) * r * f)
            for k in range(n) for f in (rng.uniform(0.78, 1.0),)]
    m.b.poly(ring, (0, 1, 0), "rs_rock", uv_world())
    m.b.poly([(c[0] + (p[0] - c[0]) * 0.52, y + 0.012, c[2] + (p[2] - c[2]) * 0.52) for p in ring], (0, 1, 0), "rs_tar", uv_world())
    k = int(r * 1.6)
    for i in range(-k, k):
        for j in range(-k, k):
            sq = [(i, j), (i + 1, j), (i + 1, j + 1), (i, j + 1)]
            far = [max(0.0, math.hypot(*p) - r * 0.55) * 1.0 for p in sq]
            if min(far) < B.SOOT:
                B._soot_quad(m, [(c[0] + a, y + 0.024, c[2] + b) for a, b in sq], far, (0, 1, 0))
    for _ in range(9):                                         # clods and chips, ankle high
        a, d, s = rng.uniform(0, 6.28), rng.uniform(0.2, 1.05) * r, rng.uniform(0.08, 0.2)
        m.box((c[0] + math.sin(a) * d, y + s / 2 - 0.02, c[2] + math.cos(a) * d), (s * 1.6, s, s * 1.3),
              mat(rng.choice(("rq_conc", "rs_rock"))), yaw=rng.uniform(0, 90), cull=False)


def bags(m, row, rng):
    """A wall of sandbags, laid like bricks, one or two slid off the top row."""
    at, (w, h, L) = _at(row), row["size"]
    rows = max(2, round(h / 0.22))
    sack = lambda n, mid, q: None if n[1] < -0.7 else "rip_card"
    m.box(at(0, -h / rows / 2, 0), (w * 0.7, h * (1 - 1 / rows), L - 0.12), lambda n, mid, q: None if n[1] < -0.7 else "rip_iron", yaw=row["yaw"])   # (the dark between them)
    for k in range(rows):
        n = max(2, round(L / 0.62))
        y = -h / 2 + h * (k + 0.5) / rows
        half = 0.5 * (k % 2)
        for i in range(n + (k % 2)):
            z0, z1 = max(0.0, i - half), min(float(n), i + 1 - half)
            if k == rows - 1 and rng.random() < 0.16:
                continue
            ln = (z1 - z0) * L / n
            deep, z = w * (1.0 - 0.1 * k / rows) - rng.uniform(0.0, 0.08), -L / 2 + (z0 + z1) / 2 * L / n
            turn, tall = rng.uniform(-5, 5), h / rows
            # a fat middle and thinner ends: it reads as a sack, not a brick
            # (no undersides: each lies on the one below)
            _part(m, row, at, 0, y - 0.01, z, deep, tall - 0.035, max(0.1, ln - 0.2), sack, yaw=turn)
            _part(m, row, at, 0, y - 0.02, z, deep - 0.12, tall - 0.08, ln - 0.045, sack, yaw=turn)


def burnt(m, row, rng):
    """A burnt-out lorry: the box's ribs and floor, half its sheeting gone, on bare rims."""
    at, (w, h, L) = _at(row), row["size"]
    _part(m, row, at, 0, -h / 2 + 0.95, 0, w, 0.3, L, "rip_iron")                          # the chassis and floor
    for side in (-1, 1):
        for z in (-L / 2 + 1.1, -L / 2 + 2.4, L / 2 - 1.2):
            _part(m, row, at, side * (w / 2 - 0.25), -h / 2 + 0.4, z, 0.35, 0.8, 0.8, "rq_rubber")
        k = 0
        z = -L / 2 + 0.06
        while z < L / 2:
            _part(m, row, at, side * (w / 2 - 0.06), 0.5, z, 0.12, h - 1.1, 0.12, "rip_iron")
            if z + 1.6 < L / 2 and (k + (side > 0)) % 3 != 2:                           # the sheets still on it
                up = h - 1.2 if rng.random() < 0.6 else rng.uniform(1.0, 1.8)
                _part(m, row, at, side * (w / 2 - 0.05), -h / 2 + 1.1 + up / 2, z + 0.82, 0.07, up, 1.6, "rq_barge")
            z += 1.64
            k += 1
        _part(m, row, at, side * (w / 2 - 0.06), h / 2 - 0.08, 0, 0.12, 0.16, L, "rip_iron")
    _part(m, row, at, 0, 0.45, L / 2 - 0.05, w - 0.1, h - 1.2, 0.08, "rq_barge")
    for z in (-L / 2 + 0.06, -L / 6, L / 6):
        _part(m, row, at, 0, h / 2 - 0.08, z, w, 0.12, 0.12, "rip_iron")
    _part(m, row, at, 0, h / 2 - 0.02, L / 4, w, 0.05, L / 2 - 0.1, "rq_barge")
    _part(m, row, at, 0.2, -h / 2 + 1.3, -L / 5, 1.5, 0.5, 2.2, "rip_iron", yaw=12)
    _soot(m, at, w + 2.0, L + 2.0, -h / 2 + 0.03, (0, 1, 0), rng, black=(1.0, 3.2))


def burnt_cab(m, row):
    at, (w, h, d) = _at(row), row["size"]
    _part(m, row, at, 0, -h / 2 + 0.95, 0, w, 1.0, d, "rq_barge")                            # the body to the windows
    for side in (-1, 1):
        _part(m, row, at, side * (w / 2 - 0.2), -h / 2 + 0.4, 0.3, 0.35, 0.8, 0.9, "rq_rubber")
        for z in (-d / 2 + 0.08, d / 2 - 0.08):
            _part(m, row, at, side * (w / 2 - 0.08), h / 2 - 0.65, z, 0.14, 1.3, 0.14, "rip_iron")
    _part(m, row, at, 0, h / 2 - 0.06, 0, w, 0.12, d, "rq_barge")
    _part(m, row, at, 0, h / 2 - 0.65, -d / 2 + 0.05, w - 0.1, 1.3, 0.08, "rq_barge")
    _part(m, row, at, 0, -h / 2 + 1.6, -0.5, w - 0.4, 0.5, 0.5, "rip_iron")


def rubble(m, row, rng):
    """A heap of broken concrete that fills its box: a stepped core, slabs and blocks tumbled over it, rods."""
    c, (w, h, d) = row["pos"], row["size"]
    y0 = c[1] - h / 2
    h /= 0.45                                  # (the box is only its foot: gen_riptide.py's RUBBLE_FOOT; "war_heap" is the rest)
    for sx, sz, up, turn, mt in ((0.8, 0.66, 0.34, 14, "rq_conc"), (0.62, 0.84, 0.42, -11, "rq_quay"), (0.6, 0.52, 0.7, 27, "rq_conc"),
                                 (0.34, 0.4, 0.96, -20, "rq_quay")):
        m.box((c[0] + rng.uniform(-0.08, 0.08) * w, y0 + h * up / 2, c[2] + rng.uniform(-0.08, 0.08) * d), (w * sx, h * up, d * sz),
              lambda n, mid, q, mt=mt: None if n[1] < -0.7 else mt, yaw=turn)
    t_item(m)
    for _ in range(int(16 + 1.6 * w * d)):
        a, b, e = rng.uniform(0.3, 0.9), rng.uniform(0.18, 0.4), rng.uniform(0.3, 0.8)
        x, z = rng.uniform(-1, 1) * (w - a) / 2, rng.uniform(-1, 1) * (d - e) / 2
        mid = max(abs(x) / w, abs(z) / d) * 2
        y = y0 + h * (0.92 if mid < 0.3 else 0.66 if mid < 0.55 else 0.36 if mid < 0.8 else 0.1)
        m.box((c[0] + x, y - 0.03, c[2] + z), (a, b, e), mat(rng.choice(("rq_conc", "rq_conc", "rq_quay", "rip_panel"))),
              yaw=rng.uniform(0, 90), pitch=rng.uniform(-22, 22), cull=False)
    for _ in range(5):
        x, z = rng.uniform(-0.24, 0.24) * w, rng.uniform(-0.24, 0.24) * d    # (over the core: nearer the edge one hung in the air)
        m.box((c[0] + x, y0 + h * 0.8, c[2] + z), (0.04, 0.9, 0.04), mat("rip_iron"), yaw=rng.uniform(0, 90), pitch=rng.uniform(-50, 50), cull=False)
    m.b.group = None


def jagged(m, a, b, out, thick, across, mt, seed, reach=0.38):
    """The broken edge of a wall or a slab from a to b (model space, along an axis): blocks of it left standing out by
    turns, never further than a forearm, and rods. out: into the hole; across: the wall's thickness runs this way."""
    rng = random.Random(seed)
    L = math.dist(a, b)
    d = [(b[k] - a[k]) / L for k in range(3)]
    t_item(m)
    t = 0.0
    while t < L - 0.08:
        e = min(L, t + rng.uniform(0.25, 0.6))
        r = rng.choice((0.0, 0.08, 0.16, 0.26, reach))
        if r:
            mid = [a[k] + d[k] * (t + e) / 2 + out[k] * (r / 2 - 0.02) for k in range(3)]
            size = [abs(d[k]) * (e - t) + abs(out[k]) * (r + 0.04) + abs(across[k]) * (thick - 0.02) for k in range(3)]
            m.box(mid, size, mat(mt), cull=False)
        if rng.random() < 0.4:
            q = [a[k] + d[k] * (t + e) / 2 + out[k] * 0.3 for k in range(3)]
            m.box(q, [0.035 + abs(out[k]) * 0.6 for k in range(3)], mat("rip_iron"), cull=False)
        t = e
    m.b.group = None


def tower_hit(m, G, ox, oz):
    """Harbor Tower's shot-away corner: every broken edge of its walls and floors, and the burn round the holes."""
    fl = [G.SHORE + 3.5 * f for f in range(6)]
    top = fl[-1] + 3.5
    X, Z = (lambda v: v - ox), (lambda v: v - oz)
    t = G.SLAB_T
    for f, (xw, zw, _) in G.TOWER_HIT.items():
        y0, y1 = fl[f], fl[f] + 3.5 - t
        jagged(m, (X(xw), y0, Z(-10.0)), (X(xw), y1, Z(-10.0)), (-1, 0, 0), 0.3, (0, 0, 1), "rq_conc", "s%d" % f)
        jagged(m, (X(-124.0), y0, Z(zw)), (X(-124.0), y1, Z(zw)), (0, 0, 1), 0.3, (1, 0, 0), "rq_conc", "w%d" % f)
    for y, (x0, x1, z0, z1) in ((top, G.TOWER_HOLE_R), (fl[5], G.TOWER_HOLE_5)):
        x0, z1 = -124.0, -10.0
        jagged(m, (X(x0), y - t / 2, Z(z0)), (X(x1), y - t / 2, Z(z0)), (0, 0, 1), t, (0, 1, 0), "rq_conc", "n%.0f" % y, 0.3)
        for a, b in ((z0, -13.0), (-10.4, z1)):                       # (between them the slab hangs)
            jagged(m, (X(x1), y - t / 2, Z(a)), (X(x1), y - t / 2, Z(b)), (-1, 0, 0), t, (0, 1, 0), "rq_conc", "e%.0f%.0f" % (y, a), 0.3)

        def floor_at(x, z, x1=x1, z0=z0):
            wx, wz = x + ox, z + oz
            return -123.8 < wx < -92.2 and -29.8 < wz < -10.2 and not (wx < x1 and wz > z0) and abs(wz + 15.0) > 0.16
        B.torn_holes(m, [(x0, x1, z0, z1)], y, floor_at, thick=t, at=(ox, oz), teeth=False)
    for y in (fl[4],):                                                 # the floor both slabs ended on: burnt
        up = (0, 1, 0)
        rng = random.Random("f4")
        _soot(m, lambda x, yy, z: (X(-118.5) + x, y + yy, Z(-12.5) + z), 10.0, 4.4, 0.014, up, rng, black=(0.8, 3.2))


def shed_hit(m, G, ox, oz):
    """Shed 1's broken walls and roof: sheets torn off along every edge."""
    X, Z = (lambda v: v - ox), (lambda v: v - oz)
    y0, y1 = G.SHORE, G.SHORE + 7.0
    edges = [((-60.0, y0 + 3.4, -83.0), (-60.0, y1, -83.0), (0, 0, 1), (1, 0, 0)), ((-60.0, y0, -81.4), (-60.0, y0 + 3.4, -81.4), (0, 0, 1), (1, 0, 0)),
             ((-55.0, y0, -72.0), (-55.0, y1, -72.0), (-1, 0, 0), (0, 0, 1)),
             ((-42.0, y0 + 4.6, -88.0), (-42.0, y1, -88.0), (0, 0, 1), (1, 0, 0)), ((-42.0, y0, -86.6), (-42.0, y0 + 4.6, -86.6), (0, 0, 1), (1, 0, 0)),
             ((-42.0, y0 + 1.3, -80.0), (-42.0, y1, -80.0), (0, 0, -1), (1, 0, 0)), ((-42.0, y0, -81.6), (-42.0, y0 + 1.3, -81.6), (0, 0, -1), (1, 0, 0))]
    for k, (a, b, out, across) in enumerate(edges):
        jagged(m, (X(a[0]), a[1], Z(a[2])), (X(b[0]), b[1], Z(b[2])), out, 0.3 if k else 0.3, across, "rq_corr@harbour", "shed%d" % k)
    r = y1 + G.SLAB_T / 2
    for k, (a, b, out) in enumerate((((-54.0, -94.0), (-46.0, -94.0), (0, 0, 1)), ((-54.0, -94.0), (-54.0, -85.0), (1, 0, 0)),
                                     ((-60.0, -85.0), (-54.0, -85.0), (0, 0, 1)), ((-46.0, -94.0), (-46.0, -90.0), (-1, 0, 0)),
                                     ((-46.0, -90.0), (-42.0, -90.0), (0, 0, 1)), ((-45.0, -78.0), (-45.0, -72.0), (-1, 0, 0)),
                                     ((-45.0, -78.0), (-42.0, -78.0), (0, 0, -1)))):
        jagged(m, (X(a[0]), r, Z(a[1])), (X(b[0]), r, Z(b[1])), out, G.SLAB_T, (0, 1, 0), "rip_iron", "roof%d" % k, 0.6)
    rng = random.Random("shedfloor")
    _soot(m, lambda x, y, z: (X(-51.0) + x, y0 + 0.02 + y, Z(-82.0) + z), 14.0, 14.0, 0.0, (0, 1, 0), rng, black=(1.2, 3.6))
