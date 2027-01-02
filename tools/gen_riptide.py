#!/usr/bin/env python3
"""Riptide (map 2) gray box: writes scenes/maps/riptide.tscn. Edit this script and re-run it, never the scene.

The plan (Tavish, 2026-11-09): the Leviathan, a drillship moored off a port, with Site Zero (the lab) on the
sea floor under it and the boss Raijin (Zero until 0.35.6) in its core. The port (The Landing) on the west: v3 (Tavish: "too open, too
small") made it a dense, tall harbor district with transit sheds along the quay. Five ways across (pier with a
covered pipe gallery and a shed, the high grain gallery to the ship loader, the pontoon under it, the breakwater to
the bow, the barge line to the stern) plus sea-side ladders from the boats; the drill floor splits the deck; several
ways between floors (bow stairs, moon pool lift + stairs, tower stairs, outside ladder, hold hatches, side-passage
ladders, the service tube), three ways into the lab and three into the core. tools/riptide_sight.gd measures the
long sightlines.

Coordinates are Godot metres with the origin in the middle of the map: x east (out to sea), z south, y up.
The sea's surface is y = 0. Everything is plain boxes (BoxMap); the art comes later, piece by piece.
"""
import contextlib
import json
import math
import os

OUT = os.path.join(os.path.dirname(__file__), "..", "scenes", "maps", "riptide.tscn")
M = 360.0            # the map is 360 x 360 m
HALF = M / 2

WALL_T = 0.3
SLAB_T = 0.25
DOOR_W = 2.2       # (the AI need 2 m: they keep 0.75 m from edges)
DOOR_H = 2.4
BULWARK = 1.2        # the ship's rail wall above each open deck

# Heights (y, top of each floor)
SHORE = 2.5
PIER = 1.5
BARGE = 1.2
BOAT = 1.0
DECK = 4.0           # the main deck
FORECASTLE = 7.0
DECK2, DECK3, DECK4, ROOF = 7.5, 11.0, 14.5, 18.0
DRILL = 12.0         # the drill floor over the middle of the ship
HULL_A = -4.0        # the cargo hold
HULL_B = -8.0        # the engine room and pump room (the hull's bottom)
# (0.35.2, owner: "the lab is supposed to be a part of the cargo ship") Site Zero is the ship's two lowest decks,
# straight under the engine room deck, inside the hull. Before, it sat on the sea bed 14 m under the hull.
LAB1 = -12.25        # the dock (its ceiling is the hull B deck)
LAB2 = -18.25        # the ring, the wings and the core
SEABED = -29.0

# The ship: x 30..66 (36 m wide), z -104 (bow, north) .. 110 (stern, south)
SX0, SX1, SZ0, SZ1 = 30.0, 66.0, -104.0, 110.0
# The bridge tower (superstructure) on the stern end
TX0, TX1, TZ0, TZ1 = 34.0, 62.0, 74.0, 106.0
# (0.36.17, owner: "the boat shape is like too square") The hull's outline: the bow narrows over its last 10.5 m to a
# 2.8 m stem (the bow ladder climbs it) and the stern's corners are rounded (5 m). Each line is (half the hull's width,
# to the middle of its plate, z), the same on both sides; between them the sides are straight. The hull plate follows
# these points in straight pieces, and the floors inside are cut to them in strips (hull_slab).
BOW_Z, STEM = -93.5, 1.4
STERN_Z, STERN_R = 105.0, 5.0
BOW_LINE = [(STEM + (18.0 - STEM) * math.cos(math.pi / 2 * k / 12), BOW_Z - (BOW_Z - SZ0) * k / 12) for k in range(13)]
STERN_LINE = [(18.0 - STERN_R + STERN_R * math.cos(math.radians(15 * k)), STERN_Z + STERN_R * math.sin(math.radians(15 * k)))
              for k in range(7)]


def hull_half(z):
    """Half the hull's width (to the middle of its plate) at z."""
    for line in (BOW_LINE, STERN_LINE):
        for (ha, za), (hb, zb) in zip(line, line[1:]):
            if min(za, zb) <= z <= max(za, zb) and za != zb:
                return ha + (hb - ha) * (z - za) / (zb - za)
    return 18.0


def hull_strips(z0, z1, step=0.45):
    """The bow's and stern's shaped part between z0 and z1 cut into strips across the ship, each no more than `step`
    narrower at one end than the other: (za, zb, half the width at its narrow end)."""
    cuts = set()
    for line in (BOW_LINE, STERN_LINE):
        for (ha, za), (hb, zb) in zip(line, line[1:]):
            n = max(1, math.ceil(abs(hb - ha) / step))
            cuts |= {za + (zb - za) * k / n for k in range(n + 1)}
    cuts = sorted({z0, z1} | {c for c in cuts if z0 < c < z1})
    return [(za, zb, min(hull_half(za), hull_half(zb))) for za, zb in zip(cuts, cuts[1:])
            if zb - za > 0.005 and (zb <= BOW_Z or za >= STERN_Z)]

COLOURS = [
    ("sand", (0.74, 0.68, 0.52)),
    ("rock", (0.46, 0.45, 0.43)),
    ("concrete", (0.6, 0.59, 0.56)),
    ("metal", (0.47, 0.5, 0.52)),       # decks (metal footsteps)
    ("hull", (0.32, 0.36, 0.4)),
    ("rust", (0.5, 0.33, 0.24)),
    ("wall", (0.72, 0.72, 0.68)),
    ("lab", (0.82, 0.84, 0.86)),
    ("labfloor", (0.55, 0.58, 0.6)),
    ("container_a", (0.55, 0.27, 0.2)),
    ("container_b", (0.24, 0.38, 0.52)),
    ("container_c", (0.36, 0.45, 0.3)),
    ("wood", (0.5, 0.38, 0.26)),
    ("road", (0.33, 0.33, 0.35)),
    ("roof", (0.4, 0.4, 0.42)),
    ("core", (0.3, 0.32, 0.4)),
    ("water", (0.16, 0.3, 0.38)),
]
C = {name: i for i, (name, _) in enumerate(COLOURS)}

boxes = []           # (cx, cy, cz, sx, sy, sz, yaw, pitch, colour, solid)
loot = []            # (name, kind, x, y, z, yaw, table, place)
window_panes = []    # (0.36.23) glazed windows: x, y, z, width, height, yaw (BoxMap window_panes)
ladders = []         # (x, y, z, yaw, height, place)
extracts = []        # (node, title, x, y, z)
player_spawns = []   # (x, y, z): every two at least 100 m apart (0.41.1, owner 2026-12-22)
enemy_spawns = []    # (x, y, z, zone or "")
boss_starts = []
perches = []         # (x, y, z, face x, face z)
switches = []        # (node, switch_id, prompt, x, y, z[, open_delay]): MapSwitch
key_doors = []       # (0.38.7) locked doors (KeyDoor): (name, x, y, z, yaw, key, place); you walk up from its -z side
labels = []          # (text, x, z, big)
footprints = []      # (x0, z0, x1, z1)


# Models (the art pass, 0.35.29; plan: the "Riptide art plan" doc). As on Frontlines (gen_old_bloxov.py `modeled`):
# boxes made inside `with modeled(name, x, z):` still collide exactly as before (players, AI paths, shots), but once
# assets/models/buildings/<name>.glb exists they aren't drawn (BoxMap flag 2, or 3 if not solid): the model draws
# them. Their boxes go to art_source/buildings/<name>.json, relative to the model's origin at (x, 0, z), for
# art_source/scripts/make_building.py. Riptide's ground doesn't move things up or down, so the origin's y is 0.
models = []
_model = [None]
MODEL_JSON_DIR = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "art_source", "buildings")


def model_path(name):
    return os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "assets", "models", "buildings", name + ".glb")


@contextlib.contextmanager
def modeled(name, x, z):
    assert _model[-1] is None, f"{name}: models don't nest (inside {_model[-1]['name']})"
    m = next((m for m in models if m["name"] == name), None)   # (a model can be added to again later)
    if m is None:
        m = {"name": name, "x": x, "z": z, "boxes": [], "openings": [], "hide": os.path.exists(model_path(name))}
        models.append(m)
    assert (m["x"], m["z"]) == (x, z), f"{name}: one origin per model"
    _model.append(m)
    try:
        yield
    finally:
        _model.pop()


_kind = [None]


@contextlib.contextmanager
def kinded(kind):
    """Boxes made inside get this kind in their model's json (unless they name their own), so the art script knows
    what they are (shore art pass 1: a crane's leg, a barge's hull, one kind of cover on the quay edge...)."""
    _kind.append(kind)
    try:
        yield
    finally:
        _kind.pop()


def _add_box(b, kind=None):
    m = _model[-1]
    if m is not None:
        m["boxes"].append((b, kind or _kind[-1]))
        if m["hide"]:
            b = b[:9] + (2 if b[9] else 3,)
    boxes.append(b)


# Hitboxes that follow the drawing (2026-12-22, owner: "hitboxes on ... every model and material on all the maps ... as
# pixel perfect as possible"): art_source/scripts/fit_shapes.py reads each piece's triangles out of the finished models
# into riptide_shapes.json. Such a box stops colliding; people and shots meet its drawing (`shaped`), or, for things you
# can see through, the box still stops people (`bars`) and shots go through the gaps (`shots`), as on the other maps.
# After changing or moving a piece: run this, its make_riptide.py model, fit_shapes.py <model>, then this again (a piece
# without a fresh shape keeps its plain box; `main` says how many shapes found no box).
SHAPES_PATH = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "art_source", "riptide_shapes.json")
sight_boxes = []     # x, y, z, size x, y, z, yaw: only the AI's sight checks them (BoxMap `sight_boxes`)
shaped, shots, bars = [], [], []      # corner points (three a triangle), and [x, y, z, size x, y, z, yaw] boxes


def shape_boxes():
    """Swaps the boxes that have a drawn hitbox for it; returns (boxes swapped, shapes left over)."""
    if not os.path.exists(SHAPES_PATH):
        return 0, 0
    with open(SHAPES_PATH) as f:
        known = json.load(f)
    at = {b[:9]: i for i, b in enumerate(boxes)}
    swapped, unused = 0, 0
    for m in models:
        shapes = dict(known.get(m["name"], {})) if m["hide"] else {}
        for b, kind in m["boxes"]:
            row = [str(kind)] + ["%.2f" % (round(v, 3) + 0.0) for v in (b[0] - m["x"], b[1], b[2] - m["z"], *b[3:8])]
            shape = shapes.pop(" ".join(row).replace("-0.00", "0.00"), None)
            i = at.get(b[:9])
            if shape is None or i is None or boxes[i][9] != 2:
                continue
            boxes[i] = b[:9] + (3,)
            swapped += 1
            points, ids = shape["mesh"]
            tris = [tuple(points[k * 3 + a] / 200.0 + b[a] for a in range(3)) for k in ids]
            if shape["how"] == "solid":
                shaped.extend(tris)
            else:
                shots.extend(tris)
                bars.extend(upright(b))
        if "overhead" in shapes:      # (beams, braces and pipes over your head, from the model's origin)
            points, ids = shapes.pop("overhead")["mesh"]
            shaped.extend((points[k * 3] / 200.0 + m["x"], points[k * 3 + 1] / 200.0, points[k * 3 + 2] / 200.0 + m["z"]) for k in ids)
        unused += len(shapes)
    return swapped, unused


def upright(b):
    """The box as boxes that only turn about y (all `bar_boxes` can do): a sloping rail becomes a row of short ones."""
    pitch = math.radians(b[7])
    if abs(b[7]) < 0.01:
        return [b[:7]]
    length = b[5] * math.cos(pitch)
    n = max(1, math.ceil(abs(b[5] * math.sin(pitch)) / 0.15))
    yaw = math.radians(b[6])
    out = []
    for k in range(n):
        s = ((k + 0.5) / n - 0.5) * b[5]
        flat = s * math.cos(pitch)
        out.append((b[0] + flat * math.sin(yaw), b[1] - s * math.sin(pitch), b[2] + flat * math.cos(yaw),
                    b[3], b[4] / math.cos(pitch), length / n, b[6]))
    return out


def mesh(corners):
    """Corner points as (points, indices): shared corners once."""
    points, index, ids = [], {}, []
    for p in corners:
        p = tuple(fmt(v) for v in p)
        if p not in index:
            index[p] = len(points)
            points.append(p)
        ids.append(index[p])
    return points, ids


def write_model_boxes():
    names = {i: n for n, i in C.items()}
    os.makedirs(MODEL_JSON_DIR, exist_ok=True)
    for m in models:
        rows = [{"pos": [round(b[0] - m["x"], 3), round(b[1], 3), round(b[2] - m["z"], 3)],
                 "size": [round(v, 3) for v in b[3:6]], "yaw": b[6], "pitch": b[7], "colour": names[b[8]],
                 "solid": bool(b[9]), "kind": kind} for b, kind in m["boxes"]]
        with open(os.path.join(MODEL_JSON_DIR, m["name"] + ".json"), "w") as f:
            f.write('{"note": "Generated by tools/gen_riptide.py: the gray-box pieces this model covers, in Godot '
                    'space (y up, -z north) relative to the model\'s origin.",\n"map": "riptide",\n"openings": [\n' +
                    ",\n".join(json.dumps(o) for o in m["openings"]) + '\n],\n'
                    '"boxes": [\n' + ",\n".join(json.dumps(r) for r in rows) + "\n]}\n")


def fmt(v):
    s = f"{v:.3f}".rstrip("0").rstrip(".")
    return "0" if s in ("-0", "") else s


# ---------------------------------------------------------------------------------------------- pieces
def box(x0, y0, z0, x1, y1, z1, colour, solid=True, kind=None):
    x0, x1 = min(x0, x1), max(x0, x1)
    y0, y1 = min(y0, y1), max(y0, y1)
    z0, z1 = min(z0, z1), max(z0, z1)
    if x1 - x0 < 0.01 or y1 - y0 < 0.01 or z1 - z0 < 0.01:
        return
    _add_box(((x0 + x1) / 2, (y0 + y1) / 2, (z0 + z1) / 2, x1 - x0, y1 - y0, z1 - z0, 0.0, 0.0, C[colour], 1 if solid else 0),
             kind)


def obox(cx, cy, cz, sx, sy, sz, yaw, colour, pitch=0.0, solid=True, kind=None):
    _add_box((cx, cy, cz, sx, sy, sz, yaw, pitch, C[colour], 1 if solid else 0), kind)


def ramp(a, b, width, colour="metal", t=SLAB_T):
    """A walkable slope from point a to point b (x, y, z), the top surface on the line between them. Straight along x
    or z only."""
    (ax, ay, az), (bx, by, bz) = a, b
    dx, dz = bx - ax, bz - az
    horiz = math.hypot(dx, dz)
    length = math.hypot(horiz, by - ay)
    yaw = math.degrees(math.atan2(dx, dz))           # local +z points from a to b (flat)
    pitch = -math.degrees(math.asin((by - ay) / length))
    p = math.radians(pitch)
    ny, nh = math.cos(p), math.sin(p)                # the slab's up (local y) in (up, along) terms
    cy = (ay + by) / 2 - ny * t / 2
    along = -nh * t / 2                              # (moves the middle back along the slope by half the thickness)
    ux, uz = dx / horiz, dz / horiz
    cx = (ax + bx) / 2 + ux * along
    cz = (az + bz) / 2 + uz * along
    _add_box((cx, cy, cz, width, t, length, yaw, pitch, C[colour], 1))
    if width >= 2.0 and abs(by - ay) > 1.0:       # (not the rails and wall tops made with this, nor a low plank)
        stair_ramps.append((ax, ay, az, bx, by, bz, width))


# (0.41.17, owner: "make sure they don't chill near the stairway") Every way up or down a floor, for the AI PMCs and the
# bosses' crews to keep moving on (scripts/stairs.gd): the ramps (top and foot, width) and the stairwells as boxes
# (x0, y0, z0, x1, y1, z1), with the step outside each of their doors.
stair_ramps = []
stair_boxes = []
STAIR_DOOR = 2.5       # how far outside a stairwell's door still counts as the stairs


def wall(axis, at, a0, a1, y0, h, colour="wall", openings=(), t=WALL_T, solid=True):
    """A wall along x (axis "x": from x a0 to a1 at z = at) or along z (axis "z": z a0..a1 at x = at).
    openings: (centre, width, bottom above y0, top above y0)."""
    a0, a1 = min(a0, a1), max(a0, a1)
    cuts = [(max(c - w / 2, a0), min(c + w / 2, a1), lo, min(hi, h)) for c, w, lo, hi in openings]
    m = _model[-1]
    if m is not None:     # (the model frames its doors and windows: art_source/buildings/<name>.json "openings")
        o = m["x"] if axis == "z" else m["z"]
        u = m["z"] if axis == "z" else m["x"]
        for c0, c1, lo, hi in cuts:
            if c1 - c0 > 0.01 and hi - lo > 0.01:
                m["openings"].append({"axis": axis, "at": round(at - o, 3), "a0": round(c0 - u, 3), "a1": round(c1 - u, 3),
                                      "y0": round(y0 + lo, 3), "y1": round(y0 + hi, 3), "t": t})
    def piece(p0, p1, b, top):
        if p1 - p0 < 0.01 or top - b < 0.01:
            return
        if axis == "x":
            box(p0, y0 + b, at - t / 2, p1, y0 + top, at + t / 2, colour, solid)
        else:
            box(at - t / 2, y0 + b, p0, at + t / 2, y0 + top, p1, colour, solid)
    # Split the wall where any opening starts or ends; in each strip, fill round the openings that cover it (two
    # doors one above the other, on a stairwell, share a strip).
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


def window(c, w=1.6, lo=1.0, hi=2.2):
    return (c, w, lo, hi)


def split(c):
    """Not an opening: a cut in the wall at c (it is built in two pieces that meet there), e.g. where an inside wall
    meets it, so the model can paint each side's stretch for its own room."""
    return (c, 0.0, 0.0, 0.0)


def slab(x0, x1, z0, z1, top, colour="metal", holes=(), t=SLAB_T):
    """A floor (top surface at `top`) with rectangular holes (x0, x1, z0, z1)."""
    xs = sorted({x0, x1} | {v for h in holes for v in (h[0], h[1]) if x0 < v < x1})
    zs = sorted({z0, z1} | {v for h in holes for v in (h[2], h[3]) if z0 < v < z1})
    for j in range(len(zs) - 1):
        run = None
        for i in range(len(xs) - 1):
            cx, cz = (xs[i] + xs[i + 1]) / 2, (zs[j] + zs[j + 1]) / 2
            hole = any(h[0] <= cx <= h[1] and h[2] <= cz <= h[3] for h in holes)
            if not hole:
                run = (run[0] if run else xs[i], xs[i + 1])
            elif run:
                box(run[0], top - t, zs[j], run[1], top, zs[j + 1], colour)
                run = None
        if run:
            box(run[0], top - t, zs[j], run[1], top, zs[j + 1], colour)


def hull_slab(top, colour="metal", holes=(), z0=SZ0, z1=SZ1, t=SLAB_T):
    """A deck right across the ship (from z0 to z1), cut to the hull's outline: straight where the sides are, strips
    (kind "deck_curve": the model draws the deck's real outline over them) at the bow and the stern."""
    slab(SX0, SX1, max(z0, BOW_Z), min(z1, STERN_Z), top, colour, holes, t)
    for za, zb, half in hull_strips(z0, z1):
        box(48.0 - half, top - t, za, 48.0 + half, top, zb, colour, kind="deck_curve")


def room(x0, x1, z0, z1, y, h, colour="wall", n=(), s=(), w=(), e=(), floor=None, roof=None, t=WALL_T):
    """Four walls (openings per side, positions in world x for n/s and world z for w/e), optional floor and roof."""
    wall("x", z0, x0, x1, y, h, colour, n, t)
    wall("x", z1, x0, x1, y, h, colour, s, t)
    wall("z", x0, z0, z1, y, h, colour, w, t)
    wall("z", x1, z0, z1, y, h, colour, e, t)
    if floor:
        slab(x0, x1, z0, z1, y, floor)
    if roof:
        slab(x0, x1, z0, z1, y + h, roof)


def container(x, y, z, along="x", colour="container_a", high=1, kind=None, length=6.0):
    """A 6 x 2.4 shipping container (2.6 high), `high` stacked. With a kind, a stack of cargo that size instead."""
    lx, lz = (length, 2.4) if along == "x" else (2.4, length)
    box(x - lx / 2, y, z - lz / 2, x + lx / 2, y + 2.6 * high, z + lz / 2, colour, kind=kind)


def ladder(x, y, z, yaw, height, place, hook=True, drop=0.0):
    """A ladder's foot at (x, y, z); it leans toward -Z of its yaw (yaw 0 leans north, 90 west, -90 east, 180 south).
    All of the port's are steel (0.43.0), their rails curving over onto the roof, deck or quay (`hook`, coming down on a
    floor `drop` lower), but not where one comes up through a hatch."""
    ladders.append((x, y, z, yaw, height, place, hook, drop))


# (owner, 2026-12: "the loot containers and their placements are just completely off") Each container's look suits
# Riptide (art_source/scripts/make_loot.py; what's inside still comes from its loot table), and its spot: back to a
# wall or a cargo stack, out of doorways, room in front to search it, corners first (found by tools/_loot_snap.gd).
LOOT_LOOKS = {
    "crate": {"Depot": "cargo_crate", "Railyard": "cargo_crate", "Hold": "cargo_crate", "BowStore": "cargo_crate",
              "Barges": "cargo_crate", "Deck": "deck_box", "Workshop": "toolbox", "EngineRoom": "toolbox",
              "PumpRoom": "toolbox", "Garage": "toolbox", "Shed": "toolbox", "Offices": "filing", "Officers": "filing",
              "Diner": "kitchen", "Galley": "kitchen", "Clinic": "stock_meds", "SickBay": "stock_meds",
              "ShipArmory": "weapon_case", "Impound": "weapon_case", "LabArmory": "weapon_case", "LabWing": "sample_case", "LabCore": "sample_case"},
    "locker": {"ShipArmory": "arms_locker", "LabArmory": "arms_locker", "Clinic": "med_cabinet", "SickBay": "med_cabinet", "LabDock": "lab_cabinet"},
    "safe": {},
}
DEFAULT_LOOK = {"crate": "cargo_crate", "locker": "locker", "safe": "safe"}
# name -> (x, z, yaw): where a container stands instead of where its room's code put it
# (hitbox sweep, 2026-12-23) How far (x, z) these containers move when the scene is written: each stood 0.45-0.78 m off a wall,
# a slot narrower than a body (0.8 m): jump into it and you were wedged, or put out on the roof. Found by
# tools/loot_slots.gd (it prints none when they are all shut).
LOOT_NUDGE = {
    "Depot_Crate1": (-0.72, 0.0), "Offices_Crate2": (0.0, 0.58), "Offices_Crate5": (0.0, 0.58),
    "Offices_Crate10": (0.58, 0.0), "Offices_Crate11": (-0.58, 0.0), "Garage_Crate1": (-0.43, 0.0),
    "Shed_Crate1": (-0.68, 0.0), "Clinic_Crate2": (-0.73, 0.0), "Shed_Crate3": (0.0, -0.43),
    "Shed_Crate4": (0.0, 0.43), "Garage_Crate2": (0.0, -0.43), "Shed_Crate5": (0.0, 0.43),
    "Offices_Crate12": (0.0, -0.58), "EngineRoom_Locker2": (0.49, 0.0), "PumpRoom_Crate1": (0.39, 0.0),
    "Workshop_Locker6": (0.49, 0.0), "Workshop_Crate7": (0.43, 0.0), "Officers_Crate2": (0.0, -0.58),
    "Hold_Crate5": (0.12, 0.0), "Impound_Safe2": (-0.1, 0.0),
    "Workshop_Crate4": (0.0, 0.43), "Shed_Crate2": (0.0, 0.43),
}
LOOT_SPOT = {
    "Depot_Crate1": (-140.55, -165.51, 180),
    "Offices_Locker1": (-141.53, -152.0, -90),
    "Offices_Crate2": (-134.49, -131.0, 90),
    "Workshop_Crate1": (-104.0, -130.49, 0),
    "Depot_Crate3": (-105.0, -68.34, 0),
    "Depot_Crate4": (-80.0, -82.34, 0),
    "Depot_Crate5": (-140.0, -54.34, 0),
    "Impound_Crate1": (-96.51, -28.95, -90),
    "Impound_Safe2": (-92.7, -29.46, 180),
    "Offices_Crate3": (-113.0, -29.51, 180),
    "Offices_Locker4": (-92.47, -10.75, 90),
    "Offices_Crate5": (-123.51, -11.0, -90),
    "Offices_Locker6": (-92.75, -29.53, 180),
    "Offices_Safe7": (-113.25, -29.46, 180),
    "Offices_Safe8": (-100.25, -10.54, 0),
    "Offices_Locker9": (-75.54, 12.0, -90),
    "Offices_Crate10": (-49.0, 15.51, 0),
    "Offices_Crate11": (-75.0, 15.51, 0),
    "Diner_Crate1": (-123.0, 23.51, 0),
    "Garage_Crate1": (-95.0, 29.51, 0),
    "Depot_Crate6": (-111.0, 91.51, 0),
    "Depot_Crate7": (-73.0, 64.49, 180),
    "Railyard_Crate1": (-96.0, 63.51, 0),
    "Workshop_Crate2": (-111.0, 157.41, 0),
    "Workshop_Crate3": (-96.0, 140.59, 180),
    "Workshop_Crate4": (-151.51, 127.0, -90),
    "Shed_Crate1": (-102.75, 106.49, 180),
    "Depot_Crate8": (-59.51, -111.0, -90),
    "Depot_Crate9": (-42.49, -73.0, 90),
    "Depot_Crate10": (-59.0, -63.51, 180),
    "Depot_Crate11": (-42.49, -25.0, 90),
    "Depot_Crate12": (-61.0, 64.49, 180),
    "Depot_Crate13": (-45.0, 103.51, 0),
    "Clinic_Locker1": (-102.6, -121.54, 180),
    "Clinic_Crate2": (-103.6, -116.51, 180),
    "Shed_Crate2": (-149.51, -119.0, -90),
    "Shed_Crate3": (-58.49, -125.0, 90),
    "Railyard_Crate2": (-151.51, 55.0, -90),
    "Railyard_Locker3": (-149.54, 83.25, -90),
    "Shed_Crate4": (-127.51, 101.0, -90),
    "Garage_Crate2": (-79.51, 127.0, -90),
    "Shed_Crate5": (-99.51, 175.0, -90),
    "Offices_Crate12": (-57.51, 111.0, -90),
    "EngineRoom_Locker2": (65.44, 90.0, 90),
    "Hold_Crate1": (48.0, -73.51, 180),
    "Hold_Crate2": (36.49, -24.0, -90),
    "Hold_Crate3": (59.51, 10.0, 90),
    "Hold_Crate5": (36.49, 64.0, -90),
    "Hold_Crate6": (59.51, -50.0, 90),
    "Workshop_Locker6": (65.44, 100.0, 90),
    "Deck_Crate1": (51.0, -73.51, 180),
    "LabWing_Crate1": (38.54, 6.0, -90),
    "Workshop_Crate7": (51.0, 13.01, 0),
    "ShipArmory_Locker1": (43.53, 77.0, 90),
    "ShipArmory_Locker2": (43.53, 87.0, 90),
    "ShipArmory_Crate3": (34.49, 89.1, -90),
    "Crew_Locker1": (34.47, 99.5, -90),
    "Crew_Locker2": (42.54, 104.0, 90),
    "Galley_Crate1": (45.05, 89.51, 0),
    "Galley_Crate2": (53.51, 89.1, 90),
    "SickBay_Crate1": (50.51, 81.0, 90),
    "SickBay_Locker2": (44.85, 74.46, 180),
    "Officers_Locker1": (42.25, 105.53, 0),
    "Officers_Crate2": (43.49, 94.0, -90),
    "ShipBridge_Safe1": (34.54, 89.35, -90),
    "ShipBridge_Safe2": (42.3, 105.46, 0),
    "LabWing_Crate2": (48.0, -55.51, 180),
    "LabWing_Crate3": (30.59, -32.5, -90),
    "LabWing_Crate4": (30.59, -12.3, -90),
    "LabWing_Crate5": (65.41, -35.0, 90),
    "LabWing_Safe6": (65.36, -10.75, 90),
    "LabWing_Crate7": (36.0, 31.51, 0),
    "LabWing_Crate8": (65.41, 31.0, 90),
    "LabCore_Safe1": (36.54, 61.25, -90),
    "LabCore_Safe2": (59.46, 61.25, 90),
    "LabWing_Crate9": (65.41, 99.05, 90),
    "LabDock_Locker1": (55.25, 26.54, 0),
    "LabDock_Locker2": (38.0, 26.54, 0),
    "Depot_Crate2": (-133.25, -102.39, 180),
    "Barges_Crate1": (6.61, 120.75, -90),
    "EngineRoom_Crate1": (40.79, 94.0, -90),
    "PumpRoom_Crate1": (30.54, -93.25, -90),
    "Hold_Crate4": (52.59, 50.0, 90),
    "Workshop_Crate5": (30.56, 76.6, -90),
    "BowStore_Crate1": (37.75, -90.56, 0),
    "BowStore_Crate2": (55.75, -90.56, 0),
    "Deck_Crate2": (38.45, 38.25, 90),
    "Deck_Crate3": (55.65, 54.0, 90),
    "Deck_Crate4": (33.75, -0.65, 180),
    "LabCore_Crate3": (45.75, 61.52, 0),
    "LabCore_Crate4": (45.0, 38.48, 180),
}


def add_loot(place, kind, x, y, z, yaw=0.0, table=None):
    n = sum(1 for l in loot if l[0].startswith(place + "_")) + 1
    loot.append((f"{place}_{kind.capitalize()}{n}", kind, x, y, z, yaw, table or kind, place))


def stairwell(x0, z0, levels, doors, colour="wall", roof=True):
    """A walled switchback stairwell 8 x 14 m (x0..x0+8, z0..z0+14) joining `levels` (top first). Landings
    alternate: level k is on the north end (z0..z0+3) when k is even, on the south end otherwise. Lane A
    (x0..x0+3.8) runs north -> south, lane B (x0+4.2..x0+8) south -> north.
    doors: {k: side} with side "N", "S", "W" or "E": a doorway at that level's landing."""
    x1, z1 = x0 + 8.0, z0 + 14.0
    for k, y in enumerate(levels):
        north = k % 2 == 0
        slab(x0, x1, z0 if north else z1 - 3.0, z0 + 3.0 if north else z1, y, "concrete")
        if k + 1 < len(levels):
            y2 = levels[k + 1]
            # (0.38.14, owner: "that gap between ramp and wall is cooked, imagine camping that hole") each flight is
            # its lane's full width, 3.8 m, wall to divider: it left a 10 cm slot down each side, a spy hole onto the
            # flight below
            if north:   # lane A: from the north landing down to the south one
                ramp(((x0 + 1.9), y, z0 + 3.0), ((x0 + 1.9), y2, z1 - 3.0), 3.8, "concrete")
            else:       # lane B: from the south landing down to the north one
                ramp(((x0 + 6.1), y, z1 - 3.0), ((x0 + 6.1), y2, z0 + 3.0), 3.8, "concrete")
    bottom, top = levels[-1] - SLAB_T, levels[0] + 3.2
    box(x0 + 3.8, bottom, z0 + 3.0, x0 + 4.2, top, z1 - 3.0, colour)   # the divider between the lanes
    sides = {"N": [], "S": [], "W": [], "E": []}
    for k, side in doors.items():
        y = levels[k]
        lo, hi = y - bottom, y - bottom + DOOR_H
        north = k % 2 == 0
        if side in "NS":
            sides[side].append((x0 + 2.0 if north else x0 + 6.0, DOOR_W, lo, hi))
        else:
            sides[side].append((z0 + 1.5 if north else z1 - 1.5, DOOR_W, lo, hi))
    h = top - bottom
    wall("x", z0, x0, x1, bottom, h, colour, sides["N"])
    wall("x", z1, x0, x1, bottom, h, colour, sides["S"])
    wall("z", x0, z0, z1, bottom, h, colour, sides["W"])
    wall("z", x1, z0, z1, bottom, h, colour, sides["E"])
    if roof:
        slab(x0, x1, z0, z1, top + SLAB_T, "roof")
    stair_boxes.append((x0, levels[-1] - 0.5, z0, x1, top, z1))
    for k, side in doors.items():
        y, north, d = levels[k], k % 2 == 0, STAIR_DOOR
        cx, cz = x0 + 2.0 if north else x0 + 6.0, z0 + 1.5 if north else z1 - 1.5
        near = {"N": (cx - 1.5, z0 - d, cx + 1.5, z0), "S": (cx - 1.5, z1, cx + 1.5, z1 + d),
                "W": (x0 - d, cz - 1.5, x0, cz + 1.5), "E": (x1, cz - 1.5, x1 + d, cz + 1.5)}[side]
        stair_boxes.append((near[0], y - 0.5, near[1], near[2], y + 2.5, near[3]))


# ---------------------------------------------------------------------------------------------- the shore
# The Landing (v3, Tavish 2026-11-09: "too open, too small, more cover, tall buildings"): a working port, the quay at
# x -30 (60 m of water to the ship). From north to south: the north point (cannery, fuel tanks, lighthouse, the
# cove), the container terminal, the harbor plaza (Harbor Tower, the customs hall), the grain terminal (silos, the
# headhouse and its gallery out to the ship), the shipyard (an unfinished hull on the slipway, the fab shed). Transit
# sheds line the quay so the ship can't see into the port; nothing outdoors runs long and straight.
QUAY = -29.4


def gate(c, w=4.0, h=3.6):
    return (c, w, 0.0, h)


def hall(x0, x1, z0, z1, h, colour="wall", n=(), s=(), w=(), e=(), y=SHORE, roof="roof", floor=None, roof_holes=()):
    room(x0, x1, z0, z1, y, h, colour, n, s, w, e, floor=floor)
    slab(x0, x1, z0, z1, y + h + SLAB_T, roof, holes=roof_holes)
    footprints.append((x0, z0, x1, z1))


def truck(x, z, yaw, colour="container_b"):
    """A lorry (cab and trailer, 2.5 wide, 13 long) heading along yaw."""
    s, c = math.sin(math.radians(yaw)), math.cos(math.radians(yaw))
    obox(x, SHORE + 1.8, z, 2.5, 3.6, 10.0, yaw, colour)
    obox(x + s * 6.4, SHORE + 1.4, z + c * 6.4, 2.5, 2.8, 2.6, yaw, "rust")


def barrier(x, z, yaw, length=4.0, y=SHORE):
    obox(x, y + 0.45, z, 0.7, 0.9, length, yaw, "concrete")


def wagon(x, z, colour="rust"):
    """A freight wagon on the rail line (along z, 14 long)."""
    box(x - 1.5, SHORE, z - 7.0, x + 1.5, SHORE + 3.8, z + 7.0, colour)


def open_container(x, y, z, along, colour, ends, high=1):
    """(0.38.2, owner: "some have one side open some have both some have none") a 6 x 2.4 container you can walk
    into: thin walls and roof (kind ocont_part, drawn by the marker), the doors swung open at one end (ends 1: the
    end towards +x / +z, ends -1: towards -x / -z) or both (ends 2). More containers stacked on its roof if high > 1.
    The marker (not solid, kind ocont2 / ocont1p / ocont1n) tells the art what to draw."""
    L, W, H, t = 6.0, 2.4, 2.6, 0.1
    hx, hz = (L / 2, W / 2) if along == "x" else (W / 2, L / 2)
    box(x - hx, y, z - hz, x + hx, y + H, z + hz, colour, solid=False,
        kind="ocont2" if ends == 2 else ("ocont1p" if ends == 1 else "ocont1n"))
    with kinded("ocont_part"):
        if along == "x":
            box(x - hx, y, z - hz, x + hx, y + H, z - hz + t, colour)
            box(x - hx, y, z + hz - t, x + hx, y + H, z + hz, colour)
            box(x - hx, y + H - t, z - hz + t, x + hx, y + H, z + hz - t, colour)
            if ends != 2:
                ex = x - hx if ends == 1 else x + hx - t
                box(ex, y, z - hz + t, ex + t, y + H - t, z + hz - t, colour)
        else:
            box(x - hx, y, z - hz, x - hx + t, y + H, z + hz, colour)
            box(x + hx - t, y, z - hz, x + hx, y + H, z + hz, colour)
            box(x - hx + t, y + H - t, z - hz, x + hx - t, y + H, z + hz, colour)
            if ends != 2:
                ez = z - hz if ends == 1 else z + hz - t
                box(x - hx + t, y, ez, x + hx - t, y + H - t, ez + t, colour)
        # (0.38.5, owner: "give the open containers doors still that kinda open like real shipping containers") the two
        # leaves at each open end stand swung open 100 degrees, a little out past the sides
        assert along == "x"
        for e in ((-1, 1) if ends == 2 else ((1,) if ends == 1 else (-1,))):
            for sg in (-1, 1):
                th = math.radians(100.0)
                dx, dz = e * math.sin(th), -sg * math.cos(th)
                hx0, hz0 = x + e * hx, z + sg * (hz - 0.05)
                obox(hx0 + dx * 0.6, y + 1.28, hz0 + dz * 0.6, 0.08, 2.5, 1.18, math.degrees(math.atan2(dx, dz)), colour,
                     kind="ocont_door")
    if high > 1:
        container(x, y + H, z, along, colour, high - 1)


def block(x0, z0, cols, rows, heights, k=0):
    """Containers end to end along x (cols x 6 m) and side by side along z (rows x 2.4 m), stacked 1-3 high.
    (0.38.2) A single-high container in the middle row at either end of a run is open at its outer end, half the time:
    a nook to duck into off the gap between runs."""
    cols_c = ("container_a", "container_b", "container_c")
    for i in range(cols):
        for j in range(rows):
            n = k + i * rows + j
            x, z, h = x0 + 3.0 + 6.0 * i, z0 + 1.2 + 2.4 * j, heights[n % len(heights)]
            if j == 1 and h == 1 and cols > 1 and i in (0, cols - 1) and n % 2 == 0:
                open_container(x, SHORE, z, "x", cols_c[n % 3], 1 if i == cols - 1 else -1)
            else:
                container(x, SHORE, z, "x", cols_c[n % 3], h)


WATER_LADDERS_QUAY = (-86.0, -40.0, 22.0, 70.0, 150.0)


def quay():
    # the quay wall, its low parapet (gaps where the ways across start), the map's edges
    with modeled("quay_front", -30.0, 0.0), kinded("quay_wall"):     # (shore art pass 1)
        box(-30.0, -10.0, -HALF, QUAY, SHORE, HALF, "concrete")
    gaps = [(-124.0, 12.0), (2.6, 10.0), (39.0, 3.0), (121.0, 6.0), (163.0, 14.0)]
    gaps += [(crane_line(-29.7), 5.2)]                  # (0.41.0) the fallen crane broke through
    gaps += [(z, 2.0) for z in WATER_LADDERS_QUAY]      # (0.33.6) the ladders up out of the sea
    # the sea's edge (0.33.6, swimming), so nobody swims off the map: a line of buoys (scripts/ocean.gd draws them) that stops
    # people only, where a low sea wall stood until Tavish asked for an ocean (2026-12-29: the wall made it a pool)
    bars.append((HALF - 0.3, 28.0, 0.0, 0.6, 64.0, 2 * HALF, 0.0))
    for z in (-HALF + 0.3, HALF - 0.3):
        bars.append(((QUAY + HALF) / 2, 28.0, z, HALF - QUAY, 64.0, 0.6, 0.0))
    with modeled("quay_front", -30.0, 0.0), kinded("parapet"):
        wall("z", -29.7, -HALF, HALF, SHORE, 0.9, "concrete", [(c, w, 0.0, 0.9) for c, w in gaps], t=0.6)
    with modeled("south_port", -90.0, 110.0), kinded("fence"):
        wall("z", -HALF + 0.5, -HALF, HALF, SHORE, 3.0, "concrete", t=0.6)
        for z in (-HALF + 0.5, HALF - 0.5):
            wall("x", z, -HALF, QUAY, SHORE, 3.0, "concrete", t=0.6)
    # (hitbox sweep, 2026-12-23) the wall went up to y 5.5 only: from a container by it you could jump onto it and off
    # the map. Nothing to see over it, so what goes on up stops people only (as the park's edge), never a shot.
    for x0, z0, x1, z1 in ((-HALF, -HALF, -HALF + 0.8, HALF), (-HALF, -HALF, QUAY, -HALF + 0.8), (-HALF, HALF - 0.8, QUAY, HALF)):
        bars.append(((x0 + x1) / 2, SHORE + 3.0 + 30.0, (z0 + z1) / 2, x1 - x0, 60.0, z1 - z0, 0.0))
    labels.append(("THE LANDING", -110, -2, 1))
    # the rail line inland: stopped freight trains (cover along the spawn side), a level crossing at the road
    with modeled("south_port", -90.0, 110.0), kinded("boxcar"):    # (art pass 4)
        for z0, n in [(-176.0, 4), (-104.0, 3), (-46.0, 2), (14.0, 3), (70.0, 4), (142.0, 2)]:
            for i in range(n):
                wagon(-156.0, z0 + 7.0 + 17.0 * i, ("rust", "container_c", "container_b")[i % 3])
    # the spawn strip (between the fence and the rail): fences across it, gates on alternate sides
    for i, z in enumerate((-112.0, -40.0, 48.0, 128.0)):
        gx = -175.0 if i % 2 else -165.0
        with modeled("south_port", -90.0, 110.0), kinded("fence"):
            wall("x", z, -HALF, -158.0, SHORE, 2.6, "concrete", [(gx, 3.0, 0.0, 2.6)], t=0.4)
        with modeled("south_port", -90.0, 110.0), kinded("woodpile"):
            box(gx + (3.5 if i % 2 else -6.5), SHORE, z + 0.3, gx + (6.5 if i % 2 else -3.5), SHORE + 2.4, z + 3.3, "wood")
    # quay cranes straddling the apron (legs every 40 m) and things parked across it, so the apron along the quay
    # never gives a clear line
    with modeled("quay_front", -30.0, 0.0):
        for z in (-96.0, -16.0, 84.0, 140.0):       # (0.41.0: the one at -56 is down across the water, war_shore())
            with kinded("crane_leg"):
                for x in (-38.5, -31.5):
                    for dz in (-5.0, 5.0):
                        box(x - 0.8, SHORE, z + dz - 0.8, x + 0.8, SHORE + 22.0, z + dz + 0.8, "rust")
            with kinded("crane_head"):
                box(-40.0, SHORE + 22.0, z - 6.0, -30.0, SHORE + 24.0, z + 6.0, "rust")
            with kinded("crane_boom"):
                obox(-14.0, SHORE + 23.0, z, 34.0, 1.2, 1.6, 0, "rust")
            # (0.36.42, model audit) the steelwork drawn round the legs is solid too: the side frames' beams at 8 and
            # 15 m, the top beams across the apron, the machinery house on the head (drawn by the crane, not as boxes)
            with kinded("crane_frame"):
                for x in (-38.5, -31.5):
                    for y in (8.0, 15.0):
                        box(x - 0.25, y - 0.25, z - 4.2, x + 0.25, y + 0.25, z + 4.2, "rust")
                for dz in (-5.0, 5.0):
                    box(-37.7, SHORE + 21.2, z + dz - 0.3, -32.3, SHORE + 22.0, z + dz + 0.3, "rust")
                box(-39.5, SHORE + 24.0, z - 4.5, -32.5, SHORE + 26.6, z + 4.5, "rust")
                box(-32.5, SHORE + 19.5, z + 1.3, -30.3, SHORE + 22.0, z + 3.7, "rust")    # the operator's cab
        for i, z in enumerate((-138.0, -86.0, -66.0, -40.0, 22.0, 70.0, 96.0, 108.0, 134.0, 150.0)):
            x = -37.0 if i % 2 or z in WATER_LADDERS_QUAY else -33.6    # (back from the edge where a sea ladder comes up)
            container(x, SHORE, z, "x", ("container_a", "container_b", "container_c")[i % 3], 1 + i % 2)


CANNERY_PROPS = [
    # (kind, x0, x1, z0, z1, y above the shore, h) (0.36.42, owner: rooms "all have to be built up")
    # the floor: pallets of cans by the gates, a forklift's charging corner, drums
    ("pallets", -127.0, -125.0, -133.4, -131.6, 0.0, 1.5), ("pallets", -103.0, -101.0, -165.4, -163.6, 0.0, 1.5),
    ("pallets", -116.0, -114.0, -165.4, -163.6, 0.0, 1.5), ("drums", -99.2, -96.4, -134.0, -131.0, 0.0, 1.0),
    # the cold store (under the deck, north): racks of boxes
    ("shelves", -139.8, -136.5, -165.85, -165.25, 0.0, 2.1),
    # the locker room (under the deck): lockers on the west wall, benches, a sink counter
    ("files", -141.85, -141.25, -160.0, -156.0, 0.0, 1.9), ("files", -141.85, -141.25, -148.4, -146.6, 0.0, 1.9),
    ("bench", -139.0, -136.0, -158.0, -157.4, 0.0, 0.5), ("bench", -139.0, -136.0, -151.0, -150.4, 0.0, 0.5),
    ("counter", -136.5, -134.45, -146.85, -146.15, 0.0, 0.92),
    # the office deck: the manager's office (north), the clerks' room (south), desks out on the deck
    ("desk", -141.0, -138.5, -165.85, -165.05, 4.5, 0.76), ("files", -141.85, -141.25, -161.0, -157.0, 4.5, 1.3),
    ("sofa", -135.05, -134.15, -163.0, -160.0, 4.5, 0.8),
    ("desk", -141.85, -141.05, -138.5, -136.0, 4.5, 0.76), ("desk", -139.0, -136.5, -130.95, -130.15, 4.5, 0.76),
    ("shelves", -136.0, -134.45, -139.85, -139.25, 4.5, 2.1),
    ("desk", -139.5, -137.0, -148.6, -147.8, 4.5, 0.76), ("files", -141.85, -141.25, -146.0, -142.0, 4.5, 1.3),
    # the north street's sheds: a workbench and racks (west), a store (middle), a tool shed (east)
    ("bench", -149.85, -149.15, -126.0, -122.5, 0.0, 0.9), ("shelves", -137.0, -136.15, -127.5, -124.0, 0.0, 2.1),
    ("drums", -140.0, -138.0, -127.85, -127.05, 0.0, 1.0),
    # (0.38.7, owner: "a little like medical care area near the port") the middle one is the Port Clinic: the waiting
    # room (west: benches, a low table, the reception counter), two treatment bays (east: a bed and a cabinet each)
    ("bench", -115.85, -115.25, -121.4, -118.6, 0.0, 0.5), ("bench", -115.85, -115.25, -115.4, -112.6, 0.0, 0.5),
    ("mess_table", -113.6, -112.4, -120.6, -119.4, 0.0, 0.5), ("counter", -111.5, -108.0, -114.85, -114.15, 0.0, 1.05),
    ("desk", -110.9, -108.7, -113.0, -112.2, 0.0, 0.76),
    ("sick_bed", -101.25, -100.15, -120.6, -118.4, 0.0, 0.7), ("sick_bed", -101.25, -100.15, -115.6, -113.4, 0.0, 0.7),
    ("med_cab", -104.4, -102.6, -112.65, -112.15, 0.0, 1.9),
    ("bench", -69.85, -69.15, -125.0, -121.0, 0.0, 0.9), ("tool_cab", -58.75, -58.15, -118.5, -116.0, 0.0, 1.6),
    ("drums", -64.5, -61.5, -114.95, -114.15, 0.0, 1.0),
]
CANNERY_CHAIRS = [("chair_n", -140.0, -164.8, 4.5), ("chair_n", -138.5, -147.4, 4.5), ("chair_w", -140.9, -137.5, 4.5),
                  ("chair_s", -138.0, -131.6, 4.5)]


# (detail pass, owner 2026-11-22: "yea lets do it") the small buildings of art passes 3b-5 were bare rooms: their
# furniture, drawn by south_port. (kind, x0, x1, z0, z1, y above the shore, h); every piece against a wall, clear of
# the doors, gates, low windows and loot, the middle of each room left open.
SOUTH_PROPS = [
    # the weighbridge office: the clerk's desk, a filing cabinet, shelves of dockets
    ("desk", -151.85, -151.05, -41.5, -39.0, 0.0, 0.76), ("files", -151.85, -151.25, -43.7, -42.3, 0.0, 1.3),
    ("shelves", -151.5, -148.0, -34.75, -34.15, 0.0, 2.1),
    # the rail shed: a tool cabinet and racks on the west wall, drums and crates on the east, the lane between the
    # gates open
    ("tool_cab", -151.85, -151.05, 39.5, 41.5, 0.0, 1.8), ("shelves", -151.85, -151.25, 43.5, 48.5, 0.0, 2.1),
    ("drums", -137.85, -136.65, 50.0, 52.4, 0.0, 1.0), ("crates", -139.5, -137.0, 37.0, 39.0, 0.0, 1.4),
    # the signal box: the lever frame along the north wall, the signalman's desk, shelves
    ("console", -141.5, -138.5, 72.15, 72.85, 0.0, 1.1), ("desk", -149.85, -149.05, 74.0, 76.5, 0.0, 0.76),
    ("shelves", -146.0, -142.0, 83.25, 83.85, 0.0, 2.1),
    # the lane shed: a workbench, racks, drums
    ("bench", -126.0, -123.0, 94.15, 94.85, 0.0, 0.9), ("shelves", -114.75, -114.15, 95.0, 99.0, 0.0, 2.1),
    ("drums", -116.6, -114.4, 100.8, 101.85, 0.0, 1.0),
    # the south street garage: a tool cabinet and a workbench on the east wall, drums
    ("tool_cab", -66.85, -66.15, 127.0, 129.0, 0.0, 1.8), ("bench", -66.85, -66.15, 131.0, 134.0, 0.0, 0.9),
    ("drums", -79.5, -77.0, 134.5, 135.85, 0.0, 1.0),
    # the south edge shed: crates, racks, drums
    ("crates", -89.0, -87.0, 165.0, 167.0, 0.0, 1.4), ("shelves", -95.0, -90.0, 175.25, 175.85, 0.0, 2.1),
    ("drums", -99.5, -97.5, 164.15, 165.4, 0.0, 1.0),
    # the barge office: the manager's desk, files, the counter by the south door, the chart table
    ("desk", -44.85, -44.05, 118.0, 120.5, 0.0, 0.76), ("files", -57.85, -57.25, 115.0, 119.0, 0.0, 1.3),
    ("counter", -56.0, -53.0, 121.15, 121.85, 0.0, 1.0), ("chart_table", -52.0, -50.0, 114.0, 115.2, 0.0, 0.9),
    # the shipyard workshop: a workbench and a tool cabinet on the north wall, racks, drums by the gate
    ("bench", -102.0, -98.8, 106.15, 106.85, 0.0, 0.9), ("tool_cab", -90.5, -88.5, 106.15, 106.85, 0.0, 1.8),
    ("shelves", -103.85, -103.25, 117.0, 121.0, 0.0, 2.1), ("drums", -88.0, -85.5, 122.4, 123.7, 0.0, 1.0),
    # the fab shed: racks of plate on the west wall, drums and crates in the east corners
    ("shelves", -151.85, -151.25, 105.0, 109.5, 0.0, 2.1), ("drums", -122.3, -120.1, 104.3, 105.6, 0.0, 1.0),
    ("crates", -124.0, -121.5, 125.0, 127.5, 0.0, 1.4),
]
SOUTH_CHAIRS = [("chair_w", -150.7, -40.5, 0.0), ("chair_w", -148.7, 75.0, 0.0), ("chair_n", -140.3, 73.2, 0.0),
                ("chair_e", -45.6, 119.0, 0.0)]


# (ship detail pass, owner 2026-11-22: "ramps without railings ... there needs to be more noise in that boat") a rail
# down every open side of the ship's ramps, 1 m over the slope, as the companionways have had since 0.36.29:
# (x, y at the top end, z there, y at the low end, z there). All the ship's ramps run along z.
def _ship_rails():
    rails = [(32.97, PIER, 8.0, HULL_A, 23.0),                                   # the pier platform's ramp (hold)
             (44.12, HULL_A, 96.0, BARGE, SZ1 - 0.6), (51.88, HULL_A, 96.0, BARGE, SZ1 - 0.6),   # the stern ramp
             (33.37, 0.0, 96.5, HULL_A, 104.5),                                   # the stern workshop's stair
             (34.28, DECK, -80.0, FORECASTLE, -93.5),                            # up to the forecastle
             (31.32, DECK, -36.0, DRILL, -14.0), (34.68, DECK, -36.0, DRILL, -14.0),   # up to the drill floor
             (61.32, DECK, 36.0, DRILL, 14.0), (64.68, DECK, 36.0, DRILL, 14.0),
             (51.92, LAB2, -42.0, LAB1, -27.0), (55.08, LAB2, -42.0, LAB1, -27.0),    # Site Zero's inner ramp
             (34.38, LAB1, 10.0, LAB2, 25.0)]                                    # the dock's freight ramp
    for z in BOAT_DOORS:     # the hull doors' ramps (0.40.55, owner: "a railing on the actual floor ... going out and
        dz = 1 if z < 0 else -1      # not connecting to the ramp": the first 5.5 m had a level guard; now one rail, foot to top)
        rails.append((63.13, BOAT, z + 2.5 * dz, HULL_A, z + 17.5 * dz))
    return rails


# The stern workshop's gallery, bridge and paint store roof (y 0): the open edges, (x, z) to (x, z). Open at the ladders
# and where the walkways meet.
STERN_EDGES = [(36.94, 81.15, 36.94, 83.9), (36.94, 85.1, 36.94, 87.26), (36.94, 87.26, 53.8, 87.26),
               (36.94, 89.74, 36.94, 96.44), (33.37, 96.44, 36.94, 96.44), (36.94, 89.74, 51.46, 89.74),
               (51.46, 89.74, 51.46, 95.14), (51.46, 95.14, 55.46, 95.14), (55.46, 95.14, 55.46, 102.94),
               (55.46, 102.94, 59.4, 102.94), (60.6, 102.94, 65.7, 102.94), (53.86, 92.66, 65.7, 92.66),
               (53.86, 90.1, 53.86, 92.66)]


def _open_stair_rails():
    """(0.40.58, owner: yes to rails on the last open stairs) The gangway, the customs hall's stair and the cannery's
    office stair, with the floor edges beside them: (from, to), each (x, y of the floor, z). The indoor stairs are only
    2.6 m wide: their rails stand just outside the steps, or the AI can't use the stairs (they keep 0.75 m clear)."""
    up = SHORE + 4.5            # the customs hall's upper floor and the cannery's office deck
    rails = [((xa, 0.0, za), (xb, 0.0, zb)) for xa, za, xb, zb in STERN_EDGES]
    for s in (-1, 1):           # the gangway, then across to the gap in the ship's own rail
        rails += [((20.0, PIER, 1.69 * s), (SX0, DECK, 1.69 * s)), ((SX0, DECK, 1.69 * s), (SX0, DECK, 2.0 * s))]
    # (0.40.96) the headhouse's fire stairs
    rails += [((-37.74, 8.0, 46.0), (-37.74, SHORE, 57.0)), ((-35.46, 8.0, 46.0), (-35.46, SHORE, 57.0)),
              ((-35.46, 8.0, 42.0), (-35.46, 8.0, 46.0)), ((-37.85, 8.0, 42.06), (-35.46, 8.0, 42.06))]
    # the customs hall: the stair's open side (the hall's wall is on the other), and the edges of the hole over it
    rails += [((-73.0, SHORE, -10.44), (-57.0, up, -10.44)), ((-66.56, up, -10.44), (-57.0, up, -10.44)),
              ((-66.56, up, -13.85), (-66.56, up, -10.44))]
    # the cannery: both sides of the stair, its top landing, and the hole's edges. The west side stops half a metre
    # short of the top: that's the way off the landing.
    west = up - 4.5 * 0.5 / 16.0
    rails += [((-130.13, SHORE, -138.0), (-130.13, up, -154.0)), ((-130.13, up, -154.0), (-130.13, up, -156.0)),
              ((-132.87, SHORE, -138.0), (-132.87, west, -153.5)), ((-133.06, up, -153.5), (-132.87, up, -153.5)),
              ((-133.06, up, -139.94), (-133.06, up, -153.5)), ((-133.06, up, -139.94), (-130.13, up, -139.94))]
    return rails


def ship_rails():
    with modeled("south_port", -90.0, 110.0), kinded("ramp_rail"):
        for x, ya, za, yb, zb in _ship_rails():
            ramp((x, ya + 1.0, za), (x, yb + 1.0, zb), 0.12, "rust", t=1.0)
        # (0.40.55) the landings' own edges, in the same bars, so they join the stairs' rails: (x0, x1, y, z)
        edges = [(SX0 + 0.25, 32.97, PIER, 8.0 - 0.06)]                         # the pier platform beside its ramp
        for z in BOAT_DOORS:
            dz = 1 if z < 0 else -1
            edges += [(63.13, SX1 - 0.25, BOAT, z + 2.5 * dz), (60.25, SX1 - 0.25, BOAT, z - 2.5 * dz)]
        for x0, x1, y, z in edges:
            ramp((x0, y + 1.0, z), (x1, y + 1.0, z), 0.12, "rust", t=1.0)
        for (ax, ay, az), (bx, by, bz) in _open_stair_rails():
            ramp((ax, ay + 1.0, az), (bx, by + 1.0, bz), 0.12, "rust", t=1.0)


def south_props():
    with modeled("south_port", -90.0, 110.0):
        for kind, x0, x1, z0, z1, y, h in SOUTH_PROPS:
            box(x0, SHORE + y, z0, x1, SHORE + y + h, z1, "metal" if kind in ("drums", "tool_cab") else "wood", kind=kind)
        for kind, x, z, y in SOUTH_CHAIRS:
            box(x, SHORE + y, z, x + 0.55, SHORE + y + 0.9, z + 0.55, "wood", kind=kind)


LH_TOP = SHORE + 28.0     # (0.38.5) the lighthouse's watch room floor


def octagon_walls(cx, cz, r, y0, h, t, colour, kind, skip=(), gaps=None):
    """Eight wall panels round (cx, cz), r to the outside of the flats, panel k facing k * 45 degrees (k 2: south, +z),
    the panels in `skip` left out. Each panel is a little wider than its flat, so the corners close.
    gaps: {k: [(width, bottom, top), ...]}: doors and windows in the middle of that panel, bottom up, heights above y0."""
    w = 2.0 * r * math.tan(math.radians(22.5)) + 0.04
    for k in range(8):
        if k in skip:
            continue
        a, yaw = math.radians(k * 45.0), 90.0 - k * 45.0
        px, pz = cx + math.cos(a) * (r - t / 2), cz + math.sin(a) * (r - t / 2)
        holes = (gaps or {}).get(k, [])
        if not holes:
            obox(px, y0 + h / 2, pz, w, h, t, yaw, colour, kind=kind)
            continue
        gw = max(g[0] for g in holes)
        tx, tz = math.cos(math.radians(yaw)), -math.sin(math.radians(yaw))      # (along the panel)
        for side in (-1, 1):
            off = side * (w + gw) / 4
            obox(px + tx * off, y0 + h / 2, pz + tz * off, (w - gw) / 2, h, t, yaw, colour, kind=kind)
        y = 0.0
        for _, lo, hi in sorted(holes, key=lambda g: g[1]) + [(0, h, h)]:
            if lo - y > 0.01:
                obox(px, y0 + (y + lo) / 2, pz, gw, lo - y, t, yaw, colour, kind=kind)
            y = hi


def octagon_floor(cx, cz, ap, top, only=None, holes=(), kind=None):
    """A floor filling an octagon room (`ap`: the middle to the inside of its flats), cut to the rectangle `only` and round
    the `holes` (x0, x1, z0, z1, from the middle). Its slanted sides are strips that end inside the walls."""
    ox0, ox1, oz0, oz1 = only or (-ap, ap, -ap, ap)
    b = ap * math.tan(math.radians(22.5))
    n = math.ceil((ap - b) / 0.4)
    edges = {b + (ap - b) * i / n for i in range(n + 1)}
    zs = sorted({round(v, 3) for v in edges | {-v for v in edges} | {oz0, oz1} | {v for h in holes for v in h[2:]}
                 if oz0 - 0.001 <= v <= oz1 + 0.001})
    for z0, z1 in zip(zs, zs[1:]):
        near = 0.0 if z0 < 0.0 < z1 else min(abs(z0), abs(z1))
        half = min(ap, ap * math.sqrt(2.0) - near)
        x, end = max(ox0, -half), min(ox1, half)
        for h in sorted(h for h in holes if h[2] < (z0 + z1) / 2 < h[3]):
            if h[0] > x:
                box(cx + x, top - SLAB_T, cz + z0, cx + min(h[0], end), top, cz + z1, "concrete", kind=kind)
            x = max(x, h[1])
        if end > x:
            box(cx + x, top - SLAB_T, cz + z0, cx + end, top, cz + z1, "concrete", kind=kind)


def octagon_disc(cx, cz, r, top, t, colour, kind):
    """A solid octagon r across the flats (four crossed boxes, like the fuel tanks)."""
    for yaw in (0, 45, 90, 135):
        obox(cx, top - t / 2, cz, 2 * r, t, 2 * r * math.tan(math.radians(22.5)), yaw, colour, kind=kind)


LH_ROOM = 7.0      # one lighthouse room to the next
LH_X, LH_Z = -60.0, -162.5


def lighthouse(lx, lz):
    """(the map design pass, Tavish 2026-12-24: "it's just one big ass ladder right now") Five rooms, 7 m apart, in an
    eight-sided tower 12 m across the flats, stepping in to 11 m at the balcony 14 m up. The stairs wind up round the walls,
    three flights a room, each room's on from where the last one's ended; the shaft down the middle (the lamp's weights hung
    in it) is cover on every floor. Ways in: the south door, the keeper's house on the west side, and the house's roof with a
    ladder up to the balcony. The watch room on top is still the sniper's."""
    LM, LH = SHORE + 2 * LH_ROOM, LH_TOP
    R1, R2, RB, RG, T = 6.0, 5.6, 7.0, 6.9, 0.3
    A1, A2 = R1 - T, R2 - T                                   # (the middle to the inside of the walls)
    B1, B2 = (v * math.tan(math.radians(22.5)) for v in (A1, A2))      # (half a flat's length inside)
    W = 2.5                                                   # the stairs' width
    # The AI's floor is worked out in patches, and a patch that winds up over itself is lost (the whole stairs with it). Wide
    # landings between narrower flights end a patch at each turn. After changing any of these four, see that the smoke
    # test still walks to the top.
    TURN, OPEN, BACK = 1.1, 2.0, 0.7      # a landing's step in, the parapet's gap at the top step, a next flight's later start
    door_gap = (DOOR_W, 0.0, DOOR_H)
    slit = lambda room: (0.9, room * LH_ROOM + 1.0, room * LH_ROOM + 1.9)     # noqa: E731
    step = LH_ROOM / 3
    with kinded("lh"):
        octagon_walls(lx, lz, R1, SHORE, LM - SHORE, T, "wall", "lh",
                      gaps={2: [door_gap], 4: [door_gap], 3: [slit(1)], 7: [slit(1)]})
        octagon_walls(lx, lz, R2, LM, LH - LM, T, "wall", "lh",
                      gaps={4: [door_gap], 1: [slit(0)], 5: [slit(0)], 3: [slit(1)], 7: [slit(1)]})
        # the balcony: the step in the tower, with a gap in its rail where the ladder comes up
        octagon_walls(lx, lz, RB, LM - 0.3, 0.3, RB - R2 + T, "wall", "lh_ledge")
        octagon_walls(lx, lz, RB, LM, 1.1, 0.12, "metal", "lh_rail", gaps={4: [(1.2, 0.0, 1.1)]})

        def flight(side, y, a, b, w, end=None, start=None):
            """One flight up clockwise along the wall on `side`."""
            m, e, f = a - w / 2, end or b, start or b
            p, q = {"N": ((-f, -m), (e, -m)), "E": ((m, -f), (m, e)), "S": ((f, m), (-e, m)), "W": ((-m, f), (-m, -e))}[side]
            with kinded("lh_stair"):
                ramp((lx + p[0], y, lz + p[1]), (lx + q[0], y + step, lz + q[1]), w, "concrete")

        def corner(side, y, a, b):
            """The landing in the corner where the flight on `side` ends."""
            octagon_floor(lx, lz, a, y, {"N": (b, a, -a, -b), "E": (b, a, b, a), "S": (-a, -b, b, a), "W": (-a, -b, -a, -b)}[side],
                          kind="lh_floor")
            # (a step further in at the turn: the AI keeps 0.75 m from the edge)
            sx, sz = {"N": (1, -1), "E": (1, 1), "S": (-1, 1), "W": (-1, -1)}[side]
            box(lx + sx * (b - TURN), y - SLAB_T, lz + sz * (b - TURN), lx + sx * b, y, lz + sz * b, "concrete", kind="lh_floor")

        # up from the ground: north, east, south, and so on round
        y = SHORE
        for sides, a, b, w in (("NES", A1, B1, W), ("WNE", A1, B1, W), ("SWN", A2, B2, W), ("ESW", A2, B2, W)):
            for i, side in enumerate(sides):
                if sides == "WNE" and side == "E":       # (in under the narrower tower; the wall is thicker behind it)
                    flight(side, y, A2, B1, W, end=B2)
                    box(lx + A2, SHORE + LH_ROOM, lz - B1, lx + A1, LM - 0.3, lz + B1, "concrete", kind="lh")
                else:
                    flight(side, y, a, b, w, start=b - (0.0 if i or y == SHORE else BACK))
                y += step
                if i < 2:
                    corner(side, y, a, b)
        # the floors, each with the stairs' hole and a parapet along it (stopping short of the top step: room to turn)
        for top, a, hole, end in (
                (SHORE + LH_ROOM, A1, (-B1, A1, A1 - W, A1), "x0"), (LM, A2, (A2 - W, A2, -A2, B2), "z1"),
                (LM + LH_ROOM, A2, (-A2, B2, -A2, -A2 + W), "x1"), (LH, A2, (-A2, -A2 + W, -B2, A2), "z0")):
            octagon_floor(lx, lz, a, top, holes=[hole], kind="lh_floor")
            x0, x1, z0, z1 = hole
            far = lambda at: a * math.sqrt(2.0) - abs(at)       # (where a line at `at` meets the slanted wall)  # noqa: E731,B023
            if end[0] == "x":
                at = z0 if z0 > 0 else z1
                p0, p1 = (x0 + OPEN, far(at)) if end == "x0" else (-far(at), x1 - OPEN)
                box(lx + p0, top, lz + at - 0.1, lx + p1, top + 1.0, lz + at + 0.1, "concrete", kind="lh_parapet")
            else:
                at = x0 if x0 > 0 else x1
                p0, p1 = (z0 + OPEN, far(at)) if end == "z0" else (-far(at), z1 - OPEN)
                box(lx + at - 0.1, top, lz + p0, lx + at + 0.1, top + 1.0, lz + p1, "concrete", kind="lh_parapet")
        box(lx - 0.6, SHORE, lz - 0.6, lx + 0.6, LM, lz + 0.6, "concrete", kind="lh_shaft")
        box(lx - 0.35, LM, lz - 0.35, lx + 0.35, LH - SLAB_T, lz + 0.35, "concrete", kind="lh_shaft")
        # the watch room: a low wall, open from 1.0 to 2.3 (you shoot through it), a band over it, posts at the corners;
        # the way onto the gallery on the south flat
        octagon_walls(lx, lz, RG, LH - SLAB_T, SLAB_T, RG - R2 + 0.3, "concrete", "lh_gallery")
        octagon_walls(lx, lz, RG, LH, 1.1, 0.12, "metal", "lh_rail")
        octagon_walls(lx, lz, R2, LH, 1.0, 0.2, "wall", "lh_watch", skip=(2,))
        octagon_walls(lx, lz, R2, LH + 2.3, 0.7, 0.2, "wall", "lh_watch")
        for k in range(8):
            c = math.radians(k * 45.0 + 22.5)
            rc = R2 / math.cos(math.radians(22.5)) - 0.15
            obox(lx + math.cos(c) * rc, LH + 1.65, lz + math.sin(c) * rc, 0.25, 1.3, 0.25, 90.0 - k * 45.0 - 22.5, "wall",
                 kind="lh_watch")
        octagon_disc(lx, lz, R2, LH + 3.0 + SLAB_T, SLAB_T, "concrete", "lh_roof")
        box(lx - 1.1, LH + 3.0 + SLAB_T, lz - 1.1, lx + 1.1, LH + 6.0, lz + 1.1, "metal", kind="lantern")
    # the keeper's house, its roof the second way up
    hx0, hx1, hz0, hz1 = lx - R1 - 8.0, lx - R1, lz - 3.0, lz + 2.5
    with kinded("keeper"):
        room(hx0, hx1, hz0, hz1, SHORE, 3.0, "wall", w=[door(lz)], e=[door(lz)], n=[window(hx0 + 4.0)], s=[window(hx0 + 5.5)],
             roof="roof")
    top = SHORE + 3.0 + SLAB_T
    ladder(hx0 + 1.5, SHORE, hz1 + 0.4, 0, top - SHORE, "Lighthouse", drop=0.25)
    ladder(lx - RB - 0.4, top, lz, -90, LM - top, "Lighthouse")
    # what's in the rooms: (kind, x0, x1, z0, z1 from the middle, floor, height)
    for kind, x0, x1, z0, z1, f, h in LIGHTHOUSE_PROPS:
        y0 = SHORE + f * LH_ROOM
        box(lx + x0, y0, lz + z0, lx + x1, y0 + h, lz + z1, "metal" if kind in ("drums", "tool_cab") else "wood", kind=kind)
    add_loot("Lighthouse", "safe", lx - 0.35, SHORE + 3 * LH_ROOM, lz + A2 - 0.45, 180.0)


LIGHTHOUSE_PROPS = [
    ("drums", 4.4, 5.6, -1.6, 0.8, 0, 1.0), ("crates", 2.9, 4.2, 2.7, 3.8, 0, 1.3),          # the oil store
    ("sick_bed", -1.8, 0.4, -5.65, -4.65, 1, 0.6), ("counter", 4.5, 5.15, -1.6, 1.4, 1, 0.92),  # bunk and kitchen
    ("radio", -1.7, 1.1, -5.15, -4.45, 2, 0.8),                                              # the radio room
    ("shelves", -5.15, -4.5, -1.2, 1.4, 3, 2.1), ("tool_cab", 1.0, 1.7, 4.5, 5.15, 3, 1.2),   # the service room
    ("sick_bed", -13.7, -11.5, -2.8, -1.8, 0, 0.6), ("counter", -10.5, -8.5, 1.65, 2.3, 0, 0.92),   # the keeper's house
    ("desk", -8.7, -6.9, -2.8, -2.1, 0, 0.76),
]


def north_point():
    """The north point (shore art pass 3a: model `north_point`): rocks, the lighthouse, the cove, the cannery, the
    fuel depot, the sheds on the north street."""
    with modeled("north_point", -110.0, -145.0):
        _north_point()
    labels.append(("LIGHTHOUSE", LH_X, LH_Z - 8.0, 0))
    labels.append(("CANNERY", -119, -170, 0))
    labels.append(("FUEL DEPOT", -80, -124, 0))
    extracts.append(("Cove", "COVE", -40.0, SHORE, -170.0))
    player_spawns.append((-172.0, SHORE, -150.0))


def _north_point():
    # rocks along the north shore, the lighthouse (a perch) by the cove
    with kinded("rock"):
        for x, z, sx, sz, h, yaw in [(-52, -150, 8, 6, 3.0, 20), (-70, -172, 10, 7, 2.2, -15), (-45, -136, 6, 5, 2.0, 40),
                                     (-84, -168, 7, 9, 3.5, 10), (-36, -158, 5, 4, 1.6, 0), (-120, -174, 9, 5, 2.8, 30),
                                     (-150, -170, 6, 5, 2.4, 15)]:
            obox(x, SHORE + h / 2 - 0.3, z, sx, h + 0.6, sz, yaw, "rock")
    lighthouse(LH_X, LH_Z)
    perches.append((LH_X + 1.2, LH_TOP, LH_Z, 1, 0))
    # (0.33.2, owner: extracts too easy to camp) the cove is a nook in the rocks: tall outcrops round it, the ways in
    # bent so nobody sees the zone from far off
    with kinded("rock"):
        for x, z, sx, sz, h, yaw in [(-47.0, -170.0, 3.0, 9.0, 3.6, 5), (-41.0, -163.0, 8.0, 3.0, 3.4, -8),
                                     (-33.5, -166.0, 3.0, 5.0, 3.2, 20), (-50.4, -160.0, 5.0, 4.0, 3.0, 30),
                                     (-36.0, -152.0, 4.0, 3.0, 2.6, -15)]:
            obox(x, SHORE + h / 2 - 0.3, z, sx, h + 0.6, sz, yaw, "rock")
    # the cannery: a tall hall, machine rows, an office deck along the west end (a ramp up)
    cx0, cx1, cz0, cz1 = -142.0, -96.0, -166.0, -130.0
    deck = SHORE + 4.5
    with kinded("cannery"):
        # (0.39.8, tester: windows "badly placed"; owner: "you're an architect") a row of high factory windows down
        # each long side, between the gates (the two by the office deck light its offices); the hall had only one
        # window at each end
        hi_win = [window(x, 3.0, 5.6, 7.0) for x in (-136.0, -128.0, -112.0, -103.0)]
        lo_win = [window(x, 3.0, 5.6, 7.0) for x in (-139.0, -126.0, -117.0, -100.0)]
        hall(cx0, cx1, cz0, cz1, 10.0, "wall", n=[gate(-120.0)] + hi_win, s=[gate(-134.0), gate(-108.0)] + lo_win,
             w=[door(-150.0), window(-135.0, 3.0, 5.6, 7.0)], e=[gate(-140.0), door(-156.0), window(-148.0, 3.0, 5.6, 7.0)])
        slab(cx0, cx0 + 12.0, cz0, cz1, deck, "concrete", holes=[(cx0 + 12.0 - 3.0, cx0 + 12.0, cz0 + 10.0, cz0 + 26.0)])
        ramp((cx0 + 10.5, SHORE, cz0 + 28.0), (cx0 + 10.5, deck, cz0 + 12.0), 2.6, "concrete")
        # (0.40.58) its top landing: the stair stopped 2 m short of the deck, you had to step off it sideways
        slab(cx0 + 9.0, cx0 + 12.0, cz0 + 10.0, cz0 + 12.0, deck, "concrete")
        wall("z", cx0 + 12.0, cz0, cz0 + 10.0, deck, 1.1, "wall")
        wall("z", cx0 + 12.0, cz0 + 26.0, cz1, deck, 1.1, "wall")
        for z in (-162.0, -146.0):               # rooms under the office deck
            wall("x", z, cx0, cx0 + 8.0, SHORE, 4.25, "wall", [door(cx0 + 4.0)])
        # (0.36.42) the rooms under the deck closed on the east: the cold store (north), the locker room
        wall("z", cx0 + 8.0, cz0, -146.0, SHORE, 4.25, "wall", [door(-164.0), door(-154.0)])
        # (0.36.42) offices on the deck: the manager's (north end), the clerks' (south end), glazed onto the hall
        wall("x", -156.0, cx0, cx0 + 8.0, deck, 3.0, "wall", [door(-136.0)])
        wall("z", cx0 + 8.0, cz0, -156.0, deck, 3.0, "wall", [window(-161.0, 3.0, 1.0, 2.2)])
        wall("x", -140.0, cx0, cx0 + 8.0, deck, 3.0, "wall", [door(-138.0)])
        wall("z", cx0 + 8.0, -140.0, cz1, deck, 3.0, "wall", [window(-135.0, 3.0, 1.0, 2.2)])
        slab(cx0, cx0 + 8.0, cz0, -156.0, deck + 3.0, "concrete")
        slab(cx0, cx0 + 8.0, -140.0, cz1, deck + 3.0, "concrete")
    with kinded("canline"):
        for z in (-160.0, -150.0, -140.0):       # the machine rows (cover)
            box(-124.0, SHORE, z - 1.0, -112.0, SHORE + 1.8, z + 1.0, "metal")
    with kinded("cooker"):
        for z in (-160.0, -150.0, -140.0):
            box(-108.0, SHORE, z + 2.0, -100.0, SHORE + 2.4, z + 4.0, "metal")
    # (0.36.42, owner: roof access where it makes sense) a ladder up the cannery's east end, beside the gate
    ladder(cx1 + 0.4, SHORE, -134.0, 90, 10.0 + SLAB_T, "CanneryRoof")
    add_loot("Depot", "crate", -140.8, SHORE, -164.9)   # (0.35.16: out of the doorway, the AI couldn't get in)
    add_loot("Offices", "locker", -140.5, deck, -152.0, 90)
    add_loot("Offices", "crate", -135.2, deck, -132.5)     # (0.36.42: in the clerks' office, was out on the deck)
    add_loot("Workshop", "crate", -104.0, SHORE, -133.0, table="crate")
    # the fuel depot: three big tanks behind a low bund wall (0.36.42: each a regular octagon 9 m across the flats,
    # four crossed 9 x 3.73 boxes, so the round tank drawn over it fits; it was one 9 m square turned 45 degrees)
    with kinded("tank"):
        for x, z in [(-86.0, -150.0), (-86.0, -136.0), (-74.0, -143.0)]:
            for yaw in (0, 45, 90, 135):
                obox(x, SHORE + 5.0, z, 9.0, 10.0, 9.0 * math.tan(math.radians(22.5)), yaw, "rust")
    with kinded("bund"):
        room(-94.0, -66.0, -158.0, -128.0, SHORE, 1.0, "concrete", s=[(-80.0, 4.0, 0.0, 1.0)], w=[(-143.0, 4.0, 0.0, 1.0)])
    for kind, x0, x1, z0, z1, y, h in CANNERY_PROPS:
        box(x0, SHORE + y, z0, x1, SHORE + y + h, z1, "metal" if kind in ("drums", "tool_cab") else "wood", kind=kind)
    for kind, x, z, y in CANNERY_CHAIRS:
        box(x, SHORE + y, z, x + 0.55, SHORE + y + 0.9, z + 0.55, "wood", kind=kind)


def terminal():
    """The container terminal: staggered rows of stacks (1-3 high) and single boxes across the aisles, so every
    line through it bends. A gantry crane over it."""
    with modeled("harbor_plaza", -100.0, -40.0):     # (shore art pass 2)
        _terminal()
    labels.append(("CONTAINER TERMINAL", -105, -116, 0))
    for x, z in [(-130.0, -99.0), (-104.0, -71.0), (-80.0, -85.0), (-140.0, -57.0)]:
        add_loot("Depot", "crate", x, SHORE, z, table="field" if x < -120 else "crate")
    player_spawns.append((-172.0, SHORE, -48.0))


def _terminal():
    hs = [2, 3, 2, 1, 3, 2, 2, 3, 1, 2, 3, 2]
    rows = [-110.0, -96.0, -82.0, -68.0, -54.0]
    for r, z0 in enumerate(rows):
        runs = [(-142.0, 4), (-112.0, 4), (-82.0, 2)] if r % 2 == 0 else [(-128.0, 4), (-98.0, 4), (-146.0, 1)]
        for k, (x0, cols) in enumerate(runs):
            block(x0, z0, cols, 3, hs, k=r * 7 + k * 3)
    # loose containers in the aisles (owner, 0.38.6: "some containers block your movement by just cutting off a whole
    # lane ... place them sideways"; "one shipping container in the middle with two open sides ... make it more
    # natural"; "its just one container sitting there. dont be afraid to add cover"): each spot is a little work area
    # set against one row's side, along the aisle: the container being worked (open at one end with crates set out by
    # its doors, open both ends, a pair, or shut and two high), a second container end to end with it 1.5 m off, drums
    # in the gap between them, crates and drums along their aisle side. The aisle keeps 3 m to go by (the pair, 1.4 m).
    cols = ("container_b", "container_c", "container_a")
    for i, (x, zc, side, what, nb, nh) in enumerate([
            (-122.0, -99.4, -1, "open", -1, 1), (-88.0, -99.4, 1, "stack", 1, 1), (-108.0, -85.4, -1, "pair", -1, 2),
            (-125.0, -71.4, 1, "open", 1, 2), (-76.0, -71.4, -1, "stack", 0, 0), (-124.0, -57.4, 1, "through", -1, 1),
            (-92.0, -57.4, -1, "stack", 1, 2)]):
        z = zc + side * (3.4 - 1.2 - 0.15)
        colour = cols[i % 3]
        e = -nb if nb else (1 if i % 2 else -1)        # an open end faces away from the second container
        if what == "stack":
            container(x, SHORE, z, "x", colour, 2)
        elif what == "pair":
            container(x, SHORE, z, "x", colour, 1)
            open_container(x + 0.8, SHORE, z - side * 2.8, "x", cols[(i + 1) % 3], e)    # (its doors clear the other)
        else:
            open_container(x, SHORE, z, "x", colour, 2 if what == "through" else e)
        if what in ("open", "pair"):        # crates set out by the open doors
            ox = (x + 0.8 if what == "pair" else x) + e * 5.0
            oz = z - side * (2.8 if what == "pair" else 0.0) - side * 1.0
            box(ox - 0.6, SHORE, oz - 0.6, ox + 0.6, SHORE + 1.4, oz + 0.6, "wood", kind="crates")
            box(ox + e * 1.5 - 0.6, SHORE, oz + side * 0.6 - 0.5, ox + e * 1.5 + 0.6, SHORE + 0.8, oz + side * 0.6 + 0.5,
                "wood", kind="crates")
        if nb:                              # the second container, end to end, drums in the gap
            container(x + nb * 7.5, SHORE, z, "x", cols[(i + 2) % 3], nh)
            gx = x + nb * 3.75
            box(gx - 0.7, SHORE, z - 0.7, gx + 0.7, SHORE + 1.0, z + 0.7, "metal", kind="drums")
        # along the aisle side (from the containers' face out 1.2 m; the pair already fills that): a crate stack by the
        # main container, a row of drums by the second one (or past the main one's far end)
        if what != "pair":
            f0, f1 = sorted((zc + side * 0.85, zc - side * 0.35))
            box(x - 1.0, SHORE, f0, x + 1.0, SHORE + 1.4, f1, "wood", kind="crates")
            dx = x + nb * 7.5 if nb else x + 4.6 * (1 if e < 0 else -1)
            g0, g1 = sorted((zc + side * 0.85, zc + side * 0.05))
            box(dx - 1.4, SHORE, g0, dx + 1.4, SHORE + 1.0, g1, "metal", kind="drums")
    with kinded("gantry"):
        for x in (-148.0, -64.0):                      # the gantry crane
            for z in (-99.0, -75.0):
                box(x - 0.8, SHORE, z - 0.8, x + 0.8, SHORE + 24.0, z + 0.8, "rust")
            box(x - 1.0, SHORE + 24.0, -100.0, x + 1.0, SHORE + 26.0, -74.0, "rust")
        box(-148.8, SHORE + 26.0, -100.0, -63.2, SHORE + 28.0, -97.0, "rust")
        box(-148.8, SHORE + 26.0, -77.0, -63.2, SHORE + 28.0, -74.0, "rust")
        # the trolley rides between the girders (0.35.32: it was a container-blue box hanging in the air under them)
        box(-112.0, SHORE + 25.0, -97.0, -104.0, SHORE + 28.0, -77.0, "rust")


# Harbor Tower's rooms (0.36.40, owner: "super intricate in the interior ... they all have to be built up"). Same plan
# every floor: NW and NE rooms on the quay side, the corridor, SW and SE rooms on the plaza side. Stairwell A's door
# opens into the NW room on floors 0, 2, 4 and the corridor on 1, 3, 5; stairwell B's into the SE room on 0, 2, 4 and
# the NE room on 1, 3, 5. (kind, x0, x1, z0, z1, floor, height); chairs are (kind, x, z, floor), 0.55 m square.
PLAZA_PROPS = [
    # GROUND: the post room / stores (NW), goods-in and security (NE), the lobby (SW, the front door), the guard room (SE)
    ("shelves", -118.9, -118.2, -28.6, -23.4, 0, 2.1), ("shelves", -115.4, -114.7, -28.6, -23.4, 0, 2.1),
    ("shelves", -108.85, -108.15, -24.4, -21.0, 0, 2.1), ("crates", -123.6, -122.2, -23.0, -21.6, 0, 1.4),
    ("console", -106.5, -104.0, -29.85, -29.05, 0, 0.85), ("desk", -103.1, -100.9, -29.85, -29.05, 0, 0.76),
    ("crates", -94.5, -92.4, -28.0, -26.0, 0, 1.4), ("crates", -94.0, -92.4, -23.5, -21.6, 0, 1.4),
    ("files", -107.85, -107.25, -24.4, -21.2, 0, 1.9),
    ("counter", -112.0, -107.5, -13.0, -12.3, 0, 1.05), ("sofa", -123.85, -122.95, -14.4, -11.0, 0, 0.8),
    ("mess_table", -122.4, -121.3, -13.3, -12.1, 0, 0.5),
    ("console", -98.4, -94.5, -14.85, -14.05, 0, 0.85), ("sofa", -103.4, -101.4, -11.05, -10.15, 0, 0.8),
    # FLOOR 1, the port authority: the open office (NW), the harbourmaster (NE), the break room (SW), washroom (SE)
    ("desk", -122.0, -120.0, -27.4, -26.6, 1, 0.76), ("desk", -117.5, -115.5, -27.4, -26.6, 1, 0.76),
    ("desk", -113.0, -111.0, -27.4, -26.6, 1, 0.76), ("desk", -122.0, -120.0, -23.6, -22.8, 1, 0.76),
    ("desk", -117.5, -115.5, -23.6, -22.8, 1, 0.76), ("desk", -113.0, -111.0, -23.6, -22.8, 1, 0.76),
    ("files", -108.75, -108.15, -24.4, -21.2, 1, 1.3),
    ("desk", -101.5, -99.0, -27.0, -26.2, 1, 0.76), ("shelves", -100.5, -97.2, -29.85, -29.25, 1, 2.1),
    ("sofa", -107.85, -106.95, -24.3, -21.3, 1, 0.8), ("mess_table", -105.6, -104.4, -23.4, -22.2, 1, 0.5),
    ("counter", -123.6, -118.0, -14.85, -14.15, 1, 0.92), ("fridge", -117.6, -116.3, -14.85, -14.05, 1, 2.0),
    ("mess_table", -122.0, -119.6, -12.6, -11.6, 1, 0.78), ("mess_table", -110.4, -108.0, -12.6, -11.6, 1, 0.78),
    # FLOOR 2, records: the archive (NW), the records office (NE), the print room (SW), washroom (SE)
    ("shelves", -120.0, -119.3, -28.8, -23.6, 2, 2.1), ("shelves", -116.5, -115.8, -28.8, -23.6, 2, 2.1),
    ("shelves", -113.0, -112.3, -28.8, -23.6, 2, 2.1), ("desk", -111.2, -108.9, -29.85, -29.05, 2, 0.76),
    ("files", -108.75, -108.15, -24.4, -21.2, 2, 1.3),
    ("desk", -106.0, -103.6, -27.4, -26.6, 2, 0.76), ("desk", -101.0, -98.6, -27.4, -26.6, 2, 0.76),
    ("files", -92.75, -92.15, -28.6, -23.0, 2, 1.3), ("crates", -106.5, -105.0, -22.6, -21.2, 2, 1.4),
    ("bench", -112.4, -109.0, -10.95, -10.15, 2, 0.9), ("shelves", -111.5, -105.5, -14.85, -14.25, 2, 2.1),
    ("files", -118.5, -116.0, -14.85, -14.25, 2, 1.3),
    # FLOOR 3, operations: the meeting room (NW), offices (NE), the kitchen (SW), the radio room (SE)
    ("mess_table", -120.5, -113.5, -26.0, -24.6, 3, 0.78), ("tv", -108.75, -108.15, -24.4, -22.0, 3, 1.5),
    ("files", -123.85, -123.25, -28.6, -26.0, 3, 1.3), ("shelves", -123.85, -123.25, -22.6, -21.0, 3, 2.1),
    ("desk", -106.0, -103.6, -27.4, -26.6, 3, 0.76), ("desk", -101.0, -98.6, -27.4, -26.6, 3, 0.76),
    ("shelves", -107.85, -107.25, -24.4, -21.2, 3, 2.1),
    ("counter", -123.6, -118.0, -14.85, -14.15, 3, 0.92), ("stove", -117.6, -115.8, -14.85, -14.05, 3, 0.92),
    ("fridge", -110.8, -109.5, -14.85, -14.05, 3, 2.0), ("mess_table", -121.5, -118.5, -12.6, -11.6, 3, 0.78),
    ("sofa", -108.0, -105.0, -11.05, -10.15, 3, 0.8),
    ("radio", -92.85, -92.15, -14.4, -10.6, 3, 0.8), ("desk", -98.5, -96.0, -14.85, -14.05, 3, 0.76),
    ("files", -103.6, -101.6, -10.75, -10.15, 3, 1.3),
    # FLOOR 4, the director: the director's office (NW), the boardroom (NE), the secretaries (SW), washroom (SE)
    ("desk", -119.0, -116.0, -26.6, -25.6, 4, 0.76), ("shelves", -116.4, -113.8, -29.85, -29.25, 4, 2.1),
    ("sofa", -109.05, -108.15, -24.4, -21.4, 4, 0.8), ("mess_table", -111.0, -109.8, -23.5, -22.3, 4, 0.5),
    ("mess_table", -104.0, -96.0, -26.0, -24.6, 4, 0.78), ("tv", -92.75, -92.15, -26.5, -24.1, 4, 1.5),
    ("files", -107.85, -107.25, -24.4, -21.2, 4, 1.3),
    ("desk", -111.6, -109.2, -14.85, -14.05, 4, 0.76),
    ("files", -107.6, -105.0, -14.85, -14.25, 4, 1.3),
    # FLOOR 5, harbour control: consoles under the windows over the quay (NW, NE), the radio room (SW), stores (SE)
    ("console", -121.0, -115.0, -29.85, -29.05, 5, 0.85), ("console", -112.4, -108.8, -29.85, -29.05, 5, 0.85),
    ("chart_table", -119.0, -116.0, -24.6, -23.2, 5, 0.95), ("radio", -123.85, -123.15, -27.5, -21.5, 5, 0.8),
    ("console", -105.5, -99.5, -29.85, -29.05, 5, 0.85), ("console", -98.5, -93.0, -29.85, -29.05, 5, 0.85),
    ("console", -104.0, -100.0, -24.6, -23.7, 5, 0.85), ("files", -107.85, -107.25, -23.6, -21.2, 5, 1.3),
    ("shelves", -92.85, -92.15, -14.6, -10.4, 5, 2.1), ("shelves", -96.6, -93.6, -10.75, -10.15, 5, 2.1),
]
# the washrooms (SE, floors 1, 2, 4): two cubicles on the north wall, the basins under the south windows
for _f in (1, 2, 4):
    PLAZA_PROPS += [("stalls", -98.6, -95.0, -14.85, -13.15, _f, 2.0), ("counter", -103.0, -100.0, -10.85, -10.15, _f, 0.92)]
PLAZA_CHAIRS = [
    ("chair_n", -105.5, -28.6, 0), ("chair_n", -102.3, -28.6, 0), ("chair_s", -110.0, -14.1, 0), ("chair_n", -96.7, -13.6, 0),
    ("chair_s", -121.3, -28.3, 1), ("chair_s", -116.8, -28.3, 1), ("chair_s", -112.3, -28.3, 1),
    ("chair_s", -121.3, -24.5, 1), ("chair_s", -116.8, -24.5, 1), ("chair_s", -112.3, -24.5, 1),
    ("chair_s", -100.5, -27.9, 1), ("chair_n", -101.2, -25.85, 1), ("chair_n", -99.8, -25.85, 1),
    ("chair_s", -121.4, -13.4, 1), ("chair_s", -120.2, -13.4, 1), ("chair_n", -121.4, -11.35, 1), ("chair_n", -120.2, -11.35, 1),
    ("chair_s", -109.8, -13.4, 1), ("chair_s", -108.6, -13.4, 1), ("chair_n", -109.8, -11.35, 1), ("chair_n", -108.6, -11.35, 1),
    ("chair_n", -110.3, -28.75, 2), ("chair_s", -105.1, -28.3, 2), ("chair_s", -100.1, -28.3, 2),
    ("chair_s", -119.8, -26.85, 3), ("chair_s", -117.6, -26.85, 3), ("chair_s", -115.4, -26.85, 3),
    ("chair_n", -119.8, -24.3, 3), ("chair_n", -117.6, -24.3, 3), ("chair_n", -115.4, -24.3, 3),
    ("chair_s", -105.1, -28.3, 3), ("chair_s", -100.1, -28.3, 3),
    ("chair_s", -120.5, -13.4, 3), ("chair_s", -119.3, -13.4, 3), ("chair_n", -120.5, -11.35, 3), ("chair_n", -119.3, -11.35, 3),
    ("chair_n", -97.5, -13.6, 3),
    ("chair_s", -117.8, -27.5, 4), ("chair_n", -118.6, -25.3, 4), ("chair_n", -116.9, -25.3, 4),
    ("chair_s", -103.2, -26.85, 4), ("chair_s", -100.8, -26.85, 4), ("chair_s", -98.4, -26.85, 4),
    ("chair_n", -103.2, -24.3, 4), ("chair_n", -100.8, -24.3, 4), ("chair_n", -98.4, -24.3, 4),
    ("chair_n", -110.7, -13.6, 4),
    ("chair_n", -119.5, -28.6, 5), ("chair_n", -116.5, -28.6, 5), ("chair_n", -110.9, -28.6, 5),
    ("chair_n", -104.0, -28.6, 5), ("chair_n", -101.5, -28.6, 5), ("chair_n", -96.5, -28.6, 5),
]


# (0.41.0, owner: "war torn shore for riptide makes sense a lot") A shell took the top two floors' south-west corner:
# floor -> (the south wall stands east of this x, the west wall north of this z, stubs of the south wall: x0, x1, height).
# The holes (x0, x1, z0, z1) in the roof and in floor 5; the slabs that hang down through them are the way between the
# roof, floor 5 and floor 4 that isn't a stairwell.
TOWER_HIT = {4: (-113.0, -14.4, [(-116.2, -113.0, 1.1), (-117.4, -116.2, 0.5)]), 5: (-111.8, -15.0, [(-113.4, -111.8, 1.4)])}
TOWER_HOLE_R = (-124.2, -106.0, -14.85, -9.8)
TOWER_HOLE_5 = (-124.2, -115.0, -14.85, -9.8)


def plaza_tower_props(fl):
    for kind, x0, x1, z0, z1, f, h in PLAZA_PROPS:
        box(x0, fl[f], z0, x1, fl[f] + h, z1, "metal" if kind in ("console", "radio", "stove", "fridge", "tv") else "wood",
            kind=kind)
    for kind, x, z, f in PLAZA_CHAIRS:
        box(x, fl[f], z, x + 0.55, fl[f] + 0.9, z + 0.55, "wood", kind=kind)


def impound_room(y, h):
    """(0.38.7, owner: Harbor Tower "needs a key room with something that makes sense") the impound room, off the
    harbourmaster's office on floor 1 (its north-east corner): what the port authority seized, behind a steel door the
    Impound Key opens. A weapon crate, the safe, and the seized cargo stacked by the wall."""
    x0, x1, z0, z1 = -97.0, -92.0, -30.0, -25.0
    wall("z", x0, z0, z1, y, h, "wall")
    # (0.39.2, owner: no vault door on Riptide: a plain steel door, swinging in. At the west end, clear of the cargo.)
    wall("x", z1, x0, x1, y, h, "wall", [door(-95.8)])
    key_doors.append(("ImpoundDoor", -95.8, y, z1, 180.0, "impound_key", "Impound"))
    box(-93.0, y, -27.6, -92.2, y + 1.4, -26.0, "wood", kind="crates")      # the seized cargo
    box(-93.4, y, -25.8, -92.2, y + 0.9, -25.2, "wood", kind="crates")
    add_loot("Impound", "crate", -95.9, y, -29.2, 0.0)                     # the weapon crate
    add_loot("Impound", "safe", -93.2, y, -29.3, 0.0)
    add_loot("Impound", "safe", -93.65, y, -29.46, 180.0)                     # (0.43.20, owner: the room was worth too little)


def plaza():
    """Harbor Tower (six floors, two stairwells, a closed roof), the customs hall the pier starts from, the canteen
    and the garage; the road in from the gate, broken up by parked lorries and barriers."""
    with modeled("harbor_plaza", -100.0, -40.0):     # (shore art pass 2)
        with kinded("tower"):
            tx0, tx1, tz0, tz1 = -124.0, -92.0, -30.0, -10.0
            fl = [SHORE + 3.5 * f for f in range(6)]          # 2.5 .. 20
            top = fl[-1] + 3.5
            for f, y in enumerate(fl):
                ka, kb = 6 - f, 5 - f                          # the stairwells count from the top (A goes on to the roof)
                a_door = -28.5 if ka % 2 == 0 else -17.5
                b_door = -22.5 if kb % 2 == 0 else -11.5
                h = 3.5 - SLAB_T
                n = [window(x, 2.4) for x in (-118.0, -110.0, -102.0)] + ([gate(-98.0, 3.0, 2.6)] if f == 0 else [window(-96.0)])
                s = [window(x, 2.4) for x in (-114.0, -106.0, -98.0)] + ([gate(-119.0, 3.0, 2.6)] if f == 0 else [window(-119.0)])
                if f < 4:
                    room(tx0, tx1, tz0, tz1, y, h, "wall", n=n, s=s, w=[door(a_door), window(-24.0)],
                         e=[door(b_door), window(-17.0)])
                else:       # (0.41.0) the two top floors' south-west corner is shot away: TOWER_HIT
                    wall("x", tz0, tx0, tx1, y, h, "wall", n)
                    wall("z", tx1, tz0, tz1, y, h, "wall", [door(b_door), window(-17.0)])
                    wall("x", tz1, TOWER_HIT[f][0], tx1, y, h, "wall", [o for o in s if o[0] - 1.5 > TOWER_HIT[f][0]])
                    wall("z", tx0, tz0, TOWER_HIT[f][1], y, h, "wall", [door(a_door), window(-24.0)])
                    for (x0, x1, up) in TOWER_HIT[f][2]:        # what still stands of the south wall
                        box(x0, y, tz1 - 0.15, x1, y + up, tz1 + 0.15, "wall")
                if f > 0:
                    slab(tx0, tx1, tz0, tz1, y, "concrete", holes=[TOWER_HOLE_5] if f == 5 else ())
                wall("x", -20.5, tx0, tx1, y, h, "wall", [door(-120.0), door(-112.0), door(-97.0)])
                wall("x", -15.0, tx0, tx1, y, h, "wall", [door(-114.0), door(-100.0)])
                wall("z", -108.0, tz0, -20.5, y, h, "wall", [door(-26.0)])
                wall("z", -104.0, -15.0, tz1, y, h, "wall", [door(-12.5)])
            slab(tx0, tx1, tz0, tz1, top, "roof", holes=[TOWER_HOLE_R])
            wall("x", tz0, tx0, tx1, top, 1.0, "wall")
            wall("x", tz1, TOWER_HOLE_R[1] + 0.6, tx1, top, 1.0, "wall")
            wall("z", tx0, tz0, TOWER_HOLE_R[2] - 0.6, top, 1.0, "wall", [door(-28.5)])    # (the roof door from stairwell A)
            wall("z", tx1, tz0, tz1, top, 1.0, "wall")
            # (owner 2026-11-20: roof access where it makes sense) stairwell A goes on up to a door onto the roof
            stairwell(-132.0, -30.0, [top] + fl[::-1], {k: "E" for k in range(7)}, colour="wall")
            stairwell(-92.0, -24.0, fl[::-1], {k: "W" for k in range(6)}, colour="wall")
            footprints.append((-132.0, -30.0, -84.0, -10.0))
            labels.append(("HARBOR TOWER", -108, -36, 0))
            with kinded("war_slab"):        # the roof and floor 5, folded down onto the floor below each
                ramp((TOWER_HOLE_R[1], top, -11.7), (-111.3, fl[5], -11.7), 2.6, "concrete")
                ramp((TOWER_HOLE_5[1], fl[5], -11.7), (-120.2, fl[4], -11.7), 2.6, "concrete")
            plaza_tower_props(fl)
            impound_room(fl[1], 3.5 - SLAB_T)
            for f, (x, z, kind) in enumerate([(-113.0, -28.9, "crate"), (-94.0, -12.0, "locker"), (-122.0, -12.0, "crate"),
                                              (-94.0, -28.0, "locker"), (-112.0, -28.5, "safe"), (-100.0, -11.5, "safe")]):
                add_loot("Offices", kind, x, fl[f], z, 180 if z > -20 else 0)
        with kinded("customs"):
            # the customs hall: two floors, the pier's way in on the east side
            hx0, hx1, hz0, hz1 = -76.0, -48.0, -14.0, 16.0
            hall(hx0, hx1, hz0, hz1, 9.0, "wall", n=[door(-70.0), door(-54.0), window(-62.0, 2.0, 5.4, 6.8)],
                 s=[door(-66.0), window(-56.0, 2.0, 5.4, 6.8)], w=[gate(10.0), window(-6.0, 2.0, 5.4, 6.8)],
                 e=[gate(2.6, 5.0), window(-8.0, 2.0, 5.4, 6.8), window(12.0, 2.0, 5.4, 6.8)], floor="concrete",
                 roof_holes=[(-64.7, -63.3, 4.15, 5.6)])
            # (the map design pass: upstairs had one stair) a hatch in the roof, its ladder on the offices' wall
            ladder(-64.0, SHORE + 4.5, 4.4, 0, 4.5 + SLAB_T, "CustomsRoof", hook=False)
            ladder(-51.0, SHORE, hz1 + 0.4, 0, 9.0 + SLAB_T, "CustomsRoof")   # (owner 2026-11-20: roof access) up the south wall
            slab(hx0, hx1, hz0, hz1, SHORE + 4.5, "concrete", holes=[(-66.5, -57.0, -13.6, -10.5)])
            # (0.40.58) 1 m further from the west wall, so there is room to come round the foot of its rail, and 0.2 m wider
            ramp((-73.0, SHORE, -11.9), (-57.0, SHORE + 4.5, -11.9), 2.8, "concrete")
            for x0, x1, z in [(-70.0, -58.0, -4.0), (-66.0, -54.0, 8.0)]:   # the counters
                box(x0, SHORE, z - 0.5, x1, SHORE + 1.1, z + 0.5, "wood")
            wall("x", 4.0, hx0, -62.0, SHORE + 4.5, 4.25, "wall", [door(-70.0)])
            labels.append(("CUSTOMS", -62, -18, 0))
            add_loot("Offices", "locker", -75.5, SHORE + 4.5, 12.0, 90)
            add_loot("Offices", "crate", -50.0, SHORE + 4.5, 14.0)
            add_loot("Offices", "crate", -74.0, SHORE, 14.0)
        with kinded("canteen"):
            # the canteen and the garage south of the road
            hall(-124.0, -102.0, 8.0, 24.0, 4.0, "wall", n=[door(-118.0), window(-108.0, 3.0)], s=[door(-106.0)],
                 e=[door(16.0), window(20.0)], w=[window(14.0, 3.0)])
            box(-120.0, SHORE, 14.0, -108.0, SHORE + 1.0, 15.0, "wood")
            add_loot("Diner", "crate", -122.0, SHORE, 22.0)
        with kinded("garage"):
            hall(-96.0, -80.0, 12.0, 30.0, 5.0, "wall", n=[gate(-88.0, 5.0, 4.0)], e=[door(26.0)], w=[window(20.0)])
            add_loot("Garage", "crate", -94.0, SHORE, 28.0)
            labels.append(("CANTEEN", -113, 28, 0))
        with kinded("road"):
            # the road in from the gate (the extract): a gatehouse, lorries parked across it, barriers round the plaza
            box(-HALF, SHORE - 0.2, -4.0, -76.0, SHORE + 0.06, 4.0, "road")
        with kinded("gatehouse"):
            room(-172.0, -167.0, -11.0, -6.0, SHORE, 2.8, "wood", s=[door(-169.5)], roof="roof")
            extracts.append(("RoadOut", "ROAD OUT", -174.0, SHORE, 0.0))
        with kinded("baywall"):
            # (0.33.2) the gate's truck bay: walls either side, a container across the road in front of it, ways in at the
            # corners
            wall("x", -5.0, -HALF, -169.0, SHORE, 3.0, "concrete", t=0.5)
            wall("x", 5.0, -HALF, -169.0, SHORE, 3.0, "concrete", t=0.5)
            box(-168.2, SHORE, -2.4, -165.8, SHORE + 5.2, 2.4, "container_a")
            box(-163.0, SHORE, 4.0, -160.6, SHORE + 2.6, 10.0, "container_c")
            box(-163.0, SHORE, -10.0, -160.6, SHORE + 2.6, -4.0, "container_b")
        with kinded("truck"):
            truck(-140.0, 1.0, 55.0)
            truck(-90.0, -1.0, -50.0, "container_a")
            truck(-140.0, 64.0, 10.0, "container_c")
        with kinded("barrier"):
            for x, z, yaw in [(-82.0, -6.0, 90.0), (-78.0, 8.0, 90.0), (-84.0, -26.0, 90.0), (-132.0, 6.0, 90.0), (-112.0, 4.5, 90.0),
                              (-100.0, -5.0, 90.0), (-66.0, 22.0, 90.0), (-56.0, -20.0, 90.0)]:
                barrier(x, z, yaw)
        with kinded("shelter"):
            box(-110.0, SHORE, -4.0, -106.0, SHORE + 2.6, -2.0, "wall")        # the bus shelter
            for x in (-110.0, -106.0):   # (0.41.63: its ends are painted panes, nobody sees through them)
                sight_boxes.append((x, SHORE + 1.3, -3.0, 0.06, 2.6, 2.0, 0.0))
    labels.append(("HARBOR PLAZA", -100, 4, 0))
    player_spawns.append((-172.0, SHORE, 56.0))


def grain():
    """The grain terminal: the silo bank (30 m tall), the headhouse by the quay with the covered gallery out to the
    ship at y 14, the grain store, hopper wagons on the siding. (0.39.10, shore art pass 3b: model `south_port`)"""
    with modeled("south_port", -90.0, 110.0):
        _grain()
    labels.append(("SILOS", -92, 34, 0))
    labels.append(("HEADHOUSE", -42, 60, 0))
    add_loot("Depot", "crate", -110.0, SHORE, 90.0)
    add_loot("Depot", "crate", -74.0, SHORE, 66.0, table="field")
    add_loot("Railyard", "crate", -96.0, SHORE, 59.0, table="field")
    labels.append(("GRAIN STORE", -92, 96, 0))
    player_spawns.append((-62.0, SHORE, -137.0))


def _grain():
    for i in range(5):
        box(-112.0 + 8.0 * i, SHORE, 38.0, -104.0 + 8.0 * i, SHORE + 30.0, 54.0, "concrete", kind="silo")
    box(-112.0, SHORE + 30.0, 44.0, -46.0, SHORE + 32.0, 47.0, "rust", kind="conveyor")    # the conveyor over to the headhouse
    footprints.append((-112.0, 38.0, -72.0, 54.0))
    # the headhouse: a stairwell tower by the quay, the gallery leaves from its top landing
    with kinded("headhouse"):
        stairwell(-46.0, 42.0, [GALLERY, 11.0, 8.0, 5.0, SHORE], {0: "E", 2: "E", 4: "W"})
        box(-46.0, GALLERY + 3.45, 42.0, -38.0, 34.0, 56.0, "concrete")
    # (0.40.96) a door halfway, and the fire stairs from it down to the quay
    with kinded("fire_stair"):
        box(-37.85, 8.0 - SLAB_T, 42.0, -35.4, 8.0, 46.0, "metal")
        ramp((-36.6, 8.0, 46.0), (-36.6, SHORE, 57.0), 2.4, "metal")
        for x, z in ((-35.6, 42.2), (-35.6, 45.8)):
            box(x - 0.1, SHORE, z - 0.1, x + 0.1, 8.0 - SLAB_T, z + 0.1, "rust")
    footprints.append((-46.0, 42.0, -38.0, 56.0))
    # the grain store, grain heaps inside (cover). (0.39.10, tester: windows "badly placed") it had none: high windows
    # down both long sides, clear of the gates and the roof ladder
    with kinded("grainstore"):
        hi = [window(x, 2.4, 4.4, 6.2) for x in (-96.0, -88.0)]
        lo = [window(x, 2.4, 4.4, 6.2) for x in (-104.0, -84.0, -77.0)]
        hall(-112.0, -72.0, 64.0, 92.0, 8.0, "wall", n=[gate(-104.0), gate(-80.0)] + hi, s=[gate(-92.0)] + lo,
             w=[door(78.0), window(70.0, 2.4, 4.4, 6.2)], e=[gate(70.0), door(86.0), window(78.0, 2.4, 4.4, 6.2)])
    with kinded("heap"):
        for x, z, yaw in [(-102.0, 72.0, 0), (-84.0, 82.0, 30), (-96.0, 86.0, 80)]:
            obox(x, SHORE + 1.0, z, 7.0, 2.0, 6.0, yaw, "sand")
    with kinded("wagon"):
        for x in (-108.0, -84.0):                       # hopper wagons between the silos and the store
            box(x - 7.0, SHORE, 57.5, x + 7.0, SHORE + 3.8, 60.5, "container_c")


def shipyard():
    """The unfinished hull on the slipway (open frames, a half deck up a scaffold ramp), the fab shed, the workshop,
    the boathouse on the south quay. (0.39.10, shore art pass 3b: model `south_port`)"""
    with modeled("south_port", -90.0, 110.0):
        _shipyard()
    labels.append(("SLIPWAY", -85, 136, 0))
    add_loot("Workshop", "crate", -110.0, SHORE, 156.0)
    add_loot("Workshop", "crate", -96.0, SHORE + 5.5, 142.0, table="crate")
    add_loot("Workshop", "crate", -150.0, SHORE, 126.0, table="crate")
    labels.append(("FAB SHED", -136, 100, 0))
    add_loot("Shed", "crate", -102.0, SHORE, 108.0)
    extracts.append(("Boathouse", "BOATHOUSE", -38.0, SHORE, 163.0))
    labels.append(("BOATHOUSE", -39, 174, 0))
    player_spawns.append((-150.0, SHORE, 172.0))


def _shipyard():
    hx0, hx1, hz0, hz1 = -112.0, -58.0, 140.0, 158.0
    deck = SHORE + 5.5
    plating = [gate(x, 3.2, 3.0) for x in (-106.0, -94.0, -82.0, -70.0)]
    with kinded("slip_hull"):
        wall("x", hz0, hx0, hx1, SHORE, 9.0, "hull", plating, t=0.5)
        wall("x", hz1, hx0, hx1, SHORE, 9.0, "hull", plating[1:] + [(-86.0, 2.6, deck - SHORE, deck - SHORE + DOOR_H)], t=0.5)
        wall("z", hx0, hz0, hz1, SHORE, 9.0, "hull", [gate(149.0, 4.0, 3.0)], t=0.5)
    with kinded("slip_frame"):
        for x in (-100.0, -88.0, -76.0, -66.0):       # the frames inside (under the half deck, up to it)
            wall("z", x, hz0, hz1, SHORE, 9.0 if x > -80 else deck - SLAB_T - SHORE, "rust", [gate(149.0, 5.0, 3.4)], t=0.4)
    with kinded("slip_deck"):
        slab(hx0, -80.0, hz0, hz1, deck, "metal", holes=[(-108.0, -104.0, 144.0, 150.0)])
    with kinded("scaffold"):
        ramp((-58.0, SHORE, 161.0), (-84.0, deck, 161.0), 2.6, "wood")
        box(-90.0, deck - SLAB_T, 158.0, -84.0, deck, 162.3, "wood")
    with kinded("post"):
        for x in range(-110, -56, 8):                   # the scaffold posts
            box(x, SHORE, 162.4, x + 0.3, SHORE + 9.0, 162.7, "rust")
    footprints.append((hx0, hz0, hx1, hz1))
    # the fab shed (tall, big doors both ends), the workshop. (0.39.10) the fab shed had no windows: a high row down
    # both long sides and over the west door, clear of the gates and the roof ladder
    with kinded("fabshed"):
        hi = [window(x, 3.0, 7.0, 9.4) for x in (-146.0, -127.0)]
        hall(-152.0, -120.0, 104.0, 128.0, 12.0, "wall", n=[gate(-136.0, 6.0, 6.0)] + hi, s=[gate(-136.0, 6.0, 6.0)] + hi,
             w=[door(116.0), window(110.0, 3.0, 7.0, 9.4), window(122.0, 3.0, 7.0, 9.4)], e=[gate(112.0), door(124.0)])
    with kinded("machine"):
        for x, z in [(-146.0, 110.0), (-128.0, 122.0), (-140.0, 120.0)]:
            box(x - 2.5, SHORE, z - 1.5, x + 2.5, SHORE + 1.6, z + 1.5, "metal")
    with kinded("workshop"):
        hall(-104.0, -84.0, 106.0, 124.0, 5.0, "wall", n=[door(-94.0), window(-89.0, 1.6, 3.2, 4.4)],
             s=[door(-98.0), window(-90.0, 1.6, 3.2, 4.4)],
             e=[gate(115.0)], w=[window(115.0)])
    # the boathouse on the south quay (the extract): open on the water side
    bx0, bx1, bz0, bz1 = -46.0, -32.0, 156.0, 170.0
    with kinded("boathouse"):
        hall(bx0, bx1, bz0, bz1, 4.5, "wood", w=[door(167.5, 2.4)], n=[door(-34.0)], e=[(159.5, 5.0, 0.0, 3.6)], floor="wood")
        # (0.33.2) screens inside, so neither the doors nor the water side look straight onto the zone
        wall("z", -36.0, bz0, 162.5, SHORE, 3.0, "wood")
        wall("z", -43.0, 164.0, bz1, SHORE, 3.0, "wood")
    with kinded("timber"):
        for x, z, yaw in [(-140.0, 150.0, 70), (-150.0, 164.0, 120), (-120.0, 172.0, 95)]:
            obox(x, SHORE + 0.7, z, 2.6, 1.4, 7.0, yaw, "wood")


def transit_sheds():
    """Long sheds along the quay (7 m tall): the ship sees their walls, not the port behind them."""
    for x0, x1, z0, z1, lbl in [(-60.0, -42.0, -112.0, -72.0, "SHED 1"), (-60.0, -42.0, -64.0, -24.0, "SHED 2"),
                                (-62.0, -44.0, 64.0, 104.0, "SHED 3")]:
        zm = (z0 + z1) / 2
        # (0.39.10, shore art pass 3b: model `south_port`) high windows down the port side (it had one, onto the quay)
        hw = lambda z: window(z, 2.4, 4.2, 5.8)     # noqa: E731
        with modeled("south_port", -90.0, 110.0):
            with kinded("tshed"):
                if lbl == "SHED 1":
                    shelled_shed(x0, x1, z0, z1, zm, hw)
                else:
                    hall(x0, x1, z0, z1, 7.0, "wall", n=[gate((x0 + x1) / 2)], s=[gate((x0 + x1) / 2)],
                         w=[gate(zm - 10.0), door(zm + 12.0), hw(zm - 17.0), hw(zm + 2.0), hw(zm + 17.0)],
                         e=[gate(zm + 8.0), door(zm - 14.0), window(zm, 3.0, 4.0, 5.6)])   # (none more on the ship's side)
            with kinded("pallets"):
                for i, z in enumerate((zm - 12.0, zm + 2.0, zm + 14.0)):   # pallets and crates inside
                    box(x0 + 4.0 + 6.0 * (i % 2), SHORE, z - 1.5, x0 + 8.0 + 6.0 * (i % 2), SHORE + 1.6, z + 1.5, "wood")
        labels.append((lbl, (x0 + x1) / 2, zm, 0))
        add_loot("Depot", "crate", x0 + 1.5, SHORE, z0 + 1.5)
        add_loot("Depot", "crate", x1 - 1.5, SHORE, z1 - 1.5, table="field")


def rubble(x, y, z, sx, sy, sz):
    """A heap of broken concrete: wide at its foot, its full height only over its middle, as it's drawn (one box as high
    as the heap was an invisible wall over its low corners)."""
    low = sy * RUBBLE_FOOT
    box(x - sx / 2, y, z - sz / 2, x + sx / 2, y + low, z + sz / 2, "concrete", kind="war_rubble")
    box(x - sx * 0.36, y + low, z - sz * 0.36, x + sx * 0.36, y + sy, z + sz * 0.36, "concrete", kind="war_heap")


def shelled_shed(x0, x1, z0, z1, zm, hw):
    """(0.41.0) Shed 1 took a shell: the south half of its roof is gone but for a strip down the port side, the port wall
    is down at its south end and the quay wall between its gate and the end, so there's a way straight through it."""
    y, h, mid = SHORE, 7.0, (x0 + x1) / 2
    wall("x", z0, x0, x1, y, h, "wall", [gate(mid)])
    wall("x", z1, x0 + 5.0, x1, y, h, "wall", [gate(mid)])
    wall("z", x0, z0, -83.0, y, h, "wall", [gate(zm - 10.0), hw(zm - 17.0), hw(zm + 2.0)])
    wall("z", x0, -83.0, -81.4, y, 3.4, "wall")
    wall("z", x1, z0, -88.0, y, h, "wall", [door(zm - 14.0), window(zm, 3.0, 4.0, 5.6)])
    wall("z", x1, -88.0, -86.6, y, 4.6, "wall")
    wall("z", x1, -80.0, z1, y, h, "wall")
    wall("z", x1, -81.6, -80.0, y, 1.3, "wall")
    slab(x0, x1, z0, -94.0, y + h + SLAB_T, "roof")
    slab(x0, x0 + 6.0, -94.0, -85.0, y + h + SLAB_T, "roof")
    slab(x1 - 4.0, x1, -94.0, -90.0, y + h + SLAB_T, "roof")
    slab(x1 - 3.0, x1, -78.0, z1, y + h + SLAB_T, "roof")
    footprints.append((x0, z0, x1, z1))
    # the roof's beams, bare: one right across, two broken off short where the wall under their other end is gone
    for z, bx0, bx1 in ((-88.15, x0, x1), (-83.15, x0, x0 + 4.6), (-76.5, x1 - 5.2, x1)):
        box(bx0 + (0.15 if bx0 == x0 else 0.0), y + h - 0.45, z - 0.15, bx1 - (0.15 if bx1 == x1 else 0.0), y + h - 0.1, z + 0.15,
            "rust", kind="war_beam")
    for bx, bz, sx, sy, sz in ((-53.5, -86.0, 2.6, 1.1, 2.4), (-58.6, -83.2, 2.0, 0.8, 1.8), (-46.3, -78.8, 2.6, 1.5, 2.4)):
        rubble(bx, y, bz, sx, sy, sz)


# ---------------------------------------------------------------------------------------------- the war on the shore
RUBBLE_FOOT = 0.45     # how much of a rubble heap's height its foot has (riptide_war.py draws the whole heap from it)
CRANE = ((-35.6, SHORE, -57.0), (-29.0, SHORE + 1.0, -58.4), (31.4, DECK + 0.01, -70.5))   # the fallen boom: its foot, the quay's edge, its tip on the deck
CRANE_W = 3.6


def crane_line(x):
    """Where along z the fallen boom is at this x."""
    a, b = (CRANE[0], CRANE[1]) if x < CRANE[1][0] else (CRANE[1], CRANE[2])
    return a[2] + (b[2] - a[2]) * (x - a[0]) / (b[0] - a[0])


def crater(x, z, turn, r=3.6):
    """A shell crater: the paving thrown up in broken slabs round it (cover from two sides, open on the others)."""
    for k, (at, long, up) in enumerate(((0, 2.6, 1.25), (48, 2.2, 0.95), (165, 2.8, 1.3), (214, 2.0, 0.8), (286, 1.6, 0.6))):
        a = math.radians(at + turn)
        obox(x + math.sin(a) * r, SHORE + up / 2 - 0.12, z + math.cos(a) * r, long, up, 0.45, at + turn, "concrete",
             pitch=16.0, kind="war_rim")
    box(x - r * 0.72, SHORE - 0.1, z - r * 0.72, x + r * 0.72, SHORE + 0.02, z + r * 0.72, "rock", solid=False, kind="war_crater")


def war_shore():
    """(0.41.0, owner: "the shore of riptide look more war torn ... makes sense a lot") What the shelling did to the
    port besides Harbor Tower (plaza()) and shed 1: a quay crane down across the water (a fifth way onto the ship),
    craters, burnt lorries and sandbags on the open ground between the buildings. The art: riptide_war.py."""
    with modeled("quay_front", -30.0, 0.0):
        (ax, ay, az), (bx, by, bz), (cx, cy, cz) = CRANE
        with kinded("war_boom"):
            for p, q in ((CRANE[0], CRANE[1]), (CRANE[1], CRANE[2])):
                ramp(p, q, CRANE_W, "rust", t=0.8)
        L = math.hypot(cx - bx, cz - bz)
        yaw = math.degrees(math.atan2(cx - bx, cz - bz))
        ux, uz = (cx - bx) / L, (cz - bz) / L
        # what still stands up along it: side plates by turns, so there's something to stop behind every 8 m
        for s, side, long, up in ((5.0, 1, 2.4, 1.3), (13.0, -1, 2.6, 1.5), (21.5, 1, 3.0, 1.3), (30.0, -1, 3.4, 2.3),
                                  (39.0, 1, 2.6, 1.3), (47.0, -1, 2.4, 1.5), (54.5, 1, 2.6, 1.2)):
            off = side * (CRANE_W / 2 - 0.16)
            obox(bx + ux * s + uz * off, by + (cy - by) * s / L + up / 2 - 0.05, bz + uz * s - ux * off, 0.3, up, long, yaw,
                 "rust", kind="war_plate")
        # its portal, on the apron: two stumps, a leg on its side, the machinery house on the ground
        for x, z, up in ((-38.5, -51.0, 5.5), (-38.5, -61.0, 2.4), (-31.5, -51.0, 1.7)):
            box(x - 0.8, SHORE, z - 0.8, x + 0.8, SHORE + up, z + 0.8, "rust", kind="war_stump")
        obox(-34.6, SHORE + 0.7, -62.3, 1.4, 1.4, 6.0, 78.0, "rust", kind="war_leg")
        obox(-35.0, SHORE + 1.35, -50.6, 4.2, 2.7, 3.4, 14.0, "rust", kind="war_house")
    with modeled("south_port", -90.0, 110.0):
        for x, z, turn in ((-78.0, -41.2, 20.0), (-42.0, 13.0, 75.0), (-125.0, 41.5, 140.0), (-66.0, 41.0, 250.0)):
            crater(x, z, turn)
        for x, z, yaw in ((-91.0, -41.5, 82.0), (-55.5, 47.5, 25.0)):
            s, c = math.sin(math.radians(yaw)), math.cos(math.radians(yaw))
            obox(x, SHORE + 1.8, z, 2.5, 3.6, 10.0, yaw, "rust", kind="war_truck")
            obox(x + s * 6.4, SHORE + 1.4, z + c * 6.4, 2.5, 2.8, 2.6, yaw, "rust", kind="war_cab")
        for x, z, yaw, long in ((-66.0, -43.5, 90.0, 4.0), (-117.5, 45.5, 90.0, 4.0), (-132.0, 45.5, 60.0, 3.6),
                                (-58.0, 36.0, 0.0, 4.0), (-46.0, 20.5, 0.0, 3.6), (-101.0, -41.5, 90.0, 4.0)):
            obox(x, SHORE + 0.55, z, 0.8, 1.1, long, yaw, "sand", kind="war_bags")
        # what came down off Harbor Tower's corner
        for x, z, sx, sy, sz in ((-128.4, -12.6, 3.4, 1.6, 3.0), (-126.6, -6.6, 2.8, 1.1, 2.2), (-131.2, -7.6, 2.0, 0.7, 1.8)):
            rubble(x, SHORE, z, sx, sy, sz)


def quay_cover(n, z):
    """One 6 m piece of cover on the quay edge (x -33..-30), a different kind each time (0.33.7, owner: it was one
    line of the same container). All of it hides you from the ship; some you can get inside or peek over."""
    x0, x1 = -32.6, -30.2
    kind = (0, 3, 1, 5, 2, 6, 4, 7, 0, 2, 5, 1, 7, 3, 6, 4)[n % 16]
    with modeled("quay_front", -30.0, 0.0), kinded("cover%d" % kind):
        _quay_cover(kind, n, z, x0, x1)


def _quay_cover(kind, n, z, x0, x1):
    if kind == 0:      # a container (as before), every other one stood on end or doubled
        box(x0, SHORE, z - 3.0, x1, SHORE + (5.2 if n % 3 == 0 else 2.6), z + 3.0, ("container_a", "container_b", "container_c")[n % 3])
    elif kind == 1:    # a blast wall: tall, with a blown-out notch you can shoot through, rubble at its foot
        box(-32.0, SHORE, z - 3.0, -31.3, SHORE + 2.8, z - 0.4, "concrete")
        box(-32.0, SHORE, z - 0.4, -31.3, SHORE + 1.2, z + 0.8, "concrete")
        box(-32.0, SHORE, z + 0.8, -31.3, SHORE + 2.8, z + 3.0, "concrete")
        obox(-33.2, SHORE + 0.35, z + 0.4, 1.6, 0.7, 1.2, 25, "concrete")
        obox(-30.7, SHORE + 0.25, z - 0.2, 1.0, 0.5, 0.9, -40, "concrete")
    elif kind == 2:    # crates stacked in steps (climb up and over, or sit behind)
        box(x0, SHORE, z - 3.0, x1, SHORE + 1.3, z + 3.0, "wood")
        box(x0, SHORE + 1.3, z - 3.0, x1, SHORE + 2.6, z + 0.6, "wood")
        box(x0 + 0.4, SHORE + 2.6, z - 2.6, x1 - 0.4, SHORE + 3.6, z - 1.0, "wood")
    elif kind == 3:    # a watchman's hut: door on the port side, a slit window at the ship
        room(-33.6, -30.2, z - 2.4, z + 2.4, SHORE, 2.6, "wood", w=[door(z, 1.4)], e=[window(z, 1.6, 1.2, 1.7)], roof="roof")
    elif kind == 4:    # a pile of pipes between two posts
        for i, (dx, y) in enumerate([(-0.8, 0.0), (0.0, 0.0), (0.8, 0.0), (-0.4, 0.7), (0.4, 0.7), (0.0, 1.4)]):
            box(-31.4 + dx - 0.35, SHORE + y, z - 3.0, -31.4 + dx + 0.35, SHORE + y + 0.7, z + 3.0, "rust")
        for dz in (-2.2, 2.2):
            box(-32.7, SHORE, z + dz - 0.15, -32.4, SHORE + 2.6, z + dz + 0.15, "rust")
            box(-30.4, SHORE, z + dz - 0.15, -30.1, SHORE + 2.6, z + dz + 0.15, "rust")
    elif kind == 5:    # a wrecked lorry cab and its spilled load
        obox(-31.5, SHORE + 1.4, z - 1.4, 2.5, 2.8, 2.8, 12, "rust")
        obox(-31.3, SHORE + 0.9, z + 1.6, 2.4, 1.8, 3.0, -8, "container_b")
        obox(-33.4, SHORE + 0.4, z + 2.2, 1.2, 0.8, 1.2, 35, "wood")
    elif kind == 6:    # broken concrete: a slab on its side, blocks thrown round it
        obox(-31.5, SHORE + 1.2, z, 0.7, 2.4, 5.0, 8, "concrete")
        obox(-32.8, SHORE + 0.5, z - 1.6, 1.4, 1.0, 1.6, 30, "concrete")
        obox(-30.8, SHORE + 0.4, z + 1.8, 1.2, 0.8, 1.0, -20, "concrete")
        obox(-33.0, SHORE + 0.3, z + 2.0, 0.9, 0.6, 0.9, 55, "rock")
    else:              # cable drums and a barrier: one drum on its side, one standing
        box(x0, SHORE, z - 3.0, x1, SHORE + 2.4, z - 0.8, "wood")
        box(-32.2, SHORE, z + 0.4, -30.6, SHORE + 1.6, z + 2.0, "wood")
        barrier(-33.2, z + 1.2, 15, 3.4)


def breakers():
    """Sightline breakers (v3), placed where tools/riptide_sight.gd found long open lines: the streets along the
    north and south edges of the terminal and the shipyard, the corridor beside the rail line, the road, the quay
    apron (a row of containers along the quay edge: cover from the ship), the barge line's way into the port."""
    # small buildings across the north street (between the cannery and the terminal) and the mole's root
    with modeled("north_point", -110.0, -145.0), kinded("nshed"):     # (shore art pass 3a)
        for x0, x1, z0, z1, h in [(-150.0, -136.0, -128.0, -118.0, 4.0), (-116.0, -100.0, -122.0, -112.0, 5.0),
                                  (-70.0, -58.0, -126.0, -114.0, 4.5)]:
            clinic = x0 == -116.0
            hall(x0, x1, z0, z1, h, "wall", n=[door((x0 + x1) / 2)], s=[door(x0 + 3.0)], w=[window((z0 + z1) / 2)],
                 e=[window(-119.5), window(-114.5)] if clinic else [window((z0 + z1) / 2)])   # (a window per bay)
            if clinic:      # the Port Clinic (0.38.7): the bays' wall, a door into each, the wall between them
                wall("z", -105.0, z0, z1, SHORE, h, "wall", [door(-119.5), door(-114.5)])
                wall("x", -117.0, -105.0, x1, SHORE, h, "wall")
                labels.append(("PORT CLINIC", -108, -126, 0))
    add_loot("Clinic", "locker", -102.6, SHORE, -121.6)                 # the med cabinet (north bay)
    add_loot("Clinic", "crate", -103.6, SHORE, -116.4)                  # (south bay, against the bays' wall)
    add_loot("Shed", "crate", -148.0, SHORE, -120.0)
    add_loot("Shed", "crate", -60.0, SHORE, -124.0, table="field")
    with modeled("south_port", -90.0, 110.0):
        container(-84.0, SHORE, -127.0, "z", "container_b", 2)
    # the corridor beside the rail: the weighbridge office, the rail shed, the signal box, a container across
    with modeled("south_port", -90.0, 110.0), kinded("weighbridge"):
        hall(-152.0, -138.0, -44.0, -34.0, 4.0, "wall", n=[door(-145.0)], s=[door(-141.0)], e=[window(-39.0)])
    with modeled("south_port", -90.0, 110.0), kinded("railshed"):
        hall(-152.0, -136.0, 36.0, 56.0, 6.0, "wall", n=[gate(-144.0)], s=[gate(-144.0)], e=[door(46.0)])
    with modeled("south_port", -90.0, 110.0), kinded("signalbox"):
        hall(-150.0, -138.0, 72.0, 84.0, 7.0, "wall", n=[door(-144.0)], e=[window(78.0)], w=[window(78.0)])
    add_loot("Railyard", "crate", -150.0, SHORE, 54.0)
    add_loot("Railyard", "locker", -149.5, SHORE, 82.0, 90)
    with modeled("south_port", -90.0, 110.0):
        box(-153.0, SHORE, -89.2, -147.0, SHORE + 5.2, -86.8, "container_a")
    # the lane between the rail shed / canteen and the silos / grain store (x -136..-112): broken at three places
    with modeled("south_port", -90.0, 110.0):
        box(-136.0, SHORE, 58.5, -122.0, SHORE + 3.8, 61.5, "container_c")
    with modeled("south_port", -90.0, 110.0):
        box(-132.0, SHORE, 29.8, -126.0, SHORE + 5.2, 32.2, "container_b")
    with modeled("south_port", -90.0, 110.0):
        box(-122.0, SHORE, 32.6, -116.0, SHORE + 2.6, 35.0, "container_a")
    with modeled("south_port", -90.0, 110.0), kinded("laneshed"):
        hall(-128.0, -114.0, 94.0, 102.0, 4.0, "wall", n=[door(-121.0)], s=[door(-118.0)], w=[window(98.0)])
    add_loot("Shed", "crate", -126.0, SHORE, 100.0, table="field")
    with modeled("south_port", -90.0, 110.0):
        container(-126.0, SHORE, 136.0, "z", "container_b", 2)
    with modeled("south_port", -90.0, 110.0):
        box(-170.0, SHORE, -22.0, -164.0, SHORE + 2.6, -19.6, "container_c")   # (the spawn strip by the road)
    # the road: a checkpoint booth, kiosks and stacks staggered across it
    with modeled("harbor_plaza", -100.0, -40.0), kinded("kiosk"):
        for x0, z0, x1, z1, h in [(-151.0, -10.0, -147.0, -2.0, 2.6), (-137.0, 1.0, -133.0, 8.0, 2.6),
                                  (-116.5, -9.0, -112.5, -3.0, 2.4), (-101.0, 2.0, -97.0, 8.0, 2.4)]:
            box(x0, SHORE, z0, x1, SHORE + h, z1, "wall")
    # the south street (between the fab shed / workshop and the hull) and the south edge
    with modeled("south_port", -90.0, 110.0):
        container(-118.0, SHORE, 133.0, "x", "container_c", 2)
    with modeled("south_port", -90.0, 110.0), kinded("sgarage"):
        hall(-80.0, -66.0, 126.0, 136.0, 5.0, "wall", n=[door(-73.0)], s=[door(-70.0)], w=[window(131.0)])
    add_loot("Garage", "crate", -78.0, SHORE, 128.0)
    with modeled("south_port", -90.0, 110.0), kinded("sshed"):
        hall(-100.0, -86.0, 164.0, 176.0, 4.0, "wall", n=[door(-93.0)], e=[window(170.0)], w=[door(170.0)])
    add_loot("Shed", "crate", -98.0, SHORE, 174.0, table="field")
    with modeled("south_port", -90.0, 110.0):
        container(-70.0, SHORE, 170.0, "z", "container_a", 2)
    with modeled("south_port", -90.0, 110.0):
        container(-128.0, SHORE, 160.0, "x", "container_b", 1)
    # the barge line's way into the port: the barge office and a stack, offset
    with modeled("south_port", -90.0, 110.0), kinded("bargeoffice"):
        hall(-58.0, -44.0, 110.0, 122.0, 5.0, "wall", n=[door(-51.0)], s=[door(-48.0)], e=[window(116.0)])
    add_loot("Offices", "crate", -56.0, SHORE, 112.0)
    with modeled("south_port", -90.0, 110.0):
        box(-40.0, SHORE, 124.0, -37.6, SHORE + 5.2, 130.0, "container_c")
    # the quay edge: a row of containers (cover from the ship), gaps where the ways across, the ladders and the
    # cranes' legs are
    keep_clear = [(-131.0, -116.0), (-4.0, 9.0), (36.0, 42.0), (117.0, 125.0), (154.0, 172.0)]
    legs = [z + dz for z in (-96.0, -56.0, -16.0, 84.0, 140.0) for dz in (-5.0, 5.0)]
    apron = [-138.0, -86.0, -66.0, -40.0, 22.0, 70.0, 96.0, 108.0, 134.0, 150.0]
    z = -172.0
    n = 0
    while z < 176.0:
        if (not any(a - 3.5 < z < b + 3.5 for a, b in keep_clear) and not any(abs(z - l) < 4.5 for l in legs)
                and not any(abs(z - a) < 5.0 for a in apron)):
            if not -62.0 < z < -52.0:       # (0.41.0: under the fallen crane)
                quay_cover(n, z + (0.3 if n == 15 else 0.0))   # (n 15: 0.8 m from the next container, you got wedged)
            n += 1
            z += 11.0
        else:
            z += 1.0
    # the forecastle: the windlasses, the bosun's store, a mast (cover up on the bow)
    with modeled("south_port", -90.0, 110.0):     # (art pass 5)
        for x in (40.0, 56.0):      # (0.36.17: 2 m in from the shaped bow's sides; were x 38 / 58)
            box(x - 1.5, FORECASTLE, -100.0, x + 1.5, FORECASTLE + 1.6, -96.0, "rust", kind="windlass")
        with kinded("bosun"):
            # (3 m back from the bow ladder, and a door on its side: a playtester climbed up into the store's blank wall)
            room(44.0, 52.0, -99.0, -92.0, FORECASTLE, 2.6, "wall", n=[door(46.0)], s=[door(50.0)], e=[window(-95.5)],
                 w=[window(-95.5)], roof="roof")
        box(47.5, FORECASTLE + 2.85, -96.0, 48.5, FORECASTLE + 12.0, -95.0, "rust", kind="mast")


# ---------------------------------------------------------------------------------------------- the ways across
GALLERY = 14.0      # the grain gallery's floor
LOADER = (21.5, 42.0)   # the ship loader's stairwell (x0, z0), against the ship's west side


WL = -1.6           # the foot of a ladder that reaches down into the sea (a swimmer's feet float at -1.3)


def water_ladders():
    """The ways out of the sea (0.33.6, swimming): ladders down into the water on the quay, the pier, the pontoon,
    the mole, the barges and every boat. A swimmer can only get out at one of these."""
    for z in WATER_LADDERS_QUAY:                                     # the quay face, at the gaps in its container row
        ladder(QUAY + 0.2, WL, z, 90, SHORE - WL, "Water")
    ladder(9.0, WL, -2.2, 180, PIER - WL, "Water")                   # the pier's north edge
    ladder(-12.0, WL, 37.3, 180, 0.8 - WL, "Water")                  # the pontoon
    ladder(2.0, WL, -117.8, 0, SHORE - WL, "Water")                  # the mole's south face
    for x in (-17.0, 0.0, 46.0):                                     # the barges' south sides
        ladder(x, WL, 126.2, 0, BARGE - WL, "Water")
    ladder(SX1 + 9.2, WL, -88.0, 90, BOAT - WL, "Water")             # the launch and the tug (sea side)
    ladder(SX1 + 11.2, WL, 45.0, 90, BOAT - WL, "Water")
    ladder(60.0, WL, SZ1 + 6.2, 0, 0.8 - WL, "Water")                # the stern dinghy
    ladder(68.2, WL, -125.0, 90, SHORE - WL, "Water")                # the pilot cutter


def open_stairs(x0, z0, levels):
    """(0.40.96, owner: "the stairway loops are bad game design") The ship loader's stairs with their walls off: the same
    flights and landings as `stairwell`, on six posts, railed, so you see out all the way round and can be seen. The ways
    on and off: the top landing's west side (the gallery), the bottom one's east side (the ship)."""
    x1, z1 = x0 + 8.0, z0 + 14.0
    top = levels[0] + 3.2
    rails = []
    with kinded("fire_stair"):
        for k, y in enumerate(levels):
            north = k % 2 == 0
            za, zb = (z0, z0 + 3.0) if north else (z1 - 3.0, z1)
            slab(x0, x1, za, zb, y, "metal")
            end, inner = (za, zb) if north else (zb, za)
            rails.append(((x0, y, end), (x1, y, end)))
            if k != 0:
                rails.append(((x0, y, za), (x0, y, zb)))
            if k != len(levels) - 1:
                rails.append(((x1, y, za), (x1, y, zb)))
            if k in (0, len(levels) - 1):             # (over the flight that isn't there)
                rails.append(((x0 + 4.1, y, inner), (x1, y, inner)))
            if k + 1 < len(levels):
                y2 = levels[k + 1]
                xa, xb = (x0, x0 + 3.8) if north else (x0 + 4.2, x1)
                a, b = (z0 + 3.0, z1 - 3.0) if north else (z1 - 3.0, z0 + 3.0)
                ramp(((xa + xb) / 2, y, a), ((xa + xb) / 2, y2, b), 3.8, "metal")
                rails += [((x, y, a), (x, y2, b)) for x in (xa + 0.06, xb - 0.06)]
        for x in (x0 + 0.15, x1 - 0.15):
            for z in (z0 - 0.15, (z0 + z1) / 2, z1 + 0.15):
                box(x - 0.15, levels[-1] - SLAB_T, z - 0.15, x + 0.15, top, z + 0.15, "rust")
        slab(x0, x1, z0 - 0.3, z1 + 0.3, top + SLAB_T, "roof")
    with kinded("ramp_rail"):
        for (ax, ay, az), (bx, by, bz) in rails:
            ramp((ax, ay + 1.0, az), (bx, by + 1.0, bz), 0.12, "rust", t=1.0)


# The Harbor Launch (the map design pass, Tavish 2026-12-25): an exit half way over the water, so five of the eight spawns
# don't get the same two exits every raid. A stage beside the pontoon, in the open; two stacks of cargo to wait behind.
LAUNCH = (-8.0, 30.5, 4.0)       # the stage: x from, z from (to the pontoon), x to


def harbor_launch():
    x0, z0, x1 = LAUNCH
    with modeled("south_port", -90.0, 110.0):
        box(x0 + 0.5, -0.7, z0 - 4.4, x1 - 0.5, 0.8, z0 - 0.1, "wood", kind="boat_hull")
        box(x0 + 1.5, 0.8, z0 - 3.8, x0 + 5.0, 3.1, z0 - 1.0, "wall", kind="tug_house")
        box(x0 + 0.3, 0.8, 34.6, x0 + 2.3, 2.1, 35.8, "wood", kind="woodpile")
        box(x1 - 2.6, 0.8, 34.6, x1 - 0.6, 2.1, 35.8, "wood", kind="woodpile")
    extracts.append(("HarborLaunch", "HARBOR LAUNCH", (x0 + x1) / 2, 0.8, z0 + 2.3))
    labels.append(("LAUNCH", (x0 + x1) / 2, z0 - 7.0, 0))


def freight_line():
    """The west edge's exit: a goods wagon behind a loading bay's walls, a stack of containers across its mouth, ways in at
    the corners (as the gate's truck bay)."""
    with modeled("south_port", -90.0, 110.0):
        with kinded("fence"):
            wall("x", 95.5, -HALF, -169.0, SHORE, 3.0, "concrete", t=0.5)
            wall("x", 112.5, -HALF, -169.0, SHORE, 3.0, "concrete", t=0.5)
        box(-179.0, SHORE, 97.0, -176.0, SHORE + 3.8, 111.0, "container_b", kind="boxcar")
        container(-166.5, SHORE, 104.0, "z", "container_a", 2)
    extracts.append(("FreightLine", "FREIGHT LINE", -172.5, SHORE, 104.0))
    labels.append(("FREIGHT", -172, 90, 0))


def crossings():
    # The pier (middle): a shed over the first stretch, then staggered containers; the roofed pipe gallery beside
    with modeled("quay_front", -30.0, 0.0), kinded("pier"):     # (shore art pass 1)
        _pier()
    with modeled("quay_front", -30.0, 0.0), kinded("pontoon"):
        box(QUAY, 0.4, 37.5, SX0 - 0.3, 0.8, 40.4, "wood")
        box(LAUNCH[0], 0.4, LAUNCH[1], LAUNCH[2], 0.8, 37.5, "wood")      # the harbor launch's landing stage
    with modeled("quay_front", -30.0, 0.0), kinded("barge"):
        _barges()
    _gallery_mole_boats()
    harbor_launch()
    freight_line()


def _pier():
    px0, px1 = QUAY + 6.0, SX0
    box(px0, PIER - 0.4, -2.0, px1, PIER, 7.2, "wood")
    ramp((QUAY, SHORE, 1.0), (px0, PIER, 1.0), 6.0, "wood")
    box(QUAY, PIER - 0.4, 4.4, px0, PIER, 7.2, "wood")
    ramp((QUAY, SHORE, 5.8), (px0, PIER, 5.8), 2.6, "wood")
    for x in range(-20, 30, 12):     # legs down to the sea bed
        box(x - 0.4, SEABED + 2, -2.0, x + 0.4, PIER - 0.4, -1.2, "rust")
        box(x - 0.4, SEABED + 2, 6.4, x + 0.4, PIER - 0.4, 7.2, "rust")
    wall("x", 4.4, QUAY, px1, PIER, 2.6, "rust", [(c, 1.6, 0.0, 2.2) for c in (-20.0, -4.0, 10.0, 22.0)], t=0.2)
    wall("x", 7.2, QUAY, px1, PIER, 2.6, "rust", t=0.2)
    box(QUAY, PIER + 2.6, 4.3, px1, PIER + 2.8, 7.3, "roof")
    # the pier shed
    wall("x", -2.0, -22.0, -4.0, PIER, 3.0, "wall", [window(-17.0), door(-13.0), window(-8.0)])
    box(-22.0, PIER + 3.0, -2.2, -4.0, PIER + 3.25, 4.4, "roof")
    for x in (-22.0, -4.0):
        box(x - 0.2, PIER, -2.0, x + 0.2, PIER + 3.0, -0.6, "wall")
    container(2.0, PIER, -0.8, "x", "container_b")
    container(12.0, PIER, 3.2, "x", "container_a", 2)
    box(17.0, PIER, -1.6, 19.0, PIER + 1.2, -0.4, "wood")
    labels.append(("PIER", -10, -6, 0))
    ramp((20.0, PIER, 0.0), (SX0, DECK, 0.0), 3.5, "metal")
    box(14.0, PIER - 0.4, -2.0, 20.0, PIER, 2.0, "wood")


def _barges():
    # The barge line (south): barges tied end to end from the quay to the stern ramp; containers and cabins across
    # each one, alternating sides, so the way across zigzags and nothing sees down its length
    barges = [(-26.0, -8.0), (-4.0, 14.0), (18.0, 30.0), (34.0, 54.0)]
    ramp((QUAY, SHORE, 121.0), (barges[0][0], BARGE, 121.0), 3.4, "wood")
    for i, (x0, x1) in enumerate(barges):
        z0, z1 = (112.0, 126.0) if i == len(barges) - 1 else (116.0, 126.0)
        box(x0, BARGE - 2.0, z0, x1, BARGE, z1, "rust")
        north = i % 2 == 0           # this barge's wall of cargo is on its north half
        ox = (x0 + x1) / 2 + (2.0 if i == len(barges) - 1 else 0.0)
        if i == len(barges) - 1:
            box(38.8, BARGE, 118.0, 41.2, BARGE + 5.2, z1, "container_a")
        elif north:
            box(ox - 1.2, BARGE, z0, ox + 1.2, BARGE + 5.2, 122.5, ("container_a", "container_b", "container_c")[i % 3])
        else:
            box(ox - 1.2, BARGE, 119.5, ox + 1.2, BARGE + 5.2, z1, ("container_a", "container_b", "container_c")[i % 3])
        box(x1 - 4.0, BARGE, (z0 + 0.5) if north else z1 - 3.5, x1 - 1.0, BARGE + 2.4, (z0 + 3.5) if north else z1 - 0.5, "wall")
        if i < len(barges) - 1:
            pz = (122.0, 125.0) if north else (116.5, 119.5)
            box(x1, BARGE - 0.3, pz[0], barges[i + 1][0], BARGE, pz[1], "wood")
    labels.append(("BARGE LINE", 10, 132, 0))
    player_spawns.append((-20.0, BARGE, 124.5))
    add_loot("Barges", "crate", 10.0, BARGE, 117.0, table="field")


def _gallery_mole_boats():
    # The grain gallery (high, covered): from the headhouse at the quay to the ship loader beside the ship, small
    # windows, a door halfway out onto a balcony with a long ladder down to the pontoon
    with modeled("quay_front", -30.0, 0.0), kinded("gallery"):     # (shore art pass 1)
        gz0, gz1 = 42.0, 45.0
        gx0, gx1 = -38.0, LOADER[0]
        box(gx0, GALLERY - SLAB_T, gz0, gx1, GALLERY, gz1, "metal")
        wall("x", gz0, gx0, gx1, GALLERY, 2.6, "rust", [window(x, 1.2, 1.2, 2.0) for x in (-30.0, -18.0, 6.0, 16.0)]
             + [door(-4.0)], t=0.2)
        wall("x", gz1, gx0, gx1, GALLERY, 2.6, "rust", [window(x, 1.2, 1.2, 2.0) for x in (-24.0, -12.0, 0.0, 12.0)], t=0.2)
        box(gx0, GALLERY + 2.6, gz0 - 0.1, gx1, GALLERY + 2.85, gz1 + 0.1, "roof")
        for x in (-24.0, -8.0, 8.0):
            box(x - 0.5, SEABED, gz0 + 0.5, x + 0.5, GALLERY - SLAB_T, gz1 - 0.5, "rust")
        box(-6.0, GALLERY - SLAB_T, 40.4, -2.0, GALLERY, gz0, "metal")     # the balcony
        wall("z", -6.0, 40.4, gz0, GALLERY, 1.0, "rust", t=0.15)
        wall("z", -2.0, 40.4, gz0, GALLERY, 1.0, "rust", t=0.15)
        ladder(-4.0, 0.8, 40.3, 180, GALLERY - 0.8, "Gallery")
    labels.append(("GRAIN GALLERY", -8, 49, 0))
    # the ship loader: a stairwell tower against the ship's side, down to the main deck (a gap in the rail)
    with modeled("south_port", -90.0, 110.0):     # (art pass 5)
        open_stairs(LOADER[0], LOADER[1], [GALLERY, 11.0, 7.5, DECK])
        box(LOADER[0] + 8.0 - 0.1, DECK - SLAB_T, 53.0, SX0 + 0.6, DECK, 56.0, "metal", kind="plate")
        box(LOADER[0] + 3.0, GALLERY + 3.45, 44.0, LOADER[0] + 5.0, GALLERY + 12.0, 46.0, "rust", kind="mast")   # the loader's boom post
    footprints.append((LOADER[0], LOADER[1], LOADER[0] + 8.0, LOADER[1] + 14.0))
    labels.append(("LOADER", 18, 58, 0))
    # the pontoon under it, at the water (its float: crossings()): a ladder up the quay, a ladder up the ship's side
    ladder(QUAY + 0.2, 0.8, 39.0, 90, SHORE - 0.8, "Pontoon")
    ladder(SX0 - 0.4, 0.8, 38.5, -90, DECK - 0.8, "Pontoon")

    # The breakwater (north): a wide mole (level with the quay) from the north quay to a pad under the bow; a wave wall on the sea side,
    # the signal hut on its north half, broken concrete blocks across the south half
    mz0, mz1 = -130.0, -118.0
    with modeled("south_port", -90.0, 110.0), kinded("mole"):     # (art pass 4)
        box(QUAY, SEABED, mz0, 36.0, SHORE, mz1, "rock")
    with modeled("south_port", -90.0, 110.0), kinded("fence"):
        wall("x", mz0 + 0.4, QUAY, 60.0, SHORE, 2.6, "concrete", t=0.8)
    with modeled("south_port", -90.0, 110.0), kinded("signalhut"):
        room(-2.0, 8.0, mz0 + 0.8, -124.0, SHORE, 3.0, "wall", w=[door(-126.5)], e=[door(-126.5)], s=[window(3.0, 3.0)],
         roof="roof")
    with modeled("south_port", -90.0, 110.0):
        container(20.0, SHORE, -127.6, "x", "container_a", 2)
    for x, z, yaw, h in [(-18.0, -120.5, 30, 2.4), (-8.0, -122.0, -20, 2.0), (12.0, -120.0, 15, 2.6),
                         (22.0, -122.5, -35, 2.2), (30.0, -119.5, 40, 2.4), (-24.0, -126.0, 10, 2.2)]:
        with modeled("south_port", -90.0, 110.0), kinded("block"):
            obox(x, SHORE + h / 2, z, 3.4, h, 3.0, yaw, "concrete")
    with modeled("south_port", -90.0, 110.0), kinded("mole"):
        box(36.0, SEABED, mz0, 60.0, SHORE, SZ0 - 0.3, "rock")        # the pad under the bow
    labels.append(("BREAKWATER", 0, -134, 0))
    ladder(48.0, SHORE, SZ0 - 0.4, 180, FORECASTLE - SHORE, "Bow")
    with modeled("south_port", -90.0, 110.0):
        box(60.0, BOAT - 0.8, -128.0, 68.0, SHORE, -116.0, "wood", kind="boat_hull")      # the pilot cutter moored at the pad (deck level with it)
    # (0.38.7, owner: an extract at the end of the landing "that i can activate to open like the ship") shut until
    # its engine is started from the wheelhouse: the alarm sounds, it's ready 20 s later
    extracts.append(("BowBoat", "BOW PILOT BOAT", 64.0, SHORE, -120.0, "pilot_boat"))
    switches.append(("PilotBoatEngine", "pilot_boat", "Start the pilot boat's engine", 66.9, SHORE + 1.1, -119.0, 20.0))
    with modeled("south_port", -90.0, 110.0), kinded("wheelhouse"):
        room(61.5, 67.5, -123.0, -117.0, SHORE, 2.3, "wall", w=[door(-121.5)], s=[window(64.5, 2.0, 0.9, 1.9)], roof="roof")

    # The sea side (east): two boats moored against the hull, ladders up to the deck
    with modeled("south_port", -90.0, 110.0):     # (art pass 5)
        box(SX1 + 0.4, BOAT - 1.5, -96.0, SX1 + 9.0, BOAT, -80.0, "wood", kind="boat_hull")
        box(SX1 + 0.4, BOAT - 1.5, 40.0, SX1 + 11.0, BOAT, 60.0, "rust", kind="tug_hull")
        box(SX1 + 5.0, BOAT, 52.0, SX1 + 9.5, BOAT + 2.6, 58.0, "wall", kind="tug_house")    # the tug's wheelhouse
        box(SX1 + 3.0, BOAT, 40.3, SX1 + 10.6, BOAT + 2.2, 40.7, "wood", kind="timber")      # (a screen: the two boats' spawns saw each other)
    ladder(SX1 + 0.4, BOAT, -88.0, 90, DECK - BOAT, "SeaSide")
    ladder(SX1 + 0.4, BOAT, 50.0, 90, DECK - BOAT, "SeaSide")
    player_spawns.append((SX1 + 5.0, BOAT, -92.0))
    player_spawns.append((SX1 + 7.0, BOAT, 44.0))
    labels.append(("TUG", SX1 + 10, 50, 0))

    water_ladders()

    # The stern ladder down to a dinghy (an extract)
    with modeled("south_port", -90.0, 110.0):
        box(57.0, 0.2, SZ1 + 0.4, 63.0, 0.8, SZ1 + 6.0, "wood", kind="boat_hull")
    ladder(60.0, 0.8, SZ1 + 0.4, 0, DECK - 0.8, "Stern")
    # (0.38.7, owner: the ship's extract "isn't that risky at all ... could be higher up in the ship" -> the lifeboat on
    # the bridge tower's boat deck, tower()) the stern ladder and its dinghy stay, as a way on and off the ship
    with modeled("south_port", -90.0, 110.0):
        box(56.8, 0.8, SZ1 + 0.6, 57.2, 2.8, SZ1 + 6.0, "wood", kind="timber")              # the screen on the barge side
        box(56.8, 2.8, SZ1 + 1.8, 63.2, 3.0, SZ1 + 6.0, "roof", kind="canopy")              # the canopy (0.35.16: clear of a climber's head)


# ---------------------------------------------------------------------------------------------- the ship
# Openings in the decks
MOON = (38.0, 58.0, -9.0, 7.0)        # the moon pool: an open well from the drill floor down to the lab (0.33.2)
BOW_STAIRS = (44.0, 52.0, -88.0, -74.0)
TOWER_STAIRS = (54.0, 62.0, 76.0, 90.0)
HATCHES = [(42.0, 54.0, -50.0, -44.0), (42.0, 54.0, 24.0, 30.0)]
# (0.35.16: each stands at the inboard edge of its hatch and faces inboard, so you step off its top onto the hold's
# floor. Before, they were on the hull wall facing it, and at the top there was only the wall ahead.)
SIDE_LADDERS = [(SX0 + 1.9, -60.0, -90), (SX0 + 1.9, 50.0, -90), (SX1 - 1.9, -60.0, 90), (SX1 - 1.9, 50.0, 90)]
SERVICE_TUBE = (46.0, 48.4, -65.4, -63.0)
# (0.35.3, owner: "stair cases going up and down near the front/backs of the ship") both stairwells carry on down from
# the engine room deck to the lab's lower deck: four short flights, so the bottom landing is on the south end
# (0.40.96, owner: "the stairway loops are bad game design") the second landing is level with the lab's upper deck (LAB1),
# a door onto it halfway down
def lab_flights():
    return [(HULL_B + LAB1) / 2, LAB1, (LAB1 + LAB2) / 2, LAB2]
# (0.33.7) ramps down through the main deck into the hold's side passages (x0, x1, z at the deck, z at the hold floor):
# aft on the sea side, forward on the port side
COMPANIONS = [(62.8, 65.4, 54.0, 72.0), (30.6, 33.2, -58.0, -40.0)]
# (0.40.96, owner: "a blasted part of the boat because of the failed science experiment lore") the blast: Raijin's tank burst,
# and it went up through the engine room, the hold and the main deck and out of the port side. The holes in each deck
# (x0, x1, z0, z1) and the bent deck plates you climb between them: (x0, x1, y at the top, z there, y at the foot, z there).
# The last one hangs over Raijin's hall: from its end you drop in, and there's no way back up it.
BLAST_DECK = [(37.0, 44.0, 56.0, 68.0), (30.25, 37.0, 57.0, 64.5), (44.0, 45.5, 58.5, 63.0), (38.5, 42.5, 54.8, 56.0)]
BLAST_HOLD = [(45.0, 51.5, 57.5, 66.0), (51.5, 52.8, 59.0, 62.5), (43.8, 45.0, 60.0, 63.5)]
BLAST_ENGINE = [(44.8, 51.2, 48.0, 56.5), (43.6, 44.8, 50.0, 54.0), (51.2, 52.4, 51.5, 55.5)]
BLAST_SIDE = (57.0, 64.5, 0.6)        # the gap in the port side: z0, z1, its sill (over the waterline)
BENT = [(39.8, 43.8, DECK, 68.0, HULL_A, 56.0), (45.5, 49.5, HULL_A, 66.0, HULL_B, 59.5),
        (45.8, 50.2, HULL_B, 56.5, -13.7, 49.2)]
BOAT_DOORS = (-84.0, 44.0)     # hull doors at the launch and the tug (the sea side), z


def hole(r, pad=0.0):
    return (r[0] - pad, r[1] + pad, r[2] - pad, r[3] + pad)


def ship():
    footprints.append((SX0, BOW_Z, SX1, STERN_Z))      # (0.36.17: the map screen shows the shaped bow and stern too)
    footprints.extend((48.0 - half, za, 48.0 + half, zb) for za, zb, half in hull_strips(SZ0, SZ1, 1.5))
    labels.append(("LEVIATHAN", 48, 30, 1))
    # (art step 1, model leviathan_hull: the hull's outside, the main deck, the drill floor)
    with modeled("leviathan_hull", 48.0, 0.0):
        hull_sides()
    with modeled("site_zero", 48.0, 0.0):    # (art step 4: the keel plate, under the lab's floors)
        hull_slab(LAB2 - SLAB_T, "hull")
    # (art step 3, model below_decks: the hold deck and the engine room deck, their furniture)
    with modeled("below_decks", 48.0, 0.0):
        hull_inside()
        below_props()
    with modeled("leviathan_hull", 48.0, 0.0):
        main_deck()


def hull_sides():
    # The hull's sides and ends, from the bottom to the rail above the main deck
    bottom = LAB2 - 2 * SLAB_T      # (0.35.2) the hull goes down round the lab decks
    top = DECK + BULWARK
    h = top - bottom
    gang = (0.0, 4.0, DECK - bottom, top - bottom)              # the gangway's gap in the rail
    hull_door = (5.8, 2.0, PIER - bottom, PIER - bottom + DOOR_H)  # from the pipe gallery into the hold's west passage
    west_gaps = [(38.5, 1.4, DECK - bottom, top - bottom), (54.5, 3.0, DECK - bottom, top - bottom),
                 (crane_line(SX0), 5.0, DECK - bottom, top - bottom)]   # pontoon, loader, the fallen crane
    blown = ((BLAST_SIDE[0] + BLAST_SIDE[1]) / 2, BLAST_SIDE[1] - BLAST_SIDE[0], BLAST_SIDE[2] - bottom, top - bottom)
    wall("z", SX0, BOW_Z, STERN_Z, bottom, h, "hull", [gang, hull_door, blown] + west_gaps, t=0.5)
    sea_gaps = [(z, 1.4, DECK - bottom, top - bottom) for z in (-88.0, 50.0)]
    sea_gaps += [(z, 2.0, BOAT - bottom, BOAT - bottom + DOOR_H) for z in BOAT_DOORS]   # (0.33.7) hull doors off the boats
    wall("z", SX1, BOW_Z, STERN_Z, bottom, h, "hull", sea_gaps, t=0.5)
    stern_ramp = (48.0, 8.0, BARGE - SLAB_T - bottom, DECK - 0.5 - bottom)   # (0.33.7: from the barge deck up, shut below the waterline)
    stern_gap = (60.0, 1.4, DECK - bottom, top - bottom)
    wall("x", SZ1, SX0 + STERN_R, SX1 - STERN_R, bottom, h, "hull", [stern_ramp, stern_gap], t=0.5)   # the transom
    # the bow: higher, round the forecastle; the stem's flat front, the bow ladder's gap in its rail
    wall("x", SZ0, 48.0 - STEM, 48.0 + STEM, bottom, FORECASTLE + BULWARK - bottom, "hull",
         [(48.0, 1.4, FORECASTLE - bottom, FORECASTLE + BULWARK - bottom)], t=0.5)
    for x in (SX0, SX1):
        wall("z", x, BOW_Z, -90.0, DECK + BULWARK, FORECASTLE - DECK, "hull", t=0.5)
    # (0.36.17) the shaped bow and the stern's rounded corners: the plate in straight pieces along the outline
    for line, high in ((BOW_LINE, FORECASTLE + BULWARK), (STERN_LINE, top)):
        for side in (-1, 1):
            for (ha, za), (hb, zb) in zip(line, line[1:]):
                xa, xb = 48.0 + side * ha, 48.0 + side * hb
                length = math.hypot(xb - xa, zb - za)
                obox((xa + xb) / 2, (bottom + high) / 2, (za + zb) / 2, 0.5, high - bottom, length + 0.1,
                     math.degrees(math.atan2(xb - xa, zb - za)), "hull", kind="hull_curve")


def hull_inside():
    # Hull B: pump room forward, the bilge, the engine room aft
    hull_slab(HULL_B, "metal", holes=[hole(MOON), hole(BOW_STAIRS), hole(TOWER_STAIRS), hole(SERVICE_TUBE)] + BLAST_ENGINE)
    # (0.40.96, owner picked "hotel and ship" for the long halls: 209 m clear down this deck) five bulkheads, no two doors in line
    for z, doors in ((-56.0, (34.0, 56.0)), (-34.0, (45.0, 62.0)), (12.0, (38.0, 57.0)), (30.0, (42.5, 62.0)), (68.4, (34.0, 48.0))):
        wall("x", z, SX0, SX1, HULL_B, HULL_A - SLAB_T - HULL_B, "metal", [door(x, 2.0) for x in doors])
    labels.append(("PUMP ROOM", 48, -80, 0))
    labels.append(("ENGINE ROOM", 48, 70, 0))
    for z in (44.0, 62.0, 80.0):        # the engines (cover; the aft one stands clear of the tower stairs)
        box(38.0, HULL_B, z - 3, 44.0, HULL_B + 2.4, z + 3, "rust")
        ex = 46.0 if z > 70 else 52.0
        box(ex, HULL_B, z - 3, ex + 6.0, HULL_B + 2.4, z + 3, "rust")
    box(62.0, HULL_B, 96.0, 65.5, HULL_B + 2.0, 100.0, "metal")   # the sub bay's power switch cabinet
    switches.append(("SubBayPower", "sub_bay", "Turn on the sub bay power", 61.7, HULL_B + 1.1, 98.0))
    labels.append(("SUB BAY POWER", 60, 98, 0))
    add_loot("EngineRoom", "crate", 47.0, HULL_B, 95.0, table="crate")
    add_loot("EngineRoom", "locker", 65.2, HULL_B, 90.0, -90)
    add_loot("PumpRoom", "crate", 36.0, HULL_B, -96.0)
    for z in (-40.0, -20.0, 8.0, 18.0):   # the bilge's tanks
        box(33.0, HULL_B, z - 2, 36.0, HULL_B + 2.0, z + 2, "rust")
        box(60.0, HULL_B, z - 2, 63.0, HULL_B + 2.0, z + 2, "rust")

    # Hull A (the cargo hold): side passages down both sides, the hold in the middle, workshops aft
    hull_slab(HULL_A, "metal", holes=[hole(MOON), hole(BOW_STAIRS), hole(TOWER_STAIRS)] + BLAST_HOLD
         + [(SX0 + 0.25 if x < 48 else x, x if x < 48 else SX1 - 0.25, z - 0.8, z + 0.8) for x, z, yaw in SIDE_LADDERS])
    for x, z, yaw in SIDE_LADDERS:
        ladder(x, HULL_B, z, yaw, HULL_A - HULL_B, "SideLadder", hook=False)
    hold_h = DECK - SLAB_T - HULL_A
    doors_w = [door(z, 2.0) for z in (-80.0, -60.0 + 3, -36.0, -18.0, 16.0, 40.0, 60.0)]
    wall("z", 36.0, -92.0, 74.0, HULL_A, hold_h, "metal", doors_w[:-1] + [((BLAST_SIDE[0] + BLAST_SIDE[1]) / 2, 7.5, 0.0, hold_h)])
    wall("z", 60.0, -92.0, 74.0, HULL_A, hold_h, "metal", doors_w)
    wall("x", -92.0, SX0, SX1, HULL_A, hold_h, "metal", [door(33.0, 2.0), door(40.0, 2.0), door(63.0, 2.0)])
    wall("x", 74.0, SX0, SX1, HULL_A, hold_h, "metal", [door(33.0, 2.0), door(48.0, 4.0), door(63.0, 2.0)])
    # (0.40.96) bulkheads across the side passages (166 m clear before), their doors on alternate sides: (x0, x1, z, door)
    for x0, x1, z, dx in ((30.25, 35.85, -67.0, 34.6), (30.25, 35.85, -20.5, 31.5), (30.25, 35.85, 27.0, 34.6),
                          (60.15, 65.75, -63.0, 63.0), (60.15, 65.75, -21.5, 61.4), (60.15, 65.75, 12.0, 64.5),
                          (60.15, 65.75, 52.0, 61.4)):
        wall("x", z, x0, x1, HULL_A, hold_h, "metal", [door(dx, 2.0)])
    # the bent decks: from the main deck down to the hold, and from the hold down to the engine room
    for x0, x1, ya, za, yb, zb in BENT:
        ramp(((x0 + x1) / 2, ya, za), ((x0 + x1) / 2, yb, zb), x1 - x0, "metal")
        _model[-1]["boxes"][-1] = (_model[-1]["boxes"][-1][0], "bent_deck")
    labels.append(("CARGO HOLD", 48, -30, 0))
    # the pipe gallery's hull door lands on a platform in the west passage, a ramp takes you down
    box(SX0 + 0.25, PIER - SLAB_T, 3.0, 35.75, PIER, 8.0, "metal")
    ramp((34.4, PIER, 8.0), (34.4, HULL_A, 23.0), 2.7, "metal")
    # the hold's containers: a maze of stacks, two stacks under each hatch to land on
    # (0.36.20, owner: containers don't make sense in a drillship's hold) the same stacks, now the ship's own cargo:
    # riser pipe on frames, pallets of drilling mud, Exion's equipment crates. The first stack is 5.4 m long and a
    # little west: it was 15 cm into the bow stairwell's wall.
    stacks = [(40.7, -82, 1), (56, -78, 2), (45, -66, 1), (55, -62, 2), (40, -56, 2), (45, -47, 2), (51, -40, 1),
              (39, -32, 1), (55, -28, 2), (44, -20, 2), (52, -14, 1), (40, 14, 1), (52, 16, 2), (45, 27, 2), (51, 36, 1),
              (40, 44, 2), (56, 50, 1), (56.5, 62, 2), (56, 69, 1)]
    for i, (x, z, high) in enumerate(stacks):
        container(x, HULL_A, z, "z" if i % 2 else "x", ("container_a", "container_b", "container_c")[i % 3], high,
                  kind=("risers", "mud", "equip")[i % 3], length=5.4 if i == 0 else 6.0)
    # (0.40.96) crates against the long bulkheads: you could see all 166 m along them
    for x0, x1, z0, col in ((57.5, 59.8, -72.0, "container_a"), (57.5, 59.8, -45.0, "container_c"), (57.5, 59.8, 27.0, "container_b"),
                            (36.2, 38.5, -46.0, "container_b"), (36.2, 38.5, 21.0, "container_c"), (36.2, 38.5, 49.5, "container_a")):
        box(x0, HULL_A, z0, x1, HULL_A + 2.6, z0 + 3.0, col, kind="equip")
    for i, (x, z) in enumerate([(48, -72), (37.5, -24), (57.5, 10), (49, 46), (38, 64), (56, -50)]):
        add_loot("Hold", "crate", x, HULL_A, z, 90 * (i % 2))
    # workshops aft, under the tower; the stern ramp up to the last barge
    stern_shop()
    add_loot("Workshop", "crate", 40.0, 0.0, 80.0, table="crate")
    add_loot("Workshop", "locker", 64.6, HULL_A, 100.0, -90)
    # (0.33.7) the ramp stays inside the hull and meets the stern door at barge height; a bridge plate crosses to
    # the barge. Before, the door was cut down to the hold floor, under the water.
    ramp((48.0, HULL_A, 96.0), (48.0, BARGE, SZ1 - 0.6), 7.6, "metal")
    box(44.2, BARGE - SLAB_T, SZ1 - 0.6, 51.8, BARGE, SZ1 + 2.6, "metal")
    for x in (44.2, 51.8):
        box(x - 0.1, BARGE, SZ1 - 0.6, x + 0.1, BARGE + 1.0, SZ1 + 2.6, "rust")   # (0.40.55: from the top of the ramp's rails)
    labels.append(("WORKSHOPS", 52, 90, 0))


def stern_shop():
    """(owner: "this back part of riptide with this wall ... is so awkward") The stern workshop: one tall room on two
    levels instead of two halls and a wall that ended in the open. A gallery at y 0 down the port side with the
    foreman's office at its forward end, a bridge across to the tower stairs' half landing, and on to the roof of the
    paint store on the starboard side. Up by the stair aft, the ladder, or the tower stairs."""
    top = DECK - SLAB_T
    slab(30.25, 37.0, 74.15, 96.5, 0.0, "metal")                      # the gallery
    slab(37.0, 53.85, 87.2, 89.8, 0.0, "metal")                       # the bridge
    slab(51.4, 53.85, 89.8, 92.6, 0.0, "metal")                       # and on, round the stairwell's corner
    slab(51.4, 55.4, 92.6, 95.2, 0.0, "metal")
    slab(55.4, 65.75, 92.6, 103.0, 0.0, "metal")                      # the paint store's roof
    ramp((31.8, 0.0, 96.5), (31.8, HULL_A, 104.5), 2.9, "metal")      # the stair aft
    ladder(37.42, HULL_A, 84.5, 90, 4.0, "SternGallery")
    ladder(60.0, HULL_A, 103.42, 0, 4.0, "SternGallery")
    for z in (80.8, 87.4, 93.6):                                      # the gallery's posts
        box(36.6, HULL_A, z - 0.16, 36.92, -SLAB_T, z + 0.16, "hull")
    for x, z in ((45.5, 89.5), (51.6, 95.0)):
        box(x - 0.16, HULL_A, z - 0.16, x + 0.16, -SLAB_T, z + 0.16, "hull")
    # the foreman's office: a door aft, a long window over the shop floor
    wall("x", 81.0, 30.25, 37.0, 0.0, top, "metal", [door(33.4)])
    wall("z", 36.85, 74.15, 80.85, 0.0, top, "metal", [window(77.5, 4.4, 1.0, 2.4)])
    # the paint store: a door from the starboard passage, a door onto the shop floor
    wall("x", 92.75, 55.4, 65.75, HULL_A, 3.75, "metal", [door(63.8)])
    wall("x", 102.85, 55.4, 65.75, HULL_A, 3.75, "metal")
    wall("z", 55.55, 92.9, 102.7, HULL_A, 3.75, "metal", [door(99.6)])


# (art step 3) Below decks' furniture: (kind, x0, x1, z0, z1, floor, height), drawn as the real thing by
# make_riptide_below.py inside each solid box. Along the hull in the side passages (clear of the ladders, the
# companionways, the pier platform and the AI's spots, leaving at least 4 m to walk), and (owner: "dont be afraid")
# out in the hold, the workshops, the pump room, the tank deck and the engine room, each at least 2 m from the walls,
# the containers, the loot and each other, so people and the AI walk round them (the navigation is baked round them).
BELOW_PROPS = [
    # the port (west) side passage
    ("shelves", 30.3, 30.9, -88.0, -84.0, HULL_A, 2.1), ("drums", 30.3, 31.1, -78.0, -75.0, HULL_A, 1.0),
    ("tool_cab", 30.3, 30.9, -70.0, -67.6, HULL_A, 1.6), ("crates", 34.55, 35.75, -24.0, -21.0, HULL_A, 1.4),
    ("shelves", 30.3, 30.9, -14.0, -9.0, HULL_A, 2.1), ("drums", 30.3, 31.1, 28.0, 31.0, HULL_A, 1.0),
    ("shelves", 30.3, 30.9, 34.0, 38.0, HULL_A, 2.1), ("crates", 34.55, 35.75, 70.8, 73.4, HULL_A, 1.4),
    ("tool_cab", 30.3, 30.9, 68.0, 70.4, HULL_A, 1.6),
    # (ship detail pass, owner 2026-11-22: the passages were "big open hallways") stores along the bulkhead side too,
    # never beside one across the passage (4 m to walk), clear of the doors, the companionway, the pier ramp's foot
    ("shelves", 35.15, 35.75, -89.5, -85.5, HULL_A, 2.1), ("drums", 34.95, 35.75, -74.0, -71.0, HULL_A, 1.0),
    ("crates", 34.55, 35.75, -66.0, -63.5, HULL_A, 1.4), ("tool_cab", 35.15, 35.75, -28.5, -26.1, HULL_A, 1.6),
    ("shelves", 35.15, 35.75, -8.0, -4.0, HULL_A, 2.1), ("crates", 34.55, 35.75, 44.5, 47.0, HULL_A, 1.4),
    ("crates", 30.3, 31.5, -36.0, -33.5, HULL_A, 1.4), ("drums", 30.3, 31.1, -3.0, 0.0, HULL_A, 1.0),
    ("drums", 30.3, 31.1, 40.5, 43.5, HULL_A, 1.0),
    # the starboard (east) side passage
    ("shelves", 65.1, 65.7, -88.0, -84.0, HULL_A, 2.1), ("crates", 64.5, 65.7, -76.0, -73.0, HULL_A, 1.4),
    ("drums", 64.9, 65.7, -44.0, -41.0, HULL_A, 1.0), ("tool_cab", 65.1, 65.7, -30.0, -27.6, HULL_A, 1.6),
    ("shelves", 65.1, 65.7, -16.0, -11.0, HULL_A, 2.1), ("drums", 64.9, 65.7, 20.0, 23.0, HULL_A, 1.0),
    ("crates", 64.5, 65.7, 30.0, 33.0, HULL_A, 1.4), ("shelves", 65.1, 65.7, 36.0, 40.0, HULL_A, 2.1),
    ("crates", 60.25, 61.45, -53.5, -51.0, HULL_A, 1.4), ("drums", 60.25, 61.05, -33.5, -30.5, HULL_A, 1.0),
    ("tool_cab", 60.25, 60.85, -10.0, -7.6, HULL_A, 1.6), ("shelves", 60.25, 60.85, -3.0, 1.0, HULL_A, 2.1),
    ("shelves", 60.25, 60.85, 18.5, 22.5, HULL_A, 2.1), ("drums", 60.25, 61.05, 45.5, 48.5, HULL_A, 1.0),
    ("tool_cab", 65.1, 65.7, -50.0, -47.6, HULL_A, 1.6), ("drums", 64.9, 65.7, 3.0, 6.0, HULL_A, 1.0),
    # out in the cargo hold, between the container stacks
    ("crates", 38.2, 39.6, -70.0, -68.6, HULL_A, 1.4), ("drums", 49.5, 50.3, -55.6, -53.2, HULL_A, 1.0),
    ("reel", 47.6, 49.0, -31.5, -29.5, HULL_A, 1.4), ("forklift", 41.8, 43.1, 33.0, 35.6, HULL_A, 2.1),
    ("crates", 55.0, 57.0, 57.0, 58.4, HULL_A, 1.4), ("drums", 38.2, 39.0, 69.8, 71.8, HULL_A, 1.0),
    # the workshops under the tower: the machine shop (west), the workshop and the stern ramp (east)
    ("bench", 30.3, 31.1, 84.0, 89.0, HULL_A, 0.9), ("tool_cab", 30.3, 30.9, 91.0, 93.4, HULL_A, 1.6),
    ("shelves", 37.0, 41.0, 74.3, 74.9, HULL_A, 2.1), ("lathe", 33.9, 35.1, 82.0, 86.0, HULL_A, 1.3),
    ("machine", 34.2, 36.0, 90.0, 92.2, HULL_A, 1.4), ("thruster", 46.2, 49.8, 81.6, 83.8, HULL_A, 3.5),
    ("shaft", 39.6, 40.8, 78.0, 83.4, HULL_A, 1.1), ("crates", 39.4, 41.2, 93.6, 95.0, HULL_A, 1.1),
    ("drums", 41.6, 42.4, 97.6, 100.0, HULL_A, 1.0), ("crates", 47.4, 49.4, 91.4, 92.8, HULL_A, 1.1),
    ("desk", 33.0, 35.4, 76.6, 77.4, 0.0, 0.76), ("files", 30.3, 30.9, 78.6, 80.4, 0.0, 1.3),
    ("tool_cab", 30.3, 30.9, 86.0, 88.4, 0.0, 1.6), ("crates", 34.6, 36.4, 91.6, 93.0, 0.0, 1.1),
    ("crates", 57.4, 59.4, 97.2, 98.6, 0.0, 1.1), ("shelves", 57.0, 61.0, 93.0, 93.6, HULL_A, 2.1),
    ("drums", 57.0, 57.8, 94.6, 97.0, HULL_A, 1.0),
    ("bench", 42.6, 43.8, 85.0, 88.6, HULL_A, 0.9), ("shelves", 50.4, 53.4, 74.3, 74.9, HULL_A, 2.1),
    ("crates", 51.4, 53.2, 81.0, 82.8, HULL_A, 1.4),
    ("generator", 59.2, 61.7, 97.4, 100.4, HULL_A, 1.6),
    # the pump room: two rows of pumps, a manifold, the switchboard, tanks along the hull
    ("machine", 37.5, 39.3, -84.0, -81.8, HULL_B, 1.4), ("machine", 37.5, 39.3, -72.0, -69.8, HULL_B, 1.4),
    ("machine", 58.0, 59.8, -86.0, -83.8, HULL_B, 1.4), ("machine", 58.5, 60.3, -72.0, -69.8, HULL_B, 1.4),
    ("manifold", 50.0, 54.0, -60.5, -59.7, HULL_B, 1.3), ("panel", 39.0, 43.0, -56.75, -56.15, HULL_B, 2.0),
    ("tank", 30.3, 31.9, -80.0, -78.4, HULL_B, 2.6), ("tank", 64.1, 65.7, -80.0, -78.4, HULL_B, 2.6),
    # the tank deck (the ballast tanks, the moon pool's well)
    ("machine", 47.1, 48.9, -40.0, -37.8, HULL_B, 1.4), ("manifold", 44.0, 52.0, -30.6, -29.8, HULL_B, 1.3),
    ("panel", 39.0, 43.0, -55.85, -55.25, HULL_B, 2.0), ("drums", 52.0, 52.8, 18.0, 20.4, HULL_B, 1.0),
    ("shelves", 30.3, 30.9, -30.0, -26.0, HULL_B, 2.1), ("generator", 40.0, 42.5, -48.0, -45.0, HULL_B, 1.6),
    ("crates", 54.0, 56.0, -48.0, -46.6, HULL_B, 1.4), ("reel", 40.0, 41.4, 18.0, 20.0, HULL_B, 1.4),
    ("crates", 40.0, 42.0, -20.0, -18.6, HULL_B, 1.4), ("machine", 54.5, 56.3, -21.0, -18.8, HULL_B, 1.4),
    # the engine room: the control desk, switchboards, a bench and stores along the hull, the generator aft
    ("console", 44.0, 50.0, 30.15, 31.05, HULL_B, 0.85), ("panel", 65.15, 65.75, 62.0, 68.0, HULL_B, 2.0),
    ("panel", 30.25, 30.85, 60.0, 66.0, HULL_B, 2.0), ("bench", 30.3, 31.1, 72.0, 77.0, HULL_B, 0.9),
    ("shelves", 30.3, 30.9, 84.0, 88.0, HULL_B, 2.1), ("generator", 38.0, 40.5, 92.0, 95.0, HULL_B, 1.6),
    ("drums", 34.0, 34.8, 98.0, 100.4, HULL_B, 1.0), ("manifold", 34.0, 38.0, 54.0, 54.8, HULL_B, 1.3),
]


# (0.42.0, owner: the ship's inside is "so barren") The engine deck's rooms were floors with a few pumps far apart: plant
# that belongs there, in groups, and the propeller shaft down the SHAFT ROOM (broken in the middle: you walk through). The
# fore peak was four bare walls: the anchors' windlass and their chain.
BELOW_LIFE = [
    # the fore peak
    ("windlass", 45.4, 50.6, -98.4, -96.2, HULL_A, 1.5), ("chain", 41.4, 43.4, -97.4, -95.4, HULL_A, 0.9),
    ("chain", 52.6, 54.6, -97.4, -95.4, HULL_A, 0.9), ("shelves", 43.0, 47.0, -92.8, -92.2, HULL_A, 2.1),
    ("reel", 50.4, 52.4, -93.6, -92.2, HULL_A, 1.4),
    # the pump room
    ("manifold", 37.9, 38.7, -80.0, -74.0, HULL_B, 1.3), ("manifold", 58.8, 59.6, -82.0, -74.0, HULL_B, 1.3),
    ("boiler", 62.4, 65.4, -91.0, -86.4, HULL_B, 2.8), ("filter", 34.0, 36.6, -89.6, -88.0, HULL_B, 2.2),
    ("filter", 40.0, 42.6, -91.6, -90.0, HULL_B, 2.2), ("console_n", 44.0, 50.0, -57.05, -56.2, HULL_B, 0.85),
    ("bench", 30.3, 31.1, -72.0, -67.0, HULL_B, 0.9), ("tool_cab", 30.3, 30.9, -66.95, -64.55, HULL_B, 1.6),
    ("shelves", 65.1, 65.7, -73.0, -68.0, HULL_B, 2.1), ("crates", 49.0, 51.0, -71.4, -70.0, HULL_B, 1.4),
    ("drums", 62.0, 64.1, -66.0, -64.6, HULL_B, 1.0), ("machine", 38.6, 40.4, -65.4, -63.2, HULL_B, 1.4),
    # the fore tanks
    ("filter", 54.2, 56.8, -41.0, -39.4, HULL_B, 2.2), ("shelves", 65.1, 65.7, -54.0, -49.0, HULL_B, 2.1),
    ("tool_cab", 30.3, 30.9, -52.0, -49.6, HULL_B, 1.6), ("drums", 34.6, 36.7, -48.6, -47.2, HULL_B, 1.0),
    ("machine", 60.4, 62.2, -48.6, -46.4, HULL_B, 1.4), ("panel", 50.0, 55.0, -34.8, -34.2, HULL_B, 2.0),
    ("manifold", 47.6, 48.4, -52.0, -46.0, HULL_B, 1.3),
    # the tank deck
    ("boiler", 38.6, 41.6, -30.6, -26.0, HULL_B, 2.8), ("filter", 55.0, 57.6, -30.8, -29.2, HULL_B, 2.2),
    ("manifold", 37.4, 38.2, -18.0, -11.0, HULL_B, 1.3), ("bench", 30.3, 31.1, -13.0, -8.0, HULL_B, 0.9),
    ("tool_cab", 30.3, 30.9, -7.95, -5.55, HULL_B, 1.6), ("shelves", 65.1, 65.7, -31.0, -26.0, HULL_B, 2.1),
    ("reel", 47.6, 49.0, -14.6, -12.6, HULL_B, 1.4), ("crates", 62.4, 64.4, -12.0, -10.6, HULL_B, 1.4),
    ("machine", 61.4, 63.2, -4.0, -1.8, HULL_B, 1.4), ("drums", 64.8, 65.6, 0.4, 2.8, HULL_B, 1.0),
    # the aft tanks
    ("machine", 47.1, 48.9, 23.6, 25.8, HULL_B, 1.4), ("manifold", 43.0, 51.0, 20.6, 21.4, HULL_B, 1.3),
    ("filter", 55.4, 58.0, 24.6, 26.2, HULL_B, 2.2), ("bench", 30.3, 31.1, 22.4, 27.0, HULL_B, 0.9),
    ("shelves", 65.1, 65.7, 22.4, 27.0, HULL_B, 2.1), ("crates", 47.0, 49.0, 12.3, 13.7, HULL_B, 1.4),
    # the engine room
    ("boiler", 61.6, 64.6, 34.0, 38.6, HULL_B, 2.8), ("filter", 31.4, 34.0, 36.0, 37.6, HULL_B, 2.2),
    ("bench", 46.4, 49.6, 43.6, 44.8, HULL_B, 0.9), ("bench", 30.3, 31.1, 39.6, 44.6, HULL_B, 0.9),
    ("tool_cab", 65.1, 65.7, 53.0, 55.4, HULL_B, 1.6), ("crates", 61.0, 63.0, 44.6, 46.0, HULL_B, 1.4),
    ("generator", 60.6, 63.1, 57.6, 60.6, HULL_B, 1.6), ("machine", 33.6, 35.4, 56.6, 58.8, HULL_B, 1.4),
    ("drums", 45.8, 47.9, 33.6, 35.0, HULL_B, 1.0),
    # the shaft room
    ("shaft", 48.4, 49.6, 83.0, 90.4, HULL_B, 1.15), ("shaft", 48.4, 49.6, 93.0, 103.4, HULL_B, 1.15),
    ("filter", 42.6, 45.2, 97.6, 99.2, HULL_B, 2.2), ("crates", 57.0, 59.0, 95.0, 96.4, HULL_B, 1.4),
    ("tool_cab", 65.1, 65.7, 78.6, 81.0, HULL_B, 1.6), ("bench", 38.0, 41.0, 72.6, 73.8, HULL_B, 0.9),
    ("reel", 52.6, 54.0, 98.6, 100.6, HULL_B, 1.4), ("boiler", 32.4, 35.4, 90.2, 94.8, HULL_B, 2.8),
    ("panel", 65.15, 65.75, 70.0, 75.0, HULL_B, 2.0), ("machine", 53.0, 54.8, 71.4, 73.6, HULL_B, 1.4),
    # the stern workshop: the office and the gallery (y 0), the paint store, the floor behind the stern ramp
    ("chair_s", 33.9, 34.45, 75.85, 76.4, 0.0, 0.9), ("shelves", 32.0, 35.0, 74.25, 74.85, 0.0, 2.1),
    ("cooler", 36.05, 36.55, 80.2, 80.7, 0.0, 1.4), ("bench", 30.3, 31.1, 90.0, 94.0, 0.0, 0.9),
    ("shelves", 65.1, 65.7, 94.0, 98.0, HULL_A, 2.1), ("drums", 58.0, 60.4, 101.7, 102.5, HULL_A, 1.0),
    ("crates", 62.4, 64.4, 101.2, 102.6, HULL_A, 1.4), ("chain", 37.6, 39.6, 103.6, 105.6, HULL_A, 0.9),
    ("crates", 41.4, 43.4, 105.4, 106.8, HULL_A, 1.4), ("reel", 54.6, 56.0, 105.4, 107.4, HULL_A, 1.4),
]


def below_props():
    for kind, x0, x1, z0, z1, y, h in BELOW_PROPS + BELOW_LIFE:
        box(x0, y, z0, x1, y + h, z1, "metal" if kind != "crates" else "wood", kind=kind)


def main_deck():
    # The main deck: the moon pool deckhouse, the derrick, cranes and containers, the forecastle
    hull_slab(DECK, "metal", z0=-90.0,
         holes=[hole(MOON), hole(BOW_STAIRS), hole(TOWER_STAIRS)] + HATCHES + BLAST_DECK + [(x0, x1, min(za, zb), max(za, zb)) for x0, x1, za, zb in COMPANIONS])
    # (0.33.7, owner: more ways down a floor) companionways: a ramp down through the deck into each side passage of
    # the hold, railed on the open sides; and a hull door off each moored boat onto a landing with a ramp down
    for x0, x1, za, zb in COMPANIONS:
        ramp(((x0 + x1) / 2, DECK, za), ((x0 + x1) / 2, HULL_A, zb), x1 - x0, "metal")
        inboard = x1 if x0 < 48 else x0
        wall("z", inboard, min(za, zb), max(za, zb), DECK, 1.0, "rust", t=0.15)
        wall("x", zb, x0, x1, DECK, 1.0, "rust", t=0.15)
        # (0.36.29, owner: the rail "runs flat instead of following the slope") a rail down the ramp's open side
        # too, 1 m over the ramp all the way down, just inside the deck's guard (which stays: it guards the hole)
        rx = inboard - 0.17 if x0 < 48 else inboard + 0.17
        ramp((rx, DECK + 1.0, za), (rx, HULL_A + 1.0, zb), 0.15, "rust", t=1.0)
    for z in BOAT_DOORS:
        dz = 1 if z < 0 else -1          # the ramp runs away from the nearest end of the hold
        box(60.25, BOAT - SLAB_T, z - 2.5, SX1 - 0.25, BOAT, z + 2.5, "metal")
        ramp((61.7, BOAT, z + 2.5 * dz), (61.7, HULL_A, z + 17.5 * dz), 2.7, "metal")
    hull_slab(DECK, "metal", z1=-90.0)
    for x0, x1, z0, z1 in HATCHES:   # a low coaming round each open hatch
        room(x0 - 0.3, x1 + 0.3, z0 - 0.3, z1 + 0.3, DECK, 0.5, "rust", t=0.3)
    labels.append(("HATCHES", 48, -54, 0))
    # the forecastle: a raised deck over the bow store, a ramp up
    hull_slab(FORECASTLE, "metal", holes=[(SX0, 34.5, -93.5, -90.0)], z1=-90.0)
    wall("x", -90.0, 34.5, SX1, DECK, FORECASTLE - DECK - SLAB_T, "hull", [door(40.0, 2.0), door(58.0, 2.0)])
    wall("x", -90.0, SX0, 34.5, FORECASTLE, BULWARK, "hull", [(32.2, 4.0, 0.0, BULWARK)])
    ramp((32.2, DECK, -80.0), (32.2, FORECASTLE, -93.5), 4.0, "metal")
    add_loot("BowStore", "crate", 39.0, DECK, -99.0)    # (0.36.17: in from the shaped bow's sides; were x 36 / 60, z -100)
    add_loot("BowStore", "crate", 57.0, DECK, -99.0)
    labels.append(("FORECASTLE", 48, -98, 0))
    # cranes and deck cargo (v3): pipe racks and containers placed so no lane runs the length of the deck; the
    # drill floor (drill_floor) roofs the middle and splits the deck in two
    for x, z in [(34.0, -62.0), (34.0, 30.0), (34.0, 52.0)]:
        box(x - 1.2, DECK, z - 1.2, x + 1.2, DECK + 9.0, z + 1.2, "rust")
        obox(x + 6, DECK + 9.4, z, 13.0, 0.8, 1.0, 0, "rust")
    for x0, z0, x1, z1 in [(38.0, -66.0, 52.0, -63.0), (44.0, -38.0, 47.0, -26.0)]:   # pipe racks
        box(x0, DECK, z0, x1, DECK + 2.0, z1, "rust")
    for i, (x, z, along, high) in enumerate([(36, -80, "z", 2), (59, -82, "x", 1), (60, -62, "z", 2), (64, -56, "z", 1),
                                             (36, -46, "z", 1), (60, -48, "z", 2), (54, -32, "x", 2), (40, -22, "x", 1),
                                             (63, -24, "x", 1), (40, 40, "z", 2), (56, 46, "x", 1), (50.4, 63, "z", 1),
                                             (58, 66, "z", 2), (34, 70, "z", 2), (50, 36, "x", 2), (59, 54, "x", 1),
                                             (32.5, 46, "z", 1)]):
        container(x, DECK, z, along, ("container_b", "container_a", "container_c")[i % 3], high)
    for i, (x, z) in enumerate([(51, -70), (37, 36), (52, 58)]):
        add_loot("Deck", "crate", x, DECK, z, 90 * (i % 2))
    labels.append(("MAIN DECK", 48, 46, 0))


def moon_pool():
    """The moon pool (0.33.2, owner: "not a huge staircase, endlessly turning corners"): an open well through the
    whole ship, from the drill floor down past the main deck, the hold and the engine room deck to the lab's dock
    (0.35.2: the dock is the next deck down, inside the hull). Railings round it on every deck. From the engine room
    deck two ramps go down round the trunk's walls, open to the middle, so you see who's above and below you. The
    riser (the drill pipe) hangs down the middle, with a catwalk out to it and a ladder down it: the fast, exposed
    way. The trunk opens wide onto the dock."""
    x0, x1, z0, z1 = MOON
    W = 2.6
    bottom = LAB1 - SLAB_T
    with modeled("site_zero", 48.0, 0.0):    # (art step 4: the trunk below the engine room deck is the lab's)
        # the trunk's walls, from the engine room deck down to the dock (0.35.2: one deck, the lab is inside the hull)
        h = HULL_B - SLAB_T - bottom
        wall("x", z0, x0, x1, bottom, h, "hull", t=0.4)
        wall("x", z1, x0, x1, bottom, h, "hull", [(48.0, 12.0, 0.0, 3.8)], t=0.4)       # wide open onto the dock
        wall("z", x0, z0, z1, bottom, h, "hull", t=0.4)
        wall("z", x1, z0, z1, bottom, h, "hull", t=0.4)
        # two ramps round the trunk's walls: along the north wall east, a landing, the east wall south to the dock's deck
        mid = (HULL_B + LAB1) / 2
        runs = [((x0, HULL_B, z0 + W / 2), (x1 - W, mid, z0 + W / 2)),
                ((x1 - W / 2, mid, z0 + W), (x1 - W / 2, LAB1, z1 - W))]
        for a, b in runs:
            ramp(a, b, W)
        box(x1 - W, mid - SLAB_T, z0, x1, mid, z0 + W, "metal")
    # posts along the open side of the runs, a hand rail and a mid rail joining them (0.40.55: the posts stood alone).
    # Each bar is its own thin box, so you still see and shoot between them.
    with modeled("south_port", -90.0, 110.0), kinded("rail_bar"):
        ix, iz = x1 - W, z0 + W                          # the runs' open sides, meeting at the landing's inside corner
        for a, b in [((x0, HULL_B, iz), (ix, mid, iz)), ((ix, mid, iz), (ix, LAB1, z1 - W))]:
            for i in range(8):
                px, py, pz = (p + (q - p) * i / 7 for p, q in zip(a, b))
                box(px - 0.05, py - 0.1, pz - 0.05, px + 0.05, py + 1.0, pz + 0.05, "rust")
            for up, t in ((1.0, 0.08), (0.5, 0.06)):
                ramp((a[0], a[1] + up, a[2]), (b[0], b[1] + up, b[2]), t, "rust", t=t)
    add_loot("LabWing", "crate", x0 + 1.5, LAB1, z1 - 1.5, 90)
    # the riser: the drill pipe down the middle, a catwalk out to it from the hull's bottom deck, a ladder down it
    with modeled("leviathan_hull", 48.0, 0.0):
        box(47.2, LAB1, -1.8, 48.8, 41.0, -0.2, "rust")
    with modeled("below_decks", 48.0, 0.0):    # (art step 3: the catwalk and the rails on the hull's decks)
        moon_rails(x0, x1, z0, z1, W)
    # (0.35.16: the ladder faces away from the pipe, at the hatch's south edge, so its top steps off onto the catwalk)
    ladder(48.0, LAB1, 1.2, 180, HULL_B - LAB1, "Riser", hook=False)
    labels.append(("MOON POOL", 48, -12, 0))
    with modeled("leviathan_hull", 48.0, 0.0):    # (art step 1: the rails on the open decks and the riser)
        for y in (DECK, DRILL):
            room(x0, x1, z0, z1, y, 1.1, "rust", t=0.15)


def moon_rails(x0, x1, z0, z1, W):
    slab(44.0, 52.0, -5.0, 3.0, HULL_B, "metal", holes=[(47.2, 48.8, -1.8, 1.2)])
    box(x0, HULL_B - SLAB_T, -2.2, 44.0, HULL_B, 0.2, "metal")
    wall("x", -5.0, 44.0, 52.0, HULL_B, 1.0, "rust", t=0.12)
    wall("x", 3.0, 44.0, 52.0, HULL_B, 1.0, "rust", t=0.12)
    wall("z", 52.0, -5.0, 3.0, HULL_B, 1.0, "rust", t=0.12)
    # railings round the well: on the hull's bottom deck (gaps for the first ramp and the catwalk), and above
    wall("x", z1, x0, x1, HULL_B, 1.0, "rust", t=0.15)
    wall("z", x0, z0, z1, HULL_B, 1.0, "rust", [(z0 + W / 2, W + 0.2, 0.0, 1.0), (-1.0, 2.6, 0.0, 1.0)], t=0.15)
    wall("z", x1, z0, z1, HULL_B, 1.0, "rust", t=0.15)
    room(x0, x1, z0, z1, HULL_A, 1.1, "rust", t=0.15)


def drill_floor():
    """The drill floor (v3): a deck at y 12 over the middle of the ship (x 30..66, z -14..14), the derrick on it, the
    driller's shack, pipe racks. It roofs the midship and splits the deck in two. Two ramps up (west side from the
    fore deck, east side from the aft deck); the moon pool's well goes down through the middle of it (0.33.2)."""
    x0, x1, z0, z1 = SX0 + 0.25, SX1 - 0.25, -14.0, 14.0
    slab(x0, x1, z0, z1, DRILL, "metal", holes=[hole(MOON)])
    for x, z in [(31.0, -13.0), (63.0, -13.0), (31.0, 11.0), (63.0, 11.0)]:
        box(x, DECK, z, x + 2.0, DRILL - SLAB_T, z + 2.0, "rust")
    wall("x", z0, x0, x1, DRILL, 1.1, "rust", [(33.0, 3.4, 0.0, 1.1)], t=0.2)
    wall("x", z1, x0, x1, DRILL, 1.1, "rust", [(63.0, 3.4, 0.0, 1.1)], t=0.2)
    wall("z", x0, z0, z1, DRILL, 1.1, "rust", t=0.2)
    wall("z", x1, z0, z1, DRILL, 1.1, "rust", t=0.2)
    ramp((33.0, DECK, -36.0), (33.0, DRILL, z0), 3.2, "metal")
    ramp((63.0, DECK, 36.0), (63.0, DRILL, z1), 3.2, "metal")
    for x, z in [(37.0, -10.0), (59.0, -10.0), (37.0, 8.0), (59.0, 8.0)]:   # the derrick, legs either side of the well
        box(x - 0.4, DRILL, z - 0.4, x + 0.4, 40.0, z + 0.4, "rust")
    box(36.6, 40.0, -10.4, 59.4, 41.0, 8.4, "rust")
    box(46.8, 41.0, -2.8, 49.2, 41.5, 0.8, "rust", kind="sheaves")   # (0.36.42) the sheaves' housing (drawn by derrick())
    room(44.0, 52.0, 8.5, 13.5, DRILL, 3.0, "wall", w=[door(11.0)], e=[door(11.0)], n=[window(48.0)], s=[window(48.0)],
         roof="roof")
    box(31.0, DRILL, 8.0, 41.0, DRILL + 1.4, 11.0, "rust")      # pipe rack
    box(31.0, DRILL, -6.0, 35.0, DRILL + 2.0, -1.0, "metal")    # the drawworks
    add_loot("Workshop", "crate", 50.5, DRILL, 12.5, table="crate")
    add_loot("Deck", "crate", 36.0, DRILL, 1.0)
    labels.append(("DRILL FLOOR", 48, -18, 0))


def bow_stairs():
    with modeled("below_decks", 48.0, 0.0):    # (art step 3)
        _bow_stairs()


def _bow_stairs():
    stairwell(BOW_STAIRS[0], BOW_STAIRS[2], [DECK, 0.0, HULL_A, HULL_B] + lab_flights(), {0: "W", 2: "W", 3: "W", 5: "S", 7: "S"})
    # (0.35.33) at the bottom, the stairs open into Site Zero's intake hall (lab())


def tower():
    """The bridge tower (0.36.19 layout, owner: "the interior architecture ... is pretty bad"): laid out like a real
    deckhouse. Every floor has the same bones, stacked: the stair core in the north-east corner (x 54..62, z 76..90),
    a cross corridor right across the tower along its south side (z 90..93), the rooms north and south of it, their
    doors facing each other across the corridor (x 39, x 48, x 58). On the main deck and B deck the stairs land at
    their north end, so a short hall (x 51..54) runs from there down to the corridor; on A deck and the bridge they
    land at the south end and open straight onto the corridor. The 2 m strip north of the stairs is a closed trunk.
    MAIN DECK: stores (centre shelving, the north door), the sick bay, the workshop (the aft door), the bosun's store.
    A DECK: the mess and the galley (a serving hatch between), the bunk room, the crew lounge, the washroom.
    B DECK: the armory, the ship's office, the chief's cabin, the captain's cabin, the meeting room.
    BRIDGE: one open wheelhouse across the front, the chart room, the radio room, the switchboard room.
    Windows line up floor to floor, centred on the rooms behind them; none lands on an inside wall."""
    footprints.append((TX0, TZ0, TX1, TZ1))
    labels.append(("BRIDGE TOWER", 48, 70, 0))
    floors = [DECK, DECK2, DECK3, DECK4]
    for i, y in enumerate(floors):
        h = (floors[i + 1] if i + 1 < len(floors) else ROOF) - y - SLAB_T
        side = [window(91.5)]                        # the corridor's two ends
        if i == 0:
            n, s = [door(40.0), door(52.5)], [door(44.0), window(38.5), window(51.0)]
            w, e = side + [window(97.0), window(102.0)], side + [window(100.0)]
        elif i == 3:   # the bridge: a band of tall windows round the wheelhouse
            n = [window(x, 3.0, 0.9, 2.4) for x in (36.0, 40.0, 44.0, 48.0, 52.0)]
            s = [window(38.5), window(46.0), window(51.0)]
            w = [window(z, 2.6, 0.9, 2.4) for z in (77.0, 81.5, 86.0)] + side + [window(97.0), window(102.0)]
            e = side + [window(100.0)]
        else:
            n = [window(37.0), window(41.0), window(47.5)] + ([window(52.5)] if i == 2 else [])
            s = [window(38.5), window(46.0), window(51.0)] + ([(59.0, 4.6, 0.0, DOOR_H)] if i == 2 else [])
            w = [window(79.0), window(85.0)] + side + [window(97.0), window(102.0)]
            # (0.38.7) on A deck the corridor's east end is a door out onto the boat deck and the lifeboat
            e = ([door(91.5)] if i == 1 else side) + [window(100.0)]
        # (0.36.22) each outside wall is cut where an inside wall meets it, so each room paints its own stretch (a
        # stretch running past a corner took the paint of the room it mostly faced: the stairs' steel in the corridor)
        n, s = n + [split(44.0), split(51.0), split(54.0)], s + [split(43.0), split(54.0)]
        w, e = w + [split(90.0), split(93.0)], e + [split(TOWER_STAIRS[2]), split(90.0), split(93.0)]
        room(TX0, TX1, TZ0, TZ1, y, h, "wall", n, s, w, e)
        # (0.36.23, owner: "i want glass, breakable, like stops u and breaks if u shoot or vault through it") every
        # outside window is glazed: BoxMap's window panes (stop people, break when shot, pushed or vaulted through)
        for axis, at, ops in (("x", TZ0, n), ("x", TZ1, s), ("z", TX0, w), ("z", TX1, e)):
            for c, wd, lo, hi in ops:
                if wd > 0.01 and lo > 0.5:
                    px, pz = (c, at) if axis == "x" else (at, c)
                    window_panes.append((px, y + (lo + hi) / 2, pz, wd, hi - lo, 0.0 if axis == "x" else 90.0))
        if i > 0:
            slab(TX0, TX1, TZ0, TZ1, y, "metal", holes=[hole(TOWER_STAIRS)])
        hall = i in (0, 2)                          # (the stairs land at the north end: the hall down to the corridor)
        wall("z", 54.0, TZ0, TOWER_STAIRS[2], y, h, "wall")                   # the trunk north of the stairs
        wall("x", 90.0, TX0, 51.0 if hall else 54.0, y, h, "wall", [door(39.0), door(48.0), split(44.0)])
        wall("x", 93.0, TX0, TX1, y, h, "wall", [door(39.0), door(48.0), door(58.0), split(43.0), split(54.0)])
        if i != 3:
            wall("z", 44.0, TZ0, 90.0, y, h, "wall", [(82.0, 2.0, 1.0, 1.9)] if i == 1 else ())   # (A deck: the hatch)
        if hall:
            wall("z", 51.0, TZ0, 90.0, y, h, "wall")
        if i != 0:
            wall("z", 43.0, 93.0, TZ1, y, h, "wall")
        wall("z", 54.0, 93.0, TZ1, y, h, "wall")
    slab(TX0, TX1, TZ0, TZ1, ROOF, "metal", holes=[hole(TOWER_STAIRS)])
    wall("x", TZ0, TX0, TX1, ROOF, 1.0, "rust", t=0.2)
    wall("x", TZ1, TX0, TX1, ROOF, 1.0, "rust", [(60.9, 1.6, 0.0, 1.0)], t=0.2)
    wall("z", TX0, TZ0, TZ1, ROOF, 1.0, "rust", t=0.2)
    wall("z", TX1, TZ0, TZ1, ROOF, 1.0, "rust", [(77.5, 2.0, 0.0, 1.0)], t=0.2)
    labels.append(("HELIDECK", 44, 100, 0))
    perches.append((40.0, ROOF, 77.0, -1, 0))
    # (A deck and the bridge land at the stairs' south end: their doors open south, onto the corridor)
    stairwell(TOWER_STAIRS[0], TOWER_STAIRS[2], [ROOF, DECK4, DECK3, DECK2, DECK, 0.0, HULL_A, HULL_B] + lab_flights(),
              {0: "W", 1: "S", 2: "W", 3: "S", 4: "W", 5: "W", 6: "W", 7: "W", 9: "W", 11: "W"}, roof=True)
    # the outside ladders up the back, from the aft deck to B deck's meeting room, and from the landing beside its door on to
    # the helideck (the map design pass: the captain's and the armory had the stairs' one door)
    ladder(57.6, DECK, TZ1 + 0.4, 0, DECK3 - DECK, "Tower")
    slab(58.8, TX1, TZ1 + 0.15, TZ1 + 2.0, DECK3, "metal")
    wall("x", TZ1 + 1.95, 58.8, TX1, DECK3, 1.0, "rust", t=0.1)
    wall("z", TX1 - 0.05, TZ1 + 0.15, TZ1 + 2.0, DECK3, 1.0, "rust", t=0.1)
    ladder(60.9, DECK3, TZ1 + 0.4, 0, ROOF - DECK3, "Tower")
    # (0.38.7, owner: the ship's extract "could be higher up in the ship" with a switch that "takes some time to
    # open") the boat deck: a platform off A deck's corridor end, the lifeboat hung in its davits over the side. The
    # winch lowers it: the alarm blares and it's ready to board 30 s later.
    slab(TX1, SX1, 84.0, 99.0, DECK2, "metal")
    for z in (84.4, 98.6):
        box(SX1 - 0.6, DECK, z - 0.2, SX1 - 0.2, DECK2 - SLAB_T, z + 0.2, "rust")    # its posts
    wall("z", SX1 - 0.1, 84.0, 99.0, DECK2, 1.0, "rust", t=0.12)
    wall("x", 84.0, TX1, SX1, DECK2, 1.0, "rust", t=0.12)
    wall("x", 99.0, TX1, SX1, DECK2, 1.0, "rust", t=0.12)
    box(SX1 + 0.4, DECK2 - 1.6, 86.5, SX1 + 3.2, DECK2 + 0.9, 96.5, "rust", kind="lifeboat", solid=False)
    extracts.append(("Lifeboat", "LIFEBOAT", 63.7, DECK2, 91.5, "lifeboat"))
    switches.append(("LifeboatWinch", "lifeboat", "Lower the lifeboat", 65.3, DECK2 + 1.1, 97.6, 30.0))
    tower_props()
    # loot by room
    add_loot("ShipArmory", "locker", 43.3, DECK3, 77.0, -90)
    add_loot("ShipArmory", "locker", 43.3, DECK3, 87.0, -90)
    add_loot("ShipArmory", "crate", 35.2, DECK3, 88.6)
    add_loot("Crew", "locker", 34.7, DECK2, 99.5, 90)
    add_loot("Crew", "locker", 42.3, DECK2, 104.0, -90)
    add_loot("Galley", "crate", 45.3, DECK2, 88.6, table="crate")
    add_loot("Galley", "crate", 52.8, DECK2, 88.6, table="crate")
    add_loot("SickBay", "crate", 50.0, DECK, 81.0)
    add_loot("SickBay", "locker", 45.6, DECK, 74.7, 0)
    add_loot("Officers", "locker", 41.0, DECK3, 105.3, 180)
    add_loot("Officers", "crate", 44.2, DECK3, 95.0)
    add_loot("ShipBridge", "safe", 35.2, DECK4, 88.6, 180)
    add_loot("ShipBridge", "safe", 41.8, DECK4, 105.2, 180)


# (0.36.19) The tower's furniture: (kind, x0, x1, z0, z1, floor, height), room by room. Wall pieces stay below the
# window sills (1.0 m) or between the windows; pieces out in the rooms leave 2.2 m walkways (the AI need 2 m), and
# the doors' ways in stay clear. The model (make_riptide.py) draws the real thing inside each box.
TOWER_PROPS = [
    # MAIN DECK. The stores (x 34..44, z 74..90): wall shelving both sides, two shelving rows down the middle
    ("shelves", 34.15, 34.75, 76.0, 88.0, DECK, 2.1), ("shelves", 43.25, 43.85, 76.0, 88.0, DECK, 2.1),
    ("shelves", 37.0, 37.7, 78.0, 87.0, DECK, 2.1), ("shelves", 40.3, 41.0, 78.0, 87.0, DECK, 2.1),
    ("drums", 34.3, 36.0, 74.25, 75.05, DECK, 1.0),
    # the sick bay (x 44..51; the map design pass swapped it with the armory): beds on the west wall, one in the middle
    ("sick_bed", 44.15, 45.15, 77.0, 79.2, DECK, 0.7), ("sick_bed", 44.15, 45.15, 81.6, 83.8, DECK, 0.7),
    ("sick_bed", 47.3, 48.3, 80.0, 82.2, DECK, 0.7), ("med_cab", 50.35, 50.85, 84.2, 86.2, DECK, 1.9),
    ("desk", 47.0, 49.0, 74.15, 74.95, DECK, 0.76),
    # the workshop (x 34..54, z 93..106): benches on the walls, a workbench and a lathe out in the room
    ("bench", 34.15, 35.0, 94.5, 99.5, DECK, 0.9), ("tool_cab", 34.15, 34.75, 103.0, 105.4, DECK, 1.6),
    ("bench", 47.0, 53.5, 105.15, 105.85, DECK, 0.9), ("drums", 52.95, 53.75, 99.0, 102.5, DECK, 1.0),
    ("bench", 38.5, 41.5, 98.0, 100.0, DECK, 0.9), ("machine", 46.5, 48.3, 97.5, 99.9, DECK, 1.4),
    ("crates", 50.5, 52.5, 95.5, 96.7, DECK, 1.4),
    # the bosun's store (x 54..62): shelving on the east wall, drums, rope and crates in the middle
    # (0.39.8) two runs of shelving with the window between them (one long run stood across it)
    ("shelves", 61.25, 61.85, 93.8, 98.8, DECK, 2.1), ("shelves", 61.25, 61.85, 101.2, 105.4, DECK, 2.1),
    ("drums", 54.3, 55.1, 100.5, 105.5, DECK, 1.0),
    ("crates", 57.5, 59.0, 98.5, 101.5, DECK, 1.4),
    # A DECK. The mess (x 34..44, z 74..90): two long tables, the serving counter under the hatch
    ("mess_table", 36.5, 37.4, 77.5, 86.0, DECK2, 0.78), ("mess_table", 40.0, 40.9, 77.5, 86.0, DECK2, 0.78),
    ("counter", 43.15, 43.85, 80.5, 83.5, DECK2, 0.92),
    # the galley (x 44..54): counters and the stove under the window, a prep island, the fridge and pantry shelves
    ("counter", 44.15, 44.85, 80.5, 83.5, DECK2, 0.92), ("counter", 44.15, 47.0, 74.15, 74.85, DECK2, 0.92),
    ("stove", 48.0, 50.4, 74.15, 74.95, DECK2, 0.92), ("counter", 51.0, 53.85, 74.15, 74.85, DECK2, 0.92),
    ("counter", 48.0, 50.8, 80.0, 81.0, DECK2, 0.92), ("fridge", 53.05, 53.85, 77.0, 78.3, DECK2, 2.0),
    ("shelves", 53.15, 53.85, 82.5, 86.5, DECK2, 2.1),
    # the bunk room (x 34..43, z 93..106): four bunks, a table in the middle, a desk
    ("bunk", 34.4, 36.4, 104.95, 105.85, DECK2, 1.7), ("bunk", 40.0, 42.0, 104.95, 105.85, DECK2, 1.7),
    ("bunk", 41.95, 42.85, 95.0, 97.0, DECK2, 1.7), ("bunk", 41.95, 42.85, 98.6, 100.6, DECK2, 1.7),
    ("mess_table", 37.0, 39.0, 98.5, 99.8, DECK2, 0.78), ("desk", 34.15, 34.85, 103.0, 104.6, DECK2, 0.76),
    # the crew lounge (x 43..54): sofas round a low table, the television on the east wall, a card table
    ("sofa", 45.0, 49.0, 104.95, 105.85, DECK2, 0.8), ("sofa", 43.15, 44.05, 97.5, 101.5, DECK2, 0.8),
    ("mess_table", 46.0, 48.0, 99.0, 100.4, DECK2, 0.5), ("tv", 53.25, 53.85, 98.0, 100.4, DECK2, 1.4),
    ("mess_table", 49.6, 51.0, 95.5, 96.9, DECK2, 0.78),
    # the washroom (x 54..62): three cubicles on the south wall, the basins under the window
    ("stalls", 54.6, 61.85, 103.6, 105.85, DECK2, 2.0), ("counter", 61.15, 61.85, 96.0, 99.0, DECK2, 0.92),
    # B DECK. The armory (x 34..44, z 74..90): gun racks on the east and south walls, a cleaning bench in the middle, crates
    ("gun_rack", 43.25, 43.85, 79.8, 84.4, DECK3, 1.9), ("gun_rack", 40.6, 43.6, 89.25, 89.85, DECK3, 1.9),
    ("bench", 38.3, 39.3, 78.5, 84.5, DECK3, 0.9), ("crates", 34.2, 35.4, 80.9, 83.1, DECK3, 1.4),
    # the ship's office (x 44..51): a filing wall, a desk under the window, a desk out in the room, a cabinet
    ("files", 44.15, 44.75, 79.0, 84.0, DECK3, 1.3), ("desk", 45.2, 47.8, 74.15, 74.95, DECK3, 0.76),
    ("desk", 47.2, 48.6, 80.5, 83.0, DECK3, 0.76), ("files", 50.25, 50.85, 85.5, 88.0, DECK3, 1.3),
    # the chief's cabin (x 34..43, z 93..106): bed, desk, a seat and a small table
    ("bed", 41.85, 42.85, 98.8, 101.0, DECK3, 0.6), ("desk", 35.0, 37.4, 105.15, 105.85, DECK3, 0.76),
    ("sofa", 34.15, 35.05, 98.6, 100.6, DECK3, 0.8), ("mess_table", 37.6, 39.0, 99.0, 100.2, DECK3, 0.5),
    # the captain's cabin (x 43..54): the bed, a desk, a sofa and a low table, a bookcase
    ("bed", 52.85, 53.85, 101.0, 103.2, DECK3, 0.6), ("desk", 47.0, 49.6, 105.15, 105.85, DECK3, 0.76),
    ("sofa", 43.15, 44.05, 98.0, 101.0, DECK3, 0.8), ("mess_table", 45.8, 47.2, 98.8, 100.2, DECK3, 0.5),
    ("shelves", 53.25, 53.85, 95.0, 98.0, DECK3, 2.1),
    # the meeting room (x 54..62; 0.36.22, owner: "make no sense"): the table with its chairs down the middle, the
    # screen at the far end, the filing cabinet and a bookcase either side of the door
    ("mess_table", 57.3, 58.7, 96.5, 103.5, DECK3, 0.78), ("files", 54.15, 54.75, 93.8, 96.0, DECK3, 1.3),
    ("shelves", 61.25, 61.85, 93.8, 96.4, DECK3, 2.1), ("tv", 54.15, 54.75, 98.8, 101.2, DECK3, 1.5),
    ("chair_e", 56.4, 56.95, 97.3, 97.85, DECK3, 0.9), ("chair_e", 56.4, 56.95, 99.7, 100.25, DECK3, 0.9),
    ("chair_e", 56.4, 56.95, 102.1, 102.65, DECK3, 0.9), ("chair_w", 59.05, 59.6, 97.3, 97.85, DECK3, 0.9),
    ("chair_w", 59.05, 59.6, 99.7, 100.25, DECK3, 0.9), ("chair_w", 59.05, 59.6, 102.1, 102.65, DECK3, 0.9),
    # THE BRIDGE. The wheelhouse (x 34..54, z 74..90): consoles under the front windows, the helm, the radar and
    # engine consoles, the chart table at the back
    ("console", 34.3, 43.6, 74.15, 75.05, DECK4, 0.85), ("console", 44.4, 53.6, 74.15, 75.05, DECK4, 0.85),
    ("helm", 43.7, 44.3, 77.7, 78.3, DECK4, 1.1),
    ("console", 37.0, 41.0, 80.5, 81.4, DECK4, 0.85), ("console", 47.0, 51.0, 80.5, 81.4, DECK4, 0.85),
    ("chart_table", 42.5, 45.5, 84.5, 85.9, DECK4, 0.95),
    # the chart room (x 34..43, z 93..106): the big chart table, chart shelves, a desk
    ("chart_table", 37.5, 40.5, 98.5, 100.0, DECK4, 0.95), ("shelves", 42.25, 42.85, 96.0, 103.0, DECK4, 2.1),
    ("desk", 35.0, 37.5, 105.15, 105.85, DECK4, 0.76),
    # the radio room (x 43..54): radio sets on the east wall, a console under the windows, a desk in the middle
    ("radio", 53.15, 53.85, 95.5, 99.5, DECK4, 0.8), ("radio", 53.15, 53.85, 100.5, 104.5, DECK4, 0.8),
    ("radio", 43.5, 49.0, 105.15, 105.85, DECK4, 0.8), ("desk", 47.5, 49.5, 99.0, 100.0, DECK4, 0.76),
    # the switchboard room (x 54..62): the switchboard down the east wall, a work desk
    ("files", 61.25, 61.85, 95.0, 98.6, DECK4, 1.9), ("files", 61.25, 61.85, 101.4, 105.0, DECK4, 1.9),
    ("desk", 56.5, 58.0, 98.5, 101.0, DECK4, 0.76),
]


def tower_props():
    for kind, x0, x1, z0, z1, y, h in TOWER_PROPS:
        box(x0, y, z0, x1, y + h, z1, "metal" if kind in ("console", "radio", "machine", "drums", "stove", "fridge", "tv")
            else "wood", kind=kind)


# ---------------------------------------------------------------------------------------------- Site Zero
def lab():
    """Site Zero (0.35.33 layout, owner: "if you were an architect who was an expert at designing labs and also an expert
    game designer"): the ship's two lowest decks, laid out like a real containment lab. Clean to dirty from the bow:
    INTAKE (the bow stairs and the service tube land at the security checkpoint; lockers west, security east), two
    DECON airlocks (each with a side room round it), the MAIN LAB (one open two-storey floor: the cleanroom pod, the
    cold store racks, an office mezzanine with the director's office), the HUB under the moon pool, HOLDING (the cells,
    a third lane down the middle), then the RING round the INCUBATION HALL (Raijin's room: the growth tanks), and
    OPERATIONS aft (control room, the tower stairs' lobby, the server room, quarters). Upstairs (LAB1) the dock with the
    sub bay and the OBSERVATION room that looks down into the hall, with a balcony and a ladder down.
    Three ways in stay where they were (bow stairs + service tube, moon pool to the dock, tower stairs); the corridors
    jog round the hall, so no lane runs the length of the lab."""
    labels.append(("SITE ZERO (BELOW)", 48, 20, 0))
    H = LAB1 - SLAB_T - LAB2            # the lower deck's rooms go up to the dock deck's floor
    l0, l1 = 30.0, 66.0                 # (the hull's sides are the outer walls)
    WR, WC, EC, ER = 37.0, 40.5, 55.5, 59.0   # columns: rooms by the west hull | corridor | middle | corridor | rooms
    wcx, ecx = (WR + WC) / 2, (EC + ER) / 2   # the corridors' middles
    cw = WC - WR                        # corridor width (3.5)
    hx0, hx1, hz0, hz1 = 36.0, 60.0, 38.0, 62.0   # the incubation hall (as before: the owner likes this room)
    tx0, tx1, tz0, tz1 = SERVICE_TUBE

    def low(x0, z0, x1, z1, h=1.1, colour="lab", kind=None):     # a bench, counter or console: cover to crouch behind
        box(x0, LAB2, z0, x1, LAB2 + h, z1, colour, kind=kind)

    # ---- the floors: the lower deck's floor, its ceiling (the dock deck), the dock
    slab(l0, l1, -74.0, 100.0, LAB2, "labfloor")
    slab(l0, l1, -74.0, -46.0, LAB1, "lab", holes=[(tx0 - 0.3, tx1 + 0.3, tz0 - 0.3, tz1 + 0.3)])
    slab(l0, l1, -10.0, 7.0, LAB1, "lab")
    slab(l0, l1, 7.0, 27.0, LAB1, "labfloor", holes=[(l0, 34.6, 10.0, 25.0)])
    slab(l0, l1, 27.0, 100.0, LAB1, "lab", holes=[(hx0, hx1, hz0, hz1), hole(TOWER_STAIRS)])
    # the ends
    wall("x", -74.0, l0, BOW_STAIRS[0], LAB2, H, "lab")
    wall("x", -74.0, BOW_STAIRS[1], l1, LAB2, H, "lab")
    wall("x", 100.0, l0, l1, LAB2, H, "lab")

    # ---- (0.40.96) the upper deck fore and aft, closed until now: the stairs' halfway doors open onto it. Fore, over
    # INTAKE, the SERVICE DECK (air plant and stores) leads to the offices' mezzanine; aft, over OPERATIONS, the STORES and a
    # gallery up the hull's sea side lead to the OBSERVATION room.
    h1 = HULL_B - SLAB_T - LAB1
    wall("x", -74.0, l0, BOW_STAIRS[0], LAB1, h1, "lab")
    wall("x", -74.0, BOW_STAIRS[1], l1, LAB1, h1, "lab")
    wall("x", -57.0, l0, l1, LAB1, h1, "lab", [door(34.0), door(57.0)])
    labels.append(("SERVICE DECK", 48, -60, 0))
    wall("z", 36.0, 62.0, 100.0, LAB1, h1, "lab")
    wall("x", 100.0, 36.0, 54.0, LAB1, h1, "lab")
    wall("z", 54.0, 90.0, 100.0, LAB1, h1, "lab")
    wall("x", 76.0, TOWER_STAIRS[1], l1, LAB1, h1, "lab")
    wall("x", 80.0, 36.0, 54.0, LAB1, h1, "lab", [door(40.0)])
    wall("x", 62.0, 60.0, l1, LAB1, h1, "lab", [door(64.4)])
    wall("x", 45.0, 60.0, l1, LAB1, h1, "lab", [door(61.6)])
    labels.append(("STORES", 45, 90, 0))
    box(51.8, LAB1, 92.5, 53.3, LAB1 + 1.6, 94.0, "lab", kind="duck")            # (the biggest dose: riptide_breach.py)
    for z in (-68.0, -52.5):                 # the air plant over the labs
        box(38.5, LAB1, z - 1.75, 41.5, LAB1 + 3.0, z + 1.75, "metal", kind="air_handler")
    box(59.5, LAB1, -69.0, 62.5, LAB1 + 3.0, -65.5, "metal", kind="air_handler")

    # ---- INTAKE (z -74..-46): the bow stairs' door (x 50) and the service tube come into the checkpoint hall
    labels.append(("INTAKE", 41, -67, 0))
    wall("z", WR, -74.0, -46.0, LAB2, H, "lab", [door(-62.0), door(-51.0)])   # the locker room (decon showers at its south end)
    wall("z", ER, -74.0, -46.0, LAB2, H, "lab", [door(-62.0), window(-68.0, 2.4), door(-51.0)])   # the security office
    glaze("z", ER, [(-69.2, -66.8)], LAB2 + 1.0, LAB2 + 2.2)
    room(tx0 - 0.3, tx1 + 0.3, tz0 - 0.3, tz1 + 0.3, LAB2, HULL_B - SLAB_T - LAB2, "lab", s=[(47.2, DOOR_W, 0.0, DOOR_H)])
    ladder(47.2, LAB2, tz0 + 0.1, 0, HULL_B - LAB2, "ServiceTube", hook=False)
    labels.append(("SERVICE TUBE", 47, -66, 0))
    low(51.5, -66.0, 56.0, -65.0, kind="reception")     # the security desk, an L facing the stairs
    low(55.0, -65.0, 56.0, -61.0, kind="reception")
    low(41.0, -60.0, 45.0, -59.4, 1.0, kind="rail_low")       # the queue rails before the airlocks
    low(51.0, -60.0, 55.0, -59.4, 1.0, kind="rail_low")
    for z in (-72.5, -68.0, -64.0):          # lockers along the hull, benches down the middle
        box(30.3, LAB2, z - 1.2, 31.0, LAB2 + 2.0, z + 1.2, "rust", kind="lockers")
    low(32.8, -70.0, 33.6, -60.0, 0.5, "wood", kind="bench_seat")
    for z in (-54.0, -48.5):                 # the showers
        box(30.3, LAB2, z - 0.1, 33.5, LAB2 + 2.2, z + 0.1, "lab", kind="shower_wall")
    low(60.5, -73.5, 65.5, -72.5, 1.0, "core", kind="console")   # the security office's monitor desk, a weapons cage
    box(63.0, LAB2, -58.0, 65.7, LAB2 + 2.4, -54.0, "rust", kind="cage")
    # (0.43.20, owner picked it 2027-01-02) the back of the security office is the ARMORY, behind a steel door the Lab Armory
    # Key opens (Ace and Orbit sometimes carry it): two lockers and a weapon case. The office itself stays open.
    wall("x", -58.5, ER, l1, LAB2, H, "lab")
    key_doors.append(("ArmoryDoor", ER, LAB2, -51.0, 90.0, "armory_key", "LabArmory"))
    labels.append(("ARMORY", 62, -52, 0))
    add_loot("LabArmory", "locker", 65.4, LAB2, -51.6, 90.0)
    add_loot("LabArmory", "locker", 65.4, LAB2, -50.4, 90.0)
    add_loot("LabArmory", "crate", 62.6, LAB2, -46.45, 0.0)
    # the decon airlocks (z -56..-46) with a shower nib each side; the air plant between them
    wall("x", -56.0, WR, WC, LAB2, H, "lab", [door(wcx, cw - 0.6)])
    wall("x", -56.0, EC, ER, LAB2, H, "lab", [door(ecx, cw - 0.6)])
    wall("x", -56.0, WC, EC, LAB2, H, "lab")
    wall("z", WC, -56.0, -46.0, LAB2, H, "lab")
    wall("z", EC, -56.0, -46.0, LAB2, H, "lab")
    labels.append(("DECON", 38, -51, 0))
    labels.append(("DECON", 57, -51, 0))
    labels.append(("AIR PLANT", 48, -51, 0))
    for x in (43.5, 52.5):                   # the air handlers
        box(x - 1.5, LAB2, -54.5, x + 1.5, LAB2 + 3.0, -51.0, "metal", kind="air_handler")
    add_loot("LabWing", "crate", 48.0, LAB2, -54.5)

    # ---- the MAIN LAB (z -46..-10; owner: not "just a bunch of rooms together"): one open, two-storey lab floor up to
    # the engine room deck. The cleanroom (a glass pod) in the middle, freezer racks and specimen benches along the west
    # hull, an instrument bay; the office mezzanine along the east hull (a ramp up, a ladder at its north end), the
    # director's office at its south end overlooking the floor
    HH = HULL_B - SLAB_T - LAB2
    wall("x", -46.0, l0, l1, LAB2, HH, "lab", [door(wcx, cw - 0.6), door(48.0), door(ecx, cw - 0.6),
         (64.6, DOOR_W, LAB1 - LAB2, LAB1 - LAB2 + DOOR_H)])      # (the last: off the service deck onto the mezzanine)
    wall("x", -10.0, l0, WR, LAB2, H, "lab")
    wall("x", -10.0, WR, ER, LAB2, H, "lab", [(40.0, 5.0, 0.0, 3.6), (48.0, 4.0, 0.0, 3.6), (56.0, 5.0, 0.0, 3.6)])
    wall("x", -10.0, ER, l1, LAB2, H, "lab")
    wall("x", -10.0, l0, l1, LAB1 - SLAB_T, HULL_B - LAB1, "lab")    # (closes the space over the hub)
    labels.append(("MAIN LAB", 44, -20, 1))
    # the cleanroom: waist-high walls, glass above (gray box: open), a roof; doors north and south
    px0, px1, pz0, pz1 = 39.0, 47.0, -39.0, -29.0
    for z in (pz0, pz1):
        wall("x", z, px0, px1, LAB2, 1.1, "lab", [door(43.0)], t=0.2)
        box(px0, LAB2 + 2.6, z - 0.1, px1, LAB2 + 3.2, z + 0.1, "lab")
    for x in (px0, px1):
        wall("z", x, pz0, pz1, LAB2, 1.1, "lab", t=0.2)
        box(x - 0.1, LAB2 + 2.6, pz0, x + 0.1, LAB2 + 3.2, pz1, "lab")
    for x, z in ((px0, pz0), (px1, pz0), (px0, pz1), (px1, pz1)):
        box(x - 0.2, LAB2, z - 0.2, x + 0.2, LAB2 + 3.2, z + 0.2, "lab")
    slab(px0, px1, pz0, pz1, LAB2 + 3.45, "lab")
    # (art step 4) its glass: breakable panes between the waist walls and the header, round the doors
    for z in (pz0, pz1):
        glaze("x", z, [(px0 + 0.2, 41.9), (44.1, px1 - 0.2)], LAB2 + 1.1, LAB2 + 2.6)
    for x in (px0, px1):
        glaze("z", x, [(pz0 + 0.2, pz1 - 0.2)], LAB2 + 1.1, LAB2 + 2.6)
    labels.append(("CLEANROOM", 43, -34, 0))
    low(40.5, -35.0, 45.5, -33.8, kind="lab_bench")
    # bench islands round it, an instrument bay (the sequencers: tall) south of it
    for x0, z0, x1, z1 in ((49.5, -43.5, 50.7, -36.0), (49.5, -32.0, 50.7, -25.0), (39.0, -24.5, 45.0, -23.3),
                           (34.5, -44.0, 36.0, -38.0)):
        low(x0, z0, x1, z1, kind="lab_bench")
    for x0, z0, x1, z1 in ((44.0, -19.0, 47.0, -16.5), (49.5, -19.0, 51.5, -14.0)):
        box(x0, LAB2, z0, x1, LAB2 + 2.4, z1, "metal", kind="sequencer")
    # the west hull: freezer racks (cold store), the specimen benches
    labels.append(("COLD STORE", 32, -40, 0))
    for z in (-44.5, -41.0, -37.5, -34.0):
        box(30.3, LAB2, z - 0.6, 32.6, LAB2 + 2.4, z + 0.6, "metal", kind="freezer")
    add_loot("LabWing", "crate", 31.5, LAB2, -31.0, 90)
    labels.append(("SPECIMEN PREP", 33, -19, 0))
    low(30.3, -26.0, 31.5, -13.0, 1.0, kind="lab_bench")
    low(34.0, -21.0, 35.6, -16.0, kind="lab_bench")
    add_loot("LabWing", "crate", 31.5, LAB2, -11.8, 90)
    # under the mezzanine: the wet benches and shelving along the east hull
    low(64.0, -40.0, 65.7, -31.0, kind="lab_bench")
    box(64.9, LAB2, -27.0, 65.7, LAB2 + 2.2, -14.0, "metal", kind="lab_shelves")
    low(60.0, -22.0, 61.6, -17.0, kind="lab_bench")
    # the east mezzanine (at the dock deck's height): a ramp up from the floor, a ladder at its north end
    mx = 58.0
    slab(mx, l1, -42.0, -10.0, LAB1, "metal")
    ramp((53.5, LAB2, -42.0), (53.5, LAB1, -27.0), 3.0, "metal")
    slab(52.0, mx, -27.0, -24.0, LAB1, "metal")                      # the ramp's top landing
    wall("x", -24.0, 52.0, mx, LAB1, 1.0, "rust", t=0.15)
    wall("z", 52.0, -27.0, -24.0, LAB1, 1.0, "rust", t=0.15)
    wall("x", -27.0, 55.1, mx, LAB1, 1.0, "rust", t=0.15)            # (0.40.55: this edge was open beside the ramp's rail)
    wall("z", mx, -42.0, -10.0, LAB1, 1.0, "rust", [(-25.5, 3.0, 0.0, 1.0)], t=0.15)
    wall("x", -42.0, mx, 61.0, LAB1, 1.0, "rust", t=0.15)
    slab(63.2, l1, -46.0, -42.0, LAB1, "metal")                      # (0.40.96: the way in from the service deck)
    wall("z", 63.2, -45.85, -42.0, LAB1, 1.0, "rust", t=0.15)
    ladder(62.0, LAB2, -42.1, 180, LAB1 - LAB2, "Mezzanine")
    labels.append(("OFFICES (UPPER)", 62, -32, 0))
    for z in (-38.0, -31.0):                 # open-plan desks
        box(61.0, LAB1, z - 0.6, 64.5, LAB1 + 0.8, z + 0.6, "wood", kind="desk")
    add_loot("LabWing", "crate", 64.6, LAB1, -35.0, -90)
    # the director's office: glass onto the lab floor, the safe
    h1m = HULL_B - SLAB_T - LAB1
    wall("x", -22.0, mx, l1, LAB1, h1m, "lab", [door(61.0)])
    wall("z", mx, -22.0, -10.0, LAB1, h1m, "lab", [window(-19.0, 2.4, 1.0, 2.4), window(-14.0, 2.4, 1.0, 2.4)])
    glaze("z", mx, [(-20.2, -17.8), (-15.2, -12.8)], LAB1 + 1.0, LAB1 + 2.4)
    labels.append(("DIRECTOR", 62, -16, 0))
    box(60.5, LAB1, -17.5, 63.0, LAB1 + 0.8, -15.5, "wood", kind="desk")
    add_loot("LabWing", "safe", 64.6, LAB1, -12.0, -90)
    wall("x", 10.0, l0, WR, LAB2, H, "lab")     # (the hub's side rooms' south walls)
    wall("x", 10.0, ER, l1, LAB2, H, "lab")

    # ---- the HUB (z -10..10), under the moon pool: washrooms west, the break room east, the sample lift in the middle
    labels.append(("HUB", 48, -6, 0))
    wall("z", WR, -10.0, 10.0, LAB2, H, "lab", [door(0.0)])
    wall("z", ER, -10.0, 10.0, LAB2, H, "lab", [door(-5.0), door(5.0)])
    box(45.5, LAB2, -2.5, 50.5, LAB2 + H, 2.5, "core", kind="lift")  # the sample lift's shaft (cover)
    box(WR + 0.4, LAB2, -4.2, WC - 0.4, LAB2 + 2.4, -2.6, "metal", kind="notice")   # notice boards where the corridors
    box(EC + 0.4, LAB2, -0.8, ER - 0.4, LAB2 + 2.4, 0.8, "metal", kind="notice")    # cross the hub: their lines stop here
    low(41.5, 4.0, 43.5, 7.0, 1.0, kind="planter")                   # planters
    low(52.5, -7.0, 54.5, -4.0, 1.0, kind="planter")
    box(53.3, LAB2 + 0.7, -5.7, 53.7, LAB2 + 3.4, -5.3, "lab", kind="plant_trunk")     # (one of them got some of the dose)
    labels.append(("WASHROOMS", 33, 0, 0))
    for z in (-8.0, -5.0, -2.0):             # stalls
        box(30.3, LAB2, z - 0.05, 32.5, LAB2 + 2.0, z + 0.05, "lab", kind="stall_wall")
    wall("x", 1.5, l0, WR, LAB2, H, "lab", [door(34.0, 2.2)])     # (the men's and women's sides)
    labels.append(("BREAK ROOM", 62, 0, 0))
    low(61.0, -3.0, 64.0, 3.0, 0.8, "wood", kind="mess_table")
    box(65.0, LAB2, -8.5, 65.7, LAB2 + 2.0, -6.0, "metal", kind="vending")    # the vending machine

    # ---- HOLDING (z 10..32): cells either side of a middle aisle; receiving (the dock's freight ramp) west, the
    # med bay east
    wall("x", 10.0, WC, EC, LAB2, H, "lab", [door(48.0)])
    wall("x", 32.0, WC, EC, LAB2, H, "lab", [door(48.0)])
    wall("z", WC, 10.0, 32.0, LAB2, H, "lab")
    wall("z", EC, 10.0, 32.0, LAB2, H, "lab")
    labels.append(("HOLDING", 48, 21, 0))
    for side, (cx0, cx1) in (("w", (WC, 46.0)), ("e", (50.0, EC))):
        front = cx1 if side == "w" else cx0
        for z0, z1 in ((10.0, 17.3), (17.3, 24.6), (24.6, 32.0)):
            # a cell: glass front (a waist-high wall, open above: shoot over it), a door in it
            wall("z", front, z0, z1, LAB2, 1.0, "lab", [door((z0 + z1) / 2, 2.2)], t=0.2)
            box(front - 0.1, LAB2 + 2.6, z0, front + 0.1, LAB2 + H, z1, "lab")
            mid = (z0 + z1) / 2                  # (art step 4) the glass: breakable, either side of the door
            if not (side == "e" and z1 == 32.0):    # (cell 09, NINE's: its glass went the night it walked out)
                glaze("z", front, [(z0 + 0.15, mid - 1.1), (mid + 1.1, z1 - 0.15)], LAB2 + 1.0, LAB2 + 2.6)
            if z1 < 32.0:
                wall("x", z1, cx0, cx1, LAB2, H, "lab")
            low(cx0 + 0.3 if side == "w" else cx1 - 1.2, z0 + 1.5, cx0 + 1.2 if side == "w" else cx1 - 0.3, z0 + 3.5, 0.6,
                kind="cell_bed")
    wall("z", WR, 10.0, 32.0, LAB2, H, "lab", [door(29.0)])
    labels.append(("RECEIVING", 33, 30, 0))
    ramp((32.3, LAB1, 10.0), (32.3, LAB2, 25.0), 4.0, "labfloor")   # the dock's freight ramp (as before)
    wall("z", 34.6, 10.0, 25.0, LAB1, 1.0, "lab")
    box(34.8, LAB2, 13.0, 36.7, LAB2 + 1.6, 17.0, "wood", kind="crates")      # pallets
    add_loot("LabWing", "crate", 35.5, LAB2, 30.5, 180)
    wall("z", ER, 10.0, 32.0, LAB2, H, "lab", [door(14.0), door(28.0)])
    labels.append(("MED BAY", 62, 21, 0))
    for z in (13.0, 18.0, 23.0):             # beds
        low(63.5, z - 1.0, 65.7, z + 1.0, 0.7, kind="sick_bed")
    add_loot("LabWing", "crate", 64.5, LAB2, 29.5, -90)

    # ---- the RING (z 32..68) round the INCUBATION HALL; it joins the corridors north and south
    wall("x", 32.0, l0, WR, LAB2, H, "lab")
    wall("x", 32.0, ER, l1, LAB2, H, "lab")
    wall("x", 68.0, l0, WR, LAB2, H, "lab")
    wall("x", 68.0, WC, 54.0, LAB2, H, "lab", [door(47.0)])
    wall("x", 68.0, ER, l1, LAB2, H, "lab")
    labels.append(("RING", 33, 50, 0))
    hh = HULL_B - SLAB_T - LAB2
    room(hx0, hx1, hz0, hz1, LAB2, hh, "core",
         n=[door(48.0, 4.0), (48.0, 3.0, 6.0, 9.0)] + [window(x, 2.0, 7.0, 8.4) for x in (40.0, 44.0, 52.0, 56.0)],
         s=[door(48.0, 2.4)], w=[door(50.0), window(43.0), window(57.0)], e=[door(50.0), window(43.0), window(57.0)])
    labels.append(("INCUBATION HALL", 48, 50, 1))
    for x in (hx0, hx1):                     # (art step 4) the hall's windows: breakable glass
        glaze("z", x, [(42.2, 43.8), (56.2, 57.8)], LAB2 + 1.0, LAB2 + 2.2)
    glaze("x", hz0, [(x - 1.0, x + 1.0) for x in (40.0, 44.0, 52.0, 56.0)], LAB2 + 7.0, LAB2 + 8.4)
    # the growth tanks (owner: "those things where they keep living science experiments"): four in the corners on
    # plinths, a console in front of each; Raijin's own tank in the middle, broken open (a ring of low shards)
    for x, z in [(40.0, 44.0), (56.0, 44.0), (40.0, 56.0), (56.0, 56.0)]:
        box(x - 1.6, LAB2, z - 1.6, x + 1.6, LAB2 + 0.5, z + 1.6, "core", kind="tank_plinth")
        # (0.41, owner: "some of those like pods in the lab be like destroyed too, to show that the like science experiment
        # went wrong") tank 1 (north-west) still runs, 3 (south-west) is cracked, 2 and 4 (the east side) burst: their
        # broken glass is still over head height, 2.4 m, the cover it was
        if x > 48:
            box(x - 1.3, LAB2 + 0.5, z - 1.3, x + 1.3, LAB2 + 2.4, z + 1.3, "lab", kind="pod_burst")
        else:
            box(x - 1.3, LAB2 + 0.5, z - 1.3, x + 1.3, LAB2 + 4.5, z + 1.3, "lab", kind="growth_tank" if z < 50 else "pod_crack")
            box(x - 1.5, LAB2 + 4.5, z - 1.5, x + 1.5, LAB2 + 5.0, z + 1.5, "core", kind="tank_cap")
        cx, cz = x + (2.6 if x < 48 else -2.6), z + (2.6 if z < 50 else -2.6)
        low(cx - 0.6, cz - 0.6, cx + 0.6, cz + 0.6, 1.1, "core", kind="tank_console")
    # the ring's rows of small pods along the hull, most of them broken too
    for x0, row in ((30.4, ((45.0, "_burst"), (48.0, ""), (51.0, "_dark"), (54.0, "_burst"), (57.0, "_dark"))),
                    (64.2, ((39.0, "_dark"), (42.0, "_burst"), (45.0, "_burst"), (48.0, "")))):
        for z, how in row:
            box(x0, LAB2, z - 0.7, x0 + 1.4, LAB2 + (1.3 if how == "_burst" else 2.4), z + 0.7, "lab", kind="pod_small" + how)
    box(46.2, LAB2, 50.2, 49.8, LAB2 + 0.5, 53.8, "core", kind="tank_plinth")
    for x0, z0, x1, z1, h in ((46.2, 50.2, 49.8, 50.6, 1.3), (46.2, 53.4, 47.6, 53.8, 0.9), (48.6, 53.4, 49.8, 53.8, 1.6),
                              (46.2, 50.6, 46.6, 52.0, 1.0), (49.4, 51.6, 49.8, 53.4, 1.2)):
        box(x0, LAB2 + 0.5, z0, x1, LAB2 + 0.5 + h, z1, "lab", kind="shard")
    # (0.40.96) what the blast brought down, under the bent deck: you land on it
    for x0, z0, x1, z1, hh_ in ((45.4, 45.0, 50.6, 49.4, 0.6), (46.4, 45.8, 49.6, 49.0, 1.2)):
        box(x0, LAB2, z0, x1, LAB2 + hh_, z1, "rust", kind="wreckage")
    add_loot("LabCore", "safe", 37.0, LAB2, 60.5, 180)
    add_loot("LabCore", "safe", 59.0, LAB2, 60.5, 180)
    add_loot("LabCore", "crate", 48.0, LAB2, 60.0)
    add_loot("LabCore", "crate", 48.0, LAB2, 40.5)
    boss_starts.extend([(52.6, LAB2, 49.9), (44.0, LAB2, 54.0)])

    # ---- OPERATIONS (z 68..100): the control room, the tower stairs' lobby, the server room, quarters, the power room
    wall("z", WC, 68.0, 100.0, LAB2, H, "lab", [door(72.0), door(88.0), door(96.0)])
    wall("z", WR, 68.0, 100.0, LAB2, H, "lab", [door(76.0), door(92.0)])
    wall("x", 84.0, l0, WR, LAB2, H, "lab")
    labels.append(("QUARTERS", 33, 76, 0))
    labels.append(("QUARTERS", 33, 92, 0))
    for z in (70.5, 80.5, 86.5, 97.5):       # bunks
        box(30.3, LAB2, z - 1.0, 32.6, LAB2 + 1.8, z + 1.0, "wood", kind="bunk")
    labels.append(("CONTROL ROOM", 47, 76, 0))
    wall("z", 54.0, 68.0, 76.0, LAB2, H, "lab", [door(72.0)])
    wall("x", 84.0, WC, 54.0, LAB2, H, "lab", [door(47.0)])
    for z in (73.0, 78.5):                   # desk rows facing the wall screens
        low(42.5, z - 0.5, 46.0, z + 0.5, 1.0, "core", kind="console_n")
        low(48.5, z - 0.5, 52.0, z + 0.5, 1.0, "core", kind="console_n")
    for x0, x1 in ((41.0, 45.5), (48.5, 53.5)):   # the wall of screens either side of the door
        box(x0, LAB2 + 1.5, 83.6, x1, LAB2 + 3.5, 83.8, "core", solid=False, kind="wall_screens")
    # the short east corridor from the ring past the power room; the stairs stand where it would carry on
    wall("z", ER, 68.0, 76.0, LAB2, H, "lab", [door(72.0)])
    wall("x", 76.0, TOWER_STAIRS[1], l1, LAB2, H, "lab")
    labels.append(("POWER", 62, 72, 0))
    box(63.0, LAB2, 69.0, 65.7, LAB2 + 2.4, 75.0, "metal", kind="ups")
    labels.append(("LOBBY", 47, 88, 0))
    wall("x", 92.0, WC, l1, LAB2, H, "lab", [door(47.0)])
    wall("x", 90.0, TOWER_STAIRS[1], l1, LAB2, H, "lab")
    wall("z", TOWER_STAIRS[1], 76.0, 90.0, LAB2, H, "lab")
    labels.append(("SERVER ROOM", 53, 96, 0))
    for z in (94.5, 97.5):                   # the server racks, a gap in each row
        box(43.0, LAB2, z - 0.4, 50.0, LAB2 + 2.2, z + 0.4, "core", kind="server_rack")
        box(52.5, LAB2, z - 0.4, 63.0, LAB2 + 2.2, z + 0.4, "core", kind="server_rack")
    add_loot("LabWing", "crate", 64.5, LAB2, 98.8, 180)
    # (0.40.96: the service deck and the stores. Last: NINE's files go by a spot's number, item_db.gd SPECIAL_FINDS)
    add_loot("LabWing", "crate", 64.6, LAB1, -72.5, -90)
    add_loot("LabWing", "crate", 36.65, LAB1, 99.46, 0)     # (in the corner; hitbox sweep: it faced the wall 0.8 m off)

    # ---- upstairs (LAB1): the dock (the moon pool comes in from the north, the sub bay east, the freight ramp
    # west), and the observation room over the hall's north end
    h1 = HULL_B - SLAB_T - LAB1
    wall("x", 7.0, l0, MOON[0], LAB1, h1, "lab")      # (the moon pool trunk's own wall opens onto the dock)
    wall("x", 7.0, MOON[1], l1, LAB1, h1, "lab")
    wall("x", 27.0, l0, hx0, LAB1, h1, "lab")
    wall("x", 27.0, hx1, l1, LAB1, h1, "lab")
    wall("z", 56.0, 7.0, 27.0, LAB1, h1, "lab", [door(17.0, 2.0)])
    wall("z", 34.6, 10.0, 25.0, LAB1, 1.0, "lab")   # (a rail along the ramp's opening)
    extracts.append(("SubBay", "SUB BAY", 61.0, LAB1, 17.0, "sub_bay"))   # shut until the power's on (MapSwitch)
    box(58.0, LAB1, 22.0, 65.0, LAB1 + 2.2, 26.0, "core", kind="sub")      # the sub
    add_loot("LabDock", "locker", 54.0, LAB1, 26.0, 180)
    add_loot("LabDock", "locker", 38.0, LAB1, 26.0, 180)
    labels.append(("OBSERVATION", 48, 31, 0))
    wall("x", 27.0, hx0, hx1, LAB1, h1, "lab", [door(48.0, 2.4)])
    wall("z", hx0, 27.0, hz0, LAB1, h1, "lab")
    wall("z", hx1, 27.0, hz0, LAB1, h1, "lab", [door(32.0)])      # (0.40.96: from the gallery)
    for x in (40.0, 44.0, 52.0, 56.0):       # consoles at the hall's windows
        box(x - 1.2, LAB1, hz0 - 1.3, x + 1.2, LAB1 + 1.0, hz0 - 0.5, "core", kind="console_n")
    slab(46.0, 50.0, hz0, hz0 + 2.5, LAB1, "labfloor")           # the balcony, a ladder down into the hall
    wall("x", hz0 + 2.5, 46.0, 50.0, LAB1, 1.0, "lab", [(48.8, 1.2, 0.0, 1.0)], t=0.15)
    wall("z", 46.0, hz0, hz0 + 2.5, LAB1, 1.0, "lab", t=0.15)
    wall("z", 50.0, hz0, hz0 + 2.5, LAB1, 1.0, "lab", t=0.15)
    ladder(48.8, LAB2, hz0 + 2.6, 0, LAB1 - LAB2, "Catwalk")
    lab_props()


def glaze(axis, at, spans, y0, y1):
    """(art step 4) Breakable glass (BoxMap window panes, as the tower's windows) in a wall along x (at z = at) or along
    z (at x = at): one pane per span (a0, a1), from y0 to y1."""
    for a0, a1 in spans:
        c = (a0 + a1) / 2
        px, pz = (c, at) if axis == "x" else (at, c)
        window_panes.append((px, (y0 + y1) / 2, pz, a1 - a0, y1 - y0, 0.0 if axis == "x" else 90.0))


# (art step 4) Site Zero's furniture besides the gray box's own (which now have kinds too): (kind, x0, x1, z0, z1, floor,
# height). Along the walls, clear of the doors, the loot, the AI's spots and the ways through (2.2 m and more).
LAB_PROPS = [
    # the security office: a filing cabinet, a desk
    ("files", 65.1, 65.7, -70.5, -68.9, LAB2, 1.3), ("desk", 61.5, 63.5, -66.6, -65.4, LAB2, 0.8),
    # the armory: a bench to work on the guns, ammunition
    ("bench", 59.2, 59.9, -57.8, -55.4, LAB2, 0.9), ("crates", 64.5, 65.7, -48.4, -46.6, LAB2, 1.4),
    # the washrooms: basins (north side), cubicles (south side)
    ("sinks", 36.1, 36.7, -8.5, -4.5, LAB2, 0.9), ("stalls", 30.3, 32.5, 4.0, 9.7, LAB2, 2.0),
    # the break room's kitchenette
    ("counter", 65.1, 65.7, 4.0, 7.6, LAB2, 0.9), ("fridge", 65.0, 65.7, 8.0, 9.2, LAB2, 1.9),
    # receiving, the med bay
    ("crates", 30.4, 32.0, 29.0, 31.6, LAB2, 1.4), ("med_cab", 59.2, 59.7, 18.0, 20.0, LAB2, 1.9),
    # the ring: gas bottle racks on the hull
    ("cylinders", 30.3, 30.9, 40.0, 42.5, LAB2, 1.6), ("cylinders", 65.1, 65.7, 57.5, 60.0, LAB2, 1.6),
    # quarters: a desk, lockers; the lobby's planter
    ("desk", 35.6, 36.7, 69.0, 71.0, LAB2, 0.8), ("lockers", 30.3, 31.0, 90.0, 92.4, LAB2, 2.0),
    ("planter", 51.0, 53.5, 84.4, 85.6, LAB2, 1.0),
    # the dock: crates by the ramp, shelving in the sub bay
    ("crates", 35.0, 37.0, 8.0, 9.4, LAB1, 1.4), ("shelves", 65.1, 65.7, 8.5, 12.5, LAB1, 2.1),
    # observation: a chair at each console
    ("chair_s", 39.7, 40.3, 35.5, 36.1, LAB1, 0.9), ("chair_s", 43.7, 44.3, 35.5, 36.1, LAB1, 0.9),
    ("chair_s", 51.7, 52.3, 35.5, 36.1, LAB1, 0.9), ("chair_s", 55.7, 56.3, 35.5, 36.1, LAB1, 0.9),
    # the director's bookcase, the offices' filing cabinet
    ("lab_shelves", 65.1, 65.7, -21.0, -17.8, LAB1, 2.0), ("files", 65.1, 65.7, -29.5, -27.9, LAB1, 1.3),
    ("freezer", 55.6, 58.0, -31.0, -29.8, LAB2, 2.0),      # (0.40.96: long views)
    # (0.40.96) the service deck and the stores, upstairs
    ("crates", 46.0, 49.0, -55.0, -53.4, LAB1, 1.4), ("shelves", 65.1, 65.7, -68.0, -62.0, LAB1, 2.1),
    ("drums", 52.0, 54.4, -60.8, -60.0, LAB1, 1.0), ("shelves", 30.3, 30.9, -55.0, -49.0, LAB1, 2.1),
    ("cylinders", 55.0, 57.5, -46.8, -46.2, LAB1, 1.6), ("crates", 30.4, 32.0, -72.0, -69.0, LAB1, 1.4),
    ("shelves", 42.0, 48.0, 65.5, 66.3, LAB1, 2.1), ("shelves", 42.0, 48.0, 70.0, 70.8, LAB1, 2.1),
    ("crates", 37.0, 39.0, 70.0, 73.0, LAB1, 1.4), ("shelves", 50.0, 53.0, 74.0, 74.8, LAB1, 2.1),
    ("shelves", 44.0, 44.8, 84.0, 90.0, LAB1, 2.1), ("crates", 48.5, 51.0, 95.0, 97.0, LAB1, 1.4),
    ("drums", 40.0, 42.4, 95.0, 95.8, LAB1, 1.0), ("crates", 63.0, 65.6, 52.5, 54.5, LAB1, 1.4),
    ("drums", 60.4, 61.2, 66.0, 68.4, LAB1, 1.0), ("shelves", 38.0, 42.0, -73.7, -73.1, LAB1, 2.1),
    ("shelves", 53.5, 58.5, -73.7, -73.1, LAB1, 2.1), ("generator", 33.0, 35.5, -65.0, -62.0, LAB1, 1.6),
    ("tool_cab", 52.0, 54.4, -57.75, -57.15, LAB1, 1.6), ("bench", 42.0, 46.0, -46.85, -46.15, LAB1, 0.9),
    ("crates", 50.5, 52.5, -52.0, -50.0, LAB1, 1.4), ("bench", 36.2, 37.0, 88.0, 93.0, LAB1, 0.9),
    ("shelves", 40.0, 46.0, 62.2, 62.8, LAB1, 2.1), ("shelves", 65.1, 65.7, 33.0, 39.0, LAB1, 2.1),
]


# (0.42.0, owner: "the interior of Riptide is so barren, especially by observation, that incubation hall and behind it,
# that one big room ... give it some life") What people left behind, room by room. New kinds are drawn by
# art_source/scripts/riptide_life.py; console_n is a console you use from its south side's back: it faces north. Every
# piece keeps the doors, the loot and the AI's spots clear, and leaves 1.5 m or nothing between it and the next.
LAB_LIFE = [
    # the DOCK, under the moon pool: the crew's own ROV, specimen pods waiting for the freight ramp, the divers' gear
    ("rov", 42.4, 45.2, 10.6, 12.6, LAB1, 1.7),
    ("pod_cart", 37.0, 38.0, 12.0, 14.2, LAB1, 1.3), ("pod_cart", 37.0, 38.0, 15.8, 18.0, LAB1, 1.3),
    ("pod_cart", 37.0, 38.0, 19.6, 21.8, LAB1, 1.3), ("pod_cart", 50.4, 52.6, 20.6, 21.6, LAB1, 1.3),
    ("forklift", 43.4, 44.7, 19.6, 22.2, LAB1, 2.1), ("dive_rack", 40.0, 44.6, 26.2, 26.85, LAB1, 2.1),
    ("bench", 50.6, 53.6, 26.05, 26.85, LAB1, 0.9), ("tool_cab", 55.25, 55.85, 8.4, 10.8, LAB1, 1.6),
    ("crates", 50.6, 52.6, 11.0, 12.4, LAB1, 1.4), ("drums", 55.05, 55.85, 12.4, 14.8, LAB1, 1.0),
    ("cylinders", 34.8, 35.4, 21.8, 24.4, LAB1, 1.6),
    ("bench", 56.15, 56.95, 8.2, 12.2, LAB1, 0.9), ("cylinders", 65.1, 65.7, 13.6, 16.0, LAB1, 1.6),
    # OBSERVATION: a briefing table, the watch's servers and files, a corner to wait in
    ("map_table", 40.0, 44.0, 30.8, 32.4, LAB1, 0.95), ("chair_s", 40.9, 41.5, 30.05, 30.65, LAB1, 0.9),
    ("chair_s", 42.6, 43.2, 30.05, 30.65, LAB1, 0.9), ("chair_n", 41.7, 42.3, 32.55, 33.15, LAB1, 0.9),
    ("server_rack", 36.2, 39.2, 27.2, 28.0, LAB1, 2.2), ("files", 41.2, 43.4, 27.2, 27.8, LAB1, 1.3),
    ("lab_shelves", 36.2, 36.8, 30.0, 34.0, LAB1, 2.0), ("sofa", 50.6, 53.2, 27.2, 28.1, LAB1, 0.8),
    ("mess_table", 51.0, 52.8, 29.6, 30.4, LAB1, 0.5), ("cooler", 53.4, 53.8, 27.2, 27.6, LAB1, 1.3),
    ("counter", 54.6, 57.6, 27.2, 27.8, LAB1, 0.9), ("fridge", 57.7, 58.6, 27.2, 27.9, LAB1, 1.9),
    ("whiteboard", 53.2, 55.0, 32.2, 32.6, LAB1, 1.9),
    # the INCUBATION HALL: what kept the tanks alive, along the walls (the middle stays Raijin's)
    ("machine", 36.3, 38.1, 46.6, 48.7, LAB2, 1.4), ("sequencer", 36.2, 37.2, 51.8, 53.9, LAB2, 2.4),
    ("sequencer", 58.8, 59.8, 46.1, 48.2, LAB2, 2.4), ("machine", 57.9, 59.7, 51.3, 53.4, LAB2, 1.4),
    ("server_rack", 38.0, 42.0, 38.2, 39.0, LAB2, 2.2), ("lab_shelves", 53.6, 57.6, 38.2, 38.8, LAB2, 2.0),
    ("console_n", 38.6, 43.0, 61.0, 61.85, LAB2, 1.0), ("console_n", 52.4, 56.8, 61.0, 61.85, LAB2, 1.0),
    ("tank_lid", 50.6, 53.0, 56.9, 59.3, LAB2, 0.9), ("cart", 42.4, 43.3, 48.9, 49.4, LAB2, 1.0),
    ("gurney", 51.4, 52.15, 41.8, 43.8, LAB2, 0.9),
    # the RING: they tried to wheel it all out, then they tried to block the way
    ("lockers", 30.3, 31.0, 33.0, 36.0, LAB2, 2.0), ("bio_bin", 41.2, 43.0, 32.2, 32.8, LAB2, 0.9),
    ("gurney", 42.0, 44.0, 37.05, 37.8, LAB2, 0.9), ("barricade", 51.6, 54.6, 36.7, 37.8, LAB2, 1.2),
    ("sofa", 51.4, 54.0, 32.2, 33.1, LAB2, 0.8), ("bio_bin", 35.2, 35.8, 45.4, 47.2, LAB2, 0.9),
    ("cart", 35.3, 35.8, 53.2, 54.1, LAB2, 1.0), ("gurney_down", 33.4, 34.3, 59.6, 61.6, LAB2, 0.8),
    ("lab_bench", 30.3, 31.3, 60.4, 65.6, LAB2, 1.0), ("barricade", 42.2, 45.2, 62.2, 63.3, LAB2, 1.2),
    ("sofa", 42.0, 44.6, 66.95, 67.85, LAB2, 0.8), ("gurney", 50.4, 52.4, 67.05, 67.8, LAB2, 0.9),
    ("cage", 63.2, 65.7, 33.0, 36.4, LAB2, 2.4), ("lab_bench", 64.7, 65.7, 50.4, 55.4, LAB2, 1.0),
    ("bio_bin", 65.1, 65.7, 61.6, 63.4, LAB2, 0.9), ("barricade", 61.8, 64.8, 65.2, 66.3, LAB2, 1.2),
    ("pod_cart", 53.0, 55.2, 62.7, 63.7, LAB2, 1.3),
    ("bio_bin", 38.0, 40.4, 62.3, 62.9, LAB2, 0.9), ("gurney", 34.9, 35.65, 40.0, 42.0, LAB2, 0.9),
    ("cart", 60.3, 60.8, 53.0, 53.9, LAB2, 1.0), ("gurney_down", 61.2, 62.1, 38.8, 40.8, LAB2, 0.8),
    # the CONTROL ROOM: a chair at every desk, files, the watch's servers
    ("chair_s", 43.3, 43.9, 71.8, 72.4, LAB2, 0.9), ("chair_s", 44.8, 45.4, 71.8, 72.4, LAB2, 0.9),
    ("chair_s", 49.3, 49.9, 71.8, 72.4, LAB2, 0.9), ("chair_e", 50.9, 51.5, 71.5, 72.1, LAB2, 0.9),
    ("chair_s", 43.3, 43.9, 77.3, 77.9, LAB2, 0.9), ("chair_w", 44.9, 45.5, 77.0, 77.6, LAB2, 0.9),
    ("chair_s", 49.3, 49.9, 77.3, 77.9, LAB2, 0.9), ("chair_s", 50.8, 51.4, 77.3, 77.9, LAB2, 0.9),
    ("server_rack", 41.0, 45.0, 68.2, 69.0, LAB2, 2.2), ("files", 49.2, 51.4, 68.2, 68.8, LAB2, 1.3),
    ("cooler", 52.0, 52.4, 68.2, 68.6, LAB2, 1.3), ("lab_shelves", 53.25, 53.85, 77.0, 81.0, LAB2, 2.0),
    # the LOBBY: a front desk, somewhere to sit
    ("reception", 41.8, 45.0, 85.9, 86.7, LAB2, 1.1), ("sofa", 41.4, 44.4, 90.95, 91.85, LAB2, 0.8),
    ("cooler", 44.9, 45.3, 91.4, 91.8, LAB2, 1.3), ("sofa", 49.6, 52.4, 90.95, 91.85, LAB2, 0.8),
    # QUARTERS, RECEIVING, the MED BAY
    ("lockers", 30.3, 31.0, 73.2, 76.2, LAB2, 2.0), ("desk", 35.75, 36.85, 79.0, 81.0, LAB2, 0.8),
    ("chair_e", 35.0, 35.6, 79.7, 80.3, LAB2, 0.9), ("desk", 35.75, 36.85, 86.0, 88.0, LAB2, 0.8),
    ("mess_table", 32.8, 33.8, 93.6, 95.6, LAB2, 0.76), ("chair_w", 34.0, 34.6, 94.3, 94.9, LAB2, 0.9),
    ("shelves", 30.3, 30.9, 26.6, 28.95, LAB2, 2.1), ("cart", 33.6, 34.5, 31.3, 31.8, LAB2, 1.0),
    ("counter", 59.2, 59.8, 21.4, 25.4, LAB2, 0.9), ("gurney", 61.4, 62.15, 17.4, 19.4, LAB2, 0.9),
    ("cart", 65.2, 65.7, 20.0, 20.9, LAB2, 1.0),
    # the HUB and INTAKE
    ("sofa", 41.2, 43.8, 8.95, 9.85, LAB2, 0.8), ("bio_bin", 43.0, 45.4, -9.8, -9.2, LAB2, 0.9),
    ("gurney_down", 50.6, 52.6, 5.6, 6.5, LAB2, 0.8), ("cooler", 52.4, 52.8, 9.4, 9.8, LAB2, 1.3),
    ("xray", 41.2, 44.0, -57.3, -56.2, LAB2, 1.35), ("gurney", 51.6, 53.6, -56.95, -56.2, LAB2, 0.9),
    ("sofa", 37.2, 38.1, -72.4, -69.8, LAB2, 0.8), ("planter", 37.2, 38.2, -59.8, -58.0, LAB2, 1.0),
    ("lockers", 65.0, 65.7, -65.0, -62.0, LAB2, 2.0),
    # the MAIN LAB: fume hoods, stools at the benches, somebody's sums on a board
    ("fume_hood", 41.2, 45.6, -45.8, -44.9, LAB2, 2.4), ("chair_e", 48.75, 49.35, -40.6, -40.0, LAB2, 0.9),
    ("chair_e", 48.75, 49.35, -29.6, -29.0, LAB2, 0.9), ("chair_w", 50.85, 51.45, -27.6, -27.0, LAB2, 0.9),
    ("whiteboard", 47.4, 49.2, -23.0, -22.6, LAB2, 1.9), ("lab_bench", 33.9, 35.1, -31.0, -25.6, LAB2, 1.1),
    ("cart", 37.2, 37.7, -36.0, -35.1, LAB2, 1.0), ("lab_bench", 37.6, 41.6, -19.2, -18.0, LAB2, 1.1),
    ("bio_bin", 43.2, 45.6, -10.8, -10.2, LAB2, 0.9), ("gurney", 61.0, 61.75, -34.0, -32.0, LAB2, 0.9),
    ("fume_hood", 64.8, 65.7, -45.6, -41.6, LAB2, 2.4), ("cart", 57.0, 57.5, -16.5, -15.6, LAB2, 1.0),
    # upstairs: the offices, the director, the service deck, the stores, the sea gallery
    ("chair_n", 62.4, 63.0, -37.25, -36.65, LAB1, 0.9), ("chair_n", 62.4, 63.0, -30.25, -29.65, LAB1, 0.9),
    ("sofa", 64.85, 65.75, -27.0, -24.4, LAB1, 0.8), ("cooler", 65.35, 65.75, -24.0, -23.6, LAB1, 1.3),
    ("chair_n", 61.4, 62.0, -15.35, -14.75, LAB1, 0.9), ("sofa", 58.2, 59.1, -13.0, -10.4, LAB1, 0.8),
    ("panel", 42.0, 47.0, -57.75, -57.15, LAB1, 2.0), ("manifold", 37.6, 43.6, -60.8, -60.0, LAB1, 1.3),
    ("reel", 56.4, 57.8, -53.4, -51.4, LAB1, 1.4), ("cylinders", 65.1, 65.7, 41.0, 43.4, LAB1, 1.6),
    ("pod_cart", 60.4, 61.4, 55.0, 57.2, LAB1, 1.3), ("pod_cart", 64.6, 65.6, 57.4, 59.6, LAB1, 1.3),
    ("forklift", 41.0, 42.3, 74.8, 77.4, LAB1, 2.1), ("pod_cart", 50.6, 52.8, 66.4, 67.4, LAB1, 1.3),
    ("pod_cart", 50.6, 52.8, 69.0, 70.0, LAB1, 1.3), ("tool_cab", 53.2, 53.8, 82.0, 84.4, LAB1, 1.6),
    ("reel", 47.6, 49.0, 88.0, 90.0, LAB1, 1.4),
]


def lab_props():
    for kind, x0, x1, z0, z1, y, h in LAB_PROPS + LAB_LIFE:
        box(x0, y, z0, x1, y + h, z1, "metal", kind=kind)


# ---------------------------------------------------------------------------------------------- AI
# Zones (name, x, y, z, radius, scavs, raiders, trickle): few on the shore, more on the ship, the bosses below.
# (0.35.34, owner: three bosses. Fore and Aft are Ace's and Orbit's patrols in the lower hull, the pump room end and the
# engine room end; nothing else starts there. The hold keeps 2 scavs, was 4, as the bosses' crews moved in.)
# (0.41.105, owner: enemies "always grouped up together") The Landing and the ship's deck are split into parts, so their AI
# patrol apart instead of meeting at the same loot.
# (0.43.1, owner: 27 at the start "is too much", "~21 enemies is good" and "more spread out") 6 fewer at the start: a
# scav less in Landing, Landing South, Deck Fore and the Hold, a Raider less in the Tower and the Lab. The raid's total
# stays 34: those six come in later, near the players (AI_LATER_*, `arrivals`: scripts/arrival_picker.gd).
AI_ZONES = [("Landing North", -105.0, SHORE, -95.0, 42.0, 1, 0, 0.25), ("Landing", -95.0, SHORE, -8.0, 48.0, 1, 0, 0.3),
            ("Landing South", -82.0, SHORE, 92.0, 50.0, 1, 0, 0.25),
            ("Deck Fore", 48.0, DECK, -62.0, 42.0, 1, 0, 0.5), ("Deck", 48.0, DECK, 26.0, 44.0, 2, 0, 0.5),
            ("Tower", 48.0, DECK2, 90.0, 26.0, 0, 1, 1.0), ("Hold", 48.0, HULL_A, 0.0, 80.0, 1, 0, 1.0),
            ("Lab", 48.0, LAB2, 30.0, 70.0, 0, 1, 1.5),
            ("Fore", 48.0, (HULL_A + HULL_B) / 2, -60.0, 40.0, 0, 0, 0.0),
            ("Aft", 48.0, (HULL_A + HULL_B) / 2, 62.0, 40.0, 0, 0, 0.0)]
# How far up and down a zone's area reaches (the ship's decks are stacked): the lab's two decks; the hold and the
# engine/pump deck. Zones not listed reach any height.
ZONE_HEIGHT = {"Lab": 7.0, "Fore": 4.0, "Aft": 4.0}
# Later Raiders come aboard anywhere on the ship, not only where the first ones start; the shore gets scavs only.
AI_LATER_RAIDERS_AT = ("Deck Fore", "Deck", "Hold")
AI_LATER_SCAVS = 8
AI_LATER_RAIDERS = (150, 270, 390, 510, 630)   # (seconds into the raid)
AI_ROAMERS = 2
AI_SNIPERS = 1
# (0.35.34, owner: "3 bosses ... each have 2 kinda somewhat non threatening guards"; all tougher than Bon, Raijin the
# toughest): (zone, boss scene). Every raid. Their guards: scenes/guard_riptide.tscn.
AI_BOSSES = [("Lab", "res://scenes/boss_raijin.tscn"), ("Fore", "res://scenes/boss_ace.tscn"),
             ("Aft", "res://scenes/boss_orbit.tscn")]
AI_GUARDS = 2
# (0.35.34, owner: Riptide's own scavs and Raiders, "different skins/names") Deckhands and Exion Troopers.
AI_LOOKS = {"scav": "res://scenes/deckhand.tscn", "raider": "res://scenes/trooper.tscn"}
ZONE_SPOTS = {
    "Landing North": [(-115.0, SHORE, -127.0), (-100.0, SHORE, -99.0), (-134.0, SHORE, -85.0)],
    "Landing": [(-70.0, SHORE, -40.0), (-110.0, SHORE, 0.0), (-62.0, SHORE, 0.0)],
    "Landing South": [(-80.0, SHORE, 104.0), (-112.0, SHORE, 104.0), (-74.0, SHORE, 130.0), (-51.0, SHORE, 84.0)],
    "Deck Fore": [(40.0, DECK, -58.0), (56.0, DECK, -40.0), (48.0, FORECASTLE, -95.5)],
    "Deck": [(36.0, DECK, -6.0), (60.0, DECK, 6.0), (44.0, DECK, 52.0), (54.0, DECK, 71.0), (48.0, DRILL, -10.0)],
    "Tower": [(38.5, DECK2, 88.0), (48.0, DECK2, 102.0), (39.0, DECK3, 102.5), (48.0, DECK4, 78.0), (44.0, DECK, 102.0)],
    "Hold": [(48.0, HULL_A, -60.0), (33.0, HULL_A, -30.0), (63.0, HULL_A, 10.0), (48.0, HULL_A, 40.0),
             (40.0, HULL_B, 50.0), (56.0, HULL_B, -80.0), (48.0, HULL_B, -20.0), (40.0, HULL_A, 86.0)],
    "Fore": [(44.0, HULL_B, -70.0), (40.0, HULL_A, -72.0), (56.0, HULL_B, -64.0)],
    "Aft": [(48.0, HULL_B, 70.0), (40.0, HULL_A, 90.0), (60.0, HULL_B, 72.0)],
    "Lab": [(48.0, LAB1, 15.0), (47.0, LAB2, -26.5), (54.0, LAB2, 5.0), (33.0, LAB2, 50.0), (63.0, LAB2, 50.0),
            (47.0, LAB2, 81.0), (48.0, LAB2, 65.0)],
}
# Where the later enemies can come in (0.43.1): the spots above and hidden places between them. Printed by
# `godot --headless -s tools/arrival_spots.gd`: run it again after moving walls or loot (it reads the scene).
ARRIVAL_SPOTS = {
    "Landing North": [(-115.0, 2.6, -127.0), (-100.0, 2.6, -99.0), (-134.0, 2.6, -85.0), (-103.5, 2.6, -115.6),
        (-133.2, 2.6, -101.2), (-80.0, 2.6, -83.5), (-105.0, 2.6, -69.5), (-137.1, 2.6, -121.8), (-129.6, 2.6, -65.0),
        (-118.0, 2.6, -83.8), (-97.4, 2.6, -59.0), (-99.0, 2.6, -84.3), (-113.1, 2.6, -101.5), (-100.8, 2.6, -135.2),
        (-76.5, 2.6, -100.0), (-78.0, 2.6, -70.5), (-86.5, 2.6, -129.1), (-146.6, 2.6, -96.6), (-67.6, 2.6, -113.1),
        (-82.8, 2.6, -113.3)],
    "Landing": [(-70.0, 2.6, -40.0), (-110.0, 2.6, 0.0), (-62.0, 2.6, 0.0), (-94.7, 2.6, 28.8), (-113.2, 2.6, -28.4),
        (-123.0, 2.6, 22.3), (-106.9, 6.1, -28.2), (-107.1, 2.6, 16.0), (-105.7, 2.6, -13.9), (-81.7, 2.6, 18.5),
        (-113.8, 2.6, -51.0), (-120.0, 2.6, -11.4), (-95.7, 2.6, 6.9), (-90.2, 2.6, -8.2), (-122.8, 6.1, -22.3),
        (-77.6, 2.65, 1.3), (-85.0, 2.6, -49.4), (-98.4, 2.6, -42.6), (-57.1, 2.6, -26.0), (-134.7, 2.6, -17.0),
        (-54.6, 2.6, 13.6), (-115.1, 2.6, 35.5), (-130.8, 2.6, 4.1), (-51.9, 2.6, -10.7), (-79.3, 2.6, 32.1),
        (-136.1, 2.6, -31.2), (-81.0, 2.6, -26.7), (-68.7, 2.6, 19.8), (-142.0, 2.6, -6.2)],
    "Landing South": [(-80.0, 2.6, 104.0), (-112.0, 2.6, 104.0), (-74.0, 2.6, 130.0), (-51.0, 2.6, 84.0),
        (-126.8, 2.6, 100.7), (-56.7, 2.6, 111.2), (-96.0, 2.6, 62.3), (-45.0, 2.6, 102.3), (-101.0, 2.6, 87.5),
        (-107.3, 2.6, 72.2), (-61.0, 2.6, 65.8), (-80.5, 2.6, 87.0), (-95.9, 2.6, 111.7), (-78.1, 2.6, 55.9),
        (-40.4, 2.6, 72.8), (-60.5, 2.6, 98.4), (-46.8, 2.6, 120.9), (-93.8, 2.6, 140.4), (-96.3, 2.6, 126.3),
        (-36.1, 2.6, 87.1), (-75.7, 2.6, 73.2), (-121.1, 2.6, 120.9), (-111.1, 2.6, 56.3), (-62.1, 2.6, 51.2),
        (-45.5, 2.6, 58.2), (-60.5, 2.6, 128.9), (-109.2, 2.6, 128.4)],
    "Deck Fore": [(40.0, 4.1, -58.0), (56.0, 4.1, -40.0), (48.0, 7.1, -95.5), (37.8, 4.1, -91.7), (60.5, 4.1, -93.5),
        (53.8, 4.1, -82.4), (65.8, 1.1, -83.6), (59.7, 4.1, -65.8), (39.7, 4.1, -76.6), (42.5, 4.1, -28.5)],
    "Deck": [(36.0, 4.1, -6.0), (60.0, 4.1, 6.0), (44.0, 4.1, 52.0), (48.0, 12.1, -10.0), (30.9, 1.6, 6.0),
        (54.1, 4.1, 65.8), (50.8, 12.1, 12.3), (64.8, 1.1, 45.1), (70.1, 1.1, 58.9), (37.3, 4.1, 38.3), (60.0, 4.1, 51.8),
        (52.1, 4.1, 40.7)],
    "Tower": [(38.5, 7.6, 88.0), (48.0, 7.6, 102.0), (39.0, 11.1, 102.5), (48.0, 14.6, 78.0), (44.0, 4.1, 102.0),
        (49.8, 4.1, 79.9), (52.3, 7.6, 89.0), (31.8, 0.1, 76.6), (36.1, 4.1, 76.6), (60.4, 14.6, 98.5), (56.7, 4.1, 104.8),
        (36.9, 14.6, 96.6), (48.0, 11.1, 93.1), (39.3, 0.1, 88.5), (37.1, 11.1, 80.2), (52.9, 0.1, 94.1), (65.0, 4.1, 88.2),
        (52.1, 1.3, 114.7)],
    "Hold": [(48.0, -3.9, -60.0), (33.0, -3.9, -30.0), (63.0, -3.9, 10.0), (48.0, -3.9, 40.0), (40.0, -7.9, 50.0),
        (48.0, -7.9, -20.0), (37.8, -3.9, 64.0), (58.3, -3.9, -50.0), (61.9, -3.9, 50.2), (40.5, -3.9, -74.4),
        (51.6, -7.9, 27.8), (62.4, -3.9, -78.1), (49.6, -7.9, 74.6), (32.5, -3.9, -61.5), (51.7, -7.9, -46.7),
        (49.4, -3.9, -33.6), (48.2, -7.9, -72.5), (63.2, -3.9, -7.9), (63.0, -3.9, -63.6), (35.9, -3.9, 15.9),
        (64.0, -3.9, -26.2), (58.6, -3.9, 66.6), (63.7, -7.9, 76.8), (31.6, -3.9, 32.8), (32.0, -7.9, -38.6),
        (33.6, -3.9, -10.3), (62.3, -3.9, 35.5), (31.7, -3.9, 51.8), (34.4, -3.9, -45.0), (52.1, -7.9, 14.6),
        (44.7, -3.9, 79.4), (54.2, -7.9, 54.3), (56.5, -7.9, -31.8), (36.5, -7.9, 77.0), (47.6, -3.9, 8.6),
        (47.7, -3.9, -18.1), (49.1, -3.9, 54.0), (37.8, -7.9, 25.7), (32.2, -7.9, -74.0), (64.1, -7.9, 21.4),
        (64.1, -7.9, -54.5), (36.9, -7.9, -54.6), (45.0, -7.9, 1.6), (32.2, -7.9, -17.6), (65.0, -7.9, 42.7),
        (63.1, -7.9, -0.4), (31.9, -7.9, 5.4)],
    "Lab": [(48.0, -12.15, 15.0), (47.0, -18.15, -26.5), (54.0, -18.15, 5.0), (33.0, -18.15, 50.0), (63.0, -18.15, 50.0),
        (47.0, -18.15, 81.0), (48.0, -18.15, 65.0), (37.4, -12.15, 98.5), (64.3, -18.15, 31.0), (35.9, -18.15, 30.3),
        (45.0, -18.15, 39.8), (64.5, -12.15, -11.4), (38.0, -12.15, 25.5), (34.6, -18.15, 6.0), (57.5, -12.15, 25.4),
        (56.2, -18.15, 93.1), (51.2, -12.15, 90.0), (49.9, -12.15, 72.0), (50.3, -18.15, 27.9), (42.0, -18.15, 96.7),
        (34.8, -18.15, 72.0), (62.5, -12.15, 49.2), (39.6, -12.15, 81.7), (62.3, -18.15, -5.4), (63.1, -18.15, 16.3),
        (61.1, -18.15, 70.0), (33.9, -18.15, 85.8), (35.2, -18.15, -8.8), (38.8, -12.15, 64.5), (60.9, -12.15, 64.7),
        (50.8, -18.15, -11.6), (40.6, -12.15, 4.2), (48.2, -12.15, 39.2), (64.3, -12.15, -35.0), (59.7, -18.15, -34.7),
        (31.8, -18.15, -32.5), (43.2, -18.15, -39.6)],
}
ROAMER_SPOTS = [(-12.0, PIER, 1.0), (-14.0, SHORE, -121.0), (5.0, BARGE, 117.5)]


def ai():
    for name, *_ in AI_ZONES:
        for x, y, z in ZONE_SPOTS[name]:
            enemy_spawns.append((x, y, z, name))
    for x, y, z in ROAMER_SPOTS:
        enemy_spawns.append((x, y, z, ""))


def spawner_meta():
    zones = ", ".join(f'{{"name": "{n}", "center": Vector3({fmt(x)}, {fmt(y)}, {fmt(z)}), "radius": {fmt(r)}, '
                      + (f'"height": {fmt(ZONE_HEIGHT[n])}, ' if n in ZONE_HEIGHT else "")
                      + f'"scavs": {s}, "raiders": {rd}, "trickle": {fmt(t)}'
                      + (', "later_raiders": true' if n in AI_LATER_RAIDERS_AT else "") + "}" for n, x, y, z, r, s, rd, t in AI_ZONES)
    scavs = sum(z[5] for z in AI_ZONES) + AI_ROAMERS
    raiders = sum(z[6] for z in AI_ZONES)
    bosses = ", ".join(f'{{"zone": "{zone}", "guards": {AI_GUARDS}, "chance": 1.0, "scene": "{scene}", '
                       f'"guard_scene": "res://scenes/guard_riptide.tscn"}}' for zone, scene in AI_BOSSES)
    looks = ", ".join(f'"{k}": "{v}"' for k, v in AI_LOOKS.items())
    crews = len(AI_BOSSES) * (1 + AI_GUARDS)
    arrivals = ", ".join(f'"{zone}": PackedVector3Array({", ".join(fmt(v) for spot in spots for v in spot)})'
                         for zone, spots in ARRIVAL_SPOTS.items())
    return (f'metadata/spawner = {{"zones": [{zones}], "roamers": {AI_ROAMERS}, "snipers": {AI_SNIPERS}, "initial_count": 0, '
            f'"bosses": [{bosses}], "looks": {{{looks}}}, '
            f'"max_alive": {25 + crews}, "scav_budget": {scavs + AI_LATER_SCAVS}, "raider_budget": {raiders + len(AI_LATER_RAIDERS)}, '
            '"scav_interval_min": 65.0, "scav_interval_max": 85.0, '
            f'"arrivals": {{{arrivals}}}, '
            f'"raider_times": PackedFloat32Array({", ".join(map(str, AI_LATER_RAIDERS))}), '
            '"min_distance_from_player": 40.0, '
            '"scav_keys": {"impound_key": 0.02}}')   # (0.38.7: now and then a scav has the Impound Key)


# (0.35.17, owner: "when you open the map and look at all the names on the map its super cluttered") The map screen
# shows only these, the places you'd call out; the other 30-odd names (rooms, decks stacked on top of each other on
# the ship) stay in the generator as notes. name -> None (where the generator put it) or (text, x, z) to move or rename.
MAP_LABELS = {
    "THE LANDING": None, "LEVIATHAN": ("LEVIATHAN", 48, 34), "LIGHTHOUSE": None, "CANNERY": None,
    "CONTAINER TERMINAL": None, "HARBOR TOWER": None, "PORT CLINIC": None, "CUSTOMS": None, "SILOS": None,
    "SLIPWAY": ("SHIPYARD", -108, 124), "PIER": None, "BREAKWATER": None, "BARGE LINE": None,
    "FORECASTLE": ("BOW", 48, -96), "DRILL FLOOR": ("DRILL FLOOR", 48, -2), "BRIDGE TOWER": ("BRIDGE TOWER", 48, 78),
    "SITE ZERO (BELOW)": ("SITE ZERO", 48, -50),
}


def map_labels():
    out = []
    for text, x, z, big in labels:
        if text in MAP_LABELS:
            out.append((text, x, z, big) if MAP_LABELS[text] is None else (*MAP_LABELS[text], big))
    assert len(out) == len(MAP_LABELS), "a name in MAP_LABELS isn't in the map any more"
    return out


def minimap_meta():
    """The in-raid map (M): map metres from the top-left corner (x + 180, z + 180)."""
    def floats(values):
        return "PackedFloat32Array(" + ", ".join(fmt(v) for v in values) + ")"
    bld = [v for x0, z0, x1, z1 in footprints for v in (x0 + HALF, z0 + HALF, x1 + HALF, z1 + HALF)]
    text = ", ".join(f'["{t}", {fmt(x + HALF)}, {fmt(z + HALF)}, {big}]' for t, x, z, big in map_labels())
    sea_w = HALF - QUAY
    yards = [QUAY + HALF, -2 + HALF, SX0 + HALF, 7.2 + HALF]   # the pier
    return ("metadata/minimap = {" + f'"size": {fmt(M)}, "offset": {fmt(-HALF)}, '
            + f'"buildings": {floats(bld)}, "yards": {floats(yards)}, "woods": PackedFloat32Array(), '
            + f'"roads": [PackedVector2Array(0, 180, 104, 180)], "road_widths": PackedFloat32Array(8), '
            + f'"seas": PackedFloat32Array({fmt(QUAY + HALF)}, 0, {fmt(M)}, {fmt(M)}), '
            + f'"labels": [{text}]' + "}")


# ---------------------------------------------------------------------------------------------- the scene
GROUND_LIFT = 0.02   # (0.36.25) how far a floor on the flat ground is drawn above it


# (0.39.8, owner 2026-11-20: "roof access on most buildings", roof props only: vents, AC units, tanks; no roof cover) the
# halls that had no way up: (x0, x1, z0, z1, ladder x, z, yaw, height). Each ladder is on a blank stretch of an
# outside wall, clear of doors, windows and anything at its foot (placed by a clearance check, then the ladder audit).
ROOF_LADDERS = [
    (-124.0, -102.0, 8.0, 24.0, -122.8, 24.4, 0, 4.25), (-96.0, -80.0, 12.0, 30.0, -94.8, 30.4, 0, 5.25),
    (-112.0, -72.0, 64.0, 92.0, -110.8, 92.4, 0, 8.25), (-152.0, -120.0, 104.0, 128.0, -150.8, 128.4, 0, 12.25),
    (-104.0, -84.0, 106.0, 124.0, -102.8, 124.4, 0, 5.25), (-46.0, -32.0, 156.0, 170.0, -44.8, 170.4, 0, 4.75),
    (-60.0, -42.0, -112.0, -94.0, -55.8, -112.4, 180, 7.25), (-60.0, -42.0, -64.0, -24.0, -58.8, -23.6, 0, 7.25),
    (-62.0, -44.0, 64.0, 104.0, -60.8, 104.4, 0, 7.25), (-150.0, -136.0, -128.0, -118.0, -137.2, -117.6, 0, 4.25),
    (-116.0, -100.0, -122.0, -112.0, -99.6, -117.0, 90, 5.25), (-70.0, -58.0, -126.0, -114.0, -64.0, -113.6, 0, 4.75),
    (-152.0, -138.0, -44.0, -34.0, -150.8, -33.6, 0, 4.25), (-152.0, -136.0, 36.0, 56.0, -150.8, 56.4, 0, 6.25),
    (-150.0, -138.0, 72.0, 84.0, -148.8, 84.4, 0, 7.25), (-128.0, -114.0, 94.0, 102.0, -115.2, 102.4, 0, 4.25),
    (-80.0, -66.0, 126.0, 136.0, -78.8, 136.4, 0, 5.25), (-100.0, -86.0, 164.0, 176.0, -98.8, 176.4, 0, 4.25),
    (-58.0, -44.0, 110.0, 122.0, -56.8, 122.4, 0, 5.25),
]


def roof_access():
    """A ladder up to each roof in ROOF_LADDERS, and what sits on a working roof: an AC unit, a vent stack, and on the
    big roofs a water tank. Small and low (under a metre): something to see, not a wall to hide behind."""
    for x0, x1, z0, z1, lx, lz, yaw, height in ROOF_LADDERS:
        top = SHORE + height
        ladder(lx, SHORE, lz, yaw, height, "Roof")
        w, d = x1 - x0, z1 - z0
        ax, az = x0 + w * 0.38, z0 + d * 0.4
        with modeled("south_port", -90.0, 110.0):      # (art pass 4: drawn as the real thing)
            box(ax - 0.6, top, az - 0.45, ax + 0.6, top + 0.9, az + 0.45, "metal", kind="ac_unit")
        vx, vz = x0 + w * 0.7, z0 + d * 0.66
        with modeled("south_port", -90.0, 110.0):
            box(vx - 0.25, top, vz - 0.25, vx + 0.25, top + 0.8, vz + 0.25, "rust", kind="vent")
        if w * d > 400.0:
            tx, tz = x0 + w * 0.62, z0 + d * 0.25
            with modeled("south_port", -90.0, 110.0):
                box(tx - 0.9, top, tz - 0.9, tx + 0.9, top + 0.9, tz + 0.9, "concrete", kind="roof_tank")


def settle_tops():
    """(0.38.14, owner: "still lots of glitchy textures") A wall, a post or the hull's side whose top was level with a
    floor or a roof it runs into (the hull's sides under the deck's edge, walls up into a roof, the wall under a
    stairwell's doorway) drew its top face in the floor's plane: the two fought over every pixel, a flickering strip.
    Each such box now stops 2 cm short; the floor covers it. (Thin floors are left as they are.)"""
    floor = lambda b: not b[6] and not b[7] and b[4] < 0.3 and min(b[3], b[5]) >= 0.5     # noqa: E731
    slabs = {}
    for b in boxes:
        if floor(b):
            slabs.setdefault(round(b[1] + b[4] / 2, 2), []).append(b)
    for i, b in enumerate(boxes):
        cx, cy, cz, sx, sy, sz, yaw, pitch, colour, flag = b
        if yaw or pitch or sy < 0.05 or floor(b):
            continue
        for f in slabs.get(round(cy + sy / 2, 2), ()):
            ox = min(cx + sx / 2, f[0] + f[3] / 2) - max(cx - sx / 2, f[0] - f[3] / 2)
            oz = min(cz + sz / 2, f[2] + f[5] / 2) - max(cz - sz / 2, f[2] - f[5] / 2)
            if ox > 0.01 and oz > 0.01:
                boxes[i] = (cx, cy - 0.01, cz, sx, sy - 0.02, sz, yaw, pitch, colour, flag)
                break


def lift_ground_floors():
    """(0.36.25, owner: the boathouse extract's floor was "super glitchy") A floor whose top is level with the flat
    ground (the boathouse, the gatehouse plaza, the stairwells' bottom landings) was drawn in the same plane as the
    ground, so the two fought over every pixel (striped shimmer, worst on the web). Each one now keeps its collision
    where it was (solid but not drawn, flag 2) and is drawn by a looks-only copy GROUND_LIFT higher, so nothing about
    walking, shooting or the navigation changes."""
    for i, b in enumerate(list(boxes)):
        cx, cy, cz, sx, sy, sz, yaw, pitch, colour, flag = b
        if flag != 1 or yaw or pitch or abs(cy + sy / 2 - SHORE) > 0.005:
            continue
        if cx + sx / 2 > -30.0 or sy > 1.0:   # (only floors on the flat port ground, not the quay wall or the mole)
            continue
        boxes[i] = (cx, cy, cz, sx, sy, sz, yaw, pitch, colour, 2)
        boxes.append((cx, cy + GROUND_LIFT, cz, sx, sy, sz, yaw, pitch, colour, 0))


def terrain():
    """The ground: the flat port to the quay, then down to the sea bed. One row of heights across x, the same all along z."""
    # (0.33.7: one row of cells across z, with no seam down the middle of the port: the seam at z 0 drew as a
    # flickering saw-toothed stripe from the gate to the pier)
    xs = [-HALF, -30.0, -29.0, 0.0, HALF]
    hs = [SHORE, SHORE, -8.0, SEABED, SEABED]
    zs = [-HALF, HALF]
    return xs, zs, [h for _ in zs for h in hs]


def xform(x, y, z, yaw=0.0):
    c, s = math.cos(math.radians(yaw)), math.sin(math.radians(yaw))
    return f"Transform3D({fmt(c)}, 0, {fmt(s)}, 0, 1, 0, {fmt(-s)}, 0, {fmt(c)}, {fmt(x)}, {fmt(y)}, {fmt(z)})"


def sea_planes():
    """The sea (y 0): the water you swim in, four pieces round the ship and strips by its bow and stern, and what's drawn: one
    mesh with waves out to the horizon (Ocean) that leaves out the land and the ship, so it isn't drawn inside the hull."""
    pieces = [(QUAY, -HALF, HALF, SZ0 - 0.3), (QUAY, SZ1 + 0.3, HALF, HALF),
              (QUAY, SZ0 - 0.3, SX0 - 0.3, SZ1 + 0.3), (SX1 + 0.3, SZ0 - 0.3, HALF, SZ1 + 0.3)]
    out = []
    for i, (x0, z0, x1, z1) in enumerate(pieces):
        # the water you swim in under this piece (0.33.6): down to the sea bed
        out += [f'[node name="Swim{i}" type="Area3D" parent="Level"]',
                f"transform = Transform3D(1, 0, 0, 0, 1, 0, 0, 0, 1, {fmt((x0 + x1) / 2)}, 0, {fmt((z0 + z1) / 2)})",
                'script = ExtResource("10_swim")', f"size = Vector3({fmt(x1 - x0)}, {fmt(-SEABED + 1.0)}, {fmt(z1 - z0)})", ""]
    # (0.36.17) the corners round the shaped bow and stern: water you swim in (strips, the sides of a swim box can't
    # slant) and the sea's surface (SeaFill: flat polygons up to the hull's plate)
    polys = []
    for line, zend in ((BOW_LINE, SZ0 - 0.3), (STERN_LINE, SZ1 + 0.3)):
        for side in (-1, 1):
            edge = 48.0 + side * 18.3          # (the side pieces' inner edge)
            pts = [(edge, line[0][1])] + [(48.0 + side * (h + 0.15), z) for h, z in line]
            pts += [(48.0 + side * (line[-1][0] + 0.15), zend), (edge, zend)]
            polys.append(pts)
            strips = [(za, zb, max(hull_half(za), hull_half(zb)))
                      for za, zb, _ in hull_strips(min(line[0][1], line[-1][1]), max(line[0][1], line[-1][1]), 0.6)]
            strips.append((min(zend, line[-1][1]), max(zend, line[-1][1]), line[-1][0]))   # (out to the end pieces)
            for za, zb, wide in strips:
                wide += 0.3
                x0, x1 = sorted((edge, 48.0 + side * wide))
                if x1 - x0 > 0.05:
                    i = len(out)
                    out += [f'[node name="SwimC{i}" type="Area3D" parent="Level"]',
                            f"transform = Transform3D(1, 0, 0, 0, 1, 0, 0, 0, 1, {fmt((x0 + x1) / 2)}, 0, {fmt((za + zb) / 2)})",
                            'script = ExtResource("10_swim")',
                            f"size = Vector3({fmt(x1 - x0)}, {fmt(-SEABED + 1.0)}, {fmt(zb - za)})", ""]
    out += ['[node name="SeaFill" type="MeshInstance3D" parent="Level"]', 'script = ExtResource("11_seafill")',
            "polygons = Array[PackedVector2Array]([" + ", ".join(
                "PackedVector2Array(" + ", ".join(f"{fmt(x)}, {fmt(z)}" for x, z in pts) + ")" for pts in polys) + "])",
            'material_override = ExtResource("13_ocean")', "cast_shadow = 0", ""]
    out += ['[node name="Ocean" type="MeshInstance3D" parent="Level"]', 'script = ExtResource("14_oceangd")',
            f"map_half = {fmt(HALF)}", f"quay = {fmt(QUAY)}",
            f"ship = Rect2({fmt(SX0 - 0.3)}, {fmt(SZ0 - 0.3)}, {fmt(SX1 - SX0 + 0.6)}, {fmt(SZ1 - SZ0 + 0.6)})",
            'material_override = ExtResource("13_ocean")', "cast_shadow = 0", ""]
    return out


LOCKED_PLACES = {"Impound", "LabArmory"}   # (loot behind a key door)


# The room over the extracts under a roof (m): their masts are made to fit (ExtractZone.headroom).
EXTRACT_ROOM = {"Boathouse": 4.3, "BowBoat": 1.9, "SubBay": 3.8}


def write_scene():
    xs, zs, hs = terrain()
    sea = sea_planes()
    solid_mesh, shot_mesh = mesh(shaped), mesh(shots)
    scenes = {"crate": "res://scenes/loot_crate.tscn", "locker": "res://scenes/loot_locker.tscn",
              "safe": "res://scenes/loot_safe.tscn", "ladder": "res://scenes/ladder.tscn",
              "door": "res://scenes/key_door.tscn"}
    out = ["[gd_scene format=3]", "",
           '[ext_resource type="Script" path="res://scripts/box_map.gd" id="1_boxmap"]',
           '[ext_resource type="PackedScene" path="res://scenes/extract_zone.tscn" id="2_extract"]',
           '[ext_resource type="Script" path="res://scripts/map_switch.gd" id="9_switch"]',
           '[ext_resource type="Script" path="res://scripts/swim_zone.gd" id="10_swim"]',
           '[ext_resource type="Script" path="res://scripts/sea_fill.gd" id="11_seafill"]',
           # (0.40.4, polish sweep: the port's ground was plain sand colour; now paved concrete slabs)
           '[ext_resource type="Material" path="res://assets/materials/port_ground.tres" id="12_ground"]',
           '[ext_resource type="Material" path="res://assets/materials/ocean.tres" id="13_ocean"]',
           '[ext_resource type="Script" path="res://scripts/ocean.gd" id="14_oceangd"]']
    ids = {}
    for n, (kind, path) in enumerate(scenes.items(), start=3):
        ids[kind] = f"{n}_{kind}"
        out.append(f'[ext_resource type="PackedScene" path="{path}" id="{ids[kind]}"]')
    shown = [m for m in models if m["hide"]]
    if shown:
        out.append('[ext_resource type="Script" path="res://scripts/pixel_model.gd" id="m_pixel"]')
    for m in shown:
        out.append(f'[ext_resource type="PackedScene" path="res://assets/models/buildings/{m["name"]}.glb" id="m_{m["name"]}"]')
    out += ["", "; Generated by tools/gen_riptide.py: edit that script and re-run it, don't edit this file.", "",
            '[node name="Riptide" type="Node3D"]',
            'metadata/map_name = "Riptide"',
            spawner_meta(),
            'metadata/raid = {"raid_time": 900.0}',
            'metadata/stairs = {"boxes": PackedFloat32Array(' + ", ".join(fmt(v) for b in stair_boxes for v in b)
            + '), "ramps": PackedFloat32Array(' + ", ".join(fmt(v) for r in stair_ramps for v in r) + ")}",
            f"metadata/kill_height = {fmt(SEABED - 16.0)}",   # (0.35.16: well under the lab and the sea bed)
            'metadata/look = "res://assets/looks/storm_blue.tres"',
            'metadata/rain = true',
            'metadata/no_breath = true',   # (0.35.26, owner: no out-of-breath "woosh" on Riptide)
            minimap_meta(),
            "",
            '[node name="Level" type="Node3D" parent="."]', "",
            '[node name="Blocks" type="StaticBody3D" parent="Level"]',
            'script = ExtResource("1_boxmap")',
            "colors = PackedColorArray(" + ", ".join(f"{fmt(r)}, {fmt(g)}, {fmt(b)}, 1" for _, (r, g, b) in COLOURS) + ")",
            "boxes = PackedFloat32Array(" + ", ".join(fmt(v) for b in boxes for v in b) + ")",
            "window_panes = PackedFloat32Array(" + ", ".join(fmt(v) for p in window_panes for v in p) + ")",
            "bar_boxes = PackedFloat32Array(" + ", ".join(fmt(v) for b in bars for v in b) + ")",
            "sight_boxes = PackedFloat32Array(" + ", ".join(fmt(v) for b in sight_boxes for v in b) + ")",
            "shaped_points = PackedVector3Array(" + ", ".join(v for p in solid_mesh[0] for v in p) + ")",
            "shaped_indices = PackedInt32Array(" + ", ".join(str(i) for i in solid_mesh[1]) + ")",
            "shot_points = PackedVector3Array(" + ", ".join(v for p in shot_mesh[0] for v in p) + ")",
            "shot_indices = PackedInt32Array(" + ", ".join(str(i) for i in shot_mesh[1]) + ")",
            "colour_names = PackedStringArray(" + ", ".join(f'"{name}"' for name, _ in COLOURS) + ")",
            # (the port's ground is drawn as paving: it sounds like it; 3 = BoxMap.SURFACE_CONCRETE)
            f"floor_rects = PackedFloat32Array({fmt(-HALF)}, {fmt(-HALF)}, -29, {fmt(HALF)}, 3)",
            f"terrain_colour = {C['sand']}",
            'ground_material = ExtResource("12_ground")',
            "terrain_xs = PackedFloat32Array(" + ", ".join(fmt(x) for x in xs) + ")",
            "terrain_zs = PackedFloat32Array(" + ", ".join(fmt(z) for z in zs) + ")",
            "terrain_heights = PackedFloat32Array(" + ", ".join(fmt(h) for h in hs) + ")",
            f"water_colour = {C['water']}",
            ""] + sea
    for name, sid, text, x, y, z, *delay in switches:
        out += [f'[node name="{name}" type="StaticBody3D" parent="Level"]', f"transform = {xform(x, y, z)}",
                'script = ExtResource("9_switch")', f'switch_id = "{sid}"', f'prompt_text = "{text}"',
                "alarm_near_db = -10"]   # (0.43.1, owner) half as loud to a player near it
        out += ([f"open_delay = {fmt(delay[0])}"] if delay else []) + [""]
    if shown:
        out += ['[node name="Models" type="Node3D" parent="Level"]', ""]
    for m in shown:
        out += [f'[node name="{m["name"]}" parent="Level/Models" instance=ExtResource("m_{m["name"]}")]',
                f"transform = {xform(m['x'], 0.0, m['z'])}", 'script = ExtResource("m_pixel")', ""]
    out += ['[node name="Ladders" type="Node3D" parent="Level"]', ""]
    for i, (x, y, z, yaw, height, place, hook, drop) in enumerate(ladders):
        out += [f'[node name="Ladder{i + 1}" parent="Level/Ladders" instance=ExtResource("{ids["ladder"]}")]',
                f"transform = {xform(x, y, z, yaw)}", f"height = {fmt(height)}", "made_of = 1"]
        out += ["hooked = true"] * hook + [f"hook_drop = {fmt(drop)}"] * (drop != 0.0) + [f'metadata/place = "{place}"', ""]
    out += ['[node name="Loot" type="Node3D" parent="."]', ""]
    for name, kind, x, y, z, yaw, table, place in loot:
        x, z, yaw = LOOT_SPOT.get(name, (x, z, yaw))
        x, z = x + LOOT_NUDGE.get(name, (0, 0))[0], z + LOOT_NUDGE.get(name, (0, 0))[1]
        look = LOOT_LOOKS[kind].get(place, DEFAULT_LOOK[kind])
        out += [f'[node name="{name}" parent="Loot" instance=ExtResource("{ids[kind]}")]',
                f"transform = {xform(x, y, z, yaw)}", f'metadata/place = "{place}"', f'metadata/look = "{look}"']
        out += ([f'loot_table = "{table}"'] if table != kind else [])
        out += (["metadata/locked = true"] if place in LOCKED_PLACES else []) + [""]   # (behind a key door: the AI leave it)
    out += ['[node name="KeyDoors" type="Node3D" parent="."]', ""]
    for name, x, y, z, yaw, key, place in key_doors:     # (a door leaf filling the doorway, a bit wider than it)
        out += [f'[node name="{name}" parent="KeyDoors" instance=ExtResource("{ids["door"]}")]',
                f"transform = {xform(x, y, z, yaw)}", f'key = "{key}"', 'look = "plain"',
                f"size = Vector3({fmt(DOOR_W + 0.2)}, {fmt(DOOR_H + 0.05)}, 0.12)", f'metadata/place = "{place}"', ""]
    out += ['[node name="Extracts" type="Node3D" parent="."]', ""]
    for name, title, x, y, z, *power in extracts:
        out += [f'[node name="{name}" parent="Extracts" instance=ExtResource("2_extract")]',
                f"transform = {xform(x, y, z)}", f'extract_name = "{title}"']
        out += [f"headroom = {fmt(EXTRACT_ROOM[name])}"] if name in EXTRACT_ROOM else []
        out += ([f'needs_power = "{power[0]}"'] if power else []) + [""]
    out += ['[node name="PlayerSpawns" type="Node3D" parent="."]', ""]
    for i, (x, y, z) in enumerate(player_spawns):
        out += [f'[node name="Spawn{i + 1}" type="Marker3D" parent="PlayerSpawns"]', f"transform = {xform(x, y + 0.1, z)}", ""]
    out += ['[node name="EnemySpawns" type="Node3D" parent="."]', ""]
    for i, (x, y, z, zone) in enumerate(enemy_spawns):
        out += [f'[node name="EnemySpawn{i + 1}" type="Marker3D" parent="EnemySpawns"]', f"transform = {xform(x, y + 0.1, z)}"]
        out += ([f'metadata/zone = "{zone}"'] if zone else []) + [""]
    for i, (x, y, z) in enumerate(boss_starts):
        out += [f'[node name="BossStart{i + 1}" type="Marker3D" parent="EnemySpawns"]', f"transform = {xform(x, y + 0.1, z)}",
                "metadata/boss_start = true", 'metadata/boss_zone = "Lab"', ""]
    for i, (x, y, z, fx, fz) in enumerate(perches):
        out += [f'[node name="Perch{i + 1}" type="Marker3D" parent="EnemySpawns"]', f"transform = {xform(x, y + 0.3, z)}",
                "metadata/perch = true", f"metadata/face = Vector3({fx}, 0, {fz})", ""]
    with open(OUT, "w") as f:
        f.write("\n".join(out))


def main():
    quay()
    north_point()
    terminal()
    plaza()
    grain()
    shipyard()
    transit_sheds()
    war_shore()
    breakers()
    south_props()
    ship_rails()
    crossings()
    ship()
    moon_pool()
    with modeled("leviathan_hull", 48.0, 0.0):
        drill_floor()
    bow_stairs()
    with modeled("bridge_tower", 48.0, 90.0):
        tower()
    with modeled("site_zero", 48.0, 0.0):    # (art step 4)
        lab()
    roof_access()
    ai()
    settle_tops()
    lift_ground_floors()
    write_model_boxes()
    swapped, unused = shape_boxes()
    write_scene()
    print(f"drawn hitboxes: {swapped} pieces ({len(shaped) // 3} solid triangles, {len(shots) // 3} for shots only)"
          + (f"; {unused} shapes found no box: run fit_shapes.py again" if unused else ""))
    print(f"riptide: {len(boxes)} boxes, {len(loot)} loot, {len(ladders)} ladders, {len(extracts)} extracts, "
          f"{len(player_spawns)} player spawns, {len(enemy_spawns)} enemy spawns -> {os.path.normpath(OUT)}")


if __name__ == "__main__":
    main()
