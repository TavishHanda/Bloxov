"""Frontier Street's set-pieces (park art step 2, agent D): an old-west street of weathered painted wood.

The saloon's false front: a stepped pediment over its 7 m board front, a bracketed cornice, the SALOON board, a plank
porch roof hung on tie rods over the boardwalk (no posts: its underside 2.9 m up) with lanterns; the sheriff's office,
photo studio and candy shop in faded clapboard (wood, teal, yellow) instead of block, each with its board over the
door, a cornice, and the jail a little JAIL board hung out on an iron bracket; the chuck wagon (the food court) with
its board on the roof and awnings over the serving windows; the four wagons: plank beds on big spoked wheels, loaded
with barrels and crates (all inside their gray boxes, nothing above them).

Local metres: x = u - 139, z = v - 257.
"""
import math
import sys

import park_shops as S
from park_shops import Face, solid, rod, frustum, SIGN_SIZE, cyl_wheel
from make_park_gate import sign_on

PAINT = {"sheriff": "pk_siding_wood", "photo_studio": "pk_siding_teal", "candy_shop": "pk_siding_yellow"}


def _patch_masonry():
    """The base pass draws 'wall' coloured walls in block; on Frontier Street these three are painted clapboard."""
    for mod in list(sys.modules.values()):
        if getattr(mod, "MASONRY", None) and hasattr(mod, "wall_style") and not getattr(mod, "_frontier_patched", 0):
            old = mod.masonry
            mod.masonry = lambda row, old=old: PAINT.get(row.get("group")) or old(row)
            mod._frontier_patched = 1


_patch_masonry()


def wagon(m, row):
    """An old wagon: a plank bed with sides on two axles, four spoked wheels, a load of barrels and a crate."""
    c, s = row["pos"], row["size"]
    long_x = s[0] >= s[2]
    L, W = (s[0], s[2]) if long_x else (s[2], s[0])
    ax = (1.0, 0.0, 0.0) if long_x else (0.0, 0.0, 1.0)
    sd = (0.0, 0.0, 1.0) if long_x else (1.0, 0.0, 0.0)
    y0 = c[1] - s[1] / 2

    def P(a, y, w):
        return (c[0] + ax[0] * a + sd[0] * w, y0 + y, c[2] + ax[2] * a + sd[2] * w)

    def blk(a0, a1, y_0, y_1, w0, w1, mat):
        p = P((a0 + a1) / 2, (y_0 + y_1) / 2, (w0 + w1) / 2)
        size = (a1 - a0, y_1 - y_0, w1 - w0) if long_x else (w1 - w0, y_1 - y_0, a1 - a0)
        m.box(p, size, solid(mat) if isinstance(mat, str) else mat, cull=False)
    r = 0.5
    bed0 = 0.62
    # the bed and its sides (weathered planks), iron strap corners
    blk(-L / 2 + 0.1, L / 2 - 0.1, bed0, bed0 + 0.08, -W / 2 + 0.2, W / 2 - 0.2, "pk_planks")
    for w0, w1 in ((-W / 2 + 0.2, -W / 2 + 0.26), (W / 2 - 0.26, W / 2 - 0.2)):
        blk(-L / 2 + 0.1, L / 2 - 0.1, bed0 + 0.08, bed0 + 0.48, w0, w1, "pk_siding_wood")
    for a0, a1 in ((-L / 2 + 0.1, -L / 2 + 0.16), (L / 2 - 0.16, L / 2 - 0.1)):
        blk(a0, a1, bed0 + 0.08, bed0 + 0.42, -W / 2 + 0.26, W / 2 - 0.26, "pk_siding_wood")
    for a in (-L / 2 + 0.12, L / 2 - 0.12):
        for w in (-W / 2 + 0.19, W / 2 - 0.19):
            blk(a - 0.04, a + 0.04, bed0 + 0.05, bed0 + 0.5, w - 0.02, w + 0.02, "pk_iron")
    # axles and wheels (the wheels' outer faces stay inside the box)
    for a in (-L / 2 + r + 0.05, L / 2 - r - 0.05):
        rod(m, P(a, r, -W / 2 + 0.06), P(a, r, W / 2 - 0.06), 0.08, "pk_iron")
        blk(a - 0.06, a + 0.06, r + 0.04, bed0, -W / 2 + 0.3, W / 2 - 0.3, "pk_wood_dark")      # the bolster
        for w in (-W / 2 + 0.1, W / 2 - 0.1):
            cyl_wheel(m, P(a, r, w), sd, r, 0.08, spokes=True, sides=12)
    # the reach pole down the middle, a cross bar at each end
    rod(m, P(-L / 2 + 0.05, 0.22, 0.0), P(L / 2 - 0.05, 0.22, 0.0), 0.12, "pk_wood_dark")
    for a in (-L / 2 + 0.08, L / 2 - 0.08):
        blk(a - 0.05, a + 0.05, 0.12, 0.3, -W / 2 + 0.3, W / 2 - 0.3, "pk_wood_dark")
    # the load: barrels and a crate
    rng = S._h(m.name, row["gid"], "wagon")
    for k, a in enumerate((-L / 2 + 0.55, -L / 2 + 1.15)):
        frustum(m, P(a, bed0 + 0.08, rng.uniform(-0.1, 0.1)), 0.24, 0.26, 0.55, "pk_planks", sides=8,
                cap_mat="pk_wood_dark")
        for y in (0.15, 0.45):
            frustum(m, P(a, bed0 + 0.08 + y, 0.0), 0.265, 0.265, 0.04, "pk_iron", sides=8, top=False)
    blk(L / 2 - 1.05, L / 2 - 0.35, bed0 + 0.08, bed0 + 0.58, -0.3, 0.3, "pk_crate")
    return True


STYLES = {"wagon": wagon}


def wall_face(m, x0, z0, x1, z1, n, h):
    """A Face on the outside of a wall plane: n (+-1, 0, 0) or (0, 0, +-1); the wall's outer plane at x0/z0."""
    if n[0] < 0:
        return Face(m, (x0, 0.0, z0), n, z1 - z0, h)
    if n[0] > 0:
        return Face(m, (x0, 0.0, z1), n, z1 - z0, h)
    if n[2] < 0:
        return Face(m, (x1, 0.0, z0), n, x1 - x0, h)
    return Face(m, (x0, 0.0, z0), n, x1 - x0, h)


def cornice(f, y, a0=0.0, a1=None, skip=None):
    """A plank cornice on brackets (no bracket over a board: skip = (a0, a1))."""
    a1 = f.w if a1 is None else a1
    f.block(a0 - 0.1, a1 + 0.1, y, y + 0.22, 0.0, 0.22, "pk_wood_dark")
    a = a0 + 0.3
    while a < a1 - 0.2:
        if skip and skip[0] - 0.1 < a < skip[1] + 0.1:
            a += 0.8
            continue
        f.block(a - 0.05, a + 0.05, y - 0.22, y, 0.0, 0.14, "pk_wood_dark")
        a += 0.8


def lantern(m, f, a, y, d):
    """A hanging lantern: a bracket out of the wall, a little glass box under it (all above 2.4 m)."""
    rod(m, f.P(a, y + 0.35, 0.0), f.P(a, y + 0.35, d), 0.04, "pk_iron")
    rod(m, f.P(a, y + 0.35, d), f.P(a, y + 0.22, d), 0.02, "pk_iron")
    f.block(a - 0.1, a + 0.1, y, y + 0.22, d - 0.1, d + 0.1,
            lambda n, mid, q: "pk_iron" if abs(n[1]) > 0.7 else "pk_cloth_cream")


def hanging_sign(m, f, key, a, y_top):
    """A board hung out from the wall on an iron bracket, painted both sides, its edge to the wall."""
    bw, bh = SIGN_SIZE[key]
    d_in, d_out = 0.2, 0.2 + bw
    rod(m, f.P(a, y_top + 0.1, 0.0), f.P(a, y_top + 0.1, d_out + 0.1), 0.05, "pk_iron")
    rod(m, f.P(a, y_top + 0.6, 0.0), f.P(a, y_top + 0.1, d_out * 0.6), 0.04, "pk_iron")
    side = Face(m, f.P(a, 0.0, d_out), (f.r[0], 0.0, f.r[2]), bw, 1.0)    # (its a runs back to the wall)
    sign_on(side, key, bw / 2, y_top - bh, -0.03, 0.03, both=True, edge="pk_wood_dark")
    for k in (0.15, bw - 0.15):
        rod(m, side.P(k, y_top, 0.0), side.P(k, y_top + 0.1, 0.0), 0.02, "pk_iron")


def details(m):
    # ---- the saloon: its false front faces the street (west, x -5.65)
    f = Face(m, (-5.65, 0.0, -5.5), (-1.0, 0.0, 0.0), 15.0, 7.0)
    # (Face's a runs along -z for a west face: work out a from z)
    az = lambda z: (f.base[2] - z) if f.r[2] < 0 else (z - f.base[2])
    if f.r[2] < 0:
        f = Face(m, (-5.65, 0.0, 9.5), (-1.0, 0.0, 0.0), 15.0, 7.0)
    am = az(2.0)
    sign_on(f, S.set_sign("frontier_saloon"), am, 5.0, 0.0, 0.06, edge="pk_wood_dark")
    cornice(f, 6.78)
    # a stepped pediment over the middle: boards rising in two steps, capped
    for a0, a1, y0, y1 in ((am - 4.0, am + 4.0, 7.0, 7.45), (am - 2.2, am + 2.2, 7.45, 7.9)):
        f.block(a0, a1, y0, y1, -0.3, 0.0, "pk_siding_wood")
        f.block(a0 - 0.08, a1 + 0.08, y1, y1 + 0.1, -0.33, 0.04, "pk_wood_dark")
    # the porch roof over the boardwalk, hung on tie rods
    y = 2.9
    f.block(0.1, f.w - 0.1, y, y + 0.1, 0.0, 2.0, lambda n, mid, q: "pk_roof_corr" if n[1] > 0.7 else "pk_planks_dark")
    f.block(0.1, f.w - 0.1, y - 0.18, y + 0.14, 2.0, 2.06, "pk_wood_dark")
    for a in (0.6, am - 3.0, am + 3.0, f.w - 0.6):
        rod(m, f.P(a, y + 0.12, 1.9), f.P(a, y + 1.6, 0.0), 0.05, "pk_iron")
    for a in (am - 2.2, am + 2.2):
        lantern(m, f, a, 2.45, 0.45)
    # ---- the sheriff's office (east front x -26.85 on the street), the jail's hanging board on its north side
    sh = Face(m, (-26.85, 0.0, -9.15), (1.0, 0.0, 0.0), 12.3, 4.0)
    if sh.r[2] < 0:
        sh = Face(m, (-26.85, 0.0, 3.15), (1.0, 0.0, 0.0), 12.3, 4.0)
    sz = lambda z: (sh.base[2] - z) if sh.r[2] < 0 else (z - sh.base[2])
    sign_on(sh, S.set_sign("frontier_sheriff"), sz(-3.0), 2.8, 0.0, 0.06, edge="pk_wood_dark")
    cornice(sh, 3.72)
    hanging_sign(m, sh, S.set_sign("frontier_jail"), sz(-7.5), 3.2)
    lantern(m, sh, sz(-1.4), 2.45, 0.4)
    # ---- the photo studio (west front x 0.85) and the candy shop (west front x 11.85)
    for x, z0, z1, zd, key, h in ((0.85, -39.15, -26.85, -33.0, "frontier_photo", 4.0),
                                  (11.85, -17.15, -6.85, -12.0, "frontier_candy", 3.6)):
        g = Face(m, (x, 0.0, z0), (-1.0, 0.0, 0.0), z1 - z0, h)
        if g.r[2] < 0:
            g = Face(m, (x, 0.0, z1), (-1.0, 0.0, 0.0), z1 - z0, h)
        gz = (g.base[2] - zd) if g.r[2] < 0 else (zd - g.base[2])
        bw, bh = SIGN_SIZE[S.set_sign(key)]
        sign_on(g, S.set_sign(key), gz, h - 0.35 - bh, 0.0, 0.06, edge="pk_wood_dark")
        cornice(g, h - 0.28, skip=(gz - bw / 2, gz + bw / 2))
    # ---- the chuck wagon (the food court): its board on the roof, awnings over the serving windows (north side)
    fr = [r for r in m.rows_of("roof") if r.get("group") == "food_court"][0]
    c, s = fr["pos"], fr["size"]
    north = Face(m, (c[0] + s[0] / 2, 0.0, c[2] - s[2] / 2 - 0.15), (0.0, 0.0, -1.0), s[0], 10.0)
    ytop = c[1] + s[1] / 2
    key = S.set_sign("frontier_court")
    fw, fh = SIGN_SIZE[key]
    sign_on(north, key, s[0] / 2, ytop + 0.2, -0.45, -0.35, edge="pk_wood_dark")
    for a in (s[0] / 2 - fw / 2 + 0.5, s[0] / 2 + fw / 2 - 0.5):
        north.block(a - 0.05, a + 0.05, ytop, ytop + 0.2, -0.44, -0.36, "pk_iron")
    for dx in (-4.0, 4.0):
        a = s[0] / 2 - dx
        S.awning_on(north, a - 1.7, a + 1.7, 3.35, 1.0, 0.45, "pk_awning_red")
