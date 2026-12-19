"""The park's lawn cover as real park furniture (map 3, The Park, park cover round 2026-12-18; Tavish: "I don't
understand why all like the coverage is big ass rocks in the amusement park... you got like benches, gazebo type
things"). tools/gen_park.py `furniture()` places them on the spots the rockwork stood on; this draws each kind, every
piece inside its gray box (the box is the collision). make_park.py adds STYLES here to every model's.

- hedge_planter: a clipped hedge in a stone kerb (solid: the gray box is the "hedge" colour, not the walk-through bush)
- topiary_bed / topiary: round-cornered stone beds with clipped topiary (tiered cakes, cones, balls on a cone)
- plinth_step / plinth / statue: the park mascot (a waving bear in a bowler hat) cast in verdigris bronze
- picnic_post / picnic_roof / picnic_screen: a timber picnic shelter, its roof pitched, slatted windbreaks
- bin_screen / bin: wheelie bins in a slatted timber screen
- park_shed / park_shed_roof: a groundskeeper's timber shed, a door and a window, a shingled gable roof
- sign_leg / map_board / map_cap: the park map board (a painted map, the lake, the paths, a red "you are here")
- util_cart / cart_cab / cart_trailer: a maintenance buggy (its body, its canopied cab) and its trailer of crates
- flower_bed: a raised brick bed of flowers
- band_floor / band_post / band_rail / band_roof: an octagonal bandstand, white posts and railings, a pointed roof
- fountain_rim / fountain_tier / fountain_water: a square stone basin, a two-bowl fountain, still water
"""
import math
import os
import random
import sys

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import park_props as P   # noqa: E402
from park_props import row_frame, seed, loft, chamfer_ring, Frame   # noqa: E402


def _kerb(f, W, L, h, ch=0.12):
    """A stone kerb round a bed: the sides, a coping band on top, soil inside."""
    f.box(0.0, h / 2, 0.0, W, h, L, "pk_conc_dark", top=False)
    r = 0.12
    y = h
    for pts in (
            [(-W / 2, y, -L / 2), (W / 2, y, -L / 2), (W / 2, y, -L / 2 + r), (-W / 2, y, -L / 2 + r)],
            [(-W / 2, y, L / 2 - r), (W / 2, y, L / 2 - r), (W / 2, y, L / 2), (-W / 2, y, L / 2)],
            [(-W / 2, y, -L / 2 + r), (-W / 2 + r, y, -L / 2 + r), (-W / 2 + r, y, L / 2 - r), (-W / 2, y, L / 2 - r)],
            [(W / 2 - r, y, -L / 2 + r), (W / 2, y, -L / 2 + r), (W / 2, y, L / 2 - r), (W / 2 - r, y, L / 2 - r)]):
        f.poly(pts, "pk_coping", inside=(0, 0, 0))
    f.poly([(-W / 2 + r, y - 0.01, -L / 2 + r), (W / 2 - r, y - 0.01, -L / 2 + r), (W / 2 - r, y - 0.01, L / 2 - r),
            (-W / 2 + r, y - 0.01, L / 2 - r)], "pk_soil", inside=(0, -1, 0))


def hedge_planter(m, row):
    """A clipped hedge growing out of a stone kerb, the whole height of its box."""
    rng = seed(m, row)
    f, W, H, L = row_frame(m, row)
    kh = 0.4
    _kerb(f, W, L, kh)
    base = chamfer_ring(W / 2 - 0.1, L / 2 - 0.1, min(W, L) * 0.15, 1.0)
    rings = [(kh - 0.02, 0.92, (0, 0)), (kh + 0.25, 1.0, (0, 0)), (H - 0.2, 1.0, (0, 0)), (H, 0.88, (0, 0))]
    loft(f, base, rings, None, "pk_hedge", "pk_hedge", rng, jit=0.05)
    return True


def topiary_bed(m, row):
    f, W, H, L = row_frame(m, row)
    _kerb(f, W, L, H)
    return True


def topiary(m, row):
    """A clipped topiary tier filling its box (the big ones are two boxes, a narrower tier on a wider one): a
    chamfered block of clipped box hedge, its shoulders rounded, flat-topped so a tier above stands on it."""
    rng = seed(m, row)
    f, W, H, L = row_frame(m, row)
    base = chamfer_ring(W / 2, L / 2, min(W, L) * 0.18, 1.0)
    sh = min(0.18, H * 0.12)
    rings = [(0.0, 0.94, (0, 0)), (sh, 1.0, (0, 0)), (H - sh, 1.0, (0, 0)), (H, 0.9, (0, 0))]
    loft(f, base, rings, (0.0, H, 0.0), "pk_hedge", "pk_hedge", rng, jit=0.03)
    return True


def plinth_step(m, row):
    f, W, H, L = row_frame(m, row)
    f.box(0.0, H / 2, 0.0, W, H, L, lambda n: "pk_coping" if n[1] > 0.7 else "pk_plinth")
    return True


def plinth(m, row):
    f, W, H, L = row_frame(m, row)
    f.box(0.0, 0.1, 0.0, W, 0.2, L, "pk_plinth")                      # base moulding
    f.box(0.0, H / 2, 0.0, W - 0.2, H - 0.4, L - 0.2, "pk_plinth")    # the die
    f.box(0.0, H - 0.1, 0.0, W, 0.2, L, lambda n: "pk_coping" if n[1] > 0.7 else "pk_plinth", bottom=True)  # cornice
    f.box(0.0, H * 0.55, L / 2 - 0.09, W * 0.55, 0.32, 0.02, "pk_steel_yellow")   # the plaque (on the die's face)
    return True


def statue(m, row):
    """The park mascot, a bear in a bowler hat, waving (verdigris bronze); facing local +z."""
    f, W, H, L = row_frame(m, row)
    s = H / 2.5
    br = lambda n: "pk_plaster_green"   # noqa: E731
    f.box(0.0, 0.04, 0.0, W * 0.9, 0.08, L * 0.85, "pk_plaster_green")                       # the cast base
    for sx in (-1, 1):
        f.box(sx * 0.2 * s, 0.08 + 0.3 * s, 0.05, 0.3 * s, 0.6 * s, 0.36 * s, br)     # legs
        f.box(sx * 0.2 * s, 0.08 + 0.06 * s, 0.14 * s, 0.32 * s, 0.12 * s, 0.5 * s, br)  # feet
    f.box(0.0, 0.08 + 0.95 * s, 0.0, 0.78 * s, 0.75 * s, 0.6 * s, br, bottom=True)    # body (on the legs)
    f.box(-0.5 * s, 0.08 + 0.98 * s, 0.0, 0.22 * s, 0.6 * s, 0.24 * s, br)            # an arm down
    f.bar((0.42 * s, 0.08 + 1.25 * s, 0.0), (0.5 * s, 0.08 + 1.85 * s, 0.05), 0.22 * s, "pk_plaster_green")  # waving
    f.box(0.0, 0.08 + 1.55 * s, 0.02, 0.62 * s, 0.5 * s, 0.52 * s, br)                # head
    f.box(0.0, 0.08 + 1.48 * s, 0.3 * s, 0.28 * s, 0.2 * s, 0.14 * s, br)             # muzzle
    for sx in (-1, 1):
        f.box(sx * 0.27 * s, 0.08 + 1.84 * s, 0.0, 0.15 * s, 0.15 * s, 0.1 * s, br)   # ears
    f.box(0.0, 0.08 + 1.82 * s, 0.02, 0.72 * s, 0.04 * s, 0.62 * s, br)               # hat brim
    f.box(0.0, 0.08 + 1.94 * s, 0.02, 0.42 * s, 0.22 * s, 0.4 * s, br)                # hat crown
    return True


def shelter_post(m, row):
    f, W, H, L = row_frame(m, row)
    f.box(0.0, 0.1, 0.0, W, 0.2, L, "pk_concrete")
    f.box(0.0, 0.2 + (H - 0.2) / 2, 0.0, W - 0.04, H - 0.2, L - 0.04, "pk_wood_dark")
    return True


def shelter_roof(m, row):
    """A pitched roof (ridge along local z) on a beam frame, shingled, its gable ends boarded."""
    f, W, H, L = row_frame(m, row)
    f.box(0.0, 0.08, 0.0, W - 0.1, 0.16, L - 0.1, "pk_wood_dark", bottom=True)         # the beams' frame
    y0, ridge = 0.16, H
    for sx in (-1, 1):
        f.poly([(sx * W / 2, y0, -L / 2), (0.0, ridge, -L / 2), (0.0, ridge, L / 2), (sx * W / 2, y0, L / 2)],
               "pk_shingles", inside=(0.0, 0.0, 0.0))
        f.poly([(sx * W / 2, y0 - 0.015, -L / 2), (0.0, ridge - 0.015, -L / 2), (0.0, ridge - 0.015, L / 2),
                (sx * W / 2, y0 - 0.015, L / 2)], "pk_planks_dark", inside=(0.0, ridge + 3.0, 0.0))   # (its boarding)
        f.poly([(sx * W / 2, y0, -L / 2), (sx * W / 2, y0, L / 2), (sx * (W / 2 - 0.05), 0.16, L / 2),
                (sx * (W / 2 - 0.05), 0.16, -L / 2)], "pk_wood_dark", inside=(0.0, 1.0, 0.0))
    for z in (-L / 2 + 0.02, L / 2 - 0.02):
        f.poly([(-W / 2 + 0.05, y0, z), (W / 2 - 0.05, y0, z), (0.0, ridge - 0.04, z)], "pk_planks",
               inside=(0.0, y0 + 0.1, 0.0))
    if row.get("gid", 0) % 2 == 0:
        P.sign_board(m, f.p(0.0, y0 + 0.17, L / 2 + 0.03), f.yaw, "PICNIC AREA", 0.26)
    return True


def windbreak(m, row):
    """Slatted timber boards between two rails."""
    f, W, H, L = row_frame(m, row)
    long_z = L >= W
    n = max(2, int((L if long_z else W) / 0.16))
    span = L if long_z else W
    for k in range(n):
        a = -span / 2 + span * (k + 0.5) / n
        w = span / n - 0.025
        if long_z:
            f.box(0.0, (H - 0.05) / 2, a, W * 0.7, H - 0.05, w, "pk_planks")
        else:
            f.box(a, (H - 0.05) / 2, 0.0, w, H - 0.05, L * 0.7, "pk_planks")
    for y in (0.3, H - 0.3):
        f.box(0.0, y, 0.0, W, 0.1, L, "pk_wood_dark")
    return True


def bin_screen(m, row):
    return windbreak(m, row)


def bin(m, row):
    """Wheelie bins side by side along the box (green, grey, blue): bodies, lids, handles, wheels."""
    rng = seed(m, row)
    f, W, H, L = row_frame(m, row)
    n = max(1, int(L / 1.05))
    cell = L / n
    for k in range(n):
        z = -L / 2 + cell * (k + 0.5)
        mat = rng.choice(("pk_steel_teal", "pk_steel_grey", "pk_steel_blue", "pk_steel_teal"))
        bw, bl = W * 0.86, cell - 0.12
        f.box(0.06, 0.12 + (H - 0.22) / 2, z, bw, H - 0.22, bl, mat)
        f.box(0.06, H - 0.05, z, bw + 0.06, 0.1, bl + 0.04, "pk_rubber")          # lid
        f.box(0.06 - bw / 2 - 0.04, H - 0.18, z, 0.08, 0.05, bl * 0.8, "pk_rubber")   # handle (on the back)
        for sz in (-1, 1):
            f.cyl(-W / 2 + 0.12, 0.11, z + sz * bl * 0.32, 0.11, 0.08, "pk_rubber", axis="z", sides=8)
    return True


def park_shed(m, row):
    """A groundskeeper's timber shed: siding, corner boards, a door on one long side, a window, a concrete base."""
    rng = seed(m, row)
    f, W, H, L = row_frame(m, row)
    f.box(0.0, 0.075, 0.0, W, 0.15, L, "pk_concrete")
    f.box(0.0, 0.15 + (H - 0.15) / 2, 0.0, W - 0.1, H - 0.15, L - 0.1, "pk_siding_wood", top=False)   # (roofed)
    for sx in (-1, 1):
        for sz in (-1, 1):
            f.box(sx * (W / 2 - 0.06), 0.15 + (H - 0.15) / 2, sz * (L / 2 - 0.06), 0.12, H - 0.15, 0.12, "pk_wood_dark",
                  top=False)
    side = rng.choice((-1, 1))
    dz = rng.uniform(-L * 0.2, L * 0.2)
    x = side * (W / 2 - 0.03)
    f.box(x, 0.15 + 1.0, dz, 0.06, 2.0, 1.0, "pk_shutter_grey")                      # the door
    f.box(x, 0.15 + 2.04, dz, 0.08, 0.08, 1.16, "pk_wood_dark")
    for sz in (-1, 1):
        f.box(x, 0.15 + 1.0, dz + sz * 0.54, 0.08, 2.0, 0.08, "pk_wood_dark")
    wz = dz + (1.3 if dz < 0 else -1.3)
    if abs(wz) < L / 2 - 0.6:
        f.box(x, 1.65, wz, 0.04, 0.6, 0.8, "pk_glass_dark")                          # a window
        f.box(x, 1.32, wz, 0.1, 0.06, 0.9, "pk_wood_dark")
    return True


def park_shed_roof(m, row):
    """A gable roof, ridge along local z, shingled, boarded gable ends."""
    f, W, H, L = row_frame(m, row)
    for sx in (-1, 1):
        f.poly([(sx * W / 2, 0.0, -L / 2), (0.0, H, -L / 2), (0.0, H, L / 2), (sx * W / 2, 0.0, L / 2)],
               "pk_roof_red" if row.get("gid", 0) % 3 == 0 else "pk_shingles", inside=(0.0, -1.0, 0.0))
        f.poly([(sx * W / 2, -0.015, -L / 2), (0.0, H - 0.015, -L / 2), (0.0, H - 0.015, L / 2),
                (sx * W / 2, -0.015, L / 2)], "pk_planks_dark", inside=(0.0, H + 3.0, 0.0))                  # (the boarded underside, seen under the eaves)
        f.poly([(sx * W / 2, 0.0, -L / 2), (sx * W / 2, 0.0, L / 2), (sx * (W / 2 - 0.2), 0.0, L / 2),
                (sx * (W / 2 - 0.2), 0.0, -L / 2)], "pk_wood_dark", inside=(0.0, 1.0, 0.0))
    for z in (-L / 2 + 0.2, L / 2 - 0.2):
        f.poly([(-W / 2 + 0.2, 0.0, z), (W / 2 - 0.2, 0.0, z), (0.0, H * (1.0 - 0.2 / (W / 2)), z)], "pk_siding_wood",
               inside=(0.0, 0.1, 0.0))
    return True


def sign_leg(m, row):
    f, W, H, L = row_frame(m, row)
    f.box(0.0, H / 2, 0.0, W, H, L, "pk_wood_dark")
    return True


def map_board(m, row):
    """The park map: a framed board, the map painted on both faces (lawns, the lake, paths, a red dot)."""
    rng = seed(m, row)
    f, W, H, L = row_frame(m, row)
    f.box(0.0, H / 2, 0.0, W - 0.04, H, L, "pk_wood_dark")
    for sx in (-1, 1):
        x = sx * (W / 2 - 0.01)
        f.box(x, H / 2, 0.0, 0.02, H - 0.2, L - 0.2, "pk_plaster")                   # the map's paper
        f.box(x + sx * 0.005, H / 2 + 0.1, L / 2 - 0.65, 0.02, H - 0.5, 0.8, "pk_water_pool")   # the lake
        for k in range(4):                                                         # lawns
            f.box(x + sx * 0.004, rng.uniform(0.4, H - 0.5), rng.uniform(-L / 2 + 0.5, L / 2 - 1.2), 0.02,
                  rng.uniform(0.25, 0.45), rng.uniform(0.35, 0.7), "pk_lawn")
        f.box(x + sx * 0.008, H / 2, -0.2, 0.02, 0.07, L - 1.2, "pk_path")            # paths
        f.box(x + sx * 0.008, H / 2, -0.4, 0.02, H - 0.6, 0.07, "pk_path")
        f.box(x + sx * 0.012, H / 2 + 0.25, rng.uniform(-0.8, 0.4), 0.02, 0.1, 0.1, "pk_steel_red")   # you are here
    return True


def map_cap(m, row):
    f, W, H, L = row_frame(m, row)
    f.box(0.0, H / 2, 0.0, W, H, L, lambda n: "pk_roof_red" if n[1] > 0.7 else "pk_wood_dark", bottom=True)
    return True


def util_cart(m, row):
    """A maintenance buggy's body: wheels, a yellow chassis, the bonnet (+z), the bench seat, a cargo bed of gear."""
    f, W, H, L = row_frame(m, row)
    for sz in (-1, 1):
        for sx in (-1, 1):
            f.cyl(sx * (W / 2 - 0.12), 0.24, sz * (L / 2 - 0.45), 0.24, 0.2, "pk_rubber", axis="x", sides=8)
    f.box(0.0, 0.5, 0.0, W - 0.1, 0.36, L - 0.1, "pk_steel_yellow")                  # chassis
    f.box(0.0, 0.85, L / 2 - 0.45, W - 0.15, 0.35, 0.8, "pk_steel_yellow")           # the bonnet (front, +z)
    f.box(0.0, 0.775, -0.05, W - 0.2, 0.19, 0.7, "pk_steel_yellow")                 # the seat's base
    f.box(0.0, 0.94, -0.05, W - 0.2, 0.14, 0.7, "pk_rubber")                         # seat
    f.box(0.0, 0.8, -L / 2 + 0.45, W - 0.15, 0.25, 0.8, "pk_planks_dark")            # cargo bed
    y = 0.925                                                                       # (the bed's sides, a tarp roll)
    for sx in (-1, 1):
        f.box(sx * (W / 2 - 0.1), (y + H - 0.02) / 2, -L / 2 + 0.45, 0.04, H - 0.02 - y, 0.8, "pk_steel_yellow")
    f.box(0.0, (y + H - 0.02) / 2, -L / 2 + 0.07, W - 0.16, H - 0.02 - y, 0.04, "pk_steel_yellow")
    f.cyl(0.1, y + 0.08, -L / 2 + 0.45, 0.08, 0.7, "pk_tarp_green", axis="z", sides=8)
    f.box(-0.3, y + 0.06, -L / 2 + 0.45, 0.3, 0.12, 0.45, "pk_steel_red")            # a toolbox
    f.box(0.0, 1.05, -0.5, W - 0.3, 0.1, 0.07, "pk_rubber")       # (the seat back's foot: inset, its faces clear of the back's)
    return True


def cart_cab(m, row):
    """The buggy's cab above its body: four posts, a white canopy, the windscreen, the seat back, side grab rails."""
    f, W, H, L = row_frame(m, row)
    for sx in (-1, 1):
        for sz in (-1, 1):
            f.box(sx * (W / 2 - 0.08), (H - 0.1) / 2, sz * (L / 2 - 0.06), 0.05, H - 0.1, 0.05, "pk_iron")
        f.box(sx * (W / 2 - 0.08), 0.35, 0.0, 0.04, 0.04, L - 0.12, "pk_iron")    # grab rail
    f.box(0.0, H - 0.05, 0.0, W, 0.1, L, "pk_steel_white", bottom=True)              # canopy
    f.box(0.0, 0.3, -0.45, W - 0.25, 0.6, 0.1, "pk_rubber", bottom=True)            # seat back
    f.box(0.0, (H - 0.1) / 2, L / 2 - 0.06, W - 0.2, H - 0.1, 0.03, "pk_glass_dark")  # windscreen
    return True


def cart_trailer(m, row):
    """A small trailer with crates and a rolled tarp on it."""
    rng = seed(m, row)
    f, W, H, L = row_frame(m, row)
    for sx in (-1, 1):
        f.cyl(sx * (W / 2 - 0.08), 0.2, 0.0, 0.2, 0.14, "pk_rubber", axis="x", sides=8)
    f.box(0.0, 0.45, 0.0, W - 0.05, 0.14, L - 0.3, "pk_planks_dark")
    f.box(0.0, 0.33, L / 2 - 0.1, 0.08, 0.08, 0.3, "pk_iron")                          # the tow bar
    y = 0.52
    P.crate_box(f, -0.25, y, -0.45, 0.65, H - y - 0.02, 0.85, rng.choice(("pk_crate", "pk_crate_b")))
    P.crate_box(f, 0.3, y, 0.45, 0.55, H - y - 0.12, 0.7, "pk_crate")
    f.cyl(0.3, y + 0.18, -0.4, 0.18, 0.9, "pk_tarp_green", axis="z", sides=8)
    return True


def flower_bed(m, row):
    """A raised brick bed with flowers in clumps (red, yellow, white, purple) over green."""
    rng = seed(m, row)
    f, W, H, L = row_frame(m, row)
    hb = H - 0.35
    f.box(0.0, hb / 2, 0.0, W, hb, L, lambda n: "pk_coping" if n[1] > 0.7 else "pk_brick", top=False)
    _kerb(f, W, L, hb)
    nx, nz = max(1, int(W / 0.6)), max(1, int(L / 0.6))
    for i in range(nx):
        for j in range(nz):
            x = -W / 2 + 0.2 + (W - 0.4) * (i + 0.5) / nx
            z = -L / 2 + 0.2 + (L - 0.4) * (j + 0.5) / nz
            h = rng.uniform(0.18, 0.33)
            f.box(x, hb + h / 2, z, 0.42, h, 0.42, "pk_bush")
            f.box(x, hb + h + 0.02, z, 0.3, 0.04, 0.3,
                  rng.choice(("pk_steel_red", "pk_steel_yellow", "pk_steel_white", "pk_steel_purple")))
    return True


def band_floor(m, row):
    """One strip of the bandstand's deck: the faces it shares with the next strip are left out (they'd flicker)."""
    f, W, H, L = row_frame(m, row)
    z0, z1 = row["pos"][2] - L / 2, row["pos"][2] + L / 2
    mates = [r for r in m.rows_of("band_floor") if r.get("gid") == row.get("gid") and r is not row]
    shut_lo = any(abs(r["pos"][2] + r["size"][2] / 2 - z0) < 0.01 for r in mates)
    shut_hi = any(abs(r["pos"][2] - r["size"][2] / 2 - z1) < 0.01 for r in mates)

    def st(n):
        if (n[2] < -0.7 and shut_lo) or (n[2] > 0.7 and shut_hi):
            return None
        return "pk_planks" if n[1] > 0.7 else "pk_steel_white"
    f.box(0.0, H / 2, 0.0, W, H, L, st)
    return True


def band_post(m, row):
    f, W, H, L = row_frame(m, row)
    f.box(0.0, H / 2, 0.0, W - 0.04, H, L - 0.04, "pk_steel_white")
    f.box(0.0, H - 0.1, 0.0, W, 0.2, L, "pk_steel_white")
    return True


def band_rail(m, row):
    """A white railing: top and bottom rails, balusters."""
    f = P.PFrame(m, row)
    W, H, L = row["size"]
    f.box(0.0, H / 2 - 0.04, 0.0, W, 0.08, L, "pk_steel_white", bottom=True)
    f.box(0.0, -H / 2 + 0.04, 0.0, W, 0.08, L, "pk_steel_white", bottom=True)
    n = max(2, int(L / 0.22))
    for k in range(n):
        z = -L / 2 + L * (k + 0.5) / n
        f.box(0.0, 0.0, z, W * 0.6, H - 0.16, 0.05, "pk_steel_white")
    return True


def band_roof(m, row):
    """An octagonal pointed roof (red), a white fascia round its eaves, a finial."""
    f, W, H, L = row_frame(m, row)
    R = W / 2 / math.cos(math.radians(22.5))
    pts = [(R * math.cos(math.radians(22.5 + 45 * k)), R * math.sin(math.radians(22.5 + 45 * k))) for k in range(8)]
    fas = 0.22
    for k in range(8):
        (x0, z0), (x1, z1) = pts[k], pts[(k + 1) % 8]
        f.poly([(x0, 0.0, z0), (x1, 0.0, z1), (x1, fas, z1), (x0, fas, z0)], "pk_steel_white", inside=(0.0, 0.1, 0.0))
        f.poly([(x0, fas, z0), (x1, fas, z1), (0.0, H - 0.25, 0.0)], "pk_roof_red", inside=(0.0, -1.0, 0.0))
    f.poly([(x, 0.0, z) for x, z in pts], "pk_planks", inside=(0.0, 1.0, 0.0))     # the ceiling under it
    f.box(0.0, H - 0.15, 0.0, 0.12, 0.3, 0.12, "pk_brass")
    return True


def fountain_rim(m, row):
    f, W, H, L = row_frame(m, row)
    f.box(0.0, H / 2, 0.0, W, H, L, lambda n: "pk_coping" if n[1] > 0.7 else "pk_plinth")
    return True


def fountain_tier(m, row):
    """A two-bowl fountain on a column (stone), water standing in the bowls."""
    f, W, H, L = row_frame(m, row)
    r = W / 2
    f.box(0.0, 0.2, 0.0, W, 0.4, L, "pk_plinth")
    f.cyl(0.0, 0.4 + 0.6, 0.0, r * 0.32, 1.2, "pk_plinth", sides=8)
    f.cyl(0.0, 1.7, 0.0, r, 0.2, "pk_coping", sides=10, cap="pk_water_pool")          # the big bowl
    f.cyl(0.0, 1.6 + 0.0, 0.0, r * 0.7, 0.12, "pk_coping", sides=10, caps=(True, False))
    f.cyl(0.0, 2.05, 0.0, r * 0.2, 0.5, "pk_plinth", sides=8)
    f.cyl(0.0, 2.38, 0.0, r * 0.55, 0.16, "pk_coping", sides=10, cap="pk_water_pool")  # the small bowl
    f.cyl(0.0, 2.53, 0.0, r * 0.1, 0.14, "pk_brass", sides=6)
    return True


def fountain_water(m, row):
    c, s = row["pos"], row["size"]
    m.box(c, s, lambda n, mid, q: "pk_water_pool" if n[1] > 0.7 else None, yaw=row["yaw"], cull=False)
    f, W, H, L = row_frame(m, row)
    f.box(0.0, -0.39 + 0.01, 0.0, W, 0.02, L, "pk_pool")      # (the basin's floor, under the water)
    return True


STYLES = {
    "hedge_planter": hedge_planter, "topiary_bed": topiary_bed, "topiary": topiary, "plinth_step": plinth_step,
    "plinth": plinth, "statue": statue, "picnic_post": shelter_post, "picnic_roof": shelter_roof,
    "picnic_screen": windbreak, "bin_screen": bin_screen, "bin": bin, "park_shed": park_shed,
    "park_shed_roof": park_shed_roof, "sign_leg": sign_leg, "map_board": map_board, "map_cap": map_cap,
    "util_cart": util_cart, "cart_cab": cart_cab, "cart_trailer": cart_trailer, "flower_bed": flower_bed, "band_floor": band_floor,
    "band_post": band_post, "band_rail": band_rail, "band_roof": band_roof, "fountain_rim": fountain_rim,
    "fountain_tier": fountain_tier, "fountain_water": fountain_water,
}
