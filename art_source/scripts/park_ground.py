"""The park's ground (map 3, art step 1): its paving, footpaths, asphalt, overgrown lawns and the floors inside the
ground-floor rooms, all drawn by one shader on the map's own ground (BoxMap terrain), so nothing lies over it to
flicker.

tools/gen_park.py writes art_source/buildings/park_ground.json: the footpaths (lines and widths), the Hub's round
plaza, the flat paint (plazas, car parks, the go-kart track, the mini golf lawn: their gray boxes are hidden once
the mask exists), the buildings' footprints and the ground-floor rooms. This script turns them into
assets/textures/park_ground_mask.png (2 px/m; each channel a signed distance to an edge, 0.5 on the edge, so the
shader's linear filtering draws smooth, exact edges): R footpath, G asphalt, B lawn, A floor inside. The shader
(assets/shaders/park_ground.gdshader) picks the park kit's texture from the atlas by it, with a kerb line along the
paths' edges and silt under the lake. assets/materials/park_ground.tres holds which atlas cells (written here).

    python3 art_source/scripts/make_park.py ground
"""
import json
import math
import os

import numpy as np

import park_kit as K
import park_themes as T      # (registers the themed ground and room textures in the kit)
import make_building as mb

ROOT = mb.ROOT
SRC = os.path.join(ROOT, "art_source", "buildings", "park_ground.json")
MASK = os.path.join(ROOT, "assets", "textures", "park_ground_mask.png")
LOOKUP = os.path.join(ROOT, "assets", "textures", "park_ground_cells.png")
MATERIAL = os.path.join(ROOT, "assets", "materials", "park_ground.tres")
PX = 2              # mask pixels a metre
RANGE = 4.0         # metres of distance across the channel's 0..1
LAWN_MARGIN = 3.0   # open ground this far from any path, building or plaza is overgrown lawn
# Where the open ground can be lawn (Godot x0, z0, x1, z1): inside the rides' part of the park, not the yards
# under the highway, the lake walk, the Backlot or the car parks.
LAWN_AREA = (-150.0, -153.0, 138.0, 138.0)
YARDS = [(-180.0, -180.0, 180.0, -153.0),     # the staff yard under the highway
         (64.0, -152.0, 148.0, -72.0),        # the Backlot inside its fence
         (148.0, -152.0, 180.0, -70.0)]       # the staff car park east of it
NO_LAWN = [(60.0, -152.0, 180.0, -70.0), (138.0, -180.0, 180.0, 180.0)]


def sd_rect(px, pz, r):
    cx, cz = (r[0] + r[2]) / 2, (r[1] + r[3]) / 2
    hx, hz = abs(r[2] - r[0]) / 2, abs(r[3] - r[1]) / 2
    dx, dz = np.abs(px - cx) - hx, np.abs(pz - cz) - hz
    out = np.sqrt(np.maximum(dx, 0) ** 2 + np.maximum(dz, 0) ** 2)
    return out + np.minimum(np.maximum(dx, dz), 0)


def sd_seg(px, pz, a, b, w):
    ax, az = a
    bx, bz = b
    dx, dz = bx - ax, bz - az
    L2 = dx * dx + dz * dz
    t = np.clip(((px - ax) * dx + (pz - az) * dz) / (L2 or 1.0), 0.0, 1.0)
    return np.hypot(px - (ax + dx * t), pz - (az + dz * t)) - w / 2


def sd_turned_rect(px, pz, c, sx, sz, yaw):
    a = np.radians(yaw)
    lx = (px - c[0]) * np.cos(a) - (pz - c[2]) * np.sin(a)
    lz = (px - c[0]) * np.sin(a) + (pz - c[2]) * np.cos(a)
    return sd_rect(lx, lz, (-sx / 2, -sz / 2, sx / 2, sz / 2))


def channel(sd):
    return np.clip(np.round((0.5 - sd / RANGE) * 255.0), 0, 255).astype(np.uint8)


def write_lookup(g, cells, size, n):
    """The ground's cell lookup (touch-up 2026-12-19; same 2 px/m grid as the mask, read texel by texel): which atlas
    cell each spot draws, as cx + 16 * cy (255: the material's own). Outside: R the path, G its second painting, B
    the open paving, by land (park_themes.land); inside a ground-floor room: R = G = B its floor
    (park_themes.ROOM_LOOKS)."""
    def code(name):
        if not name:
            return 255
        x, y = cells[name]
        return int(round(x * 8)) + 16 * int(round(y * 8))
    out = np.full((n, n, 4), 255, dtype=np.uint8)
    lands = {}
    for k in range(n):                      # rows: z (north first)
        z = -size / 2 + (k + 0.5) / PX
        for i in range(n):
            x = -size / 2 + (i + 0.5) / PX
            name = T.land_name(x + size / 2, z + size / 2)
            if name not in lands:
                lands[name] = [code(t) for t in T.LANDS[name]]
            out[k, i, :3] = lands[name]
    for grow in (0.6, 0.0):                 # (grown first, so the gaps under walls take a neighbour's floor)
        for r in g["rooms"]:
            floor = T.room_look(r[4] if len(r) > 4 else "")[0]
            c = code(floor)
            i0 = max(0, int(math.floor((r[0] - grow + size / 2) * PX + 0.5)))
            i1 = min(n, int(math.floor((r[2] + grow + size / 2) * PX + 0.5)))
            k0 = max(0, int(math.floor((r[1] - grow + size / 2) * PX + 0.5)))
            k1 = min(n, int(math.floor((r[3] + grow + size / 2) * PX + 0.5)))
            out[k0:k1, i0:i1, :3] = c
    rows = [list(map(list, row)) for row in out[::-1]]
    mb.write_png(LOOKUP, n, n, rows)
    imp = LOOKUP + ".import"
    if not os.path.exists(imp):
        with open(imp, "w") as f:
            f.write('[remap]\n\nimporter="texture"\ntype="CompressedTexture2D"\n\n[params]\n\ncompress/mode=0\n'
                    'mipmaps/generate=false\nprocess/fix_alpha_border=false\nprocess/premult_alpha=false\n'
                    'detect_3d/compress_to=0\n')


def build():
    g = json.load(open(SRC))
    size = g["size"]
    n = int(size * PX)
    coords = -size / 2 + (np.arange(n) + 0.5) / PX
    px, pz = np.meshgrid(coords, coords)            # rows: z (north first), columns: x
    big = np.full(px.shape, 1e3)
    path = big.copy()
    for p in g["paths"]:
        for a, b in zip(p["points"], p["points"][1:]):
            path = np.minimum(path, sd_seg(px, pz, a, b, p["width"]))
    for x, z, r in g["plazas"]:
        path = np.minimum(path, np.hypot(px - x, pz - z) - r)
    tar, lawn, paint_all = big.copy(), big.copy(), big.copy()
    for r in g["paint"]:
        c, s = r["pos"], r["size"]
        d = sd_turned_rect(px, pz, c, s[0], s[2], r["yaw"]) if r["yaw"] else \
            sd_rect(px, pz, (c[0] - s[0] / 2, c[2] - s[2] / 2, c[0] + s[0] / 2, c[2] + s[2] / 2))
        paint_all = np.minimum(paint_all, d)
        if r["colour"] == "path":
            path = np.minimum(path, d)
        elif r["colour"] == "asphalt":
            tar = np.minimum(tar, d)
        elif r["colour"] == "lawn":
            lawn = np.minimum(lawn, d)
    for r in YARDS:
        tar = np.minimum(tar, sd_rect(px, pz, r))
    feat = np.minimum(np.minimum(path, paint_all), tar)
    for f in g["footprints"]:
        feat = np.minimum(feat, sd_rect(px, pz, f))
    open_lawn = np.maximum(LAWN_MARGIN - feat, sd_rect(px, pz, LAWN_AREA))
    for r in NO_LAWN:
        open_lawn = np.maximum(open_lawn, -sd_rect(px, pz, r))
    lawn = np.minimum(lawn, open_lawn)
    inside = big.copy()
    for r in g["rooms"]:
        inside = np.minimum(inside, sd_rect(px, pz, r))
    rgba = np.stack([channel(path), channel(tar), channel(lawn), channel(inside)], axis=-1)
    rows = [list(map(list, row)) for row in rgba[::-1]]          # write_png wants rows bottom-first
    mb.write_png(MASK, n, n, rows)
    imp = MASK + ".import"
    if not os.path.exists(imp):
        with open(imp, "w") as f:
            f.write('[remap]\n\nimporter="texture"\ntype="CompressedTexture2D"\n\n[params]\n\ncompress/mode=0\n'
                    'mipmaps/generate=false\nprocess/fix_alpha_border=false\nprocess/premult_alpha=false\n'
                    'detect_3d/compress_to=0\n')
    cells = K.park_atlas()
    write_lookup(g, cells, size, n)

    def v(name):
        x, y = cells[name]
        return "Vector2(%g, %g)" % (x, y)
    params = {"c_paving": "pk_paving", "c_paving_b": "pk_paving_b", "c_path": "pk_path", "c_path_b": "pk_path_b",
              "c_asphalt": "pk_asphalt", "c_asphalt_b": "pk_asphalt_b", "c_lawn": "pk_lawn", "c_lawn_b": "pk_lawn_b",
              "c_floor": "pk_conc_floor", "c_mud": "pk_mud"}
    lines = ['[gd_resource type="ShaderMaterial" load_steps=5 format=3]', "",
             '[ext_resource type="Shader" path="res://assets/shaders/park_ground.gdshader" id="1_shader"]',
             '[ext_resource type="Texture2D" path="res://assets/textures/park_atlas.png" id="2_atlas"]',
             '[ext_resource type="Texture2D" path="res://assets/textures/park_ground_mask.png" id="3_mask"]',
             '[ext_resource type="Texture2D" path="res://assets/textures/park_ground_cells.png" id="4_cells"]', "",
             "[resource]", 'resource_name = "park_ground"', "render_priority = 0", 'shader = ExtResource("1_shader")',
             'shader_parameter/atlas = ExtResource("2_atlas")', 'shader_parameter/mask = ExtResource("3_mask")',
             'shader_parameter/cells = ExtResource("4_cells")',
             "shader_parameter/map_size = %g" % size, "shader_parameter/mask_range = %g" % RANGE]
    lines += ["shader_parameter/%s = %s" % (k, v(name)) for k, name in params.items()]
    with open(MATERIAL, "w") as f:
        f.write("\n".join(lines) + "\n")
    print("park ground ->", os.path.relpath(MASK, ROOT), os.path.relpath(MATERIAL, ROOT))
