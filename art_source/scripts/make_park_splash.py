"""The Splash Zone (park_splash, art step 2): the slide tower's two slides (an enclosed red tube, an open yellow
flume chute), the wave pool (tiled inside, a coping round the top, murky green water left standing), the log flume's
channel water, signs over the changing rooms and first aid (lettering only: no cross), SPLASH ZONE on the tower.

Everything stays inside its gray box: the slides are drawn inside their pitched beams, the pool's tiles are its walls'
own faces, the signs are boards 4 cm off the walls.
"""
import math
import os
import sys

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import park_props as P   # noqa: E402
from make_building import rot, dot   # noqa: E402

POOL = (-14.0, 11.0)       # the wave pool's middle (model x, z)


def ellipse(rx, ry, cy, a0, a1, n):
    return [(rx * math.cos(a0 + (a1 - a0) * k / n), cy + ry * math.sin(a0 + (a1 - a0) * k / n)) for k in range(n + 1)]


def slide(m, row):
    f = P.PFrame(m, row)
    W, H, L = row["size"]
    z0, z1 = -L / 2 + 0.02, L / 2 - 0.02
    if row["colour"] == "red":           # an enclosed tube: fibreglass, faded red, dark inside at the mouths
        sec = ellipse(W / 2 - 0.02, H / 2 - 0.03, 0.0, 0.0, 2 * math.pi, 10)[:-1]
        P.sweep(f, sec, z0, z1, "pk_steel_red", closed=True)
        inner = [(x * 0.84, y * 0.84) for x, y in sec]
        dep = 0.6
        for z, sg in ((z0, -1), (z1, 1)):                # the open mouths: a lip, the tube's wall going in, dark beyond
            zi = z - sg * dep
            for k in range(len(sec)):
                (xa, ya), (xb, yb) = sec[k], sec[(k + 1) % len(sec)]
                (ia, ja), (ib, jb) = inner[k], inner[(k + 1) % len(sec)]
                f.poly([(xa, ya, z), (xb, yb, z), (ib, jb, z), (ia, ja, z)], "pk_steel_red", inside=(0.0, 0.0, z - sg))
                mx, my = (ia + ib) / 2, (ja + jb) / 2
                f.poly([(ia, ja, z), (ib, jb, z), (ib, jb, zi), (ia, ja, zi)], "pk_steel_white" if my < 0 else "pk_rubber",
                       inside=(mx * 2.0, my * 2.0, (z + zi) / 2))
            f.poly([(x, y, zi) for x, y in inner], "pk_rubber", inside=(0.0, 0.0, zi - sg))
        n = int(L / 3.0)
        for k in range(1, n):
            z = z0 + (z1 - z0) * k / n
            ring = ellipse(W / 2 - 0.005, H / 2 - 0.013, 0.0, 0.0, 2 * math.pi, 10)[:-1]
            P.sweep(f, ring, z - 0.06, z + 0.06, "pk_steel_grey", closed=True)
        return True
    # an open chute: a U of yellow fibreglass, the inside a paler wet-worn yellow
    outer = ellipse(W / 2 - 0.02, H * 0.62, H * 0.08, math.pi, 2 * math.pi, 8)
    inner = ellipse(W / 2 - 0.12, H * 0.5, H * 0.08 + 0.02, math.pi, 2 * math.pi, 8)
    outer = [(outer[0][0], H / 2 - 0.05)] + outer + [(outer[-1][0], H / 2 - 0.05)]
    inner = [(inner[0][0], H / 2 - 0.05)] + inner + [(inner[-1][0], H / 2 - 0.05)]
    for k in range(len(outer) - 1):
        # (each shell's inside is the matching piece of the other shell: the fibreglass lies between them)
        om = ((outer[k][0] + outer[k + 1][0]) / 2, (outer[k][1] + outer[k + 1][1]) / 2)
        im = ((inner[k][0] + inner[k + 1][0]) / 2, (inner[k][1] + inner[k + 1][1]) / 2)
        (xa, ya), (xb, yb) = outer[k], outer[k + 1]
        f.poly([(xa, ya, z0), (xb, yb, z0), (xb, yb, z1), (xa, ya, z1)], "pk_steel_yellow", inside=(im[0], im[1], (z0 + z1) / 2))
        (xa, ya), (xb, yb) = inner[k], inner[k + 1]
        f.poly([(xa, ya, z0), (xb, yb, z0), (xb, yb, z1), (xa, ya, z1)], "pk_steel_white", inside=(om[0], om[1], (z0 + z1) / 2))
    for sg in (-1, 1):                    # the rims
        xo, xi = outer[0 if sg < 0 else -1][0], inner[0 if sg < 0 else -1][0]
        y = H / 2 - 0.05
        f.poly([(xo, y, z0), (xi, y, z0), (xi, y, z1), (xo, y, z1)], "pk_steel_yellow", inside=(0.0, y - 1.0, 0.0))
    for z in (z0, z1):                    # the ends: the U's own section
        for k in range(len(outer) - 1):
            f.poly([(outer[k][0], outer[k][1], z), (outer[k + 1][0], outer[k + 1][1], z), (inner[k + 1][0], inner[k + 1][1], z),
                    (inner[k][0], inner[k][1], z)], "pk_steel_yellow", inside=(0.0, 0.0, z - (1 if z > 0 else -1)))
    return True


def wave_wall(m, row):
    c, s = P.keep_apart(m, row)
    toward = (POOL[0] - c[0], POOL[1] - c[2])

    def st(n, mid, q):
        if n[1] > 0.7:
            return "pk_coping"
        if n[1] < -0.7:
            return None
        return "pk_pool" if n[0] * toward[0] + n[2] * toward[1] > 0 else "pk_concrete"
    m.box(c, s, st, yaw=row["yaw"], pitch=row["pitch"])
    return True


POOL_R = 8.63              # the wave pool's water: its round wall's inner faces (16 walls, centres at 11.25 + 22.5 k deg)


def pool_half(dz):
    """Half the water's width dz from the pool's middle, inside the 16-sided wall (corners at 22.5 k deg)."""
    rv = POOL_R / math.cos(math.radians(11.25)) + 0.01
    vs = [(rv * math.cos(math.radians(22.5 * k)), rv * math.sin(math.radians(22.5 * k))) for k in range(16)]
    best = 0.0
    for k in range(16):
        (xa, za), (xb, zb) = vs[k], vs[(k + 1) % 16]
        if (za - dz) * (zb - dz) <= 0 and za != zb:
            best = max(best, xa + (xb - xa) * (dz - za) / (zb - za))
    return best


def water(m, row):
    if row["kind"] == "wave_water":       # a band of the round pool: its water cut to the circle, not the band's box
        c, s = row["pos"], row["size"]
        top = c[1] + s[1] / 2
        z0, z1 = c[2] - s[2] / 2, c[2] + s[2] / 2
        n = 6
        zs = [z0 + (z1 - z0) * k / n for k in range(n + 1)]
        half = [pool_half(z - POOL[1]) for z in zs]
        pts = [(POOL[0] - h, top, z) for h, z in zip(half, zs)] + [(POOL[0] + h, top, z) for h, z in reversed(list(zip(half, zs)))]
        f = P.Frame(m, (0.0, 0.0, 0.0), 0.0)
        out = []
        for q in pts:                         # (no repeated corners where a band ends at the wall's tip)
            if not out or math.dist(q, out[-1]) > 0.005:
                out.append(q)
        if len(out) > 2 and math.dist(out[0], out[-1]) <= 0.005:
            out.pop()
        w = [f.p(*q) for q in out]
        mid = tuple(sum(q[k] for q in w) / len(w) for k in range(3))
        for k in range(len(w)):               # a fan from the middle (no three corners in a line decide its facing)
            m.b.poly([mid, w[k], w[(k + 1) % len(w)]], (0.0, 1.0, 0.0), "pk_water_pool", m.uv())
        return True
        return True
    c, s = P.keep_apart(m, row) if row["kind"] == "flume_water" else (row["pos"], row["size"])
    tex = "pk_water_flume" if row["kind"] == "flume_water" else "pk_water_pool"
    m.box(c, s, lambda n, mid, q: tex if n[1] > 0.7 else None, yaw=row["yaw"], pitch=row["pitch"], cull=False)
    return True


def _pool_of(m, row):
    """(park cover round) The middle (x, z) of the sunken pool this wall/floor row belongs to (its water row)."""
    for r in m.rows_of("pool_water"):
        if r.get("gid") == row.get("gid"):
            return r["pos"][0], r["pos"][2]
    return row["pos"][0], row["pos"][2]


def pool_wall(m, row):
    """A sunken pool's wall: tiles on the face toward the water, the coping on top and on the 8 cm lip outside."""
    c, s = row["pos"], row["size"]
    px, pz = _pool_of(m, row)
    toward = (px - c[0], pz - c[2])

    def st(n, mid, q):
        if n[1] > 0.7:
            return "pk_coping"
        if n[1] < -0.7:
            return None
        if n[0] * toward[0] + n[2] * toward[1] > 0:
            return "pk_pool" if row["kind"] == "pool_wall" else "pk_coping"
        return "pk_coping" if row["kind"] == "pool_coping" else None
    m.box(c, s, st, yaw=row["yaw"], pitch=row["pitch"], cull=False, ground=False)
    return True


def pool_floor(m, row):
    c, s = row["pos"], row["size"]
    m.box(c, s, lambda n, mid, q: None if n[1] < -0.7 else "pk_pool", yaw=row["yaw"], pitch=row["pitch"], cull=False,
          ground=False)
    return True


def pool_details(m):
    """The pools' dressing: the wave machine's grilles under the deep end, lane lines on the floors, depth marks."""
    for w in m.rows_of("pool_water"):
        if w.get("group") not in ("wave_pool", "splash_pool"):
            continue
        c, s = w["pos"], w["size"]
        x0, x1 = c[0] - s[0] / 2, c[0] + s[0] / 2
        z0, z1 = c[2] - s[2] / 2, c[2] + s[2] / 2
        floor = [r for r in m.rows_of("pool_floor") if r.get("gid") == w.get("gid")]
        fy = min(r["pos"][1] + r["size"][1] / 2 for r in floor) if floor else c[1] - 2.2
        f = P.Frame(m, (0.0, 0.0, 0.0), 0.0)
        if w.get("group") == "wave_pool":
            n = 5
            for k in range(n):               # the wave machine's grilles on the deep end's wall
                gx = x0 + (x1 - x0) * (k + 0.5) / n
                f.box(gx, fy + 0.9, z0 + 0.03, 1.6, 1.1, 0.06, "pk_grille")
        # dark tile lines along the floor (8 mm proud, so they don't fight the tiles)
        long_x = (x1 - x0) > (z1 - z0)
        lanes = 2 if w.get("group") == "splash_pool" else 4
        for k in range(lanes):
            if long_x:
                z = z0 + (z1 - z0) * (k + 0.5) / lanes
                f.box((x0 + x1) / 2, fy + 0.004, z, (x1 - x0) - 2.0, 0.008, 0.25, "pk_line_worn")
            else:
                x = x0 + (x1 - x0) * (k + 0.5) / lanes
                deep = [r for r in floor if r["pos"][1] + r["size"][1] / 2 <= fy + 0.01]
                dz0 = min(r["pos"][2] - r["size"][2] / 2 for r in deep) if deep else z0
                dz1 = max(r["pos"][2] + r["size"][2] / 2 for r in deep) if deep else z1
                f.box(x, fy + 0.004, (dz0 + dz1) / 2, 0.25, 0.008, (dz1 - dz0) - 2.0, "pk_line_worn")


STYLES = {"slide": slide, "wave_pool_wall": wave_wall, "wave_water": water, "flume_water": water,
          "pool_wall": pool_wall, "pool_coping": pool_wall, "pool_floor": pool_floor, "pool_beach": pool_floor,
          "pool_water": lambda m, row: True}       # (the pools' water is the scene's clear surface, not the model's)


def details(m):
    pool_details(m)
    for o in m.openings:
        if o.get("door") and o["gid"] == 208 and o["axis"] == "x":
            P.sign_over_door(m, o, "CHANGING ROOMS", height=0.3)
        if o.get("door") and o["gid"] == 207 and o["axis"] == "x":
            P.sign_over_door(m, o, "FIRST AID", height=0.3)
    for r in m.rows_of("rail"):
        if r.get("group") == "slide_tower" and r["size"][0] > r["size"][2]:
            c, s = r["pos"], r["size"]
            P.sign_board(m, (c[0], c[1], c[2] - s[2] / 2 - 0.02), 180.0, "SPLASH ZONE", 0.7)
