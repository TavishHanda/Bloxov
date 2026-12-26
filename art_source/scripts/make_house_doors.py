"""Bloxov house doors: the leaves scripts/door.gd hangs in the houses' inner doorways, and the frame round them.

Run: python3 art_source/scripts/make_house_doors.py
Writes assets/models/props/door_<look>.glb (a 0.98 x 1.98 m leaf centred on the origin, its knob on +x: door.gd
stretches it to the doorway) and assets/models/props/doorframe_<look>.glb (for a 2 x 2.4 m doorway in a 0.2 m wall,
origin on the floor in its middle).
Looks (owner's pick, 2026-12-26): house_oak (the hill and old-town houses), house_green (the farmhouse).
Each look is one 64 x 64 picture (so one draw call), 26.7 px a metre like the walls' own pixels: columns 0-26 one face of
the leaf, 28-54 the other face (worn differently), 56-63 plain wood for the frame and the edges.
"""
import math
import os
import random
import sys

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import make_building as mb  # noqa: E402
from make_building import Builder, Canvas, Texture  # noqa: E402

LW, LH = 0.98, 1.98          # the leaf model
PW, PH = 27, 64              # ... in pixels
DOOR_W, DOOR_H, WALL = 2.0, 2.4, 0.2
PPM = PH / DOOR_H            # pixels a metre on the stretched leaf
STILE = 4

# Each finish: base, light (edges that catch the light), dark (the shadow side), deep (gaps), chip (what's under it).
PALETTE = {
    "hd_oak": "7a4f2d", "hd_oak_l": "97683f", "hd_oak_d": "5c3a20", "hd_oak_x": "2f1c10",
    "hd_sage": "6f7f62", "hd_sage_l": "8b9b7c", "hd_sage_d": "55644a", "hd_sage_x": "333c2d",
    "hd_brass": "9a7b3c", "hd_brass_l": "bd9c55",
}
for _tone in ("hd_oak", "hd_sage"):      # the grain's own two tones, close to the board's
    for _end, _to in (("_g", "_d"), ("_h", "_l")):
        _a, _b = PALETTE[_tone], PALETTE[_tone + _to]
        PALETTE[_tone + _end] = "".join(f"{round(int(_a[i:i + 2], 16) * 0.6 + int(_b[i:i + 2], 16) * 0.4):02x}" for i in (0, 2, 4))
mb.PALETTE.update(PALETTE)
# The rooms' walls carry baked light (bake_light.py: about half inside a house, brighter along the floor). A door is its
# own model and stood out bright orange against them, so its picture is painted in that light: (floor, 1 m up and over).
ROOM_LIGHT = (0.9, 0.72)


def lit(c):
    """The picture in the room's light: brightest at the floor, falling to the wall's level a metre up."""
    for y in range(c.h):
        t = min(1.0, y / PPM / 1.0)
        k = round(ROOM_LIGHT[0] + (ROOM_LIGHT[1] - ROOM_LIGHT[0]) * t, 2)
        for x in range(c.w):
            name = c.px[y][x]
            shaded = f"{name}*{k}"
            if shaded not in mb.PALETTE:
                h = mb.PALETTE[name]
                mb.PALETTE[shaded] = "".join(f"{round(int(h[i:i + 2], 16) * k):02x}" for i in (0, 2, 4))
            c.px[y][x] = shaded
    return c


def grain(c, x0, y0, x1, y1, tone, rng, flat=False, paint=False):
    """Wood along the board: short streaks a shade lighter or darker (`flat`: along x). Paint shows far less of it."""
    c.rect(x0, y0, x1, y1, tone)
    area = (x1 - x0) * (y1 - y0)
    for _ in range(max(1, int(area / (60 if paint else 15)))):
        x, y, n = rng.randrange(x0, x1), rng.randrange(y0, y1), rng.randrange(5, 14)
        col = tone + rng.choice(("_g", "_g", "_h"))
        for k in range(n):
            a, b = (x + k, y) if flat else (x, y + k)
            if x0 <= a < x1 and y0 <= b < y1:
                c.put(a, b, col)


def panel(c, x0, y0, x1, y1, tone, rng, paint, flat=False):
    """A sunk panel with a raised middle: the moulding's top and left in shadow, its foot and right catching light,
    and the other way round on the raised middle."""
    c.rect(x0, y0, x1, y1, tone + "_d")
    c.rect(x0, y1 - 1, x1, y1, tone + "_x")
    c.rect(x0, y0, x0 + 1, y1, tone + "_x")
    c.rect(x0 + 1, y0, x1, y0 + 1, tone + "_l")
    grain(c, x0 + 2, y0 + 2, x1 - 1, y1 - 2, tone, rng, flat, paint)
    c.rect(x0 + 2, y1 - 3, x1 - 1, y1 - 2, tone + "_l")
    c.rect(x0 + 2, y0 + 2, x1 - 1, y0 + 3, tone + "_d")


def wear(c, ox, rng, tone, paint, chip="hd_oak"):
    """Years of use: paint knocked off the edges and round the knob, scuffs along the foot."""
    def knock(x, y, n):
        for _ in range(n):
            if ox <= x < ox + PW and 0 <= y < PH:
                c.put(x, y, chip if paint else tone + "_d")
            x, y = x + rng.choice((-1, 0, 0, 1)), y + rng.choice((-1, 0, 1, 1))
    if paint:
        for _ in range(4):
            knock(ox + rng.choice((0, 0, PW - 1, PW - 1, PW - 2)), rng.randrange(PH), rng.randrange(1, 5))
        for _ in range(5):
            knock(ox + rng.randrange(PW), rng.randrange(0, 5), rng.randrange(2, 5))
        knock(ox + rng.randrange(PW), rng.randrange(PH), 3)
    for _ in range(9):
        x, y = ox + rng.randrange(PW - 4), rng.randrange(0, 7)
        c.rect(x, y, x + rng.randrange(1, 4), y + 1, tone + "_d")


def face(c, ox, tone, panels, rails, rng, paint):
    """One face of a panelled leaf. panels: (x0, y0, x1, y1) in leaf pixels; rails: the rows (y0, y1) between them."""
    grain(c, ox, 0, ox + PW, PH, tone, rng, False, paint)
    for y0, y1 in rails:
        grain(c, ox + STILE, y0, ox + PW - STILE, y1, tone, rng, True, paint)
        for x in (ox + STILE, ox + PW - STILE - 1):             # where the rail meets the stile
            c.rect(x, y0, x + 1, y1, tone + "_d")
    c.rect(ox, PH - 1, ox + PW, PH, tone + "_l")
    for x0, y0, x1, y1 in panels:
        panel(c, ox + x0, y0, ox + x1, y1, tone, rng, paint, x1 - x0 > y1 - y0)
    wear(c, ox, rng, tone, paint)


def sheet(tone, panels, rails, paint):
    def draw(rng):
        c = Canvas(64, 64, tone)
        for ox in (0, 28):
            face(c, ox, tone, panels, rails, rng, paint)
        grain(c, 56, 0, 64, 64, tone, rng, False, paint)
        c.rect(63, 0, 64, 64, tone + "_l")
        c.rect(56, 0, 57, 64, tone + "_d")
        if paint:
            for y in (6, 27):                                    # (low down: the boards overhead use the upper rows)
                c.rect(57, y, 58, y + 3, "hd_oak")
                c.put(58, y + 1, "hd_oak")
        # metal swatches, in the gap columns
        for y, col in ((0, "hd_brass"), (4, "hd_brass_l")):
            c.rect(27, y, 28, y + 4, col)
            c.rect(55, y, 56, y + 4, col)
        return lit(c)
    return draw


# ------------------------------------------------------------------------------------------------ the shapes
def px(x, y):
    """Leaf metres -> pixels."""
    return (x / LW + 0.5) * PW, (y / LH + 0.5) * PH


def leaf_style(n, m, q):
    """A face shows the part of the picture it lies on; an edge face shows the plain wood."""
    if abs(n[2]) > 0.7:
        ox = 0 if n[2] > 0 else 28
        # (seen from behind the leaf runs the other way: mirrored, so the knob side is the knob side on both)
        return "sheet", lambda pts, _n: [((ox + px(p[0], p[1])[0]) / 64, px(p[0], p[1])[1] / 64) for p in pts]
    return "sheet", lambda pts, _n: [((58 + (p[2] + 0.03) * PPM) / 64, px(p[0], p[1])[1] / 64) if abs(n[0]) > 0.7
                                    else ((58 + (p[2] + 0.03) * PPM) / 64, (p[0] + 0.5) * PPM / 64) for p in pts]


def swatch(row):
    return lambda n, m, q: ("sheet", lambda pts, _n: [(27.5 / 64, (row * 4 + 2) / 64)] * len(pts))


BRASS, BRASS_L = swatch(0), swatch(1)


def pbox(b, x0, y0, x1, y1, z0, z1, style=leaf_style):
    """A box over leaf pixels, on both sides of the leaf when z0 > 0."""
    a0, a1 = (x0 / PW - 0.5) * LW, (x1 / PW - 0.5) * LW
    c0, c1 = (y0 / PH - 0.5) * LH, (y1 / PH - 0.5) * LH
    for s in ((1, -1) if z0 > 0 else (1,)):
        z = (z0 + z1) / 2 * s
        b.box(((a0 + a1) / 2, (c0 + c1) / 2, z), (a1 - a0, c1 - c0, z1 - z0), style=style)


def knob(b, y=27.0):
    pbox(b, 23.4, y - 3.0, 25.2, y + 2.4, 0.025, 0.031, BRASS)          # the plate
    pbox(b, 23.9, y - 0.2, 24.7, y + 0.6, 0.031, 0.055, BRASS)          # the neck
    pbox(b, 23.4, y - 0.8, 25.2, y + 1.2, 0.055, 0.085, BRASS_L)        # the knob


def panelled(panels, rails, ky=27.0):
    def make(b):
        for x0, x1 in ((0, STILE), (PW - STILE, PW)):
            pbox(b, x0, 0, x1, PH, -0.025, 0.025)
        for y0, y1 in rails:
            pbox(b, STILE, y0, PW - STILE, y1, -0.025, 0.025)
        rows = sorted({(p[1], p[3]) for p in panels})
        for y0, y1 in rows:
            row = sorted(p for p in panels if (p[1], p[3]) == (y0, y1))
            for left, right in zip(row, row[1:]):                        # the uprights between panels
                pbox(b, left[2], y0, right[0], y1, -0.025, 0.025)
        for x0, y0, x1, y1 in panels:
            pbox(b, x0, y0, x1, y1, -0.008, 0.008)
            pbox(b, x0 + 2, y0 + 2, x1 - 1, y1 - 2, 0.008, 0.018)        # the raised middle
        knob(b, ky)
    return make


# The frame: boards on the wall round the doorway on both sides, a lintel board with a cap on it, a lining inside.
def frame(board=0.1, head=0.15, cap=0.05, out=0.03):
    def make(b):
        hw, zf = DOOR_W / 2, WALL / 2

        def put(x0, y0, x1, y1, z0, z1, flat):
            def style(n, m, q):
                def uv(pts, _n):
                    return [((57.2 + ((p[1] - y0) if flat else (p[0] - x0) if abs(n[2]) > 0.7 else (p[2] - z0)) * PPM * 0.98)
                             / 64, ((2.4 - 1.2 + abs(p[0])) if flat else p[1]) * PPM / 64) for p in pts]
                return "sheet", uv
            # (a board overhead is two mirrored halves: the picture's upper rows, clear of the light along the floor)
            for xa, xb in (((x0, 0.0), (0.0, x1)) if flat else ((x0, x1),)):
                b.box(((xa + xb) / 2, (y0 + y1) / 2, (z0 + z1) / 2), (xb - xa, y1 - y0, z1 - z0), style=style)
        for s in (-1, 1):
            za, zb = sorted((s * (zf - 0.005), s * (zf + out)))
            for sx in (-1, 1):
                xa, xb = sorted((sx * (hw - 0.012), sx * (hw + board)))
                put(xa, 0.0, xb, DOOR_H, za, zb, False)
            put(-hw - board, DOOR_H - 0.012, hw + board, DOOR_H + head, *sorted((s * (zf - 0.005), s * (zf + out + 0.006))), True)
            if cap:
                put(-hw - board - 0.02, DOOR_H + head, hw + board + 0.02, DOOR_H + head + cap,
                    *sorted((s * (zf - 0.005), s * (zf + out + 0.035))), True)
        for sx in (-1, 1):                                              # the lining
            xa, xb = sorted((sx * (hw - 0.012), sx * (hw + 0.005)))
            put(xa, 0.0, xb, DOOR_H, -zf + 0.005, zf - 0.005, False)
        put(-hw, DOOR_H - 0.012, hw, DOOR_H + 0.005, -zf + 0.005, zf - 0.005, True)
    return make


# Panels and rails in leaf pixels.
FOUR = ([(4, 8, 12, 24), (15, 8, 23, 24), (4, 30, 12, 59), (15, 30, 23, 59)], [(0, 8), (24, 30), (59, 64)])
ONE_OVER_THREE = ([(4, 8, 9, 37), (11, 8, 16, 37), (18, 8, 23, 37), (4, 43, 23, 59)], [(0, 8), (37, 43), (59, 64)])

LOOKS = {
    "house_oak": (sheet("hd_oak", *FOUR, False), panelled(*FOUR), frame()),
    "house_green": (sheet("hd_sage", *ONE_OVER_THREE, True), panelled(*ONE_OVER_THREE, 40.0), frame()),
}


def main():
    for name, (picture, leaf, surround) in LOOKS.items():
        path = os.path.join("art_source", "textures", "doors", name + ".png")
        os.makedirs(os.path.dirname(os.path.join(mb.ROOT, path)), exist_ok=True)
        if os.path.exists(os.path.join(mb.ROOT, path)):
            os.remove(os.path.join(mb.ROOT, path))
        textures = {name: Texture(name, path, picture, random.Random(name))}
        for prefix, make in (("door_", leaf), ("doorframe_", surround)):
            b = Builder()
            make(b)
            mb.BUILDING_NAME[0] = prefix + name
            out = os.path.join(mb.ROOT, "assets", "models", "props", prefix + name + ".glb")
            mb.write_glb(out, b, textures, {"sheet": (name, False, False)})
            print(f"{prefix}{name}: {sum(len(f) - 2 for f in b.faces)} triangles")


if __name__ == "__main__":
    main()
