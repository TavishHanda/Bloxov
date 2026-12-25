"""Kit bags: what a dead PMC, raider, guard or boss leaves on the ground (scripts/loot_container.gd, KIT_BAGS): one closed
bag, its shape and colours telling whose it was (owner, 2026-12-22: "a bag type for each type of enemy"). Searching it throws the top open. It shows nothing of
what's in it, shut or open (owner, 2026-12-22, after the pile of gear it was: "you think that's what you're getting, and
then you just get beans"), and it isn't any backpack you can own. Never a body bag, nor a body: owner, store rules.

Made in Blender (`pip install bpy`): python3 art_source/scripts/make_kit_bag.py [blend=/tmp/bag] [look ...]
Writes assets/models/loot/kit_bag_<look>.glb. It lies along x, on the floor at the origin, its front to -z. "Lid" is what
LootContainer.set_open swings.
"""

import math
import os
import random
import sys

import item_kit as k
import make_items as items
from light_kit import colour_in, join, light_block, lighten, use
import bpy
import bmesh
from mathutils import Matrix, Vector

HERE = os.path.dirname(os.path.abspath(__file__))
OUT = os.path.join(HERE, "..", "..", "assets", "models", "loot")

lighten()
use(items)

# Colours of their own, for the ground (item_kit.py's are for the inventory pictures).
k.C.update(charcoal="74787f", charcoal_dk="5a5d64", slate="8b9bad", slate_dk="687686", navy="5873a6", navy_dk="465a84", hi_vis="ffdc3c",
    orange="f79a3c", orange_dk="c96a24", rubber="4a4e52", burlap="cdb482", burlap_dk="a08a58", leaf="8db44c", leaf_dk="66883a",
    leather="b07446", leather_dk="744a2c", sand="dcc796", sand_dk="b89f6c", band="d04438", bone="f0ebdc", lens="7fdcf4", amber="ffcf40",
    drab="98a764", drab_dk="6f7c48", trooper="6f9455", trooper_dk="4d6a3a", ace="d5443a", ace_dk="4f5664", cream="e9deb8", eye="4fe070")

# The shapes. `wide`, `high`: half its depth and its height (1/32 m); `square`: 1 = round, towards 0 = a box; `narrow`: how much
# narrower its top is; `open`: how far down its top opens (degrees from the top) and between which x; `full`: x, and how full it
# is there.
ROUND = dict(wide=9.0, high=12.5, square=0.85, narrow=0, open=(58, 12.5),
             full=[(-19.2, 0.62), (-18.6, 0.8), (-17.2, 0.93), (-15, 0.99), (-12.5, 1.0), (-8, 0.95), (-3, 1.02), (2, 1.04), (7.5, 0.95),
                   (12.5, 1.0), (15, 0.98), (17.2, 0.92), (18.6, 0.8), (19.2, 0.62)])
BOX = dict(wide=8.6, high=13, square=0.4, narrow=0.06, open=(52, 12.5),
           full=[(-15.6, 0.86), (-15.1, 0.95), (-12.5, 1.0), (-6, 0.985), (0, 1.02), (6, 0.985), (12.5, 1.0), (15.1, 0.95), (15.6, 0.86)])
TOOLS = dict(wide=9.4, high=15, square=0.5, narrow=0.4, open=(48, 11.5),
             full=[(-14.6, 0.84), (-14.0, 0.95), (-11.5, 1.0), (-5, 0.98), (0, 1.0), (5, 0.98), (11.5, 1.0), (14.0, 0.95), (14.6, 0.84)])
FLAT = dict(wide=10.5, high=8.5, square=0.5, narrow=0.05, open=(66, 11.5),
            full=[(-14.2, 0.85), (-13.6, 0.95), (-11.5, 1.0), (-4, 0.97), (1, 1.04), (5, 0.97), (11.5, 1.0), (13.6, 0.95), (14.2, 0.85)])
DRY = dict(wide=8.2, high=14, square=0.95, narrow=0, open=(50, 9.5),
           full=[(-16.2, 0.75), (-15.2, 0.93), (-13, 1.0), (-9.5, 1.03), (-3, 1.0), (3, 1.02), (9.5, 0.98), (12.5, 0.88), (15, 0.66), (17, 0.42)])
SACK = dict(wide=10, high=13, square=0.95, narrow=0, open=(50, 9.5),
            full=[(-15.4, 0.6), (-14.4, 0.82), (-12, 1.0), (-9.5, 1.06), (-4, 0.99), (1, 1.07), (5, 0.98), (9.5, 0.92), (12, 0.68), (13.6, 0.3), (15.4, 0.42)])
BIG = dict(ROUND, wide=10.6, high=15.5)

# A bag for each kind of enemy, in what they wear: shape, canvas, ends, belts, metal, what else it has (`extra`).
LOOKS = {
    "pmc": (ROUND, "wood", "olive_dk", "black", "steel", ["pocket", "strap"]),
    "bloxov": (ROUND, "charcoal", "charcoal_dk", "amber", "amber", ["pocket", "strap", "stripes"]),
    # Frontlines
    "raider": (ROUND, "charcoal", "drab", "black", "steel", ["pocket", "strap", "armband"]),
    "sniper": (SACK, "burlap", "burlap", "drab_dk", "leather", ["leaves", "neck"]),
    "bon": (BIG, "urban", "charcoal_dk", "band", "steel", ["pocket", "plates", "strap"]),
    # Riptide
    "deckhand": (DRY, "orange", "orange_dk", "rubber", "hi_vis", ["neck_roll", "reflect"]),
    "trooper": (BOX, "trooper", "trooper_dk", "black", "amber", ["pocket", "strap"]),
    "guard": (BOX, "charcoal_dk", "bone", "bone", "steel", ["pouches", "plates"]),
    "raijin": (BIG, "raijin", "purple_dk", "purple", "gold", ["pocket", "bolt", "strap"]),
    "ace": (BIG, "ace", "ace_dk", "bone", "bone", ["pocket", "spade", "strap"]),
    "orbit": (BIG, "cream", "charcoal_dk", "leather_dk", "steel", ["pocket", "ring", "strap"]),
    # The park
    "volt_trooper": (TOOLS, "navy", "navy_dk", "hi_vis", "steel", ["pouches", "strap"]),
    "volt_guard": (TOOLS, "charcoal_dk", "amber", "amber", "hi_vis", ["pouches", "stripes"]),
    "volt_spotter": (FLAT, "drab", "drab_dk", "black", "lens", ["pocket", "strap", "armband"]),
    "volt": (dict(TOOLS, wide=10.6, high=17), "navy_dk", "hi_vis", "hi_vis", "hi_vis", ["pocket", "bolt", "cable"]),
}
SHAPE = {}
# How big they are in the raid next to the sizes above (owner: "too big?"; a duffel was 1.2 m long), and a boss's.
SIZE, BOSS_SIZE = 0.8, 0.88
BOSSES = ("bon", "raijin", "ace", "orbit", "volt")


def full(x):
    line = SHAPE["full"]
    for (a, p), (b, q) in zip(line, line[1:]):
        if x <= b:
            return p + (q - p) * (x - a) / (b - a)
    return line[-1][1]


def round_at(x, a, out=0.0):
    """On the bag's skin at `x`, `a` degrees over from its top towards its back; `out` further out. Flat where it lies."""
    f, high, sq = full(x), SHAPE["high"], SHAPE["square"]
    s, c = math.sin(math.radians(a)), math.cos(math.radians(a))
    y = math.copysign(abs(c) ** sq, c) * (high / 2 * f + out)
    z = math.copysign(abs(s) ** sq, s) * (SHAPE["wide"] * f * (1 - SHAPE["narrow"] * (y / high + 0.5)) + out)
    return Vector((x, max(y + high / 2 * (0.94 + 0.06 * f), 0.1 - min(out, 0.0)), z))


def skin(xs, a0, a1, col, low, high, steps):
    """A strip of canvas round the bag, from `a0` to `a1` degrees, `low` to `high` out from its skin."""
    bm = bmesh.new()
    rows = []
    whole = a1 - a0 >= 360
    for x in xs:
        angles = [a0 + (a1 - a0) * i / steps for i in range(steps if whole else steps + 1)]
        rows.append([[bm.verts.new(round_at(x, a, out) * k.U) for a in angles] for out in (low, high)])
    n = len(rows[0][0])
    for r, s in zip(rows, rows[1:]):
        for i in range(n if whole else n - 1):
            j = (i + 1) % n
            bm.faces.new((r[1][i], r[1][j], s[1][j], s[1][i]))
            bm.faces.new((r[0][i], r[0][j], s[0][j], s[0][i]))
        if not whole:
            for i in (0, n - 1):
                bm.faces.new((r[0][i], r[1][i], s[1][i], s[0][i]))
    for r in (rows[0], rows[-1]):
        for i in range(n if whole else n - 1):
            j = (i + 1) % n
            bm.faces.new((r[0][i], r[0][j], r[1][j], r[1][i]))
    return k.smooth_part(bm, col, (0, 0, 0), (0, 0, 0))


def closed(xs, col):
    """The bag's skin along `xs`, all the way round, shut at both ends."""
    bm = bmesh.new()
    rings = [[bm.verts.new(round_at(x, 22.5 * i) * k.U) for i in range(16)] for x in xs]
    for r, s in zip(rings, rings[1:]):
        for i in range(16):
            bm.faces.new((r[i], r[(i + 1) % 16], s[(i + 1) % 16], s[i]))
    bm.faces.new(rings[-1])
    bm.faces.new(rings[0])
    return k.smooth_part(bm, col, (0, 0, 0), (0, 0, 0))


def front(x, y):
    """The z of the bag's front at `x`, `y` high."""
    return min((round_at(x, a) for a in range(-170, -9, 4)), key=lambda p: abs(p.y - y)).z


PATCHES = {   # (pixels on the pocket, or the front)
    "bolt": ["...###", "..###.", ".#####", "...##.", "..##..", ".##...", ".#...."],
    "star": ["....#....", "...###...", "#########", ".#######.", "..#####..", ".###.###.", ".#.....#."],
    "spade": ["....#....", "...###...", "..#####..", ".#######.", "#########", "###.#.###", "...###..."],
    "ring": ["..####..", ".#....#.", "#......#", "#..##..#", "#..##..#", "#......#", ".#....#.", "..####.."],
}


def make(look):
    shape, canvas, dark, belt, metal, extra = LOOKS[look]
    SHAPE.clear()
    SHAPE.update(shape)
    k.reset()
    down, reach = SHAPE["open"]
    wide, high = SHAPE["wide"], SHAPE["high"]
    xs = [x for x, _ in SHAPE["full"]]
    middle = [x for x in xs if abs(x) <= reach]
    left, right = [x for x in xs if x <= -reach], [x for x in xs if x >= reach]
    belts = (-reach * 0.64, reach * 0.6)
    # The body: canvas outside, plain dark lining inside, and its two ends.
    skin(middle, down, 360 - down, canvas, -0.45, 0, 10)
    skin(middle, down + 2, 358 - down, "iron", -0.9, -0.46, 8)
    closed(left, dark)
    closed(right, canvas if "neck" in extra or "neck_roll" in extra else dark)
    for x in (-reach, reach):
        skin([x - 0.4, x + 0.4], 0, 360, belt, -0.2, 0.3, 16)   # (the seams)
    for x in belts:
        skin([x - 1, x + 1], down + 1, 359 - down, belt, -0.1, 0.4, 10)
    for side, x in ((-1, xs[0]), (1, xs[-1])):
        if side > 0 and ("neck" in extra or "neck_roll" in extra):
            continue
        y = high * 0.72
        k.rod([(x + side * -0.3, y, -3), (x + side * 1.1, y - 0.5, -2.4), (x + side * 1.1, y - 0.5, 2.4), (x + side * -0.3, y, 3)], 0.5, belt)

    # What else it has.
    face = front(0, high * 0.42)
    if "pocket" in extra:
        light_block(-0.2, high * 0.42, face - 0.4, 11, high * 0.5, 2.4, canvas, 0.7, (6, 0, 0), (0.95, 0.9))
        light_block(-0.2, high * 0.62, face - 0.6, 11.6, 2.2, 2.9, dark, 0.5, (6, 0, 0))
        for x in (-3.2, 2.8) if not PATCHES.keys() & set(extra) else (-4.4, 4.0):
            light_block(x, high * 0.52, face - 2.2, 1.7, 1.5, 0.5, metal, 0.15)
        face -= 1.6
    if "pouches" in extra:
        for x in (-6.6, -0.2, 6.2):
            z = front(x, high * 0.36)
            light_block(x, high * 0.36, z - 0.6, 5.2, high * 0.46, 2.6, canvas, 0.5, (0, 0, 0), (0.95, 0.92))
            light_block(x, high * 0.54, z - 0.8, 5.7, 2, 3.1, dark if dark != "black" else "charcoal", 0.4)
            light_block(x, high * 0.44, z - 2.4, 1.5, 1.4, 0.5, metal, 0.1)
    for name, rows in PATCHES.items():
        if name in extra:
            size = high * 0.34 / len(rows)
            k.pixels(rows, {"#": "eye" if name == "ring" else metal}, 0, high * 0.33, face - 0.3, size, 0.6)
    if "stripes" in extra:   # (slanting ones, on its ends)
        for x in (xs[1], xs[-2]):
            s = math.copysign(1, x)
            skin(sorted((x - s * 0.4, x - s * 1.6)), 0, 360, "hi_vis", 0, 0.25, 16)
    if "reflect" in extra:
        for x in (-6.2, 6.4):
            skin([x + 2.6 - 0.6, x + 2.6 + 0.6] if x < 0 else [x - 3.2 - 0.6, x - 3.2 + 0.6], down + 1, 359 - down, "bone", 0, 0.2, 10)
        skin([-13.4, -12.2], 0, 360, "bone", 0, 0.2, 16)
    if "armband" in extra:
        x = xs[-1] - 3.4
        skin([x, x + 1.8], 0, 360, "band", 0, 0.25, 16)
    if "plates" in extra:   # (stiff corners)
        for x in (xs[0] + 1.8, xs[-1] - 1.8):
            for z in (-1, 1):
                p = round_at(x, z * 112, -0.6)
                light_block(p.x, p.y, p.z, 3.4, 4.0, 2.0, metal, 0.5)
    if "neck" in extra:   # (its mouth tied shut with a cord)
        for x in (13.1, 14.0):
            skin([x - 0.4, x + 0.4], 0, 360, belt, 0, 0.55, 10)
        k.rod([(13.4, high * 0.6, -2.6), (13.8, 4, -5), (12.6, 1.4, -7), (10.2, 0.5, -9.4)], 0.35, belt)
        k.rod([(13.4, high * 0.6, -2.6), (15.2, 3.4, -5.4), (16.6, 0.5, -6.6)], 0.35, belt)
    if "neck_roll" in extra:   # (its mouth rolled up and clipped)
        light_block(17.4, high * 0.47, 0, 2.6, 3.2, 12.5, "rubber", 0.8)
        light_block(18.9, high * 0.47, 0, 1.0, 2.0, 13.4, dark, 0.3)
        k.rod([(17.6, high * 0.47, -6.2), (15.4, high * 0.68, -5.6), (13.6, high * 0.82, 0), (15.4, high * 0.68, 5.6), (17.6, high * 0.47, 6.2)], 0.55, belt)
        light_block(13.6, high * 0.86, 0, 2.2, 1.2, 3.4, metal, 0.3)
    if "cable" in extra:   # (a coil of cable on its end)
        for r in (4.6, 3.6):
            k.ring(xs[0] - 0.8, high * 0.42, 0, r, 0.55, "black", (0, 0, 90), 10, 5)
    if "leaves" in extra:
        dice = random.Random(5)
        for i in range(34):
            x = dice.uniform(-13, 11.5)
            a = dice.choice((dice.uniform(-150, -down - 6), dice.uniform(down + 6, 150)))
            p = round_at(x, a, 0.3)
            light_block(p.x, p.y, p.z, dice.uniform(1.6, 3), 0.4, dice.uniform(1.4, 2.4), dice.choice(("leaf", "leaf_dk", "drab_dk")), 0,
                        (a + dice.uniform(-25, 25), dice.uniform(0, 90), dice.uniform(-20, 20)))
    if "strap" in extra:   # The shoulder strap, fallen in front of it.
        e, w, y = min(-xs[0], xs[-1]) - 3.7, wide * 0.84, high * 0.56
        k.rod([(-e, y, -w), (-e - 0.6, 3, -w - 2.8), (-e + 1.6, 0.7, -w - 5.6), (-6, 0.6, -w - 8), (3, 0.6, -w - 6.8), (e - 4.4, 0.6, -w - 8.2),
               (e + 1, 0.7, -w - 5), (e + 1.1, 3, -w - 2.4), (e, y, -w)], 0.62, belt)
        light_block(3, 0.8, -w - 6.8, 4.4, 1.2, 2.2, "black", 0.3, (0, 8, 0))

    # The top: its flap, zip, the belts across it with their buckles, and the two carrying handles lying over it.
    body = len(k.parts)
    skin(middle, -down - 1, down + 1, canvas, 0.0, 0.45, 8)
    skin(middle, -down - 1, down + 1, "iron", -0.3, -0.01, 6)
    skin([-reach + 0.3, reach - 0.3], -down - 4, -down + 1, "iron", 0.2, 0.6, 1)
    for x in belts:
        skin([x - 1, x + 1], -down - 1, down + 1, belt, 0.4, 0.9, 8)
        at = round_at(x, -down - 3, 0.9)
        light_block(x, at.y, at.z, 3.0, 2.4, 1.1, metal, 0.25, (32, 0, 0))
    if "leaves" in extra:
        for i in range(12):
            p = round_at(dice.uniform(-9, 9), dice.uniform(-42, 42), 0.7)
            light_block(p.x, p.y, p.z, dice.uniform(1.6, 3), 0.4, dice.uniform(1.4, 2.4), dice.choice(("leaf", "leaf_dk", "drab_dk")), 0,
                        (dice.uniform(-20, 20), dice.uniform(0, 90), dice.uniform(-20, 20)))
    else:
        for a, lean in ((-24, -10), (20, 9)):
            ends = [round_at(x, a, 0.9) for x in belts]
            up = [round_at(belts[0] + (belts[1] - belts[0]) * q, a + lean, 1.1) for q in (0.15, 0.39, 0.62, 0.85)]
            k.rod([tuple(p) for p in [ends[0], *up, ends[1]]], 0.55, belt)
    pull = round_at(-reach + 1.5, -down - 2, 1.0)
    light_block(pull.x, pull.y - 0.8, pull.z, 0.9, 2.4, 0.5, metal, 0.1)
    lid = k.parts[body:]
    tris = k.shade()
    colour_in()
    join(k.parts[:body], "Bag")
    ob = join(lid, "Lid")
    size = BOSS_SIZE if look in BOSSES else SIZE
    for o in bpy.data.objects:
        if o.type == "MESH":
            o.data.transform(Matrix.Scale(size, 4))
    # Hinged along the back of the opening.
    at = k.CONV @ Matrix.Translation(round_at(0, down) * k.U * size) @ k.CONV.inverted()
    ob.data.transform(at.inverted())
    ob.matrix_world = at
    for a in sys.argv[1:]:
        if a.startswith("blend="):
            bpy.ops.wm.save_as_mainfile(filepath="%s_%s.blend" % (a[6:], look))
    for o in list(bpy.data.objects):
        if o.type != "MESH":
            bpy.data.objects.remove(o)
    bpy.ops.export_scene.gltf(filepath=os.path.join(OUT, "kit_bag_%s.glb" % look), export_format="GLB", export_vertex_color="MATERIAL", export_yup=True)
    print("##", look, "tris", tris)


for one in [a for a in sys.argv[1:] if a in LOOKS] or LOOKS:
    make(one)
