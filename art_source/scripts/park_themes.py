"""The park's themed ground and inside looks (the final touch-up, 2026-12-19; Tavish picked option C for the paths and
option B for the insides from /mnt/project-files/map3-park/touchup/): kit textures (64 x 64 px = 4 x 4 m, 16 px/m, the
park kit's helpers and palette rules), registered in park_kit.KIT on import, and the two tables that place them:

    land(u, v)       which paving a spot outside is in (the Hub's basketweave brick, Frontier Street's cobbles, the
                     Midway's herringbone, ...): (path, path_b, open paving) kit names; park_ground.py writes them
                     into the ground's lookup texture, which the ground shader reads.
    ROOM_LOOKS       a room's look (from tools/gen_park.py: its group, or room_style()): (floor, wall, ceiling) kit
                     names; ground floors go into the same lookup, upper floors, walls and ceilings are drawn by
                     make_park.py (floor_style / wall_style).

Muted, mid-tone and weathered (the sun is locked: nothing that blinds).
"""
import math
import os
import random
import sys

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import park_kit as K          # noqa: E402
import make_building as mb    # noqa: E402
from make_building import Canvas   # noqa: E402
from park_kit import C, shade, weeds, chips, soot_bottom, streaks   # noqa: E402


# ------------------------------------------------------------------------------------------------ helpers
def tone(c, x, y, base, k):
    c.put(x % 64, y % 64, shade(base, k))


def voronoi(rng, step, jitter):
    """Tileable cells: seeds on a jittered grid of `step` px; returns (owner[y][x], edge[y][x])."""
    seeds = []
    for gy in range(0, 64, step):
        for gx in range(0, 64, step):
            seeds.append((gx + rng.uniform(0, jitter) + (step / 2 if (gy // step) % 2 else 0), gy + rng.uniform(0, jitter)))
    owner = [[0] * 64 for _ in range(64)]
    edge = [[False] * 64 for _ in range(64)]
    for y in range(64):
        for x in range(64):
            ds = []
            for i, (sx, sy) in enumerate(seeds):
                dx = (x - sx + 32) % 64 - 32
                dy = (y - sy + 32) % 64 - 32
                ds.append((dx * dx + dy * dy, i))
            ds.sort()
            owner[y][x] = ds[0][1]
            edge[y][x] = math.sqrt(ds[1][0]) - math.sqrt(ds[0][0]) < 1.1
    return owner, edge


def scored(c, base, every, k=0.74):
    for t in range(64):
        for s in range(0, 64, every):
            c.put(s, t, shade(base, k))
            c.put(t, s, shade(base, k))


# ------------------------------------------------------------------------------------------------ outside paving
def stamped_ashlar(base):
    """Colored concrete stamped as random ashlar slate: courses 0.5 / 0.75 m, stones 0.5-1 m, thin dark grout,
    each stone a shade off, the stamp's fine texture, chips and weeds."""
    def paint(rng):
        c = Canvas(64, 64, C(base))
        joints = []
        y = 0
        for h in (12, 8, 12, 8, 12, 12):
            x, off = 0, rng.randrange(0, 12)
            while x < 64:
                w = min(rng.choice((8, 12, 16)), 64 - x)
                if 64 - x - w in (1, 2, 3):
                    w = 64 - x
                k = rng.choice((0.9, 0.95, 1.0, 1.04, 1.08))
                for yy in range(y, y + h):
                    for xx in range(x, x + w):
                        c.put((xx + off) % 64, yy, shade(base, k))
                for yy in range(y, y + h):
                    c.put((x + off) % 64, yy, shade(base, 0.7))
                    joints.append(((x + off) % 64, yy))
                x += w
            for xx in range(64):
                c.put(xx, y, shade(base, 0.7))
            y += h
        c.noise(0, 0, 64, 64, [shade(base, 0.86), shade(base, 1.1)], 0.16, rng)
        chips(c, [shade(base, 0.8)], 5, rng)
        weeds(c, rng, joints, 10)
        return c
    return paint


def exposed_gravel(base, score=32):
    """Western street: orange-tinted concrete with gravel showing through (pale and dark specks), scored every 2 m,
    dusty dirt patches."""
    def paint(rng):
        c = Canvas(64, 64, C(base))
        c.noise(0, 0, 64, 64, [shade(base, 0.93), shade(base, 1.05)], 0.3, rng)
        c.noise(0, 0, 64, 64, [C("9a9184"), C("5f5448"), C("7c6f60"), C("a08a6a")], 0.13, rng)
        c.blotch([C("8a6d50"), C("7e644a")], 10, rng, size=(3, 7))
        scored(c, base, score, 0.72)
        for _ in range(3):
            x, y = rng.randrange(64), rng.randrange(64)
            for k in range(rng.randint(5, 12)):
                c.put(x % 64, y % 64, shade(base, 0.66))
                x += rng.choice((0, 1, 1))
                y += rng.choice((-1, 0, 1))
        return c
    return paint


def broom_concrete(base, score=16):
    """Plain tinted concrete, broom-finished, saw-cut every metre, stained."""
    def paint(rng):
        c = Canvas(64, 64, C(base))
        for y in range(0, 64, 2):
            for x in range(64):
                if rng.random() < 0.35:
                    c.put(x, y, shade(base, 0.95))
        c.noise(0, 0, 64, 64, [shade(base, 0.92), shade(base, 1.05)], 0.12, rng)
        c.blotch([shade(base, 0.86), shade(base, 0.9)], 8, rng, size=(3, 7))
        scored(c, base, score, 0.74)
        weeds(c, rng, [(rng.randrange(4) * 16, rng.randrange(64)) for _ in range(10)], 6)
        return c
    return paint


def boardwalk(base):
    """Frontier boardwalk: 25 cm grey-brown planks across the walk, butt joints, nail rows, gaps."""
    def paint(rng):
        c = Canvas(64, 64, C(base))
        for row in range(16):
            y0 = row * 4
            k = rng.choice((0.9, 0.95, 1.0, 1.05))
            cut = rng.randrange(16, 48)
            for y in range(y0, y0 + 4):
                for x in range(64):
                    c.put(x, y, shade(base, k))
            for x in range(64):
                c.put(x, y0, shade(base, 0.58))
            for y in range(y0, y0 + 4):
                c.put(cut, y, shade(base, 0.62))
            for x in (cut - 2, cut + 2, 2, 62):
                c.put(x % 64, y0 + 2, shade(base, 0.7))
        c.noise(0, 0, 64, 64, [shade(base, 0.85), shade(base, 1.08)], 0.12, rng)
        c.blotch([C("6b5f4f"), C("5e5446")], 6, rng, size=(2, 5))
        return c
    return paint


def basketweave(base):
    """Brick plaza (Main Street): pairs of 50 x 25 cm bricks, laid two across, two along, in 50 cm squares."""
    def paint(rng):
        c = Canvas(64, 64, C(base))
        j = shade(base, 0.66)
        for by in range(0, 64, 8):
            for bx in range(0, 64, 8):
                across = ((bx + by) // 8) % 2
                for i in range(2):
                    k = rng.choice((0.86, 0.93, 1.0, 1.05, 1.12))
                    for yy in range(4):
                        for xx in range(8):
                            x, y = (bx + xx, by + i * 4 + yy) if across else (bx + i * 4 + yy, by + xx)
                            edge = (yy == 0)
                            c.put(x, y, j if edge else shade(base, k))
                for t in range(8):
                    c.put(bx, by + t, j)
                    c.put(bx + t, by, j)
        c.noise(0, 0, 64, 64, [shade(base, 0.85), shade(base, 1.08)], 0.07, rng)
        weeds(c, rng, [(rng.randrange(8) * 8, rng.randrange(64)) for _ in range(12)], 6)
        c.blotch([shade(base, 0.82)], 4, rng, size=(2, 4))
        return c
    return paint


def cobbles(tones, grout="57514a", step=5):
    """Mixed cobbles (main street / old town): rounded stones of mixed shapes and colours, dark sandy joints, a pale
    top edge on each stone."""
    def paint(rng):
        owner, edge = voronoi(rng, step, step * 0.8)
        cols = {}
        c = Canvas(64, 64, C(grout))
        for y in range(64):
            for x in range(64):
                o = owner[y][x]
                if o not in cols:
                    cols[o] = (rng.choice(tones), rng.choice((0.9, 0.97, 1.0, 1.06)))
                base, k = cols[o]
                if edge[y][x]:
                    c.put(x, y, C(grout))
                else:
                    up = owner[(y + 1) % 64][x] != o
                    c.put(x, y, shade(base, k * (1.1 if up else 1.0)))
        c.noise(0, 0, 64, 64, [shade(grout, 0.9)], 0.03, rng)
        weeds(c, rng, [(x, y) for y in range(0, 64, 3) for x in range(0, 64, 3) if edge[y][x]][:400], 14)
        return c
    return paint


def flagstone(tones, grout="5c564c"):
    """Crazy paving: big irregular sandstone flags of mixed colours, wide joints with moss."""
    def paint(rng):
        owner, edge = voronoi(rng, 13, 9)
        c = Canvas(64, 64, C(grout))
        cols = {}
        js = []
        for y in range(64):
            for x in range(64):
                o = owner[y][x]
                if o not in cols:
                    cols[o] = rng.choice(tones)
                if edge[y][x]:
                    js.append((x, y))
                else:
                    c.put(x, y, C(cols[o]))
        c.noise(0, 0, 64, 64, [C("6f6a5e"), C("9a9282")], 0.1, rng)
        weeds(c, rng, js, 40)
        chips(c, [C("6d665a")], 6, rng)
        return c
    return paint


def fan_setts(base, tones):
    """European fan paving: granite setts in overlapping arcs (2 m wide fans), the plaza's look."""
    def paint(rng):
        c = Canvas(64, 64, C(shade(base, 0.62)[2:]))
        centres = [(cx + (16 if (cy // 16) % 2 else 0), cy) for cy in range(-32, 96, 16) for cx in range(-32, 96, 32)]
        tone_of = {}
        for y in range(64):
            for x in range(64):
                best = None
                for cx, cy in centres:
                    if cy > y:
                        continue
                    r = math.hypot(x - cx, y - cy)
                    if r < 21 and (best is None or cy > best[1]):
                        best = (cx, cy, r)
                if best is None:
                    continue
                cx, cy, r = best
                ring = int(r // 3.5)
                ang = math.atan2(y - cy, x - cx)
                seg = int(ang * max(r, 1) / 4.5 + (ring % 2) * 0.5)
                key = (cx % 64, cy % 64, ring, seg)
                if key not in tone_of:
                    tone_of[key] = (rng.choice(tones), rng.choice((0.9, 0.96, 1.0, 1.05)))
                rr = r - ring * 3.5
                seg_f = ang * max(r, 1) / 4.5 + (ring % 2) * 0.5
                joint = rr < 0.7 or (seg_f - math.floor(seg_f)) < 0.2
                t, k = tone_of[key]
                c.put(x, y, shade(t, 0.66) if joint else shade(t, k))
        weeds(c, rng, [(rng.randrange(64), rng.randrange(64)) for _ in range(20)], 6)
        return c
    return paint


def banded_squares(base, band):
    """Designed hardscape: 1 m concrete squares with a soldier course of brick every 4 m."""
    def paint(rng):
        c = broom_concrete(base, 16)(rng)
        for t in range(64):
            for s in range(3):
                for (x, y) in ((t, s), (s, t)):
                    k = 0.95 if ((t // 4) % 2) else 1.05
                    c.put(x, y, shade(band, k if (t % 4) else 0.68))
            c.put(t, 3, shade(band, 0.66))
            c.put(3, t, shade(band, 0.66))
        return c
    return paint


# ------------------------------------------------------------------------------------------------ inside
def carpet_medallion(base, gold, dark):
    """Hotel carpet: deep colour, a repeating gold medallion on a diamond lattice (1 m), worn paths, stains."""
    def paint(rng):
        c = Canvas(64, 64, C(base))
        for y in range(64):
            for x in range(64):
                u, v = x % 16, y % 16
                d = abs(u - 8) + abs(v - 8)
                if d == 7 or d == 8:
                    c.put(x, y, C(dark))
                if d in (3,) or (u == 8 and v == 8):
                    c.put(x, y, C(gold))
                if u in (0, 15) and v in (0, 15):
                    c.put(x, y, C(gold))
                if d == 5 and (u == 8 or v == 8):
                    c.put(x, y, shade(gold, 0.85))
        c.noise(0, 0, 64, 64, [shade(base, 0.9), shade(base, 1.08)], 0.12, rng)
        c.blotch([shade(base, 1.15), shade(base, 1.1)], 5, rng, size=(4, 8))     # worn pile
        c.blotch([shade(base, 0.75)], 4, rng, size=(2, 5))                        # stains
        return c
    return paint


def carpet_cosmic(base, accents):
    """Arcade / cinema carpet: a dark ground with a scatter of bright little shapes (zigzags, rings, stars)."""
    def paint(rng):
        c = Canvas(64, 64, C(base))
        c.noise(0, 0, 64, 64, [shade(base, 0.85), shade(base, 1.12)], 0.15, rng)
        for _ in range(46):
            x, y, col = rng.randrange(64), rng.randrange(64), C(rng.choice(accents))
            kind = rng.randrange(4)
            if kind == 0:      # zigzag
                for k in range(6):
                    c.put((x + k) % 64, (y + (k % 2)) % 64, col)
            elif kind == 1:    # ring
                for dx, dy in ((1, 0), (-1, 0), (0, 1), (0, -1), (1, 1), (-1, -1), (1, -1), (-1, 1)):
                    if abs(dx) + abs(dy) == 1:
                        c.put((x + dx * 2) % 64, (y + dy * 2) % 64, col)
                    else:
                        c.put((x + dx) % 64, (y + dy) % 64, col)
            elif kind == 2:    # star
                for dx, dy in ((0, 0), (1, 0), (-1, 0), (0, 1), (0, -1)):
                    c.put((x + dx) % 64, (y + dy) % 64, col)
            else:              # squiggle
                for k in range(5):
                    c.put((x + k) % 64, (y + int(1.5 * math.sin(k))) % 64, col)
        c.blotch([shade(base, 1.2)], 4, rng, size=(4, 8))
        return c
    return paint


def carpet_harlequin(a, b, line):
    """Theatre / arcade carpet: big diamonds (1 x 2 m) in two colours with a thin gold line."""
    def paint(rng):
        c = Canvas(64, 64, C(a))
        for y in range(64):
            for x in range(64):
                u, v = x % 16, y % 32
                d = abs(u - 8) / 8 + abs(v - 16) / 16
                if d < 1.0:
                    c.put(x, y, C(b))
                if abs(d - 1.0) < 0.07:
                    c.put(x, y, C(line))
        c.noise(0, 0, 64, 64, [shade(a, 0.9), shade(a, 1.08)], 0.12, rng)
        c.blotch([shade(a, 1.15)], 5, rng, size=(4, 8))
        c.blotch([shade(a, 0.75)], 4, rng, size=(2, 5))
        return c
    return paint


def terrazzo(base, chips_cols, inlay):
    """Terrazzo: a speckle of marble chips, brass inlay strips every 2 m, polished but scuffed."""
    def paint(rng):
        c = Canvas(64, 64, C(base))
        c.noise(0, 0, 64, 64, [C(h) for h in chips_cols], 0.28, rng)
        c.noise(0, 0, 64, 64, [shade(base, 0.9), shade(base, 1.06)], 0.15, rng)
        for t in range(64):
            for s in (0, 32):
                c.put(s, t, C(inlay))
                c.put(t, s, C(inlay))
        for (cx, cy) in ((16, 16), (48, 48), (16, 48), (48, 16)):          # a star inlay in each 2 m square
            for k in range(-5, 6):
                c.put(cx + k, cy, shade(inlay, 0.9))
                c.put(cx, cy + k, shade(inlay, 0.9))
        c.blotch([shade(base, 0.85)], 5, rng, size=(3, 6))
        return c
    return paint


def checker(a, b, size=8):
    """Diner / food-court vinyl: 50 cm checks, two colours, worn and scuffed."""
    def paint(rng):
        c = Canvas(64, 64, C(a))
        for y in range(64):
            for x in range(64):
                if ((x // size) + (y // size)) % 2:
                    c.put(x, y, C(b))
        c.noise(0, 0, 64, 64, [shade(a, 0.86), shade(b, 1.2)], 0.06, rng)
        c.blotch([shade(a, 0.8), C("5a564e")], 8, rng, size=(2, 6))
        chips(c, [C("4a4741")], 5, rng)
        return c
    return paint


def parquet(base):
    """Finger parquet: 50 cm squares of four oak strips, alternating direction, worn and scratched."""
    def paint(rng):
        c = Canvas(64, 64, C(base))
        for by in range(0, 64, 8):
            for bx in range(0, 64, 8):
                across = ((bx + by) // 8) % 2
                for i in range(4):
                    k = rng.choice((0.86, 0.93, 1.0, 1.07))
                    for t in range(8):
                        x, y = (bx + t, by + i * 2) if across else (bx + i * 2, by + t)
                        c.put(x, y, shade(base, k))
                        x2, y2 = (bx + t, by + i * 2 + 1) if across else (bx + i * 2 + 1, by + t)
                        c.put(x2, y2, shade(base, k * 0.96))
                    for t in range(8):
                        x, y = (bx + t, by + i * 2) if across else (bx + i * 2, by + t)
                        if t == 0 and rng.random() < 0.5:
                            c.put(x, y, shade(base, 0.7))
                for t in range(8):
                    c.put(bx, by + t, shade(base, 0.68))
                    c.put(bx + t, by, shade(base, 0.68))
        c.blotch([shade(base, 1.12)], 5, rng, size=(4, 8))
        c.blotch([shade(base, 0.8)], 4, rng, size=(2, 5))
        return c
    return paint


def wall_bands(bands, rng_detail=True):
    """An inside wall painted in horizontal bands from the floor (world-anchored: a 4 m tile, 4 m storeys, so the
    dado always sits at the floor). bands: [(top px, painter(c, y0, y1, rng))]"""
    def paint(rng):
        c = Canvas(64, 64, C("777777"))
        y0 = 0
        for top, fn in bands:
            fn(c, y0, top, rng)
            y0 = top
        return c
    return paint


def b_wood(base, panel=16):
    def fn(c, y0, y1, rng):
        for y in range(y0, y1):
            for x in range(64):
                c.put(x, y, C(base))
        c.noise(0, y0, 64, y1, [shade(base, 0.9), shade(base, 1.06)], 0.15, rng)
        for x in range(0, 64, panel):          # panels: a frame and a sunk field
            for y in range(y0 + 2, y1 - 2):
                c.put(x, y, shade(base, 0.7))
                c.put(x + 2, y, shade(base, 1.12))
                c.put(x + panel - 2, y, shade(base, 0.78))
            for t in range(x + 2, x + panel - 1):
                c.put(t, y0 + 3, shade(base, 1.1))
                c.put(t, y1 - 3, shade(base, 0.78))
        for x in range(64):
            c.put(x, y0, shade(base, 0.55))
            c.put(x, y0 + 1, shade(base, 0.7))
            c.put(x, y1 - 1, shade(base, 1.15))
            c.put(x, y1 - 2, shade(base, 0.85))
    return fn


def b_stripes(a, b, w=4):
    def fn(c, y0, y1, rng):
        for y in range(y0, y1):
            for x in range(64):
                c.put(x, y, C(a) if (x // w) % 2 == 0 else C(b))
        c.noise(0, y0, 64, y1, [shade(a, 0.9), shade(b, 1.08)], 0.08, rng)
        chips(c, [C("8a8270")], 6, rng, size=(2, 4))
        c.blotch([shade(a, 0.84)], 4, rng, area=(0, y0, 64, y1), size=(3, 6))
    return fn


def b_damask(base, pat):
    def fn(c, y0, y1, rng):
        for y in range(y0, y1):
            for x in range(64):
                u, v = x % 16, (y - y0) % 16
                c.put(x, y, C(pat) if abs(u - 8) + abs(v - 8) == 5 or (u == 8 and v % 4 == 0) else C(base))
        c.noise(0, y0, 64, y1, [shade(base, 0.9), shade(base, 1.06)], 0.1, rng)
        c.blotch([shade(base, 0.84)], 5, rng, area=(0, y0, 64, y1), size=(3, 6))
    return fn


def b_plain(base, line=None):
    def fn(c, y0, y1, rng):
        for y in range(y0, y1):
            for x in range(64):
                c.put(x, y, C(base))
        c.noise(0, y0, 64, y1, [shade(base, 0.94), shade(base, 1.04)], 0.15, rng)
        c.blotch([shade(base, 0.86)], 5, rng, area=(0, y0, 64, y1), size=(3, 7))
        if line:
            for x in range(64):
                c.put(x, y0, C(line))
                c.put(x, y0 + 1, shade(line, 0.85))
    return fn


def b_tiles(base, size=4):
    def fn(c, y0, y1, rng):
        for y in range(y0, y1):
            for x in range(64):
                k = 1.0 if ((x // size) + (y // size)) % 3 else 0.94
                c.put(x, y, shade(base, k))
                if x % size == 0 or (y - y0) % size == 0:
                    c.put(x, y, shade(base, 0.72))
        for x in range(64):
            c.put(x, y1 - 1, shade(base, 0.6))
        chips(c, [C("8f8a7d")], 5, rng)
    return fn


def b_block(base, bw=16, bh=8):
    def fn(c, y0, y1, rng):
        for y in range(y0, y1):
            for x in range(64):
                c.put(x, y, C(base))
        c.noise(0, y0, 64, y1, [shade(base, 0.92), shade(base, 1.06)], 0.12, rng)
        for y in range(y0, y1):
            if (y - y0) % bh == 0:
                for x in range(64):
                    c.put(x, y, shade(base, 0.78))
            off = bw // 2 if ((y - y0) // bh) % 2 else 0
            for x in range(off, 64 + off, bw):
                c.put(x % 64, y, shade(base, 0.78))
    return fn


def b_zigzag(a, b, colours):
    def fn(c, y0, y1, rng):
        h = y1 - y0
        for y in range(y0, y1):
            for x in range(64):
                c.put(x, y, C(a))
        for x in range(64):
            for i, col in enumerate(colours):
                yy = y0 + 2 + i * 3 + abs((x % 8) - 4) // 2
                if y0 <= yy < y1 - 1:
                    c.put(x, yy, C(col))
                    c.put(x, yy + 1, shade(col, 0.85))
            c.put(x, y0, C(b))
            c.put(x, y1 - 1, C(b))
        chips(c, [shade(a, 0.8)], 6, rng)
    return fn


def coffer_ceiling(base):
    """Plaster ceiling with 2 m coffers (deep beams drawn as dark and pale lines), stained."""
    def paint(rng):
        c = Canvas(64, 64, C(base))
        c.noise(0, 0, 64, 64, [shade(base, 0.95), shade(base, 1.04)], 0.15, rng)
        for t in range(64):
            for s in (0, 32):
                for d, k in ((0, 0.62), (1, 0.8), (2, 1.08), (3, 1.04)):
                    c.put(s + d, t, shade(base, k))
                    c.put(t, s + d, shade(base, k))
        c.blotch([C("7d7260"), C("766c5b")], 6, rng, size=(3, 7))
        return c
    return paint


def dark_tiles(base):
    def paint(rng):
        c = Canvas(64, 64, C(base))
        c.noise(0, 0, 64, 64, [shade(base, 0.92), shade(base, 1.06)], 0.15, rng)
        for k in range(0, 64, 8):
            for t in range(64):
                c.put(k, t, shade(base, 0.7))
                c.put(t, k, shade(base, 0.7))
        for _ in range(3):
            x, y = rng.randrange(8) * 8, rng.randrange(8) * 8
            c.rect(x + 1, y + 1, x + 8, y + 8, C("1e1d1c"))
        return c
    return paint




# ------------------------------------------------------------------------------------------------ more ground
def zigzag_herringbone(base):
    """Midway / Main Street: clay brick pavers (50 x 25 cm, 8 x 4 px) in a 90-degree herringbone (stairs of one
    brick along, one across), each brick a shade off, sandy joints, a few weeds."""
    def paint(rng):
        c = Canvas(64, 64, C(base))
        j = shade(base, 0.66)
        for b in range(-12, 12):
            for i in range(-24, 24):
                ox, oy = 4 * i - 8 * b, 4 * i + 8 * b
                for bx, by, w, h in ((ox, oy, 8, 4), (ox, oy + 4, 4, 8)):
                    k = rng.choice((0.86, 0.92, 0.97, 1.0, 1.05, 1.1))
                    for y in range(by, by + h):
                        for x in range(bx, bx + w):
                            if 0 <= x < 64 and 0 <= y < 64:
                                edge = x == bx or y == by
                                c.put(x, y, j if edge else shade(base, k))
        c.noise(0, 0, 64, 64, [shade(base, 0.86), shade(base, 1.07)], 0.07, rng)
        weeds(c, rng, [(rng.randrange(64), rng.randrange(64)) for _ in range(12)], 5)
        c.blotch([shade(base, 0.82)], 4, rng, size=(2, 4))
        return c
    return paint


def cut_stone(base, joint="5e584e"):
    """The hotel's forecourt: sawn limestone flags, 1 x 0.5 m in a running bond, hairline joints, a 25 cm border
    course every 4 m, some flags a shade off, faint rust stains, no weeds (kept up best of all)."""
    def paint(rng):
        c = Canvas(64, 64, C(base))
        for row in range(8):
            y0 = row * 8
            off = 8 if row % 2 else 0
            for bx in range(-16, 64, 16):
                k = rng.choice((0.93, 0.97, 1.0, 1.03, 1.06))
                for y in range(y0, y0 + 8):
                    for x in range(bx + off, bx + off + 16):
                        if 0 <= x < 64:
                            c.put(x, y, shade(base, k))
                for y in range(y0, y0 + 8):
                    if 0 <= bx + off < 64:
                        c.put(bx + off, y, C(joint))
            for x in range(64):
                c.put(x, y0, C(joint))
        for t in range(64):                       # the border course round each 4 m square
            for s in (0, 1, 2, 3):
                c.put(t, s, shade(base, 0.86 if s else 0.7))
                c.put(s, t, shade(base, 0.86 if s else 0.7))
        c.noise(0, 0, 64, 64, [shade(base, 0.94), shade(base, 1.05)], 0.12, rng)
        c.blotch([C("8a7660"), shade(base, 0.88)], 5, rng, size=(3, 6))
        return c
    return paint


def aged_concrete(base, moss="56603d"):
    """The Haunted House's grounds: old dark concrete flags (1 m), cracked, moss in the joints and patches."""
    def paint(rng):
        c = broom_concrete(base, 16)(rng)
        js = [(s, t) for s in range(0, 64, 16) for t in range(64)] + [(t, s) for s in range(0, 64, 16) for t in range(64)]
        for x, y in rng.sample(js, 90):
            c.put(x, y, C(moss))
        c.blotch([C(moss), shade(moss, 0.85), shade(base, 0.8)], 10, rng, size=(2, 6))
        for _ in range(4):                      # cracks
            x, y = rng.randrange(64), rng.randrange(64)
            for k in range(rng.randint(6, 14)):
                c.put(x % 64, y % 64, shade(base, 0.62))
                x += rng.choice((1, 1, 0))
                y += rng.choice((-1, 0, 1))
        return c
    return paint


def pool_deck(base):
    """The Splash Zone: pale (not white) knock-down pool-deck coating in 2 m bays, sun-faded, water stains."""
    def paint(rng):
        c = Canvas(64, 64, C(base))
        c.noise(0, 0, 64, 64, [shade(base, 0.94), shade(base, 1.04)], 0.35, rng)
        c.blotch([shade(base, 1.05), shade(base, 0.95)], 22, rng, size=(2, 4))      # the knock-down splatter
        c.blotch([C("7f8584"), C("858a86")], 6, rng, size=(4, 9))                    # water marks
        scored(c, base, 32, 0.76)
        weeds(c, rng, [(rng.choice((0, 32)), rng.randrange(64)) for _ in range(6)], 4)
        return c
    return paint


def service_concrete(base):
    """The Backlot: grey service-yard concrete, 2 m slabs, oil stains, tyre marks, a patch of repair."""
    def paint(rng):
        c = broom_concrete(base, 32)(rng)
        for _ in range(4):
            x, y = rng.randrange(64), rng.randrange(64)
            r = rng.uniform(2.5, 5.0)
            for yy in range(-6, 7):
                for xx in range(-6, 7):
                    d = math.hypot(xx, yy * 1.3)
                    if d < r:
                        c.put((x + xx) % 64, (y + yy) % 64, shade(base, 0.66 if d < r * 0.6 else 0.78))
        for x0 in (rng.randrange(64), rng.randrange(64)):
            for y in range(64):
                if rng.random() < 0.6:
                    c.put((x0 + (y // 20)) % 64, y, shade(base, 0.86))
        c.rect(40, 6, 52, 14, shade(base, 0.9))
        return c
    return paint


# ------------------------------------------------------------------------------------------------ more inside
def sealed_concrete(base):
    """Back of house: smooth sealed concrete floor, faint trowel swirls, scuffs, a few hairline cracks."""
    def paint(rng):
        c = Canvas(64, 64, C(base))
        c.noise(0, 0, 64, 64, [shade(base, 0.96), shade(base, 1.03)], 0.2, rng)
        c.blotch([shade(base, 1.04), shade(base, 0.93)], 10, rng, size=(4, 9))
        for _ in range(3):
            x, y = rng.randrange(64), rng.randrange(64)
            for k in range(rng.randint(5, 12)):
                c.put(x % 64, y % 64, shade(base, 0.78))
                x += rng.choice((1, 1, 0))
                y += rng.choice((-1, 0, 1))
        for t in range(64):                      # a saw cut every 4 m
            c.put(t, 0, shade(base, 0.8))
            c.put(0, t, shade(base, 0.8))
        return c
    return paint


def tile_floor(base, size=4, grout=0.78):
    """First aid / kitchen: 25 cm off-white tiles (kept mid-tone: the sun is locked), grey grout, scuffs."""
    def paint(rng):
        c = Canvas(64, 64, C(base))
        for y in range(64):
            for x in range(64):
                if x % size == 0 or y % size == 0:
                    c.put(x, y, shade(base, grout))
                elif ((x // size) * 7 + (y // size) * 3) % 5 == 0:
                    c.put(x, y, shade(base, 0.96))
        c.blotch([shade(base, 0.86)], 6, rng, size=(2, 5))
        chips(c, [shade(base, 0.7)], 4, rng)
        return c
    return paint


def mosaic(tones, grout="6d6c66"):
    """Changing rooms: small square mosaic tiles (12.5 cm, 2 px) in mixed pool blues and greys."""
    def paint(rng):
        c = Canvas(64, 64, C(grout))
        for by in range(0, 64, 2):
            for bx in range(0, 64, 2):
                col = C(rng.choice(tones))
                c.put(bx, by, col)
                c.put(bx + 1, by, col)
                c.put(bx, by + 1, col)
        c.blotch([C("5d625f")], 6, rng, size=(2, 5))
        return c
    return paint


def carpet_small(base, a, b):
    """Guest-room carpet: a small two-colour trellis (25 cm), worn by the door, stains."""
    def paint(rng):
        c = Canvas(64, 64, C(base))
        for y in range(64):
            for x in range(64):
                u, v = x % 4, y % 4
                if u == v or u + v == 3:
                    c.put(x, y, C(a) if (x // 4 + y // 4) % 2 else C(b))
        c.noise(0, 0, 64, 64, [shade(base, 0.9), shade(base, 1.08)], 0.12, rng)
        c.blotch([shade(base, 1.14)], 5, rng, size=(4, 8))
        c.blotch([shade(base, 0.75)], 4, rng, size=(2, 5))
        return c
    return paint


# ------------------------------------------------------------------------------------------------ the kit entries
COBBLE_TONES = ["7d7870", "6b6760", "86786a", "5f6468", "8a7c66", "735e4f"]
MOSS_TONES = ["6a665c", "5f5d55", "706a5c", "5b5a50", "66614f"]
KIT = {
    # ground: paths (two paintings each, the ground shader picks one per 4 m) and open paving
    "pk_t_basket": basketweave("7b5243"), "pk_t_basket_b": basketweave("7b5243"),
    "pk_t_cobbles": cobbles(COBBLE_TONES), "pk_t_cobbles_b": cobbles(COBBLE_TONES),
    "pk_t_herring": zigzag_herringbone("7a5847"), "pk_t_herring_b": zigzag_herringbone("7a5847"),
    "pk_t_flag_moss": flagstone(MOSS_TONES, grout="4c4f3c"), "pk_t_flag_moss_b": flagstone(MOSS_TONES, grout="4c4f3c"),
    "pk_t_cutstone": cut_stone("857b6c"), "pk_t_cutstone_b": cut_stone("857b6c"),
    "pk_t_conc_path": broom_concrete("836e5f"), "pk_t_conc": broom_concrete("7c776f"),
    "pk_t_conc_warm": broom_concrete("847868"), "pk_t_conc_aged": aged_concrete("6f6c64"),
    "pk_t_pooldeck": pool_deck("807a70"), "pk_t_service": service_concrete("7a7a76"),
    # inside floors
    "pk_t_carpet_hotel": carpet_medallion("5a2f2e", "8a7441", "3c2121"),
    "pk_t_carpet_room": carpet_small("4a3f4a", "5d4d3c", "3a4450"),
    "pk_t_carpet_cosmic": carpet_cosmic("26283a", ["4f8a86", "8a5a92", "a88a3a", "9a4d42"]),
    "pk_t_carpet_theater": carpet_harlequin("4a2b30", "2e3142", "8a7441"),
    "pk_t_checker": checker("8d897f", "3b3a38"),
    "pk_t_terrazzo": terrazzo("8a8579", ["6f6a62", "9b968a", "7c6a5a", "5f6f6a", "a39a86"], "8c7642"),
    "pk_t_parquet": parquet("5a4632"),
    "pk_t_sealed": sealed_concrete("7c7b76"),
    "pk_t_tile_white": tile_floor("948f84"),
    "pk_t_mosaic": mosaic(["4f6f6a", "5a7f7a", "6f7c7a", "7d8582", "46605e"]),
    # inside walls (bands from the floor: make_park.py anchors them at the room's floor)
    "pk_t_w_hotel": wall_bands([(18, b_wood("5e4632")), (64, b_stripes("5f6c58", "56614f"))]),
    "pk_t_w_room": wall_bands([(14, b_wood("5a4330", panel=16)), (64, b_damask("6d6252", "7a6c58"))]),
    "pk_t_w_arcade": wall_bands([(19, b_block("3e3a46")), (26, b_zigzag("3e3a46", "2a2830", ["4f8a86", "a88a3a", "9a4d42"])),
                                 (64, b_block("4a4554"))]),
    "pk_t_w_diner": wall_bands([(19, b_plain("5b3e3c")), (21, b_plain("a58a43")), (64, b_plain("7f7a72"))]),
    "pk_t_w_tile": wall_bands([(26, b_tiles("8a8a82")), (64, b_plain("878377"))]),
    "pk_t_w_theater": wall_bands([(16, b_plain("3a3036")), (18, b_plain("8a7441")), (64, b_plain("43373d"))]),
    "pk_t_w_shop": wall_bands([(3, b_plain("4a4540")), (40, b_plain("7d766a")), (42, b_plain("8c4f42")),
                               (64, b_plain("858073"))]),
    "pk_t_w_haunted": wall_bands([(16, b_wood("3f3127", panel=16)), (64, b_damask("4f4a3e", "5f5747"))]),
    "pk_t_w_block": wall_bands([(19, b_block("5f6a62")), (20, b_plain("4f5852")), (64, b_block("80807a"))]),
    # ceilings
    "pk_t_coffer": coffer_ceiling("8a8579"), "pk_t_ceil_dark": dark_tiles("3c3b3e"),
}
K.KIT.update(KIT)


# ------------------------------------------------------------------------------------------------ where they go
GENERAL = ("pk_t_conc_path", "pk_t_conc_path", "pk_t_conc")
LANDS = {
    "hub": ("pk_t_basket", "pk_t_basket_b", "pk_t_conc"),
    "frontier": ("pk_t_cobbles", "pk_t_cobbles_b", "pk_t_conc_warm"),
    "midway": ("pk_t_herring", "pk_t_herring_b", "pk_t_conc"),
    "haunted": ("pk_t_flag_moss", "pk_t_flag_moss_b", "pk_t_conc_aged"),
    "hotel": ("pk_t_cutstone", "pk_t_cutstone_b", "pk_t_cutstone"),
    "splash": ("pk_t_pooldeck", "pk_t_pooldeck", "pk_t_pooldeck"),
    "backlot": ("pk_t_service", "pk_t_service", "pk_t_service"),
    "general": GENERAL,
}


def land_name(u, v):
    """Which land a spot is in (layout metres: u east 0..360, v south 0..360)."""
    if v < 27.0 or (244.0 <= u <= 330.0 and 27.0 <= v <= 110.0):
        return "backlot"
    if 258.0 <= u <= 335.0 and 228.0 <= v <= 310.0:
        return "splash"
    if u < 34.0 and 60.0 <= v <= 300.0:
        return "hotel"
    if u < 115.0 and v > 196.0 and v < 330.0:
        return "haunted"
    if math.hypot(u - 180.0, v - 180.0) < 42.0:
        return "hub"
    if v > 330.0:
        return "general"
    if v > 288.0 and 140.0 <= u <= 225.0:
        return "midway"           # the Main Gate's street
    if v > 200.0:
        return "frontier" if u < 178.0 else "midway"
    return "general"


def land(u, v):
    return LANDS[land_name(u, v)]


BACK = ("pk_t_sealed", "pk_t_w_block", None)
SHOP = ("pk_t_terrazzo", "pk_t_w_shop", None)
ROOM_LOOKS = {
    "hotel_lobby": ("pk_t_carpet_hotel", "pk_t_w_hotel", "pk_t_coffer"),
    "hotel_corridor": ("pk_t_carpet_hotel", "pk_t_w_hotel", "pk_t_coffer"),
    "hotel_room": ("pk_t_carpet_room", "pk_t_w_room", "pk_t_coffer"),
    "arcade": ("pk_t_carpet_cosmic", "pk_t_w_arcade", "pk_t_ceil_dark"),
    "shooting_gallery": ("pk_t_carpet_cosmic", "pk_t_w_arcade", "pk_t_ceil_dark"),
    "theater": ("pk_t_carpet_theater", "pk_t_w_theater", "pk_t_ceil_dark"),
    "diner": ("pk_t_checker", "pk_t_w_diner", None),
    "food_court": ("pk_t_checker", "pk_t_w_diner", None),
    "kitchen": ("pk_t_tile_white", "pk_t_w_tile", None),
    "first_aid": ("pk_t_tile_white", "pk_t_w_tile", None),
    "changing_rooms": ("pk_t_mosaic", "pk_t_w_tile", None),
    "saloon": ("pk_planks_dark", "pk_t_w_room", "pk_planks_dark"),
    "sheriff": ("pk_planks_dark", None, "pk_planks_dark"),
    "haunted_house": ("pk_t_parquet", "pk_t_w_haunted", "pk_planks_dark"),
    "shop": SHOP, "gift_shop": SHOP, "candy_shop": SHOP, "prize_shop": SHOP, "photo_studio": SHOP,
    "ticket_office": SHOP,
    "office": BACK, "control_room": BACK, "staff_offices": BACK, "warehouse": BACK, "workshop": BACK,
    "pit_hut": BACK, "golf_hut": BACK, "wheel_hut": BACK, "kiddie_hut": BACK, "coaster_station": BACK,
    "boathouse": BACK,
    # The Works (0.40.82; its walls are make_park_tunnel.py's)
    "works_hall": ("pk_t_sealed", "pk_t_w_block", "pk_concrete"),
    "works_staff": ("pk_t_terrazzo", "pk_t_w_tile", None),
    "works_costumes": ("pk_planks", "pk_t_w_block", None),
    "works_passage": ("pk_conc_floor", "pk_t_w_block", "pk_concrete"),
    "works_exit": ("pk_conc_floor", "pk_t_w_block", "pk_concrete"),
}


def room_look(style):
    """(floor, wall, ceiling) kit names for a room's look (None: the base pass's own)."""
    return ROOM_LOOKS.get(style or "", (None, None, None))
