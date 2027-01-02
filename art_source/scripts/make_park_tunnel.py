"""The Works under the park (0.40.82; before: one long staff tunnel): cast concrete passages with a painted green dado and
a yellow line, the brick machine hall, tiled staff rooms, the costume store. Every room and passage in the park_tunnel
model whose look starts "works_" gets caged lights on its ceiling, joined by a conduit; passages get a pipe up each
long side, the hall its roof beams and a crane. A board over every door says where it goes. The machines are
park_works.py's.

Local metres: x = u - 143, z = v - 94 (the machine hall's floor -8, everything else -4, every ceiling -1).
"""
import math

import bake_light
import make_park as MP
import park_shops as S
import park_works
from park_shops import Face, solid, rod, SIGN_SIZE
from make_park_gate import sign_on
from make_building import norm, cross, v_sub


def wall(m, row):
    c, s = row["pos"], row["size"]

    def st(n, mid, q):
        if n[1] > 0.7:
            return "pk_concrete"
        if n[1] < -0.7:
            return "pk_frame"
        room = m.room_at(tuple(mid[k] + n[k] * 0.2 for k in range(3)))
        if room is None:
            return "pk_concrete"
        look = room[6]
        if look == "works_staff":
            return MP.room_wall(m, "pk_t_w_tile", room[1], q)
        bands = {"works_hall": ("pk_conc_dark", "pk_plaster_green", "pk_line_yellow", "pk_brick"),
                 "works_costumes": ("pk_conc_dark", "pk_steel_purple", "pk_line_yellow", "pk_plaster"),
                 "works_exit": ("pk_conc_dark", "pk_conc_block", "pk_line_yellow", "pk_concrete")
                 }.get(look, ("pk_conc_dark", "pk_plaster_green", "pk_line_yellow", "pk_concrete"))
        lo = min(p[1] for p in q)
        out = []
        for (y0, y1), name in zip(((0.0, 0.15), (0.15, 1.2), (1.2, 1.3), (1.3, 20.0)), bands):
            a0, a1 = max(0.0, room[1] + y0 - lo), max(0.0, room[1] + y1 - lo)
            if y0 == 0.0:
                a0 = 0.0
            if a1 > a0:
                out.append((0.0, 1e3, a0, a1, name))
        return out
    m.box(c, s, st)
    return True


def cyl_x(m, c, r, w, side_mat, cap_mat, sides=10, caps=True):
    """A cylinder along x centred at c."""
    ring = [(math.cos(2 * math.pi * (k + 0.5) / sides), math.sin(2 * math.pi * (k + 0.5) / sides)) for k in range(sides)]
    x0, x1 = c[0] - w / 2, c[0] + w / 2
    for k in range(sides):
        (u0, v0), (u1, v1) = ring[k], ring[(k + 1) % sides]
        p = [(x0, c[1] + v0 * r, c[2] + u0 * r), (x1, c[1] + v0 * r, c[2] + u0 * r), (x1, c[1] + v1 * r, c[2] + u1 * r),
             (x0, c[1] + v1 * r, c[2] + u1 * r)]
        nn = norm((0.0, (v0 + v1) / 2, (u0 + u1) / 2))
        nc = cross(v_sub(p[1], p[0]), v_sub(p[3], p[0]))
        if nc[1] * nn[1] + nc[2] * nn[2] < 0:
            p = list(reversed(p))
        m.b.poly(p, nn, side_mat, m.uv())
    if caps:
        for x, sg in ((x0, -1.0), (x1, 1.0)):
            pts = [(x, c[1] + v * r, c[2] + u * r) for u, v in ring]
            nc = cross(v_sub(pts[1], pts[0]), v_sub(pts[2], pts[0]))
            if nc[0] * sg < 0:
                pts = list(reversed(pts))
            m.b.poly(pts, (sg, 0.0, 0.0), cap_mat, m.uv())


def cable_drum(m, row):
    c, s = row["pos"], row["size"]
    r = s[1] / 2
    w = s[0]
    for e in (-1, 1):
        cyl_x(m, (c[0] + e * (w / 2 - 0.05), c[1], c[2]), r, 0.1, "pk_planks_dark", "pk_planks", sides=12)
    cyl_x(m, c, r * 0.78, w - 0.2, "pk_rubber", "pk_rubber", sides=12, caps=False)
    cyl_x(m, c, 0.08, w + 0.0, "pk_iron", "pk_iron", sides=6)
    # a loose end of cable hanging down the front to the floor
    rod(m, (c[0] + 0.1, c[1] + r * 0.7, c[2] + r * 0.45), (c[0] + 0.15, c[1] - r + 0.03, c[2] + r * 0.45), 0.05,
        "pk_rubber")
    return True


STYLES = dict(park_works.STYLES, wall=wall, cable_drum=cable_drum)

# Where the doors go: (the wall's axis and line, the middle, the side it faces, the board's foot, sign), layout metres
SIGNS = [
    ("v", 150, 158.5, 1, "lockers"), ("v", 150, 158.5, -1, "hub"), ("u", 146, 141, 1, "works"), ("u", 146, 141, -1, "lockers"),
    ("v", 138, 152, 1, "costumes"), ("u", 130, 142, 1, "works"), ("u", 122, 154.5, 1, "works"), ("u", 122, 154.5, -1, "lockers"),
    ("u", 142, 121, 1, "costumes"), ("u", 142, 121, -1, "lockers"), ("v", 126, 120, -1, "works"), ("v", 126, 120, 1, "costumes"),
    ("v", 168, 84, 1, "works"), ("v", 168, 84, -1, "winches"), ("u", 80, 160, 1, "exit"), ("u", 80, 146, 1, "exit"),
    ("u", 80, 146, -1, "works"), ("u", 80, 160, -1, "works"), ("u", 70, 172, 1, "exit"), ("u", 70, 172, -1, "winches"),
    ("u", 64, 165, 1, "control"), ("v", 170, 55, 1, "control"), ("u", 50, 162, -1, "control"), ("v", 152, 36, 1, "exit"),
    ("u", 42, 134, 1, "exit"), ("v", 148, 71, -1, "pumps"),
    ("v", 168, 104, -1, "count"),
]


def _board(m, axis, at, mid, side, key):
    t = 0.15                                     # (half a wall)
    y = None
    for o in m.openings:                         # over that door's own top
        want = "x" if axis == "u" else "z"
        if o["axis"] == want and abs(o["at"] - (at - (94 if axis == "u" else 143))) < 0.05:
            c = (o["a0"] + o["a1"]) / 2 + (143 if axis == "u" else 94)
            if abs(c - mid) < 0.6 and (key != "pumps" or o["y0"] < -7):
                if at == 80 and (mid == 146) != (o["y0"] < -7):
                    continue
                y = o["y1"] + 0.1
    assert y is not None, (axis, at, mid)
    if key == "count":                           # (over the vault door's collar)
        y += 0.5
    k = S.set_sign("works_" + key)
    w = SIGN_SIZE[k][0] + 0.4
    if axis == "u":
        x, z = mid - 143, at - 94 + side * t
        f = Face(m, (x - w / 2 * side, 0.0, z), (0.0, 0.0, float(side)), w, 0.0)
    else:
        x, z = at - 143 + side * t, mid - 94
        f = Face(m, (x, 0.0, z + w / 2 * side), (float(side), 0.0, 0.0), w, 0.0)
    sign_on(f, k, w / 2, y, 0.0, 0.03, edge="pk_steel_grey")


def _lamp(m, x, y, z, turn):
    """A caged bulkhead light under a ceiling (its lens: a glowing cream)."""
    s = (0.25, 0.12, 0.6) if turn else (0.6, 0.12, 0.25)
    m.box((x, y - 0.06, z), s, lambda n, mid, q: "pk_iron" if n[1] > 0.7 else "pk_lamp_lens", cull=False)
    for d in (-0.2, 0.0, 0.2):
        m.box((x + (0 if turn else d), y - 0.135, z + (d if turn else 0)), (0.3, 0.03, 0.03) if turn else (0.03, 0.03, 0.3),
              solid("pk_iron"), cull=False)


def details(m):
    for x0, y0, z0, x1, y1, z1, look in m.rooms:
        if not look.startswith("works_"):
            continue
        long_z = z1 - z0 > x1 - x0
        L, W = (z1 - z0, x1 - x0) if long_z else (x1 - x0, z1 - z0)

        def P(a, y, b, x0=x0, z0=z0, long_z=long_z):
            return (x0 + b, y, z0 + a) if long_z else (x0 + a, y, z0 + b)
        rows = 1 if W < 7 else max(2, round(W / 8))
        n = max(1, round(L / 7.0))
        for r in range(rows):
            b = W * (r + 0.5) / rows
            rod(m, P(0.2, y1 - 0.03, b + 0.3), P(L - 0.2, y1 - 0.03, b + 0.3), 0.04, "pk_iron")
            for k in range(n):
                p = P(L * (k + 0.5) / n, y1, b)
                hung = 0.7 if y1 - y0 > 5 and look == "works_hall" else 0.3
                bake_light.LAMPS.append((x0, y0, z0, x1, y1, z1, (p[0], y1 - hung, p[2]), 1.5 if hung > 0.5 else 1.0))
                if look == "works_hall" and y1 - y0 > 5:      # (the machine hall: hung a little, wide shades)
                    rod(m, p, (p[0], y1 - 0.5, p[2]), 0.05, "pk_iron")
                    m.box((p[0], y1 - 0.58, p[2]), (0.9, 0.16, 0.9), lambda nn, mid, q: "pk_lamp_lens" if nn[1] < -0.7 else "pk_steel_grey",
                          cull=False)
                else:
                    _lamp(m, *p, long_z)
        if look == "works_passage" and L > 5 and y1 - y0 < 4:      # a pipe up each side, above every door
            for b, rr, name in ((0.3, 0.08, "pk_steel_teal"), (W - 0.28, 0.06, "pk_steel_red")):
                rod(m, P(0.16, y1 - 0.14, b), P(L - 0.16, y1 - 0.14, b), rr * 2, name)
                a = 1.0
                while a < L:
                    q = P(a, y1 - 0.03, b)
                    m.box(q, (0.24, 0.05, 0.06) if long_z else (0.06, 0.05, 0.24), solid("pk_iron"), cull=False)
                    a += 3.0
        if look == "works_hall" and y1 - y0 > 5:                   # roof beams across, a crane rail along the middle
            for k in range(1, 6):
                a = L * k / 6
                rod(m, P(a, y1 - 0.2, 0.15), P(a, y1 - 0.2, W - 0.15), 0.36, "pk_steel_red")
    for axis, at, mid, side, key in SIGNS:
        _board(m, axis, at, mid, side, key)
    # the exit hall's shutter in the west wall (u 124), behind the way out
    x = 124 - 143 + 0.15
    m.box((x + 0.03, -2.7, 30 - 94), (0.06, 2.6, 4.4), lambda n, mid, q: "pk_shutter_yellow" if n[0] > 0.7 else "pk_steel_grey",
          cull=False)
    f = Face(m, (x, 0.0, 30 - 94 + 1.2), (1.0, 0.0, 0.0), 2.4, 0.0)
    sign_on(f, S.set_sign("works_exit"), 1.2, -1.36, 0.0, 0.05, edge="pk_steel_grey")
