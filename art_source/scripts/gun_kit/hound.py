"""The Hound: one picture for the whole gun, painted by paintkit.py. The same node names, places, sight line, muzzle,
grip and magazine as make_gun.py's hound() had, so attachments, reloads, hands and aiming need no change.
(The other guns: guns.py.)
Run: python3 art_source/scripts/gun_kit/hound.py   -> assets/models/guns/hound.glb, then import, tools/gen_layered.gd and
tools/gen_shader_warm.gd (both with a real renderer). Needs gcc once (tracer.c, the corner shadows).
The gun skins are made from this too: run skins.py after a change."""
import math
import os
import sys

import numpy as np

from materials import GUN
from paintkit import Model, bake, chamfer, detail, h, rgb, smooth, write

ROOT = os.path.abspath(os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "..", ".."))
SIGHT = 0.089
MAG = (0.0, -0.045, -0.07)
R = 0.33                      # the magazine's curve


def side(t):
    """-1 left, 1 right, 0 not a side face."""
    return int(np.sign(t.n[0])) if abs(t.n[0]) > 0.9 else 0


def mag_shape(d0, d1, a0, a1, n=7):
    """The magazine's side outline in (z, y): between two arcs, from angle a0 to a1 (degrees)."""
    cz, cy = MAG[2] - R, MAG[1]
    at = lambda r, a: (cz + r * math.cos(math.radians(a)), cy - r * math.sin(math.radians(a)))
    arc = [a0 + (a1 - a0) * k / n for k in range(n + 1)]
    return [at(R + d1, a) for a in arc] + [at(R + d0, a) for a in reversed(arc)]


def build():
    m = Model("hound")
    m.part("Irons").part("Bolt", (0.044, 0.02, -0.1)).part("Mag", MAG).part("Body")
    b = 0.003
    # -- receiver: pressed steel, rolled edges, the front block, the rear block
    m.extrude(chamfer(0.066, 0.088, 0.004, 0.009), "z", -0.178, 0.172, "blued", bevel=0.002)
    m.at((0, 0, -0.2)).extrude(chamfer(0.070, 0.084, 0.006, 0.012), "z", -0.024, 0.027, "blued", bevel=b)
    m.at((0, 0.001, 0.176)).extrude(chamfer(0.060, 0.084, 0.006, 0.012), "z", -0.006, 0.008, "blued", bevel=b)
    m.at()
    # dust cover: a shallow arch with pressed ribs
    cover = [(-0.030, 0.040), (0.030, 0.040), (0.030, 0.0475), (0.0235, 0.0545), (0.013, 0.0575), (-0.013, 0.0575), (-0.0235, 0.0545),
             (-0.030, 0.0475)]
    m.extrude(cover, "z", -0.165, 0.166, "blued", bevel=0.0015)
    for z in (0.03, 0.075, 0.12):
        rib = [(x * 1.03, y + (0.0018 if y > 0.05 else 0.0008)) for x, y in cover]
        m.extrude(rib, "z", z - 0.005, z + 0.005, "blued", bevel=0.0018)
    m.box((0, 0.045, 0.186), (0.014, 0.014, 0.012), "steel", b=0.002)                          # the cover's catch
    # ejection port and the bolt in it (right), the charging handle
    m.box((0.0305, 0.030, -0.045), (0.005, 0.020, 0.105), "hole")
    m.box((0.0312, 0.030, -0.052), (0.0052, 0.015, 0.075), "steel", b=0.001)
    m.part("Bolt")
    m.box((0.040, 0.026, -0.1), (0.02, 0.010, 0.012), "steel", b=0.002)
    m.tube(-0.1, 0.026, 0.044, 0.060, 0.0075, "steel", sides=8, bevel=0.002, axis="x")
    m.part("Body")
    # selector (right): a long pressed lever
    m.extrude([(-0.035, 0.012), (0.10, 0.004), (0.118, 0.010), (0.118, 0.024), (0.10, 0.029), (-0.035, 0.020)], "x", 0.033, 0.0365, "blued",
              bevel=0.001)
    m.box((0.0385, 0.016, -0.028), (0.006, 0.006, 0.010), "blued", b=0.0015)
    m.tube(0.106, 0.0165, 0.0365, 0.040, 0.0065, "steel", sides=8, bevel=0.001, axis="x")
    # -- rear sight: a block with a stepped ramp, the leaf and its slide
    m.extrude([(-0.245, 0.044), (-0.168, 0.044), (-0.168, 0.074), (-0.196, 0.076), (-0.238, 0.066), (-0.245, 0.058)], "x", -0.024, 0.024, "blued",
              bevel=0.003)
    m.part("Irons")
    m.box((0, 0.0775, -0.205), (0.017, 0.004, 0.062), "blued", b=0.001)
    m.box((0, 0.0785, -0.212), (0.024, 0.008, 0.010), "steel", b=0.0015)
    m.box((0, 0.0795, -0.180), (0.026, 0.005, 0.010), "blued")
    for sx in (-1, 1):                                                                          # the notch (as today: 9 mm wide)
        m.box((sx * 0.00875, 0.0855, -0.180), (0.0085, 0.007, 0.010), "blued", b=0.0012)
    m.part("Body")
    # -- gas tube and the wood round it
    m.tube(0, 0.05, -0.405, -0.235, 0.0125, "blued", sides=8)
    up = [(-0.0245, 0.036), (0.0245, 0.036), (0.0255, 0.048), (0.019, 0.061), (0.009, 0.066), (-0.009, 0.066), (-0.019, 0.061), (-0.0255, 0.048)]
    m.extrude(up, "z", -0.388, -0.248, "wood_red", bevel=0.005)
    m.at((0, 0.05, -0.243)).extrude(chamfer(0.050, 0.034, 0.010), "z", -0.006, 0.006, "blued", bevel=0.001)
    m.at()
    # lower handguard: swells for the palm, a ledge along each side
    low = [(-0.024, -0.038), (0.024, -0.038), (0.033, -0.027), (0.035, -0.012), (0.0335, -0.003), (0.0355, 0.002), (0.0345, 0.018), (0.029, 0.030),
           (-0.029, 0.030), (-0.0345, 0.018), (-0.0355, 0.002), (-0.0335, -0.003), (-0.035, -0.012), (-0.033, -0.027)]
    m.extrude(low, "z", -0.386, -0.216, "wood_red", bevel=0.007)
    m.at((0, -0.004, -0.392)).extrude(chamfer(0.070, 0.066, 0.012, 0.018), "z", -0.008, 0.007, "blued", bevel=b)
    m.at()
    m.box((0.036, 0.018, -0.392), (0.006, 0.022, 0.009), "steel", b=0.0015)                     # its lever
    # -- gas block, barrel, rod, front sight, brake
    m.extrude([(-0.442, -0.004), (-0.408, -0.004), (-0.408, 0.062), (-0.424, 0.062), (-0.442, 0.028)], "x", -0.015, 0.015, "blued", bevel=0.003)
    m.tube(0, 0.01, -0.53, -0.395, 0.0115, "blued", sides=8)
    m.box((0, -0.0105, -0.4615), (0.006, 0.006, 0.133), "steel")
    m.tube(0, 0.01, -0.489, -0.452, 0.0165, "blued", sides=8, bevel=0.002)
    m.extrude([(-0.487, 0.018), (-0.454, 0.018), (-0.460, 0.062), (-0.482, 0.062)], "x", -0.0095, 0.0095, "blued", bevel=0.002)
    m.part("Irons")
    m.box((0, 0.0665, -0.47), (0.030, 0.008, 0.016), "blued", b=0.002)
    m.box((0, 0.079, -0.47), (0.0048, 0.020, 0.006), "blued")
    m.box((0, 0.0862, -0.4664), (0.003, 0.003, 0.001), "dot")
    for sx in (-1, 1):                                                                          # ears, leaning in at the top
        m.extrude([(sx * 0.0105, 0.069), (sx * 0.0148, 0.069), (sx * 0.0158, 0.084), (sx * 0.0125, 0.093), (sx * 0.0095, 0.0915),
                   (sx * 0.0118, 0.083)], "z", -0.477, -0.463, "blued")
    m.part("Body")
    m.tube(0, 0.01, -0.560, -0.512, 0.0168, "blued", sides=8)
    m.tube(0, 0.01, -0.5605, -0.5600, 0.0085, "hole", sides=8)
    # -- grip: swells in the palm, flares at the foot
    m.at((0, -0.09, 0.075), pitch=-18)
    m.extrude(chamfer(0.034, 0.047, 0.009), "y", -0.040, 0.052, "grip", along=(0, 1, 0))
    m.extrude(chamfer(0.0375, 0.052, 0.010), "y", -0.053, -0.038, "bakelite", bevel=0.004, along=(0, 0, 1))
    m.at()
    # trigger guard and trigger
    m.extrude([(-0.033, -0.040), (-0.027, -0.040), (-0.022, -0.056), (0.050, -0.0585), (0.050, -0.064), (-0.026, -0.0615)], "x", -0.0065, 0.0065,
              "blued", bevel=0.001)
    m.extrude([(0.010, -0.040), (0.020, -0.040), (0.017, -0.050), (0.0205, -0.0575), (0.016, -0.0575), (0.0115, -0.050)], "x", -0.0035, 0.0035,
              "steel")
    m.box((0, -0.053, -0.036), (0.014, 0.018, 0.007), "blued", b=0.0015, pitch=-14)             # the mag catch
    # -- stock: the owner's straight-topped wedge, edges eased, a steel tang, a butt plate
    stock = [(0.180, 0.045), (0.180, -0.030), (0.200, -0.038), (0.404, -0.095), (0.404, 0.045)]
    m.extrude(stock, "x", -0.026, 0.026, "wood_red", bevel=0.0075, along=(0, 0, 1))
    m.box((0, 0.0445, 0.212), (0.018, 0.004, 0.064), "blued", b=0.001)
    m.tube(0, 0.232, 0.0465, 0.0485, 0.0048, "steel", sides=8, axis="y")
    m.at((0, -0.025, 0.411)).extrude(chamfer(0.054, 0.146, 0.008), "z", -0.007, 0.006, "blued", bevel=0.003)
    m.at()
    # sling loop under the stock
    m.box((0, -0.0775, 0.350), (0.024, 0.004, 0.018), "steel", b=0.001, pitch=-15.5)
    # -- magazine: one smooth curve, a lip at the top, a foot plate
    m.part("Mag")
    m.extrude(mag_shape(-0.036, 0.0365, -1.0, 27.5), "x", -0.0145, 0.0145, "bakelite", bevel=0.0035, along=(0, 1, 0.25))
    m.extrude(mag_shape(-0.0385, 0.039, 27.3, 29.2, 2), "x", -0.0165, 0.0165, "blued", bevel=0.0015)
    m.part("Body")
    m.extrude([(-0.115, -0.050), (-0.028, -0.050), (-0.028, -0.040), (-0.115, -0.040)], "x", -0.020, 0.020, "blued", bevel=0.002)   # the well
    m.mark("Muzzle", (0, 0.01, -0.56))
    m.mark("Grip", (0, -0.075, 0.07))
    m.mark("Sight", (0, SIGHT, 0))
    m.mark("Optic", (0, 0.0575, 0.01))
    m.mark("Fore", (0, -0.038, -0.3))
    return m


def stamp(t, rows, z, y, px=1, flip=False):
    """Where a small drawing (rows of 0 and 1, top first) falls on a side face, its low back corner at (z, y)."""
    k = t.ppm / px
    a = np.floor((t.pos[..., 2] - z) * k + 1e-6).astype(int)
    if flip:
        a = len(rows[0]) - 1 - a
    b = np.floor((t.pos[..., 1] - y) * k + 1e-6).astype(int)
    g = np.array([[int(c) for c in r] for r in rows[::-1]])
    ok = (a >= 0) & (a < g.shape[1]) & (b >= 0) & (b < g.shape[0])
    return ok & (g[np.clip(b, 0, g.shape[0] - 1), np.clip(a, 0, g.shape[1] - 1)] == 1)


def details(mats=GUN):
    """Pressings, rivets, vents, stamps and marks, painted where they would be cut. mats: a gun skin's (skins.py), where a face keeps the
    gun's own material's name in "was"."""
    def shade(t, where, col):
        t.rgb = np.where(where[..., None], col, t.rgb)

    def step(t, where, k, ramp):
        """Moves these texels k steps along their own ramp."""
        d = np.abs(t.rgb[..., None, :].astype(int) - ramp.astype(int)).sum(-1).argmin(-1)
        t.rgb = np.where(where[..., None], ramp[np.clip(d + k, 0, len(ramp) - 1)], t.rgb)

    def paint(t, q):
        s, z, y = side(t), t.pos[..., 2], t.pos[..., 1]
        tx = 1.0 / t.ppm
        was, ramp = q.get("was", q["mat"]), mats[q["mat"]].ramp
        if was == "blued" and q["part"] == "Body" and s and abs(q["p"][:, 2].min() + 0.176) < 0.004:
            # the receiver's sides: a pressed panel over the mag, rivets, a line along the top, the stamps
            def pressed(z0, z1, y0, y1):
                inn = (z > z0) & (z < z1) & (y > y0) & (y < y1)
                step(t, inn, -1, ramp)
                step(t, inn & (y > y1 - 1.5 * tx), -2, ramp)
                step(t, (z > z0) & (z < z1) & (y > y0 - tx) & (y < y0), 2, ramp)
                step(t, (y > y0) & (y < y1) & (z > z1) & (z < z1 + tx), 1, ramp)
            pressed(-0.115, -0.045, -0.026, -0.006)
            step(t, (y > 0.034) & (y < 0.034 + tx), -1, ramp)
            for rz, ry in ((-0.146, 0.018), (-0.146, -0.020), (0.150, -0.022), (0.052, -0.026)):    # rivets: one light texel, one dark under it
                a, b = np.floor(z * t.ppm + 1e-6) - math.floor(rz * t.ppm), np.floor(y * t.ppm + 1e-6) - math.floor(ry * t.ppm)
                step(t, (a == 0) & (b == 0), 3, ramp)
                step(t, (a == 0) & (b == -1), -2, ramp)
            if s > 0:
                shade(t, stamp(t, ["1"] * 2, 0.108, -0.006, 1, True), GUN["dot"].ramp[1])
        if was == "wood_red" and not q["edge"]:
            top = q["p"][:, 1].mean()
            if top > 0.05 and abs(t.n[0]) > 0.4 and q["p"][:, 2].max() < -0.2:                  # vents in the upper handguard
                for vz in (-0.355, -0.318, -0.281):
                    r = np.maximum(np.abs(z - vz) - 0.008, 0) + np.maximum(np.abs(t.b - t.hh / 2.0) * tx - 0.001, 0)
                    shade(t, r < 0.0032, rgb("120806"))
                    step(t, (r >= 0.0032) & (r < 0.0032 + tx), -1, ramp)
            if s and q["p"][:, 2].max() > 0.3:                                                  # the stock's sides: where the cheek has rubbed
                rub = np.exp(-(((z - 0.30) / 0.07) ** 2 + ((y - 0.03) / 0.03) ** 2)) + smooth(t.iu, t.iv, 6, 77) * 0.35
                step(t, rub > 0.95, 1, ramp)
        if was == "bakelite" and q["part"] == "Mag" and not q["edge"]:
            cz, cy = MAG[2] - R, MAG[1]
            rr = np.hypot(z - cz, y - cy) - R
            an = np.degrees(np.arctan2(cy - y, z - cz))
            if s:                                                                               # two long ribs, cross ribs at the back
                for c in (-0.012, 0.012):
                    step(t, (np.abs(rr - c) < 0.0035) & (an > 5) & (an < 25), 1, ramp)
                    step(t, (rr > c - 0.0035 - tx) & (rr < c - 0.0035) & (an > 5) & (an < 25), -2, ramp)
                step(t, (rr > 0.026) & (np.floor(an * 0.85) % 2 == 0) & (an > 6) & (an < 25), -1, ramp)
                step(t, (an > 25.4) & (an < 26.1), -2, ramp)
                step(t, (an > 3.6) & (an < 4.3), -2, ramp)
        if was == "blued" and q["p"][:, 2].max() < -0.5 and abs(t.n[2]) < 0.5:             # ports in the brake
            slot = (np.abs(z + 0.536) < 0.0035) | (np.abs(z + 0.551) < 0.0025)
            if t.n[1] > -0.2:
                shade(t, slot & (t.ed > 0.6), rgb("08090b"))
    return paint


def main():
    detail(chamfer=.0032, bevel=.0032, sides=6)
    m = build()
    img, fin, uvs = bake(m, GUN, 128, reach=0.035, decals=details(), rays=64, cull=0.05)
    print("hound", write(os.path.join(ROOT, "assets", "models", "guns", "hound.glb"), m, img, fin, uvs, "gun_hound"))


if __name__ == "__main__":
    main()
