"""The Sky Wheel (map 3 art step 2, set-piece): a 40 m Ferris wheel, faded white steel gone to rust at the joints.

Two round rims (48 sides each, on the gray box's radius) trussed to an inner ring with zig-zag diagonals, cross bars
between the rims (above head height), 24 tension spokes a rim from the far end of the hub to the near rim (crossing,
as on a real wheel), a red hub drum on the axle, A-frame legs as round tubes with two cross struts a side and
footings, the twelve gondolas as closed cabins (painted body, window band with corner posts, a capped roof)
hanging from cross axles between the rims, the name on a board hung under a cross bar between the front legs and
over the control hut's door, real rails on the service tower's platform.

Gray box (tools/gen_park.py sky_wheel()) unchanged; the rims and gondolas are drawn on its boxes, the extra truss,
spokes and struts are out of reach (over 3 m up, or over the platform's reach).
"""
import math
import os
import sys

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import park_kit as K                     # noqa: E402
import park_rides as R                   # noqa: E402
from park_rides import rod, tube, mat, sign, railing, blob   # noqa: E402

C = (-9.0, 20.0, -4.0)       # the wheel's centre (model space)
RIM = 18.0
INNER = 16.6
DZ = 1.2                     # the rims' half spacing


def _skip(m, row):
    return True


def gondola(m, row):
    c, s = row["pos"], row["size"]
    body = "pk_ride_teal" if row["colour"] == "teal" else "pk_ride_yellow"
    hx, hy, hz = s[0] / 2, s[1] / 2, s[2] / 2
    y0, y1 = c[1] - hy, c[1] + hy
    # the body (lower 45 %), the window band, the roof band; corner posts 2 cm proud
    yb, yw = y0 + 0.45 * s[1], y1 - 0.22

    def st(n, mid, q):
        if n[1] > 0.7:
            return "pk_ride_white"
        if n[1] < -0.7:
            return body
        return [(0.0, 9.0, 0.0, yb - y0, body), (0.0, 9.0, yb - y0, yw - y0, "pk_glass_dark"),
                (0.0, 9.0, yw - y0, 9.0, "pk_ride_white")]
    m.box(c, s, st)
    for sx in (-1, 1):
        for sz in (-1, 1):
            m.box((c[0] + sx * (hx - 0.05), (yb + yw) / 2, c[2] + sz * (hz - 0.05)), (0.14, yw - yb, 0.14), mat(body))
    for sx in (-1, 1):            # a rail along the window sill, front and back, and the door's handle bar
        m.box((c[0], yb + 0.02, c[2] + sx * (hz + 0.01)), (s[0] - 0.1, 0.08, 0.06), mat("pk_ride_white"))
        m.box((c[0] + sx * (hx + 0.01), yb + 0.02, c[2]), (0.06, 0.08, s[2] - 0.1), mat("pk_ride_white"))
    # the capped roof (a low pyramid) and the hanger up to the cross axle between the rims
    R.cone(m, (c[0], 0, c[2]), 1.0, y1, 0.0, y1 + 0.12, 4, "pk_ride_white", phase=math.pi / 4)
    pivot = y1 + 0.5
    tube(m, (c[0], y1 + 0.05, c[2]), (c[0], pivot, c[2]), 0.07, "pk_steel_grey", sides=6)
    tube(m, (c[0], pivot, C[2] - DZ), (c[0], pivot, C[2] + DZ), 0.08, "pk_steel_grey", sides=6)
    return True


def leg(m, row):
    c = row["pos"]
    p0, p1 = R.local_pt(row, 0, 0, -row["size"][2] / 2), R.local_pt(row, 0, 0, row["size"][2] / 2)
    tube(m, p0, p1, 0.36, "pk_ride_white", sides=8)
    lo = p0 if p0[1] < p1[1] else p1
    m.box((lo[0], 0.03, lo[2]), (1.3, 0.06, 1.3), mat("pk_conc_dark"))
    return True


def axle(m, row):
    tube(m, (C[0], C[1], C[2] - 3.5), (C[0], C[1], C[2] + 3.5), 0.95, "pk_ride_red", sides=10)
    for dz in (-DZ, DZ):
        tube(m, (C[0], C[1], C[2] + dz - 0.3), (C[0], C[1], C[2] + dz + 0.3), 1.7, "pk_ride_red", sides=12)
    for dz in (-3.5, 3.5):
        tube(m, (C[0], C[1], C[2] + dz - 0.15 * (1 if dz > 0 else -1)), (C[0], C[1], C[2] + dz + 0.1 * (1 if dz > 0 else -1)),
             1.25, "pk_steel_grey", sides=10)
    return True


def rail_row(m, row):
    railing(m, row)
    return True


STYLES = {"wheel_rim": _skip, "wheel_spoke": _skip, "gondola": gondola, "wheel_leg": leg, "wheel_axle": axle,
          "rail": rail_row}


def P(a, r, dz):
    return (C[0] + r * math.cos(a), C[1] + r * math.sin(a), C[2] + dz)


def wheel(m):
    n = 48
    for dz in (-DZ, DZ):
        for k in range(n):
            a0, a1 = 2 * math.pi * k / n, 2 * math.pi * (k + 1) / n
            ext = 0.06                     # (a hair past each node: no gaps at the joins)
            w = 0.38 if k % 2 else 0.4       # (alternate widths: overlapping ends never share a plane)
            rod(m, P(a0 - ext / RIM, RIM, dz), P(a1 + ext / RIM, RIM, dz), w, w,
                "pk_ride_white" if k % 2 else "pk_ride_red")
            if C[1] + INNER * math.sin(a0) > 3.0 or C[1] + INNER * math.sin(a1) > 3.0:
                rod(m, P(a0 - ext / INNER, INNER, dz), P(a1 + ext / INNER, INNER, dz), w * 0.55, w * 0.55, "pk_ride_white")
            # the truss: a diagonal from the inner ring to the rim, every segment the other way
            q0, q1 = (P(a0, INNER, dz), P(a1, RIM - 0.15, dz)) if k % 2 else (P(a1, INNER, dz), P(a0, RIM - 0.15, dz))
            if min(q0[1], q1[1]) > 3.3:
                rod(m, q0, q1, 0.12, 0.12, "pk_ride_white")
            if C[1] + INNER * math.sin(a0) > 3.3 and C[1] + RIM * math.sin(a0) > 3.0:
                rod(m, P(a0, INNER, dz), P(a0, RIM - 0.15, dz), 0.14, 0.14, "pk_ride_white")
    # cross bars between the rims at every other node (out of reach), and the spokes
    pivots = [(g["pos"][0], g["pos"][1] + g["size"][1] / 2 + 0.5) for g in m.rows_of("gondola")]
    for k in range(0, n, 2):
        a = 2 * math.pi * k / n
        q = P(a, RIM - 0.1, 0.0)
        if any(math.hypot(q[0] - px, q[1] - py) < 0.4 for px, py in pivots):
            continue                       # (a gondola's own pivot shaft runs there)
        if C[1] + RIM * math.sin(a) > 3.2:
            rod(m, P(a, RIM - 0.1, -DZ), P(a, RIM - 0.1, DZ), 0.16, 0.16, "pk_ride_white")
        if C[1] + INNER * math.sin(a) > 3.2:
            rod(m, P(a, INNER, -DZ), P(a, INNER, DZ), 0.12, 0.12, "pk_ride_white")
    for k in range(24):
        a = 2 * math.pi * (k + 0.25) / 24
        for dz, hub in ((-DZ, 3.0), (DZ, -3.0)):
            ha = (C[0] + 0.9 * math.cos(a), C[1] + 0.9 * math.sin(a), C[2] + hub)
            rod(m, ha, P(a, INNER - 0.05, dz), 0.07, 0.07, "pk_steel_grey")


def legs_bracing(m):
    """Struts between the two legs of each A-frame (out of reach), and a cross bar on the front pair for the sign."""
    for zs, zt in ((-4.0 - 7.04, -4.0 - 3.2), (-4.0 + 7.04, -4.0 + 3.2)):
        def at(side, y):
            t = y / C[1]
            return (C[0] + side * 9.0 * (1 - t), y, zs + (zt - zs) * t)
        for y in (6.5, 12.5):
            rod(m, at(-1, y), at(1, y), 0.3, 0.3, "pk_ride_white")
        rod(m, at(-1, 6.5), at(1, 12.5), 0.2, 0.2, "pk_ride_white")
        rod(m, at(1, 6.5), at(-1, 12.5), 0.2, 0.2, "pk_ride_white")
    # the two A-frames tied together near the top
    for side in (-1, 1):
        t = 15.0 / C[1]
        x = C[0] + side * 9.0 * (1 - t)
        rod(m, (x, 15.0, -11.04 + 3.84 * t), (x, 15.0, 3.04 - 3.84 * t), 0.25, 0.25, "pk_ride_white")


def signs(m):
    # under the front cross strut (z ~ +1.9 at 6.5 m): two hangers and the board
    t = 6.5 / C[1]
    z = 3.04 - 3.84 * t
    w = 7.0
    _, _, (pw, ph) = R.SIGN_RECTS["wheel"]
    h = w * ph / pw
    yc = 6.5 - 0.35 - h / 2
    for dx in (-2.8, 2.8):
        rod(m, (C[0] + dx, 6.4, z), (C[0] + dx, yc + h / 2 - 0.05, z), 0.06, 0.06, "pk_steel_grey")
    sign(m, "wheel", (C[0], yc, z), (0, 0, 1), w, depth=0.1, back="pk_ride_red")
    sign(m, "wheel", (C[0], yc, z - 0.11), (0, 0, -1), w, depth=0.1, back="pk_ride_red")
    # over the control hut's door (north wall, z = 12, door x 11.9 .. 14.1, 2.4 m)
    sign(m, "wheel_hut", (13.0, 2.88, 12.0 - 0.15 - 0.04), (0, 0, -1), 3.4, depth=0.08)


def details(m):
    wheel(m)
    legs_bracing(m)
    signs(m)
