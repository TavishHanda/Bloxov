"""Hitboxes that follow the drawing, for models that are already built (Riptide, 2026-12-22; owner: "hitboxes on ... every
model and material on all the maps ... as pixel perfect as possible"). The park collects its shapes while make_park.py draws
(park_shapes.py); this reads them back out of the finished .glb files instead, so no model has to be rebuilt:

    python3 art_source/scripts/fit_shapes.py [model ...]      then: python3 tools/gen_riptide.py, import, tools/nav_bake.gd

Every gray-box piece with a kind that isn't building structure (STRUCTURE) gets the triangles drawn in its box, made simpler
by park_shapes.simplify, and the answer goes to art_source/riptide_shapes.json:
- "solid": the drawing fills most of the box (tanks, wagons, boats): people, the AI and shots all meet the drawing.
- "open": you can see through it (shelves, rails, tables): shots and eyes meet the drawing, the box still stops people.
- A drawing that already fills its box to 6 cm keeps the box, and so does one that is only a flat face or two.

    python3 art_source/scripts/fit_shapes.py frontlines       then: python3 tools/gen_old_bloxov.py, import, tools/nav_bake.gd

does overhead() alone for Frontlines' buildings (their furniture is shaped by make_building.py): roof overhangs, canopies,
gables and beams that had no box, in art_source/frontlines_overhead.json.
"""
import json
import math
import os
import random
import re
import struct
import sys

import numpy as np

import park_shapes
from make_building import rot

ROOT = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "..")
PATH = os.path.join(ROOT, "art_source", "riptide_shapes.json")
FRONTLINES_PATH = os.path.join(ROOT, "art_source", "frontlines_overhead.json")
MODELS = ("south_port", "quay_front", "north_point", "harbor_plaza", "leviathan_hull", "below_decks", "site_zero", "bridge_tower")
# Walls, floors, roofs and the ground's own pieces: the gray box is the shape.
STRUCTURE = {
    "scaffold", "fire_stair", "bent_deck", "wreckage", "war_boom", "war_slab", "war_beam",
    "seawall", "fabshed", "workshop", "boathouse", "tshed", "weighbridge", "railshed", "signalbox", "laneshed", "sgarage",
    "sshed", "bargeoffice", "bosun", "headhouse", "grainstore", "slip_deck", "plate", "mole", "signalhut", "quay_wall",
    "gallery", "cannery", "nshed", "lh", "lh_ledge", "lh_floor", "lh_shaft", "lh_parapet", "lh_stair", "keeper", "lh_gallery", "lh_watch", "lh_roof", "bund", "tower", "customs", "canteen",
    "garage", "gatehouse", "road", "hull_curve", "deck_curve", "slip_hull", "boat_hull", "ocont_part", "wheelhouse",
}
GROW = 0.3          # how far a piece's drawing may stand out of its box
SOLID_FROM = 0.93   # the drawing stops this share of the lines through its box: solid all through
ROUND = {"engine", "cover7", "tank", "growth_tank", "pod_burst", "pod_crack", "pod_small", "pod_small_burst", "pod_small_dark", "duck", "tank_cap", "reel", "silo", "sub", "generator", "wagon", "canline", "cooker", "tank_lid", "boiler", "shaft"}
HEAD_ROOM = 2.1     # overhead() leaves out what hangs lower than this over a floor
THICK_GLASS = {"pod_crack", "pod_small_dark"}     # (Site Zero's dead tanks: without it you walked and shot through them)
SEE_MATS = ("glass", "water", "decal", "cloth", "rope", "cable", "wire", "chain")


def load(path, names):
    """A .glb's triangles (n, 3, 3), their normals (n, 3) and materials (names; `names`: atlas cell -> kit material)."""
    data = open(path, "rb").read()
    n = struct.unpack("<I", data[12:16])[0]
    g = json.loads(data[20:20 + n])
    blob = data[20 + n + 8:]

    def read(i):
        a = g["accessors"][i]
        v = g["bufferViews"][a["bufferView"]]
        k = {"VEC3": 3, "VEC2": 2, "SCALAR": 1}[a["type"]]
        at = v.get("byteOffset", 0) + a.get("byteOffset", 0)
        return np.frombuffer(blob, np.float32 if a["componentType"] == 5126 else np.uint32, a["count"] * k, at).reshape(-1, k)
    tris, normals, mats = [], [], []
    for node in g["nodes"]:
        if "mesh" not in node:
            continue
        move = np.array(node.get("translation", (0.0, 0.0, 0.0)))
        for p in g["meshes"][node["mesh"]]["primitives"]:
            ids = read(p["indices"]).ravel().reshape(-1, 3)
            tris.append(read(p["attributes"]["POSITION"])[ids].astype(float) + move)
            normals.append(read(p["attributes"]["NORMAL"])[ids[:, 0]].astype(float))
            name = g["materials"][p["material"]]["name"]
            if name in ("riptide_atlas", "kit_atlas") and "TEXCOORD_1" in p["attributes"]:
                cell = read(p["attributes"]["TEXCOORD_1"])[ids[:, 0]]
                mats += [names.get((round(float(u), 3), round(float(v), 3)), "?") for u, v in cell]
            else:
                mats += [name] * len(ids)
    return np.concatenate(tris), np.concatenate(normals), mats


def walked(row):
    """Ramps (drawn as steps, walked as a smooth slope) and decks: the box is what you and the AI walk on."""
    w = min(row["size"][0], row["size"][2])
    return w > 0.8 if row["pitch"] else w > 1.2 and row["size"][1] <= 0.5


def axes(row):
    return np.array([rot(v, row["yaw"], row["pitch"]) for v in ((1, 0, 0), (0, 1, 0), (0, 0, 1))])


def out_of(points, row):
    """How far points (..., 3) are outside the row's box (negative: inside)."""
    return (np.abs((points - np.array(row["pos"])) @ axes(row).T) - np.array(row["size"]) / 2).max(-1)


def share_stopped(t, row, rng, lines=300):
    """The share of random lines through the row's box that its drawing (triangles t) stops."""
    a, half = axes(row), np.array(row["size"]) / 2
    stopped = 0
    e1, e2 = t[:, 1] - t[:, 0], t[:, 2] - t[:, 0]
    for _ in range(lines):
        # (through a random spot in the box, level or a little up or down, as people look at it)
        p = np.array(row["pos"]) + (np.array([rng.uniform(-0.95, 0.95) for _ in range(3)]) * half) @ a
        yaw, up = rng.uniform(0, 2 * math.pi), rng.uniform(-0.35, 0.35)
        d = np.array((math.sin(yaw) * math.cos(up), math.sin(up), math.cos(yaw) * math.cos(up)))
        h = np.cross(d, e2)
        det = (e1 * h).sum(1)
        ok = np.abs(det) > 1e-9
        f = np.where(ok, 1.0 / np.where(ok, det, 1.0), 0.0)
        s = p - t[:, 0]
        u = f * (s * h).sum(1)
        q = np.cross(s, e1)
        v = f * (q @ d)
        stopped += bool((ok & (u >= 0) & (v >= 0) & (u + v <= 1)).any())
    return stopped / lines


# (0.41.43) A model's smallest part overhead that is worth a hitbox, metres: the cannery's signal flags, lamps, floats and
# corner boards on the north point are for looks and must not stop a shot.
LEAST = {"north_point": 1.2}


def overhead(rows, tris, normals, least=park_shapes.DETAIL):
    """What hangs over your head and has no box at all (beams, braces, pipes): its big parts, for shots. Nothing lower
    than HEAD_ROOM over a floor, so nobody's way gets narrower, and never a stair's drawn steps."""
    solid = [r for r in rows if r["solid"]]
    left = np.ones(len(tris), bool)
    lo, hi = tris.min(1), tris.max(1)
    for r in solid:                           # (within 12 cm of a box: the box does)
        gap = 0.4 if r["pitch"] else 0.12
        reach = np.abs(axes(r)).T @ (np.array(r["size"]) / 2) + gap
        near = np.flatnonzero(left & (lo >= np.array(r["pos"]) - reach).all(1) & (hi <= np.array(r["pos"]) + reach).all(1))
        left[near[out_of(tris[near], r).max(1) < gap]] = False
    tris, normals = tris[left], normals[left]
    if not len(tris):
        return tris
    group = {}                                # (parts: faces that share corners)
    parent = list(range(len(tris)))

    def find(i):
        while parent[i] != i:
            parent[i] = parent[parent[i]]
            i = parent[i]
        return i
    for i, t in enumerate(np.round(tris, 2)):
        for q in map(tuple, t):
            parent[find(i)] = find(group.setdefault(q, i))
    parts = {}
    for i in range(len(tris)):
        parts.setdefault(find(i), []).append(i)
    keep = []
    flat = [r for r in solid if abs(r["pitch"]) < 1.0 or r["size"][1] < 0.5]
    for ids in parts.values():
        p = tris[ids].reshape(-1, 3)
        low, a, b = p[:, 1].min(), p.min(0), p.max(0)
        if np.linalg.norm(b - a) < least or least > park_shapes.DETAIL and np.sort(b - a)[1] < 0.55:
            continue
        clear = True
        for r in flat:
            reach = np.abs(axes(r)).T @ (np.array(r["size"]) / 2)
            c = np.array(r["pos"])
            if (c[[0, 2]] - reach[[0, 2]] < b[[0, 2]]).all() and (c[[0, 2]] + reach[[0, 2]] > a[[0, 2]]).all() \
                    and low - HEAD_ROOM < c[1] + reach[1] < low + 0.05:
                clear = False
                break
        if clear:
            keep += ids
    if not keep:
        return tris[:0]
    return park_shapes.simplify([(list(map(tuple, tris[k])), tuple(normals[k])) for k in keep], True, park_shapes.DETAIL)


def sandbags(t, row):
    """A sandbag wall (riptide_war.py bags, laid along its z) as a few plain boxes instead of sack by sack: the full
    courses, and each run of sacks left on the top one."""
    half, course = np.array(row["size"]) / 2, 1.0 / max(2, round(row["size"][1] / 0.22))
    local = (t - np.array(row["pos"])) @ axes(row).T
    lip = half[1] * (1 - 2 * course)                        # (the height of the full courses)
    up = local[local[:, :, 1].min(1) > lip - 0.02]
    spans = sorted((float(q[:, 2].min()), float(q[:, 2].max())) for q in up if np.ptp(q[:, 1]) > 0.1)
    runs = []
    for a, b in spans:
        if runs and a < runs[-1][1] + 0.12:
            runs[-1][1] = max(runs[-1][1], b)
        else:
            runs.append([a, b])
    x = half[0] - 0.04
    out = []
    for y0, y1, z0, z1 in [(-half[1], lip, -half[2], half[2])] + [(lip, half[1] - 0.02, a, b) for a, b in runs]:
        c = [np.array((sx * x, y, z)) for z in (z0, z1) for y in (y0, y1) for sx in (-1, 1)]
        for q in ((0, 1, 3, 2), (5, 4, 6, 7), (4, 0, 2, 6), (1, 5, 7, 3), (2, 3, 7, 6), (0, 4, 5, 1)):
            p = [c[k] for k in q]
            n = np.cross(p[1] - p[0], p[2] - p[0])
            if n @ (sum(p) / 4 - np.array((0, (y0 + y1) / 2, (z0 + z1) / 2))) < 0:
                p.reverse()
            out += [(p[0], p[1], p[2]), (p[0], p[2], p[3])]
    return np.array(out) @ axes(row) + np.array(row["pos"])


def fit(name, cells):
    with open(os.path.join(ROOT, "art_source", "buildings", name + ".json")) as f:
        rows = json.load(f)["boxes"]
    tris, normals, mats = load(os.path.join(ROOT, "assets", "models", "buildings", name + ".glb"), cells)
    keep = np.array([not any(w in m for w in SEE_MATS) for m in mats])
    for r in rows:                            # (a tank's own glass is thick: it stops people and shots)
        if r["kind"] in THICK_GLASS:
            keep |= np.array(["glass" in m for m in mats]) & (out_of(tris, r).max(1) < 0.05)
    tris, normals = tris[keep], normals[keep]
    lo, hi = tris.min(1), tris.max(1)
    for r in rows:                            # (the ship's rails, engines and ballast tanks are plain "rust" boxes)
        if not r["kind"] and r["colour"] == "rust":
            # (the big ones, hitbox sweep 2026-12-23: as "open" their boxes stopped people up to 0.7 m off the drawing)
            r["fit"] = "engine" if min(r["size"]) > 2.0 else "rust"
        elif r["kind"] and r["kind"] not in STRUCTURE and not walked(r):
            r["fit"] = r["kind"]
    fitted = [i for i, r in enumerate(rows) if r["solid"] and r.get("fit")]
    # one round thing made of boxes turned about the same middle (the fish oil tanks): the first box carries its drawing
    first = {}
    for i in fitted:
        first.setdefault((rows[i]["fit"], *rows[i]["pos"]), i)
    lead = {i: first[(rows[i]["fit"], *rows[i]["pos"])] for i in fitted}
    owner, room = np.full(len(tris), -1), np.full(len(tris), 1e9)
    others = [r for i, r in enumerate(rows) if r["solid"] and i not in set(fitted)]
    for i in fitted:                          # (each triangle goes to the box it fits best, then the smallest)
        r = rows[i]
        reach = np.abs(axes(r)).T @ (np.array(r["size"]) / 2) + GROW
        near = np.flatnonzero((lo >= np.array(r["pos"]) - reach).all(1) & (hi <= np.array(r["pos"]) + reach).all(1))
        if not len(near):
            continue
        joined = [rows[k] for k in fitted if lead[k] == lead[i]]
        out = np.maximum(np.min([out_of(tris[near], k) for k in joined], axis=0).max(1), 0.02)
        size = out * 1000.0 + float(np.prod(r["size"])) * 0.001
        better = (out <= GROW) & (size < room[near])
        owner[near[better]] = lead[i]
        room[near[better]] = size[better]
    for r in others:                          # (a wall's or a floor's own face isn't the furniture's)
        reach = np.abs(axes(r)).T @ (np.array(r["size"]) / 2) + 0.03
        near = np.flatnonzero((owner >= 0) & (lo >= np.array(r["pos"]) - reach).all(1) & (hi <= np.array(r["pos"]) + reach).all(1))
        owner[near[out_of(tris[near], r).max(1) < 0.03]] = -1
    shapes, told = {}, {}
    rng = random.Random(name)
    for i in fitted:
        r = rows[i]
        if lead[i] != i:
            if park_shapes.key(rows[lead[i]]) in shapes:
                shapes[park_shapes.key(r)] = {"how": "solid", "mesh": [[], []]}
            continue
        joined = sum(1 for v in lead.values() if v == i) > 1
        mine = np.flatnonzero(owner == i)
        note = told.setdefault(r["fit"], {"box": 0, "solid": 0, "open": 0, "tris": 0, "stops": []})
        if len(mine) < 6:
            note["box"] += 1
            continue
        share = share_stopped(tris[mine], r, rng)
        how = "solid" if share >= SOLID_FROM or r["fit"] in ROUND or joined else "open"
        if r["fit"] == "war_bags":
            t = sandbags(tris[mine], r)
        else:
            t = park_shapes.simplify([(list(map(tuple, tris[k])), tuple(normals[k])) for k in mine], how == "solid")
        note["stops"].append(share)
        if len(t) < 4 or share < 0.05 or (not joined and park_shapes._like_box(t, r)):
            note["box"] += 1
            continue
        note[how] += 1
        note["tris"] += len(t)
        shapes[park_shapes.key(r)] = {"how": how, "mesh": park_shapes._pack(t, r["pos"])}
    t = overhead(rows, tris[owner < 0], normals[owner < 0], LEAST.get(name, park_shapes.DETAIL))
    if len(t):
        shapes["overhead"] = {"how": "solid", "mesh": park_shapes._pack(t, (0.0, 0.0, 0.0))}
        print("  overhead: %d triangles" % len(t))
    for kind, n in sorted(told.items(), key=lambda kv: -kv[1]["tris"]):
        print("  %-14s box %3d  solid %3d  open %3d  %5d triangles  stops %s" % (
            kind, n["box"], n["solid"], n["open"], n["tris"], "%.2f-%.2f" % (min(n["stops"]), max(n["stops"])) if n["stops"] else "-"))
    return shapes


def save(done):
    data = json.load(open(PATH)) if os.path.exists(PATH) else {}
    data.update(done)
    with open(PATH, "w") as f:
        f.write("{\n" + ",\n".join(json.dumps(m) + ": {\n" + ",\n".join(
            json.dumps(k) + ": " + json.dumps(v, separators=(",", ":")) for k, v in sorted(data[m].items())) + "\n}"
            for m in sorted(data)) + "\n}\n")


def frontlines():
    """overhead() of every building on Frontlines (points and indices, in the model's frame)."""
    from make_building import kit_atlas
    kit = {(round(u, 3), round(v, 3)): n for n, (u, v) in kit_atlas().items()}
    with open(os.path.join(ROOT, "scenes", "maps", "old_bloxov.tscn")) as f:
        names = sorted(set(re.findall(r"models/buildings/(\w+)\.glb", f.read())))
    found = {}
    for name in names:
        path = os.path.join(ROOT, "art_source", "buildings", name + ".json")
        if not os.path.exists(path):
            continue
        with open(path) as f:
            rows = json.load(f)["boxes"]
        rows.append({"pos": [0, -0.5, 0], "size": [400, 1, 400], "yaw": 0, "pitch": 0, "solid": True})   # (the ground)
        tris, normals, mats = load(os.path.join(ROOT, "assets", "models", "buildings", name + ".glb"), kit)
        keep = np.array([not any(w in m for w in SEE_MATS) for m in mats])
        t = overhead(rows, tris[keep], normals[keep])
        if len(t):
            found[name] = park_shapes._pack(t, (0.0, 0.0, 0.0))
        print("%-18s %d triangles" % (name, len(t)))
    with open(FRONTLINES_PATH, "w") as f:
        f.write("{\n" + ",\n".join(json.dumps(k) + ": " + json.dumps(v, separators=(",", ":"))
                                   for k, v in sorted(found.items())) + "\n}\n")


if __name__ == "__main__":
    if sys.argv[1:] == ["frontlines"]:
        frontlines()
        sys.exit()
    from make_riptide import riptide_atlas
    kit = {(round(u, 3), round(v, 3)): n for n, (u, v) in riptide_atlas().items()}
    found = {}
    for model in sys.argv[1:] or MODELS:
        print(model)
        found[model] = fit(model, kit)
        print("  = %d triangles" % sum(len(s["mesh"][1]) // 3 for s in found[model].values()))
    save(found)
