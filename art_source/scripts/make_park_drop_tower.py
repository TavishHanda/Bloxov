"""The Drop Tower (map 3 art step 2, set-piece): the park's tallest ride and Volt's lookout, seen from everywhere.

A panelled steel column (faded white panels on a concrete plinth, red corner posts, red ring girders every 7 m, two
carriage rails up each face with copper brake fins at the foot), the seat carriage parked at 29 m (a yellow frame
with shoulder-harness seats all round its outside, footrests under them), the deck at 42 m on brackets with real
rails (panel, posts, kick plate, round top rail), the hat at 46 m (a red crown with a hipped top, a beacon mast,
a row of bulbs round its fascia and a bulb ceiling over the deck, held by four struts from the core's top), and the
name: a tall DROP ZONE sign up the south and north faces and one over the ground door.

Gray box (tools/gen_park.py drop_tower()) unchanged: everything here is drawn on or over its boxes; parts proud of a
box in reach of the ground, the balcony (21 m) or the deck (42 m) stay within 0.15 m of it.
"""
import math
import os
import sys

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import park_kit as K                     # noqa: E402
import park_rides as R                   # noqa: E402
from park_rides import rod, tube, mat, sign, railing, blob   # noqa: E402

K.KIT["pk_drop_core"] = K.steel("8a8577", panel=16)

CORE = (4.15, 7.15)          # the core's outside half sizes (x, z): walls centred on +-4.0 / +-7.0, 0.3 thick
TOP = 45.45
DECK = 42.0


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


STYLES = {"deck": deck_row, "rail": rail_row, "seat_ring": seat_ring, "drop_hat": hat, "drop_base": drop_base}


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
            p = (sx * (cx - 0.08), 0.0, sz * (cz - 0.08))
            tube(m, (p[0], 0.0, p[2]), (p[0], TOP + 0.35, p[2]), 0.16, "pk_ride_red", sides=8)
            blob(m, (p[0], TOP + 0.45, p[2]), 0.14, "pk_ride_red")


def faces():
    """(normal, centre on the face plane, along unit, half width) of the core's four outside faces."""
    cx, cz = CORE
    return [((1, 0, 0), (cx, 0, 0), (0, 0, 1), cz), ((-1, 0, 0), (-cx, 0, 0), (0, 0, 1), cz),
            ((0, 0, 1), (0, 0, cz), (1, 0, 0), cx), ((0, 0, -1), (0, 0, -cz), (1, 0, 0), cx)]


def girders_and_rails(m):
    for n, c, a, hw in faces():
        # ring girders (0.12 proud) every 7 m from 7 m up, skipping the deck and the core's top
        for y in (7.0, 14.0, 28.0, 35.0):
            if y == 28.0:
                y = 27.6
            p = (c[0] + n[0] * 0.06, y, c[2] + n[2] * 0.06)
            size = (0.12, 0.5, 2 * hw - 0.5) if n[0] else (2 * hw - 0.5, 0.5, 0.12)
            m.box(p, size, mat("pk_ride_red"))
        # the carriage rails: two a face, from 3 m to just under the hat
        offs = (-3.6, 3.6) if hw > 5 else (-2.4, 2.4)
        for o in offs:
            for y0, y1 in ((2.6, 41.6), (44.5, TOP)):
                if n[0] > 0 and o < 0 and y0 < 23.6 < y1:   # (the balcony's door: the rail stops under it)
                    segs = ((y0, 20.6), (23.8, y1))
                else:
                    segs = ((y0, y1),)
                for a0, a1 in segs:
                    q = (c[0] + n[0] * 0.07 + a[0] * o, (a0 + a1) / 2, c[2] + n[2] * 0.07 + a[2] * o)
                    m.box(q, (0.14, a1 - a0, 0.34) if n[0] else (0.34, a1 - a0, 0.14), mat("pk_steel_grey"))


def carriage(m):
    """Seats all round the parked carriage (the seat ring, 29 - 30.2 m): back, pan, shoulder harness, footrest."""
    y0, y1 = 29.0, 30.2
    ox, oz = 5.2, 8.2          # the ring's outside
    sides = [((1, 0, 0), ox, (0, 0, 1), oz), ((-1, 0, 0), ox, (0, 0, 1), oz),
             ((0, 0, 1), oz, (1, 0, 0), ox), ((0, 0, -1), oz, (1, 0, 0), ox)]
    for n, at, a, hw in sides:
        count = int((2 * hw - 0.6) / 0.86)
        for k in range(count):
            o = -hw + 0.3 + 0.43 + k * (2 * hw - 0.6) / count

            def P(out, y, al=0.0):
                return (n[0] * (at + out) + a[0] * (o + al), y, n[2] * (at + out) + a[2] * (o + al))
            # the seat back on the ring's face, the pan out from it, the harness over the pan, a footrest below
            m.box(P(0.06, 29.75), (0.12, 1.1, 0.56) if n[0] else (0.56, 1.1, 0.12), mat("pk_rubber"))
            m.box(P(0.3, 29.12), (0.44, 0.1, 0.52) if n[0] else (0.52, 0.1, 0.44), mat("pk_rubber"))
            m.box(P(0.25, 29.45), (0.14, 0.62, 0.46) if n[0] else (0.46, 0.62, 0.14), mat("pk_ride_yellow"))
            tube(m, P(0.12, 30.25), P(0.25, 29.8), 0.05, "pk_ride_yellow", sides=6)
            rod(m, P(-0.05, 29.1), P(0.48, 28.55), 0.06, 0.06, "pk_steel_grey")
            m.box(P(0.52, 28.55), (0.12, 0.05, 0.5) if n[0] else (0.5, 0.05, 0.12), mat("pk_steel_grey"))
    # the carriage's top frame: a yellow cap on the ring with a light row
    for n, at, a, hw in sides:
        q = (n[0] * (at + 0.02), 30.32, n[2] * (at + 0.02))
        m.box(q, (0.06, 0.24, 2 * hw) if n[0] else (2 * hw, 0.24, 0.06), mat("pk_bulbs"))


def deck_brackets(m):
    """Brackets under the deck (from the core 1.5 m down out to its edge) and under the mid balcony."""
    cx, cz = CORE
    for n, c, a, hw in faces():
        out = 4.0 - 0.15
        span = 2 * hw
        nb = 3 if hw > 5 else 2
        for k in range(nb + 1):
            o = -hw + 0.4 + (span - 0.8) * k / nb
            p0 = (c[0] + a[0] * o, DECK - 1.0, c[2] + a[2] * o)
            p1 = (c[0] + n[0] * out + a[0] * o, DECK - 0.3, c[2] + n[2] * out + a[2] * o)
            rod(m, p0, p1, 0.22, 0.22, "pk_ride_red")
            rod(m, (c[0] + a[0] * o, DECK - 0.4, c[2] + a[2] * o), (p1[0], DECK - 0.4, p1[2]), 0.2, 0.3, "pk_ride_red")
    for z in (-7.6, -1.4):          # the balcony (x 4 .. 10, z -8 .. -1, top 21)
        rod(m, (cx, 18.0, z), (9.8, 20.55, z), 0.2, 0.2, "pk_ride_red")
        rod(m, (cx, 20.6, z), (9.8, 20.6, z), 0.2, 0.25, "pk_ride_red")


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
    # the tall DROP ZONE up the narrow faces (south looks over the park, north over the backlot)
    for sz in (1, -1):
        cell, rect, (pw, ph) = R.SIGN_RECTS["drop_tall"]
        w = 1.7
        h = w * ph / pw
        sign(m, "drop_tall", (0.0, 8.0 + h / 2, sz * (CORE[1] + 0.06)), (0, 0, sz), w, depth=0.12, back="pk_ride_red")
    # over the ground door (west face, z -6.6 .. -4.4, 2.4 m high)
    sign(m, "drop", (-(CORE[0] + 0.05), 2.82, -4.9), (-1, 0, 0), 4.4, depth=0.1, back="pk_ride_red")


def details(m):
    columns(m)
    girders_and_rails(m)
    carriage(m)
    deck_brackets(m)
    the_hat(m)
    signs(m)
