"""The resort hotel and the monorail (park art step 2, agent D).

The hotel (22 x 170 m, four storeys of sand block): every outside window gets a stone lintel with a keystone; the upper
floors' windows wooden louvred shutters, and on the east (park) and south (pool) fronts every other one a Juliet
balcony (a sill slab on brackets, an iron railing across the window, 14 cm deep: nothing to walk onto); buff stone
pilasters and quoins, a cornice under the parapet and a coping on it; a cantilevered entrance canopy on tie rods over
the lobby doors (HOTEL), a DINER sign and awning, a POOL sign over the south door; the big GRAND LAKESIDE HOTEL board
standing on the east parapet (its legs stand on the parapet, its bottom 17 m up: out of reach from the roof).
The monorail: stepped pier caps and steel guideway plates along the beam (all above 3.4 m), the train painted (skirt,
a window band, doors on the platform side, a stripe, windscreens), the station's MONORAIL board.

Local metres: x = u - 27, z = v - 180 (the model's origin is world (-153, 0)).
"""
import math

import bake_light
import park_shops as S
from park_shops import Face, solid, rod, frustum, SIGN_SIZE
from make_park_gate import sign_on

W_X, E_X, N_Z, S_Z, T = -23.0, -1.0, -90.0, 80.0, 0.3      # the hotel's outside wall planes, their thickness
TOP = 14.5


def X(u):
    return u - 27.0


def Z(v):
    return v - 180.0


def train(m, row):
    c, s = row["pos"], row["size"]
    L = s[2]

    def st(n, mid, q):
        if n[1] > 0.7:
            return "pk_steel_grey"
        if n[1] < -0.7:
            return "pk_steel_grey"                # (its underside: seen from below beside the beam)
        if abs(n[0]) > 0.7:                       # the long sides: skirt, body, window band (doors on the east)
            rs = [(0.0, L, 0.0, 0.55, "pk_steel_grey"), (0.0, L, 0.55, 1.45, "pk_steel_teal"),
                  (0.0, L, 2.55, 2.75, "pk_steel_white"), (0.0, L, 2.75, s[1], "pk_steel_teal")]
            a = 0.0
            k = 0
            while a < L - 0.01:
                w = 1.7 if k % 2 == 0 else 0.45
                if k % 2 == 0 and n[0] > 0 and k % 6 == 2:
                    rs.append((a, a + w, 0.55, 2.55, "pk_glass_dark"))        # a door (on the platform side)
                    rs.append((a - 0.0, a + w, 1.45, 1.5, "pk_frame"))
                else:
                    rs.append((a, a + w, 1.45, 2.55, "pk_glass_dark" if k % 2 == 0 else "pk_steel_teal"))
                a += w
                k += 1
            # the end posts (no window right at a corner)
            # (pieces are clipped to the posts, never dropped: a dropped one left a hole in the window band)
            rs = [(max(r[0], 0.3), min(r[1], L - 0.3)) + r[2:] if (r[2], r[3]) == (1.45, 2.55) else
                  (r[0], min(r[1], L)) + r[2:] for r in rs]
            rs = [r for r in rs if r[1] - r[0] > 0.005] + \
                [(0.0, 0.3, 1.45, 2.55, "pk_steel_teal"), (L - 0.3, L, 1.45, 2.55, "pk_steel_teal")]
            return rs
        w = s[0]
        return [(0.0, w, 0.0, 0.55, "pk_steel_grey"), (0.0, w, 0.55, 1.5, "pk_steel_teal"),
                (0.0, 0.25, 1.5, 2.75, "pk_steel_teal"), (w - 0.25, w, 1.5, 2.75, "pk_steel_teal"),
                (0.25, w - 0.25, 1.5, 2.75, "pk_glass_dark"), (0.0, w, 2.75, s[1], "pk_steel_teal")]
    m.box(row["pos"], row["size"], st)
    return True


def beam(m, row):
    """The beam: concrete, with dark steel guideway plates down both sides."""
    c, s = row["pos"], row["size"]

    def st(n, mid, q):
        if abs(n[0]) > 0.7:
            return [(0.0, s[2], 0.0, 0.12, "pk_conc_dark"), (0.0, s[2], 0.12, s[1], "pk_concrete")]
        return "pk_concrete"
    m.box(c, s, st, cull=False)
    for sx in (-1, 1):                     # a guide plate 4 cm proud, under the train's skirt line
        m.box((c[0] + sx * (s[0] / 2 + 0.02), c[1] + 0.25, c[2]), (0.04, 0.3, s[2]), solid("pk_steel_grey"))
    return True


def pool_rim(m, row):
    """The pool's kerb: a stone coping on top, the inside faces in pool tile with a dark waterline band, the outside
    in plain concrete."""
    c, s = row["pos"], row["size"]
    pc = (-11.0, 98.0)

    def st(n, mid, q):
        if n[1] > 0.7:
            return "pk_coping"
        if n[1] < -0.7:
            return None
        inward = n[0] * (pc[0] - mid[0]) + n[2] * (pc[1] - mid[2]) > 0
        if inward:
            w = s[2] if abs(n[0]) > 0.7 else s[0]
            return [(0.0, w, 0.0, 0.32, "pk_pool"), (0.0, w, 0.32, 0.4, "pk_steel_blue"), (0.0, w, 0.4, s[1], "pk_pool")]
        return "pk_concrete"
    m.box(c, s, st, cull=False)
    return True


def balustrade(m, row):
    """The grand stair's sides and the galleries' edge (0.40.93): panelled dark wood as solid as its box, a brass
    handrail along the top."""
    c, s = row["pos"], row["size"]
    long_z = s[2] >= s[0]

    def st(n, mid, q):
        L = s[2] if long_z else s[0]
        if abs(n[1]) > 0.7 or (abs(n[0]) if long_z else abs(n[2])) < 0.6 and not row["pitch"]:
            return "pk_brass" if n[1] > 0.7 else "pk_wood_dark"
        k = max(1, round(L / 1.2))
        out = [(0.0, L, 0.0, 0.1, "pk_wood_dark"), (0.0, L, s[1] - 0.16, s[1] - 0.06, "pk_wood_dark"),
               (0.0, L, s[1] - 0.06, s[1], "pk_brass")]
        for i in range(k):
            a, b = L * i / k, L * (i + 1) / k
            out += [(a, a + 0.05, 0.1, s[1] - 0.16, "pk_wood_dark"), (a + 0.05, b - 0.05, 0.1, s[1] - 0.16, "pk_siding_wood"),
                    (b - 0.05, b, 0.1, s[1] - 0.16, "pk_wood_dark")]
        return out
    if row["pitch"]:                       # (the flights' sides: one plain panel, the rail drawn on its top)
        m.box(c, s, lambda n, mid, q: "pk_brass" if n[1] > 0.7 else "pk_wood_dark", yaw=row["yaw"], pitch=row["pitch"], cull=False)
    else:
        m.box(c, s, st)
    return True


STYLES = {"train": train, "monorail_beam": beam, "pool_rim": pool_rim, "balustrade": balustrade}


def face_of(o):
    """(Face, a0, a1) for an opening in an outside wall, or None."""
    at = o["at"]
    if o["axis"] == "z" and at in (W_X, E_X):
        sg = -1.0 if at == W_X else 1.0
        f = (at + sg * T / 2, 0.0, 0.0), (sg, 0.0, 0.0)
        a0, a1 = sorted((-sg * o["a0"], -sg * o["a1"]))
    elif o["axis"] == "x" and at in (N_Z, S_Z):
        sg = -1.0 if at == N_Z else 1.0
        f = (0.0, 0.0, at + sg * T / 2), (0.0, 0.0, sg)
        a0, a1 = sorted((sg * o["a0"], sg * o["a1"]))
    else:
        return None
    return f, a0, a1


def balcony(f, a0, a1, y0):
    """A Juliet balcony under a window: a stone sill slab on two little brackets and an iron railing across the
    window, all within 14 cm of the wall (it can be reached from the room: anything deeper would need collision)."""
    sb = y0 - 0.18                                     # (the sill's bottom)
    f.block(a0 - 0.25, a1 + 0.25, sb - 0.1, sb, 0.0, 0.14, "pk_coping")
    for a in (a0 - 0.1, a1 + 0.1):
        f.block(a - 0.06, a + 0.06, sb - 0.24, sb - 0.1, 0.0, 0.1, "pk_coping")
    top = y0 + 0.55
    L, R, D = a0 - 0.2, a1 + 0.2, 0.1
    for yy in (top, sb + 0.1):
        rod(f.m, f.P(L, yy, D), f.P(R, yy, D), 0.035, "pk_iron")
    for a in (L, R):
        rod(f.m, f.P(a, top, D), f.P(a, top, 0.0), 0.035, "pk_iron")
    a = L
    while a <= R + 0.01:
        rod(f.m, f.P(a, sb, D), f.P(a, top, D), 0.025, "pk_iron")
        a += (R - L) / 8


def windows(m):
    n_bal = 0
    for o in m.openings:
        if o["door"] or o["kind"] != "wall":
            continue
        got = face_of(o)
        if not got:
            continue
        (base, n), a0, a1 = got
        f = Face(m, base, n, 200.0, 20.0)
        y0, y1 = o["y0"], o["y1"]
        # the lintel and its keystone, over the frame (which runs to y1 + 0.1)
        f.block(a0 - 0.22, a1 + 0.22, y1 + 0.1, y1 + 0.32, 0.0, 0.06, "pk_coping")
        am = (a0 + a1) / 2
        f.block(am - 0.12, am + 0.12, y1 + 0.32, y1 + 0.42, 0.0, 0.06, "pk_coping")
        if y0 < 3.5:
            continue
        # louvred shutters, folded back beside the frame
        w = (a1 - a0) / 2
        for s0, s1 in ((a0 - 0.15 - w, a0 - 0.15), (a1 + 0.15, a1 + 0.15 + w)):
            f.block(s0, s1, y0 - 0.08, y1 + 0.08, 0.0, 0.05,
                    lambda nn, mid, q: "pk_wood_dark" if abs(nn[1]) > 0.7 else "pk_shutter_teal")
        front = n[0] > 0.5 or n[2] > 0.5
        if front and int(round(am / 6.0)) % 2 == 0:
            balcony(f, a0, a1, y0)
            n_bal += 1
    return n_bal


def pilasters(m):
    """Buff stone pilasters between the window bays and quoins at the corners, a cornice under the parapet, its
    coping on top; skipped wherever an opening is."""
    walls = []
    for base, n, length in (((E_X + T / 2, 0.0, S_Z + T / 2), (1.0, 0.0, 0.0), S_Z - N_Z + T),
                            ((W_X - T / 2, 0.0, N_Z - T / 2), (-1.0, 0.0, 0.0), S_Z - N_Z + T),
                            ((W_X - T / 2, 0.0, S_Z + T / 2), (0.0, 0.0, 1.0), E_X - W_X + T),
                            ((E_X + T / 2, 0.0, N_Z - T / 2), (0.0, 0.0, -1.0), E_X - W_X + T)):
        walls.append(Face(m, base, n, length, 16.3))
    for f in walls:
        busy = []
        for o in m.openings:
            got = face_of(o)
            if got and got[0][1] == f.n:
                (b, n), a0, a1 = got
                off = (b[0] - f.base[0]) * f.r[0] + (b[2] - f.base[2]) * f.r[2]
                busy.append((a0 + off - 0.5, a1 + off + 0.5))
        # cornice and parapet coping (both above 14 m)
        f.block(-0.12, f.w + 0.12, TOP - 0.35, TOP - 0.05, 0.0, 0.14, "pk_coping")
        f.block(-0.12, f.w + 0.12, TOP - 0.55, TOP - 0.35, 0.0, 0.07, "pk_block_buff")
        f.block(-0.06, f.w + 0.06, 16.3, 16.42, -0.36, 0.06, "pk_coping")
        # quoins
        for k in range(int((TOP - 0.7) / 0.5)):
            y = 0.6 + k * 0.5
            wq = 0.7 if k % 2 == 0 else 0.45
            for a0, a1 in ((0.0, wq), (f.w - wq, f.w)):
                if not any(b0 < a1 and a0 < b1 for b0, b1 in busy):
                    f.block(a0, a1, y, y + 0.45, 0.0, 0.04, "pk_block_buff")
        # pilasters every 12 m where the wall is blank, floor to cornice
        a = 6.0
        while a < f.w - 3.0:
            for shift in (0.0, 1.0, -1.0, 2.0, -2.0, 3.0):
                p0, p1 = a + shift - 0.35, a + shift + 0.35
                if not any(b0 < p1 and p0 < b1 for b0, b1 in busy):
                    f.block(p0, p1, 0.6, TOP - 0.55, 0.0, 0.05, "pk_block_buff")
                    f.block(p0 - 0.08, p1 + 0.08, 0.3, 0.6, 0.0, 0.08, "pk_coping")
                    break
            a += 12.0
    return walls


def canopy(m, f, a0, a1, y, out, key=None, cloth=None):
    """A cantilevered canopy: a deck with a fascia, hung from the wall on tie rods (its underside `y`, out of reach)."""
    f.block(a0, a1, y, y + 0.12, 0.0, out, lambda n, mid, q: "pk_roof_tar" if n[1] > 0.7 else "pk_planks_dark")
    f.block(a0, a1, y - 0.2, y + 0.3, out, out + 0.08, "pk_fascia_teal" if not cloth else "pk_steel_grey")
    f.block(a0 - 0.08, a0, y - 0.2, y + 0.3, 0.0, out + 0.08, "pk_fascia_teal")
    f.block(a1, a1 + 0.08, y - 0.2, y + 0.3, 0.0, out + 0.08, "pk_fascia_teal")
    for a in (a0 + 0.3, a1 - 0.3):
        rod(m, f.P(a, y + 0.3, out - 0.1), f.P(a, y + 1.6, 0.0), 0.05, "pk_iron")
        f.block(a - 0.12, a + 0.12, y + 1.5, y + 1.75, 0.0, 0.05, "pk_iron")
    if key:
        bw, bh = SIGN_SIZE[key]
        cell, rect = S.SHEETS.regions[key]
        am = (a0 + a1) / 2
        from make_building import uv_fit
        fn = f.n
        st = lambda n, mid, q: (cell, uv_fit(rect)) if (n[0] * fn[0] + n[2] * fn[2]) > 0.9 else "pk_iron"
        f.block(am - bw / 2, am + bw / 2, y + 0.32, y + 0.32 + bh, out - 0.06, out + 0.02, st)
        for a in (am - bw / 2 + 0.2, am + bw / 2 - 0.2):
            f.block(a - 0.03, a + 0.03, y + 0.12, y + 0.32, out - 0.05, out - 0.01, "pk_iron")


def ceiling_lamps(m):
    """(0.40.93) A brass ceiling lamp every 6 m down the corridors and over the lobby's galleries, and one in each guest
    room: the light bake reads them (make_park.py lamplight). The rooms come as 2 m strips, one per row of the grid."""
    strips = sorted((r for r in m.rooms if r[6] in ("hotel_corridor", "hotel_lobby", "hotel_room")),
                    key=lambda r: (r[1], r[6], r[2], r[0]))
    for x0, y0, z0, x1, y1, z1, look in strips:
        row = int(round((z0 - N_Z) / 2.0))
        # (the lobby's strips between the galleries' middle: nothing hangs over the opening but the chandeliers)
        if row % 3 != 1 or x1 - x0 < 1.0:
            continue
        ceil = y0 + (3.75 if y0 < 1.0 else 3.25)
        if look == "hotel_lobby":
            xs, k, reach = [X(7.2), X(22.8)], 1.3, 5.0
        else:
            w = x1 - x0
            xs, k, reach = [(x0 + x1) / 2] if w < 9 else [x0 + w * 0.25, x0 + w * 0.75], 1.1 if look == "hotel_corridor" else 0.8, 5.0
        if look == "hotel_corridor" and y0 < 1.0 and any(abs((z0 + z1) / 2 - Z(v)) < 1.3 for v in (125.0, 249.0)):
            continue
        for x in xs:
            zc = (z0 + z1) / 2
            m.box((x, ceil - 0.03, zc), (0.5, 0.06, 0.5), solid("pk_brass"), cull=False)
            m.box((x, ceil - 0.1, zc), (0.36, 0.08, 0.36), lambda n, mid, q: "pk_lamp_lens", cull=False)
            bake_light.LAMPS.append((x0, y0, z0 - reach, x1, ceil, z1 + reach, (x, ceil - 0.3, zc), k))


def details(m):
    ceiling_lamps(m)
    windows(m)
    walls = pilasters(m)
    east, west, south, north = walls
    # ---- the lobby entrance (east doors at z -7..-3): a canopy under the monorail beam, HOTEL on its fascia
    ea = lambda z: east.base[2] - z                                    # a along the east face, for a z
    za0, za1 = ea(-1.6), ea(-8.4)
    canopy(m, east, za0, za1, 3.0, 2.6, S.set_sign("hotel_entry"))
    # the diner (east door at z 39): a striped awning and its sign
    da0, da1 = ea(41.2), ea(36.8)
    S.awning_on(east, da0, da1, 3.1, 1.3, 0.36, "pk_awning_red")      # (its valance ends 2.52 m up: out of reach)
    sign_on(east, S.set_sign("hotel_diner"), (da0 + da1) / 2, 3.25, 0.0, 0.05)
    # the south door (x -10): POOL over it, a small canopy
    sa = lambda x: x - south.base[0]
    canopy(m, south, sa(-12.0), sa(-8.0), 2.9, 1.6)
    sign_on(south, S.set_sign("hotel_pool"), sa(-10.0), 3.4, 0.0, 0.05)
    # ---- the roof sign: standing on the east parapet, facing the park
    key = S.set_sign("hotel_name")
    bw, bh = SIGN_SIZE[key]
    am = ea(-5.0)
    y0 = 17.0
    sign_on(east, key, am, y0, -0.12, -0.02, edge="pk_steel_grey")
    for a in (am - bw / 2 + 0.8, am - bw / 4, am, am + bw / 4, am + bw / 2 - 0.8):
        east.block(a - 0.08, a + 0.08, 16.42, y0 + bh + 0.1, -0.27, -0.12, "pk_steel_grey")
    for y in (y0 + 0.4, y0 + bh - 0.4):
        rod(m, east.P(am - bw / 2 + 0.6, y, -0.3), east.P(am + bw / 2 - 0.6, y, -0.3), 0.08, "pk_steel_grey")
    a = am - bw / 2 + 0.3
    while a < am + bw / 2:
        east.block(a - 0.07, a + 0.07, y0 + bh, y0 + bh + 0.12, -0.1, -0.03, "pk_cloth_cream")
        east.block(a - 0.07, a + 0.07, y0 - 0.12, y0, -0.1, -0.03, "pk_cloth_cream")
        a += 0.6
    # ---- the monorail: stepped pier caps under the beam, the station's board
    for r in m.rows_of("monorail_pier"):
        c, s = r["pos"], r["size"]
        top = c[1] + s[1] / 2
        m.box((c[0], top - 0.2, c[2]), (s[0] + 0.5, 0.4, s[2] + 0.5), solid("pk_concrete"))
        m.box((c[0], top - 0.5, c[2]), (s[0] + 0.25, 0.3, s[2] + 0.25), solid("pk_concrete"))
    for r in m.rows_of("roof"):
        if r.get("group") == "monorail_station":
            c, s = r["pos"], r["size"]
            f = Face(m, (c[0] - s[0] / 2, c[1] - s[1] / 2, c[2] + s[2] / 2), (0.0, 0.0, 1.0), s[0], 1.0)
            sign_on(f, S.set_sign("hotel_monorail"), s[0] / 2, s[1] + 0.05, -0.1, -0.02, both=True)
            bw = SIGN_SIZE[S.set_sign("hotel_monorail")][0]
            for a in (s[0] / 2 - bw / 2 + 0.3, s[0] / 2 + bw / 2 - 0.3):        # (its legs, under the board)
                f.block(a - 0.05, a + 0.05, s[1], s[1] + 0.05, -0.09, -0.03, "pk_iron")
