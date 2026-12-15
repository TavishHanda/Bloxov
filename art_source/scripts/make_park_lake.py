"""The lake walk (park_lake, art step 2): round timber pilings under the pier, pedal boats tied up by it (hull,
seats, the paddle-wheel housing), the boat sheds' boathouse ends (a boat door to the water, BOAT HIRE over the
park side), the lake edge as big dressed stone blocks with a coping, the flume's channel water.
"""
import math
import os
import sys

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import park_props as P   # noqa: E402
import park_kit as K     # noqa: E402
from park_kit import Canvas, C, shade   # noqa: E402


def quay_blocks(rng):
    """The lake wall: big dressed stone blocks (1 x 0.5 m), dark wet joints, green-black tide line at the foot."""
    base = "6f6c64"
    c = Canvas(64, 64, C(base))
    c.noise(0, 0, 64, 64, [shade(base, 0.9), shade(base, 1.07)], 0.2, rng)
    for row in range(8):
        y = row * 8
        for x in range(64):
            c.put(x, y, shade(base, 0.6))
        off = 8 if row % 2 else 0
        for x in range(off, 64 + off, 16):
            for t in range(8):
                c.put(x % 64, y + t, shade(base, 0.6))
    for y in range(0, 22):
        for x in range(64):
            if rng.random() < 0.55 * (1 - y / 22):
                c.put(x, y, rng.choice([C("3e4a36"), C("444c3a"), C("3a3f36")]))
    return c


K.KIT.setdefault("pk_quay", quay_blocks)


def piling(m, row):
    f, W, H, L = P.row_frame(m, row)
    f.cyl(0.0, H / 2, 0.0, min(W, L) / 2 - 0.01, H, "pk_wood_dark", sides=8, cap="pk_planks_dark")
    return True


def boat(m, row):
    """A pedal boat: a round-nosed hull, two seats, the paddle housing behind them."""
    rng = P.seed(m, row)
    f, W, H, L = P.row_frame(m, row, turn_long=True)
    hull = rng.choice(("pk_siding_red", "pk_siding_teal", "pk_siding_yellow"))
    hx, hz = W / 2 - 0.02, L / 2 - 0.02
    base = []
    for k in range(14):                     # a stadium: round bow and stern
        a = 2 * math.pi * k / 14
        x, z = math.cos(a), math.sin(a)
        base.append((hx * x, hz * (z if abs(z) < 0.6 else math.copysign(0.6 + (abs(z) - 0.6) * 1.0, z))))
    deck = H * 0.6
    rings = [(0.0, 0.82, (0, 0)), (deck * 0.6, 0.97, (0, 0)), (deck, 1.0, (0, 0))]
    P.loft(f, base, rings, None, hull, "pk_planks_dark", rng, jit=0.0)
    for z in (-0.2, 0.5):                   # two bench seats and their backs, inside the box
        f.box(0.0, deck + 0.06, z, W - 0.7, 0.12, 0.45, "pk_steel_white")
        f.box(0.0, deck + (H - deck) / 2, z - 0.2, W - 0.74, H - deck, 0.08, "pk_steel_white")
    f.box(0.0, deck + (H - deck) / 2, -1.25, W - 0.9, H - deck, 0.7, "pk_steel_white")   # the paddle housing
    return True


def shed(m, row):
    """The boat sheds: weatherboard; the half over the water has a boat door on its lake end."""
    c, s = row["pos"], row["size"]
    over_water = c[1] - s[1] / 2 < -1.0

    def st(n, mid, q):
        if n[1] > 0.7:
            return "pk_roof_corr"
        if n[1] < -0.7:
            return "pk_planks_dark"
        if over_water and n[0] > 0.7:       # the lake end: a dark boat door from the water up
            h = s[1]
            w = s[2]
            return [(0.0, w, 0.0, 4.0, "pk_siding_wood"), (0.0, 0.8, 4.0, h, "pk_siding_wood"),
                    (w - 0.8, w, 4.0, h, "pk_siding_wood"), (0.8, w - 0.8, 4.0, 6.6, "pk_shutter_grey"),
                    (0.8, w - 0.8, 6.6, h, "pk_siding_wood")]
        if not over_water and mid[1] < 4.0:
            return [(0.0, 99.0, 0.0, 0.4, "pk_plinth"), (0.0, 99.0, 0.4, 99.0, "pk_siding_wood")]
        return "pk_siding_wood"
    m.box(c, s, st)
    return True


def kerb(m, row):
    m.box(row["pos"], row["size"], lambda n, mid, q: "pk_coping" if n[1] > 0.7 else (None if n[1] < -0.7 else "pk_quay"))
    return True


def water(m, row):
    c, s = P.keep_apart(m, row)
    m.box(c, s, lambda n, mid, q: "pk_water_flume" if n[1] > 0.7 else None, yaw=row["yaw"], pitch=row["pitch"], cull=False)
    return True


STYLES = {"piling": piling, "boat": boat, "shed": shed, "kerb": kerb, "flume_water": water}


def details(m):
    rows = m.data["boxes"]
    for r in rows:                          # BOAT HIRE over the park end of each shed (west face)
        if r.get("kind") == "shed" and r["pos"][1] - r["size"][1] / 2 > -0.5:
            c, s = r["pos"], r["size"]
            P.sign_board(m, (c[0] - s[0] / 2 - 0.02, 2.95, c[2]), -90.0, "BOAT HIRE", 0.4)
