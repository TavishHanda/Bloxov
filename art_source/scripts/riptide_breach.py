"""Site Zero after the experiment (owner, 2026-12-22: "some of those like pods in the lab be like destroyed too, to show
that the like science experiment went wrong ... leave hella like signs and Easter eggs of that"). make_riptide_lab.py's
own pieces, for what gen_riptide.py's lab() marks as broken, and the story on the walls and floors:

- The hall's tanks: 1 still runs, 2 and 4 burst from the inside, 3 is cracked and half drained. Rows of small pods in the ring.
- Two trails. Cell 09 (NINE's: the three files) walks out to the sub bay. The other starts at tank 4 as bare feet and gets
  bigger all the way to the director's office. Who raised the dose? The memos say.
- The ducks. Every one got a different dose.

Store rules: no blood, no bodies, nothing in the tanks. What spilled is green.
"""
import math
import random

import bake_light
import make_riptide as R
from make_building import uv_world
from make_riptide import cyl, flat, mat, t_item, t_part

OX = 48.0
LAB1, LAB2 = -12.25, -18.25
CEIL0 = -8.25              # the hall's ceiling
KINDS = ("pod_burst", "pod_crack", "pod_small", "pod_small_burst", "pod_small_dark", "duck", "plant_trunk")

SIGNS = (("breach", "CONTAINMENT BREACH", "rh_red", "rw_light"), ("days", "0 DAYS SINCE LAST INCIDENT", "rw_light", "rh_red"),
         ("memo_dose", "WHO RAISED THE DOSE?", "tp_paper", "rx_black"), ("memo_feed", "DO NOT FEED 09", "tp_paper", "rx_black"),
         ("memo_knock", "IF IT KNOCKS STAY QUIET", "tp_paper", "rx_black"), ("memo_grow", "IT IS STILL GROWING", "tp_paper", "rh_red"),
         ("memo_raise", "MEMO - RAISE THE DOSE", "tp_paper", "rx_black"), ("memo_duck", "TEST 14 DUCK - RESULT BIGGER", "tp_paper", "rx_black"),
         ("tank_1", "TANK 1 STABLE", "rl_teal", "rw_light"), ("tank_2", "TANK 2 BREACH", "rh_red", "rw_light"),
         ("tank_3", "TANK 3 LEAKING", "ry_yel", "rx_black"), ("tank_4", "TANK 4 BREACH", "rh_red", "rw_light"))


def decals(a):
    for key, text, bg, fg in SIGNS:
        a.add(key, *R._sign(text, bg, fg))
    for n in range(4, 10):
        a.add("cell_%d" % n, *R._sign("CELL 0%d" % n, "rw_light", "rl_teal"))
    a.add("scratched", *R._stencil("WHO WAS I", 3, "rx_iron", random.Random("scratched"), chip=0.12))

    def status(c):                       # the control room's board, as it stood when everybody ran
        c.rect(0, 0, c.w, c.h, "tp_bezel")
        c.rect(2, 2, c.w - 2, c.h - 2, "tp_screen")
        for k, (text, col) in enumerate((("TANK 1 STABLE", "tp_screen_on"), ("TANK 2 BREACH", "rh_red_light"), ("TANK 3 LEAKING", "tp_amber"),
                                         ("TANK 4 BREACH", "rh_red_light"), ("TANK 5 EMPTY", "rh_red_light"), ("CELL 09 OPEN", "tp_amber"))):
            y = c.h - 9 - k * 7
            if col == "rh_red_light":     # (red letters on the dark green couldn't be read: white on red)
                c.rect(10, y - 1, 70, y + 6, "rh_red")
            c.text(12, y, text, "rw_light" if col == "rh_red_light" else col)
            c.rect(5, y + 1, 9, y + 4, col)
        for k in range(20):              # (the readings, over the top)
            c.rect(75 + k * 2, 5, 76 + k * 2, 8 + min(34, int(1.13 ** (k * 1.5))), "rh_red_light" if k > 13 else "tp_screen_on")
    a.add("status", 120, 48, status)

    def foot(c):                         # a bare foot, toes up: heel, arch, ball, toes
        c.rect(0, 0, c.w, c.h, "clear")
        for y0, y1, x0, x1 in ((1, 2, 6, 11), (2, 7, 5, 12), (7, 12, 7, 12), (12, 14, 5, 13), (14, 19, 3, 13), (19, 20, 4, 12)):
            c.rect(x0, y0, x1, y1, "rl_fluid_dark")
        for x, y, s in ((2, 21, 3), (6, 22, 2), (9, 21, 2), (11, 20, 2), (13, 18, 2)):
            c.rect(x, y, x + s, y + s, "rl_fluid_dark")
    a.add("foot", 16, 26, foot)

    def claw(c):                         # four gouges down to the steel
        c.rect(0, 0, c.w, c.h, "clear")
        for k in range(4):
            for t in range(34 - abs(k - 1) * 4):
                x = 6 + k * 10 + t // 4
                y = c.h - 4 - k - t
                for d in range(3 if 5 < t < 24 else 2):
                    if 0 <= x + d < c.w and 0 <= y < c.h:
                        c.put(x + d, y, "rx_black" if d else "rx_iron_light")
    a.add("claw", 50, 42, claw)

    def crack(c):                        # something hit it from inside: cracks out of one point
        c.rect(0, 0, c.w, c.h, "clear")
        r = random.Random("crack")
        for k in range(11):
            ang, x, y = 2 * math.pi * k / 11 + r.uniform(-0.2, 0.2), c.w / 2, c.h / 2
            for t in range(r.randrange(14, 30)):
                ang += r.uniform(-0.35, 0.35)
                x, y = x + math.cos(ang), y + math.sin(ang)
                if 0 <= x < c.w and 0 <= y < c.h:
                    c.put(int(x), int(y), "rx_black")
                    if int(x) + 1 < c.w:                  # (a light edge: black alone was lost on the hall's black walls)
                        c.put(int(x) + 1, int(y), "rx_iron_light")
        c.rect(c.w // 2 - 2, c.h // 2 - 2, c.w // 2 + 3, c.h // 2 + 3, "rx_black")
    a.add("crack", 60, 60, crack)

    def tally(c):                        # days, in fives
        c.rect(0, 0, c.w, c.h, "clear")
        r = random.Random("tally")
        for row in range(3):
            for g in range(5):
                x, y = 2 + g * 13, 2 + row * 12
                n = 5 if (row, g) != (0, 4) else 3
                for k in range(min(4, n)):
                    c.rect(x + k * 2, y + r.randrange(2), x + k * 2 + 1, y + 8 + r.randrange(2), "rx_iron")
                if n == 5:
                    for t in range(10):
                        c.put(x - 1 + t, y + 2 + t // 2, "rx_iron")
    a.add("tally", 68, 38, tally)

    def clock(c):                        # every clock down here stopped at 3:09
        for y in range(16):
            for x in range(16):
                d = math.hypot(x - 7.5, y - 7.5)
                c.put(x, y, "clear" if d > 7.5 else ("rx_black" if d > 6.4 else "rw_light"))
        c.rect(8, 7, 11, 9, "rx_black")
        for t in range(6):
            c.put(8 + int(t * 0.8), 8 + int(t * 0.6), "rx_black")
        for x, y in ((3, 11), (4, 10), (5, 10), (6, 9), (5, 8)):
            c.put(x, y, "rx_iron_light")
    a.add("clock_309", 16, 16, clock)


def _shell(m, cx, y0, cz, r, top, low, seed, glow=True, sides=20):
    """Broken glass standing in its ring: a wall of it, each piece ending at its own height."""
    rng = random.Random(seed)
    b = m.b
    b.group = bake_light.GLOW if glow else None
    hs = [y0 + rng.uniform(low, top) for _ in range(sides)]
    for k in range(sides):
        a0, a1 = 2 * math.pi * k / sides, 2 * math.pi * (k + 1) / sides
        p, q = (cx + r * math.cos(a0), cz + r * math.sin(a0)), (cx + r * math.cos(a1), cz + r * math.sin(a1))
        n = (math.cos((a0 + a1) / 2), 0.0, math.sin((a0 + a1) / 2))
        ha, hb = hs[k], hs[(k + 1) % sides] if rng.random() < 0.5 else y0 + low
        pts = [(p[0], y0, p[1]), (q[0], y0, q[1]), (q[0], hb, q[1]), (p[0], ha, p[1])]
        b.poly(pts, n, "rip_fluid" if glow else "rip_glass", uv_world(1.0))
        b.poly(pts, tuple(-v for v in n), "rip_fluid" if glow else "rip_glass", uv_world(1.0))
    b.group = None


def _spill(m, cx, cz, y, r):
    m.b.group = None
    m.b.poly([(cx - r, y, cz - r), (cx + r, y, cz - r), (cx + r, y, cz + r), (cx - r, y, cz + r)], (0, 1, 0), "graffiti", m.d("spill"))


def _bits(m, cx, cz, y, r0, r1, n, seed):
    """Glass on the floor, thrown out of the tank: it broke from the inside."""
    rng = random.Random(seed)
    m.b.group = bake_light.GLOW
    for _ in range(n):
        a, d, s = rng.uniform(0, 6.28), rng.uniform(r0, r1), rng.uniform(0.06, 0.2)
        x, z, t = cx + math.cos(a) * d, cz + math.sin(a) * d, rng.uniform(0, 6.28)
        m.b.poly([(x + math.cos(t + k * 2.1) * s, y + 0.012, z + math.sin(t + k * 2.1) * s * 0.6) for k in range(3)], (0, 1, 0),
                 "rip_fluid", uv_world(1.0))
    m.b.group = None


def prop(m, kind, x0, y0, z0, x1, y1, z1):
    b, cx, cz = m.b, (x0 + x1) / 2, (z0 + z1) / 2
    r = min(x1 - x0, z1 - z0) / 2 - 0.02
    if kind == "pod_burst":                  # a growth tank blown open: broken glass, a floor of fluid, bent posts
        _shell(m, cx, y0, cz, r, y1 - y0, 0.55, "%.0f%.0f" % (cx, cz))
        b.group = bake_light.GLOW
        cyl(b, (cx, y0 + 0.2, cz), r - 0.04, 0.4, "rip_fluid", "rip_fluid", sides=20, caps=(False, True))
        t_item(m)
        cyl(b, (cx, y0 + 0.08, cz), r + 0.03, 0.16, "rip_iron", sides=20, caps=(False, False))
        for k in range(4):
            ang = math.pi / 4 + k * math.pi / 2
            px, pz = cx + (r + 0.02) * math.cos(ang), cz + (r + 0.02) * math.sin(ang)
            m.box((px, y0 + (y1 - y0) * (0.5 if k % 2 else 0.4), pz), (0.1, (y1 - y0) * (1.0 if k % 2 else 0.8), 0.1), mat("rip_iron"),
                  yaw=-math.degrees(ang), pitch=(4, -3, 6, -5)[k], cull=False)
        _spill(m, cx, cz, LAB2 + 0.009, 3.1)
        _bits(m, cx, cz, LAB2, 1.9, 3.9, 34, "bits%.0f%.0f" % (cx, cz))
        for dx, L in ((-0.45, 2.3), (0.45, 1.7)):    # what's left of its pipes, hanging off the ceiling
            cyl(b, (cx + dx, CEIL0 - L / 2, cz), 0.12, L, "rip_pipe", sides=8)
            m.box((cx + dx + 0.08, CEIL0 - L - 0.2, cz), (0.05, 0.6, 0.05), mat("rip_iron"), pitch=25, cull=False)
    elif kind == "pod_crack":                # still standing, cracked, drained to its middle
        ym = y0 + (y1 - y0) * 0.42
        b.group = bake_light.GLOW
        cyl(b, (cx, (y0 + ym) / 2, cz), r, ym - y0, "rip_fluid", "rip_fluid", sides=20, caps=(False, True))
        b.group = None
        cyl(b, (cx, (ym + y1) / 2, cz), r, y1 - ym, "rip_glass", "rip_glass", sides=20, caps=(False, False))
        t_item(m)
        for yy in (y0 + 0.08, y1 - 0.08, (y0 + y1) / 2):
            cyl(b, (cx, yy, cz), r + 0.03, 0.12, "rip_iron", sides=20, caps=(False, False))
        for k in range(4):
            ang = math.pi / 4 + k * math.pi / 2
            px, pz = cx + (r + 0.04) * math.cos(ang), cz + (r + 0.04) * math.sin(ang)
            t_part(m, px - 0.05, y0, pz - 0.05, px + 0.05, y1, pz + 0.05, "rip_iron")
        b.group = None
        for n, at, mid in (((1, 0, 0), cx + r + 0.03, cz), ((0, 0, -1), cz - r - 0.03, cx)):
            flat(b, n, at, mid - 0.5, mid + 0.5, y0 + 1.0, y0 + 2.0, "graffiti", m.d("crack"))
        _spill(m, cx + 1.4, cz - 1.2, LAB2 + 0.009, 1.9)
    elif kind.startswith("pod_small"):       # the ring's rows: a base, a tube, a lid on two posts
        t_part(m, x0, y0, z0, x1, y0 + 0.35, z1, "rip_iron")
        t_part(m, x0 - 0.01, y0 + 0.25, z0 - 0.01, x1 + 0.01, y0 + 0.29, z1 + 0.01, "rip_teal")
        g0, top = y0 + 0.35, LAB2 + 2.4
        if kind == "pod_small_burst":
            _shell(m, cx, g0, cz, r - 0.06, y1 - g0, 0.12, "s%.0f%.0f" % (cx, cz), sides=14)
            _spill(m, cx, cz, LAB2 + 0.009, 1.5)
            _bits(m, cx, cz, LAB2, 0.95, 2.0, 14, "sb%.0f%.0f" % (cx, cz))
            hull = x0 if cx < 0 else x1      # its lid still hangs on the hull side
            s = 1 if cx < 0 else -1
            wall = hull - s * 0.4
            m.box((hull + s * 0.3, y1 + 0.35, cz), (0.08, 0.9, 1.1), mat("rip_iron"), pitch=0, cull=False)
            for dz in (-0.35, 0.35):         # (on its two arms)
                m.box(((wall + hull + s * 0.3) / 2, y1 + 0.6, cz + dz), (0.7, 0.08, 0.08), mat("rip_iron"), cull=False)
        else:
            on = kind == "pod_small"
            b.group = bake_light.GLOW if on else None
            cyl(b, (cx, (g0 + top - 0.25) / 2, cz), r - 0.06, top - 0.25 - g0, "rip_fluid" if on else "rip_glass", sides=14, caps=(False, False))
            t_item(m)
            cyl(b, (cx, top - 0.125, cz), r, 0.25, "rip_iron", "rip_iron", sides=14)
            cyl(b, (cx, (g0 + top) / 2, cz), r - 0.03, 0.08, "rip_iron", sides=14, caps=(False, False))
    elif kind == "duck":
        duck(m, cx, y0, cz, (y1 - y0) / 1.0, 1 if cx < 0 else -1)
    elif kind == "plant_trunk":              # the planter's shrub, after somebody watered it out of tank 3
        rng = random.Random("plant")
        t_part(m, cx - 0.16, y0, cz - 0.16, cx + 0.16, y1, cz + 0.16, "rip_leaf")
        for k in range(16):
            a, d = k * 2.4, rng.uniform(0.3, 1.5)
            y = y0 + rng.uniform(2.35, 4.2)
            px, pz, s = cx + math.cos(a) * d, cz + math.sin(a) * d, rng.uniform(0.35, 0.75)
            m.box((px, y, pz), (s * 1.6, 0.14, s), mat("rip_leaf"), yaw=-math.degrees(a), pitch=rng.uniform(-25, 25), cull=False)
        b.group = bake_light.GLOW
        for k in range(6):                   # and it glows
            a = k * 1.05 + 0.4
            px, pz, y = cx + math.cos(a) * 0.9, cz + math.sin(a) * 0.9, y0 + 2.5 + 0.25 * (k % 3)
            t_part(m, px - 0.09, y - 0.12, pz - 0.09, px + 0.09, y + 0.12, pz + 0.09, "rip_fluid")
        b.group = None


def duck(m, cx, y0, cz, h, way=1):
    """A rubber duck h tall, looking along x (way: 1 or -1)."""
    t_item(m)

    def part(x, y, z, sx, sy, sz, mt):
        m.box((cx + way * x * h, y0 + y * h, cz + z * h), (sx * h, sy * h, sz * h), mat(mt), cull=False)
    part(0.0, 0.24, 0.0, 0.9, 0.48, 0.66, "rip_yellow")
    part(-0.48, 0.46, 0.0, 0.2, 0.22, 0.34, "rip_yellow")
    part(0.2, 0.74, 0.0, 0.48, 0.5, 0.46, "rip_yellow")
    part(0.5, 0.68, 0.0, 0.18, 0.1, 0.26, "rip_red" if "rip_red" in R.KIT else "rip_card")
    for z in (-0.235, 0.235):
        part(0.3, 0.82, z, 0.09, 0.09, 0.02, "rip_iron")
    m.b.group = None


# (x, floor, z) along the AI's own walking paths, so every step is on open floor. The stairs are left out: they're drawn
# as steps.
TRAIL_09 = [[(52.6, LAB2, 28.3), (49.5, LAB2, 28.5), (48.4, LAB2, 31.0), (48.0, LAB2, 33.5), (38.8, LAB2, 33.5), (38.4, LAB2, 32.2),
             (38.0, LAB2, 29.8), (35.7, LAB2, 28.9), (33.0, LAB2, 28.0), (32.8, LAB2, 25.8)],
            [(32.3, LAB1, 9.2), (32.8, LAB1, 8.4), (34.0, LAB1, 8.2)], [(50.0, LAB1, 24.4), (55.0, LAB1, 17.8), (57.1, LAB1, 16.8), (59.4, LAB1, 16.0)]]
TRAIL_BIG = [[(54.4, LAB2, 53.2), (57.5, LAB2, 50.8), (61.4, LAB2, 50.0), (61.0, LAB2, 37.8), (58.6, LAB2, 33.3), (57.8, LAB2, 29.2),
              (57.2, LAB2, 20.0), (56.5, LAB2, 9.8), (55.2, LAB2, 1.7), (56.0, LAB2, -4.0), (56.7, LAB2, -10.5), (55.9, LAB2, -18.6),
              (54.9, LAB2, -28.6), (56.0, LAB2, -36.0), (56.0, LAB2, -42.2), (54.6, LAB2, -43.0)],
             [(53.5, LAB1, -26.2), (58.8, LAB1, -24.8), (60.8, LAB1, -22.6), (61.0, LAB1, -20.5), (59.8, LAB1, -16.8), (60.2, LAB1, -14.5),
              (62.0, LAB1, -12.4)]]


# door sills the trails cross (which way, where, from, to, the floor): higher than a print, so no print on them
SILLS = (("x", 60.0, 48.0, 52.0, LAB2), ("x", 37.0, 27.0, 31.0, LAB2), ("x", 56.0, 15.0, 19.0, LAB1),
         ("z", -10.0, 53.5, 58.5, LAB2), ("z", 32.0, 46.5, 49.5, LAB2), ("z", -22.0, 59.5, 62.5, LAB1))


def _on_sill(x, z, y, reach):
    return any(y == f and abs((x if way == "x" else z) - at) < 0.18 + reach and a < (z if way == "x" else x) < b
               for way, at, a, b, f in SILLS)


def trail(m, parts, size0, size1):
    """Footprints along the parts, left and right by turns, size0 metres long growing to size1."""
    total = sum(math.dist(a, b) for part in parts for a, b in zip(part, part[1:]))
    gone, k = 0.0, 0
    for part in parts:
        left = 0.0
        for a, b in zip(part, part[1:]):
            L = math.dist(a, b)
            ux, uz = (b[0] - a[0]) / L, (b[2] - a[2]) / L
            s = left
            while s < L:
                size = size0 + (size1 - size0) * (gone + s) / total
                side = 1 if k % 2 else -1
                x, z = a[0] + ux * s - uz * side * size * 0.38, a[2] + uz * s + ux * side * size * 0.38
                if _on_sill(x, z, a[1], size * 0.5):
                    k += 1
                    s += size * 2.3
                    continue
                w = size * 0.6
                q = [(x - uz * -w / 2 * side - ux * size / 2, z + ux * -w / 2 * side - uz * size / 2),
                     (x - uz * w / 2 * side - ux * size / 2, z + ux * w / 2 * side - uz * size / 2),
                     (x - uz * w / 2 * side + ux * size / 2, z + ux * w / 2 * side + uz * size / 2),
                     (x - uz * -w / 2 * side + ux * size / 2, z + ux * -w / 2 * side + uz * size / 2)]
                y = a[1] + 0.011 + 0.0004 * (k % 4)
                u0, v0, u1, v1 = m.decals.regions["foot"]
                look = dict(zip([(round(px - OX, 3), round(pz, 3)) for px, pz in q], [(u0, v0), (u1, v0), (u1, v1), (u0, v1)]))
                m.b.poly([(px - OX, y, pz) for px, pz in q], (0, 1, 0), "graffiti",
                         lambda pts, _n, look=look: [look[(round(p[0], 3), round(p[2], 3))] for p in pts])
                k += 1
                s += size * 2.3
            left = s - L
            gone += L


def story(m):
    """The signs, scratches, trails and small things."""
    b = m.b

    def on(axis, at, n, mid, y, w, name, lift=0.016, glow=False, h=None):
        """name flat on a wall: axis "x" a wall along x at z = at, "z" one along z at x = at."""
        u0, v0, u1, v1 = m.decals.regions[name]
        h = h or w * (v1 - v0) / (u1 - u0)
        nn, p, c = ((0, 0, n), at, mid - OX) if axis == "x" else ((n, 0, 0), at - OX, mid)
        b.group = bake_light.GLOW if glow else None
        flat(b, nn, p + n * lift, c - w / 2, c + w / 2, y, y + h, "graffiti", m.d(name))
        b.group = None
    # the hall: what each tank did; the alarm over every way in
    for name, x, z, n in (("tank_1", 40.0, 45.6, 1), ("tank_2", 56.0, 45.6, 1), ("tank_3", 40.0, 54.4, -1), ("tank_4", 56.0, 54.4, -1)):
        on("x", z, n, x, LAB2 + 0.08, 1.7, name, glow=True)
    on("x", 37.85, -1, 48.0, LAB2 + 4.5, 3.6, "breach", glow=True)
    on("z", 35.85, -1, 50.0, LAB2 + 3.2, 2.6, "breach", glow=True)
    on("z", 60.15, 1, 50.0, LAB2 + 3.2, 2.6, "breach", glow=True)
    on("z", 60.15, 1, 47.0, LAB2 + 0.9, 1.5, "claw")               # it went out this way
    on("x", 61.85, -1, 55.8, LAB2 + 1.4, 2.4, "crack")
    on("z", 36.15, 1, 60.0, LAB2 + 1.6, 2.0, "crack")
    # the control room's board
    on("x", 83.6, -1, 51.0, LAB2 + 1.58, 4.6, "status", lift=0.02, glow=True)
    # holding: the cells' numbers; cell 09, NINE's
    for k, z in enumerate((13.65, 20.95, 28.3)):
        on("z", 46.1, 1, z, LAB2 + 2.8, 1.0, "cell_%d" % (4 + k))
        on("z", 49.9, -1, z, LAB2 + 2.8, 1.0, "cell_%d" % (7 + k))
    on("z", 55.35, -1, 30.2, LAB2 + 1.5, 1.7, "tally")
    on("z", 55.35, -1, 27.6, LAB2 + 1.5, 1.7, "scratched")
    # the memos: on the hub's boards, the break room, the director's wall
    on("x", -4.006, -1, 38.75, LAB2 + 1.98, 2.2, "memo_dose")
    on("x", -2.794, 1, 38.75, LAB2 + 1.98, 2.2, "memo_grow")
    on("x", -0.606, -1, 57.25, LAB2 + 1.98, 2.2, "memo_knock")
    on("x", 0.606, 1, 57.25, LAB2 + 1.98, 2.0, "memo_feed")
    on("z", 65.75, -1, 5.6, LAB2 + 1.7, 3.0, "days")
    on("x", -10.15, -1, 61.8, LAB1 + 2.3, 2.6, "memo_raise")
    on("x", -10.15, -1, 61.8, LAB1 + 0.5, 2.2, "claw", lift=0.03)
    on("x", -22.15, -1, 63.0, LAB1 + 0.7, 1.5, "claw")
    on("z", 53.85, -1, 93.2, LAB1 + 2.0, 3.0, "memo_duck")
    trail(m, TRAIL_09, 0.3, 0.3)
    trail(m, TRAIL_BIG, 0.3, 0.85)
    duck(m, 42.3 - OX, LAB2, 58.4, 0.16)                               # a normal dose
    duck(m, 43.2 - OX, LAB2 + 1.1, -34.4, 0.34)                        # a bit more, on the cleanroom's bench
