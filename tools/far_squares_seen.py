"""Which triangles of FarSquares' meshes ever show, from tools/far_squares_seen.gd's pictures: python3 far_squares_seen.py <folder>
Writes keep_<square>: a byte a triangle (0 gone, 1 in its square, 2 in the block of four too)."""
import glob
import re
import sys
import numpy as np

IDS = 32 ** 3 - 1
LEAST = 7   # (pixels in some one picture; the game at 1080p shows about half as many)
LEAST_FAR = 28   # (and to be in the blocks of four squares, seen from 1.5 times as far)
# What the 32 steps of a channel come out as in the pictures (the renderer's colour curve is a little off at the dark end).
STEPS = np.array([0, 6, 16, 25, 34, 43, 51, 60, 68, 76, 84, 92] + list(range(100, 252, 8)) + [252])
STEP = np.abs(np.arange(256)[:, None] - STEPS[None]).argmin(1)
folder = sys.argv[1]
names = sorted({re.match(r".*/(\d\d)_", p).group(1) for p in glob.glob(folder + "/*.rgb")})
for name in names:
    files = glob.glob(f"{folder}/{name}_*.rgb")
    parts = max(int(p.split("_")[-3]) for p in files) + 1
    best = np.zeros(parts * IDS, np.int32)
    for p in files:
        part = int(p.split("_")[-3])
        px = np.fromfile(p, np.uint8).reshape(-1, 3).astype(np.int32)
        on = px.max(1) > 1
        k = STEP[px[on]]
        ids = k[:, 0] | k[:, 1] << 5 | k[:, 2] << 10
        n = np.bincount(ids, minlength=IDS + 1)[1:IDS + 1]
        best[part * IDS:(part + 1) * IDS] = np.maximum(best[part * IDS:(part + 1) * IDS], n)
    ((best >= LEAST).astype(np.uint8) + (best >= LEAST_FAR)).tofile(f"{folder}/keep_{name}")
    print(name, int((best >= LEAST).sum()), "show")
