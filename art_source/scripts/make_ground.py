"""Bloxov Frontlines ground textures (World art 0.17, outdoor step 2; grass and dirt repainted in 0.41.101).

The ground (BoxMap's height grid, and the outdoor kit's earth banks and crater rims) is drawn by one shader,
assets/shaders/ground.gdshader (material assets/materials/ground.tres): grass, bare earth on steep slopes and worn
paths, mud by the creek, scorched earth round craters and the bombed quarter, gravel on road shoulders, the railway
and round buildings. Which of those goes where is painted by the generator (tools/gen_old_bloxov.py writes
assets/textures/ground/splat.png). This script paints the tiles, 128 px for 4 m (32 px/m like the building kit):

    python3 art_source/scripts/make_ground.py

How they're painted (owner 2026-12-26: the old ones, random single pixels, were "throwing me off"; picked look B, "green
meadow"): big soft clumps in three close tones first, then little fans of blades (grass) or pebbles with a shadow
(earth, gravel), few enough that the ground stays calm. Both grass tiles share one palette, so the shader can swap them
without a seam; what makes the grass cooler or warmer across the map is a tint (ground.tres grass_cool / grass_warm).
"""
import math
import os
import random
import sys

import numpy as np

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import make_building as mb  # noqa: E402
from make_building import Canvas  # noqa: E402

OUT = os.path.join(mb.ROOT, "assets", "textures", "ground")
N = 128                 # pixels along a ground tile

mb.PALETTE.update({
    # roads (outdoor step 3): b worn grey asphalt, c dark asphalt, d concrete slabs; patches darker and newer
    "ab_base": "5b5b5d", "ab_dk": "4f4f52", "ab_lt": "6a6a6b", "ab_ag": "77767a", "ab_crack": "3c3c3f",
    "ac_base": "45464a", "ac_dk": "3b3c40", "ac_lt": "525357", "ac_ag": "626266", "ac_crack": "2e2f32",
    "ad_base": "8b8780", "ad_dk": "7d7972", "ad_lt": "98948c", "ad_ag": "a29e96", "ad_crack": "5f5c56",
    "ap_base": "3f4043", "ap_dk": "37383b", "ap_lt": "4a4b4e",
})


# Tones, dark to light (muted: the low sun warms them a lot in the game).
GRASS = ("4c683e", "567243", "607c49", "6b864f", "829a5e")
EARTH = ("4a4333", "5b523f", "685e49", "766b54", "887c62")
MUD = ("3a3127", "463c30", "514637", "5b4f3f", "685b49")
SCORCH = ("2b2723", "383330", "433d38", "4e4741", "5c554e")
GRAVEL = ("5b564c", "6e695e", "7c766a", "898376", "98917f")
FLOWERS = ("e3dfcf", "d9b94a", "a58cc0")


def rgb(tone):
    return np.array([int(tone[i:i + 2], 16) for i in (0, 2, 4)], float)


def soft_noise(cells, seed, n=N):
    """Smooth tiling noise with about `cells` lumps across, spread evenly over 0..1."""
    grid = np.fft.fftfreq(n) * n
    away = np.hypot(*np.meshgrid(grid, grid))
    white = np.random.default_rng(seed).standard_normal((n, n))
    return evened(np.fft.ifft2(np.fft.fft2(white) * np.exp(-(away / (cells * 0.62)) ** 2)).real)


def evened(values):
    return values.ravel().argsort().argsort().reshape(values.shape) / values.size


def clumps(cells, seed, low, high):
    """Which of the three middle tones each pixel gets: big soft patches."""
    lumps = evened(0.6 * soft_noise(cells[0], seed) + 0.4 * soft_noise(cells[1], seed + 1))
    return np.where(lumps < low, 1, np.where(lumps > high, 3, 2))


def grass(seed, tufts, flowers):
    tones = [rgb(t) for t in GRASS]
    rng = random.Random(seed)
    tone = clumps((8, 18), seed, 0.3, 0.78)
    out = np.array(tones)[tone]
    for y, x in sorted((rng.random() * N, rng.random() * N) for _ in range(tufts)):   # (near ones over far ones)
        x, y = int(x), int(y)
        k = tone[y, x]
        for lean in rng.choice(((-1, 0, 1), (-1, 1), (0, 1), (-1, 0))):               # a fan of blades, tips lighter
            tall = rng.randint(3, 5)
            for j in range(tall):
                shade = k - 1 if j == 0 else k if j < tall - 1 else k + 1
                out[(y - j) % N, (x + lean + (lean * j) // 3) % N] = tones[shade]
        for q in (0, 1):
            out[(y + 1) % N, (x + q) % N] = tones[k - 1]
    for _ in range(flowers):
        x, y = rng.randrange(N), rng.randrange(N)
        petal = rgb(rng.choice(FLOWERS))
        out[y, x], out[y, (x + 1) % N], out[(y + 1) % N, x] = petal, petal * 0.93, tones[0]
    return out


def bare(palette, seed, stones, count, wisps=0):
    """Earth, mud, ash or gravel: soft patches, a few crumbs, `count` pebbles lit from above, wisps of dry grass."""
    tones = [rgb(t) for t in palette]
    rng = random.Random(seed)
    tone = clumps((6, 20), seed, 0.28, 0.8)
    out = np.array(tones)[tone]
    crumbs = np.random.default_rng(seed).random((N, N)) < 0.03
    out[crumbs] = np.array(tones)[tone - 1][crumbs]
    for _ in range(count):
        x, y = rng.randrange(N), rng.randrange(N)
        w, h = rng.choice(((2, 1), (2, 2), (3, 2), (3, 3), (1, 1), (4, 3)))
        stone = rgb(rng.choice(stones))
        for j in range(h + 1):
            for i in range(w):
                if w > 2 and j in (0, h - 1) and i in (0, w - 1):   # (round corners)
                    continue
                out[(y + j) % N, (x + i) % N] = tones[0] if j == h else stone * 1.1 if j == 0 else stone
    for _ in range(wisps):
        x, y = rng.randrange(N), rng.randrange(N)
        lean = rng.choice((-1, 1))
        for j in range(rng.randint(2, 4)):
            out[(y - j) % N, (x + lean * (j // 2)) % N] = rgb("8b8a55")
    return out


def drift():
    """What varies over many metres: R the big drift from cool to warm grass, G small lumps (ragged edges), B clumps."""
    big = evened(0.65 * soft_noise(8, 5) + 0.35 * soft_noise(16, 6))
    small = evened(0.7 * soft_noise(32, 7) + 0.3 * soft_noise(64, 9))
    middle = evened(0.5 * soft_noise(4, 8) + 0.5 * soft_noise(10, 11))
    return np.dstack([big, small, middle]) * 255


# Grass tufts (scripts/grass_tufts.gd): four 20 x 14 sprites side by side, three of blades and one in flower. Their
# roots are the grass tile's own tones and the shader gives them the tint of the ground they stand on.
TUFT_W, TUFT_H, TUFT_KINDS = 20, 14, 4


def tufts():
    tones = [rgb(t) for t in GRASS]
    out = np.zeros((TUFT_H, TUFT_W * TUFT_KINDS, 4))
    rng = random.Random(7)

    def put(kind, x, up, colour):
        if 0 <= x < TUFT_W:
            out[TUFT_H - 1 - up, kind * TUFT_W + x] = [*colour, 255]

    for kind in range(TUFT_KINDS):
        for _ in range(rng.randint(8, 12)):
            x = min(TUFT_W - 4, max(3, rng.gauss(TUFT_W / 2, 3.1)))
            lean = (x - TUFT_W / 2) / 9 + rng.uniform(-0.25, 0.25)
            tall = max(3, int(rng.randint(5, 13) * (1 - abs(x - TUFT_W / 2) / TUFT_W)))
            k = rng.choice((0, 0, 1))
            for j in range(tall):
                at = int(x + lean * j * j / 10)
                put(kind, at, j, tones[1 + k] if j < tall * 0.45 else tones[2 + k] if j < tall - 1 else tones[3 + k] * 1.12)
                if j < tall * 0.4:
                    put(kind, at + 1, j, tones[1])
        if kind == TUFT_KINDS - 1:
            for _ in range(3):
                x, up = rng.randint(4, TUFT_W - 6), rng.randint(8, 12)
                petal = rgb(rng.choice(FLOWERS))
                for j in range(up):
                    put(kind, x, j, tones[2])
                for dx, dy in ((0, 1), (0, -1), (-1, 0), (1, 0)):
                    put(kind, x + dx, up + dy, petal)
                put(kind, x, up, rgb("d2a83c"))
    return out


def write(name, pixels):
    """`pixels` (rows from the top, RGB or RGBA) to assets/textures/ground/<name>.png."""
    pixels = np.clip(pixels, 0, 255).astype(np.uint8)
    if pixels.shape[2] == 3:
        pixels = np.dstack([pixels, np.full(pixels.shape[:2], 255, np.uint8)])
    mb.write_png(os.path.join(OUT, name + ".png"), pixels.shape[1], pixels.shape[0], pixels[::-1].tolist())


# The bushes' leaves (World art 0.17, owner 2026-10-18: see-through, more 3D bushes that sway; picked C, D for some):
# scripts/bushes.gd builds every bush from many small cut-out cards. One 64 px tile per look, side by side:
# b leafy green, c dark evergreen, d in flower, then twigs (the airy bushes show them).
LEAF_COLOURS = {"b": ("lf1_sh", "lf1_dk", "lf1", "lf1_lt", "lf_tip1"),
                "c": ("lf2_sh", "lf2_dk", "lf2", "lf2_lt", "lf_tip2"),
                "d": ("lf3_dk", "lf1_dk", "lf3", "lf3_lt", "lf_tip3")}
mb.PALETTE.update({"lf1": "4a6b35", "lf1_dk": "3a5529", "lf1_lt": "5e8040", "lf1_sh": "2c4524",
                   "lf2": "3f5a37", "lf2_dk": "2f4529", "lf2_lt": "4f6b42", "lf2_sh": "263a22",
                   "lf3": "4f6e38", "lf3_dk": "3e5a2b", "lf3_lt": "638545",
                   "blossom": "d8d0c2", "blossom2": "c9a4b8", "twig": "5a4532", "twig_dk": "45352a",
                   "lf_tip1": "7a9a52", "lf_tip2": "5f7a4c", "lf_tip3": "8a9e58"})


def leaves(path):
    T = 64
    px = [[None] * (T * 4) for _ in range(T)]       # rows bottom-first; None = see-through
    for t, look in enumerate("bcd"):
        sh, dk, mid, lt, tip = LEAF_COLOURS[look]
        rng = random.Random(f"leaves {look}")
        for _ in range(430):                         # leaves packed in a round cluster, lit from above
            a, r = rng.uniform(0, 6.283), rng.random() ** 0.5 * 29
            x, y = int(32 + r * math.cos(a)), int(32 + r * math.sin(a))
            up = y > 34
            col = rng.choice((mid, lt, lt) if up else (sh, dk, dk, mid))
            shape = ((0, 0), (1, 0), (0, 1), (1, 1), (2, 1), (1, 2)) if rng.random() < 0.5 else \
                ((0, 0), (1, 0), (1, 1), (2, 1), (0, -1))
            for dx, dy in shape:
                X, Y = x + dx, y + dy
                if 0 <= X < T and 0 <= Y < T:
                    px[Y][t * T + X] = col
        for _ in range(28 if look == "d" else 6):   # flowers / pale new tips
            x, y = rng.randrange(6, 58), rng.randrange(10, 58)
            if px[y][t * T + x] is None:
                continue
            col = rng.choice(("blossom", "blossom2")) if look == "d" else tip
            for dx, dy in ((0, 0), (1, 0), (0, 1)):
                if px[y + dy][t * T + x + dx] is not None:
                    px[y + dy][t * T + x + dx] = col
    rng = random.Random("twigs")                     # twigs: a few forking branches up from the bottom middle
    for _ in range(5):
        x, y = 32.0 + rng.uniform(-3, 3), 0.0
        dx = rng.uniform(-0.5, 0.5)
        while y < 60:
            X, Y = int(x), int(y)
            if 0 <= X < T:
                px[Y][3 * T + X] = "twig_dk" if y < 20 else "twig"
                if y < 14 and X + 1 < T:
                    px[Y][3 * T + X + 1] = "twig_dk"
            y += 1
            x += dx
            if rng.random() < 0.06:
                dx = max(-0.9, min(0.9, dx + rng.uniform(-0.6, 0.6)))
            if x < 4 or x > 60:
                break
    rows = [[[int(v * 255) for v in mb.rgba(c)[:3]] + [255] if c else [0, 0, 0, 0] for c in row] for row in px]
    mb.write_png(path, T * 4, T, rows)


def asphalt(base, dk, lt, ag, crack, cracks=5, n=128):
    """A road surface tile (128 px for 4 m): fine noise, aggregate specks, a few branching cracks."""
    def paint(rng):
        c = Canvas(n, n, base)
        c.noise(0, 0, n, n, [dk, lt], 0.3, rng)
        for _ in range(n * n // 40):
            c.put(rng.randrange(n), rng.randrange(n), ag)
        c.blotch([dk], 10, rng, size=(4, 10))
        for _ in range(cracks):   # a crack: a wandering line of dark pixels, sometimes forking
            x, y = rng.randrange(n), rng.randrange(n)
            dx, dy = rng.choice(((1, 0), (0, 1), (1, 1), (1, -1)))
            for _ in range(rng.randrange(20, 50)):
                c.put(x % n, y % n, crack)
                if rng.random() < 0.35:
                    x += rng.choice((-1, 0, 1)) if dx == 0 else 0
                    y += rng.choice((-1, 0, 1)) if dy == 0 else 0
                x, y = x + dx, y + dy
                if rng.random() < 0.05:
                    dx, dy = dy, dx
        return c
    return paint


ROADS = {   # look: (surface, patch)
    "b": asphalt("ab_base", "ab_dk", "ab_lt", "ab_ag", "ab_crack", cracks=7),
    "c": asphalt("ac_base", "ac_dk", "ac_lt", "ac_ag", "ac_crack", cracks=3),
    "d": asphalt("ad_base", "ad_dk", "ad_lt", "ad_ag", "ad_crack", cracks=9),
}
ROAD_PATCH = asphalt("ap_base", "ap_dk", "ap_lt", "ab_ag", "ac_crack", cracks=1)


def save(path, canvas, name):
    rows = mb.styled(canvas, random.Random(name))
    mb.write_png(path, len(rows[0]), len(rows), rows)


def dither(path):
    """64 x 64 noise, for the roads' pixel-sharp wear (mips average it out far off)."""
    rng = random.Random("ground dither")
    rows = [[[v, v, v, 255] for v in (rng.randrange(256) for _ in range(64))] for _ in range(64)]
    mb.write_png(path, 64, 64, rows)


def macro(path, n=128):
    """Smooth tiling value noise for the roads' big patches."""
    rng = random.Random("ground macro")
    g = 8
    pts = [[rng.random() for _ in range(g)] for _ in range(g)]

    def at(x, y):
        fx, fy = x / n * g, y / n * g
        i, j = int(fx), int(fy)
        u, v = fx - i, fy - j
        u, v = u * u * (3 - 2 * u), v * v * (3 - 2 * v)
        a, b = pts[j % g][i % g], pts[j % g][(i + 1) % g]
        c, d = pts[(j + 1) % g][i % g], pts[(j + 1) % g][(i + 1) % g]
        return (a + (b - a) * u) * (1 - v) + (c + (d - c) * u) * v
    rows = []
    for y in range(n):
        row = []
        for x in range(n):
            v = 0.65 * at(x, y) + 0.35 * at((x * 2) % n, (y * 2) % n)
            k = max(0, min(255, int(v * 255)))
            row.append([k, k, k, 255])
        rows.append(row)
    mb.write_png(path, n, n, rows)


def main():
    os.makedirs(OUT, exist_ok=True)
    write("grass_a", grass(11, 430, 7))
    write("grass_b", grass(47, 430, 3))
    write("earth", bare(EARTH, 21, ("8d8678", "7a7468"), 26, wisps=6))
    write("mud", bare(MUD, 31, ("6d6557",), 8))
    write("scorch", bare(SCORCH, 41, ("6d6660", "332e2a"), 22))
    write("gravel", bare(GRAVEL, 51, ("98928a", "8a8478", "a39c8c", "6d675c"), 420))
    write("drift", drift())
    write("tufts", tufts())
    dither(os.path.join(OUT, "dither.png"))
    macro(os.path.join(OUT, "macro.png"))
    leaves(os.path.join(OUT, "leaves.png"))
    for look, painter in ROADS.items():
        save(os.path.join(OUT, f"road_{look}.png"), painter(random.Random(f"road {look}")), f"road {look}")
    save(os.path.join(OUT, "road_patch.png"), ROAD_PATCH(random.Random("road patch")), "road patch")
    print("ground textures written")


if __name__ == "__main__":
    main()
