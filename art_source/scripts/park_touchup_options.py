"""The park's final touch-up (2026-12-19), stage 1: OPTIONS ONLY, nothing here is in the game yet.

Tavish asked for themed paving outside and themed floors and walls inside ("imagine an amusement park"). This paints
candidate kit textures (64 x 64 px = 4 x 4 m, 16 px/m, the park kit's helpers and palette rules) and writes variant
copies of the park atlas with some cells swapped, so tools/park_view.gd (atlas=<png>) can render them in the game
with the real sun. Nothing in assets/ is changed.

    python3 art_source/scripts/park_touchup_options.py <out dir>     (writes <out dir>/<variant>.png atlases)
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


# ------------------------------------------------------------------------------------------------ the options
# Each variant swaps these atlas cells (only for the picture: the real build would add new cells per land / room).
# paths: pk_path(+_b) = the footpaths and the Hub's round plaza, pk_paving(+_b) = the open paving between them.
# inside: pk_conc_floor (floors), pk_plaster (inside walls), pk_ceiling.
HUB_TONES = ["7d7b77", "726f6b", "86817a", "6e6a63"]
COBBLE_TONES = ["7d7870", "6b6760", "86786a", "5f6468", "8a7c66", "735e4f"]
FLAG_TONES = ["8c7b62", "806f58", "917e64", "7a6e5e", "86745c"]
SPOTS = {
    "paths": {
        "B": {"hub": {"pk_path": stamped_ashlar("82584a"), "pk_paving": broom_concrete("8a8377")},
              "fr": {"pk_path": exposed_gravel("8e7356"), "pk_paving": boardwalk("6f6352")}},
        "C": {"hub": {"pk_path": basketweave("7b5243"), "pk_paving": broom_concrete("837e76")},
              "fr": {"pk_path": cobbles(COBBLE_TONES), "pk_paving": broom_concrete("8b7f6c")}},
        "D": {"hub": {"pk_path": fan_setts("7a7873", HUB_TONES), "pk_paving": banded_squares("88847a", "74503f")},
              "fr": {"pk_path": flagstone(FLAG_TONES), "pk_paving": boardwalk("6f6352")}},
    },
    "inside": {
        "B": {"lobby": {"pk_conc_floor": carpet_medallion("5a2f2e", "8a7441", "3c2121"),
                        "pk_plaster": wall_bands([(18, b_wood("5e4632")), (64, b_stripes("5f6c58", "56614f"))]),
                        "pk_ceiling": coffer_ceiling("8a8579")},
              "arcade": {"pk_conc_floor": carpet_cosmic("26283a", ["4f8a86", "8a5a92", "a88a3a", "9a4d42"]),
                         "pk_plaster": wall_bands([(19, b_block("3e3a46")), (26, b_zigzag("3e3a46", "2a2830", ["4f8a86", "a88a3a", "9a4d42"])), (64, b_block("4a4554"))]),
                         "pk_ceiling": dark_tiles("3c3b3e")}},
        "C": {"lobby": {"pk_conc_floor": terrazzo("8a8579", ["6f6a62", "9b968a", "7c6a5a", "5f6f6a", "a39a86"], "8c7642"),
                        "pk_plaster": wall_bands([(19, b_tiles("4f6f6a")), (64, b_plain("8c8676", "6a655b"))]),
                        "pk_ceiling": coffer_ceiling("8a8579")},
              "arcade": {"pk_conc_floor": checker("8d897f", "3b3a38"),
                         "pk_plaster": wall_bands([(19, b_plain("5b3e3c")), (21, b_plain("a58a43")), (64, b_plain("7a7570"))])}},
        "D": {"lobby": {"pk_conc_floor": parquet("6c5439"),
                        "pk_plaster": wall_bands([(42, b_wood("5a4330", panel=16)), (64, b_damask("6d6252", "7d705c"))]),
                        "pk_ceiling": coffer_ceiling("7f7a70")},
              "arcade": {"pk_conc_floor": carpet_harlequin("4a2b30", "2e3142", "8a7441"),
                         "pk_plaster": wall_bands([(16, b_plain("3a3640")), (30, b_zigzag("3a3640", "8a7441", ["9a4d42", "a88a3a", "4f8a86", "8a5a92"])), (64, b_plain("4d4856"))]),
                         "pk_ceiling": dark_tiles("3c3b3e")}},
    },
}


def to_image(painter, seed):
    from PIL import Image
    rows = mb.styled(painter(random.Random(seed)), random.Random(seed))
    h, w = len(rows), len(rows[0])
    im = Image.new("RGBA", (w, h))
    for y, row in enumerate(rows):          # rows are bottom-first
        for x, px in enumerate(row):
            im.putpixel((x, h - 1 - y), tuple(px))
    return im.resize((64, 64), Image.NEAREST)


def main(out):
    import json
    from PIL import Image
    os.makedirs(out, exist_ok=True)
    order = json.load(open(K.ATLAS_ORDER))
    base = Image.open(K.ATLAS_PNG).convert("RGBA")
    base.save(os.path.join(out, "A.png"))
    tiles = Image.new("RGBA", (64 * 8, 64 * 12), (0, 0, 0, 255))
    ti = 0
    for sheet, variants in SPOTS.items():
        for v, spots in variants.items():
            for spot, swaps in spots.items():
                im = base.copy()
                for name, painter in swaps.items():
                    for nm, seed in ((name, name + v + spot), (name + "_b", name + v + spot + "b")):
                        if nm not in order:
                            continue
                        cx, cy = mb.atlas_cell(order.index(nm))
                        t = to_image(painter, seed)
                        im.paste(t, (cx * 64, cy * 64))
                        if nm == name:
                            tiles.paste(t, ((ti % 8) * 64, (ti // 8) * 64))
                            ti += 1
                im.save(os.path.join(out, "%s_%s_%s.png" % (sheet, v, spot)))
                print("wrote", sheet, v, spot)
    tiles.save(os.path.join(out, "tiles.png"))


if __name__ == "__main__":
    main(sys.argv[1] if len(sys.argv) > 1 else "/tmp/park_touchup")
