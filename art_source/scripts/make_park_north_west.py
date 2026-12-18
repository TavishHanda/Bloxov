"""The north-west rides (map 3 art step 2, set-pieces): the paratrooper and the spinner.

Paratrooper: a round mast with a base flange and a hub drum on top, its eight arms as tubes (the wheel tilted, as
the gray box has it), each seat a two-person bench (back, seat, sides, lap bar, footrest) under an eight-panel
striped umbrella, hung by its rod from the arm's end; PARATROOPER on the mast. Spinner: the hub in panels with a
light crest and a striped cap and finial, SPINNER on its four faces, the arms as tubes ending in a drop rod to each
car, the cars as round-cornered tubs (high back, bench, wheel) on a turntable plate.

Gray box (tools/gen_park.py west_rides() and fillers()) unchanged.
"""
import math
import os
import sys

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import park_kit as K                     # noqa: E402
import park_rides as R                   # noqa: E402
from park_rides import rod, tube, mat, sign, blob, prism, cone, local_pt   # noqa: E402
import make_park_hub as HUB              # noqa: E402  (the teacups' squircle tubs)


def para_mast(m, row):
    c, s = row["pos"], row["size"]
    top = c[1] + s[1] / 2
    tube(m, (c[0], 0.3, c[2]), (c[0], top, c[2]), 0.5, "pk_ride_purple", sides=12)
    tube(m, (c[0], 0.3, c[2]), (c[0], 0.4, c[2]), 0.6, "pk_steel_grey", sides=12)
    tube(m, (c[0], top - 0.2, c[2]), (c[0], top + 0.45, c[2]), 0.75, "pk_ride_yellow", sides=12)
    cone(m, (c[0], 0, c[2]), 0.75, top + 0.45, 0.0, top + 1.1, 12, "pk_canopy_cream", alt="pk_canopy_red")
    blob(m, (c[0], top + 1.2, c[2]), 0.12, "pk_brass")
    for sz in (1, -1):
        sign(m, "para", (c[0], 3.7, c[2] + sz * (s[2] / 2 + 0.04)), (0, 0, sz), 3.4, depth=0.08, back="pk_ride_purple")
    return True


def arm(m, row):
    L = row["size"][2] / 2
    tube(m, local_pt(row, 0, 0, -L), local_pt(row, 0, 0, L), 0.15, "pk_steel_grey", sides=8)
    return True


def para_car(m, row):
    c, s = row["pos"], row["size"]
    paint = "pk_ride_purple" if row["colour"] == "purple" else "pk_ride_yellow"
    y0, y1 = c[1] - s[1] / 2, c[1] + s[1] / 2
    mast = m.rows_of("para_mast")[0]
    dx, dz = c[0] - mast["pos"][0], c[2] - mast["pos"][2]
    dl = math.hypot(dx, dz) or 1.0
    o = (dx / dl, 0.0, dz / dl)
    t = (-o[2], 0.0, o[0])
    yaw = math.degrees(math.atan2(o[0], o[2]))
    h = s[0] / 2 - 0.02

    def P(a, y, b):
        return (c[0] + o[0] * a + t[0] * b, y, c[2] + o[2] * a + t[2] * b)
    # the bench faces outward: its back on the mast's side
    m.box(P(0.0, y0 + 0.3, 0.0), (2 * h, 0.1, 2 * h - 0.1), mat(paint), yaw=yaw, cull=False)
    m.box(P(-h + 0.05, y0 + 0.62, 0.0), (2 * h, 0.64, 0.1), mat(paint), yaw=yaw, cull=False)
    for b in (-h + 0.05, h - 0.05):
        m.box(P(0.0, y0 + 0.5, b), (0.1, 0.42, 2 * h - 0.1), mat(paint), yaw=yaw, cull=False)
    rod(m, P(h - 0.1, y0 + 0.55, -h + 0.05), P(h - 0.1, y0 + 0.55, h - 0.05), 0.05, 0.05, "pk_steel_grey")
    rod(m, P(h - 0.1, y0 + 0.3, 0.0), P(h - 0.06, y0 + 0.04, 0.0), 0.05, 0.05, "pk_steel_grey")
    m.box(P(h - 0.06, y0 + 0.04, 0.0), (0.6, 0.04, 0.08), mat("pk_steel_grey"), yaw=yaw, cull=False)
    # the umbrella over it and the frame from the bench up to it
    tube(m, P(-h + 0.05, y0 + 0.94, 0.0), P(-h + 0.05, y1 - 0.02, 0.0), 0.04, "pk_steel_grey", sides=6)
    cone(m, (c[0], 0, c[2]), 0.85, y1 - 0.05, 0.0, y1 + 0.32, 8, "pk_canopy_cream",
         alt="pk_canopy_red" if paint == "pk_ride_purple" else "pk_canopy_teal", inner="pk_steel_grey")
    best = None
    for ar in m.rows_of("para_arm"):
        for sg in (-1, 1):
            e = local_pt(ar, 0, 0, sg * ar["size"][2] / 2)
            d = math.hypot(e[0] - c[0], e[2] - c[2])
            if best is None or d < best[0]:
                best = (d, e)
    if best and best[0] < 0.8:
        e = best[1]
        tube(m, (c[0], y1 + 0.3, c[2]), (e[0], e[1] + 0.05, e[2]), 0.08, "pk_steel_grey", sides=6)   # (sleeve over the hanger rod)
        blob(m, (e[0], e[1], e[2]), 0.2, "pk_steel_grey")          # the pivot at the arm's end
    return True


def spinner_hub(m, row):
    c, s = row["pos"], row["size"]
    y0, y1 = c[1] - s[1] / 2, c[1] + s[1] / 2
    m.box(c, s, lambda n, mid, q: "pk_round_red" if abs(n[1]) < 0.7 else "pk_steel_grey")
    hh = s[0] / 2
    for sx in (-1, 1):
        for sz in (-1, 1):
            m.box((c[0] + sx * hh, (y0 + y1) / 2, c[2] + sz * hh), (0.16, y1 - y0, 0.16), mat("pk_brass"))
    cone(m, (c[0], 0, c[2]), 1.75, y1, 0.0, y1 + 1.2, 8, "pk_canopy_cream", phase=math.pi / 8, alt="pk_canopy_red",
         inner="pk_ride_red")
    tube(m, (c[0], y1 + 1.15, c[2]), (c[0], y1 + 1.7, c[2]), 0.04, "pk_brass", sides=6)
    blob(m, (c[0], y1 + 1.75, c[2]), 0.13, "pk_brass")
    for n in ((1, 0, 0), (-1, 0, 0), (0, 0, 1), (0, 0, -1)):
        p = (c[0] + n[0] * (hh + 0.03), 3.3, c[2] + n[2] * (hh + 0.03))
        sign(m, "spinner", p, n, 2.2, depth=0.06, back="pk_brass")
        q = (c[0] + n[0] * (hh + 0.03), y0 + 0.35, c[2] + n[2] * (hh + 0.03))
        m.box(q, (0.06, 0.5, s[2] - 0.2) if n[0] else (s[0] - 0.2, 0.5, 0.06), mat("pk_bulbs"))
    return True


def spinner_car(m, row):
    c, s = row["pos"], row["size"]
    y0, y1 = c[1] - s[1] / 2, c[1] + s[1] / 2
    a = s[0] / 2
    hub = m.rows_of("spinner_hub")[0]
    dx, dz = c[0] - hub["pos"][0], c[2] - hub["pos"][2]
    dl = math.hypot(dx, dz) or 1.0
    o = (dx / dl, 0.0, dz / dl)
    # the turntable plate, the tub (inside pale), a high back on the outer side, a bench and a wheel
    plate = [HUB.squircle(c, a, y0, 5.0), HUB.squircle(c, a, y0 + 0.1, 5.0)]
    HUB.loft(m, plate, "pk_steel_grey")
    m.b.poly(plate[-1], (0.0, 1.0, 0.0), "pk_deck_steel", m.uv())
    tub = [HUB.squircle(c, a - 0.12, y0 + 0.1, 3.2), HUB.squircle(c, a - 0.04, y0 + 0.55, 3.4),
           HUB.squircle(c, a - 0.06, y1 - 0.35, 3.4)]
    HUB.loft(m, tub, "pk_ride_yellow", inside="pk_ride_white")
    m.b.poly(HUB.squircle(c, a - 0.3, y0 + 0.3, 3.2), (0.0, 1.0, 0.0), "pk_planks_dark", m.uv())
    yaw = math.degrees(math.atan2(o[0], o[2]))
    back = (c[0] + o[0] * (a - 0.2), (y0 + 0.5 + y1) / 2, c[2] + o[2] * (a - 0.2))
    m.box(back, (1.1, y1 - y0 - 0.5, 0.28), lambda n, mid, q: "pk_ride_red", yaw=yaw, cull=False)
    seat = (c[0] + o[0] * (a - 0.55), y0 + 0.62, c[2] + o[2] * (a - 0.55))
    m.box(seat, (1.4, 0.12, 0.45), mat("pk_ride_red"), yaw=yaw, cull=False)
    w = (c[0] - o[0] * 0.25, 0.0, c[2] - o[2] * 0.25)
    tube(m, (w[0], y0 + 0.3, w[2]), (w[0], y0 + 0.85, w[2]), 0.06, "pk_steel_grey", sides=6)
    tube(m, (w[0], y0 + 0.85, w[2]), (w[0], y0 + 0.9, w[2]), 0.28, "pk_steel_grey", sides=10)
    # the drop rod from the arm's end down to the car (over its own box)
    arms = m.rows_of("spinner_arm")
    best = None
    for ar in arms:
        for sg in (-1, 1):
            e = local_pt(ar, 0, 0, sg * ar["size"][2] / 2)
            d = math.hypot(e[0] - c[0], e[2] - c[2])
            if best is None or d < best[0]:
                best = (d, e)
    if best and best[0] < 0.6:
        e = best[1]
        tube(m, (c[0], y1 - 0.4, c[2]), (c[0], e[1], c[2]), 0.12, "pk_steel_grey", sides=8)
        tube(m, (c[0], y1 - 0.5, c[2]), (c[0], y1 - 0.38, c[2]), 0.3, "pk_steel_grey", sides=8)
    return True


STYLES = {"para_mast": para_mast, "para_arm": arm, "para_car": para_car, "spinner_hub": spinner_hub,
          "spinner_arm": arm, "spinner_car": spinner_car}
