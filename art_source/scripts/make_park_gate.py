"""The Main Gate's set-pieces (park art step 2, agent D): the entrance arch with the park's name standing on it
(placeholder name WONDERLAND PARK) and a WELCOME board hung under it, rows of bulbs under its soffit; the turnstiles
(a cabinet and a tripod rotor inside each gray box); the clock tower's steep slate roof over the clocks, gilt
frames and 3D hands on the dials, a brick cornice; the ticket booths' hipped roofs and TICKETS boards; the gift shop's
and ticket office's signs and cornices; the topiary stands' moulded plinths.

Local metres: x = u - 181, z = v - 310 (the model's origin is world (1, 130)).
"""
import math

import park_shops as S
from park_shops import Face, solid, rod, frustum, SIGN_SIZE
from make_building import norm, cross, v_sub, v_scale


def X(u):
    return u - 181.0


def Z(v):
    return v - 310.0


def arch_style(m, row):
    """The arch: a red beam with gilt bands on its faces, a plank soffit."""
    def st(n, mid, q):
        if n[1] > 0.7:
            return "pk_roof_tar"
        if n[1] < -0.7:
            return "pk_planks_dark"
        return [(0.0, 1e9, 0.0, 0.12, "pk_steel_yellow"), (0.0, 1e9, 0.12, 0.88, "pk_steel_red"),
                (0.0, 1e9, 0.88, 1.0, "pk_steel_yellow")]
    m.box(row["pos"], row["size"], st)
    return True


def turnstile(m, row):
    """A tripod turnstile: a steel cabinet on the box's west half, the rotor's hub on its side, three arms (the top
    one across the lane), all inside the gray box."""
    c, s = row["pos"], row["size"]
    x0, y0, z0 = c[0] - s[0] / 2, c[1] - s[1] / 2, c[2] - s[2] / 2
    m.box((x0 + 0.15, y0 + 0.47, c[2]), (0.3, 0.94, s[2]),
          lambda n, mid, q: "pk_steel_grey" if n[1] < 0.7 else "pk_deck_steel")
    m.box((x0 + 0.15, y0 + 0.97, c[2]), (0.32, 0.06, s[2] - 0.04), solid("pk_iron"))      # the lid's rim
    hub = (x0 + 0.33, y0 + 0.8, c[2] + 0.05)
    frustum(m, (x0 + 0.3, hub[1] - 0.06, hub[2]), 0.07, 0.07, 0.12, "pk_iron", sides=6, bottom=True)
    e1, e2 = (1.0, 0.0, 0.0), norm((0.0, -1.0, 0.7))
    for k in range(3):
        t = 2 * math.pi * k / 3
        d = tuple(math.cos(t) * e1[i] + math.sin(t) * e2[i] for i in range(3))
        end = tuple(hub[i] + d[i] * 0.26 for i in range(3))
        rod(m, hub, end, 0.035, "pk_steel_grey")
    m.box((x0 + 0.15, y0 + 0.75, c[2] - s[2] / 2 + 0.002), (0.12, 0.08, 0.004), solid("pk_steel_teal"), cull=False)
    return True


def topiary_stand(m, row):
    """A topiary stand: a moulded plinth (base, a sunk panel body, a capping slab), inside its box."""
    c, s = row["pos"], row["size"]
    y0 = c[1] - s[1] / 2
    m.box((c[0], y0 + 0.15, c[2]), (s[0], 0.3, s[2]), lambda n, mid, q: None if n[1] < -0.7 else "pk_conc_dark")
    m.box((c[0], y0 + 1.225, c[2]), (s[0] - 0.16, 1.85, s[2] - 0.16),
          lambda n, mid, q: None if abs(n[1]) > 0.7 else "pk_block_grey")
    m.box((c[0], y0 + 2.275, c[2]), (s[0], 0.25, s[2]), lambda n, mid, q: "pk_coping")
    return True


STYLES = {"arch": arch_style, "turnstile": turnstile, "topiary_stand": topiary_stand}


def sign_on(f, key, a_mid, y0, d0=0.0, d1=0.04, both=False, edge="pk_iron"):
    bw, bh = SIGN_SIZE[key]
    cell, rect = S.SHEETS.regions[key]
    from make_building import uv_fit, dot
    n = f.n

    def st(nn, mid, q):
        if dot(nn, n) > 0.9 or (both and dot(nn, n) < -0.9):
            return (cell, uv_fit(rect))
        return edge
    f.block(a_mid - bw / 2, a_mid + bw / 2, y0, y0 + bh, d0, d1, st)
    return bw, bh


def gable_roof(m, x0, x1, z0, z1, y0, ridge, mat, axis="z", eave=0.3):
    """A gable roof over x0..x1, z0..z1 from y0 (the eaves) to the ridge height, its ridge along `axis`; the gable
    ends closed in brick."""
    if axis == "z":
        xm = (x0 + x1) / 2
        for sx in (-1, 1):
            xe = (x0 - eave) if sx < 0 else (x1 + eave)
            pts = [(xe, y0 - eave * (ridge - y0) / ((x1 - x0) / 2), z0 - eave), (xe, y0 - eave * (ridge - y0) /
                   ((x1 - x0) / 2), z1 + eave), (xm, ridge, z1 + eave), (xm, ridge, z0 - eave)]
            nn = norm(cross(v_sub(pts[1], pts[0]), v_sub(pts[3], pts[0])))
            if nn[1] < 0:
                nn = v_scale(nn, -1.0)
            m.b.poly(pts, nn, mat, m.uv())
            S.back_poly(m, pts, nn, "pk_planks_dark")
        for z, sz in ((z0, -1), (z1, 1)):
            m.b.poly([(x0, y0, z), (x1, y0, z), (xm, ridge - (ridge - y0) * 0.0, z)], (0.0, 0.0, sz), "pk_brick",
                     m.uv())


def hipped(m, cx, cz, hx, hz, y0, h, mat, finial=True):
    apex = (cx, y0 + h, cz)
    cs = [(cx - hx, y0, cz - hz), (cx + hx, y0, cz - hz), (cx + hx, y0, cz + hz), (cx - hx, y0, cz + hz)]
    for i in range(4):
        a, b = cs[i], cs[(i + 1) % 4]
        nn = norm(cross(v_sub(b, a), v_sub(apex, a)))
        if nn[1] < 0:
            nn = v_scale(nn, -1.0)
        m.b.poly([a, b, apex], nn, mat, m.uv())
    m.b.poly(cs, (0.0, -1.0, 0.0), "pk_planks_dark", m.uv())
    if finial:
        # (the post's foot narrows to the apex point and the spike sits on the post's top: each piece meets the next)
        frustum(m, apex, 0.012, 0.05, 0.35, "pk_brass", sides=6)
        frustum(m, (apex[0], apex[1] + 0.35, apex[2]), 0.1, 0.0, 0.25, "pk_brass", sides=6, bottom=True)


def details(m):
    # ---- the arch: the park's name standing on it, bulbs under it, the WELCOME board
    ax0, ax1, az0, az1, ay0, ay1 = X(174), X(186), Z(300), Z(311), 5.5, 6.5
    south = Face(m, (ax0, 0.0, az1), (0.0, 0.0, 1.0), ax1 - ax0, ay1)
    key = S.set_sign("gate_name")
    bw, bh = SIGN_SIZE[key]
    mid = (ax1 - ax0) / 2
    # the name board stands on the arch, 40 cm in from its south edge, painted both sides, in a gilt frame
    sign_on(south, key, mid, ay1 + 0.35, -0.55, -0.4, both=True, edge="pk_steel_red")
    for a0, a1, y0, y1 in ((mid - bw / 2 - 0.15, mid + bw / 2 + 0.15, ay1 + 0.2, ay1 + 0.35),
                           (mid - bw / 2 - 0.15, mid + bw / 2 + 0.15, ay1 + 0.35 + bh, ay1 + 0.5 + bh),
                           (mid - bw / 2 - 0.15, mid - bw / 2, ay1 + 0.35, ay1 + 0.35 + bh),
                           (mid + bw / 2, mid + bw / 2 + 0.15, ay1 + 0.35, ay1 + 0.35 + bh)):
        south.block(a0, a1, y0, y1, -0.58, -0.37, "pk_steel_yellow")
    for a in (mid - bw / 2 + 0.6, mid + bw / 2 - 0.6):                 # its legs down onto the arch
        south.block(a - 0.08, a + 0.08, ay1, ay1 + 0.2, -0.56, -0.39, "pk_iron")
    # a crest of bulbs along its top
    a = mid - bw / 2
    while a <= mid + bw / 2 + 0.01:
        south.block(a - 0.06, a + 0.06, ay1 + 0.5 + bh, ay1 + 0.62 + bh, -0.53, -0.42, "pk_cloth_cream")
        a += 0.5
    # bulbs under the soffit, two rows along the lanes
    for zr in (az0 + 1.0, az1 - 1.0):
        x = ax0 + 0.5
        while x < ax1 - 0.3:
            m.box((x, ay0 - 0.05, zr), (0.1, 0.1, 0.1), solid("pk_cloth_cream"), cull=False)
            x += 0.6
    # WELCOME hung under the arch's south edge on two rods (bottom at 4.6 m: out of reach)
    wk = S.set_sign("gate_welcome")
    ww, wh = SIGN_SIZE[wk]
    sign_on(south, wk, mid, ay0 - 0.35 - wh, -0.65, -0.6, both=True, edge="pk_steel_red")
    for a in (mid - ww / 2 + 0.2, mid + ww / 2 - 0.2):
        rod(m, south.P(a, ay0 - 0.35, -0.625), south.P(a, ay0, -0.625), 0.03, "pk_iron")
    # ENTRANCE / EXIT boards over the lanes (on the arch's north face: the way out)
    north = Face(m, (ax1, 0.0, az0), (0.0, 0.0, -1.0), ax1 - ax0, ay1)
    ek = S.set_sign("gate_exit")
    sign_on(north, ek, mid, ay0 + 0.3, 0.0, 0.04)
    nk = S.set_sign("gate_entry")
    sign_on(south, nk, mid - 3.3, ay0 + 0.3, 0.0, 0.04)
    sign_on(south, nk, mid + 3.3, ay0 + 0.3, 0.0, 0.04)

    # ---- the clock tower: a steep slate roof between the clocks, a brick cornice, the dials' frames and hands
    tx0, tx1, tz0, tz1, top = X(186), X(194), Z(297), Z(311), 19.45
    m.box(((tx0 + tx1) / 2, top - 0.35, (tz0 + tz1) / 2), (tx1 - tx0 + 0.3, 0.3, tz1 - tz0 + 0.3),
          lambda n, mid, q: None if n[1] > 0.7 else ("pk_coping" if n[1] < -0.7 else "pk_coping"), cull=False)
    gable_roof(m, tx0 + 0.3, tx1 - 0.3, tz0 - 0.15, tz1 + 0.15, top + 0.05, 26.0, "pk_shingles", eave=0.25)
    # stone string courses and quoins up the brick shaft (all above 5 m: out of reach)
    for f in (Face(m, (tx0 - 0.15, 0.0, tz1 + 0.15), (0.0, 0.0, 1.0), tx1 - tx0 + 0.3, top),
              Face(m, (tx1 + 0.15, 0.0, tz0 - 0.15), (0.0, 0.0, -1.0), tx1 - tx0 + 0.3, top),
              Face(m, (tx1 + 0.15, 0.0, tz1 + 0.15), (1.0, 0.0, 0.0), tz1 - tz0 + 0.3, top),
              Face(m, (tx0 - 0.15, 0.0, tz0 - 0.15), (-1.0, 0.0, 0.0), tz1 - tz0 + 0.3, top)):
        for y in (8.0, 12.5):
            f.block(-0.05, f.w + 0.05, y, y + 0.3, 0.0, 0.05, "pk_coping")
        for a0, a1 in ((-0.05, 0.55), (f.w - 0.55, f.w + 0.05)):
            y = 7.0
            while y < top - 0.8:
                if not (7.6 < y < 8.6 or 12.1 < y < 13.1):
                    f.block(a0 if (int(y / 0.6) % 2 == 0) else a0 + (0.0 if a0 < 0 else 0.2),
                            a1 if (int(y / 0.6) % 2 == 0) else a1 - (0.2 if a0 < 0 else 0.0),
                            y, y + 0.5, 0.0, 0.04, "pk_block_buff")
                y += 0.6
    # stone knee brackets under the clock balcony (it hangs off the tower's south face)
    for x in (tx0 + 0.4, (tx0 + tx1) / 2, tx1 - 0.4):
        for k in range(4):
            dz = 0.6 * (k + 1)
            m.box((x, 15.755 - 0.175 - 0.35 * (3 - k), tz1 + 0.15 + dz / 2), (0.3, 0.35, dz), solid("pk_coping"))
    for z in (tz0 - 0.15, tz1 + 0.15):                                  # the ridge's finials
        frustum(m, ((tx0 + tx1) / 2, 25.9, z), 0.06, 0.06, 0.9, "pk_iron", sides=6)
        frustum(m, ((tx0 + tx1) / 2, 26.8, z), 0.14, 0.0, 0.3, "pk_brass", sides=6, bottom=True)
    rod(m, ((tx0 + tx1) / 2, 26.02, tz0 + 0.35), ((tx0 + tx1) / 2, 26.02, tz1 - 0.35), 0.12, "pk_iron")   # ridge cap
    for r in m.rows_of("clock_face"):
        c, s = r["pos"], r["size"]
        sg = 1 if c[2] > (tz0 + tz1) / 2 else -1
        n = (0.0, 0.0, float(sg))
        fz = c[2] + sg * s[2] / 2
        f = Face(m, (c[0] - sg * s[0] / 2, c[1] - s[1] / 2, fz), n, s[0], s[1])
        for a0, a1, y0, y1 in ((-0.12, s[0] + 0.12, -0.12, 0.0), (-0.12, s[0] + 0.12, s[1], s[1] + 0.12),
                               (-0.12, 0.0, 0.0, s[1]), (s[0], s[0] + 0.12, 0.0, s[1])):
            f.block(a0, a1, y0, y1, -0.05, 0.06, "pk_brass")
        # hands at ten to six over the painted ones: the hub at the dial's centre
        cx, cy = s[0] / 2, s[1] / 2
        for ang, L, w in ((math.radians(-60), 1.15, 0.09), (math.radians(175), 0.8, 0.12)):
            ex, ey = cx + math.sin(ang) * L, cy + math.cos(ang) * L
            rod(m, f.P(cx, cy, 0.04), f.P(ex, ey, 0.04), w, "pk_iron")
        f.block(cx - 0.08, cx + 0.08, cy - 0.08, cy + 0.08, 0.0, 0.08, "pk_brass")
        # a little pediment hood over the dial
        hood = [f.P(-0.25, s[1] + 0.12, 0.3), f.P(s[0] + 0.25, s[1] + 0.12, 0.3), f.P(cx, s[1] + 0.75, 0.3)]
        m.b.poly(hood, n, "pk_steel_red", m.uv())
        for p0, p1 in ((hood[0], hood[2]), (hood[2], hood[1])):
            q0, q1 = (p0[0], p0[1], p0[2] - sg * 0.32), (p1[0], p1[1], p1[2] - sg * 0.32)
            nn = norm(cross(v_sub(p1, p0), v_sub(q0, p0)))
            if nn[1] < 0:
                nn = v_scale(nn, -1.0)
            m.b.poly([p0, p1, q1, q0], nn, "pk_shingles", m.uv())
        m.b.poly([hood[0], hood[1], (hood[1][0], hood[1][1], hood[1][2] - sg * 0.32),
                  (hood[0][0], hood[0][1], hood[0][2] - sg * 0.32)], (0.0, -1.0, 0.0), "pk_planks_dark", m.uv())

    # ---- the gift shop and the ticket office: signs over their doors and windows, cornices
    gs = Face(m, (X(156), 0.0, Z(311) + 0.15), (0.0, 0.0, 1.0), X(173.7) - X(156) + 0.15, 5.75)
    sign_on(gs, S.set_sign("gate_gifts"), X(164) - X(156), 2.75, 0.0, 0.05)
    gs.block(-0.15, gs.w + 0.1, 5.45, 5.75, 0.0, 0.16, "pk_coping")
    gn = Face(m, (X(173.7) + 0.15, 0.0, Z(300) - 0.15), (0.0, 0.0, -1.0), X(173.7) - X(156) + 0.3, 5.75)
    sign_on(gn, S.set_sign("gate_gifts"), X(173.7) + 0.15 - X(165), 2.75, 0.0, 0.05)
    to = Face(m, (X(194.3) - 0.15, 0.0, Z(311) + 0.15), (0.0, 0.0, 1.0), X(204) - X(194.3) + 0.3, 4.0)
    sign_on(to, S.set_sign("gate_office"), X(199) - X(194.3) + 0.15, 2.5, 0.0, 0.05)
    to.block(-0.1, to.w + 0.1, 3.75, 4.0, 0.0, 0.14, "pk_coping")

    # ---- the ticket booths: a hipped tin roof with a finial, a TICKETS board on posts over the south window
    for u in (146, 208):
        x0, x1, z0, z1 = X(u), X(u + 6), Z(312), Z(319)
        hipped(m, (x0 + x1) / 2, (z0 + z1) / 2, 3.35, 3.85, 2.85, 1.3, "pk_roof_red")
        f = Face(m, (x0 - 0.15, 0.0, z1 + 0.15), (0.0, 0.0, 1.0), 6.3, 2.6)
        sign_on(f, S.set_sign("gate_tickets"), 3.15, 2.2, 0.0, 0.05, edge="pk_steel_teal")   # (on the lintel: none
        # of its unpainted back over the window)
        fn = Face(m, (x1 + 0.15, 0.0, z0 - 0.15), (0.0, 0.0, -1.0), 6.3, 2.6)
        fn.block(1.5, 4.8, 2.35, 2.6, 0.0, 0.04, "pk_steel_yellow")
