"""The Drop Tower (map 3 art step 2, set-piece): the park's tallest ride and Volt's lookout, seen from everywhere.

A panelled steel column (faded white panels on a concrete plinth, red corner posts, a red ring girder in every stage),
open decks at 10.5, 21, 31.5 and 42 m on brackets with real rails, stairs inside the core and outside it by turns, four
guide rails outside the decks and the seat carriage stuck on them at 24.5 m (a yellow frame with shoulder-harness seats all round
its outside, footrests under them, rollers on the rails), the hat at 46 m (a red crown with a hipped top, a beacon mast,
a row of bulbs round its fascia and a bulb ceiling over the deck, held by four struts from the core's top), and the
name: a tall DROP ZONE sign on the south and north faces between the decks, boards on the decks' rails and one over the
ground door.

Gray box (tools/gen_park.py drop_tower()) unchanged: everything here is drawn on or over its boxes; parts proud of a
box in reach of the ground or a deck stay within 0.15 m of it.
"""
import math
import os
import sys

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import bake_light                        # noqa: E402
import park_kit as K                     # noqa: E402
import park_rides as R                   # noqa: E402
import park_works                        # noqa: E402
from park_rides import rod, tube, mat, sign, railing, blob   # noqa: E402

K.KIT["pk_drop_core"] = K.steel("8a8577", panel=16)

CORE = (4.15, 7.15)          # the core's outside half sizes (x, z): walls centred on +-4.0 / +-7.0, 0.3 thick
TOP = 45.45
UNDERGROUND = True             # (its stairs go on down to The Works: make_park.py lamplight)
DECK = 42.0
DECKS = (10.5, 21.0, 31.5, 42.0)


def _mp():
    import make_park as MP
    return MP


def core_wall(m, row):
    MP = _mp()
    base = MP.wall_style(m, row)

    def st(n, mid, corners):
        got = base(n, mid, corners)
        if got == "pk_steel_blue":
            yb = min(p[1] for p in corners)
            h = MP.face_height(corners)
            out = []
            if yb < 0.6:
                out.append((0.0, 1e9, 0.0, 0.6 - yb, "pk_conc_dark"))
            out.append((0.0, 1e9, max(0.0, 0.6 - yb), h, "pk_drop_core"))
            return out
        return got
    m.box(row["pos"], row["size"], st)
    return True


def deck_row(m, row):
    m.box(row["pos"], row["size"], lambda n, mid, q: "pk_deck_steel" if n[1] > 0.7 else
          ("pk_steel_grey" if n[1] < -0.7 else "pk_ride_red"))
    return True


def rail_row(m, row):
    railing(m, row)
    return True


def seat_ring(m, row):
    m.box(row["pos"], row["size"], lambda n, mid, q: "pk_ride_yellow")
    return True


def hat(m, row):
    return True          # (drawn whole in details)


def drop_base(m, row):
    MP = _mp()
    m.box(row["pos"], row["size"], MP.per_face("pk_coping", "pk_brick"))
    return True


def guide_rail(m, row):
    """A guide rail outside the decks: an I section the carriage's rollers run on."""
    c, s = row["pos"], row["size"]
    x = abs(c[0]) > abs(c[2])                    # (east / west: the flanges face along x)
    for e in (-1, 1):
        m.box((c[0] + (e * (s[0] / 2 - 0.05) if x else 0), c[1], c[2] + (0 if x else e * (s[2] / 2 - 0.05))),
              (0.1, s[1], s[2]) if x else (s[0], s[1], 0.1), mat("pk_ride_red"))
    m.box(c, (s[0] - 0.2, s[1], 0.14) if x else (0.14, s[1], s[2] - 0.2), mat("pk_steel_grey"))
    return True


def seat_deck(m, row):
    m.box(row["pos"], row["size"], lambda n, mid, q: "pk_deck_steel" if n[1] > 0.7 else ("pk_steel_grey" if n[1] < -0.7 else "pk_ride_yellow"))
    return True


def lounge_wall(m, row):
    m.box(row["pos"], row["size"], lambda n, mid, q: "pk_deck_steel" if n[1] > 0.7 else "pk_ride_red")
    return True


STYLES = dict(park_works.STYLES)
STYLES |= {"guide_rail": guide_rail, "deck": deck_row, "rail": rail_row, "seat_ring": seat_ring, "seat_deck": seat_deck, "lounge_wall": lounge_wall,
           "platform": deck_row, "drop_hat": hat, "drop_base": drop_base}


def _wall_hook(m, row):
    if row.get("group") == "stairwell" and row.get("kind") == "wall":
        return core_wall(m, row)
    return False


STYLES["wall"] = _wall_hook


# ------------------------------------------------------------------------------------------------ details
def columns(m):
    """Red corner posts the full height (8-sided, set into the corner so they stand at most 0.14 m off the walls
    and never reach into the stairwell)."""
    cx, cz = CORE
    for sx in (-1, 1):
        for sz in (-1, 1):
            p = (sx * (cx - 0.09), 0.0, sz * (cz - 0.09))
            tube(m, (p[0], 0.0, p[2]), (p[0], TOP + 0.35, p[2]), 0.12, "pk_ride_red", sides=8)
            blob(m, (p[0], TOP + 0.45, p[2]), 0.14, "pk_ride_red")


def faces():
    """(normal, centre on the face plane, along unit, half width) of the core's four outside faces."""
    cx, cz = CORE
    return [((1, 0, 0), (cx, 0, 0), (0, 0, 1), cz), ((-1, 0, 0), (-cx, 0, 0), (0, 0, 1), cz),
            ((0, 0, 1), (0, 0, cz), (1, 0, 0), cx), ((0, 0, -1), (0, 0, -cz), (1, 0, 0), cx)]


def girders(m):
    """A ring girder (0.12 proud) round the core in each stage, between the look-outs."""
    for n, c, a, hw in faces():
        for y in (6.6, 17.1, 27.6, 38.1):
            m.box((c[0] + n[0] * 0.06, y, c[2] + n[2] * 0.06),
                  (0.12, 0.4, 2 * hw - 0.5) if n[0] else (2 * hw - 0.5, 0.4, 0.12), mat("pk_ride_red"))


def carriage(m):
    """Seats all round the stuck carriage (the seat ring, a walkway behind it at 24.5 m): back, pan, shoulder harness, footrest."""
    y0 = 24.32
    ox, oz = 9.3, 12.0         # the ring's outside
    sides = [((1, 0, 0), ox, (0, 0, 1), oz), ((-1, 0, 0), ox, (0, 0, 1), oz),
             ((0, 0, 1), oz, (1, 0, 0), ox), ((0, 0, -1), oz, (1, 0, 0), ox)]
    for n, at, a, hw in sides:
        count = int((2 * hw - 0.6) / 1.3)
        for k in range(count):
            o = -hw + 0.3 + (k + 0.5) * (2 * hw - 0.6) / count

            def P(out, y, al=0.0):
                return (n[0] * (at + out) + a[0] * (o + al), y0 + y, n[2] * (at + out) + a[2] * (o + al))
            # the seat back on the ring's face, the pan out from it, the harness over the pan, a footrest below
            m.box(P(0.06, 0.75), (0.12, 1.1, 0.56) if n[0] else (0.56, 1.1, 0.12), mat("pk_rubber"))
            m.box(P(0.3, 0.12), (0.44, 0.1, 0.52) if n[0] else (0.52, 0.1, 0.44), mat("pk_rubber"))
            m.box(P(0.25, 0.45), (0.14, 0.62, 0.46) if n[0] else (0.46, 0.62, 0.14), mat("pk_ride_yellow"))
            tube(m, P(0.12, 1.25), P(0.25, 0.8), 0.05, "pk_ride_yellow", sides=6)
            rod(m, P(-0.05, 0.1), P(0.48, -0.45), 0.06, 0.06, "pk_steel_grey")
            m.box(P(0.52, -0.45), (0.12, 0.05, 0.5) if n[0] else (0.5, 0.05, 0.12), mat("pk_steel_grey"))
        # the carriage's top frame: a yellow cap on the ring with a light row; its rollers either side of the rail
        q = (n[0] * (at + 0.02), y0 + 1.32, n[2] * (at + 0.02))
        m.box(q, (0.06, 0.24, 2 * hw) if n[0] else (2 * hw, 0.24, 0.06), mat("pk_bulbs"))
        inner = at - (1.7 if n[0] else 1.5)
        for e in (-0.32, 0.32):
            for y in (-0.25,):
                m.box((n[0] * (inner - 0.1) + a[0] * e, y0 + y, n[2] * (inner - 0.1) + a[2] * e), (0.24, 0.3, 0.24), mat("pk_iron"))


def deck_brackets(m):
    """Bearers under each deck (from the core out to its edge, against the slab) and its ties to the guide rails."""
    for y in DECKS:
        for n, c, a, hw in faces():
            out = 3.85 if y == DECK else (3.45 if n[0] else 3.35)
            nb = 3 if hw > 5 else 2
            for k in range(nb + 1):
                o = -hw + 0.4 + (2 * hw - 0.8) * k / nb
                p0 = (c[0] + a[0] * o, y - 0.4, c[2] + a[2] * o)
                rod(m, p0, (c[0] + n[0] * out + a[0] * o, y - 0.4, c[2] + n[2] * out + a[2] * o), 0.2, 0.3, "pk_ride_red")


def the_hat(m):
    """The crown over the deck: slab 16 x 22 at 46.2 - 46.5, a hipped top, bulbs round it and under it, a beacon."""
    y0, y1 = 46.2, 46.5
    hx, hz = 8.0, 11.0

    def side(n, mid, q):
        if n[1] > 0.7:
            return "pk_roof_red"
        if n[1] < -0.7:
            return "pk_bulb_ceiling"
        return "pk_ride_red"
    m.box((0.0, (y0 + y1) / 2, 0.0), (2 * hx, y1 - y0, 2 * hz), side, cull=False)
    # a band of bulbs on the fascia, 0.3 m under the slab (a deeper fascia)
    for n, c, a, hw in ((( 1, 0, 0), (hx, 0, 0), (0, 0, 1), hz), ((-1, 0, 0), (-hx, 0, 0), (0, 0, 1), hz),
                        ((0, 0, 1), (0, 0, hz), (1, 0, 0), hx), ((0, 0, -1), (0, 0, -hz), (1, 0, 0), hx)):
        q = (c[0] - n[0] * 0.03, y0 - 0.25, c[2] - n[2] * 0.03)
        m.box(q, (0.06, 0.5, 2 * hw) if n[0] else (2 * hw, 0.5, 0.06),
              lambda fn, mid, qq, n=n: "pk_bulbs" if fn[0] * n[0] + fn[2] * n[2] > 0.7 else "pk_ride_red", cull=False)
    # the hipped top: four sloped faces from the slab's edge (0.3 in) to a ridge
    ix, iz, ry = hx - 0.3, hz - 0.3, y1 + 2.2
    ridge = iz - ix
    pts = {"a": (-ix, y1, -iz), "b": (ix, y1, -iz), "c": (ix, y1, iz), "d": (-ix, y1, iz),
           "r0": (0.0, ry, -ridge), "r1": (0.0, ry, ridge)}
    uv = m.uv()
    alt = ("pk_canopy_red", "pk_canopy_cream")
    for i, (poly, nn) in enumerate(((["a", "b", "r0"], (0, ix, -2.2)), (["b", "c", "r1", "r0"], (2.2, ix, 0)),
                                    (["c", "d", "r1"], (0, ix, 2.2)), (["d", "a", "r0", "r1"], (-2.2, ix, 0)))):
        m.b.poly([pts[k] for k in poly], R.norm(nn), alt[i % 2], uv)
    # the beacon mast on the ridge
    tube(m, (0.0, ry - 0.1, 0.0), (0.0, ry + 2.4, 0.0), 0.12, "pk_steel_grey", sides=6)
    blob(m, (0.0, ry + 2.6, 0.0), 0.28, "pk_steel_red")
    rod(m, (0.0, ry + 0.05, -ridge), (0.0, ry + 0.05, ridge), 0.12, 0.12, "pk_steel_grey")   # the ridge cap
    for zz in (-ridge, ridge):
        tube(m, (0.0, ry - 0.1, zz), (0.0, ry + 0.9, zz), 0.07, "pk_steel_grey", sides=6)
        blob(m, (0.0, ry + 1.0, zz), 0.16, "pk_steel_red")
    # four struts from the core's top corners out to the hat
    cx, cz = CORE
    for sx in (-1, 1):
        for sz in (-1, 1):
            rod(m, (sx * (cx - 0.2), 44.6, sz * (cz - 0.2)), (sx * (hx - 1.2), y0 - 0.1, sz * (hz - 1.2)), 0.25, 0.25,
                "pk_ride_red")


def signs(m):
    # the tall DROP ZONE up the narrow faces, a board a stage (south looks over the park, north over the backlot)
    cell, rect, (pw, ph) = R.SIGN_RECTS["drop_tall"]
    for sz in (1, -1):
        for y in (13.6, 24.1):
            w = 1.1
            h = w * ph / pw
            sign(m, "drop_tall", (0.0, y + h / 2, sz * (CORE[1] + 0.13)), (0, 0, sz), w, depth=0.12, back="pk_ride_red")
        for y in (21.0, 31.5):                      # and across the decks' own rails
            sign(m, "drop", (4.0, y + 0.55, sz * 10.53), (0, 0, sz), 4.4, depth=0.06, back="pk_ride_red")
    # over the ground door (west face, z -6.6 .. -4.4, 2.4 m high)
    sign(m, "drop", (-(CORE[0] + 0.05), 2.82, -4.9), (-1, 0, 0), 4.4, depth=0.1, back="pk_ride_red")


# (0.42.0, owner: the tower's rooms were too dark) Bulkhead lamps on the walls of every room in the core. No real
# lights (nothing to draw for them): their light is baked, the sky fill as for any lamp (make_park.py lamplight) plus a
# warm glow of their own in the vertex colour's alpha (after_bake), which kit_atlas.gdshader adds on top.
INX, INZ = CORE[0] - 0.3, CORE[1] - 0.3               # the core's inside walls
# (floor, ceiling of what the lamps light: the whole shaft over a room with flights in it, lamps as (wall, along, height))
ROOMS = (
    (0.0, 10.4, (("E", -3.5, 2.9), ("E", 3.0, 2.9), ("N", -2.0, 6.1), ("S", -2.0, 9.7))),     # ground, its landings
    (10.5, 20.9, (("E", 0.3, 2.9), ("E", 4.5, 2.9), ("N", -1.0, 2.9), ("W", -3.5, 6.5), ("W", 3.5, 6.5))),   # winch hall
    (21.0, 31.4, (("E", -3.5, 2.9), ("E", 3.5, 2.9), ("N", -2.0, 6.1), ("S", -2.0, 9.7))),    # the balcony's
    (31.5, 35.2, (("E", -5.2, 2.9), ("E", 5.2, 2.9), ("W", -4.8, 2.9), ("W", 4.8, 2.9))),     # the ride controls
    (42.0, 45.4, (("E", -3.5, 2.7), ("E", 3.5, 2.7), ("W", -3.5, 2.7), ("W", 3.5, 2.7))),     # the top
)
INTO = {"E": (-1, 0), "W": (1, 0), "N": (0, 1), "S": (0, -1)}
GLOW_CELL = 1.2            # the rooms' faces are cut this small, so the glow falls off smoothly
GLOW_REACH = 3.0           # metres: a lamp's glow is half what it was on the lamp by here
GLOW_MOST = 0.7


def _lamp_at(floor, wall, along, up, out):
    """A point `out` from the wall at a lamp."""
    n = INTO[wall]
    x = -n[0] * INX + n[0] * out if n[0] else along
    z = -n[1] * INZ + n[1] * out if n[1] else along
    return (x, floor + up, z)


def room_lamps(m):
    for floor, ceil, lamps in ROOMS:
        for wall, along, up in lamps:
            ew = INTO[wall][0] != 0
            m.box(_lamp_at(floor, wall, along, up, 0.04), (0.08, 0.3, 0.56) if ew else (0.56, 0.3, 0.08), mat("pk_iron"))
            m.box(_lamp_at(floor, wall, along, up, 0.1), (0.06, 0.18, 0.42) if ew else (0.42, 0.18, 0.06),
                  lambda fn, mid, q: "pk_lamp_lens", cull=False)
            bake_light.LAMPS.append((0.3 - INX, floor, 0.3 - INZ, INX - 0.3, ceil, INZ - 0.3,
                                     _lamp_at(floor, wall, along, up, 0.7), 0.55))


def _glow(p, n):
    """How much lamp glow a point facing `n` gets."""
    q = (p[0] + n[0] * 0.05, p[1] + n[1] * 0.05, p[2] + n[2] * 0.05)      # (which side of a floor it looks to)
    got = 0.0
    for floor, ceil, lamps in ROOMS:
        if not floor - 0.02 < q[1] < ceil:
            continue
        for wall, along, up in lamps:
            d = [a - b for a, b in zip(_lamp_at(floor, wall, along, up, 0.7), p)]
            r = math.sqrt(sum(v * v for v in d)) + 1e-6
            facing = max(0.0, sum(a * b for a, b in zip(d, n)) / r)
            got += (0.25 + 0.75 * facing) / (1.0 + (r / GLOW_REACH) ** 2)
    return min(GLOW_MOST, 0.55 * got)


def after_bake(m):
    b = m.b
    groups = list(getattr(b, "groups", None) or [None] * len(b.faces))
    verts, faces, uvs, mats, normals, colors, gs = [], [], [], [], [], [], []
    for face, uv, mt, n, cs, g in zip(b.faces, b.uvs, b.mats, b.normals, b.colors, groups):
        pts = [b.verts[i] for i in face]
        lens = b.mat_names[mt] == "pk_lamp_lens"
        # (the floors run under the walls, to 4 x 7; the walls' outside faces, at 4.15 x 7.15, stay dark)
        inside = all(abs(p[0]) <= CORE[0] - 0.1 and abs(p[2]) <= CORE[1] - 0.1 for p in pts) and max(p[1] for p in pts) > -0.1
        pieces = [(pts, uv, cs)]
        if inside and not lens and len(pts) == 4:
            was = bake_light.CELL
            bake_light.CELL = GLOW_CELL
            pieces = [(q, t, c) for (q, t), (_q, c) in zip(bake_light._split(pts, uv), bake_light._split(pts, cs))]
            bake_light.CELL = was
        for q, t, c in pieces:
            base = len(verts)
            verts += q
            faces.append(list(range(base, base + len(q))))
            uvs.append(t)
            mats.append(mt)
            normals.append(n)
            gs.append(g)
            colors.append([tuple(col[:3]) + (1.0 - (1.0 if lens else _glow(p, n) if inside else 0.0),)
                           for p, col in zip(q, c)])
    b.verts, b.faces, b.uvs, b.mats, b.normals, b.colors, b.groups = verts, faces, uvs, mats, normals, colors, gs


def details(m):
    room_lamps(m)
    bake_light.LAMPS.extend(((-4.2, -4.2, -7.2, 4.2, 0.2, 7.2, (2.0, -0.6, 0.0), 1.0),      # the bottom landing's lamp
                        (-20.0, -4.2, -20.0, 20.0, -0.9, 20.0, (-7.5, -1.4, 0.0), 1.2),  # the winch room's own (from outside)
                        (-20.0, -4.2, -20.0, 20.0, -0.9, 20.0, (7.5, -1.4, 0.0), 1.2)))
    columns(m)
    girders(m)
    carriage(m)
    deck_brackets(m)
    the_hat(m)
    signs(m)
