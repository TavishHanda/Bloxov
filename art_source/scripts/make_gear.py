"""The backpacks and armor vests in the inventory (0.40.53; owner 2026-12-22: "way too realistic for bloxov", then
"more blocky pls", then picked the square army camo look). Built in Blender from plain square blocks: no cut corners, no
slopes, few big parts, 16 px/m pixels. Blender runs without a window as a Python package (`pip install bpy`):

    python3 art_source/scripts/make_gear.py              (all; or names: backpack_large armor_light ...)

Writes art_source/items/<item id>.glb, which tools/render_icons.gd draws (tools/item_models.gd GEAR), and a .blend of each
to open in Blender (not in git: run this to get them). Nothing here ships with the game, only the pictures. Sizes below are in 1/32 m, x right, y up, z front.
"""
import os
import random
import sys

import bpy   # (first: bmesh and mathutils come with it)
import bmesh
from mathutils import Matrix, Vector
from mathutils.bvhtree import BVHTree

OUT = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "items")
TPM = 16   # texture pixels per metre
U = 1 / 32
C = {
    "olive_dk": "434b28",
    "tan": "a38c62",
    "black": "24272a",
    "iron": "3b4147",
    "grey": "666d75",
    "grey_dk": "4b5158",
    "steel": "a3aab0",
    "inside": "17191a",
    "purple": "8a4fc4",
    "purple_dk": "5f3490",
    "purple_lt": "b27ae6",
}
CAMO = {
    "wood": ["73904f", "50703c", "a3bc7c", "35452a"],
    "urban": ["7c858d", "565d64", "a9b1b7", "363b41"],
    "raijin": ["3a3e45", "2a2d32", "4c515a", "1f2125"],
}
mats = {}
parts = []


def reset():
    bpy.ops.wm.read_factory_settings(use_empty=True)
    mats.clear()
    parts.clear()


def tex(name):
    """A 64 px pixel texture: camo blobs, or a flat colour with a few darker specks."""
    r = random.Random(name)
    n = 64
    hx = lambda s: [int(s[i:i + 2], 16) / 255 for i in (0, 2, 4)]
    if name in CAMO:
        pal = [hx(c) for c in CAMO[name]]
        g = [[0] * n for _ in range(n)]
        for k in range(520):
            x, y = r.randrange(n), r.randrange(n)
            for _ in range(3):
                w, h = r.randrange(1, 4), r.randrange(1, 3)
                for j in range(h):
                    for i in range(w):
                        g[(y + j) % n][(x + i) % n] = k % 4
                x += r.randrange(-2, 3)
                y += r.choice((-1, 1))
        rows, amp = [[pal[v] for v in row] for row in g], 0
    else:
        rows, amp = [[hx(C[name])] * n for _ in range(n)], 0.0 if name == "inside" else 0.03
    px = []
    for row in rows:
        for c in row:
            v = 1 - r.random() * amp
            if amp and r.random() < 0.03:
                v *= 0.8
            px += [min(1, q * v) for q in c] + [1]
    im = bpy.data.images.new("t_" + name, n, n)
    im.pixels = px
    im.pack()
    return im


def mat(name):
    """The texture times the corner shade (Col), with hard pixel edges."""
    if name not in mats:
        m = mats[name] = bpy.data.materials.new(name)
        m.use_nodes = True
        nt = m.node_tree
        bsdf = nt.nodes["Principled BSDF"]
        t = nt.nodes.new("ShaderNodeTexImage")
        t.image, t.interpolation = tex(name), "Closest"
        v = nt.nodes.new("ShaderNodeVertexColor")
        v.layer_name = "Col"
        mx = nt.nodes.new("ShaderNodeMix")
        mx.data_type, mx.blend_type = "RGBA", "MULTIPLY"
        mx.inputs[0].default_value = 1
        nt.links.new(t.outputs[0], mx.inputs[6])
        nt.links.new(v.outputs[0], mx.inputs[7])
        nt.links.new(mx.outputs[2], bsdf.inputs["Base Color"])
        bsdf.inputs["Roughness"].default_value = 0.9
    return mats[name]


def b(x, y, z, w, h, d, col):
    """One square block, centred at x, y, z. Cut into a grid so the corner shade has points to sit on."""
    size, pos = Vector((w, h, d)) * U, Vector((x, y, z)) * U
    bm = bmesh.new()
    bmesh.ops.create_cube(bm, size=1)
    for v in bm.verts:
        v.co = Vector([v.co[i] * size[i] for i in range(3)])
    for ax in range(3):
        n = int(size[ax] * 32 / 2.2)
        for k in range(1, n):
            co, no = [0, 0, 0], [0, 0, 0]
            co[ax], no[ax] = -size[ax] / 2 + size[ax] * k / n, 1
            bmesh.ops.bisect_plane(bm, geom=bm.verts[:] + bm.edges[:] + bm.faces[:], plane_co=co, plane_no=no)
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    uv = bm.loops.layers.uv.new("UVMap")
    r = random.Random(len(parts))   # each block shows its own bit of the texture
    ox, oy = r.randrange(64) / 64, r.randrange(64) / 64
    for f in bm.faces:
        a = max(range(3), key=lambda i: abs(f.normal[i]))
        for l in f.loops:
            p = l.vert.co + size / 2
            s, t = {0: (p.z, p.y), 1: (p.x, p.z), 2: (p.x, p.y)}[a]
            l[uv].uv = (s * TPM / 64 + ox, t * TPM / 64 + oy)
    y_up = Matrix(((1, 0, 0, 0), (0, 0, -1, 0), (0, 1, 0, 0), (0, 0, 0, 1)))
    bm.transform(y_up @ Matrix.Translation(pos))
    me = bpy.data.meshes.new("block")
    bm.to_mesh(me)
    bm.free()
    me.materials.append(mat(col))
    ob = bpy.data.objects.new("block", me)
    bpy.context.scene.collection.objects.link(ob)
    parts.append(ob)


def two(x, *a):
    b(-x, *a)
    b(x, *a)


def shade():
    """Darkens corners tucked in behind other blocks a little (vertex colour Col)."""
    verts, faces = [], []
    for o in parts:
        k = len(verts)
        verts += [v.co.copy() for v in o.data.vertices]
        faces += [[k + i for i in p.vertices] for p in o.data.polygons]
    bvh = BVHTree.FromPolygons(verts, faces)
    r = random.Random(3)
    dirs = []
    while len(dirs) < 40:
        d = Vector([r.uniform(-1, 1) for _ in range(3)])
        if 0.1 < d.length < 1:
            dirs.append(d.normalized())
    for o in parts:
        me = o.data
        col = me.color_attributes.new("Col", "BYTE_COLOR", "CORNER")
        for p in me.polygons:
            for li in p.loop_indices:
                q = me.vertices[me.loops[li].vertex_index].co.lerp(p.center, 0.12) + p.normal * 0.0015
                hit = tot = 0
                for d in dirs:
                    c = d.dot(p.normal)
                    if c <= 0.05:
                        continue
                    tot += c
                    dist = bvh.ray_cast(q, d, 0.16)[3]
                    if dist is not None:
                        hit += c * (1 - dist / 0.16 * 0.7)
                a = 1 - 0.12 * hit / tot
                col.data[li].color_srgb = (a, a, a, 1)
        me.color_attributes.active_color = col


def save(name):
    shade()
    bpy.ops.object.select_all(action="SELECT")
    bpy.context.view_layer.objects.active = parts[0]
    bpy.ops.object.join()
    parts[0].name = name
    path = os.path.abspath(os.path.join(OUT, name))
    bpy.context.preferences.filepaths.save_version = 0
    bpy.ops.wm.save_as_mainfile(filepath=path + ".blend", compress=True)
    bpy.ops.export_scene.gltf(filepath=path + ".glb", export_format="GLB", export_vertex_color="MATERIAL")


# ---------------------------------------------------------------------------------------------- parts
def pouch(x, y, z, w, h, d, col, flap, tab=None, fh=2):
    b(x, y, z, w, h, d, col)
    b(x, y + h / 2 - fh / 2 + .15, z + .3, w + .6, fh, d + .6, flap)
    if tab:
        b(x, y + h / 2 - fh, z + d / 2 + .7, 1.6, 1.6, .8, tab)


def handle(y, col, z):
    b(0, y + 2.2, z, 6, 1.4, 2, col)
    two(2.3, y + .8, z, 1.4, 2, 2, col)


def pack(main, dark, side_flap, roll):
    b(0, 0, 0, 14, 14, 8, main)
    b(0, 6, .5, 15, 6, 9.2, dark)                    # the big square lid
    two(4, 5.6, 5.4, 2, 6.8, .8, "black")            # its straps and buckles
    two(4, 2.6, 5.6, 2.6, 2, 1, "steel")
    pouch(0, -3.6, 5, 10, 6, 2.4, main, dark, "steel")
    for x in (-8.4, 8.4):
        pouch(x, -3, 0, 3, 8, 6, main, side_flap, None, 2.4)
    b(0, -9.4, .5, 16, 4.6, 4.6, roll)               # the bedroll
    two(4.48, -9.4, .5, 2, 5.4, 5.4, "black")
    handle(9, "black", -1)


def shell(main, trim):
    """An empty vest: front and back a step narrower at the chest, square shoulder straps, side straps."""
    b(0, -4, 2.5, 16, 10, 3, main)
    b(0, 2.4, 2.5, 12, 3, 3, main)
    b(0, -4, -2.5, 16, 10, 2, trim)
    b(0, 3.6, -2.5, 12, 5.6, 2, trim)
    b(0, 3.6, -1.4, 7.6, 5.4, .2, "inside")
    two(4.7, 7, 0, 2.8, 2.2, 8, trim)
    two(4.7, 4.4, 2.6, 2.8, 4, 3.4, trim)
    two(7.4, -5, 0, 1.2, 6, 4, trim)


def soft_vest(main, trim):
    shell(main, trim)
    b(0, -2.6, 4.2, 1.6, 12.8, .6, "black")          # the zip
    b(0, 2.4, 4.6, 2, 2, .8, "steel")
    for x in (-4.4, 4.4):
        pouch(x, -5.2, 4.8, 5.4, 5.4, 2, main, trim, "steel")


def plate_vest(main, trim, shoulder, plate, slot, flap, side, groin):
    shell(main, trim)
    two(8, 6.4, 0, 3.8, 3.8, 7, shoulder)
    b(0, .2, 4.6, 10, 6, 2, plate)
    b(0, .2, 5.7, 7, 1.6, .5, slot)
    for x in (-5.2, 0, 5.2):
        pouch(x, -6.2, 4.8, 4.4, 4.8, 2.2, main, flap, "steel")
    two(8.8, -5, 0, 1.8, 6, 6, side)
    b(0, -10.6, 3, 7, 3.2, 2, groin)


ITEMS = {
    "backpack_large": lambda: pack("wood", "olive_dk", "olive_dk", "tan"),
    "backpack_raid": lambda: pack("raijin", "purple_dk", "purple", "purple"),
    "armor_light": lambda: soft_vest("wood", "olive_dk"),
    "armor_heavy": lambda: plate_vest("urban", "grey_dk", "urban", "grey", "iron", "iron", "grey", "grey_dk"),
    "armor_assault": lambda: plate_vest("raijin", "black", "purple", "purple", "purple_lt", "purple_dk", "purple_dk", "black"),
}

if __name__ == "__main__":
    os.makedirs(OUT, exist_ok=True)
    for item in sys.argv[1:] or ITEMS:
        reset()
        ITEMS[item]()
        save(item)
