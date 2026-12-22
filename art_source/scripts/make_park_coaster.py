"""The coaster, THE CYCLONE (map 3 art step 2, set-piece): a steel coaster round the Drop Tower.

Track: on every gray-box track beam two round running rails (their tops on the beam's top, so you walk on the rails),
cross ties every 1.2 m and a round spine under them, in faded red with silver rails; the lift hill has its chain up
the middle. Supports: short posts are round tube columns, posts over 10 m are steel lattice columns (four corner
tubes, battens, diagonals) inside the post's own box; all have a footing and a saddle under the track. Station:
round posts, real rails on the platform edge and the queue, the name over the door and a big sign on the roof edge.

The whole track is reachable (you can walk it from the station platform), so nothing stands on it: no stalled
train (it would need its own collision box: noted for the lead). Gray box (tools/gen_park.py coaster()) unchanged.
"""
import math
import os
import sys

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import park_kit as K                     # noqa: E402
import park_rides as R                   # noqa: E402
from park_rides import rod, tube, mat, sign, railing, local_pt   # noqa: E402

UNDERGROUND = True             # (the stair down to The Works: make_park.py lamplight)

TRACKS = []


def track(m, row):
    TRACKS.append(row)
    L = row["size"][2]
    e = L / 2 + 0.04                    # (a hair past the box end: closes the joins, never pokes out at bends)
    lift = abs(row["pitch"]) > 15 and row["pos"][0] < -76
    for x in (-0.55, 0.55):
        tube(m, local_pt(row, x, 0.21, -e), local_pt(row, x, 0.21, e), 0.09, "pk_steel_grey", sides=6)
    tube(m, local_pt(row, 0, -0.06, -L / 2 - 0.04), local_pt(row, 0, -0.06, L / 2 + 0.04), 0.22, "pk_ride_red", sides=8)
    n = max(2, int(L / 1.2))
    for k in range(n):
        z = -L / 2 + (k + 0.5) * L / n
        rod(m, local_pt(row, -0.66, 0.08, z), local_pt(row, 0.66, 0.08, z), 0.12, 0.1, "pk_ride_red")
        for x in (-0.5, 0.5):            # little knee braces from the tie ends down to the spine
            rod(m, local_pt(row, x, 0.06, z), local_pt(row, 0.0, -0.22, z), 0.06, 0.06, "pk_ride_red")
    if lift:
        rod(m, local_pt(row, 0, 0.16, -L / 2 - 0.05), local_pt(row, 0, 0.16, L / 2 + 0.05), 0.16, 0.06, "pk_chain")
        for x in (-0.22, 0.22):          # the chain's guide troughs
            rod(m, local_pt(row, x, 0.15, -L / 2), local_pt(row, x, 0.15, L / 2), 0.05, 0.1, "pk_steel_grey")
    return True


def _track_yaw(m, x, z):
    best = None
    for r in m.rows_of("coaster_track"):
        d = math.hypot(r["pos"][0] - x, r["pos"][2] - z)
        if best is None or d < best[0]:
            best = (d, r["yaw"])
    return best[1] if best else 0.0


def post(m, row):
    c, s = row["pos"], row["size"]
    top = c[1] + s[1] / 2
    x, z = c[0], c[2]
    m.box((x, 0.05, z), (0.72, 0.1, 0.72), mat("pk_conc_dark"))
    if top < 10.0:
        tube(m, (x, 0.0, z), (x, top, z), 0.3, "pk_ride_teal", sides=8, caps=(False, True))
        if top * 0.5 > 2.6:            # a collar half way up (a bolted splice)
            tube(m, (x, top * 0.5 - 0.06, z), (x, top * 0.5 + 0.06, z), 0.34, "pk_ride_teal", sides=8)
    else:
        h = 0.24
        corners = [(-h, -h), (h, -h), (h, h), (-h, h)]
        for cx, cz in corners:
            rod(m, (x + cx, 0.0, z + cz), (x + cx, top, z + cz), 0.11, 0.11, "pk_ride_teal")
        step = 1.6
        ys = [0.3 + k * step for k in range(int((top - 0.6) / step) + 1)] + [top - 0.08]
        for i, y in enumerate(ys):
            for k in range(4):
                a, b = corners[k], corners[(k + 1) % 4]
                rod(m, (x + a[0], y, z + a[1]), (x + b[0], y, z + b[1]), 0.07, 0.07, "pk_ride_teal")
                if i + 1 < len(ys):
                    y1 = ys[i + 1]
                    p, q = (a, b) if (i + k) % 2 else (b, a)
                    rod(m, (x + p[0], y, z + p[1]), (x + q[0], y1, z + q[1]), 0.05, 0.05, "pk_ride_teal")
    # the saddle under the track (out of reach: tracks are 4.6 m up or more)
    m.box((x, top - 0.12, z), (s[0] + 0.04, 0.24, s[2] + 0.04), mat("pk_ride_red"))     # (inside the post's own box)
    return True


def station_post(m, row):
    if row.get("group") != "coaster_station":
        return False
    c, s = row["pos"], row["size"]
    tube(m, (c[0], c[1] - s[1] / 2, c[2]), (c[0], c[1] + s[1] / 2, c[2]), 0.2, "pk_ride_red", sides=8)
    return True


def rail_row(m, row):
    railing(m, row)
    return True


def wall(m, row):
    if row.get("group") == "stairwell" and row["colour"] == "steel":      # the lift hill's service stair
        return R.recolour_wall(m, row, {"pk_steel_blue": "pk_ride_teal"}, plinth="pk_conc_dark")
    return False


STYLES = {"wall": wall, "coaster_track": track, "coaster_post": post, "post": station_post, "rail": rail_row,
          "queue_rail": rail_row}


def signs(m):
    # over the station's south door (z 46 wall, door x -31.1 .. -28.9, 2.4 m)
    sign(m, "cyclone", (-30.0, 3.05, 46.15 + 0.04), (0, 0, 1), 4.4, depth=0.08, back="pk_ride_red")
    # the big one stood on the roof's south edge (roof top 8.75, edge z 46.5), braced back onto the roof
    w = 7.5
    _, _, (pw, ph) = R.SIGN_RECTS["cyclone"]
    h = w * ph / pw
    yb = 8.75 + 0.35
    sign(m, "cyclone", (-30.0, yb + h / 2, 46.1), (0, 0, 1), w, depth=0.12, back="pk_ride_red")
    for dx in (-3.0, 0.0, 3.0):
        rod(m, (-30.0 + dx, 8.75, 46.1), (-30.0 + dx, yb + 0.05, 46.1), 0.12, 0.12, "pk_steel_grey")
        rod(m, (-30.0 + dx, 8.75, 44.3), (-30.0 + dx, yb + h - 0.2, 46.0), 0.08, 0.08, "pk_steel_grey")
    R.blob(m, (-30.0 - w / 2 - 0.15, yb + h / 2, 46.1), 0.18, "pk_ride_yellow")
    R.blob(m, (-30.0 + w / 2 + 0.15, yb + h / 2, 46.1), 0.18, "pk_ride_yellow")


def details(m):
    signs(m)
