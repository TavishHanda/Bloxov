"""Riptide shore art, pass 3a (owner 2026-11-20: "keep going with the art pass", rooms built up, roofs reachable):
`north_point`. Origin (-110, 0, -145); like make_riptide_plaza.py this works in world metres, and it borrows that
script's wall, band and frame code (its module settings are swapped for this model's while it runs).

The cannery (pale green cladding over a dark plinth; inside, white panels, concrete floor, high-bay lamps, the canning
lines and cookers, the office deck's rooms, the cold store and the locker room under it), the lighthouse (white, a red
band at the top), the fuel depot's round tanks inside the bund wall, the sheds on the north street (grey block), the
rocks along the shore.

    python3 art_source/scripts/make_riptide.py north_point
"""
import json
import math
import os
import random
import sys

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import make_riptide as R          # noqa: E402
import make_riptide_quay as Q     # noqa: E402
import make_riptide_plaza as P    # noqa: E402  (walls, bands, frames, furniture facing; the rs_* kits)
import make_building as mb        # noqa: E402
import bake_light                 # noqa: E402
import riptide_colours as RC      # noqa: E402
from make_building import Canvas, Texture, uv_world   # noqa: E402
from make_riptide import Model, mat, flat, cyl, KIT   # noqa: E402

ROOT = mb.ROOT
OX, OZ = -110.0, -145.0
SHORE = 2.5
DECK = SHORE + 4.5

BUILDINGS = {
    "cannery": ([(-142.0, -96.0, -166.0, -130.0)], "rs_clad", "rip_panel", "rq_conc", "rip_steel_in", "rq_conc"),
    "nshed1": ([(-150.0, -136.0, -128.0, -118.0)], "rs_block_grey", "rip_panel", "rq_conc", "rip_ceiling", "rq_conc"),
    "nshed2": ([(-116.0, -100.0, -122.0, -112.0)], "rs_block_grey", "rip_panel", "rq_conc", "rip_ceiling", "rq_conc"),
    "keeper": ([(-74.0, -66.0, -165.5, -160.0)], "rip_white", "rip_panel", "rq_conc", "rip_ceiling", "rq_conc"),
    "nshed3": ([(-70.0, -58.0, -126.0, -114.0)], "rs_block_grey", "rip_panel", "rq_conc", "rip_ceiling", "rq_conc"),
}
RC.paint_buildings(BUILDINGS)
TOPS = {"cannery": SHORE + 10.0, "lighthouse": SHORE + 25.0, "nshed1": SHORE + 4.0, "nshed2": SHORE + 5.0,
        "nshed3": SHORE + 4.5, "keeper": SHORE + 3.0}
TANKS = [(-86.0, -150.0), (-86.0, -136.0), (-74.0, -143.0)]

mb.PALETTE.update({
    "rs_clad": "7d8a80", "rs_clad_dark": "6f7b72", "rs_clad_light": "89968c",
    "rs_rock": "6d6a63", "rs_rock_dark": "5b5852", "rs_rock_light": "7b7870", "rs_lichen": "77755a",
    "lb_navy": "2f4252", "lb_cream": "b8ad92", "lb_gold": "9c7f45", "lb_back": "5f7478", "lb_belly": "b39a88",
    "lb_fish": "a9705c", "lb_red": "8a3f33", "lb_net": "5f6f5c", "lb_net_dark": "46543f", "lb_cork": "a8683c",
    "rs_tank": "a3a49e", "rs_tank_dark": "93948e", "rs_tank_light": "afb0aa",
})


def paint_clad(rng):
    """Profiled cladding sheets, a rib every 25 cm, faded paint, rust at the laps."""
    c = Canvas(64, 64, "rs_clad")
    c.noise(0, 0, 64, 64, ["rs_clad_dark", "rs_clad_light"], 0.1, rng)
    for x in range(0, 64, 8):
        for y in range(64):
            c.put(x, y, "rs_clad_dark")
            c.put(x + 1, y, "rs_clad_light")
    for y in (0, 32):
        for x in range(64):
            c.put(x, y, "rs_clad_dark")
    R._streaks(c, ["rp_rust", "rs_clad_dark"], 7, rng, starts=(31, 63), length=(4, 12))
    return c


def paint_rock(rng):
    c = Canvas(64, 64, "rs_rock")
    c.noise(0, 0, 64, 64, ["rs_rock_dark", "rs_rock_light"], 0.3, rng)
    c.blotch(["rs_rock_dark", "rs_rock_light", "rs_lichen"], 14, rng, size=(3, 9))
    for _ in range(6):
        x, y = rng.randrange(64), rng.randrange(64)
        for k in range(rng.randrange(6, 18)):
            c.put(x % 64, y % 64, "rx_black")
            x += rng.choice((-1, 0, 1))
            y += 1
    return c


def paint_tank(rng):
    """A storage tank's welded courses (1 m tall plates), pale paint, rust running from the seams."""
    c = Canvas(64, 64, "rs_tank")
    c.noise(0, 0, 64, 64, ["rs_tank_dark", "rs_tank_light"], 0.1, rng)
    for y in (0, 32):
        for x in range(64):
            c.put(x, y, "rs_tank_dark")
    for x0 in (0, 40):
        for y in range(0, 32):
            c.put(x0, y, "rs_tank_dark")
    for x0 in (20, 52):
        for y in range(32, 64):
            c.put(x0, y, "rs_tank_dark")
    R._streaks(c, ["rp_rust", "rs_tank_dark"], 10, rng, starts=(31, 63), length=(4, 14))
    return c


KIT.update({"rs_clad": paint_clad, "rs_rock": paint_rock, "rs_tank": paint_tank})


def top_of(kind):
    return TOPS.get(kind, 99.0)


def band_list(kind, outside):
    if kind == "lighthouse":
        return [(-99.0, SHORE + 0.5, "rs_plinth"), (SHORE + 0.5, SHORE + 21.0, "rip_white"), (SHORE + 21.0, 99.0, "rip_red")]
    out = [(-99.0, SHORE + 0.6, "rs_plinth"), (SHORE + 0.6, 99.0, outside)]
    if kind == "cannery":                      # (0.41.43) red boards, a white board under the eaves
        out = [out[0], (SHORE + 0.6, SHORE + 9.5, outside), (SHORE + 9.5, 99.0, "rr_boards")]
    elif kind == "nshed2":                     # (the clinic: whitewash over a teal dado)
        out = [out[0], (SHORE + 0.6, SHORE + 1.5, "rr_wash@teal"), (SHORE + 1.5, 99.0, outside)]
    return out


def use_plaza_helpers():
    """Point make_riptide_plaza's wall / band / frame code at this model."""
    P.OX, P.OZ = OX, OZ
    P.BUILDINGS = BUILDINGS
    P.top_of = top_of
    P.band_list = band_list


def north_decals(rng):
    real = R.Atlas
    R.Atlas = lambda size=256: real(1024)
    try:
        a = R.tower_decals(rng)            # (the furniture's drawers, screens and the NO SMOKING sign)
    finally:
        R.Atlas = real
    for name in ("CANNERY", "COLD STORE", "LOCKERS", "OFFICE", "FUEL DEPOT", "PORT CLINIC"):
        w, h, p = R._sign(name, "rw_white", "rx_black", 3 if name in ("CANNERY", "FUEL DEPOT") else 2)
        a.add("n_" + name, w, h, p)
    a.add("n_LABEL", *label())
    a.add("n_NET", *net())
    return a


def label():
    """(0.41.43) The cannery's own tin label, painted big on its street side and long faded: a cream band between two
    dark ones, a salmon, the brand."""
    w, h = 288, 96

    def paint(c):                                  # (a canvas's y runs up)
        rng = random.Random("label")
        c.rect(0, 0, w, h, "lb_navy")
        c.rect(0, 12, w, h - 12, "lb_cream")
        c.rect(0, 15, w, 17, "lb_gold")
        c.rect(0, h - 17, w, h - 15, "lb_gold")
        cx, cy, half = 92, 48, 62
        for x in range(-half, half):               # the fish: a spindle with a forked tail
            t = x / half
            r = int(21 * (1 - abs(t) ** 2.2)) if x < half * 0.62 else int(5 + (t - 0.62) * 48)
            for y in range(-r, r + 1):
                if x > half * 0.8 and abs(y) < (t - 0.8) * 60:
                    continue
                c.put(cx + x, cy + y, "lb_back" if y > r * 0.35 else ("lb_belly" if y < -r * 0.45 else "lb_fish"))
        for k in range(26):                         # spots
            x, y = rng.randrange(-40, 34), rng.randrange(3, 13)
            c.rect(cx + x, cy + y, cx + x + 2, cy + y + 2, "lb_navy")
        c.rect(cx - 46, cy + 1, cx - 42, cy + 5, "rw_white")
        c.rect(cx - 45, cy + 2, cx - 43, cy + 4, "rx_black")
        for y in range(-12, 13):                    # the gill
            c.put(cx - 32 - abs(y) // 5, cy + y, "lb_navy")
        c.rect(cx - 12, cy + 18, cx + 8, cy + 25, "lb_back")
        c.text(168, 54, "NORTH", "lb_navy", 4)
        c.text(168, 31, "POINT", "lb_navy", 4)
        c.text(168, 19, "SALMON", "lb_red", 2)
        for y in range(h):                          # flaking with the boards it is painted on
            for x in range(w):
                if rng.random() < 0.05 or (x % 8 == 0 and rng.random() < 0.55):
                    c.put(x, y, "clear")
        for _ in range(46):
            x, y, n = rng.randrange(w), rng.randrange(h), rng.randrange(3, 13)
            for j in range(n):
                for i in range(1 + (j % 3 > 0)):
                    if x + i < w and y + j < h:
                        c.put(x + i, y + j, "clear")
    return w, h, paint


def net():
    """A fishing net hung up to dry, its cork line along the top."""
    w, h = 96, 64

    def paint(c):
        c.rect(0, 0, w, h, "clear")
        for x in range(w):
            sag = int(5 * math.sin(math.pi * (x % 32) / 32))
            foot = h - 6 - int(6 * math.sin(x * 0.11) + 3 * math.sin(x * 0.31))
            for y in range(sag, foot):
                if (x + y - sag) % 6 == 0 or (x - y + sag) % 6 == 0:
                    c.put(x, h - 1 - y, "lb_net" if (x + y) % 5 else "lb_net_dark")
            c.put(x, h - 1 - sag, "lb_net_dark")
            if x % 8 < 3:
                c.put(x, h - 1 - sag, "lb_cork")
                c.put(x, h - 2 - sag, "lb_cork")
    return w, h, paint


def sign(m, name, n, at, a_mid, y, width, mt="decals"):
    u0, v0, u1, v1 = m.decals.regions[name]
    h = width * (v1 - v0) / (u1 - u0)
    if n[2]:
        flat(m.b, n, at - OZ + n[2] * 0.015, a_mid - OX - width / 2, a_mid - OX + width / 2, y, y + h, mt, m.d(name))
    else:
        flat(m.b, n, at - OX + n[0] * 0.015, a_mid - OZ - width / 2, a_mid - OZ + width / 2, y, y + h, mt, m.d(name))


# ------------------------------------------------------------------------------------------------ pieces
def rock(m, row):
    m.box(row["pos"], row["size"], lambda n, mid, q: None if n[1] < -0.7 else ("rr_moss" if n[1] > 0.7 else "rs_rock", uv_world(1.0)),
          yaw=row["yaw"])


def tanks(m):
    """Each tank (an octagon of two 9 m squares for collision) drawn round: 16 sides, r 4.75, a shallow cone of a roof,
    a rail round its top, a ladder cage up the side, a dark band of pipework at its foot."""
    b = m.b
    for (x, z), band in zip(TANKS, ("oxide", "harbour", "butter")):
        c = (x - OX, SHORE + 5.0, z - OZ)
        cyl(b, c, 4.75, 10.0, "rs_tank", "rip_roof", sides=16, caps=(False, True))
        cyl(b, (c[0], SHORE + 7.5, c[2]), 4.77, 1.0, "rs_tank@" + band, None, sides=16, caps=(False, False))   # (its colour)
        cyl(b, (c[0], SHORE + 10.2, c[2]), 2.4, 0.4, "rip_roof", "rip_roof", sides=12, caps=(False, True))   # the crown
        for k in range(16):                      # the rail round the top: posts
            import math
            a = 2 * math.pi * (k + 0.5) / 16
            px, pz = c[0] + math.cos(a) * 4.6, c[2] + math.sin(a) * 4.6
            m.box((px, SHORE + 10.55, pz), (0.06, 1.1, 0.06), mat("rip_yellow"), cull=False)
        cyl(b, (c[0], SHORE + 11.05, c[2]), 4.62, 0.08, "rip_yellow", "rip_yellow", sides=16, caps=(False, False))
        # the ladder cage on the side facing the bund's gate (south-west)
        lx, lz = c[0] - 3.45, c[2] + 3.45
        for dx, dz in ((-0.25, 0.25), (0.25, -0.25)):
            m.box((lx + dx, SHORE + 6.15, lz + dz), (0.08, 7.7, 0.08), mat("rip_yellow"), cull=False)   # (starts over head height)
        for k in range(3, 10):
            m.box((lx, SHORE + 0.3 + k, lz), (0.6, 0.08, 0.6), mat("rip_yellow"), yaw=45, cull=False)
        cyl(b, (c[0], SHORE + 0.3, c[2]), 4.8, 0.6, "rip_iron", None, sides=16, caps=(False, False))


LH_C = (-60.0, -162.5)      # the lighthouse's middle (world)


def lh_piece(m, row, kind):
    """(0.38.5) The lighthouse (gen_riptide.py lighthouse()): white outside with a red band; inside, plank floors and
    whitewash over a green dado in each room (the map design pass);
    the watch room, its gallery rail and roof red, the gallery and the ledge grey."""
    c = row["pos"]
    cx, cz = LH_C[0] - OX, LH_C[1] - OZ

    def style(n, mid, q):
        if n[1] < -0.7:
            return "rq_conc" if kind in ("lh_gallery", "lh_ledge", "lh_roof") or mid[1] > SHORE + 1.0 else None
        if n[1] > 0.7:
            return "rip_red" if kind == "lh_roof" else ("rq_plank" if kind == "lh_floor" else "rq_conc")
        out = n[0] * (mid[0] - cx) + n[2] * (mid[2] - cz) > 0
        if kind in ("lh_shaft", "lh_parapet"):
            return "rip_machine"
        if kind in ("lh_gallery", "lh_ledge", "lh_floor"):
            return "rq_conc"
        if kind in ("lh_rail", "lh_watch", "lh_roof"):
            return "rip_red" if out or kind == "lh_rail" else "rip_white"
        if not out:
            return "rip_panel_g" if (mid[1] - SHORE) % 7.0 < 1.2 else "rip_white"
        if mid[1] < SHORE + 0.6:
            return "rs_plinth"
        return "rip_red" if SHORE + 9.0 < mid[1] < SHORE + 12.0 or SHORE + 21.0 < mid[1] < SHORE + 24.0 else "rip_white"
    if kind == "lh" and row["size"][1] > 1.5:
        # (the stages' panels run their full height: cut them at the bands' edges)
        y0, y1 = c[1] - row["size"][1] / 2, c[1] + row["size"][1] / 2
        cuts = sorted({y0, y1} | {v for v in (SHORE + 0.6, SHORE + 9.0, SHORE + 12.0, SHORE + 21.0, SHORE + 24.0,
                                         *(SHORE + f * 7.0 + d for f in range(4) for d in (0.0, 1.2))) if y0 < v < y1})
        for ya, yb in zip(cuts, cuts[1:]):
            m.box((c[0], (ya + yb) / 2, c[2]), (row["size"][0], yb - ya, row["size"][2]), style, yaw=row["yaw"])
        return
    m.box(c, row["size"], style, yaw=row["yaw"])


def lantern(m, row):
    """(0.38.2) The lighthouse's lantern over the watch room (out of reach): a glazed drum on iron posts round the
    lamp, a red cap and a vent on top."""
    c, s = row["pos"], row["size"]
    y0, y1 = c[1] - s[1] / 2, c[1] + s[1] / 2
    b = m.b
    cyl(b, (c[0], y0 + 0.2, c[2]), 1.6, 0.4, "rip_red", "rip_red", sides=12)      # (its box is 2.2 m square)
    cyl(b, (c[0], y0 + 1.4, c[2]), 1.4, 2.0, "rip_glass", None, sides=12, caps=(False, False))
    for k in range(6):
        a = 2 * math.pi * k / 6
        m.box((c[0] + math.cos(a) * 1.4, y0 + 1.4, c[2] + math.sin(a) * 1.4), (0.1, 2.0, 0.1), mat("rip_iron"), cull=False)
    m.box((c[0], y0 + 1.3, c[2]), (0.8, 1.0, 0.8), mat("rip_bright"), cull=False)       # the lamp
    cyl(b, (c[0], y0 + 2.6, c[2]), 1.55, 0.3, "rip_red", "rip_red", sides=12)
    cyl(b, (c[0], y0 + 2.9, c[2]), 0.9, 0.3, "rip_red", "rip_red", sides=12)
    cyl(b, (c[0], y1 - 0.075, c[2]), 0.25, 0.15, "rip_iron", "rip_iron", sides=8)


def canline(m, row):
    """A canning line: a steel frame, a dark belt along the top, yellow guards, the cans riding it."""
    c, s = row["pos"], row["size"]
    x0, x1 = c[0] - s[0] / 2, c[0] + s[0] / 2
    y0, y1 = c[1] - s[1] / 2, c[1] + s[1] / 2
    z0, z1 = c[2] - s[2] / 2, c[2] + s[2] / 2
    m.box((c[0], (y0 + y1 - 0.5) / 2, c[2]), (s[0], s[1] - 0.5, s[2]),
          lambda n, mid, q: None if n[1] < -0.7 else ("rq_rubber" if n[1] > 0.7 else "rip_machine"))
    for zz in (z0 + 0.06, z1 - 0.06):          # guards along both sides, posts every 2 m
        m.box((c[0], y1 - 0.12, zz), (s[0], 0.08, 0.06), mat("rip_yellow"), cull=False)
        for k in range(int(s[0] // 2) + 1):
            xx = min(x1 - 0.04, x0 + 0.04 + 2.0 * k)
            m.box((xx, y1 - 0.31, zz), (0.06, 0.38, 0.06), mat("rip_yellow"), cull=False)
    rng = random.Random(str(c))
    for k in range(18):                         # cans in a few rows on the belt
        xx = x0 + 0.4 + k * (s[0] - 0.8) / 17
        for zz in (c[2] - 0.35, c[2], c[2] + 0.35):
            if rng.random() < 0.6:
                m.box((xx, y1 - 0.5 + 0.07, zz), (0.1, 0.14, 0.1), mat("rip_bright"), cull=False)


def cooker(m, row):
    """A retort: a long steel drum on two saddles, a hatch at one end, a gauge pipe on top."""
    c, s = row["pos"], row["size"]
    r = s[2] / 2 - 0.05                      # (as wide as its box; up on saddles so it fills the box's height too)
    yc = c[1] + s[1] / 2 - r - 0.05
    cyl(m.b, (c[0], yc, c[2]), r, s[0] - 0.2, "rip_pipe", "rip_iron", axis="x", sides=12)
    for dx in (-s[0] / 2 + 1.2, s[0] / 2 - 1.2):
        base = c[1] - s[1] / 2
        m.box((c[0] + dx, (base + yc) / 2, c[2]), (0.4, yc - base, s[2] - 0.2), mat("rip_iron"), cull=False)
    m.box((c[0] + s[0] / 2 - 1.5, yc + r, c[2]), (0.5, 0.1, 0.5), mat("rip_iron"), cull=False)     # (a hatch on top)


def details(m):
    b = m.b
    for name, info in BUILDINGS.items():
        if info[5]:
            for x0, x1, z0, z1 in info[0]:
                p = [P.W((x0, SHORE + 0.005, z0)), P.W((x1, SHORE + 0.005, z0)), P.W((x1, SHORE + 0.005, z1)),
                     P.W((x0, SHORE + 0.005, z1))]
                b.poly([p[0], p[3], p[2], p[1]], (0, 1, 0), info[5], uv_world())
    X = lambda x: x - OX    # noqa: E731
    Z = lambda z: z - OZ    # noqa: E731
    # high-bay lamps over the hall, lamps under the deck, in the deck offices and in the sheds
    for x in range(-126, -97, 8):
        for z in (-160.0, -150.0, -140.0):
            R.t_lamp(m, X(x), SHORE + 10.0, Z(z), 1.6, 0.5)
    for z in (-164.0, -154.0, -138.0):
        R.t_lamp(m, X(-138.0), DECK - 0.25, Z(z))
    for z in (-161.0, -135.0):
        R.t_lamp(m, X(-138.0), DECK + 2.75, Z(z))
    for (x0, x1, z0, z1), key in zip([BUILDINGS[k][0][0] for k in ("nshed1", "nshed2", "nshed3")], ("nshed1", "nshed2", "nshed3")):
        R.t_lamp(m, X((x0 + x1) / 2), TOPS[key], Z((z0 + z1) / 2))
    for f in range(1, 5):                      # the lighthouse's rooms (off the shaft), the keeper's house
        for dx in (-1.7, 1.7):
            R.t_lamp(m, X(LH_C[0] + dx), SHORE + 7.0 * f - 0.25, Z(LH_C[1]), 1.0, 0.4)
    R.t_lamp(m, X(-70.0), SHORE + 3.0, Z(-162.75))
    # signs
    sign(m, "n_CANNERY", (0, 0, 1), -130.0 + 0.15, -121.0, SHORE + 7.6, 7.0)
    sign(m, "n_CANNERY", (1, 0, 0), -96.0 + 0.15, -147.0, SHORE + 7.8, 5.0)
    sign(m, "n_COLD STORE", (1, 0, 0), -134.0 + 0.15, -164.0, SHORE + 2.55, 1.2)
    sign(m, "n_LOCKERS", (1, 0, 0), -134.0 + 0.15, -154.0, SHORE + 2.55, 1.0)
    sign(m, "n_OFFICE", (0, 0, 1), -156.0 + 0.15, -136.0, DECK + 2.5, 0.9)
    sign(m, "n_OFFICE", (0, 0, -1), -140.0 - 0.15, -138.0, DECK + 2.5, 0.9)
    sign(m, "n_FUEL DEPOT", (0, 0, 1), -128.0 + 0.15, -86.0, SHORE + 0.15, 2.2)
    sign(m, "no_smoking", (0, 0, 1), -128.0 + 0.15, -74.0, SHORE + 0.2, 0.9)
    sign(m, "n_PORT CLINIC", (0, 0, -1), -122.0 - 0.15, -108.0, SHORE + 2.75, 2.2)      # (0.38.7: over both doors)
    sign(m, "n_PORT CLINIC", (0, 0, 1), -112.0 + 0.15, -113.0, SHORE + 2.75, 2.2)


def hang(m, a, b, sag, what):
    """A line strung overhead from a to b (world), sagging: "lamps" or "flags" on it. Out of reach, nothing to bump into."""
    n = max(4, int(math.dist(a, b) / 0.9))
    pts = []
    for k in range(n + 1):
        t = k / n
        p = [a[i] + (b[i] - a[i]) * t for i in range(3)]
        pts.append((p[0] - OX, p[1] - sag * 4 * t * (1 - t), p[2] - OZ))
    rng = random.Random(str(a))
    yaw = math.degrees(math.atan2(b[0] - a[0], b[2] - a[2]))
    for p, q in zip(pts, pts[1:]):
        mid = [(p[i] + q[i]) / 2 for i in range(3)]
        flat_len = math.hypot(q[0] - p[0], q[2] - p[2])
        m.box((mid[0], mid[1], mid[2]), (0.04, abs(q[1] - p[1]) + 0.04, flat_len), mat("rip_iron"), yaw=yaw, cull=False)
        if what == "lamps":
            m.b.group = bake_light.GLOW
            m.box((mid[0], mid[1] - 0.14, mid[2]), (0.14, 0.2, 0.14), mat("rip_lamp"), yaw=yaw, cull=False)
            m.b.group = None
        elif rng.random() < 0.85:                   # (one in seven has blown away)
            c = rng.choice(("rip_cont_a", "rip_cont_b", "rip_yellow", "rip_white", "rip_white", "rip_cont_c"))
            drop = rng.choice((0.3, 0.42, 0.5))
            m.box((mid[0], mid[1] - drop / 2, mid[2]), (0.02, drop, 0.5), mat(c), yaw=yaw, cull=False)


def life(m):
    """(0.41.43, owner: "make the map look a bit more alive in that area") The fish quay's colours and gear: the label on
    the street side, nets and floats along the walls, lamps over the gates, signal flags and lamps strung over the
    street. Pictures and things over head height only: nothing here has or needs a collision box."""
    G = "graffiti"
    s_wall, e_wall, n_wall, w_wall = -130.0 + 0.15, -96.0 + 0.15, -166.0 - 0.15, -142.0 - 0.15
    sign(m, "n_LABEL", (0, 0, 1), s_wall, -121.0, SHORE + 1.45, 10.5, G)
    sign(m, "n_LABEL", (1, 0, 0), e_wall, -161.6, SHORE + 3.6, 7.6, G)
    for n, at, mid, y in (((0, 0, 1), s_wall, -100.0, 1.9), ((1, 0, 0), e_wall, -150.6, 2.1), ((-1, 0, 0), w_wall, -158.0, 1.9),
                          ((-1, 0, 0), w_wall, -140.6, 1.9), ((0, 0, -1), n_wall, -131.0, 1.9), ((0, 0, -1), n_wall, -106.0, 1.9),
                          ((1, 0, 0), -136.0 + 0.15, -120.2, 1.5), ((-1, 0, 0), -150.0 - 0.15, -120.4, 1.5)):
        sign(m, "n_NET", n, at, mid, SHORE + y, 3.6, G)
        rng = random.Random(str((at, mid)))
        for k in range(7):                          # floats on the net's top line
            a, yy = mid - 1.6 + k * 0.53, SHORE + y + rng.uniform(2.2, 2.45)
            c = rng.choice(("rip_cont_a", "rip_yellow", "rip_white", "rip_cont_a"))
            p = (a - OX, yy, at - OZ + n[2] * 0.13) if n[2] else (at - OX + n[0] * 0.13, yy, a - OZ)
            cyl(m.b, p, 0.12, 0.26, c, c, sides=8)
    for n, at, mid, y in (((0, 0, 1), s_wall, -134.0, 4.3), ((0, 0, 1), s_wall, -108.0, 4.3), ((1, 0, 0), e_wall, -140.0, 4.3),
                          ((0, 0, -1), n_wall, -120.0, 4.3), ((0, 0, 1), -118.0 + 0.15, -147.0, 3.0),
                          ((0, 0, -1), -122.0 - 0.15, -105.6, 3.4), ((0, 0, 1), -114.0 + 0.15, -67.0, 3.0)):   # lamps over the doors
        def at3(out, up):
            return (mid - OX, SHORE + y + up, at - OZ + n[2] * out) if n[2] else (at - OX + n[0] * out, SHORE + y + up, mid - OZ)
        m.box(at3(0.3, 0.2), (0.06, 0.06, 0.6) if n[2] else (0.6, 0.06, 0.06), mat("rip_iron"), cull=False)
        m.box(at3(0.55, 0.1), (0.5, 0.12, 0.5), mat("rq_corr@teal"), cull=False)
        m.b.group = bake_light.GLOW
        m.box(at3(0.55, 0.0), (0.26, 0.1, 0.26), mat("rip_lamp"), cull=False)
        m.b.group = None
    for x, z in ((-142.0, -130.0), (-96.0, -130.0), (-96.0, -166.0), (-142.0, -166.0)):          # white corner boards
        sx, sz = (1 if x > -120 else -1), (1 if z > -150 else -1)
        m.box((x + sx * 0.17 - OX, SHORE + 5.05, z - sz * 0.05 - OZ), (0.05, 8.9, 0.4), mat("rr_boards"), cull=False)
        m.box((x - sx * 0.05 - OX, SHORE + 5.05, z + sz * 0.17 - OZ), (0.4, 8.9, 0.05), mat("rr_boards"), cull=False)
    top = SHORE + 5.0
    hang(m, (-115.0, SHORE + 7.4, s_wall), (-113.0, top + 0.2, -122.1), 0.5, "flags")
    hang(m, (-103.0, SHORE + 7.6, s_wall), (-101.0, top + 0.2, -122.1), 0.5, "flags")
    hang(m, (-130.0, SHORE + 7.2, s_wall), (-116.1, top + 0.1, -121.6), 0.9, "lamps")


def build_north(name="north_point"):
    use_plaza_helpers()
    mb.BUILDING_NAME[0] = name
    with open(os.path.join(ROOT, "art_source", "buildings", name + ".json")) as f:
        data = json.load(f)
    assert data.get("map") == "riptide", f"{name}: not a Riptide model"
    textures, mat_info = {}, {}
    for kit, painter in KIT.items():
        textures["kit_" + kit] = Texture("kit_" + kit, os.path.join(R.KIT_DIR, kit + ".png"), painter, random.Random(kit))
    atlas = north_decals(random.Random(name))
    decal_png = os.path.join(ROOT, "art_source", "textures", name + "_decals.png")
    if os.path.exists(decal_png):
        os.remove(decal_png)
    textures[name + "_decals"] = Texture(name + "_decals", os.path.join("art_source", "textures", name + "_decals.png"),
                                         lambda r: atlas.c, random.Random(name))
    mat_info["decals"] = (name + "_decals", False, False)
    mat_info["graffiti"] = (name + "_decals", True, False)
    m = Model(data, atlas)
    m.b.land = (2.5, 78.0)                     # (the paving, up to 2 m from the quay's edge)
    m.rng = random.Random(name)
    P._M[0] = m
    R._against = P.against
    outside = []
    for row in data["boxes"]:
        kind = row.get("kind") or ""
        if kind == "pallets":
            R.t_prop(m, dict(row, kind="crates"))
        elif kind in P.PROP_KINDS or kind in ("tool_cab", "drums", "sick_bed", "med_cab") or kind.startswith("chair_"):
            R.t_prop(m, row)
        elif kind == "rock":
            rock(m, row)
        elif kind == "tank":
            pass                                   # (drawn round, below)
        elif kind == "bund":
            m.box(row["pos"], row["size"], lambda n, mid, q: "rip_yellow" if n[1] > 0.7 else Q.concrete_style(n, mid, q))
        elif kind == "canline":
            canline(m, row)
        elif kind == "cooker":
            cooker(m, row)
        elif kind == "lantern":
            lantern(m, row)
        elif kind == "lh_stair":
            R.stair_flight(m, row, "rq_plank", "rip_wood", under="rip_wood")
        elif kind.startswith("lh"):
            lh_piece(m, row, kind)
        elif kind in ("cannery", "lighthouse", "nshed", "keeper"):
            P.building_piece(m, row, kind, outside)
        else:
            m.box(row["pos"], row["size"], mat("rip_iron"), yaw=row["yaw"], pitch=row["pitch"])
    P.outside_bands(m, outside)
    for o in data["openings"]:
        P.frame(m, o)
    tanks(m)
    details(m)
    life(m)
    b = m.b
    bake_light.CELL = 3.0
    bake_light.DARK = 0.6
    R.drop_buried(b, mat_info)
    mb.unfight(b, KIT)
    bake_light.bake(b, [r for r in data["boxes"] if not r["pitch"] and not r["yaw"]])
    RC.finish(b, name)
    cells = R.riptide_atlas()
    tris = sum(len(f) - 2 for f in b.faces)
    print(f"{name}: {tris} triangles, {len(set('riptide_atlas' if mn in cells else mn for mn in b.mat_names))} materials")
    out = os.path.join(ROOT, "assets", "models", "buildings", name + ".glb")
    mb.write_glb(out, b, textures, mat_info, atlas=cells, atlas_name="riptide_atlas")
    mb.set_import_script(out)
    print("exported", out)
    return tris
