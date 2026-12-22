"""Modelling tools for the inventory item models (make_items.py): small shapes in Blender with speckled pixel colours, soft
shading in the corners, and an export to art_source/items/<name>.glb. Sizes are in 1/32 m: x right, y up, z to the front.
"""

import math
import os
import random

import bpy  # (first: bmesh and mathutils come with it)
import bmesh
from mathutils import Matrix, Vector
from mathutils.bvhtree import BVHTree

OUT = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "items")
TPM = 36


def rgb(s):
    return [int(s[i : i + 2], 16) / 255 for i in (0, 2, 4)]


C = dict(
    olive="5d6638",
    olive_dk="3d4527",
    olive_lt="7d8650",
    coyote="9c8156",
    coyote_dk="735d3c",
    coyote_lt="b59a6c",
    black="24272a",
    iron="3b4147",
    grey="666d75",
    grey_dk="4b5158",
    steel="868d93",
    steel_lt="bcc2c7",
    white="dedbd0",
    paper="d9d0b4",
    red="a8332a",
    red_dk="6e2019",
    red_lt="c9493c",
    gold="dba92f",
    gold_dk="a3761d",
    gold_lt="f2cf62",
    copper="b8693a",
    glass="7fb4d2",
    glass_lt="b7dcee",
    blue_lt="6aa0d0",
    blue_dk="1f3c5c",
    green_lt="55a04a",
    yellow="d9b83a",
    gem="9b5fd6",
    gem_lt="cfa6f2",
    gem_dk="6d3aa6",
    orange_dk="99521a",
    orange_lt="e39550",
    purple="7d47b4",
    purple_dk="4f2d78",
    purple_lt="a878dc",
    cyan="8fe3ef",
    steel_dk="5d646a",
    brass="c49b46",
    brown="6e4a2d",
    brown_dk="4a311f",
    canvas="6f6a4b",
    canvas_dk="4f4b36",
    leather="7d4f2c",
    tan="a38c62",
    green="2f6b3a",
    blue="2f62a0",
    bone="cdc5aa",
    inside="17191a",
    orange="c8732c",
    rust="8c5232",
    navy="2a3547",
)
CAMO = dict(
    wood=["6b7a45", "4a5a31", "93a067", "39402a", "6b7a45"],
    urban=["5d646b", "444a50", "7b838a", "30353a", "5d646b"],
    raijin=["34373e", "27292f", "42464f", "1d1f24"],
    dusk=["4c5641", "3a4233", "5f6a50", "2a2f28", "4c5641"],
)
mats = {}
parts = []


def reset():
    bpy.ops.wm.read_factory_settings(use_empty=True)
    mats.clear()
    parts.clear()


def tex(name):
    r = random.Random(name)
    n = 64
    px = []
    if name in CAMO:
        pal = [rgb(c) for c in CAMO[name]]
        g = [[0] * n for _ in range(n)]
        for k in range(95):
            c = r.randrange(1, 4)
            x = r.randrange(n)
            y = r.randrange(n)
            for _ in range(r.randrange(2, 6)):
                w = r.randrange(2, 7)
                h = r.randrange(1, 4)
                for j in range(h):
                    for i in range(w):
                        g[(y + j) % n][(x + i) % n] = c
                x += r.randrange(-3, 4)
                y += r.randrange(-2, 3)
        rows = [[pal[v] for v in row] for row in g]
        amp = 0.07
    else:
        rows = [[rgb(C[name])] * n for _ in range(n)]
        amp = {"steel": 0.12, "steel_dk": 0.1, "rust": 0.2, "inside": 0.02, "speckle": 0.24}.get(name, 0.11)
    for row in rows:
        for c in row:
            v = 1 - r.random() * amp
            if name in ("steel", "steel_dk") and r.random() < 0.04:
                v *= 0.72
            px += [min(1, q * v) for q in c] + [1]
    im = bpy.data.images.new("t_" + name, n, n)
    im.pixels = px
    im.pack()
    return im


def mat(name):
    if name in mats:
        return mats[name]
    m = bpy.data.materials.new(name)
    m.use_nodes = True
    nt = m.node_tree
    b = nt.nodes["Principled BSDF"]
    t = nt.nodes.new("ShaderNodeTexImage")
    t.image = tex(name)
    t.interpolation = "Closest"
    v = nt.nodes.new("ShaderNodeVertexColor")
    v.layer_name = "Col"
    mx = nt.nodes.new("ShaderNodeMix")
    mx.data_type = "RGBA"
    mx.blend_type = "MULTIPLY"
    mx.inputs[0].default_value = 1
    nt.links.new(t.outputs[0], mx.inputs[6])
    nt.links.new(v.outputs[0], mx.inputs[7])
    nt.links.new(mx.outputs[2], b.inputs["Base Color"])
    b.inputs["Roughness"].default_value = (
        0.45 if name in ("steel", "steel_lt", "brass", "steel_dk", "gold", "gold_dk", "gold_lt", "copper") else 0.9
    )
    b.inputs["Metallic"].default_value = (
        0.3 if name in ("steel", "steel_lt", "brass", "steel_dk", "gold", "gold_dk", "gold_lt", "copper") else 0
    )
    mats[name] = m
    return m


def rotm(r):
    return (
        Matrix.Rotation(math.radians(r[2]), 4, "Z")
        @ Matrix.Rotation(math.radians(r[1]), 4, "Y")
        @ Matrix.Rotation(math.radians(r[0]), 4, "X")
    )


CONV = Matrix(((1, 0, 0, 0), (0, 0, -1, 0), (0, 1, 0, 0), (0, 0, 0, 1)))


def finish(bm, col, pos=(0, 0, 0), rot=(0, 0, 0), name="part"):
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    uv = bm.loops.layers.uv.new("UVMap")
    o = random.Random(len(parts))
    ox, oy = o.randrange(64) / 64, o.randrange(64) / 64
    for f in bm.faces:
        n = f.normal
        a = max(range(3), key=lambda i: abs(n[i]))
        for l in f.loops:
            p = l.vert.co
            u, v = {0: (p.z, p.y), 1: (p.x, p.z), 2: (p.x, p.y)}[a]
            l[uv].uv = (u * TPM / 64 + ox, v * TPM / 64 + oy)
    bm.transform(CONV @ Matrix.Translation(pos) @ rotm(rot))
    me = bpy.data.meshes.new(name)
    bm.to_mesh(me)
    bm.free()
    ob = bpy.data.objects.new(name, me)
    me.materials.append(mat(col))
    bpy.context.scene.collection.objects.link(ob)
    parts.append(ob)
    return ob


U = 1 / 32


def smooth_part(bm, col, pos, rot, name="part", smooth=40):
    ob = finish(bm, col, [p * U for p in pos], rot, name)
    me = ob.data
    me.polygons.foreach_set("use_smooth", [True] * len(me.polygons))
    me.set_sharp_from_angle(angle=math.radians(smooth))
    return ob


def block(x, y, z, w, h, d, col, c=0.5, rot=(0, 0, 0), t=(1, 1), seg=1, cut=3.2):
    """a block with small cut edges; t = how much narrower the top is"""
    bm = bmesh.new()
    bmesh.ops.create_cube(bm, size=1)
    s = (w * U, h * U, d * U)
    for v in bm.verts:
        q = t if v.co.y > 0 else (1, 1)
        v.co = Vector((v.co.x * s[0] * q[0], v.co.y * s[1], v.co.z * s[2] * q[1]))
    c = min(c * U, min(s) * 0.4)
    if c > 0:
        bmesh.ops.bevel(bm, geom=bm.edges[:], offset=c, segments=seg, affect="EDGES", profile=0.5, clamp_overlap=True)
    for ax in range(3):
        n = int(s[ax] / U / cut)
        for k in range(1, n):
            co = [0, 0, 0]
            no = [0, 0, 0]
            co[ax] = -s[ax] / 2 + s[ax] * k / n
            no[ax] = 1
            bmesh.ops.bisect_plane(bm, geom=bm.verts[:] + bm.edges[:] + bm.faces[:], plane_co=co, plane_no=no)
    return smooth_part(bm, col, (x, y, z), rot)


def lathe(x, y, z, prof, col, rot=(0, 0, 0), n=20, sz=1):
    """turned on a lathe: prof = [(radius, height), ...] bottom to top; sz squashes it front to back"""
    bm = bmesh.new()
    rings = []
    for r, h in prof:
        r = max(r, 0.02)
        rings.append(
            [
                bm.verts.new(
                    (
                        r * U * math.cos(2 * math.pi * (k + 0.5) / n),
                        h * U,
                        r * U * sz * math.sin(2 * math.pi * (k + 0.5) / n),
                    )
                )
                for k in range(n)
            ]
        )
    for a, b_ in zip(rings, rings[1:]):
        for k in range(n):
            bm.faces.new((a[k], a[(k + 1) % n], b_[(k + 1) % n], b_[k]))
    bm.faces.new(rings[0])
    bm.faces.new(rings[-1])
    return smooth_part(bm, col, (x, y, z), rot)


def disc(x, y, z, r, h, col, rot=(0, 0, 0), c=0.4, n=20, r2=None):
    r2 = r if r2 is None else r2
    c = min(c, h * 0.4, r * 0.5, max(r2, 0.1) * 0.6)
    return lathe(x, y, z, [(r - c, -h / 2), (r, -h / 2 + c), (r2, h / 2 - c), (r2 - c, h / 2)], col, rot, n)


def ring(x, y, z, R, r, col, rot=(90, 0, 0), n=24, m=8, sy=1):
    bm = bmesh.new()
    rings = []
    for i in range(n):
        a = 2 * math.pi * i / n
        rings.append(
            [
                bm.verts.new(
                    (
                        (R + r * math.cos(b)) * math.cos(a) * U,
                        r * math.sin(b) * U * sy,
                        (R + r * math.cos(b)) * math.sin(a) * U,
                    )
                )
                for b in [2 * math.pi * (k + 0.5) / m for k in range(m)]
            ]
        )
    for i in range(n):
        a, b_ = rings[i], rings[(i + 1) % n]
        for k in range(m):
            bm.faces.new((a[k], a[(k + 1) % m], b_[(k + 1) % m], b_[k]))
    return smooth_part(bm, col, (x, y, z), rot, smooth=60)


def rod(path, r, col):
    o = pipe([[c * U for c in p] for p in path], r * U, col)
    me = o.data
    me.polygons.foreach_set("use_smooth", [True] * len(me.polygons))
    me.set_sharp_from_angle(angle=math.radians(50))
    return o


def pixels(rows, key, x=0, y=0, z=0, p=1, d=0.6, rot=(0, 0, 0), bend=0):
    """a pixel picture on a surface; bend = radius of the can it wraps round"""
    R = rotm(rot)
    for j, row in enumerate(rows):
        for i, ch in enumerate(row):
            if ch == ".":
                continue
            u = (i + 0.5 - len(row) / 2) * p
            v = (len(rows) / 2 - j - 0.5) * p
            q = Vector((u, v, 0))
            r2 = (0, 0, 0)
            if bend:
                a = u / bend
                q = Vector((bend * math.sin(a), v, bend * math.cos(a) - bend))
                r2 = (0, math.degrees(a), 0)
            q = R @ q
            block(x + q.x, y + q.y, z + q.z, p * 1.02, p * 1.02, d, key[ch], 0, tuple(a + b for a, b in zip(rot, r2)))


def wrap(x, y, z, R, h, col, a0=-60, a1=60, t=0.35):
    """a label stuck round part of a can"""
    bm = bmesh.new()
    n = 12
    v = []
    for k in range(n + 1):
        a = math.radians(a0 + (a1 - a0) * k / n)
        v.append(
            [
                bm.verts.new(((R + o) * U * math.sin(a), s * h / 2 * U, (R + o) * U * math.cos(a)))
                for o, s in ((-0.3, -1), (t, -1), (t, 1), (-0.3, 1))
            ]
        )
    for a, b_ in zip(v, v[1:]):
        for k in range(4):
            bm.faces.new((a[k], a[(k + 1) % 4], b_[(k + 1) % 4], b_[k]))
    bm.faces.new(v[0])
    bm.faces.new(v[-1])
    return smooth_part(bm, col, (x, y, z), (0, 0, 0))


def pipe(path, r, col, name="pipe"):
    pts = [Vector(p) for p in path]
    bm = bmesh.new()
    rings = []
    for i, p in enumerate(pts):
        d = (pts[min(i + 1, len(pts) - 1)] - pts[max(i - 1, 0)]).normalized()
        a = d.orthogonal().normalized() if i == 0 else (a - d * a.dot(d)).normalized()
        c = d.cross(a)
        rings.append(
            [bm.verts.new(p + a * r * math.cos(k * math.pi / 4) + c * r * math.sin(k * math.pi / 4)) for k in range(8)]
        )
    for a_, b in zip(rings, rings[1:]):
        for i in range(8):
            bm.faces.new((a_[i], a_[(i + 1) % 8], b[(i + 1) % 8], b[i]))
    bm.faces.new(rings[0])
    bm.faces.new(rings[-1])
    return finish(bm, col, name=name)


def shade():
    """darkens the corners (vertex colours) of everything built so far; returns how many triangles there are"""
    V = []
    F = []
    for o in parts:
        k = len(V)
        V += [v.co.copy() for v in o.data.vertices]
        F += [[k + i for i in p.vertices] for p in o.data.polygons]
    bvh = BVHTree.FromPolygons(V, F)
    r = random.Random(3)
    dirs = []
    while len(dirs) < 40:
        d = Vector([r.uniform(-1, 1) for _ in range(3)])
        if 0.1 < d.length < 1:
            dirs.append(d.normalized())
    tri = 0
    for o in parts:
        me = o.data
        at = me.color_attributes.new("Col", "BYTE_COLOR", "CORNER")
        for p in me.polygons:
            tri += len(p.vertices) - 2
            for li in p.loop_indices:
                q = me.vertices[me.loops[li].vertex_index].co
                q = q.lerp(p.center, 0.12) + p.normal * 0.0015
                hit = tot = 0
                for d in dirs:
                    c = d.dot(p.normal)
                    if c <= 0.05:
                        continue
                    tot += c
                    h = bvh.ray_cast(q, d, 0.16)
                    if h[0] is not None:
                        hit += c * (1 - h[3] / 0.16 * 0.7)
                a = 1 - 0.38 * hit / tot
                at.data[li].color_srgb = (a, a, a, 1)
        me.color_attributes.active_color = at
    return tri


def export(name):
    tri = shade()
    bpy.ops.object.select_all(action="SELECT")
    bpy.context.view_layer.objects.active = parts[0]
    bpy.ops.object.join()
    parts[0].name = name
    bpy.context.preferences.filepaths.save_version = 0  # no .blend1 backups
    bpy.ops.wm.save_as_mainfile(filepath=os.path.join(OUT, name + ".blend"))
    bpy.ops.export_scene.gltf(
        filepath=os.path.join(OUT, name + ".glb"), export_format="GLB", export_vertex_color="MATERIAL", export_yup=True
    )
    print(name, "tris", tri)
