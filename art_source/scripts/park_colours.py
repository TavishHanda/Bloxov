"""The park's roofs and block walls, building by building (0.41.43, owner: "add a little bit more variety ... to like some
places where the color scheme is like too similar"): from the rides and the towers every flat roof was the same grey
felt. Now each building has one of a few, chosen by its land and its place, and its bare block walls lean a little warmer
or cooler than its neighbour's. Kit cells for three new roofs; the rest are tints in the vertex colours (no texture, no
draw call). make_park.py calls `paint` before the light bake and make_building.tint after it.
"""
import math
import zlib

import make_building as mb
import park_kit as K
from park_kit import Canvas, C, shade


def felt(base, moss):
    def paint(rng):
        """Mineral felt in 1 m strips, tarred laps, a few patches."""
        c = Canvas(64, 64, C(base))
        c.noise(0, 0, 64, 64, [shade(base, 0.9), shade(base, 1.1)], 0.28, rng)
        for x in range(0, 64, 16):
            for y in range(64):
                c.put(x, y, shade(base, 0.68))
                c.put(x + 1, y, shade(base, 0.84))
        for _ in range(3):
            x, y = rng.randrange(54), rng.randrange(54)
            c.rect(x, y, x + rng.randrange(5, 9), y + rng.randrange(5, 9), shade(base, 0.76))
        c.blotch([C(moss), shade(base, 0.86)], 8, rng, size=(2, 6))
        return c
    return paint


def gravel(rng):
    """Pale chippings on tar."""
    base = "8a8272"
    c = Canvas(64, 64, C(base))
    c.noise(0, 0, 64, 64, [shade(base, 0.88), shade(base, 1.1), C("7b776d")], 0.4, rng)
    c.blotch([shade(base, 0.84), C("6d6a60")], 9, rng, size=(3, 8))
    return c


K.KIT.update({"pk_roof_green": felt("5d6a58", "4e5a3a"), "pk_roof_clay": felt("7d5a49", "5d5a3e"), "pk_roof_gravel": gravel})

FLAT = ("pk_roof_tar", "pk_roof_gravel", "pk_roof_green", "pk_roof_clay")
LANDS = {                       # a land's own mix
    "park_hotel": ("pk_roof_clay", "pk_roof_gravel"), "park_backlot": ("pk_roof_gravel", "pk_roof_green", "pk_roof_tar", "pk_roof_clay"),
    "park_frontier": ("pk_roof_clay", "pk_roof_tar", "pk_roof_gravel"),
    "park_west": ("pk_roof_tar@slate", "pk_roof_green", "pk_roof_tar"), "park_splash": ("pk_roof_gravel", "pk_roof_green@cool"),
}
SHEET = ("pk_roof_corr", "pk_roof_corr@green", "pk_roof_corr@blue", "pk_roof_corr@rusty", "pk_roof_corr@sand")
BLOCK = ("", "@warm", "@cool", "@sage", "@rose")
mb.TINTS.setdefault("rusty", (0.80, 0.60, 0.50))


def buildings(rows):
    """The roofs, those that touch at the same height joined into one building: [(number, [(cx, cz, half x, half z, sin,
    cos, top)])]."""
    flat = [r for r in rows if r.get("kind") in ("roof", "shop_roof", "kiosk_roof", "shed_roof") and not r["pitch"]]
    group = list(range(len(flat)))

    def root(i):
        while group[i] != i:
            i = group[i]
        return i
    for i, a in enumerate(flat):
        for j in range(i):
            b = flat[j]
            if a["yaw"] % 90 or b["yaw"] % 90 or a["kind"] != b["kind"]:
                continue
            if all(abs(a["pos"][k] - b["pos"][k]) <= (a["size"][k] + b["size"][k]) / 2 + 0.3 for k in (0, 2)):
                group[root(i)] = root(j)
    out = {}
    for i, r in enumerate(flat):
        t = math.radians(r["yaw"])
        out.setdefault(root(i), []).append((r["pos"][0], r["pos"][2], r["size"][0] / 2 + 0.35, r["size"][2] / 2 + 0.35,
                                            math.sin(t), math.cos(t), r["pos"][1] + r["size"][1] / 2))
    return [(zlib.crc32(b"%d %d" % (round(v[0][0]), round(v[0][1]))) >> 3, v) for v in out.values()]


def paint(b, m, name):
    """Gives the roofs and the block walls in the builder their building's colours."""
    if name.startswith("park_outside"):
        return
    homes = buildings(m.data["boxes"])
    for i, face in enumerate(b.faces):
        base = b.mat_names[b.mats[i]]
        roof = base in ("pk_roof_tar", "pk_roof_corr") and b.normals[i][1] > 0.7
        if not roof and not base.startswith("pk_block_"):
            continue
        p = [sum(b.verts[q][k] for q in face) / len(face) for k in range(3)]
        best = None
        for seed, tops in homes:
            for cx, cz, hx, hz, s, c, top in tops:
                dx, dz = p[0] - cx, p[2] - cz
                if abs(dx * c - dz * s) > hx or abs(dx * s + dz * c) > hz:
                    continue
                if (abs(p[1] - top) < 0.5 if roof else p[1] < top + 1.6) and (best is None or hx * hz < best[0]):
                    best = (hx * hz, seed)
        if best is None:
            continue
        if roof:
            mix = SHEET if base == "pk_roof_corr" else LANDS.get(name, FLAT)
            b.mats[i] = b.mat_index(mix[best[1] % len(mix)])
        else:
            b.mats[i] = b.mat_index(base + BLOCK[best[1] // 7 % len(BLOCK)])
