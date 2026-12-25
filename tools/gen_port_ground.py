#!/usr/bin/env python3
"""Riptide's paving (0.41.43, owner: "they're just like all the same texture ... give it some more variety"): what the
port's ground is made of, and the paint, repairs, stains and weeds on it. Looks only: nothing here changes a collision
box, and every surface is a hard one, so the footsteps (concrete) still fit.

Writes two pictures that assets/shaders/port_ground.gdshader reads:
  assets/textures/ground/port_tiles.png  4 x 4 surfaces, each 64 x 64 texels = 4 x 4 m (TILES below, in order);
                                         a last row holds each one's average colour
  assets/textures/ground/port_map.png    one texel per CELL metres over the port. Red: which surface. Green: how light
                                         (128 = as painted). Blue: paint on top (PAINTS below; 0 = none)

    python3 tools/gen_port_ground.py      then: godot --headless --import

The buildings' footprints come from the model scripts' BUILDINGS tables, so grime and weeds follow the walls.
"""
import math
import os
import random
import sys

import numpy as np
from PIL import Image, ImageDraw, ImageFont

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
sys.path.insert(0, os.path.join(ROOT, "art_source", "scripts"))
OUT = os.path.join(ROOT, "assets", "textures", "ground")
X0, Z0, X1, Z1, CELL = -180.0, -180.0, -28.0, 180.0, 0.25      # (port_ground.tres holds the same corner and cell)
W, H = int((X1 - X0) / CELL), int((Z1 - Z0) / CELL)
rng = np.random.default_rng(41)
rnd = random.Random(41)


# ------------------------------------------------------------------------------------------------ the surfaces
def rgb(h):
    return np.array([int(h[i:i + 2], 16) for i in (0, 2, 4)], float)


def speckle(t, colours, chance, r):
    """Single texels of other colours, as on every other texture in the game."""
    m = r.random((64, 64)) < chance
    pick = r.integers(0, len(colours), (64, 64))
    for i, c in enumerate(colours):
        t[m & (pick == i)] = rgb(c)


def blotch(t, colours, n, r, size=(2, 6)):
    for _ in range(n):
        x, y, w, h = r.integers(64), r.integers(64), r.integers(*size), r.integers(*size)
        c = rgb(colours[r.integers(len(colours))])
        for j in range(h):
            for i in range(w):
                if (i in (0, w - 1)) + (j in (0, h - 1)) < 2 or r.random() < 0.5:
                    t[(y + j) % 64, (x + i) % 64] = c


def crack(t, colour, n, r, length=(12, 30)):
    for _ in range(n):
        x, y = r.integers(64), r.integers(64)
        for _ in range(r.integers(*length)):
            t[y % 64, x % 64] = rgb(colour)
            x += r.choice((-1, 0, 1, 1))
            y += r.choice((0, 1))


def base(colour):
    t = np.zeros((64, 64, 3))
    t[:] = rgb(colour)
    return t


def slab(r):
    """The port's own 4 m slabs (0.40.4), as they were."""
    return np.array(Image.open(os.path.join(OUT, "port_concrete.png")).convert("RGB"), float)


def slab_old(r):
    """The first harbour's concrete: 2 m slabs poured by hand, warmer, cracked, weeds in the joints."""
    t = base("8b8370")
    for j in range(2):
        for i in range(2):
            t[j * 32:j * 32 + 32, i * 32:i * 32 + 32] = rgb(("8b8370", "847c69", "928a76", "887e6b")[j * 2 + i])
    speckle(t, ["7c7463", "988f7c"], 0.16, r)
    crack(t, "5d574a", 5, r)
    for k in (0, 32):
        t[k, :] = rgb("5d574a")
        t[:, k] = rgb("5d574a")
        for _ in range(26):
            a, o = r.integers(64), r.integers(-1, 2)
            t[(k + o) % 64, a] = rgb("5f6b45")
            t[a - 1, (k + o) % 64] = rgb("6b7650")
    return t


def asphalt(r):
    t = base("4b4d4e")
    speckle(t, ["434546", "55575a", "5e5f5e"], 0.3, r)
    blotch(t, ["424445", "515355"], 10, r, (3, 9))
    crack(t, "36383a", 3, r)
    return t


def asphalt_worn(r):
    """Asphalt gone pale and brown under the lorries, the stones showing."""
    t = base("6a665e")
    speckle(t, ["5f5b54", "76726a", "807a6e", "555450"], 0.36, r)
    blotch(t, ["615d56", "726e65"], 12, r, (3, 9))
    crack(t, "4a4844", 5, r)
    return t


def setts(r):
    """Granite setts, 50 x 25 cm in staggered rows: the old quay's paving."""
    t = base("4f4c45")
    tones = ["7b756a", "716b61", "857e71", "6c6860", "7f7567", "74706a"]
    for row in range(16):
        off = 4 if row % 2 else 0
        for col in range(8):
            c = rgb(tones[r.integers(len(tones))])
            for y in range(row * 4, row * 4 + 3):
                for x in range(col * 8 + off, col * 8 + off + 7):
                    t[y, x % 64] = c
            t[row * 4, (col * 8 + off + r.integers(1, 6)) % 64] = c * 1.09
    speckle(t, ["5e5a52"], 0.05, r)
    return t


def pavers(r):
    """Brick paving, 50 x 25 cm: the squares in front of the offices."""
    t = base("5d4a40")
    tones = ["8a6655", "825f50", "926d5b", "7b5a4c", "8d6b59"]
    for by in range(8):
        for bx in range(8):
            c1, c2 = rgb(tones[r.integers(5)]), rgb(tones[r.integers(5)])
            if (bx + by) % 2:
                t[by * 8:by * 8 + 7, bx * 8:bx * 8 + 3], t[by * 8:by * 8 + 7, bx * 8 + 4:bx * 8 + 7] = c1, c2
            else:
                t[by * 8:by * 8 + 3, bx * 8:bx * 8 + 7], t[by * 8 + 4:by * 8 + 7, bx * 8:bx * 8 + 7] = c1, c2
    speckle(t, ["6f5345", "9a7a68"], 0.07, r)
    return t


def planks(r):
    """Wharf timbers, 50 cm wide, silvered by the salt."""
    t = base("7a6d5c")
    tones = ["7a6d5c", "857866", "6f6252", "807461", "75695a"]
    for k in range(8):
        t[k * 8:k * 8 + 8] = rgb(tones[r.integers(5)])
        for _ in range(5):
            x, y, n = r.integers(64), k * 8 + r.integers(1, 7), r.integers(6, 20)
            t[y, [(x + i) % 64 for i in range(n)]] = rgb("665a4b")
        j = r.integers(64)
        t[k * 8:k * 8 + 8, j] = rgb("453c32")
        for y in (2, 5):
            t[k * 8 + y, (j + 2) % 64] = t[k * 8 + y, (j - 2) % 64] = rgb("4b4a48")
        t[k * 8] = rgb("453c32")
    return t


def ballast(r):
    t = base("67625a")
    speckle(t, ["565149", "777166", "4a4640", "857c6f"], 0.6, r)
    return t


def yard(r):
    """Working yard concrete: the slabs under years of oil, rust and scale."""
    t = slab(r) * np.array([0.86, 0.82, 0.78])
    blotch(t, ["675f55", "6f665b", "7a6a58"], 10, r, (3, 9))
    speckle(t, ["7d5f47", "5f5850"], 0.05, r)
    return t


def moss(r):
    """Where nobody drives: concrete under moss and weeds."""
    t = slab_old(r)
    blotch(t, ["6b7450", "626c49", "747b59", "7b7a60"], 30, r, (3, 9))
    speckle(t, ["566040", "808766"], 0.14, r)
    return t


def pale(r):
    """New concrete, poured in bays 4 x 2 m, swept clean."""
    t = base("a19c8f")
    speckle(t, ["98938a", "a9a497"], 0.12, r)
    t[0], t[32], t[:, 0] = rgb("79756b"), rgb("79756b"), rgb("79756b")
    return t


def tread(r):
    """Steel road plates."""
    t = base("6b6862")
    for y in range(64):
        for x in range(64):
            if (x + y * 2) % 8 == 0:
                t[y, x] = rgb("7a766f")
    speckle(t, ["7d5a41", "5b5852"], 0.1, r)
    t[0], t[:, 0], t[32], t[:, 32] = rgb("45433f"), rgb("45433f"), rgb("45433f"), rgb("45433f")
    return t


SLAB, OLD, ASPHALT, WORN, SETTS, PAVERS, PLANKS, BALLAST, YARD, MOSS, PALE, TREAD = range(12)
TILES = [slab, slab_old, asphalt, asphalt_worn, setts, pavers, planks, ballast, yard, moss, pale, tread]
YELLOW, WHITE, RED, STEEL, DARK, BLUE = range(1, 7)            # (PAINTS: the shader's `paints`, in this order)


def write_tiles():
    sheet = np.zeros((257, 256, 3))
    for i, f in enumerate(TILES):
        t = f(np.random.default_rng(100 + i))
        y, x = i // 4 * 64, i % 4 * 64
        sheet[y:y + 64, x:x + 64] = t
        sheet[256, i] = t.mean((0, 1))                          # (its average: what it fades to far off)
    Image.fromarray(np.clip(sheet, 0, 255).astype(np.uint8)).save(os.path.join(OUT, "port_tiles.png"))


# ------------------------------------------------------------------------------------------------ the map
kind = np.zeros((H, W), np.uint8)
light = np.full((H, W), 128.0)
paint = np.zeros((H, W), np.uint8)
gx = X0 + (np.arange(W) + 0.5) * CELL
gz = Z0 + (np.arange(H) + 0.5) * CELL


def cells(x0, x1, z0, z1):
    return (slice(max(0, round((z0 - Z0) / CELL)), max(0, round((z1 - Z0) / CELL))),
            slice(max(0, round((x0 - X0) / CELL)), max(0, round((x1 - X0) / CELL))))


def noise(size, seed):
    """Smooth noise -1..1, `size` metres a wave."""
    r = np.random.default_rng(seed)
    n = int(size / CELL)
    g = r.random((H // n + 3, W // n + 3)) * 2 - 1
    yi, xi = np.arange(H) / n, np.arange(W) / n
    y0, x0 = yi.astype(int), xi.astype(int)
    fy, fx = (yi - y0)[:, None], (xi - x0)[None]
    fy, fx = fy * fy * (3 - 2 * fy), fx * fx * (3 - 2 * fx)
    a, b = g[np.ix_(y0, x0)], g[np.ix_(y0, x0 + 1)]
    c, d = g[np.ix_(y0 + 1, x0)], g[np.ix_(y0 + 1, x0 + 1)]
    return (a * (1 - fx) + b * fx) * (1 - fy) + (c * (1 - fx) + d * fx) * fy


def lay(what, x0, x1, z0, z1, ragged=0.0):
    """A surface over a rectangle; ragged = metres its edge is bitten into."""
    s = cells(x0, x1, z0, z1)
    if not ragged:
        kind[s] = what
        return
    zz, xx = np.meshgrid(gz[s[0]], gx[s[1]], indexing="ij")
    edge = np.minimum(np.minimum(xx - x0, x1 - xx), np.minimum(zz - z0, z1 - zz))
    kind[s] = np.where(edge > (rough[s] * 0.5 + 0.5) * ragged, what, kind[s])


rough = noise(1.0, 5) * 0.6 + noise(3.0, 6) * 0.4


def footprints():
    import make_riptide_north as N
    import make_riptide_plaza as P
    import make_riptide_quay as Q
    import make_riptide_south as S
    out = []
    for m in (N, P, Q, S):
        for info in getattr(m, "BUILDINGS", {}).values():
            out += [r for r in info[0] if r[0] < X1]
    return out + [(-112.0, -72.0, 38.0, 54.0)]                  # (the silos)


def near_walls(feet, far):
    """Metres to the nearest building wall (0 inside)."""
    d = np.full((H, W), far)
    for x0, x1, z0, z1 in feet:
        s = cells(x0 - far, x1 + far, z0 - far, z1 + far)
        zz, xx = np.meshgrid(gz[s[0]], gx[s[1]], indexing="ij")
        dx = np.maximum(np.maximum(x0 - xx, xx - x1), 0)
        dz = np.maximum(np.maximum(z0 - zz, zz - z1), 0)
        d[s] = np.minimum(d[s], np.hypot(dx, dz))
    return d


def line(colour, x0, x1, z0, z1, wear=0.35, dash=None):
    """A painted line (a rectangle): worn away in places; dash = (painted, gap) metres along its longer side."""
    s = cells(x0, x1, z0, z1)
    keep = rng.random(paint[s].shape) > wear * (0.5 + 0.5 * wearing[s])
    if dash:
        long_z = z1 - z0 > x1 - x0
        along = (gz[s[0]] - z0)[:, None] if long_z else (gx[s[1]] - x0)[None, :]
        keep &= (along % sum(dash)) < dash[0]
    paint[s] = np.where(keep, colour, paint[s])


wearing = np.clip(noise(4.0, 9) * 1.6 + 0.6, 0, 2)


def frame(colour, x0, x1, z0, z1, w=0.25, **k):
    line(colour, x0, x1, z0, z0 + w, **k)
    line(colour, x0, x1, z1 - w, z1, **k)
    line(colour, x0, x0 + w, z0, z1, **k)
    line(colour, x1 - w, x1, z0, z1, **k)


def hatch(colour, x0, x1, z0, z1, step=1.5, w=0.5):
    """A keep-clear box: slanted stripes in a frame."""
    s = cells(x0, x1, z0, z1)
    zz, xx = np.meshgrid(gz[s[0]], gx[s[1]], indexing="ij")
    on = ((xx + zz) % step < w) & (rng.random(xx.shape) > 0.16 * wearing[s])
    paint[s] = np.where(on, colour, paint[s])
    frame(colour, x0, x1, z0, z1)


def words(text, x, z, colour=WHITE, turn=0, scale=1):
    """Stencilled words, the middle at (x, z); turn = quarter turns."""
    font = ImageFont.load_default_imagefont()
    w, h = font.getbbox(text)[2:]
    im = Image.new("L", (w, h))
    ImageDraw.Draw(im).text((0, 0), text, fill=255, font=font)
    a = np.array(im) > 100
    a = np.rot90(a[a.any(1)][:, a[a.any(1)].any(0)].repeat(scale, 0).repeat(scale, 1), turn)
    j, i = round((z - Z0) / CELL) - a.shape[0] // 2, round((x - X0) / CELL) - a.shape[1] // 2
    s = (slice(j, j + a.shape[0]), slice(i, i + a.shape[1]))
    keep = a & (rng.random(a.shape) > 0.10 * wearing[s])
    paint[s] = np.where(keep, colour, paint[s])


def stain(x, z, r, dark):
    s = cells(x - r * 1.3, x + r * 1.3, z - r * 1.3, z + r * 1.3)
    zz, xx = np.meshgrid(gz[s[0]], gx[s[1]], indexing="ij")
    d = np.hypot(xx - x, zz - z) / r + rough[s] * 0.35
    light[s] -= np.clip(1.1 - d, 0, 0.6) * dark


def patches(what, area, n, size=(1.5, 5.0)):
    """Repairs: a trench or a square cut out and filled with something else."""
    x0, x1, z0, z1 = area
    for _ in range(n):
        w, h = rnd.uniform(*size), rnd.uniform(*size)
        x, z = rnd.uniform(x0, x1 - w), rnd.uniform(z0, z1 - h)
        lay(what, x, x + w, z, z + h)


def tracks(points, gauge=1.75, w=0.5, dark=15):
    """Tyre marks along a road."""
    for (xa, za), (xb, zb) in zip(points, points[1:]):
        n = int(math.hypot(xb - xa, zb - za) / 0.2)
        nx, nz = -(zb - za) / (n * 0.2), (xb - xa) / (n * 0.2)
        seen = np.zeros((H, W), bool)
        for k in range(n + 1):
            x, z = xa + (xb - xa) * k / n, za + (zb - za) * k / n
            wob = math.sin(k * 0.05 + xa) * 0.4
            for side in (-1, 1):
                px, pz = x + nx * (side * gauge / 2 + wob), z + nz * (side * gauge / 2 + wob)
                seen[cells(px - w / 2, px + w / 2, pz - w / 2, pz + w / 2)] = True
        light[seen] -= dark * np.clip(0.8 + rough[seen] * 0.6, 0, 1)


def port():
    feet = footprints()
    # the ground, part by part, north to south
    lay(MOSS, -180, -28, -180, -166)                             # the shore behind the cannery and the lighthouse
    lay(OLD, -68, -28, -180, -128, 3)                            # the cove
    lay(SETTS, -154, -94, -174, -129.5, 1)                       # the old fish quay round the cannery
    lay(PLANKS, -146, -92, -177, -166)                           # its wharf along the north side
    lay(YARD, -95, -64, -160, -127)                              # the fuel depot, inside its bund and round it
    lay(SETTS, -66, -46, -158, -128, 1)                          # the way up to the lighthouse
    lay(ASPHALT, -153, -28, -129.5, -111.5, 0.5)                 # the north street
    lay(PAVERS, -120, -96, -126, -110.5)                         # the clinic's forecourt
    lay(WORN, -152, -62, -111, -42, 0.5)                         # the container terminal
    lay(PAVERS, -137, -78, -38, -4)                              # Harbor Tower's square
    lay(SETTS, -78, -34, -22, 24, 0.5)                           # round the customs hall
    lay(PAVERS, -128, -98, 4, 28)                                # the canteen's yard
    lay(WORN, -98, -78, 4, 34, 0.5)                              # the garage's yard
    lay(OLD, -136, -62, 34, 95, 1)                               # the grain terminal
    lay(WORN, -153, -134, -60, 92, 0.5)                          # the lane beside the rails
    lay(ASPHALT, -153, -62, 95, 103, 0.5)                        # the south street
    lay(YARD, -153, -62, 103, 180, 1)                            # the shipyard
    lay(PALE, -118, -62, 136, 163)                               # its slip
    lay(MOSS, -180, -160, -180, 180, 4)                          # the strip inside the fence
    lay(OLD, -174, -164, -180, 180, 3)
    lay(BALLAST, -160, -152.5, -180, 180, 0.5)                   # the railway
    lay(ASPHALT, -180, -76, -4, 4)                               # (the road: the plaza's model lies over it)
    lay(PALE, -42, -28, -128, 180)                               # the quay apron
    lay(SLAB, -36.5, -33.5, -128, 180)
    # repairs, everywhere people drove
    patches(ASPHALT, (-152, -62, -111, -42), 26)
    patches(SLAB, (-152, -62, -111, -42), 16)
    patches(WORN, (-153, -30, -129, -112), 14)
    patches(ASPHALT, (-153, -134, -60, 92), 14, (1.5, 4))
    patches(SLAB, (-134, -62, 34, 95), 14)
    patches(ASPHALT, (-134, -44, 34, 95), 10)
    patches(TREAD, (-150, -64, 103, 178), 9, (2, 3))
    patches(ASPHALT, (-150, -64, 103, 178), 14)
    patches(OLD, (-64, -42, -128, 180), 22, (2, 7))
    patches(ASPHALT, (-64, -42, -128, 180), 12)
    patches(OLD, (-152, -96, -166, -130), 5, (2, 4))
    patches(TREAD, (-62, -40, -110, 170), 7, (2, 3))
    for n in range(6):                                           # trenches dug for cables, filled in with asphalt
        z = rnd.uniform(-120, 170)
        lay(ASPHALT, -62, -42, z, z + 0.75)
    # light and dark: slow drifts, grime along the walls, weeds at their foot, tyres, oil
    light[:] += noise(14, 1) * 10 + noise(5, 2) * 6 + noise(1.5, 3) * 3
    d = near_walls(feet, 4.0)
    light[:] -= np.clip(1 - d / 2.5, 0, 1) * 20 * (0.7 + 0.3 * rough)
    weeds = (d > 0) & (d < 0.5 + 0.75 * noise(3, 11)) & (kind != BALLAST)
    kind[weeds] = MOSS
    green = (noise(6, 12) + 0.5 * noise(1.5, 13) > 0.78) & np.isin(kind, (SLAB, OLD, SETTS, YARD))
    kind[green] = MOSS
    tracks([(-150, -127), (-120, -127.5), (-98, -127), (-72, -127.5), (-32, -127)])
    tracks([(-150, -112.8), (-118, -110), (-98, -110), (-72, -112), (-44, -118)])
    tracks([(-143, -58), (-143, -10), (-139, 34), (-133, 60), (-133, 92), (-133, 100)])
    tracks([(-150, 99), (-112, 99.5), (-68, 98)])
    tracks([(-66, -110), (-65, -60), (-67, -20)], dark=11)
    tracks([(-67, 24), (-67, 60), (-66, 104), (-61, 140)], dark=11)
    tracks([(-134, -130), (-134, -122)])
    tracks([(-108, -130), (-120, -118), (-118, -112)])
    for z in (-99.0, -85.0, -71.0, -57.0):                       # the terminal's aisles
        tracks([(-150, z), (-64, z)], dark=11)
    for _ in range(170):
        stain(rnd.uniform(-152, -31), rnd.uniform(-126, 178), rnd.uniform(0.4, 1.6), rnd.uniform(24, 60))
    for x, z in [(-86, -150), (-86, -136), (-74, -143)]:         # under the fuel tanks
        stain(x, z, 6.5, 44)
    # the railway: sleepers every 75 cm, two rails
    along = np.floor((gz - Z0) / 0.25) % 3 == 0
    s = cells(-157.5, -154.5, -180, 180)
    paint[s] = np.where(along[:, None], DARK, paint[s])
    for x in (-157.0, -155.25):
        paint[cells(x, x + 0.25, -180, 180)] = STEEL
    paint[cells(-160, -152, -4.5, 4.5)] = 0
    # the quay cranes' rails
    for x in (-39.5, -31.5):
        paint[cells(x, x + 0.25, -128, 180)] = STEEL
        light[cells(x - 0.25, x + 0.5, -128, 180)] -= 14
    line(YELLOW, -41.75, -41.25, -128, 180)
    line(YELLOW, -30.5, -30.0, -128, 180)
    for z in range(-120, 176, 24):
        words(str(1 + (z + 120) // 24), -44.5, z, YELLOW, 1, 2)
    # the north street: yellow edges, a white middle line
    for x0, x1 in ((-152, -120), (-96, -44)):
        line(YELLOW, x0, x1, -111.9, -111.65)
        line(YELLOW, x0, x1, -129.0, -128.75)
    line(WHITE, -134, -44, -127.25, -127.0, dash=(2.0, 3.0))
    hatch(YELLOW, -137, -131, -129.5, -126.5)                    # keep clear: the cannery's gates
    hatch(YELLOW, -111, -105, -129.5, -126.5)
    hatch(RED, -84, -76, -127.5, -124.5)                         # the fuel depot's gate
    words("NO SMOKING", -80, -122.5, RED)
    words("SLOW", -140, -114.8, WHITE, 0, 1)
    words("CLINIC", -108, -123.6, WHITE)
    frame(WHITE, -99, -96.25, -122, -116)
    # the terminal: bays round the stacks, their numbers, the gantry's runway
    for r, z0 in enumerate((-110.0, -96.0, -82.0, -68.0, -54.0)):
        for k, (x0, n) in enumerate([(-142.0, 4), (-112.0, 4), (-82.0, 2)] if r % 2 == 0 else
                                    [(-128.0, 4), (-98.0, 4), (-146.0, 1)]):
            frame(YELLOW, x0 - 0.75, x0 + n * 6 + 0.75, z0 - 0.75, z0 + 8.0)
            words("ABCDE"[r] + str(k + 1), x0 - 2.6, z0 + 3.5, WHITE, 0, 1)
    for x in (-148.0, -64.0):
        line(YELLOW, x - 1.5, x - 1.25, -108, -46)
        line(YELLOW, x + 1.25, x + 1.5, -108, -46)
        paint[cells(x - 0.125, x + 0.125, -108, -46)] = STEEL
    # the plazas: parking bays by the canteen and the garage, a border round the tower's square
    for x in range(-126, -98, 3):
        line(WHITE, x, x + 0.25, 25, 30)
    for z in range(6, 12, 3):
        line(WHITE, -97, -92, z, z + 0.25)
    frame(WHITE, -137, -78, -38, -6, w=0.25, wear=0.6)
    hatch(YELLOW, -91, -85, 30, 33)
    # the transit sheds' lane, the shipyard
    line(WHITE, -64.5, -64.25, -110, 104, dash=(2.0, 3.0))
    hatch(YELLOW, -140, -132, 100, 103.5)
    frame(YELLOW, -119, -61, 134.5, 164.5)
    words("KEEP CLEAR", -90, 133, YELLOW, 0, 1)
    words("SLIP 1", -70, 166.5, WHITE, 0, 2)
    for x0, x1, z0, z1 in feet:                                  # (nothing painted under a building)
        paint[cells(x0, x1, z0, z1)] = 0


def main():
    write_tiles()
    port()
    out = np.dstack([kind, np.clip(light, 0, 255).astype(np.uint8), paint])
    Image.fromarray(out).save(os.path.join(OUT, "port_map.png"))
    print(f"port ground: {W} x {H} cells, {len(TILES)} surfaces")


if __name__ == "__main__":
    main()
