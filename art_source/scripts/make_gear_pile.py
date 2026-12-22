"""Gear piles: what a dead PMC, raider, guard or boss leaves on the ground (scripts/loot_container.gd, GEAR_PILES): their
packed rucksack on its back, with their vest, helmet, gun, boots and magazines lying low round it. Searching it throws
the rucksack's lid open. (Owner, 2026-12-22, after a zipped body bag: the gear pile and the rucksack together, "more on
the ground".) Never a body: store rules.

Made in Blender (`pip install bpy`): python3 art_source/scripts/make_gear_pile.py [blend=/tmp/pile]
Writes assets/models/loot/<look>.glb. It lies along x, on the floor at the origin. The gear is the inventory's own
(make_items.py), built with fewer sides, and the guns are the ones in the raid. "Lid" is what LootContainer.set_open swings.
"""

import math
import os
import sys

import item_kit as k
import make_items as items
from light_kit import colour_in, join, light_block, lighten, use
import bpy
from mathutils import Matrix, Vector

HERE = os.path.dirname(os.path.abspath(__file__))
OUT = os.path.join(HERE, "..", "..", "assets", "models", "loot")
GUNS = os.path.join(HERE, "..", "..", "assets", "models", "guns")


lighten()
use(items)

# look: (rucksack: main, dark, trim, roll, wings), vest, helmet, gun, tag, a gold bar with it
LOOKS = {
    "gear_pile": (("wood", "olive_dk", "olive_lt", "tan", "olive_dk"), "armor_heavy", "helmet_good", "hound", "dog_tag", False),
    "gear_pile_olive": (("coyote", "coyote_dk", "coyote_lt", "olive", "coyote_dk"), "armor_light", "helmet_basic", "wasp", "dog_tag", False),
    "gear_pile_boss": (("raijin", "purple_dk", "purple_lt", "purple", "purple"), "armor_assault", "helmet_assault", "reaper", "bon_tag", True),
}


# --- Putting it together ---------------------------------------------------------------------------------------------

def place(at, turn=(0, 0, 0), size=1.0):
    """Where a thing goes: metres, degrees (Godot's order: y, then x, then z) and its size."""
    x, y, z = (math.radians(a) for a in turn)
    return (Matrix.Translation(at) @ Matrix.Rotation(y, 4, "Y") @ Matrix.Rotation(x, 4, "X") @ Matrix.Rotation(z, 4, "Z")
            @ Matrix.Scale(size, 4))


def put(build, where):
    """Builds something of make_items.py's and lays it at `where`; its parts."""
    before = len(k.parts)
    build()
    move = k.CONV @ where @ k.CONV.inverted()
    for o in k.parts[before:]:
        o.data.transform(move)
    return k.parts[before:]


def boot():
    """A boot, standing on its sole, toe to the front (+z)."""
    light_block(0, 0.6, 0.8, 3.8, 1.2, 9.2, "black", 0.4)
    light_block(0, 2.4, 1.8, 3.4, 2.8, 6.6, "brown_dk", 0.8, t=(0.9, 0.8))
    light_block(0, 5.6, -1.4, 3.3, 5.8, 3.9, "brown_dk", 0.6)
    light_block(0, 8.8, -1.4, 3.7, 1.1, 4.3, "canvas_dk", 0.3)
    for i in range(3):
        light_block(0, 4.0 + i * 1.5, 0.75 + (0.7 if i == 0 else 0), 2.5, 0.4, 0.5, "tan", 0)


def magazine():
    light_block(0, 0, 0, 1.0, 4.2, 2.2, "iron", 0.2, (12, 0, 0))
    light_block(0, -2.2, -0.45, 1.3, 0.6, 2.6, "black", 0, (12, 0, 0))
    light_block(0, 2.3, 0.5, 0.6, 0.5, 1.6, "brass", 0, (12, 0, 0))


def packed():
    """In the rucksack's mouth, seen once its lid is open."""
    light_block(0, 7.9, 0, 12.4, 0.5, 6.0, "inside", 0)
    light_block(-4.2, 8.4, 0.2, 2.6, 2.2, 4.2, "olive_dk", 0.4)
    light_block(-0.9, 8.5, 0.6, 2.4, 2.4, 3.0, "white", 0.4)
    light_block(-0.9, 9.0, 0.6, 2.5, 0.5, 3.1, "red", 0)
    light_block(2.1, 8.3, -0.4, 1.4, 2.0, 3.4, "iron", 0.2)
    light_block(4.5, 8.4, 0.3, 2.0, 2.2, 4.0, "coyote_dk", 0.4)


def gun(name, where):
    """The raid's own model, each of its colours the middle of its texture."""
    old = set(bpy.data.objects)
    bpy.ops.import_scene.gltf(filepath=os.path.join(GUNS, name + ".glb"))
    move = k.CONV @ where @ k.CONV.inverted()
    for o in [o for o in bpy.data.objects if o not in old]:
        if o.type != "MESH":
            continue
        colours = []
        for m in o.data.materials:
            image = next((n.image for n in m.node_tree.nodes if n.type == "TEX_IMAGE" and n.image), None)
            px = list(image.pixels) if image else [0.2, 0.2, 0.2, 1]
            colours.append([min(1.0, sum(px[c::4]) / (len(px) / 4) * 1.4 + 0.03) for c in range(3)])   # (lightened: they're near black)
        o.data.transform(move @ o.matrix_world)
        o.parent = None
        o.matrix_world = Matrix.Identity(4)
        o["colours"] = [c for one in colours for c in one]
        k.parts.append(o)


def make(look):
    ruck, vest, helmet, weapon, tag, gold = LOOKS[look]
    k.reset()
    # The rucksack on its back, its top to -x. Its lid: the hood, the flap in front and their straps.
    lying = place((-0.22, 0.135, 0.10), (-90, 90, 0), 0.95) @ place((0, 0, 0), (0, 0, -7))
    pack = put(lambda: items.pack(*ruck), lying)
    lid = pack[1:7] + pack[8:11]
    put(packed, lying)
    put(getattr(items, vest), place((0.42, 0.115, 0.12), (-68, -82, 0), 0.86))
    put(getattr(items, helmet), place((0.12, 0.115, -0.36), (-14, 205, 16), 0.46))
    put(getattr(items, tag), place((-0.12, 0.345, 0.02), (-90, 30, 0), 0.2))
    put(boot, place((0.70, 0.0, -0.27), (0, 160, 0), 0.92))
    put(boot, place((0.50, 0.055, -0.50), (0, 55, 90), 0.92))
    put(magazine, place((0.27, 0.016, -0.58), (0, 40, 90), 1.0))
    put(magazine, place((-0.62, 0.016, -0.24), (0, -65, 90), 1.0))
    if gold:
        put(items.gold_bar, place((0.33, 0.045, -0.35), (0, 25, 0), 0.24))
    gun(weapon, place((-0.24, 0.045, -0.42), (0, 98, 88)))
    tris = k.shade()
    colour_in()
    lid_parts = set(lid)
    join([o for o in k.parts if o not in lid_parts], "Pile")
    ob = join(lid, "Lid")
    # Hinged at the back of the rucksack's top, which is on the ground: it swings up, over and down onto the ground.
    hinge = lying @ Matrix.Translation((0, 6.0 * k.U, -4.0 * k.U))
    frame = Matrix.Translation(hinge.translation) @ Matrix.Rotation(math.radians(-90 - 7), 4, "Y")
    at = k.CONV @ frame @ k.CONV.inverted()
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
