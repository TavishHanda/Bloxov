"""Body bags: what a dead PMC, raider, guard or boss is on the ground (scripts/loot_container.gd, BODY_BAGS). Zipped shut
with somebody in it; searching it folds the two chest flaps back and shows the gear inside (never a body: store rules).

Made in Blender (`pip install bpy`): python3 art_source/scripts/make_body_bag.py
Writes assets/models/loot/<look>.glb. It lies along x, on the floor at the origin. "Lid" (hinged at the back, +z) and
"LidF" (hinged at the front, -z) are the flaps LootContainer.set_open swings.
"""

import os

import item_kit as k
import bpy
import bmesh
from mathutils import Matrix, Vector

OUT = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "..", "assets", "models", "loot")

k.C.update(speckle="ffffff", bag_black="68717c", bag_olive="929d68", bag_boss="575163", web_grey="a3abb3", web_olive="565e3e", web_red="cc4337")

# look: (cloth, straps, zip, tag)
LOOKS = {
    "body_bag": ("bag_black", "web_grey", "steel", "white"),
    "body_bag_olive": ("bag_olive", "web_olive", "grey", "paper"),
    "body_bag_boss": ("bag_boss", "web_red", "gold", "gold_lt"),
}

# The outline from head to feet: (x, half width, height). The middle (OPEN) is even, so the flaps have straight hinges.
OPEN = (-0.48, 0.2)
SHAPE = [
    (-0.90, 0.10, 0.09), (-0.86, 0.19, 0.19), (-0.76, 0.22, 0.25), (-0.63, 0.22, 0.24), (-0.55, 0.27, 0.24),
    (OPEN[0], 0.33, 0.29), (OPEN[1], 0.33, 0.29), (0.32, 0.29, 0.23), (0.52, 0.25, 0.20), (0.68, 0.24, 0.21),
    (0.77, 0.25, 0.28), (0.86, 0.21, 0.25), (0.90, 0.12, 0.12),
]
HINGE_Z = 0.76   # of the half width
HINGE_Y = 0.84   # of the height


def size_at(x):
    for a, b in zip(SHAPE, SHAPE[1:]):
        if a[0] <= x <= b[0]:
            t = (x - a[0]) / (b[0] - a[0])
            return a[1] + (b[1] - a[1]) * t, a[2] + (b[2] - a[2]) * t
    return SHAPE[-1][1:]


def around(x, w, h, out=0.0):
    """Points round the bag at x, from the front floor edge over the top to the back one."""
    pts = [(0.86, 0.0), (1.0, 0.2), (1.0, 0.52), (HINGE_Z, HINGE_Y), (0.30, 1.0), (0.0, 1.02)]
    pts = [(-z, y) for z, y in pts] + [(z, y) for z, y in reversed(pts[:-1])]
    return [Vector((x, y * h + (out if y > 0 else 0.0), z * (w + out))) for z, y in pts]


def quads(bm, rows, skip=lambda i, j: False):
    vs = [[bm.verts.new(p) for p in row] for row in rows]
    for i in range(len(rows) - 1):
        for j in range(len(rows[0]) - 1):
            if not skip(i, j):
                bm.faces.new((vs[i][j], vs[i + 1][j], vs[i + 1][j + 1], vs[i][j + 1]))
    return vs


def soft(ob, angle=32):
    me = ob.data
    me.polygons.foreach_set("use_smooth", [True] * len(me.polygons))
    me.set_sharp_from_angle(angle=k.math.radians(angle))
    return ob


def slab(rows, thick, col):
    """A sheet through `rows`, `thick` deep (downward along its normals)."""
    bm = bmesh.new()
    quads(bm, rows)
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    up = sum((f.normal.y for f in bm.faces), 0.0)
    if up < 0:
        bmesh.ops.reverse_faces(bm, faces=bm.faces)
    bmesh.ops.solidify(bm, geom=bm.faces[:], thickness=thick)
    return soft(k.finish(bm, col))


def box(x, y, z, w, h, d, col, rot=(0, 0, 0), cut=0.008):
    return k.block(x / k.U, y / k.U, z / k.U, w / k.U, h / k.U, d / k.U, col, cut / k.U, rot, cut=99)


def shell(cloth):
    bm = bmesh.new()
    rows = [around(*s) for s in SHAPE]
    mid = next(i for i, s in enumerate(SHAPE) if s[0] == OPEN[0])
    vs = quads(bm, rows, lambda i, j: i == mid and 3 <= j <= 6)
    for end in (vs[0], vs[-1]):
        bm.faces.new(end)
    for row, nxt in zip(vs, vs[1:]):
        bm.faces.new((row[0], row[-1], nxt[-1], nxt[0]))
    soft(k.finish(bm, cloth))


def inside():
    x0, x1 = OPEN
    w, h = 0.33 * HINGE_Z, 0.29 * HINGE_Y
    bm = bmesh.new()   # the dark tub under the flaps, its ends up to the bag's rounded top
    line = [(-w, 0.07), (-w, h), (-0.099, 0.288), (0, 0.294), (0.099, 0.288), (w, h), (w, 0.07)]
    a, b = ([bm.verts.new((x, y, z)) for z, y in line] for x in (x0, x1))
    bm.faces.new(a)
    bm.faces.new(b)
    for i, j in ((0, 1), (5, 6), (6, 0)):
        bm.faces.new((a[i], a[j], b[j], b[i]))
    ob = k.finish(bm, "inside")
    ob.data.flip_normals()
    # Their gear: a plate vest, a helmet, a rolled mat, a magazine pouch and a gun's stock.
    box(-0.19, 0.12, 0.0, 0.30, 0.09, 0.36, "coyote_dk")
    for z in (-0.11, 0.0, 0.11):
        box(-0.17, 0.176, z, 0.12, 0.03, 0.085, "coyote")
    box(-0.30, 0.176, 0.0, 0.05, 0.02, 0.34, "canvas_dk")
    k.disc(0.09 / k.U, 0.13 / k.U, 0.10 / k.U, 0.095 / k.U, 0.12 / k.U, "olive_dk", c=1.2, n=10, r2=0.07 / k.U)
    box(0.09, 0.13, -0.12, 0.16, 0.10, 0.13, "canvas")
    box(0.09, 0.185, -0.12, 0.17, 0.02, 0.14, "canvas_dk")
    box(-0.10, 0.205, 0.17, 0.46, 0.045, 0.045, "iron")
    box(0.07, 0.20, 0.17, 0.14, 0.06, 0.05, "wood" if "wood" in k.C else "brown")


def zipper(zip_col):
    for part in ([s for s in SHAPE if -0.87 < s[0] <= OPEN[0]], [s for s in SHAPE if OPEN[1] <= s[0] < 0.87]):
        slab([[Vector((x, h * 1.02 + 0.007, z)) for z in (-0.016, 0.016)] for x, _w, h in part], 0.012, zip_col)
    _w, h = size_at(0.24)
    box(0.225, h * 1.02 + 0.018, 0, 0.05, 0.02, 0.05, zip_col)
    box(0.27, h * 1.02 + 0.012, 0.012, 0.07, 0.01, 0.024, zip_col, (0, 14, -22), 0.003)


def straps(col, buckle):
    for x in (-0.66, 0.36, 0.64):
        rows = [around(x + dx, *size_at(x + dx), 0.012) for dx in (-0.026, 0.026)]
        slab(rows, 0.014, col)
        w, h = size_at(x)
        box(x, h * 0.93 + 0.012, -w * 0.52, 0.07, 0.016, 0.055, buckle, (-24, 0, 0), 0.004)
    for x in (-0.36, 0.09):   # carry handles
        for s in (-1, 1):
            path = [(x - 0.09, 0.15, s * 0.328), (x - 0.075, 0.12, s * 0.375), (x + 0.075, 0.12, s * 0.375), (x + 0.09, 0.15, s * 0.328)]
            soft(k.pipe(path, 0.013, col))


def tag(col):
    k.pipe([(0.88, 0.17, 0.05), (0.93, 0.13, 0.07), (0.95, 0.03, 0.08)], 0.004, "white")
    box(0.985, 0.012, 0.085, 0.13, 0.008, 0.075, col, (0, 20, 0), 0.003)
    box(0.99, 0.017, 0.087, 0.07, 0.004, 0.012, "iron", (0, 20, 0), 0.0)


def flap(side, cloth, zip_col, label):
    """side 1 = the back one ("Lid"), -1 = the front one ("LidF"). The parts it's made of."""
    before = len(k.parts)
    w, h = 0.33, 0.29
    xs = [OPEN[0], -0.25, -0.02, OPEN[1]]
    bump = [0.0, 0.006, 0.004, 0.0]
    line = [(HINGE_Z * w, HINGE_Y * h), (0.30 * w, h), (0.012, 1.02 * h)]
    rows = [[Vector((x, y + (b if j else 0.0), side * z)) for j, (z, y) in enumerate(line)] for x, b in zip(xs, bump)]
    slab(rows, 0.012, cloth)
    slab([[Vector((x, 1.02 * h + 0.007 + b, side * z)) for z in (0.001, 0.017)] for x, b in zip(xs, bump)], 0.012, zip_col)
    if side < 0:   # the paper label on the chest
        a = k.math.degrees(k.math.atan2(h * (1 - HINGE_Y), w * (HINGE_Z - 0.3)))
        z, y = 0.53 * w, (1 + HINGE_Y) / 2 * h + 0.008
        box(-0.27, y, -z, 0.17, 0.006, 0.09, label, (-a, 0, 0), 0.002)
        for i, (dz, long) in enumerate(((0.022, 0.13), (0.0, 0.10), (-0.022, 0.12))):
            t = k.math.radians(a)
            box(-0.27 - (0.13 - long) / 2, y + 0.004 + dz * k.math.sin(t), -z + dz * k.math.cos(t), long, 0.004, 0.009, "iron", (-a, 0, 0), 0)
    return k.parts[before:], Vector((0, HINGE_Y * h, side * HINGE_Z * w))


def one_material():
    """Every part's colour goes into its vertex colours, over one white speckled texture: a bag is 3 draw calls, not 19."""
    for o in k.parts:
        col = k.rgb(k.C[o.data.materials[0].name])
        for c in o.data.color_attributes["Col"].data:
            shade = c.color_srgb[0]
            c.color_srgb = (*(q * shade for q in col), 1)
        o.data.materials[0] = k.mat("speckle")   # (item_kit gives it a stronger speckle, for a cloth that size)
        o.data.materials[0].use_backface_culling = True


def join(obs, name):
    bpy.ops.object.select_all(action="DESELECT")
    for o in obs:
        o.select_set(True)
    bpy.context.view_layer.objects.active = obs[0]
    if len(obs) > 1:
        bpy.ops.object.join()
    obs[0].name = name
    obs[0].data.name = name
    return obs[0]


def make(look):
    cloth, web, zip_col, label = LOOKS[look]
    k.reset()
    shell(cloth)
    inside()
    zipper(zip_col)
    straps(web, zip_col)
    tag(label)
    fixed = k.parts[:]
    back, back_at = flap(1, cloth, zip_col, label)
    front, front_at = flap(-1, cloth, zip_col, label)
    tris = k.bake()
    one_material()
    join(fixed, "Bag")
    for obs, at, name in ((back, back_at, "Lid"), (front, front_at, "LidF")):
        ob = join(obs, name)
        at = k.CONV @ at
        ob.data.transform(Matrix.Translation(-(ob.matrix_world.inverted() @ at)))
        ob.location = at
    bpy.ops.export_scene.gltf(filepath=os.path.join(OUT, look + ".glb"), export_format="GLB", export_vertex_color="MATERIAL", export_yup=True)
    print(look, "tris", tris)


for one in LOOKS:
    make(one)
