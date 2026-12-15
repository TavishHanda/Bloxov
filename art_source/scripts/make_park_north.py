"""The north rides (map 3 art step 2, set-piece): the stunt arena.

Stands: concrete tiers with plank bench seats in faded team colours along each tier's front, yellow-painted aisles,
STUNT ARENA banners on the walls over the stands and over both gateways. Jump ramp: the sloped deck painted in faded
red and cream bands, closed plank sides with timber bracing, the kicker's face in hazard stripes. Wrecked stunt cars
(each inside its own gray box): a crumpled red one on three wheels, a blue one on its roof, a burnt-out shell on its
rims.

The shops, kiosks, carts and rocks of this model belong to the other art passes. Gray box (tools/gen_park.py
_stunt_arena()) unchanged.
"""
import math
import os
import random
import sys

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import park_kit as K                     # noqa: E402
import park_rides as R                   # noqa: E402
from park_rides import rod, tube, mat, sign, local_pt   # noqa: E402
from make_building import Canvas         # noqa: E402

K.KIT["pk_bench_red"] = K.planks("7c4a3e", board=4)
K.KIT["pk_bench_blue"] = K.planks("4e6070", board=4)
K.KIT["pk_bench_yellow"] = K.planks("8c7646", board=4)


def _ramp_paint(rng):
    """The jump ramp's deck: boards painted in faded red and cream bands, worn through to the wood."""
    c = Canvas(64, 64, K.C("84463a"))
    wood = [K.C("6f5c45"), K.C("5e4d3a")]
    for y in range(64):
        base = "84463a" if (y // 8) % 2 else "a39a84"
        for x in range(64):
            c.put(x, y, K.shade(base, 0.62) if y % 4 == 0 else (K.shade(base, 0.93) if rng.random() < 0.15
                                                                 else K.C(base)))
    for _ in range(40):                         # wheel-worn patches down the middle third
        x, y = rng.randrange(20, 44), rng.randrange(64)
        for k in range(rng.randint(2, 6)):
            if (y % 4):
                c.put((x + k) % 64, y, rng.choice(wood))
    K.chips(c, wood, 30, rng)
    return c


def _hazard(rng):
    c = Canvas(64, 64, K.C("a6863c"))
    for y in range(64):
        for x in range(64):
            if ((x + y) // 8) % 2:
                c.put(x, y, K.C("363431"))
            elif rng.random() < 0.08:
                c.put(x, y, K.shade("a6863c", 0.85))
    K.chips(c, [K.C("6b5e50"), K.C("8a4a30")], 25, rng)
    return c


K.KIT["pk_ramp_paint"] = _ramp_paint
K.KIT["pk_hazard"] = _hazard


# ------------------------------------------------------------------------------------------------ stands
def stands(m, row):
    c, s = row["pos"], row["size"]
    top = c[1] + s[1] / 2
    m.box(c, s, lambda n, mid, q: "pk_conc_floor" if n[1] > 0.7 else "pk_concrete")
    # which way the tier faces (towards the arena's middle line, z 31.5)
    f = 1.0 if c[2] < 31.5 else -1.0
    front = c[2] + f * s[2] / 2
    x0, x1 = c[0] - s[0] / 2, c[0] + s[0] / 2
    aisles = (-1.0, 15.0)                       # two painted aisles through every tier
    # bench seats: plank boards lying on the tier near its front, broken at the aisles, three colours in runs
    cuts = [x0 + 0.3] + [v for a in aisles for v in (a - 0.6, a + 0.6)] + [x1 - 0.3]
    paints = ("pk_bench_red", "pk_bench_blue", "pk_bench_yellow")
    for k in range(0, len(cuts), 2):
        a, b = cuts[k], cuts[k + 1]
        m.box(((a + b) / 2, top + 0.03, front - f * 0.45), (b - a, 0.06, 0.5), mat(paints[k // 2 % 3]))
    for a in aisles:                            # the aisles: yellow paint lifted off the concrete
        m.box((a, top + 0.015, c[2]), (1.0, 0.03, s[2] - 0.02), mat("pk_ride_yellow"))
    return True


# ------------------------------------------------------------------------------------------------ jump ramp
def ramp(m, row):
    s = row["size"]
    if abs(row["pitch"]) < 1:                   # the kicker block at the top
        m.box(row["pos"], s, lambda n, mid, q: "pk_hazard" if n[0] > 0.7 else (
            "pk_ramp_paint" if n[1] > 0.7 else "pk_planks_dark"))
        return True
    m.box(row["pos"], s, lambda n, mid, q: "pk_ramp_paint" if n[1] > 0.7 else "pk_planks_dark",
          yaw=row["yaw"], pitch=row["pitch"])
    # closed plank sides under the deck, with timber bracing on them
    hw, hl, ht = s[0] / 2, s[2] / 2, s[1] / 2
    for side in (-1, 1):
        a = local_pt(row, side * (hw - 0.02), -ht, -hl)
        b = local_pt(row, side * (hw - 0.02), -ht, hl)
        lo, hi = (a, b) if a[1] < b[1] else (b, a)
        if lo[1] < 0:                           # clip the bottom edge at the ground
            t = -lo[1] / (hi[1] - lo[1])
            lo = tuple(lo[i] + (hi[i] - lo[i]) * t for i in range(3))
        z = lo[2]
        n = (0.0, 0.0, 1.0 if z > 31.5 else -1.0)
        foot = (hi[0], 0.0, z)
        m.b.poly([lo, hi, foot], n, "pk_planks_dark", m.uv())
        zz = z + n[2] * 0.03
        # posts and a diagonal brace (proud of the side, inside the deck's width line +3 cm)
        for t in (0.5, 1.0):
            x = lo[0] + (hi[0] - lo[0]) * t - 0.06
            y = lo[1] + (hi[1] - lo[1]) * t
            rod(m, (x, 0.0, zz), (x, y - 0.02, zz), 0.12, 0.05, "pk_wood_dark")
        rod(m, (lo[0] + (hi[0] - lo[0]) * 0.5, 0.06, zz), (hi[0] - 0.12, hi[1] - 0.08, zz), 0.1, 0.05,
            "pk_wood_dark")
        rod(m, (lo[0] + 0.3, 0.06, zz), (hi[0] - 0.12, 0.06, zz), 0.1, 0.05, "pk_wood_dark")
    return True


# ------------------------------------------------------------------------------------------------ wrecks
def _wheel(m, x, y, z, w=0.2, r=0.3, flat=False):
    tube(m, (x, y, z - w / 2), (x, y, z + w / 2), r * (0.85 if flat else 1.0), "pk_rubber", sides=10)
    o = (z > 0) - (z < 0)
    tube(m, (x, y, z + o * w / 2), (x, y, z + o * (w / 2 + 0.01)), r * 0.55, "pk_steel_grey", sides=8)


def wreck(m, row):
    c = row["pos"]
    cx, cz = c[0], c[2]
    i = int(round(cx))
    rng = random.Random(i)
    if i == 11:          # crumpled red: nose crushed down, cabin roof caved in, a front wheel gone
        body, flip, burnt = "pk_ride_red", False, False
    elif i == 17:        # on its roof
        body, flip, burnt = "pk_ride_blue", True, False
    else:                # burnt out
        body, flip, burnt = "pk_rust", False, True

    def Y(y):            # heights measured from the car's floor, mirrored when it lies on its roof
        return 1.18 - y if flip else y

    def box(x, y0, y1, z, sx, sz, paint, yaw=0.0, pitch=0.0):
        a, b = Y(y0), Y(y1)
        m.box((cx + x, (a + b) / 2, cz + z), (sx, abs(b - a), sz), mat(paint), yaw=yaw, pitch=pitch, cull=False)

    # the body tub and its rear deck
    box(-0.15, 0.3, 0.75, 0.0, 1.9, 1.5, body)
    box(-1.12, 0.34, 0.72, 0.0, 0.03, 1.46, "pk_steel_grey")                       # the rear bumper face
    # the crushed nose: the bonnet bent down to the front
    m.box((cx + 0.95, Y(0.55), cz), (0.55, 0.36, 1.46), mat(body), cull=False)
    rod(m, (cx + 0.7, Y(0.76), cz), (cx + 1.1, Y(1.02), cz), 1.44, 0.05, body)   # buckled up
    # the cabin: pillars, dark windows, the roof (caved in on the red car, gone on the burnt one)
    roof_y = 1.12 if not flip else 1.1
    if burnt:
        for sx in (-0.7, 0.35):
            for sz in (-0.66, 0.66):
                rod(m, (cx + sx, 0.75, cz + sz), (cx + sx + 0.12, 1.02, cz + sz * 0.95), 0.07, 0.07, "pk_rust")
        box(-0.15, 0.3, 0.32, 0.0, 1.7, 1.3, "pk_soot" if "pk_soot" in K.KIT else "pk_conc_dark")
        rod(m, (cx - 0.8, 1.06, cz), (cx + 0.5, 0.96, cz), 1.3, 0.04, "pk_rust")      # the roof, dropped in
    else:
        box(-0.2, 0.75, roof_y - 0.06, 0.0, 1.1, 1.3, "pk_glass_dark")
        for sx in (-0.73, 0.33):
            for sz in (-0.63, 0.63):
                box(sx, 0.75, roof_y - 0.06, sz, 0.08, 0.06, body)
        if flip:
            box(-0.2, roof_y - 0.06, 1.18, 0.0, 1.16, 1.34, body)                  # flattened onto the ground
        else:
            rod(m, (cx - 0.78, roof_y, cz), (cx + 0.38, roof_y - 0.1, cz), 1.34, 0.06, body)
    if flip:             # the floor pan and the axles, up in the air
        box(-0.15, 0.1, 0.3, 0.0, 1.8, 1.3, "pk_rust")
        for wx in (-0.75, 0.78):
            rod(m, (cx + wx, Y(0.3), cz - 0.62), (cx + wx, Y(0.3), cz + 0.62), 0.08, 0.08, "pk_steel_grey")
    # a faded racing stripe down the middle of the tub's top (not on the burnt one)
    if not burnt:
        box(-0.6, 0.75, 0.78, 0.0, 0.9, 0.36, "pk_car_white")
    # wheels (inside the box: the tyres reach z +-0.8)
    wy = 0.3
    for wx in (-0.75, 0.78):
        for wz in (-0.68, 0.68):
            if i == 11 and wx > 0 and wz > 0:
                continue                                                             # lost in the crash
            if burnt:
                tube(m, (cx + wx, 0.22, cz + wz * 1.06 - 0.07), (cx + wx, 0.22, cz + wz * 1.06 + 0.07), 0.22, "pk_steel_grey", sides=8)
            else:
                _wheel(m, cx + wx, Y(wy), cz + wz, flat=rng.random() < 0.5)
    return True


STYLES = {"stands": stands, "jump_ramp": ramp, "wreck": wreck}


def details(m):
    walls = [r for r in m.rows_of("wall") if r.get("group") == "stunt_arena"]
    for r in walls:
        c, s = r["pos"], r["size"]
        if s[0] > 30:                       # the long walls behind the stands: two banners on the inside face
            side = (0.0, 0.0, 1.0) if c[2] < 31.5 else (0.0, 0.0, -1.0)
            for x in (0.0, 14.0):
                R.sign_on_wall(m, "stunt", r, side, 7.0, 3.75, along=x, back="pk_ride_red")
        elif s[1] < 2:                      # the lintel over a gateway: a banner on its outside face
            side = (-1.0, 0.0, 0.0) if c[0] < 7 else (1.0, 0.0, 0.0)
            R.sign_on_wall(m, "stunt", r, side, 6.4, 3.95, back="pk_ride_red")
