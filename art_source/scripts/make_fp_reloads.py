"""First-person reloads of the magazine guns and the shotguns (scripts/gun_view_models.gd, reload_pose): how the gun is
held, and what the left hand, the magazine and the bolt do, for each gun where its own magazine and handle are.

Made and animated in Blender (`pip install bpy`): python3 art_source/scripts/make_fp_reloads.py [blend=/tmp/reloads.blend]
Writes assets/models/hands/fp_reloads.glb: one long animation on the empties Gun (in the camera's space: x right, y up,
looking along -z), HandL, Mag, Bolt and Extra (all in the gun's), with every clip in CLIPS after the other, STEPS frames
each; and the meshes PistolMag and Shell. Times in here are percent of the reload: how long that takes is the gun's own
number (item_db.gd). CLIPS and STEPS must match GunViewModels.RELOAD_CLIPS and RELOAD_STEPS.
"""

import math
import os
import sys

import item_kit as k
import bpy
from mathutils import Matrix, Vector

HERE = os.path.dirname(os.path.abspath(__file__))
MODELS = os.path.join(HERE, "..", "..", "assets", "models")
OUT = os.path.join(MODELS, "hands", "fp_reloads.glb")
# view model: (gun model, how it reloads)
GUNS = {"rifle": ("hound", "rock"), "reaper": ("reaper", "rock"), "talon": ("talon", "rock"), "mutt": ("mutt", "rock"),
        "smg": ("wasp", "slap"), "hornet": ("hornet", "slap"), "pistol": ("stinger", "drop"), "viper": ("viper", "drop"),
        "shotgun": ("mauler", "shells"), "brawler": ("brawler", "shells")}
CLIPS = [key + end for key, (_m, how) in GUNS.items() for end in (("",) if how == "shells" else ("", "_empty"))]
STEPS = 61
LEAN = 16.0   # how far the pistols' grips (and so their magazines) lean back


def at(x, y, z, rx=0.0, ry=0.0, rz=0.0):
    """A place: metres, and degrees (Godot's order: y, then x, then z)."""
    turn = Matrix.Rotation(math.radians(ry), 4, "Y") @ Matrix.Rotation(math.radians(rx), 4, "X") @ Matrix.Rotation(math.radians(rz), 4, "Z")
    return Matrix.Translation((x, y, z)) @ turn


def move(v):
    return Matrix.Translation(v)


def marks(model):
    """Where the gun's parts are, and the bottom of its magazine: {name: place}, (y, middle z) of the magazine's end."""
    old = set(bpy.data.objects)
    bpy.ops.import_scene.gltf(filepath=os.path.join(MODELS, "guns", model + ".glb"))
    bpy.context.view_layer.update()
    new = [o for o in bpy.data.objects if o not in old]
    back = k.CONV.inverted()
    found = {o.name.split(".")[0]: (back @ o.matrix_world).translation.copy() for o in new}
    low = Vector((0, -0.1, 0))
    for o in new:
        if o.name.split(".")[0] == "Mag":
            pts = [back @ o.matrix_world @ v.co - found["Mag"] for v in o.data.vertices]
            y = min(p.y for p in pts)
            zs = [p.z for p in pts if p.y < y + 0.07]
            low = Vector((0, y, (min(zs) + max(zs)) / 2))
    for o in new:
        bpy.data.objects.remove(o)
    return found, low


class Track:
    """An empty; its keys are (percent, place), and Blender's curves do the in-betweens."""

    def __init__(self, name):
        self.ob = bpy.data.objects.new(name, None)
        bpy.context.scene.collection.objects.link(self.ob)
        self.ob.rotation_mode = "QUATERNION"

    def play(self, start, keys):
        last = None
        for t, place in keys:
            self.ob.matrix_basis = k.CONV @ place @ k.CONV.inverted()
            if last is not None and last.dot(self.ob.rotation_quaternion) < 0:
                self.ob.rotation_quaternion.negate()
            last = self.ob.rotation_quaternion.copy()
            for path in ("location", "rotation_quaternion"):
                self.ob.keyframe_insert(path, frame=start + t * (STEPS - 1) / 100)


def eased(keys, t):
    """`keys` at percent `t`, eased between them (for places others are worked out from)."""
    if t <= keys[0][0]:
        return keys[0][1]
    for (a, p), (b, q) in zip(keys, keys[1:]):
        if t <= b:
            x = (t - a) / max(b - a, 0.001)
            return p.lerp(q, x * x * (3 - 2 * x))
    return keys[-1][1]


def held(point, x, y, z, rx, ry, rz):
    """The gun turned so, with its own `point` at x, y, z in front of the camera."""
    turn = at(0, 0, 0, rx, ry, rz)
    return move(Vector((x, y, z)) - turn @ point) @ turn


def bumps(keys, hits):
    """The gun jumps a little at each time in `hits`: (percent, up in metres, degrees)."""
    out = []
    for t in range(0, 101, 1):
        p = eased(keys, t)
        for when, up, turn in hits:
            d = t - when
            if -1 <= d <= 9:
                a = math.exp(-max(d, 0) / 2.6) * (1 if d >= 0 else 0.4)
                p = move((0, up * a, up * 0.5 * a)) @ p @ at(0, 0, 0, turn * a)
        out.append((t, p))
    return out


# --- The reloads: each gives the tracks' keys ------------------------------------------------------------------------

POUCH = at(-0.24, -0.62, -0.22, 10, 0, 20)        # out of sight, at the belt
SHOW = at(-0.105, -0.185, -0.42, 12, 18, -20)     # the new magazine, brought up where you see it


def mag_swap(m, low, how, empty):
    mag, bolt, fore = m["Mag"], m["Bolt"], m["Fore"]
    grab = move(low + Vector((0, 0.035, 0.0)))                      # the fist round the magazine's lower half
    seat = move(mag)
    hold = held(mag, 0.045, -0.125, -0.46, 13, 33, -30)
    across = held(bolt, 0.085, -0.150, -0.52, 9, 14, 22)            # the other way over, its handle in view
    gun = [(0, hold), (100, hold)]
    if how == "rock":                                               # hooked in at the front, swung back till it clicks
        pivot = Vector((0, 0.0, -0.045))
        tip = lambda a, d=0.0: seat @ move((0, -d, 0)) @ move(pivot) @ at(0, 0, 0, a) @ move(-pivot)
    else:
        tip = lambda a, d=0.0: seat @ move((0, -d, 0))
    s = 20 if how == "slap" and empty else 0                        # (the slap guns lock their handle back first)
    q = (62 - s) / 62.0
    f = lambda t: s + t * q
    inv = hold.inverted()
    show = inv @ SHOW @ grab.inverted()
    pouch = inv @ POUCH @ grab.inverted()
    out = inv @ at(-0.09, -0.27, -0.42, 18, 24, -34) @ grab.inverted()
    mags = [(0, seat), (f(13), seat), (f(19), tip(26, 0.006)), (f(25), out), (f(33), pouch), (f(36), pouch), (f(45), show), (f(48), show),
            (f(55), tip(22, 0.035)), (f(58), tip(18, 0.004)), (62, seat), (100, seat)]
    rest = move(fore + Vector((-0.012, -0.012, 0.0))) @ at(0, 0, 0, 75, 0, 0)
    hand = [(0, rest)]
    back = Vector((0, 0, 0.09 if how == "rock" else 0.07))
    pull = [(0, move(bolt)), (100, move(bolt))]
    side = 1 if bolt.x > 0.005 else -1
    # A fist hooked on the handle: from over the top when it's on the right side, straight on when it's on the left.
    grip = move(bolt) @ (at(-0.012, 0.018, 0.012, 0, 0, -62) if side > 0 else at(-0.028, 0.0, 0.004, 0, 0, -80))
    hits = [(62, 0.010, 3.0)]
    clear = move((-0.03, 0.07, 0.03))
    if s:
        hand += [(8, clear @ grip), (11, grip), (16, move(back) @ grip), (19, move(back + Vector((0, 0.012, 0))) @ grip)]
        pull = [(0, move(bolt)), (11, move(bolt)), (16, move(bolt + back)), (19, move(bolt + back + Vector((0, 0.009, 0)))),
                (81, move(bolt + back + Vector((0, 0.009, 0)))), (82.5, move(bolt + back)), (84, move(bolt)), (100, move(bolt))]
        gun = [(0, across), (18, across), (28, hold), (100, hold)]
        hits.insert(0, (16, 0.004, 2.0))
    held_from, held_to = f(12), 64
    for t in range(math.ceil(held_from), held_to + 1):
        hand.append((t, eased(mags, t) @ grab))
    if how == "slap" and empty:
        gun = gun[:-1] + [(66, hold), (76, across), (100, across)]
        top = move(back + Vector((0, 0.07, 0))) @ grip
        hand += [(70, seat @ grab @ move((-0.05, -0.03, 0.03))), (77, top), (79, move((0, 0.012, 0)) @ top), (82, move(back) @ grip), (85, move((0, -0.03, -0.01)) @ grip),
                 (98, rest)]
        hits.append((82, 0.012, -3.5))
    elif empty:
        gun = [(0, hold), (65, hold), (75, across), (100, across)]
        hand += [(67, seat @ grab @ move((-0.04, -0.03, 0.03))), (73, clear @ grip), (77, grip), (82, move(back) @ grip), (84, move(back + Vector((-0.01, 0.03, 0.03))) @ grip),
                 (98, rest)]
        pull = [(0, move(bolt)), (77, move(bolt)), (82, move(bolt + back)), (83.5, move(bolt + back)), (85, move(bolt)), (100, move(bolt))]
        hits += [(81, 0.003, 2.0), (85, 0.009, -3.0)]
    else:                                                           # a pat on the bottom to be sure
        hand += [(68, seat @ grab @ move((0, -0.075, 0))), (72, seat @ grab @ move((0, -0.045, 0))), (76, seat @ grab @ move((-0.01, -0.07, 0))), (94, rest)]
        hits.append((72, 0.009, 2.0))
    return bumps(gun, hits), hand, mags, pull, [(0, move((0, -1, 0)))]


def mag_drop(m, _low, empty):
    mag, slide = m["Mag"], m["Bolt"]
    seat = move(mag)
    down = Vector((0, -math.cos(math.radians(LEAN)), math.sin(math.radians(LEAN))))
    hold = held(mag, 0.055, -0.155, -0.40, 24, 30, -20)
    racked = held(slide, 0.075, -0.165, -0.52, 10, 26, -12)
    grab = at(0, 0, 0, -LEAN) @ move((0, -0.022, 0))                # the magazine's foot in the fist, the rest of it above
    inv = hold.inverted()
    pouch = inv @ POUCH @ grab.inverted()
    show = inv @ at(-0.075, -0.17, -0.40, 6, 10, -14) @ grab.inverted()
    drop = [(0, seat), (5, seat)] + [(t, move(down * 1.15 * ((t - 5) / 15.0) ** 2) @ seat @ at(0, 0, 0, (t - 5) * 1.5)) for t in range(7, 21, 2)]
    mags = drop + [(20.5, pouch), (24, pouch), (34, show), (38, show), (46, move(down * 0.118) @ seat), (52, seat), (100, seat)]
    grip = m["Grip"]
    rest = move(grip + Vector((-0.035, -0.012, 0.0))) @ at(0, 0, 0, -LEAN)
    hand = [(0, rest), (6, rest @ move((-0.05, -0.02, 0.0))), (18, pouch @ grab)]
    for t in range(24, 53):
        hand.append((t, eased(mags, t) @ grab))
    hits = [(5, 0.004, 1.5), (52, 0.012, 4.0)]
    gun = [(0, hold), (100, hold)]
    pull = [(0, move(slide)), (100, move(slide))]
    if empty:
        back = Vector((0, 0, 0.034))
        over = move(slide + Vector((-0.004, 0.012, 0.066))) @ at(0, 0, 0, 0, 0, -62)   # the fist over the back of the slide
        gun = [(0, hold), (56, hold), (68, racked), (100, racked)]
        hand += [(58, seat @ grab @ move((-0.05, -0.03, 0.02))), (68, move((-0.02, 0.06, 0.02)) @ over), (73, over), (79, move(back) @ over), (82, move(back + Vector((-0.01, 0.035, 0.035))) @ over), (97, rest)]
        pull = [(0, move(slide + back)), (73, move(slide + back * 0.7)), (79, move(slide + back)), (81, move(slide + back)), (82.5, move(slide)), (100, move(slide))]
        hits += [(83, 0.008, -4.0)]
    else:
        hand += [(56, seat @ grab @ move((0, -0.004, 0))), (62, seat @ grab @ move((-0.02, -0.05, 0))), (82, rest)]
    return bumps(gun, hits), hand, mags, pull, [(0, move((0, -1, 0)))]


def shell_in(m):
    """One shell; the hand starts and ends at the belt, so it goes round for as many as there's room for."""
    port = Vector((0, -0.070, -0.01))
    hold = held(port, 0.045, -0.135, -0.54, 13, 50, -58)
    inv = hold.inverted()
    fist = at(0, 0, 0, -90) @ move((0, -0.062, 0))                  # the shell sticks out of the fist, brass end in it
    pouch = inv @ at(-0.20, -0.52, -0.25, -60, 0, -30)
    line = move(port + Vector((0, -0.012, 0.055)))
    show = inv @ at(-0.055, -0.155, -0.46, 25, -30, 0)
    shell = [(0, pouch), (6, pouch), (24, show), (30, show), (43, line @ at(0, 0, 0, 10)), (52, move((0, 0.012, -0.035)) @ line), (60, move((0, 0.026, -0.085)) @ line), (100, move((0, 0.03, -0.09)) @ line)]
    hand = [(t, eased(shell, t) @ fist) for t in range(0, 53)]
    push = move((0, -0.006, -0.062)) @ line @ fist
    hand += [(60, push), (64, push), (72, move((-0.02, -0.06, 0.03)) @ push), (92, pouch @ fist), (100, pouch @ fist)]
    seat = move((0, 0, 0))
    return bumps([(0, hold), (100, hold)], [(60, 0.006, 2.0)]), hand, [(0, seat)], [(0, seat)], shell


def meshes():
    """A pistol's whole magazine (the gun's own is only the foot of it), its origin where the gun's magazine is, and a
    shotgun shell, lying along the barrel."""
    k.C.update(speckle="ffffff", mag_steel="4a525a", mag_slot="22262a", shell_red="b8352b")

    def one(name, build):
        k.parts.clear()
        build()
        k.shade()
        for o in k.parts:
            col = k.rgb(k.C[o.data.materials[0].name])
            for c in o.data.color_attributes["Col"].data:
                c.color_srgb = (*(q * c.color_srgb[0] for q in col), 1)
            o.data.materials[0] = k.mat("speckle")
        bpy.ops.object.select_all(action="DESELECT")
        for o in k.parts:
            o.select_set(True)
        bpy.context.view_layer.objects.active = k.parts[0]
        bpy.ops.object.join()
        k.parts[0].name = k.parts[0].data.name = name

    def box(x, y, z, w, h, d, col, cut=0.0, rot=(0, 0, 0)):
        k.block(x / k.U, y / k.U, z / k.U, w / k.U, h / k.U, d / k.U, col, cut / k.U, rot, cut=99)

    def pistol_mag():
        up = lambda d: (0, d * math.cos(math.radians(LEAN)), -d * math.sin(math.radians(LEAN)))
        box(*up(0.052), 0.022, 0.100, 0.034, "mag_steel", 0.003, (-LEAN, 0, 0))
        for i in range(4):
            box(-0.0112, up(0.03 + i * 0.016)[1], up(0.03 + i * 0.016)[2], 0.001, 0.007, 0.007, "mag_slot", 0, (-LEAN, 0, 0))
        box(up(0.106)[0], up(0.106)[1], up(0.106)[2] - 0.003, 0.011, 0.011, 0.028, "brass", 0.003, (-LEAN, 0, 0))

    def shell():
        lie = (-90, 0, 0)
        k.lathe(0, 0, 0, [(0.0115 / k.U, -0.034 / k.U), (0.0115 / k.U, -0.016 / k.U)], "brass", lie, 10)
        k.lathe(0, 0, 0, [(0.0108 / k.U, -0.016 / k.U), (0.0108 / k.U, 0.030 / k.U), (0.0085 / k.U, 0.034 / k.U)], "shell_red", lie, 10)

    one("PistolMag", pistol_mag)
    one("Shell", shell)


k.reset()
scene = bpy.context.scene
scene.render.fps = 30
found = {key: marks(model) for key, (model, _how) in GUNS.items()}
k.reset()
scene = bpy.context.scene
scene.render.fps = 30
meshes()
scene.frame_start, scene.frame_end = 0, STEPS * len(CLIPS) - 1
tracks = [Track(n) for n in ("Gun", "HandL", "Mag", "Bolt", "Extra")]
for i, clip in enumerate(CLIPS):
    key = clip.replace("_empty", "")
    how = GUNS[key][1]
    m, low = found[key]
    empty = clip.endswith("_empty")
    keys = shell_in(m) if how == "shells" else mag_drop(m, low, empty) if how == "drop" else mag_swap(m, low, how, empty)
    for track, ks in zip(tracks, keys):
        track.play(i * STEPS, ks if len(ks) > 1 else ks + [(100, ks[0][1])])
for t in tracks:
    t.ob.animation_data.action.name = "reloads"
for a in sys.argv[1:]:
    if a.startswith("blend="):
        bpy.ops.wm.save_as_mainfile(filepath=a[6:])
bpy.ops.export_scene.gltf(filepath=OUT, export_format="GLB", export_vertex_color="MATERIAL", export_yup=True, export_animations=True,
                          export_animation_mode="ACTIVE_ACTIONS", export_merge_animation="ACTION", export_force_sampling=True, export_optimize_animation_size=False)
print("ok", os.path.getsize(OUT), CLIPS)
