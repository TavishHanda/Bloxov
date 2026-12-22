"""How people go down when they die (scripts/body_pose.gd, falls): for the jointed characters of make_character.py.

Made and animated in Blender (`pip install bpy`): python3 art_source/scripts/make_falls.py [blend=/tmp/falls.blend]
Writes assets/models/characters/falls.glb: one animation on empties named after the joints, the falls in FALLS one after
the other, STEPS frames each. Each joint has its own keys, a little after the one it hangs from (the head, hands and feet
trail the body and land last). The hips' height isn't keyed: every frame the body rests on whatever is lowest, so nobody
floats or sinks. Only blocks falling over: no wounds (store rules).
FALLS and STEPS must match BodyPose.FALLS and FALL_STEPS.
"""

import math
import os
import random
import sys

import item_kit as k
import bpy
from mathutils import Matrix, Vector

OUT = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "..", "assets", "models", "characters", "falls.glb")
STEPS = 46
# joint: (hangs from, where)
JOINTS = {"Hips": (None, (0, 0.6, 0)), "Spine": ("Hips", (0, 0.02, 0)), "Neck": ("Spine", (0, 0.75, 0)),
          "ArmL": ("Spine", (-0.47, 0.66, 0)), "ElbowL": ("ArmL", (0, -0.3, 0)), "ArmR": ("Spine", (0.47, 0.66, 0)), "ElbowR": ("ArmR", (0, -0.3, 0)),
          "LegL": ("Hips", (-0.19, 0, 0)), "KneeL": ("LegL", (0, -0.29, 0)), "LegR": ("Hips", (0.19, 0, 0)), "KneeR": ("LegR", (0, -0.29, 0))}
# What touches the ground: each joint's block, (low corner, high corner).
BLOCKS = {"Hips": ((-0.33, -0.10, -0.19), (0.33, 0.1, 0.19)), "Spine": ((-0.33, 0.0, -0.21), (0.33, 0.72, 0.21)), "Neck": ((-0.23, 0.03, -0.25), (0.23, 0.5, 0.25)),
          "ArmL": ((-0.1, -0.3, -0.1), (0.1, 0.08, 0.1)), "ArmR": ((-0.1, -0.3, -0.1), (0.1, 0.08, 0.1)),
          "ElbowL": ((-0.09, -0.38, -0.1), (0.09, 0.0, 0.1)), "ElbowR": ((-0.09, -0.38, -0.1), (0.09, 0.0, 0.1)),
          "LegL": ((-0.12, -0.29, -0.13), (0.12, 0.0, 0.13)), "LegR": ((-0.12, -0.29, -0.13), (0.12, 0.0, 0.13)),
          "KneeL": ((-0.12, -0.31, -0.16), (0.12, 0.0, 0.13)), "KneeR": ((-0.12, -0.31, -0.16), (0.12, 0.0, 0.13))}

# Percent of the fall: (x, y, z) degrees, turned y, then x, then z as in Godot. +x swings a limb forward and tips the body
# back; it faces -z. "at" is where the hips are over the ground (x, z).
FALLS = {
    # Shot from the front: knocked back a step, the knees go, sits down and rolls out onto the back.
    "back": {
        "at": {0: (0, 0), 14: (0, 0.05), 40: (0, 0.16), 62: (0, 0.26), 82: (0, 0.36), 100: (0, 0.38)},
        "Hips": {0: (0, 0, 0), 14: (6, 0, 0), 38: (14, 4, 2), 58: (38, 6, 3), 78: (89, 6, 0), 85: (84, 6, 0), 92: (90, 6, 0), 100: (90, 6, 0)},
        "Spine": {0: (0, 0, 0), 9: (15, 0, 4), 28: (2, 0, 2), 50: (-22, 0, 0), 74: (-14, 0, 0), 84: (2, 0, 0), 100: (0, 0, 0)},
        "Neck": {0: (0, 0, 0), 8: (-20, 0, 0), 22: (16, 0, 0), 48: (-26, 0, 0), 70: (-34, 6, 0), 84: (14, 18, 0), 90: (4, 28, 0), 100: (6, 34, 0)},
        "ArmL": {0: (20, 0, 0), 16: (62, 0, -34), 40: (40, 0, -46), 64: (70, 0, -50), 86: (4, 0, -66), 92: (10, 0, -68), 100: (3, 0, -70)},
        "ElbowL": {0: (30, 0, 0), 18: (50, 0, 0), 50: (22, 0, 0), 80: (40, 0, 0), 90: (4, 0, 0), 100: (8, 0, 0)},
        "ArmR": {0: (20, 0, 0), 14: (50, 0, 40), 42: (28, 0, 34), 66: (82, 0, 40), 88: (4, 0, 112), 94: (9, 0, 116), 100: (3, 0, 116)},
        "ElbowR": {0: (30, 0, 0), 20: (62, 0, 0), 52: (30, 0, 0), 82: (46, 0, 0), 92: (8, 0, 0), 100: (14, 0, 0)},
        "LegL": {0: (0, 0, 0), 16: (-4, 0, -3), 38: (38, 0, -6), 58: (62, 0, -9), 80: (52, 0, -12), 100: (34, 0, -16)},
        "KneeL": {0: (0, 0, 0), 16: (-14, 0, 0), 40: (-72, 0, 0), 60: (-92, 0, 0), 82: (-84, 0, 0), 100: (-62, 0, 0)},
        "LegR": {0: (0, 0, 0), 12: (-22, 0, 4), 38: (24, 0, 6), 58: (56, 0, 8), 82: (30, 0, 10), 92: (4, 0, 14), 100: (2, 0, 15)},
        "KneeR": {0: (0, 0, 0), 12: (-16, 0, 0), 38: (-58, 0, 0), 58: (-66, 0, 0), 84: (-30, 0, 0), 94: (-4, 0, 0), 100: (-6, 0, 0)},
    },
    # Shot from behind: thrown forward onto the knees, sags there a moment, tips onto the face.
    "front": {
        "at": {0: (0, 0), 14: (0, -0.06), 34: (0, -0.10), 56: (0, -0.10), 80: (0, -0.30), 100: (0, -0.34)},
        "Hips": {0: (0, 0, 0), 12: (-8, 0, 0), 34: (-2, -5, 2), 52: (-10, -7, 4), 66: (-38, -8, 5), 80: (-88, -8, 2), 86: (-84, -8, 1), 92: (-90, -8, 0), 100: (-90, -8, 0)},
        "Spine": {0: (0, 0, 0), 10: (16, 0, 0), 32: (-26, 0, -3), 50: (-22, 0, -5), 68: (-10, 0, -3), 84: (6, 0, 0), 100: (0, 0, 0)},
        "Neck": {0: (0, 0, 0), 8: (24, 0, 0), 30: (-20, 0, 0), 40: (-34, 0, 4), 56: (-30, 0, 8), 76: (14, 12, 0), 88: (2, 44, 0), 100: (0, 52, 0)},
        "ArmL": {0: (20, 0, 0), 12: (-24, 0, -30), 36: (10, 0, -10), 56: (6, 0, -8), 74: (64, 0, -30), 88: (118, 0, -34), 100: (122, 0, -36)},
        "ElbowL": {0: (30, 0, 0), 14: (28, 0, 0), 40: (12, 0, 0), 60: (16, 0, 0), 76: (62, 0, 0), 90: (44, 0, 0), 100: (46, 0, 0)},
        "ArmR": {0: (20, 0, 0), 12: (-30, 0, 34), 38: (14, 0, 9), 58: (4, 0, 8), 80: (-10, 0, 24), 100: (-14, 0, 28)},
        "ElbowR": {0: (30, 0, 0), 14: (34, 0, 0), 42: (8, 0, 0), 62: (10, 0, 0), 84: (18, 0, 0), 100: (6, 0, 0)},
        "LegL": {0: (0, 0, 0), 14: (24, 0, -3), 34: (4, 0, -7), 54: (10, 0, -8), 80: (4, 0, -10), 100: (-2, 0, -12)},
        "KneeL": {0: (0, 0, 0), 14: (-42, 0, 0), 32: (-92, 0, 0), 56: (-96, 0, 0), 78: (-44, 0, 0), 92: (-14, 0, 0), 100: (-8, 0, 0)},
        "LegR": {0: (0, 0, 0), 14: (6, 0, 3), 34: (0, 0, 8), 54: (8, 0, 9), 82: (6, 0, 13), 100: (0, 0, 16)},
        "KneeR": {0: (0, 0, 0), 14: (-34, 0, 0), 34: (-88, 0, 0), 56: (-95, 0, 0), 82: (-56, 0, 0), 96: (-26, 0, 0), 100: (-24, 0, 0)},
    },
    # Folds up where they stand: turns, drops onto one hip and lies down on that side, knees drawn up.
    "side": {
        "at": {0: (0, 0), 20: (0.02, 0.04), 46: (-0.08, 0.10), 70: (-0.16, 0.06), 100: (-0.20, 0.04)},
        "Hips": {0: (0, 0, 0), 16: (4, 12, -4), 38: (-6, 26, 10), 56: (-10, 34, 34), 76: (-6, 38, 86), 84: (-5, 38, 81), 92: (-6, 38, 88), 100: (-6, 38, 88)},
        "Spine": {0: (0, 0, 0), 12: (-16, 10, -8), 34: (-30, 8, -8), 56: (-26, 4, -16), 76: (-22, 0, 4), 100: (-20, 0, 0)},
        "Neck": {0: (0, 0, 0), 10: (10, -14, 6), 32: (-26, 0, -6), 56: (-20, 0, -18), 78: (-8, 0, 16), 86: (-10, 0, 6), 100: (-12, 0, 8)},
        "ArmL": {0: (20, 0, 0), 18: (44, 0, -12), 44: (56, 0, -26), 66: (96, 0, -30), 86: (112, 0, -6), 100: (114, 0, -4)},
        "ElbowL": {0: (30, 0, 0), 22: (72, 0, 0), 48: (60, 0, 0), 72: (34, 0, 0), 90: (18, 0, 0), 100: (22, 0, 0)},
        "ArmR": {0: (20, 0, 0), 18: (40, 0, 8), 46: (52, 0, 6), 70: (44, 0, 22), 90: (50, 0, -14), 100: (48, 0, -20)},
        "ElbowR": {0: (30, 0, 0), 22: (82, 0, 0), 52: (76, 0, 0), 78: (58, 0, 0), 94: (40, 0, 0), 100: (42, 0, 0)},
        "LegL": {0: (0, 0, 0), 18: (20, 0, -4), 40: (52, 0, -6), 58: (66, 0, -4), 82: (54, 0, 0), 100: (50, 0, 0)},
        "KneeL": {0: (0, 0, 0), 18: (-40, 0, 0), 42: (-104, 0, 0), 60: (-108, 0, 0), 84: (-84, 0, 0), 100: (-80, 0, 0)},
        "LegR": {0: (0, 0, 0), 18: (12, 0, 4), 42: (40, 0, 6), 60: (46, 0, 8), 84: (24, 0, -4), 100: (18, 0, -6)},
        "KneeR": {0: (0, 0, 0), 18: (-30, 0, 0), 44: (-90, 0, 0), 62: (-88, 0, 0), 86: (-52, 0, 0), 100: (-46, 0, 0)},
    },
}


def turned(x, y, z):
    x, y, z = (math.radians(a) for a in (x, y, z))
    return Matrix.Rotation(y, 4, "Y") @ Matrix.Rotation(x, 4, "X") @ Matrix.Rotation(z, 4, "Z")


def lows(pose):
    """How low each block gets with the joints turned so (and the lowest of them on the ground)."""
    place = {}
    for name, (parent, where) in JOINTS.items():
        here = Matrix.Translation(where) @ turned(*pose[name])
        place[name] = place[parent] @ here if parent else here
    low = {name: min((place[name] @ Vector((x, y, z))).y for x in (a[0], b[0]) for y in (a[1], b[1]) for z in (a[2], b[2]))
           for name, (a, b) in BLOCKS.items()}
    ground = min(low.values())
    return {name: y - ground for name, y in low.items()}


def settle(keys):
    """Lets the pose they end up in sag onto the ground: the joints turn as little as it takes for every part to lie on it
    (they were set by eye). The last keys of the fall, once it's down, all move by as much."""
    end = {name: Vector(keys[name][100]) for name in JOINTS}
    dice = random.Random(1)

    def cost(pose):
        up = lows(pose)
        return sum(y * y * (6 if name in ("Spine", "Hips") else 1) for name, y in up.items()) * 100 + sum((pose[n] - end[n]).length_squared for n in end) * 0.00025

    best, at = dict(end), cost(end)
    for step in range(9000):
        name = dice.choice(list(end))
        tried = dict(best)
        tried[name] = best[name] + Vector([dice.gauss(0, 9 * (1 - step / 9500)) for _ in range(3)])
        if name.startswith(("Elbow", "Knee")):   # (elbows only bend forward, knees only back)
            x = tried[name].x
            tried[name] = Vector((max(x, 0) if name[0] == "E" else min(x, 0), 0, 0))
        c = cost(tried)
        if c < at:
            best, at = tried, c
    for name in end:
        moved = best[name] - end[name]
        for t, angles in keys[name].items():
            share = min(max((t - 58) / 28, 0), 1)
            keys[name][t] = tuple(Vector(angles) + moved * share)
    print("##", {n: round(y, 2) for n, y in lows(best).items()})


for one in FALLS.values():
    settle(one)
k.reset()
scene = bpy.context.scene
scene.render.fps = 30
scene.frame_start, scene.frame_end = 0, STEPS * len(FALLS) - 1
obs = {}
for name, (parent, where) in JOINTS.items():
    ob = obs[name] = bpy.data.objects.new(name, None)
    scene.collection.objects.link(ob)
    ob.rotation_mode = "QUATERNION"
    ob.location = k.CONV @ Vector(where)
    if parent:
        ob.parent = obs[parent]
for n, (fall, keys) in enumerate(FALLS.items()):
    for name, ob in obs.items():
        last = None
        for t, angles in keys[name].items():
            ob.rotation_quaternion = (k.CONV @ turned(*angles) @ k.CONV.inverted()).to_quaternion()
            if last is not None and last.dot(ob.rotation_quaternion) < 0:
                ob.rotation_quaternion.negate()
            last = ob.rotation_quaternion.copy()
            ob.keyframe_insert("rotation_quaternion", frame=n * STEPS + t * (STEPS - 1) / 100)
    for t, (x, z) in keys["at"].items():
        obs["Hips"].location = k.CONV @ Vector((x, 0.6, z))
        obs["Hips"].keyframe_insert("location", frame=n * STEPS + t * (STEPS - 1) / 100)
back = k.CONV.inverted()
rest = []
for frame in range(scene.frame_start, scene.frame_end + 1):
    scene.frame_set(frame)
    low = min((back @ obs[name].matrix_world @ k.CONV @ Vector((x, y, z))).y
              for name, (a, b) in BLOCKS.items() for x in (a[0], b[0]) for y in (a[1], b[1]) for z in (a[2], b[2]))
    here = back @ obs["Hips"].location
    rest.append((frame, here.y - low))
curve = None
for frame, y in rest:   # (Blender's up is z: the hips' height)
    scene.frame_set(frame)
    at = obs["Hips"].location.copy()
    at.z = y
    obs["Hips"].location = at
    obs["Hips"].keyframe_insert("location", index=2, frame=frame)
for ob in obs.values():
    ob.animation_data.action.name = "falls"
for a in sys.argv[1:]:
    if a.startswith("blend="):
        bpy.ops.wm.save_as_mainfile(filepath=a[6:])
bpy.ops.export_scene.gltf(filepath=OUT, export_format="GLB", export_yup=True, export_animations=True, export_animation_mode="ACTIVE_ACTIONS",
                          export_merge_animation="ACTION", export_force_sampling=True, export_optimize_animation_size=False)
print("ok", os.path.getsize(OUT))
