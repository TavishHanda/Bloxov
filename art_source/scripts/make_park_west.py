"""The west side's set-pieces (park art step 2, agent D).

The haunted mansion: its false front with two steep gables and a bargeboard trim over the 9 m board front, boarded-up
windows (dark glass behind crossed planks, 3 cm proud), a HAUNTED MANSION board over the door, the tower's steep
pyramid roof with a finial; gravestones (rounded tablets on a plinth, worn); coffins (six-sided, lids on, on a
trestle). The go-karts: karts (a tube chassis, four fat wheels, a seat, a wheel, the engine behind), the island's
red-and-white kerb, the PIT LANE and GO KARTS boards. The pirate ship: a real hull (tapering to a bow and a stern,
planked, a painted wale and gun ports) inside its gray box, the deck, a wooden mast with a crow's nest and a pennant,
its name on the hull. Mini golf: the windmill (clapboard, a conical cap, four lattice sails), the castle (block
walls, crenels, a dark gateway painted on), the MINI GOLF board on the hut. The arcade's cabinets (a marquee, a
slanted screen, a control deck) and its ARCADE board, the SNACKS stall's board.

Local metres: x = u - 65, z = v - 233.
"""
import math

import park_shops as S
from park_shops import Face, solid, rod, frustum, SIGN_SIZE, cyl_wheel
from make_park_gate import sign_on, hipped
from make_building import norm, cross, v_sub, v_scale


def poly2(m, pts, mat, n=None):
    """A flat polygon facing n (or its own winding's normal), drawn both sides."""
    nn = n or norm(cross(v_sub(pts[1], pts[0]), v_sub(pts[2], pts[0])))
    m.b.poly(pts, nn, mat, m.uv())
    m.b.poly(list(reversed(pts)), v_scale(nn, -1.0), mat, m.uv())


# ------------------------------------------------------------------------------------------------ haunted house
def gravestone(m, row):
    c, s = row["pos"], row["size"]
    y0 = c[1] - s[1] / 2
    m.box((c[0], y0 + 0.1, c[2]), (s[0], 0.2, s[2]), lambda n, mid, q: None if n[1] < -0.7 else "pk_conc_dark")
    t, w = 0.2, s[2] - 0.2
    m.box((c[0], y0 + 0.2 + 0.4, c[2]), (t, 0.8, w), lambda n, mid, q: None if n[1] < -0.7 else "pk_block_grey")
    # the rounded top: a half disc of 8 steps, its rim
    cy = y0 + 1.0
    r = w / 2
    arc = [(math.cos(math.pi * k / 8), math.sin(math.pi * k / 8)) for k in range(9)]
    for sx in (-1, 1):
        x = c[0] + sx * t / 2
        pts = [(x, cy + v * (s[1] - 1.0 if v > 0 else 0) / 1.0 * 0 + v * min(r, s[1] - 1.0), c[2] + u * r) for u, v in arc]
        if sx < 0:
            pts = list(reversed(pts))
        m.b.poly(pts, (float(sx), 0.0, 0.0), "pk_block_grey", m.uv())
    for k in range(8):
        (u0, v0), (u1, v1) = arc[k], arc[k + 1]
        h = min(r, s[1] - 1.0)
        p = [(c[0] - t / 2, cy + v0 * h, c[2] + u0 * r), (c[0] + t / 2, cy + v0 * h, c[2] + u0 * r),
             (c[0] + t / 2, cy + v1 * h, c[2] + u1 * r), (c[0] - t / 2, cy + v1 * h, c[2] + u1 * r)]
        nn = norm((0.0, (v0 + v1) / 2, (u0 + u1) / 2))
        m.b.poly(p if dot3(cross(v_sub(p[1], p[0]), v_sub(p[3], p[0])), nn) > 0 else list(reversed(p)), nn,
                 "pk_block_grey", m.uv())
    # an engraved panel (a darker sunk-looking plate, 1 cm proud on both faces)
    for sx in (-1, 1):
        m.box((c[0] + sx * (t / 2 + 0.015), y0 + 0.65, c[2]), (0.01, 0.4, w - 0.3), solid("pk_conc_dark"), cull=False)
    return True


def dot3(a, b):
    return a[0] * b[0] + a[1] * b[1] + a[2] * b[2]


def coffin(m, row):
    """A coffin on a trestle: a six-sided box (wide at the shoulders), its lid's rim, brass handles."""
    c, s = row["pos"], row["size"]
    y0 = c[1] - s[1] / 2
    L, W = s[0], s[2]
    for x in (c[0] - L / 2 + 0.4, c[0] + L / 2 - 0.4):
        m.box((x, y0 + 0.25, c[2]), (0.12, 0.5, W - 0.1), lambda n, mid, q: None if n[1] < -0.7 else "pk_wood_dark")
    yb, yt = y0 + 0.5, y0 + s[1]
    x0, x1 = c[0] - L / 2 + 0.05, c[0] + L / 2 - 0.05
    xs = x0 + (x1 - x0) * 0.28
    outline = [(x0, c[2] - W * 0.28), (xs, c[2] - W / 2 + 0.05), (x1, c[2] - W * 0.33), (x1, c[2] + W * 0.33),
               (xs, c[2] + W / 2 - 0.05), (x0, c[2] + W * 0.28)]
    for y, sg in ((yb, -1.0), (yt, 1.0)):
        pts = [(x, y, z) for x, z in outline]
        m.b.poly(pts if sg < 0 else list(reversed(pts)), (0.0, sg, 0.0), "pk_wood_dark" if sg > 0 else "pk_wood_dark",
                 m.uv())
    for k in range(6):
        (xa, za), (xb, zb) = outline[k], outline[(k + 1) % 6]
        nn = norm((zb - za, 0.0, -(xb - xa)))
        mx, mz = (xa + xb) / 2, (za + zb) / 2
        if nn[0] * (mx - c[0]) + nn[2] * (mz - c[2]) < 0:
            nn = v_scale(nn, -1.0)
        p = [(xa, yb, za), (xb, yb, zb), (xb, yt, zb), (xa, yt, za)]
        if dot3(cross(v_sub(p[1], p[0]), v_sub(p[3], p[0])), nn) < 0:
            p = list(reversed(p))
        m.b.poly(p, nn, "pk_planks_dark", m.uv())
    return True


# ------------------------------------------------------------------------------------------------ go-karts
def kart(m, row):
    c, s = row["pos"], row["size"]
    y0 = c[1] - s[1] / 2
    x0, x1, z0, z1 = c[0] - s[0] / 2, c[0] + s[0] / 2, c[2] - s[2] / 2, c[2] + s[2] / 2
    paint = "pk_steel_red" if row["colour"] == "red" else "pk_steel_yellow"
    r = 0.14
    for x in (x0 + 0.2, x1 - 0.22):
        for z in (z0 + 0.08, z1 - 0.08):
            cyl_wheel(m, (x, y0 + r, z), (0.0, 0.0, 1.0), r, 0.14 if x > c[0] else 0.16, spokes=False, sides=8)
        rod(m, (x, y0 + r, z0 + 0.16), (x, y0 + r, z1 - 0.16), 0.04, "pk_iron")
    m.box((c[0], y0 + 0.12, c[2]), (s[0] - 0.5, 0.05, s[2] - 0.5), solid("pk_iron"), cull=False)      # the pan
    m.box((x1 - 0.12, y0 + 0.2, c[2]), (0.22, 0.16, s[2] - 0.45), solid(paint))                      # the nose
    # the front fairing (up over the driver's legs) and its number plate
    m.box((c[0] + 0.42, y0 + 0.28, c[2]), (0.66, 0.16, 0.9), lambda n, mid, q: None if n[1] < -0.7 else paint)
    m.box((x1 - 0.2, y0 + 0.42, c[2]), (0.04, 0.24, 0.5), solid("pk_steel_white"))
    for z in (z0 + 0.2, z1 - 0.2):                                                                    # side pods
        m.box((c[0] + 0.05, y0 + 0.35, z), (0.8, 0.14, 0.16), lambda n, mid, q: None if n[1] < -0.7 else paint)
        m.box((c[0] + 0.05, y0 + 0.2, z), (0.06, 0.16, 0.04), solid("pk_iron"))
    m.box((c[0] - 0.3, y0 + 0.195, c[2]), (0.35, 0.1, 0.36), solid("pk_rubber"))                     # seat
    m.box((c[0] - 0.48, y0 + 0.42, c[2]), (0.08, 0.36, 0.36), solid("pk_rubber"))
    rod(m, (c[0] + 0.35, y0 + 0.2, c[2]), (c[0] + 0.12, y0 + 0.5, c[2]), 0.03, "pk_iron")
    m.box((c[0] + 0.1, y0 + 0.52, c[2]), (0.04, 0.05, 0.3), solid("pk_rubber"))
    m.box((x0 + 0.2, y0 + 0.3, c[2] - 0.2), (0.3, 0.26, 0.26), solid("pk_steel_grey"))               # engine
    frustum(m, (x0 + 0.12, y0 + 0.3, c[2] + 0.12), 0.04, 0.04, 0.2, "pk_iron", sides=6)
    m.box((x0 + 0.06, y0 + 0.22, c[2]), (0.08, 0.12, s[2] - 0.45), solid(paint))                     # rear bumper
    return True


def kart_island(m, row):
    c, s = row["pos"], row["size"]
    H = s[1]

    def st(n, mid, q):
        if n[1] > 0.7:
            return "pk_lawn"
        if n[1] < -0.7:
            return None
        w = s[2] if abs(n[0]) > 0.7 else s[0]
        out = []
        a = 0.0
        k = 0
        while a < w:
            out.append((a, min(w, a + 1.0), 0.0, H, "pk_steel_red" if k % 2 else "pk_steel_white"))
            a += 1.0
            k += 1
        return out
    m.box(c, s, st)
    return True


# ------------------------------------------------------------------------------------------------ pirate ship
def pirate_hull(m, row):
    """The hull inside its box: half-width w(x) along the length (pointed bow +x, a square stern -x), the sides
    falling in towards the keel."""
    c, s = row["pos"], row["size"]
    L, H, W = s[0], s[1], s[2]
    yb, yt = c[1] - H / 2, c[1] + H / 2
    # the ride's steel cradle under the hull (the box's whole underside: you can reach up to it)
    m.box((c[0], yb + 0.1, c[2]), (L, 0.2, W), lambda n, mid, q: "pk_steel_blue" if n[1] < 0.7 else None)
    yb += 0.2
    xs = [-L / 2, -L / 2 + 0.6, -L / 2 + 2.0, -2.0, 0.0, 2.0, L / 2 - 3.0, L / 2 - 1.4, L / 2]
    hw = [W * 0.36, W * 0.45, W * 0.5, W * 0.5, W * 0.5, W * 0.5, W * 0.44, W * 0.3, 0.02]
    keel = 0.45                                      # (the keel's half-width relative to the top: the sides lean in)

    ym = yt - 1.4                                    # (the sides stand upright down to here, then lean in)

    def P(i, side, top, lvl=None):
        x = c[0] + xs[i]
        if lvl == "mid":
            return (x, ym, c[2] + side * hw[i])
        w = hw[i] * (1.0 if top else keel)
        return (x, yt if top else yb, c[2] + side * w)
    for side in (-1, 1):
        for i in range(len(xs) - 1):
            for q in ([P(i, side, False), P(i + 1, side, False), P(i + 1, side, 0, "mid"), P(i, side, 0, "mid")],
                      [P(i, side, 0, "mid"), P(i + 1, side, 0, "mid"), P(i + 1, side, True), P(i, side, True)]):
                nn = norm(cross(v_sub(q[1], q[0]), v_sub(q[3], q[0])))
                if nn[2] * side < 0:
                    q = list(reversed(q))
                    nn = v_scale(nn, -1.0)
                m.b.poly(q, nn, "pk_planks_dark", m.uv())
    # the deck (top) and the keel (bottom)
    top = [P(i, -1, True) for i in range(len(xs))] + [P(i, 1, True) for i in reversed(range(len(xs)))]
    bot = [P(i, -1, False) for i in range(len(xs))] + [P(i, 1, False) for i in reversed(range(len(xs)))]
    for i in range(len(xs) - 1):
        for pts, nn in (([top[i], top[i + 1], top[-(i + 2)], top[-(i + 1)]], (0.0, 1.0, 0.0)),
                        ([bot[i], bot[i + 1], bot[-(i + 2)], bot[-(i + 1)]], (0.0, -1.0, 0.0))):
            if dot3(cross(v_sub(pts[1], pts[0]), v_sub(pts[3], pts[0])), nn) < 0:
                pts = list(reversed(pts))
            m.b.poly(pts, nn, "pk_planks" if nn[1] > 0 else "pk_wood_dark", m.uv())
    # the stern's transom
    tr = [P(0, -1, False), P(0, 1, False), P(0, 1, 0, "mid"), P(0, 1, True), P(0, -1, True), P(0, -1, 0, "mid")]
    if dot3(cross(v_sub(tr[1], tr[0]), v_sub(tr[3], tr[0])), (-1.0, 0.0, 0.0)) < 0:
        tr = list(reversed(tr))
    m.b.poly(tr, (-1.0, 0.0, 0.0), "pk_wood_dark", m.uv())
    # a painted wale band and gun ports along both sides (2 cm proud, on the vertical-ish middle part)
    for side in (-1, 1):
        # (only where the side is full width: x -L/2+2 .. 2)
        x_a, x_b = c[0] - L / 2 + 2.0, c[0] + 2.0
        ff = Face(m, ((x_a if side > 0 else x_b), 0.0, c[2] + side * W / 2), (0.0, 0.0, float(side)), x_b - x_a, 10.0)
        ff.block(0.0, ff.w, yt - 0.3, yt - 0.12, 0.0, 0.03, "pk_steel_red")
        for k in (range(4) if side < 0 else (0, 3)):
            a = 0.8 + k * (ff.w - 1.6) / 3
            ff.block(a - 0.22, a + 0.22, yt - 1.0, yt - 0.6, 0.0, 0.03, "pk_iron")
        if side > 0:
            key = S.set_sign("west_pirate")
            bw, bh = SIGN_SIZE[key]
            sign_on(ff, key, ff.w / 2, yt - 1.25, 0.0, 0.03, edge="pk_wood_dark")
    return True


def pirate_mast(m, row):
    c, s = row["pos"], row["size"]
    y0, y1 = c[1] - s[1] / 2, c[1] + s[1] / 2
    frustum(m, (c[0], y0, c[2]), 0.28, 0.2, s[1], "pk_wood_dark", sides=8)
    # the crow's nest near the top, a yard, a pennant
    frustum(m, (c[0], y1 - 1.4, c[2]), 0.5, 0.55, 0.45, "pk_planks_dark", sides=8, bottom=True)
    rod(m, (c[0], y1 - 0.5, c[2] - 2.0), (c[0], y1 - 0.5, c[2] + 2.0), 0.12, "pk_wood_dark")
    frustum(m, (c[0], y1, c[2]), 0.04, 0.03, 0.9, "pk_iron", sides=6)
    poly2(m, [(c[0], y1 + 0.85, c[2]), (c[0] - 1.0, y1 + 0.7, c[2]), (c[0], y1 + 0.55, c[2])], "pk_cloth_red",
          (0.0, 0.0, 1.0))
    return True


# ------------------------------------------------------------------------------------------------ mini golf
def windmill(m, row):
    c, s = row["pos"], row["size"]
    y0, y1 = c[1] - s[1] / 2, c[1] + s[1] / 2

    def st(n, mid, q):
        if n[1] < -0.7:
            return None
        if n[1] > 0.7:
            return "pk_roof_tar"
        w = s[2] if abs(n[0]) > 0.7 else s[0]
        return [(0.0, w, 0.0, 0.45, "pk_plinth"), (0.0, w, 0.45, s[1], "pk_siding_red")]
    m.box(c, s, st)
    hipped(m, c[0], c[2], s[0] / 2 + 0.25, s[2] / 2 + 0.25, y1, 2.2, "pk_shingles")
    # a little door and window painted on (2 cm proud) on the sails' side (-z)
    f = Face(m, (c[0] + s[0] / 2, 0.0, c[2] - s[2] / 2), (0.0, 0.0, -1.0), s[0], s[1])
    f.block(1.5, 2.5, 3.4, 4.4, 0.0, 0.03, lambda n, mid, q: "pk_glass_dark")
    return True


def windmill_blade(m, row):
    """Four lattice sails on a hub on the windmill's face (the row: the sails' disc, out of reach)."""
    c, s = row["pos"], row["size"]
    hub = (c[0], c[1], c[2] - 0.05)
    frustum_z(m, (c[0], c[1], c[2] + 1.9), 0.3, 2.0)          # (the shaft back into the cap)
    R = min(s[1], s[2]) / 2 if False else 2.9
    for k in range(4):
        t = math.radians(20 + 90 * k)
        d = (math.cos(t), math.sin(t))
        e = (-d[1], d[0])
        tip = (hub[0] + d[0] * R, hub[1] + d[1] * R, hub[2])
        rod(m, hub, tip, 0.12, "pk_wood_dark")
        # the lattice: a frame of laths beside the stock from 0.6 R out
        for j in range(5):
            a = 0.6 + j * (R - 0.6) / 4
            p0 = (hub[0] + d[0] * a, hub[1] + d[1] * a, hub[2])
            p1 = (p0[0] + e[0] * 0.7, p0[1] + e[1] * 0.7, hub[2])
            rod(m, p0, p1, 0.05, "pk_wood_dark")
        q0 = (hub[0] + d[0] * 0.6 + e[0] * 0.7, hub[1] + d[1] * 0.6 + e[1] * 0.7, hub[2])
        q1 = (tip[0] + e[0] * 0.7, tip[1] + e[1] * 0.7, hub[2])
        rod(m, q0, q1, 0.05, "pk_wood_dark")
        # a faded cloth half-sail on the lattice (both sides, 3 cm behind the laths)
        z = hub[2] + 0.04
        poly2(m, [(hub[0] + d[0] * 0.65 + e[0] * 0.05, hub[1] + d[1] * 0.65 + e[1] * 0.05, z),
                  (tip[0] + e[0] * 0.05 - d[0] * 0.1, tip[1] + e[1] * 0.05 - d[1] * 0.1, z),
                  (q1[0] - d[0] * 0.1, q1[1] - d[1] * 0.1, z), (q0[0], q0[1], z)], "pk_cloth_cream", (0.0, 0.0, -1.0))
    return True


def frustum_z(m, c, r, length):
    """A short round hub along z from c back `length`."""
    sides = 8
    ring = [(math.cos(2 * math.pi * (k + 0.5) / sides), math.sin(2 * math.pi * (k + 0.5) / sides)) for k in range(sides)]
    z0, z1 = c[2] - length, c[2]
    for k in range(sides):
        (u0, v0), (u1, v1) = ring[k], ring[(k + 1) % sides]
        p = [(c[0] + u0 * r, c[1] + v0 * r, z0), (c[0] + u1 * r, c[1] + v1 * r, z0), (c[0] + u1 * r, c[1] + v1 * r, z1),
             (c[0] + u0 * r, c[1] + v0 * r, z1)]
        nn = norm(((u0 + u1) / 2, (v0 + v1) / 2, 0.0))
        if dot3(cross(v_sub(p[1], p[0]), v_sub(p[3], p[0])), nn) < 0:
            p = list(reversed(p))
        m.b.poly(p, nn, "pk_iron", m.uv())
    m.b.poly([(c[0] + u * r, c[1] + v * r, z0) for u, v in ring], (0.0, 0.0, -1.0), "pk_iron", m.uv())


def castle(m, row):
    c, s = row["pos"], row["size"]
    m.box(c, s, lambda n, mid, q: None if n[1] < -0.7 else ("pk_coping" if n[1] > 0.7 else "pk_block_grey"))
    if s[1] > 2.0:
        # a dark gateway arch painted on its north and south faces (the hole the ball goes through)
        for sg in (-1, 1):
            f = Face(m, (c[0] - sg * s[0] / 2, 0.0, c[2] + sg * s[2] / 2), (0.0, 0.0, float(sg)), s[0], s[1])
            f.block(s[0] / 2 - 0.6, s[0] / 2 + 0.6, 0.0, 0.9, 0.0, 0.02, "pk_glass_dark")
            f.block(s[0] / 2 - 0.4, s[0] / 2 + 0.4, 0.9, 1.1, 0.0, 0.02, "pk_glass_dark")
            for a in (1.2, s[0] - 1.2):                                  # arrow slits
                f.block(a - 0.08, a + 0.08, 2.4, 3.2, 0.0, 0.02, "pk_glass_dark")
    return True


def golf_border(m, row):
    m.box(row["pos"], row["size"], lambda n, mid, q: None if n[1] < -0.7 else "pk_planks")
    return True


# ------------------------------------------------------------------------------------------------ arcade
def cabinet(m, row):
    if row.get("group") != "arcade":
        return False
    c, s = row["pos"], row["size"]
    y0 = c[1] - s[1] / 2
    # faces +x (into the room): body, a slanted screen, a control deck, a lit marquee
    x0, x1 = c[0] - s[0] / 2, c[0] + s[0] / 2
    m.box((c[0] - 0.2, c[1], c[2]), (s[0] - 0.4, s[1], s[2] - 0.1),
          lambda n, mid, q: None if n[1] < -0.7 else "pk_steel_purple")
    m.box((x1 - 0.2, y0 + 0.45, c[2]), (0.4, 0.9, s[2] - 0.1), lambda n, mid, q: None if n[1] < -0.7 else
          ("pk_iron" if n[1] > 0.7 else "pk_steel_purple"))
    for b in (-0.2, 0.0, 0.2):
        m.box((x1 - 0.15, y0 + 0.93, c[2] + b), (0.06, 0.04, 0.06), solid("pk_steel_red"))
    sx0, sx1 = x1 - 0.4, x1 - 0.55
    pts = [(sx0 + 0.001, y0 + 0.95, c[2] - 0.42), (sx0 + 0.001, y0 + 0.95, c[2] + 0.42),
           (sx1, y0 + 1.5, c[2] + 0.42), (sx1, y0 + 1.5, c[2] - 0.42)]
    nn = norm(cross(v_sub(pts[1], pts[0]), v_sub(pts[3], pts[0])))
    if nn[0] < 0:
        pts = list(reversed(pts))
        nn = v_scale(nn, -1.0)
    m.b.poly([(p[0] + 0.01, p[1], p[2]) for p in pts], nn, "pk_glass_dark", m.uv())
    m.box((x1 - 0.45, y0 + 1.65, c[2]), (0.1, 0.25, s[2] - 0.1), lambda n, mid, q: "pk_cloth_yellow" if n[0] > 0.7
          else "pk_steel_purple")
    return True


STYLES = {"gravestone": gravestone, "coffin": coffin, "kart": kart, "kart_island": kart_island,
          "pirate_hull": pirate_hull, "pirate_mast": pirate_mast, "windmill": windmill,
          "windmill_blade": windmill_blade, "castle": castle, "golf_border": golf_border, "cabinet": cabinet}


def boarded(f, a0, a1, y0, y1):
    """A boarded-up window: frame, dark glass, two crossed planks and a level one (all 1-4 cm proud)."""
    f.block(a0 - 0.1, a1 + 0.1, y0 - 0.1, y1 + 0.1, 0.0, 0.02, "pk_wood_dark")
    f.block(a0, a1, y0, y1, 0.02, 0.025, "pk_glass_dark")
    m = f.m
    rod(m, f.P(a0 + 0.05, y0 + 0.1, 0.05), f.P(a1 - 0.05, y1 - 0.1, 0.05), 0.16, "pk_planks")
    rod(m, f.P(a0 + 0.05, y1 - 0.1, 0.07), f.P(a1 - 0.05, y0 + 0.1, 0.07), 0.16, "pk_planks")
    f.block(a0 - 0.15, a1 + 0.15, (y0 + y1) / 2 - 0.09, (y0 + y1) / 2 + 0.09, 0.09, 0.12, "pk_planks_dark")


def details(m):
    # ---- the haunted mansion's front (x 11.45, facing +x: a runs along -z from z 5)
    f = Face(m, (11.45, 0.0, 5.0), (1.0, 0.0, 0.0), 18.0, 9.0)
    az = lambda z: 5.0 - z
    sign_on(f, S.set_sign("west_haunted"), az(0.5), 2.75, 0.0, 0.06, edge="pk_iron")
    for zc in (-9.0, -4.0, 3.8):
        for y in (3.0, 6.0):
            if zc > 2.0 and y < 4.0:
                continue
            boarded(f, az(zc) - 0.6, az(zc) + 0.6, y + 0.4, y + 2.0)
    # two steep gables standing on the front's top, bargeboards on them
    for zc, half in ((-7.0, 4.5), (2.0, 2.8)):
        a = az(zc)
        apex = 9.0 + half * 1.1
        tri = [f.P(a - half, 9.0, -0.3), f.P(a + half, 9.0, -0.3), f.P(a, apex, -0.3)]
        tri2 = [f.P(a - half, 9.0, 0.0), f.P(a + half, 9.0, 0.0), f.P(a, apex, 0.0)]
        m.b.poly(tri2, f.n, "pk_siding_purple", m.uv())
        m.b.poly(list(reversed(tri)), v_scale(f.n, -1.0), "pk_siding_purple", m.uv())
        for p0, p1, q0, q1 in ((tri[0], tri[2], tri2[0], tri2[2]), (tri[2], tri[1], tri2[2], tri2[1])):
            nn = norm(cross(v_sub(p1, p0), v_sub(q0, p0)))
            if nn[1] < 0:
                nn = v_scale(nn, -1.0)
            m.b.poly([p0, p1, q1, q0] if dot3(cross(v_sub(p1, p0), v_sub(q0, p0)), nn) > 0 else [q0, q1, p1, p0], nn,
                     "pk_shingles", m.uv())
            rod(m, (q0[0] + 0.06, q0[1] - 0.05, q0[2]), (q1[0] + 0.06, q1[1] - 0.05, q1[2]), 0.14, "pk_wood_dark")
        boarded(f, a - 0.5, a + 0.5, 9.4, 9.4 + half * 0.6)
        frustum(m, f.P(a, apex - 0.05, -0.15), 0.04, 0.02, 0.8, "pk_iron", sides=6)
    f.block(-0.1, f.w + 0.1, 8.75, 9.0, 0.0, 0.18, "pk_wood_dark")
    # the tower's pyramid roof
    for r in m.rows_of("tower"):
        if r.get("group") == "haunted_house":
            c, s = r["pos"], r["size"]
            top = c[1] + s[1] / 2
            hipped(m, c[0], c[2], s[0] / 2 + 0.3, s[2] / 2 + 0.3, top, 4.5, "pk_shingles")
            for sg in (-1, 1):
                tf = Face(m, (c[0] - sg * s[0] / 2, 0.0, c[2] + sg * s[2] / 2), (0.0, 0.0, float(sg)), s[0], top)
                boarded(tf, s[0] / 2 - 0.6, s[0] / 2 + 0.6, top - 3.2, top - 1.2)
    # ---- the go-karts' boards (on the pit hut: PIT LANE over its door, GO KARTS on its roof)
    ph = Face(m, (-3.0, 0.0, -49.85), (0.0, 0.0, 1.0), 8.0, 3.0)
    sign_on(ph, S.set_sign("west_pit"), 4.0, 2.45, 0.0, 0.05, edge="pk_iron")
    gk = S.set_sign("west_karts")
    gw, gh = SIGN_SIZE[gk]
    sign_on(ph, gk, 4.0, 3.45, -0.6, -0.5, edge="pk_steel_yellow")
    for a in (4.0 - gw / 2 + 0.4, 4.0 + gw / 2 - 0.4):
        ph.block(a - 0.05, a + 0.05, 3.245, 3.45, -0.58, -0.52, "pk_iron")
    # ---- mini golf's hut, the snack stall, the arcade
    gh_ = Face(m, (-19.85, 0.0, 58.0), (1.0, 0.0, 0.0), 7.0, 3.0)
    gk2 = S.set_sign("west_golf")
    g2w = SIGN_SIZE[gk2][0]
    sign_on(gh_, gk2, 3.5, 3.45, -0.6, -0.5, edge="pk_wood_dark")           # (standing on the roof)
    for a in (3.5 - g2w / 2 + 0.4, 3.5 + g2w / 2 - 0.4):
        gh_.block(a - 0.05, a + 0.05, 3.245, 3.45, -0.58, -0.52, "pk_iron")
    st = Face(m, (-25.85, 0.0, 23.0), (1.0, 0.0, 0.0), 6.0, 3.0)
    sign_on(st, S.set_sign("west_stall"), 23.0 - 20.0, 2.45, 0.0, 0.05)
    ar = Face(m, (31.0, 0.0, 4.85), (0.0, 0.0, -1.0), 14.0, 4.0)
    sign_on(ar, S.set_sign("west_arcade"), 31.0 - 24.0, 2.55, 0.0, 0.05)
