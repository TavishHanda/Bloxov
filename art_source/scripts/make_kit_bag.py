"""Kit bags: what a dead PMC, raider, guard or boss leaves on the ground (scripts/loot_container.gd, KIT_BAGS): one zipped
canvas bag lying on its side, whose it was told by its colours. Searching it throws the top open. It shows nothing of
what's in it, shut or open (owner, 2026-12-22, after the pile of gear it was: "you think that's what you're getting, and
then you just get beans"), and it isn't any backpack you can own. Never a body bag, nor a body: owner, store rules.

Made in Blender (`pip install bpy`): python3 art_source/scripts/make_kit_bag.py [blend=/tmp/bag]
Writes assets/models/loot/<look>.glb. It lies along x, on the floor at the origin, its front to -z. "Lid" is what
LootContainer.set_open swings.
"""

import math
import os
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

# look: canvas, the ends and pocket, belts, metal
LOOKS = {
    "kit_bag": ("wood", "olive_dk", "black", "steel"),
    "kit_bag_olive": ("coyote", "coyote_dk", "black", "steel"),
    "kit_bag_boss": ("raijin", "purple_dk", "purple", "gold"),
}
# Sizes in 1/32 m, like the items'. The bag is this wide and high; its top opens between these x and up to this angle.
WIDE, HIGH = 9.0, 12.5
OPEN_X, OPEN_A = 12.5, 58
# Along the bag: x and how full it is there.
FULL = [(-19.2, 0.62), (-18.6, 0.8), (-17.2, 0.93), (-15, 0.99), (-12.5, 1.0), (-8, 0.95), (-3, 1.02), (2, 1.04), (7.5, 0.95),
        (12.5, 1.0), (15, 0.98), (17.2, 0.92), (18.6, 0.8), (19.2, 0.62)]


def full(x):
    for (a, p), (b, q) in zip(FULL, FULL[1:]):
        if x <= b:
            return p + (q - p) * (x - a) / (b - a)
    return FULL[-1][1]


def round_at(x, a, out=0.0):
    """On the bag's skin at `x`, `a` degrees over from its top towards its back; `out` further out. Flat where it lies."""
    f = full(x)
    s, c = math.sin(math.radians(a)), math.cos(math.radians(a))
    z = math.copysign(abs(s) ** 0.85, s) * (WIDE * f + out)
    y = math.copysign(abs(c) ** 0.85, c) * (HIGH / 2 * f + out)
    return Vector((x, max(y + HIGH / 2 * (0.94 + 0.06 * f), 0.1 - min(out, 0.0)), z))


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


def end(side, col):
    """The round end past the opening, closed."""
    xs = [side * x for x, _ in FULL if x >= OPEN_X]
    bm = bmesh.new()
    rings = [[bm.verts.new(round_at(x, 22.5 * i) * k.U) for i in range(16)] for x in xs]
    for r, s in zip(rings, rings[1:]):
        for i in range(16):
            bm.faces.new((r[i], r[(i + 1) % 16], s[(i + 1) % 16], s[i]))
    bm.faces.new(rings[-1])
    bm.faces.new(rings[0])
    return k.smooth_part(bm, col, (0, 0, 0), (0, 0, 0))


def make(look):
    canvas, dark, belt, metal = LOOKS[look]
    k.reset()
    middle = [x for x, _ in FULL if abs(x) <= OPEN_X]
    # The body: canvas outside, dark and empty-looking inside, and its two ends.
    skin(middle, OPEN_A, 360 - OPEN_A, canvas, -0.45, 0, 10)
    skin(middle, OPEN_A + 2, 358 - OPEN_A, "iron", -0.9, -0.46, 8)
    for side in (-1, 1):
        end(side, dark)
        skin([side * 12.2, side * 13.0], 0, 360, belt, -0.2, 0.3, 16)   # (the seam)
        k.rod([(side * 18.8, 9.2, -3), (side * 20.2, 8.6, -2.4), (side * 20.2, 8.6, 2.4), (side * 18.8, 9.2, 3)], 0.5, belt)
    # Belts round it, and the pocket on its front.
    for x in (-8, 7.5):
        skin([x - 1, x + 1], OPEN_A + 1, 359 - OPEN_A, belt, -0.1, 0.4, 10)
    light_block(-0.2, 5.2, -9.4, 11, 6.4, 2.4, canvas, 0.7, (6, 0, 0), (0.95, 0.9))
    light_block(-0.2, 7.7, -9.6, 11.6, 2.2, 2.9, dark, 0.5, (6, 0, 0))
    for x in (-3.2, 2.8):
        light_block(x, 6.4, -11.2, 1.7, 1.5, 0.5, metal, 0.15)
    # The shoulder strap, fallen in front of it.
    k.rod([(-15.5, 7, -7.6), (-16, 3, -10.4), (-14, 0.7, -13), (-6, 0.6, -15.4), (3, 0.6, -14.4), (11, 0.6, -15.8), (16.5, 0.7, -12.6),
           (16.6, 3, -10), (15.5, 7, -7.6)], 0.62, belt)
    light_block(3, 0.8, -14.4, 4.4, 1.2, 2.2, "black", 0.3, (0, 8, 0))
    # The top: its flap, zip, the belts across it with their buckles, and the two carrying handles lying over it.
    body = len(k.parts)
    skin(middle, -OPEN_A - 1, OPEN_A + 1, canvas, 0.0, 0.45, 8)
    skin(middle, -OPEN_A - 1, OPEN_A + 1, "iron", -0.3, -0.01, 6)
    skin([-12.2, 12.2], -OPEN_A - 4, -OPEN_A + 1, "iron", 0.2, 0.6, 1)
    for x in (-8, 7.5):
        skin([x - 1, x + 1], -OPEN_A - 1, OPEN_A + 1, belt, 0.4, 0.9, 8)
        at = round_at(x, -OPEN_A - 3, 0.9)
        light_block(x, at.y, at.z, 3.0, 2.4, 1.1, metal, 0.25, (32, 0, 0))
    for a in (-24, 20):
        ends = [round_at(x, a, 0.9) for x in (-8, 7.5)]
        lean = -3.4 if a < 0 else 3.0
        up = [Vector((x, round_at(x, a + lean * 3, 1.1).y, round_at(x, a + lean * 3).z)) for x in (-5.6, -2, 1.6, 5.1)]
        k.rod([tuple(p) for p in [ends[0], *up, ends[1]]], 0.55, belt)
    pull = round_at(-11, -OPEN_A - 2, 1.0)
    light_block(pull.x, pull.y - 0.8, pull.z, 0.9, 2.4, 0.5, metal, 0.1)
    lid = k.parts[body:]
    tris = k.shade()
    colour_in()
    join(k.parts[:body], "Bag")
    ob = join(lid, "Lid")
    # Hinged along the back of the opening.
    at = k.CONV @ Matrix.Translation(round_at(0, OPEN_A) * k.U) @ k.CONV.inverted()
    ob.data.transform(at.inverted())
    ob.matrix_world = at
    for a in sys.argv[1:]:
        if a.startswith("blend="):
            bpy.ops.wm.save_as_mainfile(filepath="%s_%s.blend" % (a[6:], look))
    for o in list(bpy.data.objects):
        if o.type != "MESH":
            bpy.data.objects.remove(o)
    bpy.ops.export_scene.gltf(filepath=os.path.join(OUT, look + ".glb"), export_format="GLB", export_vertex_color="MATERIAL", export_yup=True)
    print("##", look, "tris", tris)


for one in LOOKS:
    make(one)
