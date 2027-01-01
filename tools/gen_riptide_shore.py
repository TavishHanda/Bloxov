#!/usr/bin/env python3
"""How far each bit of Riptide's sea is from the nearest thing standing in it, as a small picture: the ocean's shader
(assets/shaders/ocean.gdshader) draws foam where that is short. One pixel a metre; 0 = touching, 255 = 8 m or more.
Reads the gray box out of the map, so run it after tools/gen_riptide.py whenever something in the water moved:

    python3 tools/gen_riptide_shore.py
"""
import os
import re

import numpy as np
from PIL import Image

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
X0, Z0, X1, Z1 = -34, -184, 184, 184       # (the shader's shore_box)
REACH = 8.0


def main():
    scene = open(os.path.join(ROOT, "scenes", "maps", "riptide.tscn")).read()
    numbers = re.search(r"^boxes = PackedFloat32Array\((.*)\)$", scene, re.M).group(1)
    boxes = np.array([float(v) for v in numbers.split(",")]).reshape(-1, 10)
    xs, zs = np.meshgrid(np.arange(X0, X1) + 0.5, np.arange(Z0, Z1) + 0.5)
    far = np.full(xs.shape, REACH)
    count = 0
    for cx, cy, cz, sx, sy, sz, yaw, pitch, _, _ in boxes:
        if pitch or abs(cy) > sy / 2 or cx + sx / 2 < X0:     # (only what stands through the surface)
            continue
        c, s = np.cos(np.radians(yaw)), np.sin(np.radians(yaw))
        dx, dz = xs - cx, zs - cz
        off = np.hypot(np.maximum(np.abs(c * dx - s * dz) - sx / 2, 0), np.maximum(np.abs(s * dx + c * dz) - sz / 2, 0))
        far = np.minimum(far, off)
        count += 1
    out = os.path.join(ROOT, "assets", "textures", "water", "riptide_shore.png")
    Image.fromarray((far / REACH * 255 + 0.5).astype(np.uint8), "L").save(out, optimize=True)
    print(f"{count} things in the water -> {out}")


if __name__ == "__main__":
    main()
