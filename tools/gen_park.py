"""Map 3, the amusement park (working name THE PARK): writes scenes/maps/park.tscn. Edit this script and re-run it,
never the scene.

The plan (Tavish, 2026-12-07/08; the "Map 3: the amusement park (plan)" doc and layout draft 2,
/mnt/project-files/map3-park/park_layout_v2.png): an abandoned amusement park full of tall rides, with no wall round
it. Its edges are what a real park sits next to: the elevated highway on the north (a staff yard under it), the
park's resort hotel and the monorail on the west, the lake on the east behind the Splash Zone, the parking lots and
bus loop on the south, and a chain-link fence at the map's edge. Inside, the Main Gate (clock tower) forks into the
curving Frontier Street (west) and the Midway's game booths (east); the Hub and its carousel in the middle; the
coaster wraps round the Drop Tower (45 m, the tallest point) in the north; the Sky Wheel, stunt arena and Backlot
(staff yard: control room with the monorail's power switch, the Raiders' base) in the east; the Haunted House, the
go-karts, the pirate ship and mini golf in the west; the Splash Zone by the lake. The boss Volt (sniper) and his
spotters come in the next step; his four perches (Drop Tower top, Sky Wheel service tower, the coaster's lift hill,
the clock tower) are here already. Other names are placeholders until Tavish picks them.

The Riptide rules (plan doc): flat ground, no trees, rides and buildings break every long view, the gray box is the
collision (budget 60,000 collision triangles = 5,000 boxes), long sightlines under 15% (tools/riptide_sight.gd).

Coordinates: this script places everything in the layout's metres, u east 0..360 and v south 0..360 (the layout
picture's x and y, north up); the scene is Godot metres with the origin in the middle (x = u - 180, z = v - 180),
y up, the ground at y 0.
"""

import math
import os
import random

# Checks after a re-run: godot --headless -s tools/nav_bake.gd (the AI's paths), then
# godot --headless -s tools/riptide_audit.gd -- map=park and tools/riptide_swim.gd -- map=park (spawns, extracts,
# loot and ladders reachable), tools/riptide_sight.gd -- map=park (long sightlines) and tools/park_view.gd (pictures).

OUT = os.path.join(os.path.dirname(__file__), "..", "scenes", "maps", "park.tscn")

M = 360.0            # the map is M x M metres
HALF = M / 2
WALL_T = 0.3
SLAB_T = 0.25
DOOR_W = 2.2
DOOR_H = 2.4
LAKE_Y = -1.0        # the lake's surface
LAKE_BED = -4.0
KERB = 0.3           # the lake walk's kerb height
TUNNEL_Y = -4.0      # the staff tunnel's floor

COLOURS = [
    ("paving", (0.6, 0.57, 0.52)),
    ("path", (0.76, 0.72, 0.64)),
    ("asphalt", (0.3, 0.3, 0.32)),
    ("lawn", (0.4, 0.52, 0.33)),
    ("bush", (0.3, 0.5, 0.27)),       # exactly the bush colour: walk-through, blocks AI sight (box_map.gd)
    ("concrete", (0.6, 0.59, 0.56)),
    ("wall", (0.74, 0.71, 0.66)),
    ("wood", (0.5, 0.38, 0.26)),
    ("metal", (0.47, 0.5, 0.52)),
    ("steel", (0.42, 0.46, 0.56)),
    ("red", (0.66, 0.26, 0.22)),
    ("yellow", (0.8, 0.66, 0.27)),
    ("teal", (0.25, 0.55, 0.55)),
    ("purple", (0.46, 0.34, 0.56)),
    ("roof", (0.4, 0.4, 0.42)),
    ("fence", (0.5, 0.52, 0.5)),
    ("car_a", (0.55, 0.27, 0.2)),
    ("car_b", (0.24, 0.38, 0.52)),
    ("water", (0.16, 0.36, 0.46)),
    ("pool", (0.35, 0.62, 0.72)),
    ("rock", (0.56, 0.45, 0.36)),     # themed rockwork
    ("hedge", (0.28, 0.45, 0.25)),    # a solid clipped hedge (not the walk-through bush colour)
    ("field", (0.56, 0.54, 0.43)),    # (0.40.5) the land outside the fence
    ("hill", (0.6, 0.62, 0.52)),       # (0.40.5) the far hills
    ("far_wall", (0.68, 0.66, 0.63)), # (0.40.5) the town outside: walls...
    ("far_roof", (0.46, 0.43, 0.42)), # ...and roofs
]
C = {name: i for i, (name, _) in enumerate(COLOURS)}

boxes = []          # (cx, cy, cz, sx, sy, sz, yaw, pitch, colour, flag) in Godot metres
loot = []           # (name, kind, x, y, z, yaw, table, place)
ladders = []        # (x, y, z, yaw, height, place)
extracts = []       # (name, label, x, y, z[, power switch id])
player_spawns = []  # (x, y, z)
enemy_spawns = []
perches = []
volt_spots = []   # (x, z, y, face x, face z, kind): Volt's patrol on the Drop Tower (0.40.18)
switches = []
labels = []         # (text, u, v, big) for the minimap
footprints = []     # (u0, v0, u1, v1) of buildings and rides
holes = []          # terrain holes (u0, v0, u1, v1)


def G(u, v):
    """Layout metres -> Godot x, z."""
    return u - HALF, v - HALF


def fmt(v):
    s = f"{v:.3f}".rstrip("0").rstrip(".")
    if s in ("-0", ""):
        return "0"
    return s


def box(u0, y0, v0, u1, y1, v1, colour, solid=True):
    """An axis-aligned box between two corners (layout metres, y up)."""
    u0, u1 = min(u0, u1), max(u0, u1)
    y0, y1 = min(y0, y1), max(y0, y1)
    v0, v1 = min(v0, v1), max(v0, v1)
    if u1 - u0 < 0.01 or y1 - y0 < 0.01 or v1 - v0 < 0.01:
        return
    x, z = G((u0 + u1) / 2, (v0 + v1) / 2)
    boxes.append((x, (y0 + y1) / 2, z, u1 - u0, y1 - y0, v1 - v0, 0.0, 0.0, C[colour], 1 if solid else 0))


def obox(cu, cy, cv, su, sy, sv, yaw, colour, pitch=0.0, solid=True):
    """A turned box: centre, size, yaw in degrees (local z along (sin yaw, cos yaw) in u, v), pitch."""
    x, z = G(cu, cv)
    boxes.append((x, cy, z, su, sy, sv, yaw, pitch, C[colour], 1 if solid else 0))


def beam(a, b, w, h, colour="steel", solid=True):
    """A w x h beam from point a to point b (u, y, v)."""
    au, ay, av = a
    bu, by, bv = b
    du, dv, dy = bu - au, bv - av, by - ay
    horiz = math.hypot(du, dv)
    length = math.hypot(horiz, dy)
    if length < 0.01:
        return
    yaw = math.degrees(math.atan2(du, dv)) if horiz > 0.001 else 0.0
    pitch = -math.degrees(math.asin(max(-1.0, min(1.0, dy / length))))
    obox((au + bu) / 2, (ay + by) / 2, (av + bv) / 2, w, h, length, yaw, colour, pitch, solid)


def ramp(a, b, width, colour="concrete", t=SLAB_T):
    """A sloped slab whose top surface runs from a to b (u, y, v)."""
    au, ay, av = a
    bu, by, bv = b
    du, dv = bu - au, bv - av
    horiz = math.hypot(du, dv)
    length = math.hypot(horiz, by - ay)
    yaw = math.degrees(math.atan2(du, dv))
    pitch = -math.degrees(math.asin((by - ay) / length))
    p = math.radians(pitch)
    nh, ny = math.sin(p), math.cos(p)
    cy = (ay + by) / 2 - ny * t / 2
    along = -nh * t / 2
    cu = (au + bu) / 2 + du / horiz * along
    cv = (av + bv) / 2 + dv / horiz * along
    obox(cu, cy, cv, width, t, length, yaw, colour, pitch)


def wall(axis, at, a0, a1, y0, h, colour="wall", openings=(), t=WALL_T, solid=True):
    """A wall along u (axis "u", at = v) or along v (axis "v", at = u) from a0 to a1, with openings
    (centre, width, bottom, top) cut out of it."""
    a0, a1 = min(a0, a1), max(a0, a1)
    cuts = [(max(c - w / 2, a0), min(c + w / 2, a1), lo, min(hi, h)) for c, w, lo, hi in openings]

    def piece(p0, p1, b, top):
        if p1 - p0 < 0.01 or top - b < 0.01:
            return
        if axis == "u":
            box(p0, y0 + b, at - t / 2, p1, y0 + top, at + t / 2, colour, solid)
        else:
            box(at - t / 2, y0 + b, p0, at + t / 2, y0 + top, p1, colour, solid)

    edges = sorted({a0, a1} | {v for o in cuts for v in o[:2] if a0 < v < a1})
    for p0, p1 in zip(edges, edges[1:]):
        mid = (p0 + p1) / 2
        gaps = sorted((lo, hi) for o0, o1, lo, hi in cuts if o0 <= mid <= o1)
        y = 0.0
        for lo, hi in gaps:
            piece(p0, p1, y, lo)
            y = max(y, hi)
        piece(p0, p1, y, h)


def door(c, w=DOOR_W):
    return (c, max(w, DOOR_W), 0.0, DOOR_H)


def gateway(c, w=4.0, h=3.4):
    return (c, w, 0.0, h)


def window(c, w=1.6, lo=1.0, hi=2.2):
    return (c, w, lo, hi)


def slab(u0, u1, v0, v1, top, colour="concrete", cut=(), t=SLAB_T):
    """A floor or roof slab with its top at `top`, with rectangular holes (u0, u1, v0, v1) cut out."""
    us = sorted({u0, u1} | {x for h in cut for x in (h[0], h[1]) if u0 < x < u1})
    vs = sorted({v0, v1} | {x for h in cut for x in (h[2], h[3]) if v0 < x < v1})
    for j in range(len(vs) - 1):
        run = None
        for i in range(len(us) - 1):
            cu, cv = (us[i] + us[i + 1]) / 2, (vs[j] + vs[j + 1]) / 2
            if not any(h[0] <= cu <= h[1] and h[2] <= cv <= h[3] for h in cut):
                run = (run[0] if run else us[i], us[i + 1])
                continue
            if run:
                box(run[0], top - t, vs[j], run[1], top, vs[j + 1], colour)
                run = None
        if run:
            box(run[0], top - t, vs[j], run[1], top, vs[j + 1], colour)


def room(u0, u1, v0, v1, y, h, colour="wall", n=(), s=(), w=(), e=(), floor=None, roof="roof", t=WALL_T):
    """Four walls (openings per side), an optional floor and roof."""
    wall("u", v0, u0, u1, y, h, colour, n, t)
    wall("u", v1, u0, u1, y, h, colour, s, t)
    wall("v", u0, v0, v1, y, h, colour, w, t)
    wall("v", u1, v0, v1, y, h, colour, e, t)
    if floor:
        slab(u0, u1, v0, v1, y, floor)
    if roof:
        slab(u0, u1, v0, v1, y + h + SLAB_T, roof)


def ladder(u, y, v, yaw, height, place):
    x, z = G(u, v)
    ladders.append((x, y, z, yaw, height, place))


def add_loot(place, kind, u, y, v, yaw=0.0, table=None):
    n = sum(1 for item in loot if item[0].startswith(place + "_")) + 1
    x, z = G(u, v)
    loot.append((f"{place}_{kind.capitalize()}{n}", kind, x, y, z, yaw, table or kind, place))


def spawn(u, v, y=0.0):
    x, z = G(u, v)
    player_spawns.append((x, y, z))


def label(text, u, v, big=0):
    labels.append((text, u, v, big))


def footprint(u0, v0, u1, v1):
    footprints.append((min(u0, u1), min(v0, v1), max(u0, u1), max(v0, v1)))


def mirror_v(start, v_sum):
    """Mirror the boxes added since `start` north-south about v = v_sum / 2."""
    z_sum = v_sum - 2 * HALF
    for i in range(start, len(boxes)):
        cx, cy, cz, sx, sy, sz, yaw, pitch, colour, flag = boxes[i]
        boxes[i] = (cx, cy, z_sum - cz, sx, sy, sz, 180.0 - yaw if (yaw or pitch) else 0.0, pitch, colour, flag)


def stairwell(u0, v0, levels, doors, colour="concrete", roof=True, flip=False):
    """An 8 x 14 m walled switchback stairwell at (u0, v0) serving `levels` (top first), with doors
    {level index: side}. Even levels land on the north landing, odd ones on the south; flip mirrors it."""
    start = len(boxes)
    if flip:
        doors = {k: {"N": "S", "S": "N"}.get(s, s) for k, s in doors.items()}
    u1, v1 = u0 + 8.0, v0 + 14.0
    for k, y in enumerate(levels):
        north = k % 2 == 0
        slab(u0, u1, v0 if north else v1 - 3.0, v0 + 3.0 if north else v1, y, "concrete")
        if k + 1 < len(levels):
            y2 = levels[k + 1]
            if north:
                ramp((u0 + 1.9, y, v0 + 3.0), (u0 + 1.9, y2, v1 - 3.0), 3.8)
            else:
                ramp((u0 + 6.1, y, v1 - 3.0), (u0 + 6.1, y2, v0 + 3.0), 3.8)
    top, bottom = levels[0] + 3.2, levels[-1] - SLAB_T
    box(u0 + 3.8, bottom, v0 + 3.0, u0 + 4.2, top, v1 - 3.0, colour)
    sides = {"N": [], "S": [], "W": [], "E": []}
    for k, side in doors.items():
        y = levels[k]
        lo, hi = y - bottom, y - bottom + DOOR_H
        north = k % 2 == 0
        if side in "NS":
            sides[side].append((u0 + 2.0 if north else u0 + 6.0, DOOR_W, lo, hi))
        else:
            sides[side].append((v0 + 1.5 if north else v1 - 1.5, DOOR_W, lo, hi))
    h = top - bottom
    wall("u", v0, u0, u1, bottom, h, colour, sides["N"])
    wall("u", v1, u0, u1, bottom, h, colour, sides["S"])
    wall("v", u0, v0, v1, bottom, h, colour, sides["W"])
    wall("v", u1, v0, v1, bottom, h, colour, sides["E"])
    if roof:
        slab(u0, u1, v0, v1, top + SLAB_T, "roof")
    if flip:
        mirror_v(start, 2 * v0 + 14.0)
    footprint(u0, v0, u1, v1)


def grid_building(u0, v0, cell, rows, y, h, colour="wall", doors=(), win_every=0, win_phase=0, floor=None,
                  roof="roof", windows_on=("N", "S", "W", "E")):
    """A building drawn as a grid of cells: rows of characters, one per cell; ' ' is outside, '#' is solid
    (no walls drawn round it), and walls go between cells with different letters. doors = (i, j, side)."""
    nj, ni = len(rows), len(rows[0])
    assert all(len(r) == ni for r in rows), "rows must be the same length"

    def at(i, j):
        if 0 <= i < ni and 0 <= j < nj:
            return rows[j][i]
        return " "

    door_edges = set()
    for i, j, side in doors:
        if side == "N":
            door_edges.add(("h", j, i))
        elif side == "S":
            door_edges.add(("h", j + 1, i))
        elif side == "W":
            door_edges.add(("v", i, j))
        else:
            door_edges.add(("v", i + 1, j))
        assert at(i, j) not in " #", f"door on an empty cell {(i, j)}"

    def edge(a, b):
        if a == b or "#" in (a, b) or (a == " " and b == " "):
            return False
        return True

    for j in range(nj + 1):
        run, opens = None, []
        for i in range(ni + 1):
            a, b = at(i, j - 1), at(i, j)
            on = i < ni and edge(a, b)
            if on:
                if run is None:
                    run = i
                c = u0 + (i + 0.5) * cell
                outside = " " in (a, b)
                side = "S" if a != " " else "N"
                if ("h", j, i) in door_edges:
                    opens.append(door(c))
                elif outside and win_every and i % win_every == win_phase and side in windows_on:
                    opens.append(window(c))
            elif run is not None:
                wall("u", v0 + j * cell, u0 + run * cell, u0 + i * cell, y, h, colour, opens)
                run, opens = None, []
    for i in range(ni + 1):
        run, opens = None, []
        for j in range(nj + 1):
            a, b = at(i - 1, j), at(i, j)
            on = j < nj and edge(a, b)
            if on:
                if run is None:
                    run = j
                c = v0 + (j + 0.5) * cell
                outside = " " in (a, b)
                side = "E" if a != " " else "W"
                if ("v", i, j) in door_edges:
                    opens.append(door(c))
                elif outside and win_every and j % win_every == win_phase and side in windows_on:
                    opens.append(window(c))
            elif run is not None:
                wall("v", u0 + i * cell, v0 + run * cell, v0 + j * cell, y, h, colour, opens)
                run, opens = None, []
    for top, col in ((y, floor), (y + h + SLAB_T, roof)):
        if not col:
            continue
        for j in range(nj):
            i = 0
            while i < ni:
                if at(i, j) in " #":
                    i += 1
                    continue
                k = i
                while k < ni and at(k, j) not in " #":
                    k += 1
                box(u0 + i * cell, top - SLAB_T, v0 + j * cell, u0 + k * cell, top, v0 + (j + 1) * cell, col)
                i = k


def octagon(cu, cv, r, y0, y1, colour, solid=True, n=None):
    """A round platform of radius r, built from n strips along u (so it reads round from above)."""
    n = n or max(3, min(14, int(r / 1.5)))
    for k in range(n):
        va, vb = cv - r + 2 * r * k / n, cv - r + 2 * r * (k + 1) / n
        d = min(abs(va - cv), abs(vb - cv)) if (va - cv) * (vb - cv) > 0 else 0.0
        half = math.sqrt(max(r * r - d * d, 0.0)) * 0.98
        box(cu - half, y0, va, cu + half, y1, vb, colour, solid)


def ring_wall(cu, cv, r, y0, h, colour, gaps=(), segs=16, t=0.4):
    """A ring of straight wall segments (segment k missing when k is in gaps)."""
    for k in range(segs):
        if k in gaps:
            continue
        a0, a1 = 2 * math.pi * k / segs, 2 * math.pi * (k + 1) / segs
        pu0, pv0 = cu + r * math.cos(a0), cv + r * math.sin(a0)
        pu1, pv1 = cu + r * math.cos(a1), cv + r * math.sin(a1)
        beam((pu0, y0 + h / 2, pv0), (pu1, y0 + h / 2, pv1), t, h, colour)


def paint(u0, v0, u1, v1, colour, lift=0.02):
    """A flat painted patch on the ground (looks only)."""
    box(u0, lift - 0.01, v0, u1, lift, v1, colour, solid=False)


def path(points, width, colour="path", lift=0.03):
    """A painted footpath along a polyline (looks only)."""
    for (au, av), (bu, bv) in zip(points, points[1:]):
        length = math.hypot(bu - au, bv - av)
        yaw = math.degrees(math.atan2(bu - au, bv - av))
        obox((au + bu) / 2, lift - 0.005, (av + bv) / 2, width, 0.01, length + width * 0.5, yaw, colour, solid=False)
    for pu, pv in points[1:-1]:
        octagon(pu, pv, width / 2, lift - 0.012, lift - 0.002, colour, solid=False, n=3)


def planter(u0, v0, u1, v1, hedge=False):
    """A low concrete planter with a bush on top (the bush is walk-through and blocks AI sight); hedge=True grows
    a clipped 2 m hedge instead (solid: it hides you and stops shots)."""
    box(u0, 0, v0, u1, 0.45, v1, "concrete")
    if hedge:
        box(u0 + 0.2, 0.45, v0 + 0.2, u1 - 0.2, 2.1, v1 - 0.2, "hedge")
    else:
        box(u0 + 0.2, 0.45, v0 + 0.2, u1 - 0.2, 1.15, v1 - 0.2, "bush", solid=False)


def stall(u0, v0, u1, v1, face, colour="wall", h=3.0, place=None, kind="crate"):
    """A small closed hut with one door on side `face`, and a loot spot inside if `place` is given."""
    cu, cv = (u0 + u1) / 2, (v0 + v1) / 2
    sides = {"N": (), "S": (), "W": (), "E": ()}
    sides[face] = [door(cu if face in "NS" else cv)]
    room(u0, u1, v0, v1, 0, h, colour, n=sides["N"], s=sides["S"], w=sides["W"], e=sides["E"])
    footprint(u0, v0, u1, v1)
    if not place:
        return
    du, dv = {"N": (0, 1), "S": (0, -1), "W": (1, 0), "E": (-1, 0)}[face]
    add_loot(place, kind, cu + du * (u1 - u0) * 0.3, 0, cv + dv * (v1 - v0) * 0.3)


def booth(u0, v0, u1, v1, face, colour="red"):
    """A midway game booth: open on side `face` behind a counter, a staff door on the side, an awning."""
    h = 3.0
    side_u = [door((u0 + u1) / 2)] if face in "WE" else []
    side_v = [door((v0 + v1) / 2)] if face in "NS" else []
    if face != "N":
        wall("u", v0, u0, u1, 0, h, colour, side_u if face in ("E", "W") else [])
    if face != "S":
        wall("u", v1, u0, u1, 0, h, colour)
    if face != "W":
        wall("v", u0, v0, v1, 0, h, colour, side_v)
    if face != "E":
        wall("v", u1, v0, v1, 0, h, colour)
    c = 0.6
    if face == "N":
        box(u0, 0, v0, u1, 1.1, v0 + c, "wood")
    elif face == "S":
        box(u0, 0, v1 - c, u1, 1.1, v1, "wood")
    elif face == "W":
        box(u0, 0, v0, u0 + c, 1.1, v1, "wood")
    else:
        box(u1 - c, 0, v0, u1, 1.1, v1, "wood")
    box(u0 - 0.3, h, v0 - 0.3, u1 + 0.3, h + 0.3, v1 + 0.3, "yellow")
    footprint(u0, v0, u1, v1)


def car(u, v, along="u", colour="car_a"):
    lu, lv = (4.4, 1.9) if along == "u" else (1.9, 4.4)
    box(u - lu / 2, 0, v - lv / 2, u + lu / 2, 1.0, v + lv / 2, colour)
    if along == "u":
        box(u - lu * 0.3, 1.0, v - lv * 0.45, u + lu * 0.2, 1.5, v + lv * 0.45, colour)
    else:
        box(u - lu * 0.45, 1.0, v - lv * 0.3, u + lu * 0.45, 1.5, v + lv * 0.2, colour)


def crate_stack(u, v, n=2, s=1.3):
    for k in range(n):
        box(u - s / 2, k * s, v - s / 2, u + s / 2, (k + 1) * s, v + s / 2, "wood")


# ---------------------------------------------------------------- the edges: highway, parking, lake, fence

def edges():
    # The chain-link fence at the map's edge (it dips into the lake on the east side).
    wall("u", 0.2, 0, M, 0, 4.0, "fence", t=0.2)
    wall("u", M - 0.2, 0, M, 0, 4.0, "fence", t=0.2)
    wall("v", 0.2, 0, M, 0, 4.0, "fence", t=0.2)
    wall("v", M - 0.2, 0, 118.2, 0, 4.0, "fence", t=0.2)
    wall("v", M - 0.2, 118.2, 309.4, LAKE_BED, 4.0 - LAKE_BED, "fence", t=0.2)
    wall("v", M - 0.2, 309.4, M, 0, 4.0, "fence", t=0.2)
    # The elevated highway along the north edge (deck at 7..8 m), on piers, with the staff yard under it.
    box(0, 7.0, 2.0, M, 8.0, 20.0, "concrete")
    box(0, 8.0, 2.0, M, 9.0, 2.6, "concrete")
    box(0, 8.0, 19.4, M, 9.0, 20.0, "concrete")
    for u in range(12, 360, 24):
        for v in (3.5, 16.5):
            box(u - 0.8, 0, v - 0.8, u + 0.8, 7.0, v + 0.8, "concrete")
        box(u - 0.8, 6.0, 3.5, u + 0.8, 7.0, 16.5, "concrete")
    label("HIGHWAY", 60, 11)
    for u, v, along, col in ((40, 12, "u", "car_b"), (100, 8, "u", "car_a"), (170, 14, "u", "car_b"),
                             (205, 9, "u", "car_a"), (260, 13, "u", "car_b")):
        box(u - 4, 0, v - 1.3, u + 4, 3.2, v + 1.3, col)          # parked trucks
    for u, v in ((62, 14), (140, 6), (190, 7), (236, 16), (300, 6), (340, 14)):
        box(u - 3, 0, v - 1.2, u + 3, 2.6, v + 1.2, "metal")      # containers
    for u, v in ((52, 6), (118, 15), (225, 6), (280, 15)):
        crate_stack(u, v, 2)
    add_loot("Yard", "crate", 54, 0, 8, table="field")
    add_loot("Yard", "crate", 122, 0, 13, table="field")
    add_loot("Yard", "crate", 228, 0, 9, table="field")
    add_loot("Yard", "crate", 282, 0, 12, table="field")
    # The parking lots and the bus loop on the south.
    paint(0, 330, M, M, "asphalt")
    for u in range(110, 330, 6):
        paint(u - 0.1, 333, u + 0.1, 342, "path", 0.04)
        paint(u - 0.1, 348, u + 0.1, 357, "path", 0.04)
    cars = [(116, 337), (128, 337), (146, 337), (164, 352), (176, 337), (200, 352), (218, 337), (236, 352),
            (242, 337), (260, 352), (272, 337), (296, 352), (308, 337), (320, 352), (128, 352), (188, 337)]
    for k, (u, v) in enumerate(cars):
        car(u + 3, v + 0.5, "v", "car_a" if k % 2 else "car_b")
    for u, v in ((20, 338), (36, 352)):
        box(u, 0, v - 1.3, u + 12, 3.2, v + 1.3, "yellow")      # buses
    box(56, 0, 334, 66, 2.8, 337, "metal")                      # bus shelter
    box(56, 2.8, 334, 66, 3.0, 338.5, "roof")
    label("BUS LOOP", 40, 352)
    label("PARKING", 260, 345, 1)
    for u in (100, 150, 222, 300):
        box(u - 1.5, 0, 322, u + 1.5, 2.6, 325, "teal")          # ticket kiosks
    for u0 in list(range(4, 150, 18)) + list(range(214, 322, 18)):
        planter(u0, 326.5, u0 + 10, 328.5, hedge=True)
        box(u0, 0, 323.5, u0 + 1.2, 2.1, 326.5, "hedge")           # a hedge return, so the walk behind isn't a corridor
    # The lake on the east: a kerbed lake walk, ladders out of the water, the boat pier and boathouse.
    box(328.8, LAKE_BED, 118.2, 330.6, KERB, 309.4, "concrete")
    box(330.6, LAKE_BED, 118.2, M, KERB, 120.0, "concrete")
    box(330.6, LAKE_BED, 307.5, M, KERB, 309.4, "concrete")
    label("LAKE", 345, 220, 1)
    for v in (140.0, 192.0, 236.0, 280.0):
        ladder(331.0, LAKE_Y - 1.6, v, 90, KERB - (LAKE_Y - 1.6), "Water")
    ladder(345.0, LAKE_Y - 1.6, 307.1, 180, KERB - (LAKE_Y - 1.6), "Water")
    ladder(345.0, LAKE_Y - 1.6, 120.4, 0, KERB - (LAKE_Y - 1.6), "Water")
    box(330.6, -0.2, 166.0, 352.0, KERB, 174.0, "wood")         # boat pier
    for u in (334, 341, 348):
        for v in (166.5, 173.5):
            box(u - 0.3, LAKE_BED, v - 0.3, u + 0.3, -0.2, v + 0.3, "wood")
    ladder(352.4, LAKE_Y - 1.6, 170.0, 90, KERB - (LAKE_Y - 1.6), "Water")
    for k, v in enumerate((164.0, 176.0)):
        box(336 + k * 6, LAKE_Y - 0.2, v - 1.2, 340 + k * 6, LAKE_Y + 0.4, v + 1.2, "red")   # rowboats
    stall(321.5, 160, 328.5, 166, "E", "wood", place="Boathouse")
    label("BOATS", 342, 178)
    # The flume's outflow pontoon: swim out from the Splash Zone and climb on to leave.
    box(337.0, -0.9, 291.0, 349.0, -0.5, 301.0, "wood")
    ladder(336.6, LAKE_Y - 1.6, 296.0, -90, -0.5 - (LAKE_Y - 1.6), "Water")
    ladder(349.4, LAKE_Y - 1.6, 296.0, 90, -0.5 - (LAKE_Y - 1.6), "Water")
    x, z = G(343, 296)
    extracts.append(("FlumeOut", "FLUME OUTFLOW", x, -0.5, z))
    label("FLUME OUT", 343, 287)
    stall(334, 314, 346, 324, "W", "wood")                      # boat store by the south kerb


# ---------------------------------------------------------------- the resort hotel and the monorail (west)

def hotel():
    """The park's resort hotel: 22 x 170 m, four storeys, two stairwells, a lobby, diner and rooms."""
    U0, V0, CELL, NI, NJ = 4.0, 90.0, 2.0, 11, 85
    levels = [14.5, 11.0, 7.5, 4.0, 0.0]
    stairs = [(18.0, 90.0), (18.0, 246.0)]
    for su, sv in stairs:
        stairwell(su, sv, levels, {0: "W", 1: "W", 2: "W", 3: "W", 4: "W"})

    def blank():
        return [[" "] * NI for _ in range(NJ)]

    def fill(g, i0, i1, j0, j1, ch):
        for j in range(j0, j1 + 1):
            for i in range(i0, i1 + 1):
                g[j][i] = ch

    # Ground floor: lobby and corridor (L), the manager's office (m), the gift shop and lounge (g), offices
    # (o, p), the diner and kitchen (k, r).
    g = blank()
    fill(g, 0, 10, 0, 84, "L")
    fill(g, 7, 10, 0, 6, "#")
    fill(g, 7, 10, 78, 84, "#")
    fill(g, 0, 4, 0, 6, "m")
    fill(g, 0, 4, 7, 32, "g")
    fill(g, 7, 10, 7, 19, "o")
    fill(g, 7, 10, 20, 32, "p")
    fill(g, 0, 4, 52, 84, "k")
    fill(g, 7, 10, 52, 77, "r")
    rows = ["".join(r) for r in g]
    doors = [(4, 3, "E"), (4, 20, "E"), (4, 12, "E"), (7, 13, "W"), (7, 26, "W"), (4, 64, "E"), (4, 76, "E"),
             (7, 58, "W"), (7, 70, "W"), (10, 64, "E"), (10, 41, "E"), (10, 43, "E"), (0, 42, "W"), (5, 0, "N"),
             (6, 84, "S")]
    grid_building(U0, V0, CELL, rows, 0.0, 4.0 - SLAB_T, "wall", doors, win_every=3, win_phase=1, floor=None,
                  roof=None)
    # Upper floors: a corridor down the middle (C), guest rooms both sides.
    for fl, y in ((1, 4.0), (2, 7.5), (3, 11.0)):
        g = blank()
        fill(g, 5, 6, 0, 84, "C")
        fill(g, 7, 10, 0, 6, "#")
        fill(g, 7, 10, 78, 84, "#")
        doors = []
        n = 0
        j = 0
        while j < NJ:
            j1 = min(j + 2, NJ - 1) if NJ - j > 4 else NJ - 1
            fill(g, 0, 4, j, j1, "ab"[n % 2])
            doors.append((4, (j + j1) // 2, "E"))
            n += 1
            j = j1 + 1
        j, n = 7, 0
        while j <= 77:
            j1 = j + 2 if 77 - j > 4 else 77
            fill(g, 7, 10, j, j1, "pq"[n % 2])
            doors.append((7, (j + j1) // 2, "W"))
            n += 1
            j = j1 + 1
        rows = ["".join(r) for r in g]
        grid_building(U0, V0, CELL, rows, y, 3.5 - SLAB_T, "wall", doors, win_every=3, win_phase=1, roof=None)
        for k, jj in enumerate(range(1, NJ - 2, 9)):
            add_loot("Hotel", "crate" if k % 2 else "locker", U0 + 1.5, y, V0 + jj * CELL + 1.0, 90)
        for k, jj in enumerate(range(12, 76, 9)):
            add_loot("Hotel", "crate", U0 + 21.0, y, V0 + jj * CELL + 1.0, -90)
    cut = [(su, su + 8.0, sv, sv + 14.0) for su, sv in stairs]
    for y in (4.0, 7.5, 11.0, 14.5):
        slab(U0, U0 + NI * CELL, V0, V0 + NJ * CELL, y, "concrete" if y < 14 else "roof", cut)
    wall("u", V0, U0, U0 + 22, 14.5, 1.8, "wall")              # roof parapet
    wall("u", V0 + 170, U0, U0 + 22, 14.5, 1.8, "wall")
    wall("v", U0, V0, V0 + 170, 14.5, 1.8, "wall")
    wall("v", U0 + 22, V0, V0 + 170, 14.5, 1.8, "wall")
    # Roof plant: lift motor rooms, AC units and water tanks across the roof (rooftop views stay short).
    for k, v in enumerate(range(112, 246, 16)):
        u0, u1 = (U0 + 1.0, U0 + 14.0) if k % 2 else (U0 + 8.0, U0 + 21.0)
        box(u0, 14.5, v, u1, 17.0, v + 4.0, "concrete")
    # Furniture: the front desk, diner tables and counters, office desks.
    box(14, 0, 168, 20, 1.1, 170, "wood")
    for u, v in ((20, 200), (23, 208), (20, 216), (23, 224), (20, 232), (23, 240)):
        box(u - 0.9, 0, v - 0.9, u + 0.9, 0.8, v + 0.9, "wood")
    box(4.5, 0, 200, 6, 1.0, 250, "metal")
    box(9.5, 0, 210, 11, 1.0, 240, "metal")
    for v in (110, 120, 130, 140):
        box(6, 0, v, 9, 0.6, v + 1.5, "metal")
    add_loot("Hotel", "safe", 24.5, 0, 140, -90)
    add_loot("Hotel", "locker", 25.0, 0, 118, -90)
    add_loot("Diner", "crate", 6.0, 0, 228, 90)
    add_loot("Diner", "crate", 6.0, 0, 252, 90)
    add_loot("Hotel", "locker", 5.0, 0, 145, 90)
    add_loot("Hotel", "crate", 6.0, 0, 96, 90)
    footprint(U0, V0, U0 + 22, V0 + 170)
    label("RESORT HOTEL", 15, 175, 1)
    spawn(15, 297)
    # The pool terrace south of the hotel.
    paint(4, 262, 30, 300, "path")
    box(8, 0, 270, 24, 0.5, 271, "concrete")
    box(8, 0, 285, 24, 0.5, 286, "concrete")
    box(8, 0, 271, 9, 0.5, 285, "concrete")
    box(23, 0, 271, 24, 0.5, 285, "concrete")
    paint(9, 271, 23, 285, "pool", 0.05)
    for u in (10, 14, 18):
        box(u, 0, 290, u + 2, 0.5, 291, "wood")                   # sun loungers
    add_loot("Hotel", "crate", 26, 0, 292, table="field")


def monorail():
    """The monorail beam along the hotel's east side, and its station (an extract that needs power)."""
    box(27.2, 4.0, 40.0, 28.8, 5.0, 300.0, "concrete")
    for v in range(44, 300, 20):
        if 60 <= v <= 86:
            continue
        box(27.5, 0, v - 0.5, 28.5, 4.0, v + 0.5, "concrete")
    box(26.6, 5.0, 64.0, 29.4, 8.4, 82.0, "teal")               # the train
    box(29.5, 6.0 - SLAB_T, 62.0, 44.0, 6.0, 84.0, "concrete")  # platform
    for u, v in ((30, 62.5), (43.5, 62.5), (30, 83.5), (43.5, 83.5), (36.5, 62.5), (36.5, 83.5)):
        box(u - 0.4, 0, v - 0.4, u + 0.4, 6.0 - SLAB_T, v + 0.4, "concrete")
    wall("u", 62.2, 29.5, 44.0, 6.0, 1.1, "metal", t=0.2)
    wall("u", 83.8, 29.5, 44.0, 6.0, 1.1, "metal", t=0.2)
    box(29.5, 6.0, 64.0, 29.7, 6.3, 82.0, "yellow")
    box(31, 6.0, 70, 33, 9.0, 72, "concrete")
    box(29.5, 9.5, 62.0, 44.0, 9.75, 84.0, "roof")
    for u, v in ((43.6, 62.4), (43.6, 83.6)):
        box(u - 0.2, 6.0, v - 0.2, u + 0.2, 9.5, v + 0.2, "metal")
    stairwell(44.0, 66.0, [6.0, 3.0, 0.0], {0: "W", 2: "E"})
    x, z = G(36.5, 74.0)
    extracts.append(("Monorail", "MONORAIL", x, 6.0, z, "monorail"))
    footprint(29.5, 62.0, 44.0, 84.0)
    label("MONORAIL", 38, 56)
    add_loot("Monorail", "crate", 32, 6.0, 80, table="crate")


# ---------------------------------------------------------------- the Main Gate (south)

def gate():
    """The Main Gate: the gift shop, the turnstiles under an arch (the way in is centred on u 180), the clock tower
    (a Volt perch) and the ticket office east of it, ticket booths at the sides."""
    room(156, 173.7, 300, 311, 0, 5.75, "wall", n=[door(165)], s=[door(164, 3.0)], w=[window(305.5, 2.0)],
         e=[], roof="roof")
    for v in (302.5, 306.5):
        box(158, 0, v, 170, 1.4, v + 1.0, "wood")
    add_loot("GiftShop", "crate", 171, 0, 303)
    add_loot("GiftShop", "locker", 157, 0, 309, 90)
    footprint(156, 300, 174, 311)
    box(174, 5.5, 300, 186, 6.5, 311, "red")                           # the arch over the turnstiles
    for u in (176.5, 179.5, 182.5):
        box(u, 0, 305, u + 0.6, 1.0, 306, "metal")
    stairwell(186.0, 297.0, [16.0, 12.0, 8.0, 4.0, 0.0], {0: "S", 4: "W"}, colour="red", flip=True)
    box(186, 16.0 - SLAB_T, 311.0, 194, 16.0, 314.0, "concrete")      # the clock balcony
    wall("u", 313.9, 186, 194, 16.0, 1.1, "red", t=0.2)
    wall("v", 186.1, 311.0, 314.0, 16.0, 1.1, "red", t=0.2)
    wall("v", 193.9, 311.0, 314.0, 16.0, 1.1, "red", t=0.2)
    box(188, 20.0, 296.6, 192, 23.0, 297.0, "yellow")                  # clock faces
    box(188, 20.0, 311.0, 192, 23.0, 311.4, "yellow")
    x, z = G(190, 312.5)
    perches.append((x, 16.0, z, 0, 1, G(182.0, 309.5)))   # (ground: out of the stair's door, for his spotters)
    room(194.3, 204, 300, 311, 0, 4.0, "wall", n=[door(199)], e=[window(305.5, 2.4, 1.0, 2.0)], s=[window(199, 2.0)])
    add_loot("Tickets", "safe", 202.5, 0, 309, -90, table="safe")
    footprint(194.3, 300, 204, 311)
    label("MAIN GATE", 180, 318, 1)
    for u in (146, 208):
        room(u, u + 6, 312, 319, 0, 2.6, "teal", n=[door(u + 3)], s=[window(u + 3, 2.0)])
        add_loot("Tickets", "crate", u + 3, 0, 314)
    x, z = G(180, 324)
    extracts.append(("MainGate", "MAIN GATE", x, 0.0, z))
    x, z = G(42, 346)
    extracts.append(("BusLot", "BUS LOT", x, 0.0, z))
    for u, v in ((70, 340), (150, 345), (285, 345)):
        spawn(u, v)
    paint(140, 296, 220, 330, "path")
    for u0 in (150, 200):
        planter(u0, 290, u0 + 8, 292)


# ---------------------------------------------------------------- paths and the Hub

PATHS = [
    ([(180, 296), (150, 285), (120, 262), (112, 232), (128, 205), (160, 188)], 7),   # Frontier Street
    ([(180, 296), (215, 282), (245, 262), (252, 232), (232, 205), (200, 188)], 7),   # the Midway
    ([(112, 232), (80, 232), (80, 203), (45, 203), (45, 140), (70, 110)], 5),       # west loop, round the Haunted House
    ([(252, 232), (295, 222), (318, 180), (318, 130), (290, 118)], 5),                # east loop
    ([(180, 162), (180, 120)], 6),                                                    # Hub to the Drop Tower
    ([(162, 170), (120, 140), (90, 126)], 5),
    ([(198, 170), (240, 145), (290, 118)], 5),
    ([(70, 110), (110, 60), (180, 42), (240, 48), (244, 67)], 5),                     # north loop
    ([(244, 67), (326, 67)], 6),                                                      # the Backlot's yard road
    ([(282, 67), (282, 118), (290, 118)], 5),
    ([(128, 205), (80, 228)], 4),
    ([(232, 205), (295, 222)], 4),
    ([(180, 311), (180, 330)], 10),                                                   # gate to the parking
]


def paths():
    for pts, w in PATHS:
        path(pts, w)
    octagon(180, 180, 21, 0.035, 0.045, "path", solid=False)
    # A low hedge ring round the Hub, open where the paths come in.
    ins = [22, 90, 158, 209, 270, 331]
    for k in range(16):
        deg = 360.0 * (k + 0.5) / 16
        if k in (2, 5) or any(abs((deg - d + 180) % 360 - 180) < 16 for d in ins):
            continue
        a = math.radians(deg)
        pu, pv = 180 + 18.5 * math.cos(a), 180 + 18.5 * math.sin(a)
        obox(pu, 0.225, pv, 4.6, 0.45, 1.6, -90 - deg, "concrete")
        obox(pu, 0.8, pv, 4.2, 0.7, 1.2, -90 - deg, "bush", solid=False)
    label("THE HUB", 180, 158, 1)


def hub():
    """The Hub: the carousel in the middle, the food courts south of it, the staff tunnel's stairs."""
    octagon(180, 180, 7.0, 0, 0.35, "wood")
    box(178.6, 0.35, 178.6, 181.4, 4.6, 181.4, "purple")
    octagon(180, 180, 7.4, 4.6, 5.0, "red")
    box(179.4, 5.0, 179.4, 180.6, 6.6, 180.6, "yellow")
    for k in range(12):
        a = 2 * math.pi * k / 12
        pu, pv = 180 + 6.6 * math.cos(a), 180 + 6.6 * math.sin(a)
        box(pu - 0.12, 0.35, pv - 0.12, pu + 0.12, 4.6, pv + 0.12, "yellow")
        if k % 2:
            hu, hv = 180 + 4.6 * math.cos(a), 180 + 4.6 * math.sin(a)
            obox(hu, 1.25, hv, 0.5, 1.0, 1.6, -math.degrees(a), "wall")     # horses
    label("CAROUSEL", 180, 190)
    for u0 in (156, 188):
        room(u0, u0 + 16, 196, 206, 0, 3.6, "wall",
             n=[window(u0 + 4, 3.0, 1.0, 2.2), window(u0 + 12, 3.0, 1.0, 2.2)],
             s=[door(u0 + 8)], w=[door(201)] if u0 == 156 else [], e=[door(201)] if u0 == 188 else [])
        box(u0 + 1, 0, 197, u0 + 15, 1.0, 198, "metal")
        add_loot("Diner", "crate", u0 + 3, 0, 203)
        add_loot("Diner", "crate", u0 + 13, 0, 203)
        footprint(u0, 196, u0 + 16, 206)
    label("FOOD COURT", 180, 210)
    for u, v in ((168, 165), (192, 165), (165, 187), (195, 187)):
        box(u - 0.9, 0, v - 0.4, u + 0.9, 0.5, v + 0.4, "wood")        # benches
    holes.append((160.0, 146.0, 168.0, 160.0))
    stairwell(160.0, 146.0, [0.0, TUNNEL_Y], {0: "W", 1: "W"}, colour="purple")
    label("STAFF TUNNEL", 164, 142)


def staff_tunnel():
    """The staff tunnel under the park: from the Hub's stair hut north to an exit under the highway
    (an extract; it gets a key door in a later step)."""
    y0, h = TUNNEL_Y, 3.0
    legs = [((146.0, 156.5), (160.0, 160.5)), ((146.0, 28.0), (150.0, 160.5)), ((126.0, 28.0), (150.0, 32.0))]
    for (u0, v0), (u1, v1) in legs:
        box(u0, y0 - SLAB_T, v0, u1, y0, v1, "concrete")
        box(u0, y0 + h, v0, u1, y0 + h + SLAB_T, v1, "concrete")
    wall("u", 156.5, 150.0, 160.0, y0, h, "concrete")
    wall("u", 160.5, 146.0, 160.0, y0, h, "concrete")
    wall("v", 146.0, 32.0, 160.5, y0, h, "concrete")
    wall("v", 150.0, 28.0, 156.5, y0, h, "concrete")
    wall("u", 28.0, 126.0, 150.0, y0, h, "concrete")
    wall("u", 32.0, 126.0, 146.0, y0, h, "concrete")
    wall("v", 126.0, 28.0, 32.0, y0, h, "concrete")
    for v in (60, 100, 140):
        box(146.15, y0, v, 147.3, y0 + 1.2, v + 1.2, "metal")         # cable drums against the wall
    add_loot("Tunnel", "crate", 128, y0, 30, 90)
    add_loot("Tunnel", "locker", 149.5, y0, 90, -90)
    x, z = G(130, 30)
    extracts.append(("StaffTunnel", "STAFF TUNNEL", x, y0, z))


# ---------------------------------------------------------------- Frontier Street (south-west)

def frontier():
    """Frontier Street's buildings: saloon, sheriff, arcade, photo studio, candy shop."""
    room(134, 152, 252, 266, 0, 4.5, "wood", w=[door(259, 3.0)], n=[door(143, 3.0)], e=[window(256), window(262)],
         s=[door(146)])
    wall("v", 133.5, 251.5, 266.5, 0, 7.0, "wood", openings=[door(259, 3.0)])     # the false front, on the street
    box(137, 0, 256, 146, 1.1, 257, "wood")                                      # the bar
    add_loot("Diner", "crate", 149, 0, 263)
    add_loot("Saloon", "crate", 136, 0, 254)
    footprint(134, 252, 152, 266)
    label("SALOON", 143, 270)
    room(98, 112, 248, 260, 0, 4.0, "wall", e=[door(254)], n=[window(102), window(110)], s=[door(106)])
    for u in (99, 103):
        wall("v", u + 3.5, 249, 254, 0, 4.0, "metal", t=0.15)                  # cells
    add_loot("Police", "locker", 111, 0, 249.2)
    add_loot("Police", "crate", 100, 0, 258)
    footprint(98, 248, 112, 260)
    label("SHERIFF", 105, 264)
    room(82, 96, 238, 248, 0, 4.0, "wall", n=[door(89, 3.0)], s=[window(89, 3.0)])
    for v in (240, 243, 246):
        box(83, 0, v - 0.6, 84.2, 1.8, v + 0.6, "purple")                      # arcade cabinets
    add_loot("Arcade", "crate", 93, 0, 246)
    footprint(82, 238, 96, 248)
    label("ARCADE", 89, 252)
    room(140, 158, 218, 230, 0, 4.0, "wall", s=[door(149)], w=[window(224, 2.4)], e=[door(224)])
    add_loot("BigHouse1", "safe", 142, 0, 219.5, 0)
    add_loot("BigHouse1", "crate", 155, 0, 220)
    footprint(140, 218, 158, 230)
    label("PHOTO STUDIO", 149, 214)
    room(151, 165, 240, 250, 0, 3.6, "wall", w=[door(245)], s=[window(158, 3.0)], n=[door(158)])
    add_loot("Grocery", "crate", 162, 0, 242)
    footprint(151, 240, 165, 250)
    label("CANDY", 158, 254)
    for u, v in ((136, 288), (118, 245), (124, 222), (150, 268)):
        box(u - 1.4, 0, v - 0.8, u + 1.4, 1.3, v + 0.8, "wood")               # wagons
    label("FRONTIER STREET", 128, 296, 1)


def theater():
    """The theater by the Hub: backstage rooms, the hall with its stage and seats, the lobby."""
    rows = [
        "bbbbbbbbbbbbbb",
        "bbbbbbbbbbbbbb",
        "bbaaaaaaaaaabb",
        "bbaaaaaaaaaabb",
        "bbaaaaaaaaaabb",
        "bbaaaaaaaaaabb",
        "bbaaaaaaaaaabb",
        "bbaaaaaaaaaabb",
        "llllllllllllll",
        "llllllllllllll",
        "llllllllllllll",
    ]
    doors = [(5, 10, "S"), (8, 10, "S"), (3, 8, "N"), (10, 8, "N"), (1, 6, "E"), (12, 6, "W"), (7, 0, "N"),
             (0, 9, "W"), (3, 1, "S"), (10, 1, "S")]
    grid_building(166, 226, 2.0, rows, 0, 7.0, "wall", doors, win_every=0)
    box(172, 0, 230.5, 188, 1.2, 234, "wood")                                    # the stage
    ramp((174, 0, 236.5), (174, 1.2, 234), 2.0, "wood")
    for k, v in enumerate((237.5, 239.5, 241.3)):
        box(176, 0, v, 186, 0.5 + 0.3 * k, v + 0.7, "red")                    # seats
    box(184, 0, 244, 190, 1.1, 245, "wood")
    add_loot("Theater", "locker", 167.5, 0, 227.5, 90)
    add_loot("Theater", "crate", 192, 0, 230)
    add_loot("Theater", "crate", 168, 0, 246)
    footprint(166, 226, 194, 248)
    label("THEATER", 180, 252)


# ---------------------------------------------------------------- the Midway (south-east) and small things

def midway():
    """The Midway's game booths, the prize shop, the bumper cars and the swings."""
    for u0, v0, u1, v1, face, col in ((196, 271, 208, 277, "S", "red"), (212, 257, 224, 263, "S", "yellow"),
                                      (228, 246, 238, 252, "S", "teal"), (238, 228, 244, 239, "E", "purple"),
                                      (222, 288, 232, 293, "N", "yellow"), (248, 266, 255, 274, "W", "red"),
                                      (256, 244, 261, 252, "W", "teal"), (206, 292, 214, 297, "N", "purple")):
        booth(u0, v0, u1, v1, face, col)
    add_loot("Midway", "crate", 202, 0, 272.5)
    add_loot("Midway", "crate", 230, 0, 247.5)
    add_loot("Midway", "crate", 251, 0, 270)
    label("THE MIDWAY", 236, 282, 1)
    room(256, 274, 194, 205, 0, 4.0, "wall", s=[door(265)], w=[door(199.5)], n=[window(265, 3.0)])
    add_loot("Bank", "safe", 272.5, 0, 195.5, -90)
    add_loot("PrizeShop", "crate", 258, 0, 203)
    box(258, 0, 197, 270, 1.2, 198, "wood")
    footprint(256, 194, 274, 205)
    label("PRIZE SHOP", 265, 190)
    # Bumper cars: a raised floor under a roof on posts, a low rail round it.
    box(206, 0, 212, 232, 0.25, 228, "metal")
    for u in (206.3, 231.7):
        for v in (212.3, 220, 227.7):
            box(u - 0.25, 0.25, v - 0.25, u + 0.25, 5.0, v + 0.25, "yellow")
    box(205.5, 5.0, 211.5, 232.5, 5.4, 228.5, "red")
    wall("u", 212.3, 206.3, 231.7, 0.25, 0.6, "yellow", openings=[(219, 3.0, 0, 1)])
    wall("u", 227.7, 206.3, 231.7, 0.25, 0.6, "yellow")
    wall("v", 206.3, 212.3, 227.7, 0.25, 0.6, "yellow", openings=[(220, 3.0, 0, 1)])
    wall("v", 231.7, 212.3, 227.7, 0.25, 0.6, "yellow")
    for k, (u, v) in enumerate(((210, 216), (216, 223), (222, 215), (227, 221), (213, 225))):
        box(u - 1.0, 0.25, v - 0.7, u + 1.0, 1.0, v + 0.7, "car_a" if k % 2 else "car_b")
    footprint(206, 212, 232, 228)
    label("BUMPER CARS", 219, 232)
    # The swings: a mast with a hat and seats on chains.
    box(213.5, 0, 149.5, 214.5, 9.0, 150.5, "steel")
    octagon(214, 150, 4.0, 8.0, 8.6, "yellow")
    octagon(214, 150, 3.0, 0, 0.3, "concrete")
    for k in range(10):
        a = 2 * math.pi * k / 10
        pu, pv = 214 + 6.0 * math.cos(a), 150 + 6.0 * math.sin(a)
        box(pu - 0.05, 2.2, pv - 0.05, pu + 0.05, 8.2, pv + 0.05, "metal", solid=False)
        box(pu - 0.35, 1.6, pv - 0.35, pu + 0.35, 2.2, pv + 0.35, "red")
    label("SWINGS", 214, 140)


def stalls():
    """Snack stalls, food carts and planters along the paths."""
    for u, v, face, place in ((132, 110, "S", "Snacks"), (216, 180, "W", "Snacks"), (104, 192, "E", None),
                              (126, 316, "N", None), (220, 318, "N", None)):
        stall(u, v, u + 8, v + 6, face, place=place)
    for u, v in ((158, 274), (204, 268), (122, 248), (243, 246), (110, 214), (250, 222), (170, 135), (195, 132),
                 (102, 238), (300, 200), (316, 160), (46, 170), (62, 126), (230, 160), (140, 145), (100, 100),
                 (210, 46), (150, 46), (88, 76), (306, 126)):
        box(u - 1.2, 0, v - 0.7, u + 1.2, 1.2, v + 0.7, "teal")                    # food carts
        box(u - 1.3, 1.9, v - 0.8, u + 1.3, 2.1, v + 0.8, "red", solid=False)
    for u0, v0, u1, v1 in ((168, 282, 174, 284), (186, 282, 192, 284), (100, 270, 102, 278), (258, 290, 260, 298),
                           (84, 226, 86, 232), (264, 212, 270, 214), (172, 112, 176, 114), (186, 112, 190, 114),
                           (40, 182, 42, 190), (36, 100, 38, 108), (290, 150, 296, 152), (124, 186, 128, 188),
                           (232, 186, 236, 188)):
        planter(u0, v0, u1, v1)


def shelter(u0, v0, u1, v1, tables=2):
    """A picnic shelter: four posts, a roof, tables."""
    for u in (u0 + 0.2, u1 - 0.2):
        for v in (v0 + 0.2, v1 - 0.2):
            box(u - 0.15, 0, v - 0.15, u + 0.15, 3.2, v + 0.15, "wood")
    box(u0 - 0.4, 3.2, v0 - 0.4, u1 + 0.4, 3.5, v1 + 0.4, "red")
    for k in range(tables):
        tv = v0 + (v1 - v0) * (k + 0.5) / tables
        box((u0 + u1) / 2 - 1.5, 0, tv - 0.5, (u0 + u1) / 2 + 1.5, 0.8, tv + 0.5, "wood")


def fillers():
    """Shelters, the paratrooper ride, the shooting gallery, kiosks, maintenance carts."""
    shelter(124, 76, 136, 86)
    shelter(84, 88, 92, 98, 1)
    shelter(300, 160, 310, 170, 2)
    octagon(140, 104, 3.0, 0, 0.3, "concrete")
    box(139.5, 0.3, 103.5, 140.5, 7.0, 104.5, "steel")
    for k in range(8):
        a = 2 * math.pi * k / 8
        pu, pv = 140 + 6.0 * math.cos(a), 104 + 6.0 * math.sin(a)
        tilt = 1.5 * math.cos(a)
        beam((140, 7.0, 104), (pu, 6.4 + tilt, pv), 0.3, 0.3)
        box(pu - 0.6, 3.6 + tilt, pv - 0.6, pu + 0.6, 4.6 + tilt, pv + 0.6, "purple" if k % 2 else "yellow")
    label("PARATROOPER", 140, 114)
    room(296, 314, 132, 146, 0, 3.6, "wall", w=[door(139, 3.0)], n=[window(305, 4.0, 1.1, 2.4)])
    box(297, 0, 141, 313, 1.1, 142, "wood")
    add_loot("Gallery", "crate", 312, 0, 134)
    footprint(296, 132, 314, 146)
    label("SHOOTING GALLERY", 305, 150)
    stall(31, 140, 39, 146, "E", place="Snacks")
    stall(31, 250, 39, 256, "E")
    for u, v in ((96, 30), (168, 34), (214, 28)):
        box(u - 1.5, 0, v - 0.9, u + 1.5, 1.5, v + 0.9, "yellow")                # maintenance carts


# ---------------------------------------------------------------- the west: Haunted House, go-karts, kiddie land

def haunted_house():
    """The Haunted House: a maze of dark rooms (spooky-fun, nothing gory), a tower on its facade, the pirate ship."""
    rows = [
        "ccccddee",
        "ccccddee",
        "ccccddff",
        "ccccggff",
        "hhiiggaa",
        "hhbbbbaa",
        "jjkkklaa",
        "jjkkklmm",
    ]
    doors = [(7, 5, "E"), (6, 5, "W"), (6, 4, "N"), (6, 6, "S"), (4, 5, "N"), (2, 5, "N"), (2, 5, "W"), (3, 5, "S"),
             (4, 3, "N"), (4, 3, "W"), (4, 1, "W"), (5, 1, "E"), (6, 2, "N"), (1, 0, "N"), (0, 5, "S"), (1, 7, "E"),
             (4, 7, "E"), (5, 7, "E"), (7, 7, "S"), (0, 4, "W")]
    grid_building(36, 206, 5.0, rows, 0, 5.0, "purple", doors, win_every=0)
    wall("v", 76.3, 220, 238, 0, 9.0, "purple", openings=[door(233.5, 3.0)])     # the facade
    box(68, 5.25, 220, 76, 12.0, 226, "purple")                                    # the tower
    for u, v in ((44, 213), (52, 216), (40, 222)):
        box(u, 0, v, u + 3, 1.0, v + 1.2, "wood")                                 # coffins (props)
    box(68, 0, 217, 75, 0.9, 219, "wood")
    for v in (207, 214):
        box(56.5, 0, v, 59, 2.2, v + 4, "wood")
    for u, v in ((47, 238), (51, 241), (55, 237), (49, 244)):
        box(u, 0, v, u + 0.6, 1.2, v + 1.0, "concrete")                           # gravestones
    add_loot("Bank", "safe", 73, 0, 208, -90)
    add_loot("Bank", "crate", 67, 0, 208)
    add_loot("Haunted", "crate", 38, 0, 208)
    add_loot("Haunted", "locker", 58.5, 0, 211, -90)
    add_loot("Haunted", "crate", 57, 0, 243)
    add_loot("Haunted", "crate", 38, 0, 228)
    footprint(36, 206, 76, 246)
    label("HAUNTED HOUSE", 56, 250)
    ladder(35.55, 0, 232.5, -90, 5.25, "Roof")
    # The pirate ship: an A-frame and the hull.
    for u in (54, 72):
        beam((u, 0, 189), (63, 9, 194.5), 0.5, 0.5)
        beam((u, 0, 200), (63, 9, 194.5), 0.5, 0.5)
    box(56, 2.4, 192.5, 70, 5.0, 196.5, "wood")
    box(62.5, 5.0, 194.2, 63.5, 9.0, 194.8, "metal")
    label("PIRATE SHIP", 63, 186)


def west_rides():
    """Go-karts, kiddie land, the spinner, mini golf."""
    paint(56, 150, 96, 176, "asphalt")
    wall("u", 150.2, 56, 96, 0, 0.8, "car_a", openings=[(76, 4.0, 0, 1)], t=0.4)     # tyre walls
    wall("u", 175.8, 56, 96, 0, 0.8, "car_a", openings=[(62, 4.0, 0, 1)], t=0.4)
    wall("v", 56.2, 150, 176, 0, 0.8, "car_a", t=0.4)
    wall("v", 95.8, 150, 176, 0, 0.8, "car_a", openings=[(163, 4.0, 0, 1)], t=0.4)
    box(66, 0, 158, 86, 0.8, 168, "car_b")
    for k, (u, v) in enumerate(((60, 154), (74, 172), (90, 160), (80, 153), (61, 168))):
        box(u - 0.9, 0, v - 0.6, u + 0.9, 0.7, v + 0.6, "yellow" if k % 2 else "red")
    room(62, 70, 178, 183, 0, 3.0, "wall", s=[door(66)])                                # pit hut
    add_loot("Garage", "crate", 64, 0, 181.5)
    footprint(62, 178, 70, 183)
    label("GO-KARTS", 76, 147)
    # Kiddie land: a low fence, teacups, a little train, a hut.
    wall("u", 150, 122, 156, 0, 1.0, "teal", openings=[(139, 3.0, 0, 1.0)], t=0.15)
    wall("u", 174, 122, 156, 0, 1.0, "teal", openings=[(150, 3.0, 0, 1.0)], t=0.15)
    wall("v", 122, 150, 174, 0, 1.0, "teal", openings=[(162, 3.0, 0, 1.0)], t=0.15)
    wall("v", 156, 150, 174, 0, 1.0, "teal", t=0.15)
    octagon(132, 162, 6.0, 0, 0.3, "wood")
    for k in range(6):
        a = 2 * math.pi * k / 6
        pu, pv = 132 + 3.8 * math.cos(a), 162 + 3.8 * math.sin(a)
        box(pu - 1.1, 0.3, pv - 1.1, pu + 1.1, 1.3, pv + 1.1, "purple" if k % 2 else "yellow")
    for k in range(4):
        box(143 + k * 2.6, 0, 168, 145.2 + k * 2.6, 1.3, 169.6, "red")
    room(146, 154, 152, 158, 0, 3.0, "wall", s=[door(150)])
    add_loot("KiddieLand", "crate", 148, 0, 153.5)
    label("KIDDIE LAND", 139, 146)
    # The spinner.
    octagon(110, 72, 8.0, 0, 0.35, "concrete")
    box(108.8, 0.35, 70.8, 111.2, 4.5, 73.2, "steel")
    for k in range(6):
        a = 2 * math.pi * k / 6
        pu, pv = 110 + 6.5 * math.cos(a), 72 + 6.5 * math.sin(a)
        beam((110, 4.2, 72), (pu, 3.6, pv), 0.4, 0.4)
        box(pu - 1.0, 0.35, pv - 1.0, pu + 1.0, 1.6, pv + 1.0, "yellow")
    label("SPINNER", 110, 84)
    # Mini golf: a low wall round a lawn, borders, a windmill, a castle, the club hut.
    for a, b, along, at in ((36, 82, "u", 262), (36, 82, "u", 292), (262, 292, "v", 36), (262, 292, "v", 82)):
        wall(along, at, a, b, 0, 0.5, "concrete", openings=[((a + b) / 2, 3.0, 0, 1)], t=0.3)
    paint(36, 262, 82, 292, "lawn")
    for u0, v0, u1 in ((40, 268, 56), (60, 266, 78), (42, 278, 60), (64, 276, 78)):
        wall("u", v0, u0, u1, 0, 0.35, "wood", t=0.2)
    box(48, 0, 270, 52, 6.0, 274, "red")
    beam((50, 6.0, 269.5), (50, 9.0, 269.5), 0.3, 6.0, "wood", solid=False)
    box(68, 0, 282, 74, 4.0, 288, "concrete")
    for u in (68, 72.5):
        box(u, 4.0, 282, u + 1.5, 5.0, 288, "concrete")
    room(37, 45, 284, 291, 0, 3.0, "wood", e=[door(287.5)])
    add_loot("MiniGolf", "crate", 39, 0, 286)
    label("MINI GOLF", 59, 296)


# ---------------------------------------------------------------- the north: coaster, Drop Tower

# The coaster's track (u, v, height): from the station west, up the lift hill, then round the Drop Tower.
COASTER = [(122, 130, 4.6), (98, 130, 4.6), (75, 118, 5.2), (52, 92, 7.0), (60, 60, 21.6), (105, 40, 9.0),
           (155, 48, 15.0), (166, 70, 7.0), (160, 95, 11.0), (180, 116, 5.5), (204, 95, 12.0), (197, 68, 6.0),
           (214, 48, 16.0), (232, 60, 10.0), (226, 98, 6.0), (200, 128, 9.0), (150, 131, 5.0), (122, 130, 4.6)]


def coaster():
    """The coaster: track on posts, the station (raised platform, queue, roof), the lift hill (a Volt perch)."""
    for (au, av, ah), (bu, bv, bh) in zip(COASTER, COASTER[1:]):
        length = math.hypot(bu - au, bv - av)
        n = max(1, math.ceil(length / 8.0))
        for k in range(n):
            t0, t1 = k / n, (k + 1) / n
            pa = (au + (bu - au) * t0, ah + (bh - ah) * t0 - 0.3, av + (bv - av) * t0)
            pb = (au + (bu - au) * t1, ah + (bh - ah) * t1 - 0.3, av + (bv - av) * t1)
            beam(pa, pb, 1.6, 0.6, "red")
            in_station = 98 <= pa[0] <= 122 and 126 <= pa[2] <= 134
            if in_station:
                continue
            if pa[1] > 2.0:
                box(pa[0] - 0.3, 0, pa[2] - 0.3, pa[0] + 0.3, pa[1] - 0.3, pa[2] + 0.3, "steel")
    label("COASTER", 108, 100, 1)
    # The station: the track runs through its north half; the platform is up a stair.
    room(98, 122, 127, 143, 0, 3.75, "wall", w=[door(138)], e=[door(138)], s=[door(110)], roof=None)
    box(98, 3.65, 127, 122, 3.9, 133, "concrete")
    box(98, 4.5 - SLAB_T, 133, 122, 4.5, 143, "concrete")
    for v in (135.5, 138, 140.5):
        wall("u", v, 101, 118, 0, 1.0, "metal", openings=[(101.5 if v == 138 else 117.5, 2.4, 0, 1)], t=0.1)
    box(98, 8.5, 126.5, 122, 8.75, 143.5, "roof")
    for u in (98.3, 110, 121.7):
        for v in (126.8, 142.7):
            box(u - 0.2, 4.5 if v > 130 else 4.0, v - 0.2, u + 0.2, 8.5, v + 0.2, "steel")
    wall("u", 142.8, 98, 114, 4.5, 1.1, "metal", t=0.2)
    add_loot("GunStore", "crate", 100, 0, 129)
    add_loot("GunStore", "locker", 120.5, 0, 141.5, -90)
    add_loot("GunStore", "crate", 104, 4.5, 141)
    stairwell(114.0, 143.0, [4.5, 0.0], {0: "N", 1: "S"})
    footprint(98, 127, 122, 143)
    label("COASTER STATION", 110, 122)
    # The lift hill: a service stair up to the crest platform.
    stairwell(48.0, 46.0, [21.0, 17.5, 14.0, 10.5, 7.0, 3.5, 0.0], {0: "E", 6: "W"}, colour="steel")
    box(56, 21.0 - SLAB_T, 44, 64, 21.0, 58, "steel")
    wall("u", 44.2, 56, 64, 21.0, 1.1, "steel", t=0.2)
    wall("v", 63.8, 44, 58, 21.0, 1.1, "steel", t=0.2)
    x, z = G(60, 50)
    perches.append((x, 21.0, z, 1, 1, G(44.0, 47.5)))
    label("LIFT HILL", 52, 40)
    add_loot("LiftHill", "crate", 58, 21.0, 46)


def drop_tower():
    """The Drop Tower (45 m, the tallest point): a stair core to the top deck (a Volt perch), a mid balcony."""
    levels = [42.0 - 3.5 * k for k in range(13)]
    stairwell(176.0, 75.0, levels, {0: "N", 6: "E", 12: "W"}, colour="steel")
    slab(172, 188, 71, 93, 42.0, "steel", [(176, 184, 75, 89)])
    for a, b, along, at in ((172, 188, "u", 71.2), (172, 188, "u", 92.8), (71, 93, "v", 172.2), (71, 93, "v", 187.8)):
        wall(along, at, a, b, 42.0, 1.1, "steel", t=0.2)
    box(172, 46.2, 71, 188, 46.5, 93, "red", solid=False)                     # the hat
    x, z = G(180, 91)
    perches.append((x, 42.0, z, 0, 1, G(180.0, 98.0)))
    # (0.40.18, owner 2026-12-13: Volt stays on the tower and patrols it) his spots up here: lookouts round the deck's
    # edge, one inside the stair core at the top (where he hides for a bit) and the mid balcony.
    for u, v, fu, fv in ((180, 72.4, 0, -1), (180, 91.6, 0, 1), (173.4, 82, -1, 0), (186.6, 82, 1, 0),
                         (173.6, 72.6, -1, -1), (186.4, 72.6, 1, -1), (173.6, 91.4, -1, 1), (186.4, 91.4, 1, 1)):
        volt_spots.append((*G(u, v), 42.0, fu, fv, "look"))
    volt_spots.append((*G(179.0, 77.0), 42.0, 0, 1, "hide"))
    volt_spots.append((*G(188.0, 77.5), 21.0, 1, 0, "low"))
    add_loot("Bunker", "crate", 174, 42.0, 73)
    add_loot("Bunker", "safe", 186, 42.0, 91, 180)
    add_loot("Bunker", "locker", 174, 42.0, 91, 90)
    box(184, 21.0 - SLAB_T, 74, 190, 21.0, 81, "steel")                       # mid balcony
    wall("v", 189.8, 74, 81, 21.0, 1.1, "steel", t=0.2)
    wall("u", 74.2, 184, 190, 21.0, 1.1, "steel", t=0.2)
    wall("u", 80.8, 184, 190, 21.0, 1.1, "steel", t=0.2)
    add_loot("DropTower", "crate", 188, 21.0, 79)
    box(174.8, 29, 73.8, 185.2, 30.2, 75.0, "yellow")                          # the seat ring
    box(174.8, 29, 89.0, 185.2, 30.2, 90.2, "yellow")
    box(174.8, 29, 75.0, 176.0, 30.2, 89.0, "yellow")
    box(184.0, 29, 75.0, 185.2, 30.2, 89.0, "yellow")
    wall("u", 70, 170, 190, 0, 1.0, "red", openings=[(180, 3.0, 0, 1)], t=0.3)   # base wall
    wall("u", 94, 170, 190, 0, 1.0, "red", openings=[(180, 3.0, 0, 1)], t=0.3)
    wall("v", 170, 70, 94, 0, 1.0, "red", t=0.3)
    wall("v", 190, 70, 94, 0, 1.0, "red", openings=[(88, 3.0, 0, 1)], t=0.3)
    add_loot("Bunker", "crate", 172, 0, 72)
    footprint(176, 75, 184, 89)
    label("DROP TOWER", 180, 100, 1)


# ---------------------------------------------------------------- the east: Sky Wheel, stunt arena, Backlot

def sky_wheel():
    """The Sky Wheel (40 m), its loading deck and control hut, the service tower (a Volt perch)."""
    cu, cy, cv, r = 268.0, 20.0, 168.0, 18.0
    for k in range(24):
        a0, a1 = 2 * math.pi * k / 24, 2 * math.pi * (k + 1) / 24
        for dv in (-1.2, 1.2):
            beam((cu + r * math.cos(a0), cy + r * math.sin(a0), cv + dv),
                 (cu + r * math.cos(a1), cy + r * math.sin(a1), cv + dv), 0.4, 0.4)
    for k in range(8):
        a = 2 * math.pi * k / 8
        beam((cu, cy, cv), (cu + r * math.cos(a), cy + r * math.sin(a), cv), 0.3, 0.3, solid=False)
    for k in range(12):
        a = 2 * math.pi * (k + 0.5) / 12
        gu, gy = cu + r * math.cos(a), cy + r * math.sin(a)
        box(gu - 1.1, gy - 2.6, cv - 1.1, gu + 1.1, gy - 0.4, cv + 1.1, "teal" if k % 2 else "yellow")
    box(cu - 1, cy - 1, cv - 3.5, cu + 1, cy + 1, cv + 3.5, "steel")         # axle
    for dv in (-3.2, 3.2):
        beam((cu - 9, 0, cv + dv * 2.2), (cu, cy, cv + dv), 0.7, 0.7)
        beam((cu + 9, 0, cv + dv * 2.2), (cu, cy, cv + dv), 0.7, 0.7)
    box(258, 0, 164, 278, 0.6, 172, "wood")                                   # loading deck
    ramp((262, 0, 175), (262, 0.6, 172), 3.0, "wood")
    room(284, 306, 184, 192, 0, 3.4, "wall", n=[door(290), window(300, 3.0)], w=[door(188)])
    add_loot("Offices", "crate", 304, 0, 190)
    add_loot("SkyWheel", "locker", 285.5, 0, 191.5, 90)
    footprint(284, 184, 306, 192)
    label("SKY WHEEL", 268, 196, 1)
    stairwell(288.0, 161.0, [24.0, 20.0, 16.0, 12.0, 8.0, 4.0, 0.0], {0: "N", 6: "W"}, colour="steel")
    box(286, 24.0 - SLAB_T, 155, 298, 24.0, 161, "steel")
    wall("u", 155.2, 286, 298, 24.0, 1.1, "steel", t=0.2)
    wall("v", 286.2, 155, 161, 24.0, 1.1, "steel", t=0.2)
    wall("v", 297.8, 155, 161, 24.0, 1.1, "steel", t=0.2)
    x, z = G(292, 157)
    perches.append((x, 24.0, z, -1, 0, G(284.0, 162.5)))
    add_loot("SkyWheel", "crate", 296, 24.0, 157)


def stunt_arena():
    """The stunt show arena: stands both sides, gateways at the ends, a jump ramp and wrecked cars."""
    u0, u1, v0, v1 = 222.0, 258.0, 108.5, 132.5
    cv = (v0 + v1) / 2
    for side, sign in ((v0, 1), (v1, -1)):
        for k in range(3):
            a, b = side + sign * (6 - 2 * k), side + sign * (6 - 2 * (k + 1))
            box(u0 + 2, 0, a, u1 - 2, 1.0 * (k + 1), b, "concrete")
        wall("u", side, u0, u1, 0, 4.5, "wall")
    wall("v", u0, v0, v1, 0, 4.5, "wall", openings=[gateway(cv, 5.0)])
    wall("v", u1, v0, v1, 0, 4.5, "wall", openings=[gateway(cv, 5.0)])
    ramp((u0 + 10, 0, cv), (u0 + 14, 1.4, cv), 4.0, "wood")
    box(u0 + 14, 0, cv - 2, u0 + 15, 1.4, cv + 2, "wood")
    for u, v in ((u0 + 22, cv - 4), (u0 + 28, cv + 4), (u0 + 32, cv - 5)):
        box(u - 1.2, 0, v - 0.8, u + 1.2, 1.2, v + 0.8, "car_a")
    add_loot("Arena", "crate", u0 + 4, 0, cv - 4)
    add_loot("Arena", "crate", u1 - 4, 0, cv + 4)
    footprint(u0, v0, u1, v1)
    label("STUNT ARENA", 240, 104)


def backlot():
    """The Backlot (staff yard): fence and gates, the control room with the monorail's power switch (the Raiders'
    base), the float warehouse, the workshop, the staff offices, yard trucks."""
    wall("u", 28, 244, 328, 0, 2.4, "fence", openings=[gateway(318, 6.0, 2.4)], t=0.2)
    wall("u", 108, 244, 328, 0, 2.4, "fence", openings=[gateway(282, 5.0, 2.4)], t=0.2)
    wall("v", 244, 28, 108, 0, 2.4, "fence", openings=[gateway(67, 6.0, 2.4)], t=0.2)
    wall("v", 328, 28, 108, 0, 2.4, "fence", openings=[gateway(67, 6.0, 2.4)], t=0.2)
    label("BACKLOT", 286, 34, 1)
    x, z = G(318, 24)
    extracts.append(("ServiceGate", "SERVICE GATE", x, 0.0, z))
    # The control room: the ride-control desk (a), the security office (b), the corridor (c), offices (d-g).
    rows = [
        "aaaaaabbbbbbbbbb",
        "aaaaaabbbbbbbbbb",
        "aaaaaabbbbbbbbbb",
        "aaaaaabbbbbbbbbb",
        "cccccccccccccccc",
        "cccccccccccccccc",
        "ddddeeeeffffgggg",
        "ddddeeeeffffgggg",
        "ddddeeeeffffgggg",
        "ddddeeeeffffgggg",
        "ddddeeeeffffgggg",
        "ddddeeeeffffgggg",
    ]
    doors = [(3, 4, "N"), (10, 4, "N"), (2, 5, "S"), (6, 5, "S"), (10, 5, "S"), (14, 5, "S"), (0, 4, "W"),
             (15, 5, "E"), (8, 11, "S")]
    grid_building(252, 38, 2.0, rows, 0, 4.0, "wall", doors, win_every=2, win_phase=1, windows_on=("S", "W", "E"))
    for u in range(268, 284, 3):
        box(u, 0, 38.6, u + 2, 1.1, 39.6, "metal")                     # control desks
    box(256, 0, 38.6, 262, 2.0, 39.4, "metal")                           # the power panel
    x, z = G(259, 40.2)
    switches.append(("MonorailPower", "monorail", "Turn on the monorail's power", x, 1.1, z, 20.0))
    label("CONTROL ROOM", 268, 36)
    add_loot("Checkpoint", "safe", 282.5, 0, 39.5, 180)
    add_loot("Checkpoint", "locker", 253, 0, 54, 90)
    add_loot("Offices", "crate", 262, 0, 60)
    add_loot("Raiders", "crate", 270, 0, 60, table="raider")
    add_loot("Raiders", "locker", 283, 0, 54, -90)
    footprint(252, 38, 284, 62)
    # The float warehouse: parade floats inside, a roof ladder.
    room(290, 324, 36, 62, 0, 9.0, "wall", s=[gateway(300, 6.0, 5.0), door(318)], w=[door(48)],
         n=[window(298, 3.0, 4.0, 6.0), window(316, 3.0, 4.0, 6.0)])
    for u, v, col in ((294, 40, "yellow"), (306, 42, "purple"), (296, 52, "teal"), (312, 52, "red")):
        box(u, 0, v, u + 8, 4.0, v + 5, col)
        box(u + 2, 4.0, v + 1, u + 6, 6.5, v + 4, col)
    for a, b, along, at, gap in ((290, 324, "u", 36.15, ()), (290, 324, "u", 61.85, ()), (36, 62, "v", 290.15, ()),
                                 (36, 62, "v", 323.85, [(48, 3.0, 0, 2)])):
        wall(along, at, a, b, 9.25, 1.8, "wall", openings=gap, t=0.3)     # roof parapet, open at the ladder
    add_loot("Warehouse", "crate", 322, 0, 38)
    add_loot("Warehouse", "crate", 292, 0, 60)
    ladder(324.45, 0, 48, 90, 9.25, "Roof")
    footprint(290, 36, 324, 62)
    label("FLOAT WAREHOUSE", 307, 30)
    # The workshop.
    room(250, 278, 72, 104, 0, 7.0, "wall", n=[gateway(264, 6.0, 5.0)], e=[door(96)], s=[door(256)],
         w=[window(80, 2.0, 1.5, 3.0), window(92, 2.0, 1.5, 3.0)])
    for u, v in ((254, 76), (254, 86), (254, 96)):
        box(u, 0, v, u + 6, 1.0, v + 2, "metal")
    box(266, 0, 88, 274, 3.0, 98, "yellow")
    add_loot("Workshop", "crate", 276, 0, 74)
    add_loot("Workshop", "locker", 251, 0, 102, 90)
    add_loot("Raiders", "crate", 270, 0, 102, table="raider")
    footprint(250, 72, 278, 104)
    label("WORKSHOP", 264, 110)
    # The staff offices: two storeys round a stairwell, a corridor (h) between the rooms.
    stairwell(286.0, 74.0, [8.0, 4.0, 0.0], {0: "E", 1: "E", 2: "E"})
    rows = [
        "####bbbbbcccccddddd",
        "####bbbbbcccccddddd",
        "####bbbbbcccccddddd",
        "####bbbbbcccccddddd",
        "####bbbbbcccccddddd",
        "####hhhhhhhhhhhhhhh",
        "####hhhhhhhhhhhhhhh",
        "aaaahheeefffffggggg",
        "aaaahheeefffffggggg",
        "aaaahheeefffffggggg",
        "aaaahheeefffffggggg",
        "aaaahheeefffffggggg",
        "aaaahheeefffffggggg",
    ]
    doors = [(6, 4, "S"), (11, 4, "S"), (16, 4, "S"), (7, 7, "N"), (11, 7, "N"), (16, 7, "N"), (4, 12, "S"),
             (3, 9, "E"), (1, 12, "S")]
    for y, h in ((0.0, 4.0 - SLAB_T), (4.0, 4.0 - SLAB_T)):
        grid_building(286, 74, 2.0, rows, y, h, "wall", doors if y == 0 else doors[:6] + [(3, 9, "E")],
                      win_every=2, win_phase=1, roof=None)
    slab(286, 324, 74, 100, 4.0, "concrete", [(286, 294, 74, 88)])
    slab(286, 324, 74, 100, 8.0, "roof", [(286, 294, 74, 88)])
    wall("u", 100, 286, 324, 8.0, 1.8, "wall")         # roof parapet (high: the roof sees over the fence)
    wall("v", 324, 74, 100, 8.0, 1.8, "wall")
    wall("u", 74, 294, 324, 8.0, 1.8, "wall")
    wall("v", 286, 88, 100, 8.0, 1.8, "wall")
    add_loot("Offices", "crate", 302, 0, 82)
    add_loot("Offices", "locker", 322.5, 0, 98, -90)
    add_loot("Offices", "crate", 306, 4.0, 98)
    add_loot("Offices", "safe", 322.5, 4.0, 76, -90)
    add_loot("Raiders", "crate", 316, 4.0, 82, table="raider")
    footprint(286, 74, 324, 100)
    label("STAFF OFFICES", 305, 104)
    # Yard trucks, crates, the staff car park east of the fence.
    for u, v in ((300, 66), (316, 70)):
        box(u - 4, 0, v - 1.3, u + 4, 3.2, v + 1.3, "car_b")
    for u, v in ((286, 66), (248, 40), (248, 100), (326, 44)):
        crate_stack(u, v, 2)
    for u, v in ((338, 40), (346, 40), (338, 60), (346, 60), (354, 80)):
        car(u, v, "v", "car_a")
    for v in (92, 102):
        box(334, 0, v, 344, 2.0, v + 3.0, "wood")
    spawn(230, 26)
    spawn(80, 26)


# ---------------------------------------------------------------- the Splash Zone (by the lake)

def splash_zone():
    """The Splash Zone: the slide tower, the wave pool, the flume out to the lake, first aid, changing rooms."""
    paint(262, 232, 324, 302, "path", 0.025)
    stairwell(304.0, 248.0, [12.0, 8.0, 4.0, 0.0], {0: "N", 3: "S"}, colour="teal")
    box(300, 12.0 - SLAB_T, 242, 316, 12.0, 248, "teal")
    wall("u", 242.2, 300, 316, 12.0, 1.1, "teal", t=0.2)
    wall("v", 315.8, 242, 248, 12.0, 1.1, "teal", t=0.2)
    for k, (eu, ev) in enumerate(((284, 268), (290, 280))):
        beam((301 - k * 0.1, 11.3, 244 + k * 3), (eu, 0.8, ev), 1.4, 1.2, "yellow" if k else "red")   # slides
    label("SLIDE TOWER", 308, 240)
    add_loot("SlideTower", "crate", 314, 12.0, 244)
    ring_wall(278, 282, 9.0, 0, 0.6, "concrete", gaps=(4,), segs=16)                               # wave pool
    octagon(278, 282, 8.6, 0.04, 0.06, "water", solid=False)
    pts = [(268, 256), (292, 262), (300, 270), (320, 288), (328.8, 292)]                           # the flume
    for (au, av), (bu, bv) in zip(pts, pts[1:]):
        dx, dy = bu - au, bv - av
        length = math.hypot(dx, dy)
        nu, nv = -dy / length * 1.8, dx / length * 1.8
        for s in (-1, 1):
            beam((au + s * nu, 0.4, av + s * nv), (bu + s * nu, 0.4, bv + s * nv), 0.3, 0.8, "concrete")
        beam((au, 0.15, av), (bu, 0.15, bv), 3.3, 0.02, "water", solid=False)
    label("SPLASH ZONE", 293, 228, 1)
    room(266, 288, 292, 301, 0, 3.5, "wall", n=[door(272), window(282, 3.0)], w=[door(296.5)])
    add_loot("Pharmacy", "crate", 286, 0, 294)
    add_loot("Pharmacy", "locker", 286.5, 0, 299.5, -90)
    footprint(266, 292, 288, 301)
    label("FIRST AID", 277, 305)
    room(296, 312, 286, 300, 0, 3.5, "wall", n=[door(300)], w=[door(296)], e=[window(293, 2.0)])
    wall("v", 304, 286, 296, 0, 3.49, "wall", t=0.15)
    add_loot("Changing", "locker", 297, 0, 298.5, 90)
    add_loot("Changing", "locker", 310.5, 0, 288, -90)
    footprint(296, 286, 312, 300)
    spawn(345, 170, KERB)
    spawn(353, 318)


# ---------------------------------------------------------------- dressing: shop rows and rockwork (sightlines)

def _solid_obstacles():
    """Solid boxes as (u0, v0, u1, v1, bottom, top) in layout metres (turned boxes by their bounding circle)."""
    out = []
    for cx, cy, cz, sx, sy, sz, yaw, pitch, colour, flag in boxes:
        if flag == 0:
            continue
        u, v = cx + HALF, cz + HALF
        if yaw or pitch:
            a, q = math.radians(yaw), math.radians(-pitch)
            ax = (math.cos(a), 0.0, -math.sin(a))
            ay = (-math.sin(a) * math.sin(q), math.cos(q), -math.cos(a) * math.sin(q))
            az = (math.sin(a) * math.cos(q), math.sin(q), math.cos(a) * math.cos(q))
            ext = [abs(ax[i]) * sx / 2 + abs(ay[i]) * sy / 2 + abs(az[i]) * sz / 2 for i in range(3)]
            hu, hv = ext[0], ext[2]
            lo, hi = cy - ext[1], cy + ext[1]
        else:
            hu, hv = sx / 2, sz / 2
            lo, hi = cy - sy / 2, cy + sy / 2
        if hi < 0.3:            # floors and kerbs on the ground: building on them is fine
            continue
        out.append((u - hu, v - hv, u + hu, v + hv, lo, hi))
    return out


def _keep_clear_points():
    pts = []
    for item in loot:
        pts.append((item[2] + HALF, item[4] + HALF, 3.5))
    for x, y, z, *_ in ladders:
        pts.append((x + HALF, z + HALF, 3.5))
    for e in extracts:
        pts.append((e[2] + HALF, e[4] + HALF, 10.0))
    for x, y, z in player_spawns:
        pts.append((x + HALF, z + HALF, 5.0))
    for s in switches:
        pts.append((s[3] + HALF, s[5] + HALF, 3.5))
    for spots in list(ZONE_SPOTS.values()) + [ROAMER_SPOTS]:
        for u, v in spots:
            pts.append((u, v, 4.0))
    return pts


def _seg_dist(pu, pv, a, b):
    au, av = a
    bu, bv = b
    du, dv = bu - au, bv - av
    L2 = du * du + dv * dv
    t = 0.0 if L2 == 0 else max(0.0, min(1.0, ((pu - au) * du + (pv - av) * dv) / L2))
    return math.hypot(pu - (au + du * t), pv - (av + dv * t))


class _Free:
    """Answers "is this turned rectangle clear of paths, buildings, solid things and important spots?"."""

    def __init__(self):
        self.solids = _solid_obstacles()
        self.rects = list(footprints)
        self.points = _keep_clear_points()
        self.segs = [(a, b, w) for pts, w in PATHS for a, b in zip(pts, pts[1:])]

    def ok(self, cu, cv, lu, lv, yaw, height, margin, path_margin, bounds=(4.0, 24.0, 326.0, 326.0)):
        c, s = math.cos(math.radians(yaw)), math.sin(math.radians(yaw))
        # sample the rectangle (local x across, local z along (sin yaw, cos yaw))
        samples = []
        nx, nz = max(2, int(lu / 1.5) + 1), max(2, int(lv / 1.5) + 1)
        for i in range(nx):
            for j in range(nz):
                x = -lu / 2 + lu * i / (nx - 1)
                z = -lv / 2 + lv * j / (nz - 1)
                samples.append((cu + x * c + z * s, cv - x * s + z * c))
        for pu, pv in samples:
            if not (bounds[0] < pu < bounds[2] and bounds[1] < pv < bounds[3]):
                return False
            for u0, v0, u1, v1 in self.rects:
                if u0 - margin < pu < u1 + margin and v0 - margin < pv < v1 + margin:
                    return False
            for u0, v0, u1, v1, lo, hi in self.solids:
                if lo > height + 0.5:
                    continue
                if u0 - margin < pu < u1 + margin and v0 - margin < pv < v1 + margin:
                    return False
            for a, b, w in self.segs:
                if _seg_dist(pu, pv, a, b) < w / 2 + path_margin:
                    return False
            for qu, qv, r in self.points:
                if math.hypot(pu - qu, pv - qv) < r:
                    return False
        return True

    def take(self, cu, cv, lu, lv, yaw):
        r = 0.5 * math.hypot(lu, lv)
        self.rects.append((cu - r * 0.75, cv - r * 0.75, cu + r * 0.75, cv + r * 0.75))


SHOP_COLOURS = {"frontier": ("wood", "red", "yellow"), "midway": ("red", "yellow", "teal", "purple"),
                "north": ("steel", "concrete", "teal"), "west": ("purple", "wall", "teal"),
                "east": ("teal", "wall", "yellow"), "hub": ("wall", "red", "yellow")}


def _zone(u, v):
    if v > 200 and u < 175:
        return "frontier"
    if v > 200:
        return "midway"
    if v < 120:
        return "north"
    if u < 120:
        return "west"
    if u > 240:
        return "east"
    return "hub"


def shop(cu, cv, length, depth, height, yaw, colour, solid_roof=True):
    """A closed little shop or storage building (a turned box) with a roof cap and a sign over the front."""
    obox(cu, height / 2, cv, length, height, depth, yaw, colour)
    obox(cu, height + 0.15, cv, length + 0.4, 0.3, depth + 0.4, yaw, "roof", solid=False)


def rocks(cu, cv, size, height, rng):
    """Themed rockwork: a few overlapping turned boxes."""
    for k in range(3):
        du, dv = rng.uniform(-size * 0.25, size * 0.25), rng.uniform(-size * 0.25, size * 0.25)
        h = height * (1.0 - 0.25 * k)
        s = size * (0.9 - 0.15 * k)
        obox(cu + du, h / 2, cv + dv, s, h, s * rng.uniform(0.6, 0.9), rng.uniform(0, 90), "rock")


def dress():
    """Line the paths with small shops (a real park's streets are built up both sides), fill the edges (parking,
    the staff yard, the hotel garden, the lake walk) with vehicles, containers and garden walls, and put themed
    rockwork in the open lawns, so no long views cross the park (the Riptide rule: long sightlines under 15%)."""
    import random
    rng = random.Random(3)
    free = _Free()
    EDGE = (1.0, 15.0, 330.0, 359.0)

    def place(cu, cv, lu, lv, yaw, height, margin, path_margin, draw, bounds=(4.0, 24.0, 326.0, 326.0)):
        if free.ok(cu, cv, lu, lv, yaw, height, margin, path_margin, bounds):
            draw()
            free.take(cu, cv, lu, lv, yaw)
            return True
        return False

    # The hotel garden between the hotel and the west loop: garden walls across it, gaps at alternate ends.
    for k, v in enumerate((113, 132, 160, 186, 212, 236, 276, 296, 316)):
        u0, u1 = (26.4, 38.0) if k % 2 == 0 else (32.0, 42.3)
        box(u0, 0, v - 0.3, u1, 3.0, v + 0.3, "wall")
        free.take((u0 + u1) / 2, v, u1 - u0, 0.6, 0.0)
    # Shop rows along the paths.
    for pts, w in PATHS:
        for a, b in zip(pts, pts[1:]):
            du, dv = b[0] - a[0], b[1] - a[1]
            L = math.hypot(du, dv)
            if L < 10:
                continue
            ux, uz = du / L, dv / L
            yaw = math.degrees(math.atan2(du, dv))
            for side in (-1, 1):
                nu, nv = -uz * side, ux * side
                t = 4.0
                while t < L - 4.0:
                    length = rng.choice((7.0, 8.0, 9.0, 10.0))
                    depth = rng.choice((5.0, 6.0))
                    height = rng.choice((4.0, 4.5, 5.0))
                    if t + length > L - 2.0:
                        break
                    off = w / 2 + 2.0 + depth / 2
                    cu = a[0] + ux * (t + length / 2) + nu * off
                    cv = a[1] + uz * (t + length / 2) + nv * off
                    col = rng.choice(SHOP_COLOURS[_zone(cu, cv)])
                    if place(cu, cv, depth, length, yaw, height, 1.5, 1.9,
                             lambda: shop(cu, cv, depth, length, height, yaw, col)):
                        t += length + rng.choice((3.5, 4.0, 5.0))
                    else:
                        t += 1.5
    # The parking lots: buses parked across the bays every 15 m, staggered.
    for k, u in enumerate(range(12, 330, 15)):
        v0 = 334.0 if k % 2 else 344.5
        place(u, v0 + 6.0, 2.6, 12.0, 0.0, 3.2, 1.0, 0.5,
              lambda: box(u - 1.3, 0, v0, u + 1.3, 3.2, v0 + 12.0, rng.choice(("yellow", "teal", "wall"))), EDGE)
    # Vans and pickups fill most bays (taller than cars, so they hide you); pay stations along the front.
    for u in range(6, 330, 6):
        for v in (337.5, 352.5):
            if rng.random() < 0.55:
                h = rng.choice((1.9, 2.2, 2.4))
                col = rng.choice(("car_a", "car_b", "wall", "metal"))
                place(u + 3, v, 2.0, 4.6, 0.0, h, 0.6, 0.6,
                      lambda: (box(u + 2, 0, v - 2.3, u + 4, h, v + 2.3, col)), EDGE)
    for u in list(range(20, 170, 24)) + list(range(196, 330, 24)):
        place(u, 358.0, 3.0, 2.0, 0.0, 1.9, 0.6, 0.5, lambda: box(u - 1.5, 0, 357.0, u + 1.5, 1.9, 359.0, "teal"), EDGE)
    for u in (30, 52, 75, 98, 120, 140, 160, 205, 228, 250, 272, 292, 315):
        place(u, 330.8, 3.0, 2.4, 0.0, 2.6, 0.3, 0.5,
              lambda: (box(u - 1.5, 0, 329.6, u + 1.5, 2.6, 332.0, "metal"),
                       box(u - 1.8, 2.6, 329.3, u + 1.8, 2.8, 332.3, "roof", solid=False)), EDGE)
    for k, v in enumerate((50.0, 74.0, 98.0)):
        u0, u1 = (329.0, 351.0) if k % 2 else (337.0, 359.5)
        place((u0 + u1) / 2, v, u1 - u0, 1.0, 0.0, 2.4, 0.5, 0.5,
              lambda: (box(u0, 0, v - 0.5, u1, 1.2, v + 0.5, "concrete"),
                       box(u0, 1.2, v - 0.5, u1, 2.4, v + 0.5, "concrete")), EDGE)
    for v in range(32, 106, 9):
        for u in (334.0, 342.0, 350.0):
            if rng.random() < 0.6:
                place(u, v, 2.0, 4.6, 0.0, 2.2, 0.8, 0.8,
                      lambda: box(u - 1.0, 0, v - 2.3, u + 1.0, 2.2, v + 2.3, rng.choice(("car_a", "car_b", "wall"))), EDGE)
    # The staff yard under the highway: containers across the yard.
    for k, u in enumerate(range(14, 340, 20)):
        v = 23.5
        place(u, v, 2.5, 8.0, 0.0, 2.6, 0.5, 0.5,
              lambda: box(u - 1.25, 0, v - 4.0, u + 1.25, 2.6, v + 4.0, rng.choice(("red", "teal", "metal", "steel"))), EDGE)
    # The lake walk: boat sheds against the kerb every 40 m (walk round them on the park side).
    for v in (135.0, 182.0, 226.0, 262.0):
        place(325.5, v, 6.0, 7.0, 0.0, 3.5, 0.5, 1.0,
              lambda: (box(322.5, 0, v - 3.5, 330.6, 3.5, v + 3.5, "wood"),
                       box(330.6, LAKE_BED, v - 3.5, 337.0, 3.5, v + 3.5, "wood"),     # the boathouse over the water
                       box(322.2, 3.5, v - 3.8, 337.3, 3.8, v + 3.8, "roof", solid=False)), EDGE)
    # Along the paths: kiosks, photo spots and topiary stands at alternating edges every 15 m, so you can walk
    # a path but not see down it for more than a few dozen metres.
    for pts, w in PATHS:
        if w >= 10:
            continue
        k = 0
        for a, b in zip(pts, pts[1:]):
            du, dv = b[0] - a[0], b[1] - a[1]
            L = math.hypot(du, dv)
            ux, uz = du / L, dv / L
            yaw = math.degrees(math.atan2(du, dv))
            t = 9.0
            while t < L - 6.0:
                side = 1 if k % 2 else -1
                k += 1
                across = w * 0.55
                off = (w / 2 - across / 2) * side
                cu, cv = a[0] + ux * t - uz * off, a[1] + uz * t + ux * off
                col = rng.choice(("teal", "red", "yellow", "wood"))
                # the box's local x runs across the path (yaw = the path's direction)
                fr = free.ok(cu, cv, across, 2.4, yaw, 2.6, 0.8, -w, (4.0, 24.0, 326.0, 326.0))
                if fr:
                    obox(cu, 1.3, cv, across, 2.6, 2.4, yaw, col)
                    obox(cu, 2.75, cv, across + 0.4, 0.3, 2.8, yaw, "roof", solid=False)
                t += 11.0
    # The Hub: kiosks and photo spots round the carousel; the gate plaza: planters with topiary on stands.
    for k in range(10):
        a = 2 * math.pi * (k + 0.25) / 10
        cu, cv = 180 + 13.5 * math.cos(a), 180 + 13.5 * math.sin(a)
        yaw = -math.degrees(a)
        place(cu, cv, 3.0, 2.0, yaw, 2.6, 0.5, -10.0,
              lambda: (obox(cu, 1.3, cv, 3.0, 2.6, 2.0, yaw, rng.choice(("teal", "red", "yellow"))),
                       obox(cu, 2.75, cv, 3.4, 0.3, 2.4, yaw, "roof", solid=False)))
    for u in range(146, 216, 12):
        for v in (304.0, 316.0):
            if abs(u - 180) < 9:
                continue
            place(u, v, 3.0, 3.0, 0.0, 2.4, 1.0, 1.0,
                  lambda: (box(u - 1.5, 0, v - 1.5, u + 1.5, 2.4, v + 1.5, "concrete"),
                           box(u - 1.3, 2.4, v - 1.3, u + 1.3, 3.4, v + 1.3, "bush", solid=False)))
    # Rockwork in what is left of the open ground.
    for v in range(26, 326, 7):
        for u in range(8, 326, 7):
            cu, cv = u + rng.uniform(-2.5, 2.5), v + rng.uniform(-2.5, 2.5)
            size = rng.uniform(3.0, 6.0)
            height = rng.uniform(2.5, 5.0)
            place(cu, cv, size, size, 0.0, height, 2.0, 2.2, lambda: rocks(cu, cv, size, height, rng))


# ---------------------------------------------------------------- AI (placeholder numbers until Tavish sets them)

# Zones: (name, u, v, y, radius, scavs, raiders, trickle). Volt and his spotters come in the next step.
AI_ZONES = [
    ("Hub", 180, 180, 0.0, 40, 3, 0, 1.0),
    ("Frontier", 130, 255, 0.0, 40, 3, 0, 1.0),
    ("Midway", 238, 255, 0.0, 40, 3, 0, 1.0),
    ("Coaster", 105, 95, 0.0, 50, 3, 0, 1.0),
    ("Haunted", 56, 226, 0.0, 26, 2, 0, 0.8),
    ("Splash", 293, 262, 0.0, 35, 2, 0, 0.8),
    ("Hotel", 15, 175, 0.0, 90, 3, 0, 0.8),
    ("Backlot", 286, 68, 0.0, 44, 0, 4, 1.5),
    ("Gate", 180, 300, 0.0, 26, 2, 0, 0.6),
]
ZONE_SPOTS = {
    "Hub": [(180, 160), (200, 180), (160, 180), (180, 212), (150, 170)],
    "Frontier": [(125, 256), (150, 285), (112, 232), (134, 240)],
    "Midway": [(215, 282), (245, 262), (252, 232), (230, 240)],
    "Coaster": [(80, 115), (110, 60), (150, 112), (100, 150), (150, 60)],
    "Haunted": [(41, 211), (71, 243.5), (51, 238.5)],
    "Splash": [(275, 245), (318, 240), (296, 275), (318, 210)],
    "Hotel": [(14, 180), (22, 120), (8, 230), (26, 270)],
    "Backlot": [(260, 67), (308, 66), (282, 90), (264, 80), (305, 49.5)],
    "Gate": [(165, 292), (195, 292), (180, 318)],
}
ROAMER_SPOTS = [(45, 160), (318, 150), (200, 42), (240, 300)]
AI_ROAMERS = 2
AI_SNIPERS = 0   # (0.40.18: the perches are Volt's now)
AI_LOOKS = {}


def ai():
    for name, *_ in AI_ZONES:
        for u, v in ZONE_SPOTS[name]:
            x, z = G(u, v)
            enemy_spawns.append((x, 0.0, z, name))
    for u, v in ROAMER_SPOTS:
        x, z = G(u, v)
        enemy_spawns.append((x, 0.0, z, ""))


def spawner_meta():
    zones = ", ".join(
        f'{{"name": "{n}", "center": Vector3({fmt(G(u, v)[0])}, {fmt(y)}, {fmt(G(u, v)[1])}), "radius": '
        f'{fmt(r)}, "scavs": {s}, "raiders": {rd}, "trickle": {fmt(t)}}}'
        for n, u, v, y, r, s, rd, t in AI_ZONES)
    scavs = sum(z[5] for z in AI_ZONES) + AI_ROAMERS
    raiders = sum(z[6] for z in AI_ZONES)
    return (f'metadata/spawner = {{"zones": [{zones}], "roamers": {AI_ROAMERS}, "snipers": {AI_SNIPERS}, '
            f'"initial_count": 0, "bosses": [{VOLT}], "max_alive": 32, "scav_budget": {scavs + 8}, '
            f'"raider_budget": {raiders + 3}, "scav_interval_min": 40.0, "scav_interval_max": 60.0, '
            f'"raider_times": PackedFloat32Array(200, 400, 560), "min_distance_from_player": 40.0}}')


# Volt (0.40.18, owner OK'd 2026-12-12): the sniper boss on the four perches, his two spotters on the ground below him.
VOLT = ('{"perches": true, "guards": 2, "chance": 1.0, "scene": "res://scenes/boss_volt.tscn", '
        '"guard_scene": "res://scenes/spotter_volt.tscn", "guard_names": ["Volt\'s Spotter", "Volt\'s Spotter"]}')

# The minimap shows only these labels (the rest are notes for the pictures).
MAP_LABELS = {"THE HUB", "MAIN GATE", "FRONTIER STREET", "THE MIDWAY", "COASTER", "DROP TOWER", "SKY WHEEL",
              "HAUNTED HOUSE", "SPLASH ZONE", "BACKLOT", "RESORT HOTEL", "MONORAIL", "LAKE", "PARKING", "BUS LOOP",
              "STAFF TUNNEL", "CONTROL ROOM", "LIFT HILL", "FLUME OUT", "BOATS", "THEATER", "STUNT ARENA",
              "GO-KARTS", "MINI GOLF"}


def minimap_meta():
    def floats(values):
        return "PackedFloat32Array(" + ", ".join(fmt(v) for v in values) + ")"

    bld = [c for f in footprints for c in f]
    text = ", ".join(f'["{t}", {fmt(u)}, {fmt(v)}, {big}]' for t, u, v, big in labels if t in MAP_LABELS)
    roads, widths = [], []
    for pts, w in PATHS:
        roads.append("PackedVector2Array(" + ", ".join(f"{fmt(u)}, {fmt(v)}" for u, v in pts) + ")")
        widths.append(w)
    roads.append("PackedVector2Array(0, 11, 360, 11)")      # the highway
    widths.append(18)
    return ("metadata/minimap = {"
            + f'"size": {fmt(M)}, "offset": {fmt(-HALF)}, '
            + f'"buildings": {floats(bld)}, "yards": PackedFloat32Array(0, 330, 360, 360, 244, 28, 328, 108), '
            + '"woods": PackedFloat32Array(), '
            + f'"roads": [{", ".join(roads)}], "road_widths": {floats(widths)}, '
            + '"seas": PackedFloat32Array(330, 120, 360, 308), '
            + f'"labels": [{text}]'
            + "}")


# ---------------------------------------------------------------- tidying and writing the scene

GROUND_LIFT = 0.02


def settle_tops():
    """Drop anything whose top sits exactly at a solid floor slab's top by 1 cm (no z-fighting)."""
    floor = lambda b: not b[6] and not b[7] and b[4] < 0.3 and min(b[3], b[5]) >= 0.5
    slabs = {}
    for b in boxes:
        if floor(b) and b[9] == 1:
            slabs.setdefault(round(b[1] + b[4] / 2, 2), []).append(b)
    for i, b in enumerate(boxes):
        cx, cy, cz, sx, sy, sz, yaw, pitch, colour, flag = b
        if yaw or pitch or sy < 0.05 or floor(b) or flag != 1:
            continue
        for f in slabs.get(round(cy + sy / 2, 2), ()):
            ox = min(cx + sx / 2, f[0] + f[3] / 2) - max(cx - sx / 2, f[0] - f[3] / 2)
            oz = min(cz + sz / 2, f[2] + f[5] / 2) - max(cz - sz / 2, f[2] - f[5] / 2)
            if ox > 0.01 and oz > 0.01:
                boxes[i] = (cx, cy - 0.01, cz, sx, sy - 0.02, sz, yaw, pitch, colour, flag)
                break


def lift_ground_floors():
    """Thin solid floors lying on the ground: keep their collision (flag 2, not drawn) and draw a copy 2 cm up."""
    for i, b in enumerate(list(boxes)):
        cx, cy, cz, sx, sy, sz, yaw, pitch, colour, flag = b
        if flag != 1 or yaw or pitch or abs(cy + sy / 2) > 0.005 or sy > 1.0:
            continue
        boxes[i] = (cx, cy, cz, sx, sy, sz, yaw, pitch, colour, 2)
        boxes.append((cx, cy + GROUND_LIFT, cz, sx, sy, sz, yaw, pitch, colour, 0))


LAKE = (330.6, 120.0, M, 307.5)     # u0, v0, u1, v1 of the water


# ---------------------------------------------------------------- the outside (0.40.5, owner: "something for the outside")

OUT_R = 1700.0                      # how far the outside reaches past the fence (fog hides the end)
FAR_WATER = (360.0, -140.0, 1050.0, 560.0)   # the lake goes on east, past the fence


def town(u0, v0, u1, v1, rng, block, street, h0, h1, tall=0.0, tall_h=(0, 0), keep_out=()):
    """Looks-only town blocks in a rectangle: streets on a grid, 1-4 plain buildings a block, each a wall box and a
    roof box. Nothing here collides: it's scenery seen over the fence and from the rides' tops."""
    colours = ["far_wall", "far_wall", "wall", "concrete", "red", "yellow", "teal"]
    v = v0
    while v + block <= v1:
        u = u0
        while u + block <= u1:
            if not any(a0 < u + block / 2 < a1 and b0 < v + block / 2 < b1 for a0, b0, a1, b1 in keep_out):
                n = rng.choice((1, 2, 2, 3, 4))
                cells = [(0, 0, 1, 1)] if n == 1 else [(0, 0, 0.5, 1), (0.5, 0, 1, 1)] if n == 2 else \
                    [(0, 0, 0.5, 1), (0.5, 0, 1, 0.5), (0.5, 0.5, 1, 1)] if n == 3 else \
                    [(0, 0, 0.5, 0.5), (0.5, 0, 1, 0.5), (0, 0.5, 0.5, 1), (0.5, 0.5, 1, 1)]
                for a, b, c, d in cells:
                    bu0, bu1 = u + a * block + 2, u + c * block - 2
                    bv0, bv1 = v + b * block + 2, v + d * block - 2
                    h = rng.uniform(tall_h[0], tall_h[1]) if rng.random() < tall else rng.uniform(h0, h1)
                    box(bu0, 0, bv0, bu1, h, bv1, rng.choice(colours), solid=False)
                    box(bu0 + 0.6, h, bv0 + 0.6, bu1 - 0.6, h + 0.8, bv1 - 0.6, "far_roof", solid=False)
            u += block + street
        v += block + street


def outside():
    """What the park sits in, seen over the fence and from the high ground (drop tower, sky wheel, hotel roof):
    the land, the lake going on east, the highway going on both ways, the town round it, a city skyline to the
    west and low hills all round. All looks only (flag 0): no collision, nothing for the server or the AI, and a
    handful of plain boxes so it costs next to nothing to draw. An invisible wall over the fence keeps players in."""
    rng = random.Random(11)
    # The land: a ring of flat ground round the map, with a hole for the lake that goes on past the fence.
    us = sorted({-OUT_R, 0.0, M, FAR_WATER[2], M + OUT_R})
    vs = sorted({-OUT_R, FAR_WATER[1], 0.0, M, FAR_WATER[3], M + OUT_R})
    for j in range(len(vs) - 1):
        for i in range(len(us) - 1):
            a0, a1, b0, b1 = us[i], us[i + 1], vs[j], vs[j + 1]
            cu, cv = (a0 + a1) / 2, (b0 + b1) / 2
            if 0 < cu < M and 0 < cv < M:
                continue
            if FAR_WATER[0] < cu < FAR_WATER[2] and FAR_WATER[1] < cv < FAR_WATER[3]:
                box(a0, LAKE_BED, b0, a1, LAKE_Y, b1, "water", solid=False)
            else:
                box(a0, -0.4, b0, a1, -0.02, b1, "field", solid=False)
    # A road round the fence (the park's ring road), and the bus loop's road going on south.
    box(-20, -0.3, -20, -6, 0.0, M + 20, "asphalt", solid=False)                 # west
    box(-20, -0.3, M + 6, FAR_WATER[0], 0.0, M + 20, "asphalt", solid=False)    # south
    box(-20, -0.3, -20, FAR_WATER[0], 0.0, -6, "asphalt", solid=False)           # north, under the highway
    box(150, -0.3, M + 20, 164, 0.0, M + 700, "asphalt", solid=False)            # the road south into town
    box(-700, -0.3, 160, -20, 0.0, 174, "asphalt", solid=False)                   # the road west to the city
    # The highway goes on both ways (deck, parapets, piers; over the water on the east).
    for a0, a1 in ((-OUT_R, 0.0), (M, M + OUT_R)):
        box(a0, 7.0, 2.0, a1, 8.0, 20.0, "concrete", solid=False)
        box(a0, 8.0, 2.0, a1, 9.0, 2.6, "concrete", solid=False)
        box(a0, 8.0, 19.4, a1, 9.0, 20.0, "concrete", solid=False)
        u = a0 + 12
        while u < a1:
            low = LAKE_BED if FAR_WATER[0] < u < FAR_WATER[2] else 0.0
            for v in (3.5, 16.5):
                box(u - 0.8, low, v - 0.8, u + 0.8, 7.0, v + 0.8, "concrete", solid=False)
            u += 36
    for u, v, col in ((-60, 6, "car_a"), (-210, 14, "car_b"), (420, 13, "car_b"), (700, 7, "car_a"), (-480, 8, "yellow")):
        box(u - 4, 9.0, v - 1.3, u + 4, 11.8, v + 1.3, col, solid=False)
    # The town round the park: warehouses north of the highway, houses west and south, the far shore east.
    town(-420, -330, M, -40, rng, 46, 14, 6, 13)
    town(-480, -40, -40, M + 30, rng, 34, 12, 5, 10, tall=0.15, tall_h=(16, 30), keep_out=((-700, 150, -20, 184),))
    town(-480, M + 40, FAR_WATER[0], M + 520, rng, 28, 12, 4, 8, keep_out=((140, M + 20, 174, M + 700),))
    town(FAR_WATER[2] + 30, -300, FAR_WATER[2] + 420, 700, rng, 32, 12, 4, 9)
    # The city skyline far to the west: a cluster of towers that reads from the drop tower.
    for k in range(26):
        u = rng.uniform(-1050, -780)
        v = rng.uniform(-260, 520)
        w = rng.uniform(22, 44)
        h = rng.uniform(45, 150)
        box(u - w / 2, 0, v - w / 2, u + w / 2, h, v + w / 2, rng.choice(("far_wall", "concrete", "steel", "far_wall")), solid=False)
        box(u - w / 2 + 2, h, v - w / 2 + 2, u + w / 2 - 2, h + 4, v + w / 2 - 2, "far_roof", solid=False)
    # Low hills all round, stepped like the rest of the game's blocks, far enough for the fog to soften them.
    cu, cv = HALF, HALF
    for k in range(28):
        ang = k / 28 * math.tau + rng.uniform(-0.05, 0.05)
        dist = rng.uniform(1350, 1550)
        hu, hv = cu + math.sin(ang) * dist, cv + math.cos(ang) * dist
        width = rng.uniform(420, 640)
        height = rng.uniform(40, 95)
        yaw = math.degrees(ang) + 90
        for step in range(3):
            f = 1 - step * 0.3
            obox(hu, height * step / 3 + height / 6, hv, width * f, height / 3, 260 * f, yaw, "hill", solid=False)
    # Keep players in: an invisible wall over the fence, up past anything they can climb (not drawn, flag 2).
    for u0, v0, u1, v1 in ((-0.4, -0.4, 0.2, M + 0.4), (M - 0.2, -0.4, M + 0.4, M + 0.4),
                           (-0.4, -0.4, M + 0.4, 0.2), (-0.4, M - 0.2, M + 0.4, M + 0.4)):
        x, z = G((u0 + u1) / 2, (v0 + v1) / 2)
        boxes.append((x, (LAKE_BED + 80) / 2, z, u1 - u0, 80 - LAKE_BED, v1 - v0, 0.0, 0.0, C["fence"], 2))


def terrain():
    """The ground grid: flat at 0, the lake bed sunk to LAKE_BED, holes cut for stairs down to the tunnel."""
    us = {0.0, M, 329.0, 331.0}
    vs = {0.0, M, 119.0, 121.0, 306.0, 308.0}
    for u0, v0, u1, v1 in holes:
        us |= {u0, u1}
        vs |= {v0, v1}
    us, vs = sorted(us), sorted(vs)
    hs = []
    for v in vs:
        for u in us:
            hs.append(LAKE_BED if u >= 331.0 and 121.0 <= v <= 306.0 else 0.0)
    cells = []
    for j in range(len(vs) - 1):
        for i in range(len(us) - 1):
            cu, cv = (us[i] + us[i + 1]) / 2, (vs[j] + vs[j + 1]) / 2
            if any(u0 < cu < u1 and v0 < cv < v1 for u0, v0, u1, v1 in holes):
                cells.append(j * (len(us) - 1) + i)
    return [u - HALF for u in us], [v - HALF for v in vs], hs, cells


def xform(x, y, z, yaw=0.0):
    c, s = math.cos(math.radians(yaw)), math.sin(math.radians(yaw))
    return f"Transform3D({fmt(c)}, 0, {fmt(s)}, 0, 1, 0, {fmt(-s)}, 0, {fmt(c)}, {fmt(x)}, {fmt(y)}, {fmt(z)})"


def lake_nodes():
    u0, v0, u1, v1 = LAKE
    x, z = G((u0 + u1) / 2, (v0 + v1) / 2)
    out = ['[node name="Swim0" type="Area3D" parent="Level"]',
           f"transform = Transform3D(1, 0, 0, 0, 1, 0, 0, 0, 1, {fmt(x)}, {fmt(LAKE_Y)}, {fmt(z)})",
           'script = ExtResource("10_swim")', f"size = Vector3({fmt(u1 - u0)}, {fmt(LAKE_Y - LAKE_BED + 1.0)}, {fmt(v1 - v0)})", "",
           '[node name="Lake" type="MeshInstance3D" parent="Level"]',
           f"transform = Transform3D(1, 0, 0, 0, 1, 0, 0, 0, 1, {fmt(x)}, {fmt(LAKE_Y)}, {fmt(z)})",
           'mesh = SubResource("lake_mesh")', 'material_override = SubResource("lake_mat")', "cast_shadow = 0", ""]
    subs = ['[sub_resource type="StandardMaterial3D" id="lake_mat"]', "transparency = 1",
            "albedo_color = Color(0.14, 0.3, 0.36, 0.86)", "roughness = 0.15", "metallic_specular = 0.6", "",
            '[sub_resource type="PlaneMesh" id="lake_mesh"]', f"size = Vector2({fmt(u1 - u0)}, {fmt(v1 - v0)})", ""]
    return subs, out


def write_scene():
    xs, zs, hs, cells = terrain()
    subs, lake = lake_nodes()
    scenes = {"crate": "res://scenes/loot_crate.tscn", "locker": "res://scenes/loot_locker.tscn",
              "safe": "res://scenes/loot_safe.tscn", "ladder": "res://scenes/ladder.tscn"}
    out = ["[gd_scene format=3]", "",
           '[ext_resource type="Script" path="res://scripts/box_map.gd" id="1_boxmap"]',
           '[ext_resource type="PackedScene" path="res://scenes/extract_zone.tscn" id="2_extract"]',
           '[ext_resource type="Script" path="res://scripts/map_switch.gd" id="9_switch"]',
           '[ext_resource type="Script" path="res://scripts/swim_zone.gd" id="10_swim"]']
    ids = {}
    for n, (kind, p) in enumerate(scenes.items(), start=3):
        ids[kind] = f"{n}_{kind}"
        out.append(f'[ext_resource type="PackedScene" path="{p}" id="{ids[kind]}"]')
    out += [""] + subs
    out += ["; Generated by tools/gen_park.py: edit that script and re-run it, don't edit this file.", "",
            '[node name="Park" type="Node3D"]',
            'metadata/map_name = "The Park"',
            spawner_meta(),
            'metadata/raid = {"raid_time": 720.0}',
            'metadata/look = "res://assets/looks/late_afternoon.tres"',
            minimap_meta(),
            "",
            '[node name="Level" type="Node3D" parent="."]', "",
            '[node name="Blocks" type="StaticBody3D" parent="Level"]',
            'script = ExtResource("1_boxmap")',
            "colors = PackedColorArray(" + ", ".join(f"{fmt(r)}, {fmt(g)}, {fmt(b)}, 1" for _, (r, g, b) in COLOURS) + ")",
            "boxes = PackedFloat32Array(" + ", ".join(fmt(v) for b in boxes for v in b) + ")",
            "colour_names = PackedStringArray(" + ", ".join(f'"{name}"' for name, _ in COLOURS) + ")",
            f"terrain_colour = {C['paving']}",
            "terrain_xs = PackedFloat32Array(" + ", ".join(fmt(x) for x in xs) + ")",
            "terrain_zs = PackedFloat32Array(" + ", ".join(fmt(z) for z in zs) + ")",
            "terrain_heights = PackedFloat32Array(" + ", ".join(fmt(h) for h in hs) + ")",
            "terrain_holes = PackedInt32Array(" + ", ".join(str(c) for c in cells) + ")",
            f"water_colour = {C['water']}",
            ""] + lake
    for name, sid, text, x, y, z, *delay in switches:
        out += [f'[node name="{name}" type="StaticBody3D" parent="Level"]', f"transform = {xform(x, y, z)}",
                'script = ExtResource("9_switch")', f'switch_id = "{sid}"', f'prompt_text = "{text}"']
        out += ([f"open_delay = {fmt(delay[0])}"] if delay else []) + [""]
    out += ['[node name="Ladders" type="Node3D" parent="Level"]', ""]
    for i, (x, y, z, yaw, height, place) in enumerate(ladders):
        out += [f'[node name="Ladder{i + 1}" parent="Level/Ladders" instance=ExtResource("{ids["ladder"]}")]',
                f"transform = {xform(x, y, z, yaw)}", f"height = {fmt(height)}", f'metadata/place = "{place}"', ""]
    out += ['[node name="Loot" type="Node3D" parent="."]', ""]
    for name, kind, x, y, z, yaw, table, place in loot:
        out += [f'[node name="{name}" parent="Loot" instance=ExtResource("{ids[kind]}")]',
                f"transform = {xform(x, y, z, yaw)}", f'metadata/place = "{place}"']
        out += ([f'loot_table = "{table}"'] if table != kind else []) + [""]
    out += ['[node name="Extracts" type="Node3D" parent="."]', ""]
    for name, title, x, y, z, *power in extracts:
        out += [f'[node name="{name}" parent="Extracts" instance=ExtResource("2_extract")]',
                f"transform = {xform(x, y, z)}", f'extract_name = "{title}"']
        out += ([f'needs_power = "{power[0]}"'] if power else []) + [""]
    out += ['[node name="PlayerSpawns" type="Node3D" parent="."]', ""]
    for i, (x, y, z) in enumerate(player_spawns):
        out += [f'[node name="Spawn{i + 1}" type="Marker3D" parent="PlayerSpawns"]', f"transform = {xform(x, y + 0.1, z)}", ""]
    out += ['[node name="EnemySpawns" type="Node3D" parent="."]', ""]
    for i, (x, y, z, zone) in enumerate(enemy_spawns):
        out += [f'[node name="EnemySpawn{i + 1}" type="Marker3D" parent="EnemySpawns"]', f"transform = {xform(x, y + 0.1, z)}"]
        out += ([f'metadata/zone = "{zone}"'] if zone else []) + [""]
    for i, (x, y, z, fx, fz, (gx, gz)) in enumerate(perches):
        # (0.40.18: "ground" is where Volt's spotters keep watch while he is up there)
        out += [f'[node name="Perch{i + 1}" type="Marker3D" parent="EnemySpawns"]', f"transform = {xform(x, y + 0.3, z)}",
                "metadata/perch = true", f"metadata/face = Vector3({fx}, 0, {fz})",
                f"metadata/ground = Vector3({fmt(gx)}, 0, {fmt(gz)})", ""]
    for i, (x, z, y, fx, fz, kind) in enumerate(volt_spots):
        out += [f'[node name="VoltSpot{i + 1}" type="Marker3D" parent="EnemySpawns"]', f"transform = {xform(x, y + 0.3, z)}",
                f'metadata/volt_spot = "{kind}"', f"metadata/face = Vector3({fx}, 0, {fz})", ""]
    with open(OUT, "w") as f:
        f.write("\n".join(out))


def main():
    edges()
    hotel()
    monorail()
    gate()
    paths()
    hub()
    staff_tunnel()
    frontier()
    theater()
    midway()
    stalls()
    haunted_house()
    west_rides()
    coaster()
    drop_tower()
    sky_wheel()
    stunt_arena()
    backlot()
    splash_zone()
    fillers()
    dress()
    outside()
    ai()
    settle_tops()
    lift_ground_floors()
    write_scene()
    solid = sum(1 for b in boxes if b[9] in (1, 2))
    print(f"park: {len(boxes)} boxes ({solid} solid, ~{solid * 12} collision triangles), {len(loot)} loot, "
          f"{len(ladders)} ladders, {len(extracts)} extracts, {len(player_spawns)} player spawns, "
          f"{len(enemy_spawns)} enemy spawns, {len(perches)} perches -> {os.path.normpath(OUT)}")


if __name__ == "__main__":
    main()
