"""The staff tunnel's set-pieces (park art step 2, agent D): cast concrete walls with a painted green dado and a
yellow line, a cable tray on brackets along the west wall and two pipes along the east wall (both 2.4 m and more above
the floor: out of reach), caged bulkhead lights on the ceiling every 8 m with their conduit, cable drums (two plank
flanges on a core wound with cable, an axle), TUNNEL A / STAFF ONLY / EXIT boards on the walls.

Local metres: x = u - 143, z = v - 94 (floor top -4.0, ceiling -1.0).
"""
import math

import park_shops as S
from park_shops import Face, solid, rod, SIGN_SIZE
from make_park_gate import sign_on
from make_building import norm, cross, v_sub

FLOOR, CEIL = -4.0, -1.0


def wall(m, row):
    c, s = row["pos"], row["size"]

    def st(n, mid, q):
        if abs(n[1]) > 0.7:
            return "pk_concrete"
        w = s[2] if abs(n[0]) > 0.7 else s[0]
        return [(0.0, w, 0.0, 0.15, "pk_conc_dark"), (0.0, w, 0.15, 1.2, "pk_plaster_green"),
                (0.0, w, 1.2, 1.3, "pk_line_yellow"), (0.0, w, 1.3, s[1], "pk_concrete")]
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


STYLES = {"wall": wall, "cable_drum": cable_drum}


def details(m):
    # ---- the long north-south leg: x 3.15 .. 6.85, z -62 .. 62.5
    z0, z1 = -61.8, 62.3
    yt = FLOOR + 2.4
    # the cable tray on the west wall: a channel 35 cm wide with cables in it, a bracket every 2 m
    m.box((3.15 + 0.18, yt, (z0 + z1) / 2), (0.34, 0.03, z1 - z0), solid("pk_steel_grey"), cull=False)
    m.box((3.15 + 0.34, yt + 0.06, (z0 + z1) / 2), (0.02, 0.12, z1 - z0), solid("pk_steel_grey"), cull=False)
    for k, (dx, mat) in enumerate(((0.08, "pk_rubber"), (0.16, "pk_steel_red"), (0.24, "pk_rubber"))):
        rod(m, (3.15 + dx, yt + 0.045, z0), (3.15 + dx, yt + 0.045, z1), 0.05, mat)
    z = z0 + 0.5
    while z < z1:
        m.box((3.15 + 0.18, yt - 0.04, z), (0.36, 0.05, 0.05), solid("pk_iron"), cull=False)
        rod(m, (3.16, yt - 0.2, z), (3.15 + 0.3, yt - 0.04, z), 0.04, "pk_iron")
        z += 2.0
    # two pipes along the east wall on saddle clips
    for y, rr in ((FLOOR + 2.55, 0.08), (FLOOR + 2.8, 0.06)):
        rod(m, (6.85 - 0.12, y, z0), (6.85 - 0.12, y, z1), rr * 2, "pk_steel_teal" if rr > 0.07 else "pk_steel_grey")
        z = z0 + 1.0
        while z < z1:
            m.box((6.85 - 0.06, y, z), (0.12, 0.05, 0.05), solid("pk_iron"), cull=False)
            z += 3.0
    # lights: a caged bulkhead on the ceiling every 8 m, a conduit joining them
    rod(m, (5.6, CEIL - 0.03, z0), (5.6, CEIL - 0.03, z1), 0.04, "pk_iron")
    z = z0 + 2.0
    while z < z1:
        m.box((5.0, CEIL - 0.06, z), (0.5, 0.12, 0.25), lambda n, mid, q: "pk_cloth_cream" if n[1] < -0.7 else "pk_iron",
              cull=False)
        for dx in (-0.2, 0.0, 0.2):
            m.box((5.0 + dx, CEIL - 0.14, z), (0.03, 0.04, 0.3), solid("pk_iron"), cull=False)
        rod(m, (5.25, CEIL - 0.03, z), (5.6, CEIL - 0.03, z), 0.04, "pk_iron")
        z += 8.0
    # ---- boards: TUNNEL A on both walls every 30 m, STAFF ONLY at the east (stair hut) end, EXIT at the west end
    west = Face(m, (3.15, 0.0, z1), (1.0, 0.0, 0.0), z1 - z0, 0.0)       # (x 3.15 faces +x; a runs along -z)
    east = Face(m, (6.85, 0.0, z0), (-1.0, 0.0, 0.0), z1 - z0, 0.0)      # (a runs along +z)
    ka = S.set_sign("tunnel_a")
    for zc in (-45.0, -15.0, 15.0, 45.0):
        sign_on(west, ka, z1 - zc, FLOOR + 1.55, 0.0, 0.03)
        sign_on(east, ka, zc - z0, FLOOR + 1.55, 0.0, 0.03)
    ks = S.set_sign("tunnel_staff")
    sign_on(east, ks, 60.0 - z0, FLOOR + 1.55, 0.0, 0.03)
    sign_on(west, ks, z1 - 58.0, FLOOR + 1.55, 0.0, 0.03)
    ke = S.set_sign("tunnel_exit")
    # EXIT: on the west leg's north wall (z -62, facing -z) by the corner, pointing the way to the extract
    nw = Face(m, (-17.0 + 20.0 - 0.0, 0.0, -62.15), (0.0, 0.0, -1.0), 20.0, 0.0)
    sign_on(nw, ke, 3.0, FLOOR + 2.05, 0.0, 0.03, edge="pk_steel_grey")
    sign_on(west, ke, z1 - (-55.0), FLOOR + 2.05, 0.0, 0.03, edge="pk_steel_grey")
