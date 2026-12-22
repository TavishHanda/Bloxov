"""First-person medkit and trauma kit (scripts/hand_item.gd, "kit"): the opening kits and what both hands do with them.

Made and animated in Blender (`pip install bpy`): python3 art_source/scripts/make_fp_medkit.py [blend=/tmp/medkit.blend]
Writes assets/models/hands/fp_medkit.glb: the meshes med_base, med_lid, trauma_base and trauma_lid, and the animation
"use" on the empties Kit, Lid, HandL, HandR, Gauze and Injector, all in the camera's space (x right, y up, looking
along -z). HandItem plays it over as long as the heal takes, so the length here (100 frames) is only its rhythm.
"""

import math
import os
import sys

import item_kit as k
import bpy
import bmesh
from mathutils import Euler, Matrix, Vector

OUT = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "..", "assets", "models", "hands", "fp_medkit.glb")
k.C.update(speckle="ffffff", kit_red="ad4a40", kit_red_dk="7a302a", kit_olive="7c8450", kit_olive_dk="535a35", lining="3d4147",
           pouch="565c64", cross="f0ede2", gauze="e6e1d2")
KITS = {"med": ((0.19, 0.055, 0.125), "kit_red", "kit_red_dk"), "trauma": ((0.22, 0.07, 0.145), "kit_olive", "kit_olive_dk")}
END = 100


# --- The kits -------------------------------------------------------------------------------------------------------

def box(x, y, z, w, h, d, col, cut=0.003, rot=(0, 0, 0)):
    k.block(x / k.U, y / k.U, z / k.U, w / k.U, h / k.U, d / k.U, col, cut / k.U, rot, cut=99)


def base(size, col, dark):
    """Stands on the palm (origin: the middle of its bottom), open at the top."""
    w, h, d = size
    t = 0.008
    box(0, t / 2, 0, w, t, d, dark)
    for s in (-1, 1):
        box(s * (w - t) / 2, h / 2, 0, t, h, d, col)
        box(0, h / 2, s * (d - t) / 2, w, h, t, col)
    box(0, t + 0.002, 0, w - 2 * t, 0.004, d - 2 * t, "lining", 0)
    box(0, h * 0.72, d / 2 + 0.001, w * 0.96, 0.006, 0.004, "steel", 0.001)      # the zip
    box(-w * 0.34, h * 0.42, -0.005, w * 0.2, h * 0.62, d * 0.7, "pouch")        # a pouch of dressings
    for i in range(3):
        box(-w * 0.34, h * 0.76, -d * 0.24 + i * d * 0.2, w * 0.17, h * 0.12, d * 0.13, "gauze", 0.002)
    k.disc(w * 0.36 / k.U, h * 0.42 / k.U, -d * 0.22 / k.U, 0.017 / k.U, h * 0.66 / k.U, "orange", n=10)   # a pill bottle
    k.disc(w * 0.36 / k.U, h * 0.80 / k.U, -d * 0.22 / k.U, 0.018 / k.U, h * 0.16 / k.U, "white", n=10)
    box(w * 0.36, h * 0.4, d * 0.2, w * 0.15, h * 0.5, d * 0.32, "blue")         # a cold pack


def lid(size, col, dark):
    """Its origin is the hinge (the far edge, -z); shut, it reaches toward you (+z)."""
    w, _h, d = size
    box(0, 0.006, d / 2, w * 1.01, 0.012, d * 1.01, col)
    box(0, -0.001, d / 2, w * 0.9, 0.004, d * 0.86, "lining", 0)
    box(0, -0.004, d * 0.36, w * 0.82, 0.004, 0.010, dark, 0)                    # loops inside, with scissors and tape
    box(-w * 0.2, -0.006, d * 0.42, 0.012, 0.006, d * 0.5, "steel", 0.001)
    box(-w * 0.12, -0.006, d * 0.42, 0.012, 0.006, d * 0.5, "steel", 0.001)
    k.disc(w * 0.22 / k.U, -0.007 / k.U, d * 0.45 / k.U, 0.022 / k.U, 0.010 / k.U, "gauze", n=12)
    c = d * 0.44
    box(0, 0.0135, d / 2, c, 0.003, c * 0.3, "cross", 0)
    box(0, 0.0135, d / 2, c * 0.3, 0.003, c, "cross", 0)
    box(0, 0.004, d + 0.006, 0.03, 0.008, 0.014, "steel", 0.002)                 # the pull tab


def mesh(name, build, *args):
    k.parts.clear()
    build(*args)
    k.shade()
    for o in k.parts:
        col = k.rgb(k.C[o.data.materials[0].name])
        for c in o.data.color_attributes["Col"].data:
            shade = c.color_srgb[0]
            c.color_srgb = (*(q * shade for q in col), 1)
        o.data.materials[0] = k.mat("speckle")
    bpy.ops.object.select_all(action="DESELECT")
    for o in k.parts:
        o.select_set(True)
    bpy.context.view_layer.objects.active = k.parts[0]
    bpy.ops.object.join()
    k.parts[0].name = name


# --- The animation --------------------------------------------------------------------------------------------------

def at(x, y, z, rx=0.0, ry=0.0, rz=0.0):
    """A place in the camera's space: metres, and degrees (Godot's order: y, then x, then z)."""
    turn = Matrix.Rotation(math.radians(ry), 4, "Y") @ Matrix.Rotation(math.radians(rx), 4, "X") @ Matrix.Rotation(math.radians(rz), 4, "Z")
    return Matrix.Translation((x, y, z)) @ turn


class Mover:
    """An empty with its poses keyed by hand; Blender's curves do the in-betweens."""

    def __init__(self, name):
        self.ob = bpy.data.objects.new(name, None)
        bpy.context.scene.collection.objects.link(self.ob)
        self.ob.rotation_mode = "QUATERNION"
        self.last = None

    def key(self, frame, place, ease="BEZIER"):
        self.ob.matrix_basis = k.CONV @ place @ k.CONV.inverted()
        if self.last is not None and self.last.dot(self.ob.rotation_quaternion) < 0:
            self.ob.rotation_quaternion.negate()
        self.last = self.ob.rotation_quaternion.copy()
        for path in ("location", "rotation_quaternion"):
            self.ob.keyframe_insert(path, frame=frame)

    def place(self, frame):
        bpy.context.scene.frame_set(int(frame), subframe=frame % 1)
        return k.CONV.inverted() @ self.ob.matrix_world @ k.CONV


def animate():
    size = KITS["med"][0]
    h, d = size[1], size[2]
    kit, lid_, left, right, gauze, jab = (Mover(n) for n in ("Kit", "Lid", "HandL", "HandR", "Gauze", "Injector"))
    away = at(-0.10, -0.52, -0.30, 10, 14)
    held = at(-0.055, -0.165, -0.40, 38, 10, 2)
    dip = lambda y, rx: held @ at(0, y, 0, rx)
    # The left palm brings the kit up, takes each push of the other hand, and drops away at the end.
    for f, p in ((0, away), (10, held @ at(0, 0.012, 0, -4)), (14, held), (17, dip(-0.004, 2)), (23, dip(0.004, -5)), (28, held),
                 (31, dip(-0.010, 3)), (35, dip(0.004, -1)), (52, held), (56, dip(-0.010, 3)), (60, dip(0.004, -1)), (80, held),
                 (86, dip(0.003, -3)), (89, dip(-0.012, 4)), (92, held), (100, away)):
        kit.key(f, p)
    hinge = at(0, h, -d / 2)
    # The lid, thrown open past upright: it bounces once. Shut again at the end.
    swing = {0: 0, 15: 0, 22: -108, 25: -124, 28: -116, 31: -118, 81: -118, 88: 0}
    lid_turn = bpy.data.objects.new("LidTurn", None)
    bpy.context.scene.collection.objects.link(lid_turn)
    for f, a in swing.items():
        lid_turn.location.x = a
        lid_turn.keyframe_insert("location", index=0, frame=f)

    def swung(f):
        bpy.context.scene.frame_set(int(f), subframe=f % 1)
        return lid_turn.matrix_world.translation.x

    in_kit = {"gauze": at(0.005, h * 0.62, 0.012, 90, 0, 90), "jab": at(0.032, h * 0.66, -0.028, 0, 0, 90)}
    # The right hand. `on_lid`: pinching the tab, wherever the lid is; `over`: over something in the kit.
    grip = at(0, 0.02, 0.012, -62, -8, 8)

    def on_lid(f):
        return kit.place(f) @ hinge @ Matrix.Rotation(math.radians(swung(f)), 4, "X") @ at(0.045, 0, d) @ grip

    def over(what, up):
        spot = held @ in_kit[what]
        return Matrix.Translation(spot.translation + Vector((0.015, 0.02 + up, 0.02))) @ at(0, 0, 0, -30, 25, -18)

    low = at(0.22, -0.55, -0.24, 20, 5, -10)
    arm = at(-0.105, -0.205, -0.300, -10, 35, 78)      # pressed on the left forearm, under the kit
    keys = [(0, low), (9, at(0.10, -0.20, -0.30, -20, 5, 0)), (14, on_lid(14)), (17, on_lid(17)), (18.5, on_lid(18.5)),
            (23, at(0.13, -0.13, -0.34, -10, 10, -10)), (28, over("gauze", 0.05)), (31, over("gauze", 0.0)), (35, over("gauze", 0.08)),
            (40, at(0.06, -0.10, -0.30, 0, 20, 30)), (43, arm @ at(0, 0.0, 0.02)), (45, arm), (47, arm @ at(0.012, 0, 0)), (49, arm @ at(-0.012, 0, 0)),
            (51, arm @ at(0.004, 0, 0.01)), (54, over("jab", 0.05)), (56, over("jab", 0.0)), (60, over("jab", 0.09)),
            (65, at(0.11, -0.075, -0.33, 22, -12, -16)), (68, at(0.115, -0.065, -0.325, 26, -14, -20)),      # held up: ready
            (72, at(0.15, -0.265, -0.33, 176, 10, -8)), (73.5, at(0.15, -0.285, -0.335, 178, 10, -8)),       # into the leg
            (79, at(0.15, -0.28, -0.333, 178, 10, -8)), (81.5, at(0.17, -0.40, -0.28, 150, 10, -12)),
            (84, at(0.09, -0.10, -0.36, -40, 0, 0)), (88, on_lid(88)), (91, on_lid(91) @ at(0, -0.006, 0)), (100, low)]
    for f, p in keys:
        right.key(f, p)
    # The things: lying in the kit until the fingers close, in the fist until used, then gone below the view.
    gone = at(0.2, -1.0, -0.2)
    for f in range(0, END + 1):
        kp = kit.place(f)
        rp = right.place(f)
        left.key(f, kp)
        lid_.key(f, kp @ hinge @ Matrix.Rotation(math.radians(swung(f)), 4, "X"))
        for mover, name, taken, used in ((gauze, "gauze", 31, 51), (jab, "jab", 56, 82)):
            if f <= taken:
                p = kp @ in_kit[name]
            elif f <= used:
                p = (kp @ in_kit[name]).lerp(rp @ (at(0, 0.022, 0) if name == "jab" else at(0, 0, 0)), min(1.0, (f - taken) / 4.0))
            elif name == "gauze" and f <= 90:
                p = kit.place(f) @ held.inverted() @ stuck   # (the dressing stays on the arm)
            else:
                p = gone
            if name == "gauze" and f == used:
                stuck = p
            mover.key(f, p)
    bpy.data.objects.remove(lid_turn)
    for m in (kit, lid_, left, right, gauze, jab):
        m.ob.animation_data.action.name = "use"


k.reset()
for name, (size, col, dark) in KITS.items():
    mesh(name + "_base", base, size, col, dark)
    mesh(name + "_lid", lid, size, col, dark)
scene = bpy.context.scene
scene.frame_start, scene.frame_end, scene.render.fps = 0, END, 30
animate()
for a in sys.argv[1:]:
    if a.startswith("blend="):
        bpy.ops.wm.save_as_mainfile(filepath=a[6:])
bpy.ops.export_scene.gltf(filepath=OUT, export_format="GLB", export_vertex_color="MATERIAL", export_yup=True, export_animations=True,
                          export_animation_mode="ACTIVE_ACTIONS", export_merge_animation="ACTION", export_force_sampling=True, export_optimize_animation_size=False)
print("ok", os.path.getsize(OUT))
