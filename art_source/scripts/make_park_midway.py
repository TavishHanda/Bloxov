"""The Midway's set-pieces (park art step 2, agent D): the game booths' prize shelves (blocky plush toys on two
shelves high on each booth's back wall, 2.25 m up and over: out of reach) and the game's own props on its counter
(bottle pyramids, buckets, rings: decoration only, no odds, no prices); the bumper cars (each car a rubber-bumpered
tub with a seat, a wheel and its pole up to the ceiling's wire grid, the floor's steel plates, the BUMPER CARS board
on the roof); the food court's MIDWAY EATS board and serving-window awnings; the theater's BIG TOP THEATER board.

Local metres: x = u - 242, z = v - 256.
"""
import math

import park_shops as S
from park_shops import Face, solid, rod, frustum, SIGN_SIZE, row_face, teddy, booth_name
from make_park_gate import sign_on

PLUSH = ("pk_plush_pink", "pk_plush_brown", "pk_plush_blue", "pk_plush_yellow", "pk_plush_green")


def bumper_car(m, row):
    """A bumper car: a black rubber bumper ring round a painted tub, a seat at the back, a steering wheel (all inside
    the car's box: you can jump on it), the pole (rising from the car's back into the ceiling grid, inside the box's
    column)."""
    c, s = row["pos"], row["size"]
    paint = "pk_car_red" if row["colour"] == "car_a" else "pk_car_blue"
    x0, y0, z0 = c[0] - s[0] / 2, c[1] - s[1] / 2, c[2] - s[2] / 2
    x1, z1 = x0 + s[0], z0 + s[2]
    m.box((c[0], y0 + 0.08, c[2]), (s[0] - 0.3, 0.16, s[2] - 0.3), lambda n, mid, q: None if n[1] < -0.7 else "pk_iron")
    m.box((c[0], y0 + 0.3, c[2]), (s[0], 0.24, s[2]), lambda n, mid, q: None if n[1] < -0.7 else "pk_rubber")
    # the tub: a rim round an open seat well
    for (cx, cz, sx, sz) in ((c[0], z0 + 0.15, s[0] - 0.1, 0.25), (c[0], z1 - 0.15, s[0] - 0.1, 0.25),
                             (x1 - 0.35, c[2], 0.6, s[2] - 0.55), (x0 + 0.2, c[2], 0.3, s[2] - 0.55)):
        m.box((cx, y0 + 0.57, cz), (sx, 0.3, sz), solid(paint))
    m.box((c[0] - 0.1, y0 + 0.44, c[2]), (s[0] - 0.9, 0.04, s[2] - 0.55), solid("pk_rubber"))      # the well's floor
    m.box((x0 + 0.5, y0 + 0.55, c[2]), (0.4, 0.2, s[2] - 0.6), solid("pk_rubber"))                   # seat
    m.box((x0 + 0.38, y0 + 0.59, c[2]), (0.12, 0.3, s[2] - 0.6), solid("pk_rubber"))                 # seat back
    rod(m, (x1 - 0.5, y0 + 0.5, c[2]), (x1 - 0.68, y0 + 0.68, c[2]), 0.05, "pk_iron")               # column
    m.box((x1 - 0.7, y0 + 0.7, c[2]), (0.06, 0.06, 0.34), solid("pk_iron"))                           # wheel
    # the pole: from the back of the car up to the ceiling grid, a spring shoe at its top
    px = x0 + 0.15
    rod(m, (px, y0 + 0.72, c[2]), (px, 4.85, c[2]), 0.06, "pk_steel_grey")
    m.box((px, 4.9, c[2]), (0.3, 0.1, 0.12), solid("pk_iron"))
    frustum(m, (px, y0 + 0.72, c[2]), 0.08, 0.05, 0.25, "pk_steel_yellow", sides=6)                 # a flag sleeve
    return True


def bumper_roof(m, row):
    """The roof: red tin on top, a dark underside, a fascia of red and cream bands."""
    c, s = row["pos"], row["size"]
    m.box(c, s, lambda n, mid, q: "pk_roof_red" if n[1] > 0.7 else (
        "pk_planks_dark" if n[1] < -0.7 else [(0.0, 1e9, 0.0, 0.12, "pk_steel_white"),
                                              (0.0, 1e9, 0.12, 1.0, "pk_steel_red")]))
    return True


def bumper_post(m, row):
    """A post: yellow steel with a base plate and a cap plate under the roof."""
    c, s = row["pos"], row["size"]
    m.box(c, s, lambda n, mid, q: None if abs(n[1]) > 0.7 else "pk_steel_yellow")
    m.box((c[0], c[1] - s[1] / 2 + 0.03, c[2]), (s[0] + 0.08, 0.06, s[2] + 0.08), solid("pk_iron"))
    return True


def bumper_rail(m, row):
    c, s = row["pos"], row["size"]
    H = s[1]
    m.box(c, s, lambda n, mid, q: "pk_steel_yellow" if n[1] > 0.7 else (None if n[1] < -0.7 else
          [(0.0, 1e9, 0.0, 0.2, "pk_steel_yellow"), (0.0, 1e9, 0.2, 0.45, "pk_rubber"),
           (0.0, 1e9, 0.45, H, "pk_steel_yellow")]))
    return True


def bumper_floor(m, row):
    c, s = row["pos"], row["size"]
    m.box(c, s, lambda n, mid, q: "pk_deck_steel" if n[1] > 0.7 else (None if n[1] < -0.7 else "pk_steel_grey"))
    return True


STYLES = {"bumper_car": bumper_car, "bumper_roof": bumper_roof, "bumper_post": bumper_post,
          "bumper_rail": bumper_rail, "bumper_floor": bumper_floor}


def booth_dressing(m):
    gids = sorted({r["gid"] for r in m.rows_of("counter") if r.get("group") == "booth"})
    for gid in gids:
        k = [r for r in m.rows_of("counter") if r["gid"] == gid][0]
        aw = [r for r in m.rows_of("awning") if r["gid"] == gid][0]
        c = aw["pos"]
        dx, dz = k["pos"][0] - c[0], k["pos"][2] - c[2]
        xfront = abs(dx) > abs(dz)
        walls = [r for r in m.rows_of("wall") if r["gid"] == gid]
        if xfront:
            back = max((r for r in walls if r["size"][2] > 3), key=lambda r: abs(r["pos"][0] - k["pos"][0]))
            f = row_face(m, back, (1 if dx > 0 else -1, 0, 0))
        else:
            back = max((r for r in walls if r["size"][0] > 3), key=lambda r: abs(r["pos"][2] - k["pos"][2]))
            f = row_face(m, back, (0, 0, 1 if dz > 0 else -1))
        rng = S._h(m.name, gid, "shelves")
        # a prize shelf on brackets, big toys sitting on it (2.52 m up and over: out of reach, the brackets within
        # 0.15 m of the wall; the toys' ears just under the canopy at 3 m)
        for y in (2.56,):
            f.block(0.3, f.w - 0.3, y - 0.04, y, 0.0, 0.32, "pk_planks")
            for a in (0.5, f.w / 2, f.w - 0.5):
                f.block(a - 0.03, a + 0.03, y - 0.18, y - 0.04, 0.0, 0.14, "pk_iron")
            a = 0.55
            while a < f.w - 0.55:
                sz = rng.choice((0.17, 0.19, 0.21))
                teddy(m, f, a, y + 1.25 * sz + 0.1, 0.18, sz, rng.choice(PLUSH))
                a += rng.uniform(0.5, 0.7)
        # the game's props on the counter's top
        name, style = booth_name(m.name, gid)
        kc, ks = k["pos"], k["size"]
        top = kc[1] + ks[1] / 2
        L = ks[2] if xfront else ks[0]
        along = (lambda t: (kc[0], top, kc[2] - L / 2 + t)) if xfront else (lambda t: (kc[0] - L / 2 + t, top, kc[2]))
        if name in ("MILK BOTTLES", "RING TOSS", "HOOPS", "STRONGMAN"):
            for t in (L * 0.25, L * 0.5, L * 0.75):             # bottle pyramids (3, 2, 1) on little stands
                p = along(t)
                m.box((p[0], top + 0.05, p[2]), (0.4, 0.1, 0.4), solid("pk_wood_dark"))
                for row_i, cnt in enumerate((3, 2, 1)):
                    for j in range(cnt):
                        off = (j - (cnt - 1) / 2) * 0.12
                        q = (p[0] + (0 if xfront else off), top + 0.1 + row_i * 0.2, p[2] + (off if xfront else 0))
                        frustum(m, q, 0.05, 0.035, 0.2, "pk_steel_white", sides=6)
        elif name in ("BUCKETS", "BALL TOSS", "SKEE BALL"):
            for t in (L * 0.2, L * 0.4, L * 0.6, L * 0.8):        # tilted-looking buckets (cones)
                p = along(t)
                frustum(m, p, 0.12, 0.17, 0.25, "pk_steel_" + rng.choice(("red", "teal", "yellow")), sides=8,
                        cap_mat="pk_iron")
        else:                                                   # DUCK POND: a trough with ducks bobbing on it
            p0, p1 = along(L * 0.15), along(L * 0.85)
            cx, cz = (p0[0] + p1[0]) / 2, (p0[2] + p1[2]) / 2
            lx, lz = (0.4, L * 0.7) if xfront else (L * 0.7, 0.4)
            m.box((cx, top + 0.1, cz), (lx, 0.2, lz), lambda n, mid, q: "pk_water" if n[1] > 0.7 else "pk_steel_teal")
            for i in range(7):
                t = L * 0.18 + i * L * 0.64 / 6
                p = along(t)
                m.box((p[0], top + 0.25, p[2]), (0.14, 0.1, 0.14), solid("pk_plush_yellow"))
                m.box((p[0], top + 0.34, p[2]), (0.08, 0.08, 0.08), solid("pk_plush_yellow"))


def details(m):
    booth_dressing(m)
    # ---- the bumper cars: the ceiling's wire grid, the board on the roof
    roof = m.rows_of("bumper_roof")[0]
    c, s = roof["pos"], roof["size"]
    yb = c[1] - s[1] / 2 - 0.03
    x0, x1, z0, z1 = c[0] - s[0] / 2 + 0.3, c[0] + s[0] / 2 - 0.3, c[2] - s[2] / 2 + 0.3, c[2] + s[2] / 2 - 0.3
    x = x0
    while x <= x1 + 0.01:
        rod(m, (x, yb, z0), (x, yb, z1), 0.05, "pk_iron")
        x += (x1 - x0) / 16
    z = z0
    while z <= z1 + 0.01:
        rod(m, (x0, yb - 0.05, z), (x1, yb - 0.05, z), 0.05, "pk_iron")
        z += (z1 - z0) / 10
    key = S.set_sign("midway_bumper")
    bw, bh = SIGN_SIZE[key]
    ytop = c[1] + s[1] / 2
    for n in ((0.0, 0.0, -1.0), (0.0, 0.0, 1.0)):
        if n[2] < 0:
            f = Face(m, (c[0] + s[0] / 2, 0.0, c[2] - s[2] / 2), n, s[0], 10.0)
        else:
            f = Face(m, (c[0] - s[0] / 2, 0.0, c[2] + s[2] / 2), n, s[0], 10.0)
        sign_on(f, key, s[0] / 2, ytop + 0.25, -0.6, -0.5, edge="pk_steel_red")
        for a in (s[0] / 2 - bw / 2 + 0.6, s[0] / 2 + bw / 2 - 0.6):
            f.block(a - 0.06, a + 0.06, ytop, ytop + 0.25, -0.58, -0.52, "pk_iron")
        a = s[0] / 2 - bw / 2 + 0.25
        while a < s[0] / 2 + bw / 2:
            f.block(a - 0.06, a + 0.06, ytop + 0.25 + bh, ytop + 0.37 + bh, -0.58, -0.52, "pk_cloth_cream")
            a += 0.5
    # ---- the food court: MIDWAY EATS standing on the roof's north edge, awnings over the serving windows
    fr = [r for r in m.rows_of("roof") if r.get("group") == "food_court"][0]
    c, s = fr["pos"], fr["size"]
    north = Face(m, (c[0] + s[0] / 2, 0.0, -60.15), (0.0, 0.0, -1.0), s[0], 10.0)
    ytop = c[1] + s[1] / 2
    fk = S.set_sign("midway_food")
    fw, fh = SIGN_SIZE[fk]
    sign_on(north, fk, s[0] / 2, ytop + 0.2, -0.45, -0.35, edge="pk_steel_yellow")
    for a in (s[0] / 2 - fw / 2 + 0.5, s[0] / 2 + fw / 2 - 0.5):
        north.block(a - 0.05, a + 0.05, ytop, ytop + 0.2, -0.44, -0.36, "pk_iron")
    for xw in (-50.0, -42.0):
        a = north.base[0] - xw
        S.awning_on(north, a - 1.7, a + 1.7, 3.35, 1.0, 0.45, "pk_awning_yellow")
    # ---- the theater: BIG TOP THEATER over its north door (x -61), bulbs round the board
    tf = Face(m, (-48.0, 0.0, -30.15), (0.0, 0.0, -1.0), 28.0, 7.0)
    tk = S.set_sign("midway_theater")
    tw, th = SIGN_SIZE[tk]
    am = -48.0 - (-61.0)
    sign_on(tf, tk, am, 3.4, 0.0, 0.06, edge="pk_steel_purple")
    a = am - tw / 2 - 0.15
    while a <= am + tw / 2 + 0.16:
        for y in (3.25, 3.4 + th + 0.05):
            tf.block(a - 0.05, a + 0.05, y, y + 0.1, 0.0, 0.1, "pk_cloth_cream")
        a += 0.45
