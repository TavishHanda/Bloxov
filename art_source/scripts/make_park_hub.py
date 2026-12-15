"""The Hub's rides (map 3 art step 2, set-pieces): the carousel, the swings, the teacups and the kiddie train.

Carousel: a 16-sided canopy (painted rounding boards with mirror ovals, a brass cornice, a scalloped valance with
bulbs, a striped peaked roof up to a cupola with a finial and pennant, a sunburst ceiling under it), the centre
column in mirrored panels with brass corner posts and a light crest, brass poles with collars, the horses as horses
(body, chest, neck, head and ears, galloping legs, tail, saddle and cloth) in faded paints, CAROUSEL on the rounding
board front and back. Swings: a round mast, a 12-sided hat (rounding board, striped peak, finial, sunburst under it,
SWINGS on it), chairs (seat, back, arm rails, safety bar, footrest) on the chains. Teacups: round-cornered cups on
saucers with a handle, a bench round the inside and a wheel in the middle. Kiddie train: an engine (boiler, stack,
dome, cab, cow catcher, lamp) and three open cars, all on wheels. Signs: KIDDIE LAND and TEACUPS on the kiddie hut.

Gray box (tools/gen_park.py hub() and west_rides()) unchanged; parts in reach stay inside (or within 0.15 m of)
their boxes.
"""
import math
import os
import sys

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import park_kit as K                     # noqa: E402
import park_rides as R                   # noqa: E402
from park_rides import rod, tube, mat, sign, blob, prism, cone, panel2, local_pt   # noqa: E402

K.KIT["pk_horse_white"] = R.lattice_paint("9a9384", 0.85)
K.KIT["pk_horse_bay"] = R.lattice_paint("6f5038", 0.8)
K.KIT["pk_horse_grey"] = R.lattice_paint("6e6e6b", 0.8)

CAR = (10.0, 8.0)            # the carousel's centre (model x, z)
P16 = math.radians(-11.25)   # (a facet faces +z, -z, +x and -x)


def _skip(m, row):
    return True


# ------------------------------------------------------------------------------------------------ carousel
def core(m, row):
    c, s = row["pos"], row["size"]
    m.box(c, s, lambda n, mid, q: "pk_round_teal" if abs(n[1]) < 0.7 else "pk_steel_purple")
    y0, y1 = c[1] - s[1] / 2, c[1] + s[1] / 2
    h = s[0] / 2
    for sx in (-1, 1):
        for sz in (-1, 1):
            m.box((c[0] + sx * h, (y0 + y1) / 2, c[2] + sz * h), (0.16, y1 - y0, 0.16), mat("pk_brass"))
    for n in ((1, 0, 0), (-1, 0, 0), (0, 0, 1), (0, 0, -1)):
        q = (c[0] + n[0] * (h + 0.03), y1 - 0.3, c[2] + n[2] * (h + 0.03))
        m.box(q, (0.06, 0.4, s[2] - 0.2) if n[0] else (s[0] - 0.2, 0.4, 0.06), mat("pk_bulbs"))
        q = (c[0] + n[0] * (h + 0.03), y0 + 0.25, c[2] + n[2] * (h + 0.03))
        m.box(q, (0.06, 0.5, s[2] - 0.2) if n[0] else (s[0] - 0.2, 0.5, 0.06), mat("pk_fascia_red"))
    return True


def pole(m, row):
    c, s = row["pos"], row["size"]
    y0, y1 = c[1] - s[1] / 2, c[1] + s[1] / 2
    tube(m, (c[0], y0, c[2]), (c[0], y1, c[2]), 0.08, "pk_brass", sides=6)
    for y in (y0 + 0.08, y0 + 1.2, y0 + 2.4, y1 - 0.1):
        tube(m, (c[0], y - 0.05, c[2]), (c[0], y + 0.05, c[2]), 0.115, "pk_brass", sides=6)
    return True


HORSES = [("pk_horse_white", "pk_ride_red"), ("pk_horse_bay", "pk_ride_teal"), ("pk_horse_grey", "pk_ride_purple")]


def horse(m, row):
    i = m.rows_of("horse").index(row)
    coat, saddle = HORSES[i % 3]
    mane = "pk_wood_dark" if coat != "pk_horse_bay" else "pk_iron"

    def L(x, y, z):
        return local_pt(row, x, y, z)

    def bx(x, y, z, sx, sy, sz, mt):
        m.box(L(x, y, z), (sx, sy, sz), mat(mt), yaw=row["yaw"])
    bx(0, 0.0, -0.08, 0.34, 0.36, 0.86, coat)                 # body
    bx(0, 0.04, 0.42, 0.32, 0.34, 0.2, coat)                  # chest
    rod(m, L(0, 0.08, 0.45), L(0, 0.36, 0.6), 0.2, 0.24, coat)          # neck
    rod(m, L(0, 0.4, 0.56), L(0, 0.28, 0.78), 0.17, 0.19, coat)         # head (down to the muzzle)
    rod(m, L(0, 0.47, 0.5), L(0, 0.2, 0.42), 0.06, 0.12, mane)          # mane
    for x in (-0.05, 0.05):
        bx(x, 0.5, 0.56, 0.04, 0.08, 0.05, coat)              # ears
    for x in (-0.1, 0.1):                                      # legs: front reaching, back pushing
        rod(m, L(x, -0.12, 0.34), L(x, -0.3, 0.58), 0.08, 0.08, coat)
        rod(m, L(x, -0.3, 0.58), L(x, -0.45, 0.5), 0.07, 0.07, coat)
        rod(m, L(x, -0.12, -0.42), L(x, -0.44, -0.68), 0.08, 0.08, coat)
    rod(m, L(0, 0.1, -0.5), L(0, -0.25, -0.72), 0.07, 0.07, mane)        # tail
    bx(0, 0.2, -0.05, 0.38, 0.05, 0.34, saddle)              # saddle and its cloth
    for x in (-0.18, 0.18):
        bx(x, 0.08, -0.05, 0.02, 0.24, 0.3, saddle)
    return True


def canopy(m):
    cx, cz = CAR
    c = (cx, 0.0, cz)
    r, n = 8.0, 16
    # the rounding board (both sides), its cornice, the valance and bulbs
    lo, hi = R.ring_pts(c, r, 4.35, n, P16), R.ring_pts(c, r, 5.15, n, P16)
    for k in range(n):
        k1 = (k + 1) % n
        a = P16 + 2 * math.pi * (k + 0.5) / n
        nn = (math.cos(a), 0.0, math.sin(a))
        m.b.poly([lo[k], lo[k1], hi[k1], hi[k]], nn, "pk_round_red" if k % 2 else "pk_round_teal", m.uv())
        m.b.poly(R.behind([lo[k], lo[k1], hi[k1], hi[k]], nn), R.v_scale(nn, -1.0), "pk_fascia_red", m.uv())
        # scallops under it
        for j in range(2):
            t0, t1 = j / 2, (j + 1) / 2
            p0 = tuple(lo[k][q] + (lo[k1][q] - lo[k][q]) * t0 for q in range(3))
            p1 = tuple(lo[k][q] + (lo[k1][q] - lo[k][q]) * t1 for q in range(3))
            pm = tuple((p0[q] + p1[q]) / 2 for q in range(3))
            pts = [p0, p1, (p1[0] - (p1[0] - pm[0]) * 0.25, p1[1] - 0.22, p1[2] - (p1[2] - pm[2]) * 0.25),
                   (pm[0], pm[1] - 0.32, pm[2]),
                   (p0[0] - (p0[0] - pm[0]) * 0.25, p0[1] - 0.22, p0[2] - (p0[2] - pm[2]) * 0.25)]
            panel2(m, pts, nn, "pk_canopy_cream" if (k + j) % 2 else "pk_canopy_red")
            blob(m, (pm[0] + nn[0] * 0.04, pm[1] - 0.36, pm[2] + nn[2] * 0.04), 0.06, "pk_brass")
    prism(m, c, r + 0.08, 5.12, 5.24, n, "pk_brass", top="pk_brass", bottom="pk_brass", phase=P16)
    # the peaked roof, striped by facet, up to the cupola
    cone(m, c, r + 0.05, 5.24, 0.9, 6.35, n, "pk_canopy_cream", phase=P16, alt="pk_canopy_red")
    # the sunburst ceiling (under the gray box's canopy, 4.6 m) and the rounding board's top edge from inside
    ring = R.ring_pts(c, r, 4.6, n, P16)
    for k in range(n):
        k1 = (k + 1) % n
        m.b.poly([ring[k], ring[k1], (cx, 4.6, cz)], (0.0, -1.0, 0.0),
                 "pk_canopy_cream" if k % 2 else "pk_canopy_red", m.uv())
    # the cupola, its roof, the finial and a pennant
    prism(m, c, 0.88, 6.1, 6.75, 8, "pk_round_red", phase=math.pi / 8)
    cone(m, c, 0.9, 6.75, 0.0, 7.35, 8, "pk_canopy_red", phase=math.pi / 8, alt="pk_canopy_cream")
    tube(m, (cx, 7.3, cz), (cx, 8.2, cz), 0.035, "pk_brass", sides=6)
    blob(m, (cx, 7.45, cz), 0.12, "pk_brass")
    panel2(m, [(cx, 8.15, cz), (cx + 0.6, 8.0, cz), (cx, 7.85, cz)], (0.0, 0.0, 1.0), "pk_ride_red")
    # CAROUSEL on the front and back facets
    for sz in (1, -1):
        ap = r * math.cos(math.pi / n)
        sign(m, "carousel", (cx, 4.75, cz + sz * (ap + 0.03)), (0, 0, sz), 2.8, depth=0.04, back="pk_brass")


# ------------------------------------------------------------------------------------------------ swings
def swing_mast(m, row):
    c, s = row["pos"], row["size"]
    tube(m, (c[0], 0.3, c[2]), (c[0], c[1] + s[1] / 2, c[2]), 0.5, "pk_ride_teal", sides=12)
    tube(m, (c[0], 0.3, c[2]), (c[0], 0.42, c[2]), 0.6, "pk_steel_grey", sides=12)
    return True


def swing_hat(m):
    mast = m.rows_of("swing_mast")[0]
    cx, cz = mast["pos"][0], mast["pos"][2]
    c = (cx, 0.0, cz)
    n, r = 12, 4.3
    ph = math.radians(15.0)
    lo, hi = R.ring_pts(c, r, 7.8, n, ph), R.ring_pts(c, r, 8.7, n, ph)
    for k in range(n):
        k1 = (k + 1) % n
        a = ph + 2 * math.pi * (k + 0.5) / n
        nn = (math.cos(a), 0.0, math.sin(a))
        m.b.poly([lo[k], lo[k1], hi[k1], hi[k]], nn, "pk_round_teal", m.uv())
        m.b.poly(R.behind([lo[k], lo[k1], hi[k1], hi[k]], nn), R.v_scale(nn, -1.0), "pk_ride_teal", m.uv())
        pm = tuple((lo[k][q] + lo[k1][q]) / 2 for q in range(3))
        panel2(m, [lo[k], lo[k1], (pm[0], pm[1] - 0.3, pm[2])], nn, "pk_canopy_cream" if k % 2 else "pk_canopy_teal")
    prism(m, c, r + 0.06, 8.68, 8.78, n, "pk_brass", top="pk_brass", bottom="pk_brass", phase=ph)
    cone(m, c, r + 0.04, 8.78, 0.0, 10.0, n, "pk_canopy_cream", phase=ph, alt="pk_canopy_teal")
    ring = R.ring_pts(c, r, 8.0, n, ph)
    for k in range(n):
        m.b.poly([ring[k], ring[(k + 1) % n], (cx, 8.0, cz)], (0.0, -1.0, 0.0),
                 "pk_canopy_cream" if k % 2 else "pk_canopy_teal", m.uv())
    tube(m, (cx, 9.99, cz), (cx, 10.7, cz), 0.04, "pk_brass", sides=6)
    blob(m, (cx, 10.75, cz), 0.13, "pk_brass")
    for sz in (1, -1):
        ap = r * math.cos(math.pi / n)
        sign(m, "swings", (cx, 8.25, cz + sz * (ap + 0.03)), (0, 0, sz), 2.1, depth=0.04, back="pk_brass")


def swing_seat(m, row):
    c, s = row["pos"], row["size"]
    mast = m.rows_of("swing_mast")[0]
    dx, dz = c[0] - mast["pos"][0], c[2] - mast["pos"][2]
    dl = math.hypot(dx, dz) or 1.0
    o = (dx / dl, 0.0, dz / dl)                # outward
    t = (-o[2], 0.0, o[0])                     # along the ring
    yaw = math.degrees(math.atan2(o[0], o[2]))
    y0, y1 = c[1] - s[1] / 2, c[1] + s[1] / 2
    h = s[0] / 2 - 0.02

    def P(a, y, b):
        return (c[0] + o[0] * a + t[0] * b, y, c[2] + o[2] * a + t[2] * b)
    seat = "pk_ride_red" if row["colour"] == "red" else "pk_ride_yellow"
    m.box(P(0.0, y0 + 0.16, 0.0), (2 * h, 0.07, 2 * h), mat(seat), yaw=yaw, cull=False)                 # the seat
    m.box(P(h - 0.04, (y0 + 0.16 + y1) / 2, 0.0), (2 * h, y1 - y0 - 0.16, 0.07), mat(seat), yaw=yaw, cull=False)  # its back
    for b in (-h + 0.03, h - 0.03):                                                       # arm rails
        rod(m, P(h - 0.05, y0 + 0.42, b), P(-h + 0.06, y0 + 0.42, b), 0.04, 0.04, "pk_steel_grey")
        rod(m, P(-h + 0.06, y0 + 0.42, b), P(-h + 0.06, y0 + 0.18, b), 0.04, 0.04, "pk_steel_grey")
    rod(m, P(-h + 0.06, y0 + 0.42, -h + 0.03), P(-h + 0.06, y0 + 0.42, h - 0.03), 0.04, 0.04, "pk_steel_grey")
    rod(m, P(-h + 0.1, y0 + 0.13, 0.0), P(-h + 0.04, y0 + 0.04, 0.0), 0.04, 0.04, "pk_steel_grey")       # footrest
    m.box(P(-h + 0.04, y0 + 0.04, 0.0), (0.4, 0.04, 0.06), mat("pk_steel_grey"), yaw=yaw, cull=False)
    for a in (-h + 0.06, h - 0.06):                                                       # the chains' four legs
        for b in (-h + 0.03, h - 0.03):
            R.chain(m, P(a, y0 + 0.42 if a < 0 else y1 - 0.02, b), P(0.0, y1 + 0.02, 0.28 if b > 0 else -0.28), 0.03)
    return True


# ------------------------------------------------------------------------------------------------ teacups
def squircle(c, a, y, p, n=20):
    pts = []
    for k in range(n):
        t = 2 * math.pi * (k + 0.5) / n
        ct, st = math.cos(t), math.sin(t)
        pts.append((c[0] + a * math.copysign(abs(ct) ** (2 / p), ct), y, c[2] + a * math.copysign(abs(st) ** (2 / p), st)))
    return pts


def loft(m, rings, mt, inside=None):
    uv = m.uv()
    for r0, r1 in zip(rings, rings[1:]):
        n = len(r0)
        for k in range(n):
            k1 = (k + 1) % n
            pts = [r0[k], r0[k1], r1[k1], r1[k]]
            e1, e2 = R.v_sub(pts[1], pts[0]), R.v_sub(pts[3], pts[0])
            nn = R.norm(R.cross(e2, e1))
            mid = tuple(sum(p[q] for p in pts) / 4 for q in range(3))
            cen = (sum(p[0] for p in r0) / n, mid[1], sum(p[2] for p in r0) / n)
            if R.dot(nn, R.v_sub(mid, cen)) < 0:
                nn = R.v_scale(nn, -1.0)
            m.b.poly(pts, nn, mt, uv)
            if inside:
                m.b.poly(R.behind(pts, nn), R.v_scale(nn, -1.0), inside, uv)


def teacup(m, row):
    c, s = row["pos"], row["size"]
    y0, y1 = c[1] - s[1] / 2, c[1] + s[1] / 2
    paint = "pk_ride_purple" if row["colour"] == "purple" else "pk_ride_yellow"
    a = s[0] / 2
    # the saucer
    sau = [squircle(c, a, y0, 4.0), squircle(c, a, y0 + 0.1, 4.0), squircle(c, a - 0.12, y0 + 0.14, 4.0)]
    loft(m, sau, "pk_ride_white")
    m.b.poly(sau[-1], (0.0, 1.0, 0.0), "pk_ride_white", m.uv())
    # the cup: narrow foot, belly, rim (inside in pale paint)
    cup = [squircle(c, a - 0.32, y0 + 0.14, 3.0), squircle(c, a - 0.08, y0 + 0.5, 3.4), squircle(c, a, y1, 3.6)]
    loft(m, cup, paint, inside="pk_ride_white")
    rim = squircle(c, a, y1, 3.6)
    rim_in = squircle(c, a - 0.07, y1, 3.6)
    for k in range(len(rim)):
        k1 = (k + 1) % len(rim)
        m.b.poly([rim[k], rim[k1], rim_in[k1], rim_in[k]], (0.0, 1.0, 0.0), "pk_brass", m.uv())
    # the floor inside, a bench round it, the wheel in the middle
    m.b.poly(squircle(c, a - 0.18, y0 + 0.36, 3.0), (0.0, 1.0, 0.0), "pk_planks_dark", m.uv())
    loft(m, [squircle(c, a - 0.08, y0 + 0.62, 3.4), squircle(c, a - 0.42, y0 + 0.62, 3.0)], "pk_ride_red")
    tube(m, (c[0], y0 + 0.36, c[2]), (c[0], y0 + 0.8, c[2]), 0.08, "pk_steel_grey", sides=6)
    tube(m, (c[0], y0 + 0.8, c[2]), (c[0], y0 + 0.86, c[2]), 0.34, "pk_steel_grey", sides=10)
    # the handle (on the side away from the ride's middle)
    mid = [r for r in m.rows_of("teacup_base")]
    mx = sum(r["pos"][0] for r in mid) / len(mid)
    mz = sum(r["pos"][2] for r in mid) / len(mid)
    dx, dz = c[0] - mx, c[2] - mz
    dl = math.hypot(dx, dz) or 1.0
    ox, oz = dx / dl, dz / dl
    if abs(ox) > abs(oz):
        ox, oz = math.copysign(1.0, ox), 0.0
    else:
        ox, oz = 0.0, math.copysign(1.0, oz)

    def H(d, y):
        return (c[0] + ox * d, y, c[2] + oz * d)
    rod(m, H(a - 0.08, y1 - 0.12), H(a + 0.1, y1 - 0.16), 0.08, 0.08, paint)
    rod(m, H(a + 0.1, y1 - 0.16), H(a + 0.1, y0 + 0.5), 0.08, 0.08, paint)
    rod(m, H(a + 0.1, y0 + 0.5), H(a - 0.1, y0 + 0.42), 0.08, 0.08, paint)
    return True


# ------------------------------------------------------------------------------------------------ kiddie train
def train(m, row):
    cars = sorted(m.rows_of("kiddie_train"), key=lambda r: r["pos"][0])
    i = cars.index(row)
    c, s = row["pos"], row["size"]
    hx, hz = s[0] / 2, s[2] / 2
    paint = ("pk_ride_red", "pk_ride_yellow", "pk_ride_teal", "pk_ride_purple")[i]
    m.box((c[0], 0.4, c[2]), (s[0] - 0.1, 0.24, s[2] - 0.36), mat("pk_iron"))            # chassis
    for x in (-hx + 0.4, hx - 0.4):
        for z in (-hz + 0.08, hz - 0.08):
            tube(m, (c[0] + x, 0.29, c[2] + z - 0.05), (c[0] + x, 0.29, c[2] + z + 0.05), 0.23, "pk_iron", sides=10)
    for z in (-hz + 0.08, hz - 0.08):          # the rails under the car (on the ground, inside its box)
        m.box((c[0], 0.03, c[2] + z), (s[0], 0.06, 0.07), mat("pk_steel_grey"))
    if i == 0:
        # the engine, facing -x: boiler, stack, dome, lamp, cab at the back, cow catcher
        tube(m, (c[0] - hx + 0.1, 0.86, c[2]), (c[0] + 0.25, 0.86, c[2]), 0.34, paint, sides=10)
        tube(m, (c[0] - hx + 0.06, 0.86, c[2]), (c[0] - hx + 0.12, 0.86, c[2]), 0.36, "pk_iron", sides=10)
        tube(m, (c[0] - hx + 0.45, 1.15, c[2]), (c[0] - hx + 0.45, 1.28, c[2]), 0.1, "pk_iron", sides=8, r1=0.17)
        blob(m, (c[0] - 0.25, 1.2, c[2]), 0.1, "pk_brass")
        for sz in (-1, 1):                     # side tanks along the boiler, out to the car's sides
            m.box((c[0] - 0.3, 0.8, c[2] + sz * (hz - 0.3)), (1.2, 0.5, 0.5), mat(paint))
        blob(m, (c[0] - hx + 0.05, 1.08, c[2]), 0.07, "pk_brass")
        m.box((c[0] + 0.62, 0.92, c[2]), (0.9, 0.74, s[2] - 0.1), lambda n, mid, q: "pk_glass_dark" if (
            abs(n[2]) > 0.7 and mid[1] > 1.0) else paint)
        m.box((c[0] + 0.62, 1.29, c[2]), (1.0, 0.04, s[2]), mat("pk_ride_white"))
        for z in (-0.5, 0.0, 0.5):
            rod(m, (c[0] - hx + 0.02, 0.18, c[2] + z * 0.9), (c[0] - hx + 0.2, 0.55, c[2] + z * 0.5), 0.06, 0.06, "pk_iron")
    else:
        # an open car: a tub with a bench inside
        y0, y1 = 0.52, 1.25
        t = 0.08
        for sx in (-1, 1):
            m.box((c[0] + sx * (hx - 0.1 - t / 2), (y0 + y1) / 2, c[2]), (t, y1 - y0, s[2] - 0.1), mat(paint))
        for sz in (-1, 1):
            m.box((c[0], (y0 + y1) / 2, c[2] + sz * (hz - 0.05 - t / 2)), (s[0] - 0.2 - 2 * t, y1 - y0, t), mat(paint))
        m.box((c[0], (y0 + y1) / 2 - 0.05, c[2]), (0.5, y1 - y0 - 0.1, s[2] - 0.3), mat("pk_planks"))
        m.box((c[0], y0 + 0.02, c[2]), (s[0] - 0.3, 0.04, s[2] - 0.3), mat("pk_planks_dark"))
    if i + 1 < len(cars):                       # the coupling to the next car
        rod(m, (c[0] + hx - 0.05, 0.42, c[2]), (cars[i + 1]["pos"][0] - hx + 0.05, 0.42, c[2]), 0.08, 0.08, "pk_iron")
    return True


STYLES = {"carousel_canopy": _skip, "carousel_top": _skip, "carousel_core": core, "carousel_pole": pole,
          "horse": horse, "swing_hat": _skip, "swing_mast": swing_mast, "swing_seat": swing_seat, "teacup": teacup,
          "kiddie_train": train}


def signs(m):
    walls = [r for r in m.data["boxes"] if r.get("group") == "kiddie_hut" and r["kind"] == "wall"]
    # the hut (x -24 .. -16, z -20 .. -14): KIDDIE LAND over its south door (x -20), TEACUPS on its west wall
    sign(m, "kiddie", (-20.0, 2.68, -14.0 + 0.15 + 0.04), (0, 0, 1), 3.6, depth=0.08)
    sign(m, "teacups", (-24.0 - 0.15 - 0.04, 2.1, -17.0), (-1, 0, 0), 2.4, depth=0.08)
    return walls


def details(m):
    canopy(m)
    swing_hat(m)
    signs(m)
