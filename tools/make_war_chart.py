#!/usr/bin/env python3
"""Paints the war table's chart (MapSelect, 0.41.24): the Bloxov border region from above, in big pixels like the rest of
the game. Hills with contour lines, the coast and the sea's depth lines, the river and the lake, roads, the Novarra/Exion
border, and a little drawing where each raid map is. The spots match MapSelect.INFO's "at".
  python3 tools/make_war_chart.py     (needs numpy and pillow) -> assets/textures/war_table/chart.png
"""
import pathlib

import numpy as np
from PIL import Image, ImageDraw

W, H = 432, 360
OUT = pathlib.Path(__file__).resolve().parent.parent / "assets/textures/war_table/chart.png"
rng = np.random.default_rng(41)
PARK, TOWN, SHIP = (176, 112), (170, 268), (330, 214)


def noise(cell):
    """Smooth random hills, `cell` pixels apart, 0..1."""
    g = rng.random((H // cell + 3, W // cell + 3))
    y, x = np.mgrid[0:H, 0:W] / cell
    i, j = y.astype(int), x.astype(int)
    fy, fx = y - i, x - j
    fy, fx = fy * fy * (3 - 2 * fy), fx * fx * (3 - 2 * fx)
    top = g[i, j] * (1 - fx) + g[i, j + 1] * fx
    low = g[i + 1, j] * (1 - fx) + g[i + 1, j + 1] * fx
    return top * (1 - fy) + low * fy


def near(at, reach):
    y, x = np.mgrid[0:H, 0:W]
    return np.clip(1 - np.hypot(x - at[0], y - at[1]) / reach, 0, 1)


def path(points):
    """A smooth line through the points."""
    out = []
    for k in range(len(points) - 1):
        p0, p1, p2, p3 = (np.array(points[min(max(k + d, 0), len(points) - 1)], float) for d in (-1, 0, 1, 2))
        for t in np.linspace(0, 1, 24, endpoint=False):
            out.append(tuple(0.5 * (2 * p1 + (p2 - p0) * t + (2 * p0 - 5 * p1 + 4 * p2 - p3) * t * t
                                    + (3 * p1 - p0 - 3 * p2 + p3) * t ** 3)))
    return out + [tuple(points[-1])]


yy, xx = np.mgrid[0:H, 0:W]
height = 0.55 * noise(72) + 0.3 * noise(34) + 0.15 * noise(15)
coast = 262 + 26 * np.sin(yy / 47.0) + 12 * np.sin(yy / 17.0 + 1) + 34 * (noise(26) - 0.5)
land = (coast - xx) / 60.0                      # (over 0 = land; it climbs away from the water)
height = height * np.clip(land, 0, 1) ** 0.6 + 0.22 * np.clip((120 - xx) / 120.0, 0, 1)
for spot in (PARK, TOWN):                        # flat ground where the places are
    k = near(spot, 62) ** 0.7
    height = height * (1 - k) + 0.3 * k
is_land = land > 0
lake = near((132, 134), 27) + 0.35 * (noise(12) - 0.5) > 0.32
is_land &= ~lake

# the ground: colour by height in steps, lit from the north-west
ramp = np.array([(84, 88, 58), (92, 95, 62), (103, 101, 66), (117, 108, 72), (132, 117, 80), (148, 130, 92), (163, 146, 108)], float)
level = np.clip(((height - 0.16) / 0.62 * len(ramp)).astype(int), 0, len(ramp) - 1)
img = ramp[level]
gy, gx = np.gradient(height)
img = img * (1 + np.clip(-(gx + gy) * 9, -0.28, 0.28))[..., None]
fine = (height * 30).astype(int)
edge = (fine != np.roll(fine, 1, 0)) | (fine != np.roll(fine, 1, 1))
img[edge] *= 0.86
bold = (fine // 5 != np.roll(fine // 5, 1, 0)) | (fine // 5 != np.roll(fine // 5, 1, 1))
img[bold] *= 0.86
# woods, in clumps
trees = (noise(18) > 0.62) & (height < 0.5) & (land > 0.25) & (near(PARK, 34) == 0) & (near(TOWN, 38) == 0)
dots = trees & ((xx + 2 * (yy // 3 % 2)) % 4 < 2) & (yy % 3 < 2)
img[dots] = (58, 72, 44)

# the sea: darker with depth, with depth lines, and surf along the coast
sea = np.array([(74, 116, 132), (57, 97, 118), (45, 80, 103), (36, 66, 90), (30, 55, 78)], float)
depth = np.clip(-land * 1.6 + 0.35 * (noise(40) - 0.5), 0, 3.99)
water = sea[np.clip(depth.astype(int) + (depth > 0.35), 0, 4)]
lines = (depth * 2).astype(int)
water[(lines != np.roll(lines, 1, 0)) | (lines != np.roll(lines, 1, 1))] *= 1.12
ripple = (noise(5) > 0.8) & (yy % 5 == 0)
water[ripple] *= 1.1
water[lake] = sea[1]
img = np.where(is_land[..., None], img, water)
shore = is_land & ~(np.roll(is_land, 2, 1) & np.roll(is_land, -2, 1) & np.roll(is_land, 2, 0) & np.roll(is_land, -2, 0))
img[shore & (xx > 3) & (yy > 3) & (xx < W - 4) & (yy < H - 4)] = (190, 172, 122)
picture = Image.fromarray(np.clip(img, 0, 255).astype("uint8"))
d = ImageDraw.Draw(picture)

RIVER, DARK, ROAD = (70, 110, 126), (34, 32, 26), (201, 186, 148)
d.line(path([(0, 214), (40, 204), (78, 214), (112, 200), (150, 206), (196, 196), (236, 208), (282, 204)]), RIVER, 4)
d.line(path([(132, 150), (136, 176), (126, 204)]), RIVER, 2)
roads = [[(0, 300), (60, 282), (120, 274), TOWN, (214, 262), (250, 238), (246, 214)],
         [TOWN, (166, 236), (184, 204), (180, 160), PARK, (190, 84), (170, 40), (176, 0)],
         [TOWN, (186, 306), (178, 334), (190, 360)], [(0, 92), (60, 84), (118, 96), PARK]]
for r in roads:
    d.line(path(r), DARK, 4)
for r in roads:
    d.line(path(r), ROAD, 2)
# the border: red dashes either side of nothing
border = path([(92, 0), (84, 46), (52, 104), (66, 158), (104, 186), (128, 236), (118, 300), (134, 360)])
for k in range(0, len(border) - 6, 9):
    d.line(border[k:k + 6], DARK, 4)
    d.line(border[k:k + 6], (196, 74, 52), 2)


def block(x, y, w, h, roof, tall=2):
    d.rectangle((x + 2, y + 2, x + w + 2, y + h + tall + 1), (40, 40, 30))
    d.rectangle((x, y, x + w, y + h + tall), tuple(int(c * 0.6) for c in roof))
    d.rectangle((x, y, x + w, y + h), roof)


# Frontlines: a border town's blocks round the crossroads, some burnt out, and smoke
for x, y, w, h, c in ((-28, -17, 9, 6, 0), (-15, -20, 7, 8, 1), (6, -20, 11, 6, 2), (21, -15, 7, 7, 0), (-30, 9, 7, 8, 1),
                      (-19, 8, 10, 6, 2), (-4, 11, 7, 7, 0), (8, 7, 12, 8, 1), (24, 4, 8, 6, 2), (-10, 24, 9, 6, 1),
                      (18, 21, 8, 5, 0), (-26, 22, 8, 5, 3), (30, -26, 6, 5, 3)):
    block(TOWN[0] + x, TOWN[1] + y, w, h, [(176, 84, 58), (188, 176, 146), (120, 126, 128), (62, 56, 50)][c])
for k, (x, y, r) in enumerate(((-20, 14, 3), (-17, 6, 4), (-12, -3, 5), (-5, -12, 6))):
    d.ellipse((TOWN[0] + x - r, TOWN[1] + y - r - 6, TOWN[0] + x + r, TOWN[1] + y + r - 6), (58 + 8 * k, 54 + 8 * k, 50 + 8 * k))
# The Park: the wheel, the coaster's track, the drop tower, striped tents
px, py = PARK
d.line(path([(px - 34, py + 4), (px - 28, py - 14), (px - 18, py + 2), (px - 10, py - 9), (px - 2, py + 4)]), DARK, 3)
d.line(path([(px - 34, py + 3), (px - 28, py - 15), (px - 18, py + 1), (px - 10, py - 10), (px - 2, py + 3)]), (214, 96, 62), 1)
d.line((px + 18, py + 12, px + 10, py + 25, px + 26, py + 25, px + 18, py + 12), DARK, 2)
d.ellipse((px + 5, py - 1, px + 31, py + 25), None, DARK, 4)
d.ellipse((px + 6, py, px + 30, py + 24), None, (226, 206, 160), 2)
for a in range(0, 360, 45):
    x, y = px + 18 + 12 * np.cos(np.radians(a)), py + 12 + 12 * np.sin(np.radians(a))
    d.line((px + 18, py + 12, x, y), (176, 158, 120))
    d.rectangle((x - 1, y - 1, x + 1, y + 1), [(214, 96, 62), (84, 164, 156)][a // 45 % 2])
block(px + 5, py - 24, 5, 14, (188, 176, 146), 4)
d.rectangle((px + 3, py - 26, px + 12, py - 23), (214, 96, 62))
for x, y, c in ((-24, 12, (84, 164, 156)), (-12, 16, (214, 96, 62))):
    d.rectangle((px + x, py + y, px + x + 9, py + y + 8), (226, 214, 180), DARK)
    for k in (1, 5):
        d.rectangle((px + x + k, py + y + 1, px + x + k + 1, py + y + 7), c)
# Riptide: The Landing's quay, the drillship with its derrick, the light, and Site Zero's outline on the sea bed
sx, sy = SHIP
d.rectangle((sx - 62, sy - 26, sx - 40, sy + 26), (140, 140, 134), DARK)
d.rectangle((sx - 40, sy - 3, sx - 12, sy + 1), (140, 140, 134), DARK)
for y, c in ((-22, (176, 84, 58)), (-14, (70, 120, 160)), (-6, (96, 130, 84)), (8, (70, 120, 160)), (16, (176, 84, 58))):
    d.rectangle((sx - 58, sy + y, sx - 49, sy + y + 4), c, DARK)
hull = [(sx, sy - 44), (sx + 9, sy - 32), (sx + 9, sy + 36), (sx + 5, sy + 40), (sx - 5, sy + 40), (sx - 9, sy + 36), (sx - 9, sy - 32)]
d.polygon([(x + 3, y + 4) for x, y in hull], (24, 42, 60))
d.polygon(hull, (168, 66, 54), DARK)
d.polygon([(sx, sy - 38), (sx + 6, sy - 30), (sx + 6, sy + 35), (sx - 6, sy + 35), (sx - 6, sy - 30)], (150, 152, 148))
d.rectangle((sx - 6, sy - 10, sx + 6, sy + 2), (226, 186, 66), DARK)
d.line((sx - 6, sy - 10, sx + 6, sy + 2), DARK)
d.line((sx + 6, sy - 10, sx - 6, sy + 2), DARK)
d.rectangle((sx - 6, sy + 20, sx + 6, sy + 32), (226, 224, 212), DARK)
for k in range(0, 60, 6):
    d.line((sx + 20, sy - 30 + k, sx + 20, sy - 28 + k), (150, 196, 206))
    d.line((sx + 46, sy - 30 + k, sx + 46, sy - 28 + k), (150, 196, 206))
for k in range(0, 27, 6):
    d.line((sx + 20 + k, sy - 30, sx + 22 + k, sy - 30), (150, 196, 206))
    d.line((sx + 20 + k, sy + 28, sx + 22 + k, sy + 28), (150, 196, 206))

# printed on paper: fold lines and worn edges
a = np.asarray(picture).astype(float)
for x in (W // 3, 2 * W // 3):
    a[:, x] *= 0.84
    a[:, x + 1] *= 1.1
a[H // 2] *= 0.84
a[H // 2 + 1] *= 1.1
gone = np.minimum.reduce([xx, yy, W - 1 - xx, H - 1 - yy]) / 70.0
a *= (0.62 + 0.38 * np.clip(gone, 0, 1))[..., None]
OUT.parent.mkdir(parents=True, exist_ok=True)
Image.fromarray(np.clip(a, 0, 255).astype("uint8")).save(OUT)
print(OUT, OUT.stat().st_size)
