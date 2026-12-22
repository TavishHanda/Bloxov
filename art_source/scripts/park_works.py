"""The machinery under the park and on the Drop Tower's decks (0.40.82, The Works): the great flywheel, winding drums,
engines, generators, the boiler, pumps, switchgear, lockers, rails of costumes, plinths, columns, catwalks.

Every piece is drawn inside its gray box (the box's own size sets the machine's) and most hand their drawing to
park_shapes.py, so shots and people meet what they see. Used by make_park_tunnel.py and make_park_drop_tower.py.
"""
import math
import random

from park_rides import tube, rod, mat, railing


def _b(row):
    c, s = row["pos"], row["size"]
    return (c, s, c[0] - s[0] / 2, c[0] + s[0] / 2, c[1] - s[1] / 2, c[1] + s[1] / 2, c[2] - s[2] / 2, c[2] + s[2] / 2)


def _paint(row):
    return {"red": "pk_steel_red", "teal": "pk_steel_teal", "yellow": "pk_steel_yellow"}.get(row["colour"], "pk_steel_grey")


def _slab(m, x0, x1, y0, y1, z0, z1, name):
    m.box(((x0 + x1) / 2, (y0 + y1) / 2, (z0 + z1) / 2), (x1 - x0, y1 - y0, z1 - z0),
          mat(name) if isinstance(name, str) else name)


def _along(row):
    """(along x?, point(a along, y, b across from the middle))"""
    c, s = row["pos"], row["size"]
    if s[0] >= s[2]:
        return True, lambda a, y, b: (c[0] + a, y, c[2] + b)
    return False, lambda a, y, b: (c[0] + b, y, c[2] + a)


def plinth(m, row):
    m.box(row["pos"], row["size"], lambda n, mid, q: "pk_conc_floor" if n[1] > 0.7 else
          [(0.0, 1e3, 0.0, max(0.0, row["size"][1] - 0.12), "pk_conc_dark"),
           (0.0, 1e3, max(0.0, row["size"][1] - 0.12), row["size"][1], "pk_line_yellow")])
    return True


def flywheel(m, row):
    """A spoked iron wheel standing on edge, a plate behind the spokes, its lower half in a guard."""
    c, s, x0, x1, y0, y1, z0, z1 = _b(row)
    r = min(s[0], s[1]) / 2 - 0.02
    paint = _paint(row)
    n = 16
    ring = [(math.cos(2 * math.pi * k / n), math.sin(2 * math.pi * k / n)) for k in range(n)]
    for k in range(n):                                                        # the rim, in blocks
        (ax, ay), (bx, by) = ring[k], ring[(k + 1) % n]
        q = r - 0.3
        rod(m, (c[0] + ax * q, c[1] + ay * q, c[2]), (c[0] + bx * q, c[1] + by * q, c[2]), s[2] - 0.1, 0.56, paint)
    tube(m, (c[0], c[1], c[2] - 0.12), (c[0], c[1], c[2] + 0.12), r - 0.4, "pk_iron", sides=16)
    for k in range(6):
        a = math.pi * k / 6 + 0.2
        for e in (-1, 1):
            p = (math.cos(a) * (r - 0.5), math.sin(a) * (r - 0.5))
            rod(m, (c[0] - p[0], c[1] - p[1], c[2] + e * 0.24), (c[0] + p[0], c[1] + p[1], c[2] + e * 0.24), 0.26, 0.2, paint)
    tube(m, (c[0], c[1], z0 + 0.02), (c[0], c[1], z1 - 0.02), 0.6, "pk_brass", sides=10)
    for e in (-1, 1):                                                         # its bearings
        zz = c[2] + e * (s[2] / 2 - 0.13)
        rod(m, (c[0] - 1.3, y0, zz), (c[0], c[1], zz), 0.24, 0.4, "pk_steel_grey")
        rod(m, (c[0] + 1.3, y0, zz), (c[0], c[1], zz), 0.24, 0.4, "pk_steel_grey")
    return True


def drum(m, row):
    """A winding drum: cable wound on a barrel between two flanges, on two stands."""
    c, s, *_ = _b(row)
    x, P = _along(row)
    L, r = max(s[0], s[2]), min(s[1], min(s[0], s[2])) / 2 - 0.02
    paint, y = _paint(row), c[1] - s[1] / 2 + r + 0.02 + max(0.0, s[1] - 2 * r - 0.04)
    for e in (-1, 1):
        tube(m, P(e * (L / 2 - 0.5), y, 0), P(e * (L / 2 - 0.22), y, 0), r, paint, sides=14)
        for b in (-1, 1):
            rod(m, P(e * (L / 2 - 0.12), c[1] - s[1] / 2, b * r * 0.8), P(e * (L / 2 - 0.12), y, 0), 0.2, 0.36, "pk_steel_grey")
    tube(m, P(-L / 2 + 0.45, y, 0), P(L / 2 - 0.45, y, 0), r * 0.8, "pk_rubber", sides=14, caps=(False, False))
    k = -L / 2 + 0.8
    while k < L / 2 - 0.7:                                                    # the lay of the cable
        tube(m, P(k, y, 0), P(k + 0.14, y, 0), r * 0.84, "pk_iron", sides=14)
        k += 0.42
    tube(m, P(-L / 2, y, 0), P(L / 2, y, 0), 0.16, "pk_brass", sides=8)
    return True


def engine(m, row):
    """A driving engine: a finned casing on feet, a round end bell, pipes over the top."""
    c, s, *_ = _b(row)
    x, P = _along(row)
    L, W, y0 = max(s[0], s[2]), min(s[0], s[2]), c[1] - s[1] / 2
    H, paint = s[1], _paint(row)
    dims = (lambda a, y, b: (a, y, b)) if x else (lambda a, y, b: (b, y, a))
    m.box(P(0, y0 + 0.09, 0), dims(L, 0.18, W), mat("pk_iron"))
    m.box(P(-L * 0.05, y0 + 0.18 + H * 0.31, 0), dims(L * 0.8, H * 0.62, W * 0.86), mat(paint))
    k = -L * 0.4
    while k < L * 0.3:
        m.box(P(k, y0 + 0.2 + H * 0.33, 0), dims(0.08, H * 0.6, W * 0.96), mat("pk_steel_grey"))
        k += 0.3
    tube(m, P(L * 0.35, y0 + H * 0.45, 0), P(L * 0.49, y0 + H * 0.45, 0), min(W, H) * 0.36, "pk_brass", sides=12)
    m.box(P(-L * 0.1, y0 + H * 0.88, 0), dims(L * 0.4, H * 0.22, W * 0.5), mat("pk_steel_grey"))
    for b in (-0.3, 0.3):
        tube(m, P(-L * 0.42, y0 + H * 0.86, b * W), P(L * 0.3, y0 + H * 0.86, b * W), min(0.09, H * 0.08), "pk_brass", sides=6)
    return True


def generator(m, row):
    """A big round generator on a skid, its box of gauges on the end."""
    c, s, *_ = _b(row)
    x, P = _along(row)
    L, W, y0, H = max(s[0], s[2]), min(s[0], s[2]), c[1] - s[1] / 2, s[1]
    dims = (lambda a, y, b: (a, y, b)) if x else (lambda a, y, b: (b, y, a))
    r = min(W, H - 0.3) / 2 - 0.03
    m.box(P(0, y0 + 0.15, 0), dims(L, 0.3, W), mat("pk_iron"))
    tube(m, P(-L * 0.46, y0 + 0.3 + r, 0), P(L * 0.24, y0 + 0.3 + r, 0), r, _paint(row), sides=14)
    for a in (-0.4, -0.12, 0.16):
        tube(m, P(L * a - 0.09, y0 + 0.3 + r, 0), P(L * a + 0.09, y0 + 0.3 + r, 0), r + 0.03, "pk_steel_grey", sides=14)
    m.box(P(L * 0.36, y0 + 0.3 + (H - 0.34) / 2, 0), dims(L * 0.26, H - 0.34, W * 0.8), _panel(row, "pk_steel_grey"))
    return True


def _panel(row, body):
    """A cabinet's face: a dark kick, vented doors, a row of dials at eye height."""
    def st(n, mid, q):
        if abs(n[1]) > 0.7:
            return body
        h = max(p[1] for p in q) - min(p[1] for p in q)
        if h < 1.2:
            return body
        return [(0.0, 1e3, 0.0, 0.12, "pk_iron"), (0.0, 1e3, 0.12, h * 0.62, body), (0.0, 1e3, h * 0.62, h * 0.66, "pk_iron"),
                (0.0, 1e3, h * 0.66, h * 0.8, "pk_grille"), (0.0, 1e3, h * 0.8, h, body)]
    return st


def switchgear(m, row):
    """A row of switch cabinets a metre wide: seams, vents, handles, a lamp on each."""
    c, s, *_ = _b(row)
    x, P = _along(row)
    L, W, y0, H = max(s[0], s[2]), min(s[0], s[2]), c[1] - s[1] / 2, s[1]
    dims = (lambda a, y, b: (a, y, b)) if x else (lambda a, y, b: (b, y, a))
    n = max(1, round(L / 1.0))
    w = L / n
    for k in range(n):
        a = -L / 2 + w * (k + 0.5)
        m.box(P(a, c[1], 0), dims(w - 0.05, H, W - 0.06), _panel(row, "pk_steel_teal" if k % 3 == 1 else "pk_steel_grey"))
        for e in (-1, 1):
            m.box(P(a + w * 0.3, y0 + H * 0.45, e * (W / 2 - 0.015)), dims(0.05, 0.26, 0.03), mat("pk_brass"), cull=False)
            m.box(P(a - w * 0.25, y0 + H * 0.88, e * (W / 2 - 0.015)), dims(0.1, 0.1, 0.03),
                  mat("pk_steel_red" if (k + e) % 2 else "pk_cloth_yellow"), cull=False)
    return True


def boiler(m, row):
    """An upright riveted boiler to the ceiling: iron bands, a fire door, a brass gauge."""
    c, s, x0, x1, y0, y1, z0, z1 = _b(row)
    r = min(s[0], s[2]) / 2 - 0.02
    tube(m, (c[0], y0, c[2]), (c[0], y0 + 0.5, c[2]), r, "pk_iron", sides=14)
    tube(m, (c[0], y0 + 0.5, c[2]), (c[0], y1 - 1.5, c[2]), r - 0.12, _paint(row), sides=14, caps=(False, False))
    tube(m, (c[0], y1 - 1.5, c[2]), (c[0], y1 - 0.8, c[2]), r - 0.12, _paint(row), sides=14, r1=r * 0.4, caps=(False, False))
    tube(m, (c[0], y1 - 0.8, c[2]), (c[0], y1, c[2]), r * 0.4, "pk_iron", sides=10)
    y = y0 + 1.6
    while y < y1 - 1.5:
        tube(m, (c[0], y, c[2]), (c[0], y + 0.16, c[2]), r - 0.03, "pk_steel_grey", sides=14)
        y += 1.3
    for e in (-1, 1):
        m.box((c[0], y0 + 1.05, c[2] + e * (r - 0.12)), (0.9, 0.7, 0.2), mat("pk_iron"), cull=False)
        tube(m, (c[0] + 0.5, y0 + 2.3, c[2] + e * (r - 0.3)), (c[0] + 0.5, y0 + 2.3, c[2] + e * (r - 0.04)), 0.16, "pk_brass", sides=10)
    return True


def pump(m, row):
    """Two round pumps on a bed with their pipes joined over the top."""
    c, s, *_ = _b(row)
    x, P = _along(row)
    L, W, y0, H = max(s[0], s[2]), min(s[0], s[2]), c[1] - s[1] / 2, s[1]
    dims = (lambda a, y, b: (a, y, b)) if x else (lambda a, y, b: (b, y, a))
    paint = _paint(row)
    m.box(P(0, y0 + 0.2, 0), dims(L, 0.4, W), mat("pk_conc_dark"))
    r = min(W * 0.48, L * 0.23)
    for a in (-L * 0.25, L * 0.25):
        tube(m, P(a, y0 + 0.4, 0), P(a, y0 + 0.4 + (H - 0.4) * 0.62, 0), r, paint, sides=12)
        tube(m, P(a, y0 + 0.4 + (H - 0.4) * 0.62, 0), P(a, y0 + 0.4 + (H - 0.4) * 0.8, 0), r, paint, sides=12, r1=r * 0.45)
        tube(m, P(a, y0 + 1.0, 0), P(a, y0 + H - 0.2, 0), 0.2, "pk_steel_grey", sides=8)
        tube(m, P(a, y0 + 0.75, -W / 2 + 0.01), P(a, y0 + 0.75, W / 2 - 0.01), 0.22, "pk_brass", sides=8)
    tube(m, P(-L * 0.42, y0 + H - 0.21, 0), P(L * 0.42, y0 + H - 0.21, 0), 0.2, "pk_steel_grey", sides=8)
    return True


def lockers(m, row):
    """A bank of steel lockers, doors on both long sides."""
    c, s, *_ = _b(row)
    x, P = _along(row)
    L, W, y0, H = max(s[0], s[2]), min(s[0], s[2]), c[1] - s[1] / 2, s[1]
    dims = (lambda a, y, b: (a, y, b)) if x else (lambda a, y, b: (b, y, a))
    m.box(P(0, y0 + 0.05, 0), dims(L, 0.1, W - 0.1), mat("pk_iron"))
    m.box(P(0, y0 + 0.1 + (H - 0.1) / 2, 0), dims(L, H - 0.1, W - 0.06), mat("pk_steel_grey"))
    n = max(1, round(L / 0.4))
    w = L / n
    for k in range(n):
        for e in (-1, 1):
            a = -L / 2 + w * (k + 0.5)
            m.box(P(a, y0 + 0.12 + (H - 0.2) / 2, e * (W / 2 - 0.018)), dims(w - 0.05, H - 0.24, 0.036),
                  mat("pk_steel_teal" if (k * 7 + (e > 0) * 3) % 5 else "pk_steel_yellow"), cull=False)
    return True


CLOTH = ("pk_cloth_red", "pk_cloth_yellow", "pk_cloth_teal", "pk_cloth_purple", "pk_cloth_blue", "pk_cloth_cream")


def costume_rail(m, row):
    """A long rail of costumes, shoulder to shoulder (nothing to see through), on a wheeled frame."""
    c, s, *_ = _b(row)
    x, P = _along(row)
    L, W, y0, H = max(s[0], s[2]), min(s[0], s[2]), c[1] - s[1] / 2, s[1]
    dims = (lambda a, y, b: (a, y, b)) if x else (lambda a, y, b: (b, y, a))
    rng = random.Random(round(c[0] * 7 + c[2] * 13))
    for e in (-1, 1):
        for b in (-1, 1):
            rod(m, P(e * (L / 2 - 0.05), y0, b * (W / 2 - 0.08)), P(e * (L / 2 - 0.05), y0 + H - 0.05, 0), 0.06, 0.06, "pk_iron")
    rod(m, P(-L / 2, y0 + H - 0.05, 0), P(L / 2, y0 + H - 0.05, 0), 0.07, 0.07, "pk_steel_grey")
    m.box(P(0, y0 + 0.12, 0), dims(L - 0.1, 0.06, W - 0.1), mat("pk_iron"))
    a = -L / 2 + 0.12
    while a < L / 2 - 0.2:
        w = min(rng.uniform(0.2, 0.42), L / 2 - 0.1 - a)
        low, cl = rng.uniform(0.2, 0.55), rng.choice(CLOTH)
        m.box(P(a + w / 2, y0 + (low + H - 0.16) / 2, 0), dims(w - 0.01, H - 0.16 - low, W - rng.uniform(0.02, 0.2)), mat(cl))
        m.box(P(a + w / 2, y0 + H - 0.14, 0), dims(w * 0.7, 0.1, W * 0.5), mat(rng.choice(CLOTH)))
        a += w
    return True


def column(m, row):
    """A steel stanchion: an I section on a foot plate."""
    c, s, x0, x1, y0, y1, z0, z1 = _b(row)
    _slab(m, x0, x1, y0, y0 + 0.1, z0, z1, "pk_iron")
    _slab(m, x0, x1, y1 - 0.12, y1, z0, z1, "pk_iron")
    for e in (-1, 1):
        m.box((c[0] + e * (s[0] / 2 - 0.05), c[1], c[2]), (0.1, s[1] - 0.22, s[2]), mat("pk_steel_red"))
    m.box((c[0], c[1], c[2]), (s[0] - 0.2, s[1] - 0.22, s[2] * 0.5), mat("pk_steel_red"))
    return True


def pillar(m, row):
    """A concrete pillar with a warning band where the trolleys knock it."""
    h = row["size"][1]
    m.box(row["pos"], row["size"], lambda n, mid, q: None if abs(n[1]) > 0.7 else
          [(0.0, 1e3, 0.0, 0.9, "pk_conc_dark"), (0.0, 1e3, 0.9, 1.15, "pk_line_yellow"), (0.0, 1e3, 1.15, h, "pk_concrete")])
    return True


def catwalk(m, row):
    m.box(row["pos"], row["size"], lambda n, mid, q: "pk_deck_steel" if n[1] > 0.7 else
          ("pk_steel_grey" if n[1] < -0.7 else "pk_steel_yellow"))
    return True


def catwalk_rail(m, row):
    railing(m, row)
    return True


def stair_side(m, row):
    m.box(row["pos"], row["size"], lambda n, mid, q: "pk_steel_yellow" if abs(n[1]) > 0.5 else "pk_steel_grey",
          yaw=row["yaw"], pitch=row["pitch"])
    return True


STYLES = {
    "works_plinth": plinth, "works_flywheel": flywheel, "works_drum": drum, "works_engine": engine,
    "works_generator": generator, "works_boiler": boiler, "works_pump": pump, "works_switchgear": switchgear,
    "works_lockers": lockers, "works_column": column, "works_pillar": pillar, "costume_rail": costume_rail,
    "catwalk": catwalk, "catwalk_rail": catwalk_rail, "stair_side": stair_side,
}
