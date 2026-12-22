"""Uncle Ming's mystery boxes (0.40.87, owner: buying one should play a box opening): three boxes modelled and animated
in Blender with the item kit's shapes and colours (item_kit.py).

    pip install bpy                                        (Blender as a Python package, free)
    python3 art_source/scripts/make_ming_boxes.py          (~20 s)

Writes assets/models/props/ming_boxes/<box>.glb, box = a key of Traders.BOXES:
  gun_box   a long olive rifle case with steel corners
  gear_box  a navy kit crate with webbing straps
  loot_box  a red chest with gold bands and a gem
Each has Box (moves the whole thing), and in it Body, Latch and Lid (hinged at the back), and two clips:
  shake  0.6 s, loops: something in there wants out
  open   0.8 s: the box crouches, the latch drops, the lid flies back and settles
scripts/box_opening.gd plays them. Front at +z, standing on y = 0, sizes in 1/32 m.
"""

import math
import os
import sys

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import bpy  # noqa: E402
import item_kit as k  # noqa: E402
from item_kit import disc, pixels  # noqa: E402

OUT = os.path.join(k.OUT, "..", "..", "assets", "models", "props", "ming_boxes")
FPS = 30


def block(*args, **kw):
    """the kit's block with fewer cuts across its faces (these boxes are downloaded by the web game)"""
    return k.block(*args, **{"cut": 7.0, **kw})


RIFLE = ["..........#.....", "################", "#####.#####.....", "##...##.##......", "##.....##......."]
VEST = [".##...##.", ".###.###.", ".#######.", "#########", "#ooo.ooo#", "#ooo.ooo#", "#########", ".#######."]
GEM = ["..aaaa..", ".abbbba.", "abcccbba", ".abccba.", "..abba..", "...aa..."]


def shell(w, h, d, col, wall=1.6):
    """an open box: four walls and a floor, dark inside"""
    block(0, wall / 2, 0, w, wall, d, col)
    for s in (-1, 1):
        block(s * (w - wall) / 2, h / 2, 0, wall, h, d, col)
        block(0, h / 2, s * (d - wall) / 2, w - wall, h, wall, col)
    block(0, wall + 0.2, 0, w - 2 * wall, 0.4, d - 2 * wall, "inside", c=0)


def lid(w, h, y, d, col, wall=1.6):
    """its lid, resting on y"""
    block(0, y + h - wall / 2, 0, w, wall, d, col)
    for s in (-1, 1):
        block(s * (w - wall) / 2, y + (h - wall) / 2, 0, wall, h - wall, d, col)
        block(0, y + (h - wall) / 2, s * (d - wall) / 2, w - wall, h - wall, wall, col)
    block(0, y + h - wall - 0.2, 0, w - 2 * wall, 0.4, d - 2 * wall, "inside", c=0)


def corners(w, y, h, d, col, size=2.6):
    for sx in (-1, 1):
        for sz in (-1, 1):
            block(sx * (w / 2 - size / 2 + 0.35), y, sz * (d / 2 - size / 2 + 0.35), size, h, size, col)


def gun_box():
    w, h, d = 44, 11, 17
    body = lambda: (
        shell(w, h, d, "olive"),
        corners(w, 1.4, 2.8, d, "steel_dk"),
        corners(w, h - 1.2, 2.4, d, "steel_dk"),
        block(0, h - 0.7, d / 2 + 0.2, w - 6, 1.2, 0.8, "olive_dk"),
        pixels(RIFLE, {"#": "yellow"}, x=0, y=4.6, z=d / 2 + 0.2, p=0.95, d=0.5),
        [block(s * (w / 2 + 0.8), 6, 0, 1.2, 1.4, 7, "black") for s in (-1, 1)],
        [block(x, 2, -2 + i * 2.6, 40, 1.4, 1.2, "canvas_dk") for i, x in enumerate((0, 0, 0))],
    )
    top = lambda: (
        lid(w, 6, h, d, "olive"),
        corners(w, h + 4.9, 2.8, d, "steel_dk"),
        [block(x, h + 6.2, 0, 2.6, 0.8, d - 1, "olive_dk") for x in (-12, 12)],
        block(0, h + 6.6, 0, 11, 1.2, 1.8, "black"),
    )
    latch = lambda: [
        (block(x, h + 0.4, d / 2 + 1.0, 3.2, 4.6, 0.9, "steel"), block(x, h - 1.4, d / 2 + 1.6, 2.0, 1.2, 0.8, "steel_lt"))
        for x in (-14.5, 14.5)
    ]
    return body, top, latch, h, d


def gear_box():
    w, h, d = 32, 16, 21
    body = lambda: (
        shell(w, h, d, "navy"),
        corners(w, 1.6, 3.2, d, "grey_dk"),
        corners(w, h - 1.4, 2.8, d, "grey_dk"),
        [block(x, h / 2, d / 2 + 0.2, 2.6, h, 0.7, "coyote_dk") for x in (-10, 10)],
        pixels(VEST, {"#": "coyote_lt", "o": "coyote_dk"}, x=0, y=7.4, z=d / 2 + 0.2, p=1.15, d=0.5),
        [block(s * (w / 2 + 0.7), 9, 0, 1.2, 1.6, 8, "black") for s in (-1, 1)],
    )
    top = lambda: (
        lid(w, 6, h, d, "navy"),
        corners(w, h + 4.7, 3.0, d, "grey_dk"),
        [block(x, h + 6.2, 0, 2.6, 0.8, d + 0.6, "coyote") for x in (-10, 10)],
        [block(x, h + 3, d / 2 + 0.3, 2.6, 6, 0.7, "coyote") for x in (-10, 10)],
        block(0, h + 6.3, 0, 8, 0.8, 5, "grey_dk"),
    )
    latch = lambda: [
        (block(x, h + 0.2, d / 2 + 1.0, 3.8, 3.6, 1.0, "black"), block(x, h + 0.2, d / 2 + 1.6, 2.2, 1.6, 0.7, "steel"))
        for x in (-10, 10)
    ]
    return body, top, latch, h, d


def loot_box():
    w, h, d = 32, 15, 22
    body = lambda: (
        shell(w, h, d, "red"),
        corners(w, 1.6, 3.2, d, "gold"),
        block(0, h - 0.9, d / 2 + 0.3, w - 4, 1.6, 0.8, "gold"),
        [block(x, h / 2, d / 2 + 0.3, 2.4, h - 0.4, 0.8, "gold_dk") for x in (-11, 11)],
        [block(s * (w / 2 + 0.3), h - 0.9, 0, 0.8, 1.6, d - 4, "gold") for s in (-1, 1)],
        # a heap of coins inside, to catch the light
        [
            disc(-10 + (i * 7) % 21, 2.6 + (i % 3) * 0.7, -6 + (i * 5) % 13, 2.6, 0.8, "gold_lt" if i % 2 else "gold", rot=(i * 13 % 25, 0, i * 17 % 30 - 15))
            for i in range(14)
        ],
    )
    top = lambda: (
        lid(w, 5, h, d, "red"),
        block(0, h + 5.8, 0, w - 3, 1.8, d - 4, "red"),
        block(0, h + 7.2, 0, w - 7, 1.4, d - 9, "red_dk"),
        corners(w, h + 3.7, 3.0, d, "gold"),
        [block(x, h + 6.2, 0, 2.4, 1.8, d - 3.4, "gold_dk") for x in (-11, 11)],
        [block(x, h + 2.4, d / 2 + 0.3, 2.4, 4.6, 0.8, "gold_dk") for x in (-11, 11)],
        block(0, h + 0.7, d / 2 + 0.3, w - 4, 1.4, 0.8, "gold"),
    )
    latch = lambda: (
        block(0, h - 0.6, d / 2 + 1.2, 8.4, 8.4, 1.4, "gold"),
        pixels(GEM, {"a": "gem_dk", "b": "gem", "c": "gem_lt"}, x=0, y=h - 0.6, z=d / 2 + 2.0, p=0.85, d=0.9),
    )
    return body, top, latch, h, d


def group(name, build):
    """builds some shapes and keeps them apart from the rest"""
    start = len(k.parts)
    build()
    return [name, k.parts[start:]]


def join(name, objects, pivot, parent):
    """one object out of a group, turning about `pivot` (x, y up, z front; 1/32 m)"""
    bpy.ops.object.select_all(action="DESELECT")
    for o in objects:
        o.select_set(True)
    bpy.context.view_layer.objects.active = objects[0]
    if len(objects) > 1:
        bpy.ops.object.join()
    o = objects[0]
    o.name = name
    p = k.CONV @ k.Vector([c * k.U for c in pivot])
    bpy.context.scene.cursor.location = p
    bpy.ops.object.origin_set(type="ORIGIN_CURSOR")
    o.parent = parent
    return o


def clip(o, name, prop, keys):
    """keys = [(seconds, value), ...]; every object's `name` track becomes one clip in the glb"""
    data = o.animation_data_create()
    act = bpy.data.actions.get("%s_%s" % (o.name, name))
    if act is None:
        act = bpy.data.actions.new("%s_%s" % (o.name, name))
    data.action = act
    for t, v in keys:
        setattr(o, prop, v)
        o.keyframe_insert(prop, frame=round(t * FPS))
    return act


def push(o, name):
    act = o.animation_data.action
    track = o.animation_data.nla_tracks.new()
    track.name = name
    track.strips.new(name, 0, act).name = name
    track.mute = True
    o.animation_data.action = None


def deg(x=0.0, y=0.0, z=0.0):
    return [math.radians(v) for v in (x, y, z)]


def animate(root, latch, top):
    hop = lambda h, x=0.0: (x, 0, h)
    # In Blender's axes: x right, y back, z up.
    clip(root, "shake", "location", [(0, hop(0)), (0.07, hop(0.05, -0.012)), (0.14, hop(0)), (0.24, hop(0.075, 0.014)), (0.33, hop(0)), (0.4, hop(0.02)), (0.46, hop(0)), (0.6, hop(0))])
    clip(root, "shake", "rotation_euler", [(0, deg()), (0.07, deg(0, -4, 1.5)), (0.14, deg(0, 1)), (0.24, deg(1, 5, -2)), (0.33, deg(0, -1.5)), (0.4, deg(0, 1.2)), (0.46, deg()), (0.6, deg())])
    push(root, "shake")
    clip(top, "shake", "rotation_euler", [(0, deg()), (0.07, deg(-4)), (0.14, deg()), (0.24, deg(-7)), (0.33, deg()), (0.6, deg())])
    push(top, "shake")
    clip(root, "open", "scale", [(0, (1, 1, 1)), (0.16, (1.06, 1.06, 0.84)), (0.27, (0.95, 0.95, 1.12)), (0.38, (1.03, 1.03, 0.95)), (0.5, (1, 1, 1)), (0.8, (1, 1, 1))])
    clip(root, "open", "location", [(0, hop(0)), (0.16, hop(0)), (0.27, hop(0.09)), (0.38, hop(0)), (0.8, hop(0))])
    push(root, "open")
    clip(latch, "open", "rotation_euler", [(0, deg()), (0.08, deg(-6)), (0.18, deg(125)), (0.26, deg(80)), (0.34, deg(98)), (0.8, deg(95))])
    push(latch, "open")
    # The lid turns back about its hinge: a flick past the end, then it settles.
    clip(top, "open", "rotation_euler", [(0, deg()), (0.16, deg(1)), (0.32, deg(-118)), (0.44, deg(-98)), (0.56, deg(-108)), (0.68, deg(-103)), (0.8, deg(-104))])
    push(top, "open")
    for o in (root, latch, top):   # (the pose without a clip is shut and still, not the last key above)
        o.rotation_euler = (0, 0, 0)
        o.scale = (1, 1, 1)
    root.location = (0, 0, 0)


def make(name, build):
    k.reset()
    bpy.context.scene.render.fps = FPS
    body, top, latch, h, d = build()
    groups = [group("Body", body), group("Lid", top), group("Latch", latch)]
    tri = k.shade()
    root = bpy.data.objects.new("Box", None)
    bpy.context.scene.collection.objects.link(root)
    join("Body", groups[0][1], (0, 0, 0), root)
    lid_object = join("Lid", groups[1][1], (0, h, -d / 2), root)
    latch_object = join("Latch", groups[2][1], (0, h - 3.5, d / 2 + 0.6), root)
    animate(root, latch_object, lid_object)
    os.makedirs(OUT, exist_ok=True)
    bpy.ops.export_scene.gltf(
        filepath=os.path.join(OUT, name + ".glb"), export_format="GLB", export_vertex_color="MATERIAL", export_yup=True,
        export_animation_mode="NLA_TRACKS", export_force_sampling=True, export_optimize_animation_size=True,
    )
    print(name, "tris", tri)


for box in (gun_box, gear_box, loot_box):
    make(box.__name__, box)
