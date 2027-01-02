"""The items as they lie on the ground in a raid (scripts/ground_item.gd; owner, 2026-12-22: a dropped item should be the
actual item, not a bag). The inventory's own shapes (make_items.py, make_item_guns.py) with fewer sides, at a size you can
spot in the grass, resting the way the thing would. Guns aren't here: a dropped gun is the raid's own gun model.

Made in Blender (`pip install bpy`): python3 art_source/scripts/make_ground_items.py [names...]
Writes assets/models/loot/ground/<item id>.glb (y up, on the floor at the origin) and the textures they all share,
assets/textures/ground_items/<name>.png. A new item needs its name in REST here (the smoke test checks).
"""

import math
import os
import sys

import item_kit as k
import make_items as items
import make_item_guns as parts_of_guns
from light_kit import colour_in, join, lighter, use
import bpy
from mathutils import Matrix

HERE = os.path.dirname(os.path.abspath(__file__))
OUT = os.path.join(HERE, "..", "..", "assets", "models", "loot", "ground")
TEXTURES = os.path.join(HERE, "..", "..", "assets", "textures", "ground_items")

def for_the_ground(colour):
    """Dark colours lighter, so a black thing still shows its shape on the road; bright ones as they are in the pictures."""
    bright = sum(int(colour[i:i + 2], 16) for i in (0, 2, 4)) / 3
    return lighter(colour, 1.6 - 0.55 * min(1.0, max(0.0, (bright - 40) / 110)), 0.05)


k.C.update({name: for_the_ground(c) for name, c in k.C.items() if name != "inside"}, speckle="ffffff")
k.CAMO.update({name: [lighter(c, 1.15, 0.05) for c in shades] for name, shades in k.CAMO.items()})
use(items)
use(parts_of_guns)
_profile = parts_of_guns.P
parts_of_guns.P = lambda pts, w, col, z=0, c=0.6, seg=1, grid=3.0: _profile(pts, w, col, z, c if w > 1 else 0, 1, 99)

UP, BACK, SIDE = (0, 0, 0), (-90, 0, 0), (0, 0, 90)
# item id: (its longest side in metres, how it rests: standing, on its back, on its side). Small things are drawn bigger
# than life, or nobody would find them.
REST = {
    "rifle_ammo": (0.24, UP), "pistol_ammo": (0.2, UP), "smg_ammo": (0.22, UP), "sniper_ammo": (0.24, UP), "shells": (0.22, UP),
    "painkillers": (0.18, UP), "beans": (0.18, UP), "water": (0.3, SIDE), "energy_drink": (0.22, UP), "grenade": (0.2, SIDE),
    "bandage": (0.2, UP), "medkit": (0.38, BACK), "trauma_kit": (0.42, BACK), "med_supplies": (0.28, UP), "ration": (0.28, BACK),
    "helmet_basic": (0.36, UP), "helmet_good": (0.38, UP), "helmet_assault": (0.38, UP),
    "armor_light": (0.62, BACK), "armor_heavy": (0.66, BACK), "armor_assault": (0.66, BACK),
    "backpack_small": (0.52, BACK), "backpack_large": (0.72, BACK), "backpack_raid": (0.74, BACK),
    "bunker_key": (0.2, BACK), "impound_key": (0.2, BACK), "count_room_key": (0.2, BACK), "armory_key": (0.2, BACK),
    "bank_vault_key": (0.2, BACK),
    "duct_tape": (0.19, BACK), "battery": (0.32, UP), "fuel_can": (0.42, UP), "holy_grail": (0.32, UP),
    "dog_tag": (0.22, BACK), "bloxov_tag": (0.22, BACK), "bon_tag": (0.22, BACK), "player_tag": (0.22, BACK),
    "gold_bar": (0.24, UP), "golden_toilet": (0.7, UP), "ext_mag": (0.28, BACK), "fast_mag": (0.24, BACK), "drum_mag": (0.26, BACK),
    "nine_file_1": (0.34, BACK), "nine_file_2": (0.34, BACK), "nine_file_3": (0.34, BACK),
    "intel_novarra": (0.34, BACK), "intel_exion": (0.34, BACK), "phone": (0.19, BACK), "laptop": (0.4, UP),
    "cpu": (0.17, BACK), "mil_chip": (0.2, BACK), "hard_drive": (0.21, BACK), "gpu": (0.36, BACK), "scrap": (0.34, UP),
    "bolts": (0.26, BACK), "wires": (0.26, BACK), "gunpowder": (0.22, UP), "gold_watch": (0.2, BACK), "cash": (0.24, UP),
    "novarra_badge": (0.18, BACK), "exion_medal": (0.2, BACK), "diamond_ring": (0.17, UP), "vase": (0.36, UP),
    "crystal": (0.26, UP), "storm_cell": (0.36, SIDE), "formula": (0.36, SIDE),
    "red_dot": (0.16, UP), "holo_sight": (0.17, UP), "scope_4x": (0.28, UP), "scope_8x": (0.34, UP), "suppressor": (0.26, UP),
    "heavy_suppressor": (0.3, UP), "choke": (0.17, UP), "full_choke": (0.19, UP), "muzzle_brake": (0.17, UP),
    "foregrip": (0.19, BACK), "tactical_grip": (0.19, BACK), "taped_grip": (0.19, BACK),
}


def bounds(obs):
    points = [v.co for o in obs for v in o.data.vertices]
    return [min(p[a] for p in points) for a in range(3)], [max(p[a] for p in points) for a in range(3)]


def make(item):
    size, turn = REST[item]
    k.reset()
    getattr(items if hasattr(items, item) else parts_of_guns, item)()
    x, y, z = (math.radians(a) for a in turn)
    move = k.CONV @ Matrix.Rotation(x, 4, "X") @ Matrix.Rotation(z, 4, "Z") @ k.CONV.inverted()
    for o in k.parts:
        o.data.transform(move)
    lo, hi = bounds(k.parts)
    grow = size / max(b - a for a, b in zip(lo, hi))
    to_floor = Matrix.Scale(grow, 4) @ Matrix.Translation((-(lo[0] + hi[0]) / 2, -(lo[1] + hi[1]) / 2, -lo[2]))
    tris = k.shade()   # (at the pictures' size: the same soft corners)
    for o in k.parts:
        o.data.transform(to_floor)
    colour_in()
    for m in bpy.data.materials:   # (only their names go in the file: scripts/ground_item.gd has one material for all)
        path = os.path.join(TEXTURES, m.name + ".png")
        node = next((n for n in m.node_tree.nodes if n.type == "TEX_IMAGE"), None)
        if m.users and node and m.name in ("speckle", *k.CAMO) and not os.path.exists(path):
            node.image.filepath_raw = path
            node.image.file_format = "PNG"
            node.image.save()
        m.node_tree.nodes.clear()
    join(list(k.parts), item)
    bpy.ops.export_scene.gltf(filepath=os.path.join(OUT, item + ".glb"), export_format="GLB", export_vertex_color="ACTIVE",
                              export_yup=True, export_animations=False)
    print("##", item, "tris", tris, os.path.getsize(os.path.join(OUT, item + ".glb")) // 1024, "KB")


os.makedirs(OUT, exist_ok=True)
os.makedirs(TEXTURES, exist_ok=True)
for one in sys.argv[1:] or REST:
    make(one)
