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

import contextlib
import json
import math
import os
import random
import sys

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
GROUND_COLOURS = ("paving", "path", "asphalt", "lawn")   # (art pass) flat paint in these is drawn by the ground's shader

boxes = []          # (cx, cy, cz, sx, sy, sz, yaw, pitch, colour, flag) in Godot metres
key_doors = []      # (0.43.20) locked doors (KeyDoor): (name, x, y, z, yaw, key, place, width); you walk up from its -z side
loot = []           # (name, kind, x, y, z, yaw, table, place, look)
prop_boxes = []     # (park round 2) furniture that stops players only: Godot x, y, z, size x, y, z, yaw (BoxMap prop_boxes)
ladders = []        # (x, y, z, yaw, height, place)
extracts = []       # (name, label, x, y, z[, power switch id])
# Where the starts were until 0.41.1: the scatter still keeps clear of these, so moving a start doesn't reshuffle every
# bush and crate (and need all the models redrawn). A new start goes where nothing stands already.
SCATTER_STARTS = [(15, 297), (70, 340), (150, 345), (285, 345), (230, 26), (80, 26), (345, 170), (353, 318)]
player_spawns = []  # (x, y, z): every two at least 100 m apart (0.41.1, owner 2026-12-22)
enemy_spawns = []
perches = []
volt_spots = []   # (x, z, y, face x, face z, kind): Volt's patrol on the Drop Tower (0.40.21)
switches = []
labels = []         # (text, u, v, big) for the minimap
footprints = []     # (u0, v0, u1, v1) of buildings and rides
holes = []          # terrain holes (u0, v0, u1, v1)
box_meta = []       # (art pass) one per box: [forced model or None, kind, group, group id]
openings = []       # (art pass) [model or None, axis "x"/"z", at, a0, a1, y0, y1, t] in Godot metres
rooms = []          # (art pass) inside volumes (x0, y0, z0, x1, y1, z1), Godot metres: their wall faces are painted inside
ground_paint = []   # (art pass) indices of the flat ground paint (paths, plazas, lots, lawns): drawn by the ground


# ---------------------------------------------------------------- the art pass: models, kinds, groups
# (Park art step 1) As on Riptide (gen_riptide.py `modeled`): the gray box stays the collision, exactly as before, and
# once assets/models/buildings/<model>.glb exists its boxes aren't drawn (BoxMap flag 2, or 3 if looks only): the model
# draws them. Every drawn box belongs to one model: the zone function's (`with modeled(...)`) or, for the paths'
# dressing, stalls and fillers, the zone it stands in (`region`). The models' boxes go to
# art_source/buildings/<model>.json (relative to the model's origin, the middle of its boxes, at y 0) for
# art_source/scripts/make_park.py. The flat ground paint (paths, plazas, car parks, lawns) is drawn by the ground's
# shader instead (art_source/buildings/park_ground.json -> assets/textures/park_ground_mask.png).
#
# Each box has a `kind` (what the piece is) and a `group` with a number (what it belongs to: one booth, one shop, the
# carousel...), so later steps can hook set-pieces onto them. Kinds (helpers give the defaults, zones name the rest):
#   structure: wall, floor, roof, slab, landing, ramp, stair_core, parapet, rail, fence, post, beam, pier, kerb,
#              platform, lintel, arch, facade, tower
#   props:     crate, counter, bar, desk, table, bench, lounger, cabinet, bed? (none), cart, cart_awning, kiosk,
#              kiosk_roof, shop, shop_roof, awning, planter, bush, hedge, rock, garden_wall, marking, sign, clock_face,
#              turnstile, pay_station, cable_drum, panel, coffin, gravestone, wagon, stage, seats, float, float_top,
#              jump_ramp, wreck, shed, shed_roof, boat, pontoon
#   vehicles:  car_body, car_cabin, truck, bus, van, container, train, kart
#   rides:     carousel_base, carousel_core, carousel_canopy, carousel_top, carousel_pole, horse, swing_mast,
#              swing_hat, swing_chain, swing_seat, swing_base, para_base, para_mast, para_arm, para_car,
#              spinner_base, spinner_hub, spinner_arm, spinner_car, teacup, teacup_base, kiddie_train, tyre_wall,
#              kart_island, bumper_floor, bumper_post, bumper_roof, bumper_rail, bumper_car, wheel_rim, wheel_spoke,
#              gondola, wheel_axle, wheel_leg, coaster_track, coaster_post, drop_hat, seat_ring, drop_base,
#              pirate_frame, pirate_hull, pirate_mast, slide, flume_wall, flume_water, pool_rim, pool_water,
#              wave_pool_wall, wave_water, monorail_beam, monorail_pier, windmill, windmill_blade, castle,
#              golf_border
#   outside:   town_wall, town_roof, field, far_water, road, highway, far_car, skyline, skyline_roof, hill
# Groups: hotel, monorail, monorail_station, gift_shop, gate_arch, clock_tower, ticket_office, ticket_booth, stairwell,
# carousel, food_court, saloon, sheriff, arcade, photo_studio, candy_shop, theater, booth, prize_shop, bumper_cars,
# swings, stall, food_cart, planter, shelter, paratrooper, shooting_gallery, haunted_house, pirate_ship, go_karts,
# pit_hut, kiddie_land, teacups, spinner, mini_golf, golf_hut, coaster, coaster_station, lift_hill, drop_tower,
# sky_wheel, wheel_hut, wheel_tower, stunt_arena, backlot, control_room, warehouse, workshop, staff_offices,
# splash_zone, slide_tower, wave_pool, flume, first_aid, changing_rooms, highway, yard, parking, bus_shelter, kiosk,
# lake_walk, pier, boathouse, boat_shed, pontoon, staff_tunnel, shop, kiosk_row, photo_spot, hotel_garden,
# rockwork, town, skyline, hills, pool_terrace, hub_ring, maintenance_cart, wagon, crates, car, truck, bus, van,
# container, fence, sign
MODEL_JSON_DIR = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "art_source", "buildings")
GROUND_JSON = os.path.join(MODEL_JSON_DIR, "park_ground.json")
GROUND_MASK = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "assets", "textures", "park_ground_mask.png")
_model = [None]
_kind = [None]
_group = [None]
_group_n = [0]
_room_style = [None]  # (touch-up 2026-12-19) a room type that overrides the group's for the rooms made inside


@contextlib.contextmanager
def room_style(name):
    """Rooms made inside get this look (hotel_lobby, hotel_corridor...), not their group's (make_park.py ROOM_LOOKS)."""
    _room_style.append(name)
    try:
        yield
    finally:
        _room_style.pop()


def model_path(name):
    return os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "assets", "models", "buildings", name + ".glb")


@contextlib.contextmanager
def modeled(name):
    """Boxes made inside belong to this model (wherever they stand)."""
    _model.append(name)
    try:
        yield
    finally:
        _model.pop()


@contextlib.contextmanager
def kinded(kind):
    """Boxes made inside get this kind (the helpers' own kinds give way to it)."""
    _kind.append(kind)
    try:
        yield
    finally:
        _kind.pop()


@contextlib.contextmanager
def grouped(name, gid=None):
    """Boxes made inside belong to one thing (a booth, a shop, the carousel): its name and a number of its own.
    (gid: a fixed number, for things added later: the booths' and shops' names go by their numbers, so counting on
    would rename them all.)"""
    if gid is None:
        _group_n[0] += 1
        gid = _group_n[0]
    _group.append((name, gid))
    try:
        yield
    finally:
        _group.pop()


def _add(b, kind=None):
    """Every box goes through here: the box itself (unchanged: layout and collision are the gray box's) and its art
    notes. A kind named by an enclosing `kinded` wins over the helper's default."""
    g = _group[-1] or (None, 0)
    boxes.append(b)
    box_meta.append([_model[-1], _kind[-1] or kind, g[0], g[1]])


def region(u, v):
    """The model a box standing at layout (u, v) belongs to, when its zone function doesn't name one."""
    if not (-0.5 <= u <= M + 0.5 and -0.5 <= v <= M + 0.5):
        du, dv = u - HALF, v - HALF
        if abs(du) > abs(dv):
            return "park_outside_e" if du > 0 else "park_outside_w"
        return "park_outside_s" if dv > 0 else "park_outside_n"
    if v < 27:
        return "park_highway"
    if u >= 240 and v < 110:
        return "park_backlot"
    if 140 <= u <= 222 and 288 <= v < 332:
        return "park_gate"
    if v >= 318:
        return "park_parking"
    if u >= 318:
        return "park_lake"
    if u < 30:
        return "park_hotel"
    if v < 150:
        return "park_north_west" if u < 150 else "park_north"
    if u < 100:
        return "park_west"
    if v >= 200 and u < 180:
        return "park_frontier"
    if u >= 262 and v >= 226:
        return "park_splash"
    if v >= 200:
        return "park_midway"
    if u >= 240:
        return "park_east"
    return "park_hub"


def _opening(axis, at, a0, a1, y0, y1, t, lo=0.0):
    """A door or window cut in a wall (Godot metres): the model frames it (a dark frame, a sill under a window)."""
    gid = (_group[-1] or (None, 0))[1]
    if axis == "u":
        openings.append([_model[-1], "x", at - HALF, a0 - HALF, a1 - HALF, y0, y1, t, gid, _kind[-1] or "wall", lo])
    else:
        openings.append([_model[-1], "z", at - HALF, a0 - HALF, a1 - HALF, y0, y1, t, gid, _kind[-1] or "wall", lo])


def _room(u0, u1, v0, v1, y0, y1):
    x0, z0 = G(min(u0, u1), min(v0, v1))
    x1, z1 = G(max(u0, u1), max(v0, v1))
    rooms.append((x0, y0, z0, x1, y1, z1, _room_style[-1] or (_group[-1] or (None, 0))[0] or ""))


def G(u, v):
    """Layout metres -> Godot x, z."""
    return u - HALF, v - HALF


def fmt(v):
    s = f"{v:.3f}".rstrip("0").rstrip(".")
    if s in ("-0", ""):
        return "0"
    return s


def box(u0, y0, v0, u1, y1, v1, colour, solid=True, kind=None):
    """An axis-aligned box between two corners (layout metres, y up)."""
    u0, u1 = min(u0, u1), max(u0, u1)
    y0, y1 = min(y0, y1), max(y0, y1)
    v0, v1 = min(v0, v1), max(v0, v1)
    if u1 - u0 < 0.01 or y1 - y0 < 0.01 or v1 - v0 < 0.01:
        return
    x, z = G((u0 + u1) / 2, (v0 + v1) / 2)
    _add((x, (y0 + y1) / 2, z, u1 - u0, y1 - y0, v1 - v0, 0.0, 0.0, C[colour], 1 if solid else 0), kind)


def obox(cu, cy, cv, su, sy, sv, yaw, colour, pitch=0.0, solid=True, kind=None):
    """A turned box: centre, size, yaw in degrees (local z along (sin yaw, cos yaw) in u, v), pitch."""
    x, z = G(cu, cv)
    _add((x, cy, z, su, sy, sv, yaw, pitch, C[colour], 1 if solid else 0), kind)


def beam(a, b, w, h, colour="steel", solid=True, kind="beam"):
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
    obox((au + bu) / 2, (ay + by) / 2, (av + bv) / 2, w, h, length, yaw, colour, pitch, solid, kind=kind)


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
    obox(cu, cy, cv, width, t, length, yaw, colour, pitch, kind="ramp")


def wall(axis, at, a0, a1, y0, h, colour="wall", openings=(), t=WALL_T, solid=True):
    """A wall along u (axis "u", at = v) or along v (axis "v", at = u) from a0 to a1, with openings
    (centre, width, bottom, top) cut out of it."""
    a0, a1 = min(a0, a1), max(a0, a1)
    cuts = [(max(c - w / 2, a0), min(c + w / 2, a1), lo, min(hi, h)) for c, w, lo, hi in openings]
    for c0, c1, lo, hi in cuts:
        if c1 - c0 > 0.01 and hi - lo > 0.01:
            _opening(axis, at, c0, c1, y0 + lo, y0 + hi, t, lo)

    def piece(p0, p1, b, top):
        if p1 - p0 < 0.01 or top - b < 0.01:
            return
        if axis == "u":
            box(p0, y0 + b, at - t / 2, p1, y0 + top, at + t / 2, colour, solid, kind="wall")
        else:
            box(at - t / 2, y0 + b, p0, at + t / 2, y0 + top, p1, colour, solid, kind="wall")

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
                box(run[0], top - t, vs[j], run[1], top, vs[j + 1], colour, kind="roof" if colour == "roof" else "floor")
                run = None
        if run:
            box(run[0], top - t, vs[j], run[1], top, vs[j + 1], colour, kind="roof" if colour == "roof" else "floor")


def room(u0, u1, v0, v1, y, h, colour="wall", n=(), s=(), w=(), e=(), floor=None, roof="roof", t=WALL_T):
    """Four walls (openings per side), an optional floor and roof."""
    _room(u0, u1, v0, v1, y, y + h + (SLAB_T if roof else 0.0))
    wall("u", v0, u0, u1, y, h, colour, n, t)
    wall("u", v1, u0, u1, y, h, colour, s, t)
    wall("v", u0, v0, v1, y, h, colour, w, t)
    wall("v", u1, v0, v1, y, h, colour, e, t)
    if floor:
        slab(u0, u1, v0, v1, y, floor)
    if roof:
        slab(u0, u1, v0, v1, y + h + SLAB_T, roof)


def ladder(u, y, v, yaw, height, place, made="steel", hook=True):
    """(0.43.0) `made`: "wood" (the lake's jetties), "steel" or "pool" (scripts/ladder.gd). `hook`: a metal one's rails
    curve over onto the floor it leads to; not where it comes up through a hatch."""
    x, z = G(u, v)
    ladders.append((x, y, z, yaw, height, place, ("wood", "steel", "pool").index(made), hook and made != "wood"))


POOL_Y = -0.35       # (park cover round) the sunken pools' water: 35 cm under the paving, 8 cm coping over it
keep_out = []        # (park cover round) (u0, v0, u1, v1) the dressing keeps off (not buildings: not on the minimap)
pools = []           # (u0, v0, u1, v1, surface y, deep v0, deep v1) in layout metres: swim water and its look


def sunk_pool(u0, v0, u1, v1, depth, ladders=(), beach=0.0):
    """(park cover round) A real pool sunk in the paving (layout metres u0..u1, v0..v1 = the water): tiled walls 30 cm
    thick with an 8 cm coping round the top, a floor `depth` under the water, deep enough to swim (a SwimZone), and
    ladders out (side "N"/"S"/"W"/"E", where along it). beach > 0: the south `beach` metres slope up out of the water
    (a wave pool's beach); the swim water stops where the beach starts."""
    T = 0.3
    holes.append((u0 - T, v0 - T, u1 + T, v1 + T))
    bottom = POOL_Y - depth
    for y0, y1, kind in ((bottom - 0.3, 0.0, "pool_wall"), (0.0, 0.08, "pool_coping")):
        with kinded(kind):
            box(u0 - T, y0, v0 - T, u1 + T, y1, v0, "concrete")
            box(u0 - T, y0, v1, u1 + T, y1, v1 + T, "concrete")
            box(u0 - T, y0, v0, u0, y1, v1, "concrete")
            box(u1, y0, v0, u1 + T, y1, v1, "concrete")
    deep1 = v1 - beach
    box(u0, bottom - 0.3, v0, u1, bottom, v1 if beach else deep1, "pool", kind="pool_floor")
    if beach:
        low = POOL_Y - 0.8
        with kinded("pool_floor"):
            box(u0, bottom, deep1, u1, low - 0.3, v1, "pool")                 # (under the beach: no gap below it)
        ramp(((u0 + u1) / 2, low, deep1), ((u0 + u1) / 2, -0.02, v1), u1 - u0, "pool", t=0.3)
        boxes_meta_kind("pool_beach")
    box(u0, POOL_Y - 0.02, v0, u1, POOL_Y, v1, "pool", solid=False, kind="pool_water")
    pools.append((u0, v0, u1, v1, POOL_Y, v0, deep1, bottom))
    keep_out.append((u0 - T, v0 - T, u1 + T, v1 + T))   # (no cover dressing in the water)
    for side, at in ladders:
        top = 0.08 - (POOL_Y - 1.6)
        if side == "N":
            ladder(at, POOL_Y - 1.6, v0 + 0.4, 0, top, "Water", "pool")
        elif side == "S":
            ladder(at, POOL_Y - 1.6, deep1 - 0.4, 180, top, "Water", "pool")
        elif side == "W":
            ladder(u0 + 0.4, POOL_Y - 1.6, at, 90, top, "Water", "pool")
        else:
            ladder(u1 - 0.4, POOL_Y - 1.6, at, -90, top, "Water", "pool")


def boxes_meta_kind(kind):
    """The last box made gets this kind (ramp() names its own)."""
    box_meta[-1][1] = kind


# (hitbox sweep, 2026-12-23) How far (x, z) these containers move when the scene is written: each stood 0.45-0.78 m off a wall,
# a slot narrower than a body (0.8 m): jump into it and you were wedged, or put out on the roof. Found by
# tools/loot_slots.gd (it prints none when they are all shut).
LOOT_NUDGE = {
    "Hotel_Crate55": (-0.48, 0.0), "Hotel_Locker56": (0.73, 0.0), "GiftShop_Crate1": (0.0, -0.73),
    "Tunnel_Crate2": (-0.68, 0.0), "Saloon_Crate1": (0.0, -0.73), "Arcade_Crate1": (0.0, 0.73),
    "Grocery_Crate1": (0.0, -0.53), "Theater_Crate3": (0.0, -0.73), "KiddieLand_Crate1": (-0.73, 0.0),
    "MiniGolf_Crate1": (0.0, -0.73), "GunStore_Locker2": (0.0, 0.76), "SkyWheel_Locker1": (0.6, 0.0),
    "Offices_Crate3": (0.58, 0.0), "Changing_Locker1": (0.0, 0.45),
}


def add_loot(place, kind, u, y, v, yaw=0.0, table=None, look=None):
    """A loot spot. `look` (park round 2, as Riptide's LOOT_LOOKS) names the container's model from
    LootContainer.LOOKS (filing, kitchen, toolbox...): its front faces -v at yaw 0 (back to a wall on its +v side),
    +v at 180, -u at 90, +u at -90; the kind still picks the loot table."""
    n = sum(1 for item in loot if item[0].startswith(place + "_")) + 1
    x, z = G(u, v)
    loot.append((f"{place}_{kind.capitalize()}{n}", kind, x, y, z, yaw, table or kind, place, look))


def furn(kind, cu, cv, w, d, h, yaw=0.0, y=0.0, colour="wood", solid=True):
    """(Park round 2, interiors) A piece of furniture, drawn by art_source/scripts/park_furniture.py as `kind` (fu_*):
    centre (cu, cv), w across, d deep, h high, standing at y; its front faces -v at yaw 0 (its back to a wall on its
    +v side), +v at 180, -u at 90, +u at -90 (as a loot container faces). Looks only in the gray box (flag 0); when
    `solid` it also gets a box on BoxMap's props layer (`prop_boxes`, as on Old Bloxov) that stops players only: the
    AI's paths, shots and eyes pass as before, so the navigation bake doesn't change."""
    obox(cu, y + h / 2, cv, w, h, d, yaw, colour, solid=False, kind=kind)
    if (solid and h > 0.3) or (kind in ON_COUNTER and y >= 0.5):
        x, z = G(cu, cv)
        cy, sy = math.cos(math.radians(yaw)), math.sin(math.radians(yaw))
        for (lx, lz, pw, pd, y0, y1) in prop_parts(kind, w, d, h):
            prop_boxes.append((round(x + lx * cy + lz * sy, 3), y + (y0 + y1) / 2, round(z - lx * sy + lz * cy, 3),
                               pw, y1 - y0, pd, yaw))


ON_COUNTER = ("fu_register", "fu_jars", "fu_bottles", "fu_tv")   # (small things on a counter, laid as solid=False:
# they still stop a player who climbs onto the counter, so the counter top isn't walk-through clutter)


def prop_parts(kind, w, d, h):
    """(Sweep, 2026-12-19) The players-only collision of a piece of furniture as boxes that follow its drawn shape
    (park_furniture.py), so there's no solid air above a seat, round a lamp or over a dresser: (x, z centre in its own
    frame with +z its back, w, d, y0, y1). One full box for anything that is a block anyway."""
    def back(t, y1=h):
        return (0.0, d / 2 - t / 2, w, t, 0.0, y1)
    if kind in ("fu_armchair", "fu_sofa"):
        return [(0.0, -0.1, w, d - 0.2, 0.0, 0.5), back(0.2)]
    if kind == "fu_chair":
        return [(0.0, 0.0, w, d, 0.0, 0.5), back(0.08)]
    if kind in ("fu_bed", "fu_cot"):
        return [(0.0, 0.0, w, d, 0.0, 0.56), back(0.08)]
    if kind == "fu_tv_dresser":
        return [(0.0, 0.0, w, d, 0.0, 0.8), (0.0, 0.05, min(w * 0.7, 1.0), 0.1, 0.8, h)]
    if kind == "fu_nightstand" and h > 0.75:
        return [(0.0, 0.0, w, d, 0.0, 0.6), (0.0, 0.05, 0.2, 0.2, 0.6, h)]
    if kind == "fu_desk" and h > 1.0:
        return [(0.0, 0.0, w, d, 0.0, 0.78), (-w * 0.15, d * 0.15, 0.5, 0.1, 0.78, h)]
    if kind == "fu_desk":
        return [(0.0, 0.0, w, d, 0.0, 0.78)]
    if kind == "fu_coat_stand":   # (touch-up: the pole and the coats round it)
        return [(0.0, 0.0, 0.4, 0.4, 0.0, h)]
    if kind == "fu_lamp":    # (a pole and a 0.45 m shade: a column you bump into, the shade a hair outside it)
        return [(0.0, 0.0, 0.3, 0.3, 0.0, h)]
    if kind == "fu_booth":    # (two benches with high backs, a table between: along d)
        return [(0.0, s * (d / 2 - 0.3), w, 0.6, 0.0, 0.48) for s in (-1, 1)] + \
               [(0.0, s * (d / 2 - 0.06), w, 0.12, 0.0, h) for s in (-1, 1)] + [(0.0, 0.0, w - 0.1, d - 1.25, 0.0, 0.76)]
    if kind == "fu_seat_row":    # (up to the arms' tops: the iron standards between the seats stand to 0.66 m)
        return [(0.0, -0.04, w, d - 0.2, 0.0, 0.66), back(0.1)]
    if kind == "fu_workbench":   # (the top with its vice and toolbox, the pegboard behind when it's tall)
        return [(0.0, 0.0, w, d, 0.0, 1.0)] + ([back(0.06)] if h > 1.3 else [])
    if kind == "fu_backbar":     # (the cupboard, then the back with its shelves of bottles)
        return [(0.0, 0.0, w, d, 0.0, 0.9), back(min(d, 0.27))]
    if kind == "fu_stool":
        return [(0.0, 0.0, min(w, d), min(w, d), 0.0, h)]
    if kind == "fu_table_set":   # (the table, then its chairs at the sides: park_furniture.table_set)
        tl = d - 0.8 if d > 1.5 else d - 0.1
        sides = [(-1, 0), (1, 0)] + ([(0, -1), (0, 1)] if d > 1.5 else [])
        return [(0.0, 0.0, w - 0.8, tl, 0.0, 0.76)] + \
               [(sx * (w / 2 - 0.22), sz * (d / 2 - 0.22), 0.44, 0.44, 0.0, min(0.95, h)) for sx, sz in sides]
    if kind == "fu_card_table":  # (the round table, then its four stools round it: park_furniture.card_table)
        r = min(w, d) / 2 - 0.45
        return [(0.0, 0.0, 2 * r + 0.04, 2 * r + 0.04, 0.0, 0.77)] + \
               [(math.cos(a) * (r + 0.22), math.sin(a) * (r + 0.22), 0.5, 0.5, 0.0, 0.475)
                for a in (math.pi / 2 * k + 0.4 for k in range(4))]
    if kind == "fu_console" and h > 1.2:     # (the desk, then the monitors on their shelf at the back, 1.31 m)
        return [(0.0, 0.0, w, d, 0.0, 1.0), (0.0, d / 2 - 0.2, w, 0.1, 0.0, 1.32)]
    return [(0.0, 0.0, w, d, 0.0, h)]


def wdeco(kind, side, wall_at, along, y, w, h, t=0.04):
    """(Park round 2) A flat thing on a wall (a picture, a clock, a poster, a notice board): `side` is the wall the
    room's inside faces ("N": the wall at v = wall_at, the thing faces +v; "S" faces -v; "W": the wall at u =
    wall_at, faces +u; "E" faces -u), `along` its middle along the wall, `y` its bottom, w x h its size."""
    off = WALL_T / 2 + 0.01 + t / 2    # (the wall face is WALL_T / 2 off its line; the frame 1 cm proud)
    cu, cv, yaw = {"N": (along, wall_at + off, 180.0), "S": (along, wall_at - off, 0.0),
                   "W": (wall_at + off, along, -90.0), "E": (wall_at - off, along, 90.0)}[side]
    furn(kind, cu, cv, w, t, h, yaw, y=y, solid=False)


FACE = {"N": 180.0, "S": 0.0, "W": -90.0, "E": 90.0}   # (a thing against the wall on that side of a room faces in)
LOOK_DEPTH = {"safe": 0.7, "locker": 0.5, "wardrobe": 0.55, "gun_cabinet": 0.45, "filing": 0.6, "med_cabinet": 0.4,
              "toolbox": 0.5, "dresser": 0.5, "kitchen": 0.6, "chest": 0.55, "hard_case": 0.6, "weapon_case": 0.55,
              "duffel": 0.45, "stock_boxes": 0.6, "stock_meds": 0.6, "stock_tv": 0.6, "stock_shoes": 0.6,
              "laundry_cart": 0.6}


def _against(side, wall_at, along, depth, gap=0.03, t=WALL_T):
    """The middle of a thing `depth` deep with its back to a wall (side as in wdeco), and the yaw that faces it in."""
    off = t / 2 + gap + depth / 2
    return {"N": (along, wall_at + off), "S": (along, wall_at - off), "W": (wall_at + off, along),
            "E": (wall_at - off, along)}[side] + (FACE[side],)


def wfurn(kind, side, wall_at, along, w, d, h, y=0.0, gap=0.03, solid=True):
    """furn() with its back to a wall: side "N" = the wall at v = wall_at (the room is south of it, the thing faces
    +v), "S" faces -v, "W" (the wall at u = wall_at) faces +u, "E" faces -u."""
    cu, cv, yaw = _against(side, wall_at, along, d, gap)
    furn(kind, cu, cv, w, d, h, yaw, y=y, solid=solid)


def wloot(place, kind, side, wall_at, along, look, y=0.0, table=None):
    """A loot container with its back to a wall, facing into the room (`look`: LootContainer.LOOKS; the container's
    own box stands back against the wall when it is thinner than 0.6 m, so its origin sits 0.3 m out)."""
    cu, cv, yaw = _against(side, wall_at, along, max(0.6, LOOK_DEPTH.get(look, 0.6)), 0.03)
    add_loot(place, kind, cu, y, cv, yaw, table=table, look=look)


def desk_chair(side, wall_at, along, y=0.0, w=1.4, monitor=True):
    """(Park round 2, agent G) A desk with its back to a wall and a chair in front of it, facing it."""
    cu, cv, yaw = _against(side, wall_at, along, 0.7)
    furn("fu_desk", cu, cv, w, 0.7, 1.1 if monitor else 0.95, yaw, y=y)
    du, dv = {"N": (0, 0.85), "S": (0, -0.85), "W": (0.85, 0), "E": (-0.85, 0)}[side]
    furn("fu_chair", cu + du, cv + dv, 0.5, 0.5, 1.0, (yaw + 180.0) % 360.0, y=y)


def spawn(u, v, y=0.0):
    x, z = G(u, v)
    player_spawns.append((x, y, z))


def label(text, u, v, big=0):
    labels.append((text, u, v, big))


def footprint(u0, v0, u1, v1):
    footprints.append((min(u0, u1), min(v0, v1), max(u0, u1), max(v0, v1)))


def mirror_v(start, v_sum, ostart=None):
    """Mirror the boxes (and the openings, from `ostart`) added since `start` north-south about v = v_sum / 2."""
    z_sum = v_sum - 2 * HALF
    for i in range(start, len(boxes)):
        cx, cy, cz, sx, sy, sz, yaw, pitch, colour, flag = boxes[i]
        boxes[i] = (cx, cy, z_sum - cz, sx, sy, sz, 180.0 - yaw if (yaw or pitch) else 0.0, pitch, colour, flag)
    for o in openings[ostart if ostart is not None else len(openings):]:
        if o[1] == "x":
            o[2] = z_sum - o[2]
        else:
            o[3], o[4] = z_sum - o[4], z_sum - o[3]


def stairwell(u0, v0, levels, doors, colour="concrete", roof=True, flip=False):
    """An 8 x 14 m walled switchback stairwell at (u0, v0) serving `levels` (top first), with doors
    {level index: side}. Even levels land on the north landing, odd ones on the south; flip mirrors it."""
    with grouped("stairwell"):
        _stairwell(u0, v0, levels, doors, colour, roof, flip)


def _stairwell(u0, v0, levels, doors, colour, roof, flip):
    start, ostart = len(boxes), len(openings)
    if flip:
        doors = {k: {"N": "S", "S": "N"}.get(s, s) for k, s in doors.items()}
    u1, v1 = u0 + 8.0, v0 + 14.0
    for k, y in enumerate(levels):
        north = k % 2 == 0
        with kinded("landing"):
            slab(u0, u1, v0 if north else v1 - 3.0, v0 + 3.0 if north else v1, y, "concrete")
        if k + 1 < len(levels):
            y2 = levels[k + 1]
            if north:
                ramp((u0 + 1.9, y, v0 + 3.0), (u0 + 1.9, y2, v1 - 3.0), 3.8)
            else:
                ramp((u0 + 6.1, y, v1 - 3.0), (u0 + 6.1, y2, v0 + 3.0), 3.8)
    # (park sweep, 2026-12-22, owner: "no textured place ... you can just walk through and there's nothing") the half of
    # the lowest storey no flight comes down in: under the ground it needs a floor of its own (the staff tunnel's hut
    # had none), and the top landing gets a rail where it ends over the open bay.
    # (hitbox sweep, 2026-12-23) ...and right under the upper landing and the flight: that end had been left out, so you
    # fell out of the world there.
    if levels[-1] < -0.5:
        w0, w1 = (v0, v1 - 3.0) if len(levels) % 2 == 0 else (v0 + 3.0, v1)
        box(u0, levels[-1] - SLAB_T, w0, u1, levels[-1], w1, "concrete", kind="landing")
    box(u0 + 4.2, levels[0], v0 + 2.8, u1 - WALL_T / 2, levels[0] + 1.1, v0 + 3.0, "metal", kind="stair_rail")
    top, bottom = levels[0] + 3.2, levels[-1] - SLAB_T
    box(u0 + 3.8, bottom, v0 + 3.0, u0 + 4.2, top, v1 - 3.0, colour, kind="stair_core")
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
    _room(u0, u1, v0, v1, bottom, top + (SLAB_T if roof else 0.0))
    wall("u", v0, u0, u1, bottom, h, colour, sides["N"])
    wall("u", v1, u0, u1, bottom, h, colour, sides["S"])
    wall("v", u0, v0, v1, bottom, h, colour, sides["W"])
    wall("v", u1, v0, v1, bottom, h, colour, sides["E"])
    if roof:
        slab(u0, u1, v0, v1, top + SLAB_T, "roof")
    if flip:
        mirror_v(start, 2 * v0 + 14.0, ostart)
    footprint(u0, v0, u1, v1)


def grid_building(u0, v0, cell, rows, y, h, colour="wall", doors=(), win_every=0, win_phase=0, floor=None,
                  roof="roof", windows_on=("N", "S", "W", "E"), styles=None):
    """A building drawn as a grid of cells: rows of characters, one per cell; ' ' is outside, '#' is solid
    (no walls drawn round it), and walls go between cells with different letters. doors = (i, j, side).
    styles: {letter: room look} (or a function (i, j, letter) -> look) for the rooms' insides (make_park.py)."""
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
    def sty(i, j):
        if styles is None:
            return None
        return styles(i, j, at(i, j)) if callable(styles) else styles.get(at(i, j))

    for j in range(nj):
        i = 0
        while i < ni:
            if at(i, j) in " #":
                i += 1
                continue
            look = sty(i, j)
            k = i
            while k < ni and at(k, j) not in " #" and sty(k, j) == look:
                k += 1
            with room_style(look):
                _room(u0 + i * cell, u0 + k * cell, v0 + j * cell, v0 + (j + 1) * cell, y, y + h + (SLAB_T if roof else 0.0))
            i = k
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
                box(u0 + i * cell, top - SLAB_T, v0 + j * cell, u0 + k * cell, top, v0 + (j + 1) * cell, col,
                    kind="roof" if top > y else "floor")
                i = k


def octagon(cu, cv, r, y0, y1, colour, solid=True, n=None):
    """A round platform of radius r, built from n strips along u (so it reads round from above)."""
    n = n or max(3, min(14, int(r / 1.5)))
    for k in range(n):
        va, vb = cv - r + 2 * r * k / n, cv - r + 2 * r * (k + 1) / n
        d = min(abs(va - cv), abs(vb - cv)) if (va - cv) * (vb - cv) > 0 else 0.0
        half = math.sqrt(max(r * r - d * d, 0.0)) * 0.98
        box(cu - half, y0, va, cu + half, y1, vb, colour, solid, kind="platform")


def ring_wall(cu, cv, r, y0, h, colour, gaps=(), segs=16, t=0.4):
    """A ring of straight wall segments (segment k missing when k is in gaps)."""
    for k in range(segs):
        if k in gaps:
            continue
        a0, a1 = 2 * math.pi * k / segs, 2 * math.pi * (k + 1) / segs
        pu0, pv0 = cu + r * math.cos(a0), cv + r * math.sin(a0)
        pu1, pv1 = cu + r * math.cos(a1), cv + r * math.sin(a1)
        beam((pu0, y0 + h / 2, pv0), (pu1, y0 + h / 2, pv1), t, h, colour, kind="wall")


def paint(u0, v0, u1, v1, colour, lift=0.02):
    """A flat painted patch on the ground (looks only). (Art pass) Big patches of the ground's own colours are drawn by
    the ground's shader; thin lines, pools and the like by their model."""
    if colour in GROUND_COLOURS and min(abs(u1 - u0), abs(v1 - v0)) >= 0.5:
        ground_paint.append(len(boxes))
        box(u0, lift - 0.01, v0, u1, lift, v1, colour, solid=False, kind="ground")
    else:
        box(u0, lift - 0.01, v0, u1, lift, v1, colour, solid=False, kind="marking")


def path(points, width, colour="path", lift=0.03):
    """A painted footpath along a polyline (looks only; the art pass draws it with the ground)."""
    with kinded("ground"):
        _path(points, width, colour, lift)


def _path(points, width, colour, lift):
    for (au, av), (bu, bv) in zip(points, points[1:]):
        ground_paint.append(len(boxes))
        length = math.hypot(bu - au, bv - av)
        yaw = math.degrees(math.atan2(bu - au, bv - av))
        obox((au + bu) / 2, lift - 0.005, (av + bv) / 2, width, 0.01, length + width * 0.5, yaw, colour, solid=False)
    for pu, pv in points[1:-1]:
        n0 = len(boxes)
        octagon(pu, pv, width / 2, lift - 0.012, lift - 0.002, colour, solid=False, n=3)
        ground_paint.extend(range(n0, len(boxes)))


def planter(u0, v0, u1, v1, hedge=False):
    """A low concrete planter with a bush on top (the bush is walk-through and blocks AI sight); hedge=True grows
    a clipped 2 m hedge instead (solid: it hides you and stops shots)."""
    with grouped("planter"):
        box(u0, 0, v0, u1, 0.45, v1, "concrete", kind="planter")
        if hedge:
            box(u0 + 0.2, 0.45, v0 + 0.2, u1 - 0.2, 2.1, v1 - 0.2, "hedge", kind="hedge")
        else:
            box(u0 + 0.2, 0.45, v0 + 0.2, u1 - 0.2, 1.15, v1 - 0.2, "bush", solid=False, kind="bush")


def stall(u0, v0, u1, v1, face, colour="wall", h=3.0, place=None, kind="crate"):
    """A small closed hut with one door on side `face`, and a loot spot inside if `place` is given."""
    cu, cv = (u0 + u1) / 2, (v0 + v1) / 2
    sides = {"N": (), "S": (), "W": (), "E": ()}
    sides[face] = [door(cu if face in "NS" else cv)]
    with grouped(_group[-1][0] if _group[-1] else "stall"):
        room(u0, u1, v0, v1, 0, h, colour, n=sides["N"], s=sides["S"], w=sides["W"], e=sides["E"])
    footprint(u0, v0, u1, v1)
    _stall_inside(u0, v0, u1, v1, face, place, kind)


def _stall_inside(u0, v0, u1, v1, face, place, kind):
    """(Park round 2, interiors) A snack stall's back-of-house: the prep counter and a fridge on the back wall (facing
    the door), stock shelves on one side wall, a drinks cooler or the loot spot (stock boxes) on the other, a menu
    board and a clock. Nothing stands in front of the door."""
    back = {"N": "S", "S": "N", "W": "E", "E": "W"}[face]
    at_back = {"N": v1, "S": v0, "W": u1, "E": u0}[face]
    if face in "NS":
        a0, a1, sides = u0, u1, (("W", u0, (v0 + v1) / 2), ("E", u1, (v0 + v1) / 2))
    else:
        a0, a1, sides = v0, v1, (("N", v0, (u0 + u1) / 2), ("S", v1, (u0 + u1) / 2))
    mid = (a0 + a1) / 2
    wfurn("fu_prep", back, at_back, a0 + 2.85, 2.0, 0.7, 1.0)
    wfurn("fu_fridge", back, at_back, a1 - 1.0, 1.0, 0.75, 2.0)
    wfurn("fu_shelf", back, at_back, a0 + 0.9, 1.4, 0.45, 1.9)
    wdeco("fu_menu", back, at_back, a0 + 2.85, 1.5, 1.0, 0.9)
    (s1, w1, m1), (s2, w2, m2) = sides
    wfurn("fu_shelf", s1, w1, m1, 1.6, 0.45, 1.9)
    if place:
        wloot(place, kind, s2, w2, m2, "stock_boxes")
    else:
        wfurn("fu_cooler", s2, w2, m2, 1.0, 0.7, 2.0)
    wdeco("fu_clock", s2, w2, m2, 2.1, 0.35, 0.35)


def booth(u0, v0, u1, v1, face, colour="red"):
    """A midway game booth: open on side `face` behind a counter, a staff door on the side, an awning."""
    with grouped("booth"):
        _booth(u0, v0, u1, v1, face, colour)


def _booth(u0, v0, u1, v1, face, colour):
    h = 3.0
    _room(u0, u1, v0, v1, 0, h)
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
        box(u0, 0, v0, u1, 1.1, v0 + c, "wood", kind="counter")
    elif face == "S":
        box(u0, 0, v1 - c, u1, 1.1, v1, "wood", kind="counter")
    elif face == "W":
        box(u0, 0, v0, u0 + c, 1.1, v1, "wood", kind="counter")
    else:
        box(u1 - c, 0, v0, u1, 1.1, v1, "wood", kind="counter")
    box(u0 - 0.3, h, v0 - 0.3, u1 + 0.3, h + 0.3, v1 + 0.3, "yellow", kind="awning")
    footprint(u0, v0, u1, v1)


def _booth_back(u0, v0, u1, v1, face):
    """(Park round 2, agent G) A game booth's back area: the attendant's stool behind the counter, a stack of prize
    stock in one back corner."""
    if face in "NS":
        back, at = ("N", v0) if face == "S" else ("S", v1)
        stool_v = (v1 - 1.2) if face == "S" else (v0 + 1.2)
        furn("fu_stool", (u0 + u1) / 2 + 1.0, stool_v, 0.42, 0.42, 0.75)
        wfurn("fu_crates", back, at, u1 - 0.8, 1.0, 0.7, 1.1)
    else:
        back, at = ("E", u1) if face == "W" else ("W", u0)
        stool_u = (u0 + 1.2) if face == "W" else (u1 - 1.2)
        furn("fu_stool", stool_u, (v0 + v1) / 2 + 1.0, 0.42, 0.42, 0.75)
        wfurn("fu_crates", back, at, v0 + 0.8, 1.0, 0.7, 1.1)


def car(u, v, along="u", colour="car_a"):
    lu, lv = (4.4, 1.9) if along == "u" else (1.9, 4.4)
    with grouped("car"):
        box(u - lu / 2, 0, v - lv / 2, u + lu / 2, 1.0, v + lv / 2, colour, kind="car_body")
        if along == "u":
            box(u - lu * 0.3, 1.0, v - lv * 0.45, u + lu * 0.2, 1.5, v + lv * 0.45, colour, kind="car_cabin")
        else:
            box(u - lu * 0.45, 1.0, v - lv * 0.3, u + lu * 0.45, 1.5, v + lv * 0.2, colour, kind="car_cabin")


def crate_stack(u, v, n=2, s=1.3):
    with grouped("crates"):
        for k in range(n):
            box(u - s / 2, k * s, v - s / 2, u + s / 2, (k + 1) * s, v + s / 2, "wood", kind="crate")


# ---------------------------------------------------------------- the edges: highway, parking, lake, fence

def edges():
    # The chain-link fence at the map's edge (it dips into the lake on the east side).
    with grouped("fence"), kinded("fence"):
        wall("u", 0.2, 0, M, 0, 4.0, "fence", t=0.2)
        wall("u", M - 0.2, 0, M, 0, 4.0, "fence", t=0.2)
        wall("v", 0.2, 0, M, 0, 4.0, "fence", t=0.2)
        wall("v", M - 0.2, 0, 118.2, 0, 4.0, "fence", t=0.2)
        wall("v", M - 0.2, 118.2, 309.4, LAKE_BED, 4.0 - LAKE_BED, "fence", t=0.2)
        wall("v", M - 0.2, 309.4, M, 0, 4.0, "fence", t=0.2)
    # The elevated highway along the north edge (deck at 7..8 m), on piers, with the staff yard under it.
    with grouped("highway"):
        box(0, 7.0, 2.0, M, 8.0, 20.0, "concrete", kind="highway_deck")
        box(0, 8.0, 2.0, M, 9.0, 2.6, "concrete", kind="parapet")
        box(0, 8.0, 19.4, M, 9.0, 20.0, "concrete", kind="parapet")
        for u in range(12, 360, 24):
            for v in (3.5, 16.5):
                box(u - 0.8, 0, v - 0.8, u + 0.8, 7.0, v + 0.8, "concrete", kind="pier")
            box(u - 0.8, 6.0, 3.5, u + 0.8, 7.0, 16.5, "concrete", kind="pier_cap")
    label("HIGHWAY", 60, 11)
    for u, v, along, col in ((40, 12, "u", "car_b"), (100, 8, "u", "car_a"), (170, 14, "u", "car_b"),
                             (205, 9, "u", "car_a"), (260, 13, "u", "car_b")):
        with grouped("truck"):
            box(u - 4, 0, v - 1.3, u + 4, 3.2, v + 1.3, col, kind="truck")          # parked trucks
    for u, v in ((62, 14), (140, 6), (190, 7), (236, 16), (300, 6), (340, 14)):
        with grouped("container"):
            box(u - 3, 0, v - 1.2, u + 3, 2.6, v + 1.2, "metal", kind="container")      # containers
    for u, v in ((52, 6), (118, 15), (225, 6), (280, 15)):
        crate_stack(u, v, 2)
    add_loot("Yard", "crate", 54, 0, 8, table="field", look="cargo_crate")
    add_loot("Yard", "crate", 228, 0, 9, table="field", look="cargo_crate")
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
        with grouped("bus"):
            box(u, 0, v - 1.3, u + 12, 3.2, v + 1.3, "yellow", kind="bus")      # buses
    with grouped("bus_shelter"):
        box(56, 0, 334, 66, 2.8, 337, "metal", kind="shelter_back")                      # bus shelter
        box(56, 2.8, 334, 66, 3.0, 338.5, "roof", kind="shelter_roof")
    label("BUS LOOP", 40, 352)
    label("PARKING", 260, 345, 1)
    for u in (100, 150, 222, 300):
        with grouped("kiosk"):
            box(u - 1.5, 0, 322, u + 1.5, 2.6, 325, "teal", kind="kiosk")          # ticket kiosks
    for u0 in list(range(4, 150, 18)) + list(range(214, 322, 18)):
        planter(u0, 326.5, u0 + 10, 328.5, hedge=True)
        box(u0, 0, 323.5, u0 + 1.2, 2.1, 326.5, "hedge", kind="hedge")           # a hedge return, so the walk behind isn't a corridor
    # The lake on the east: a kerbed lake walk, ladders out of the water, the boat pier and boathouse.
    with grouped("lake_walk"), kinded("kerb"):
        box(328.8, LAKE_BED, 118.2, 330.6, KERB, 309.4, "concrete")
        box(330.6, LAKE_BED, 118.2, M, KERB, 120.0, "concrete")
        box(330.6, LAKE_BED, 307.5, M, KERB, 309.4, "concrete")
    label("LAKE", 345, 220, 1)
    for v in (140.0, 192.0, 236.0, 280.0):
        ladder(331.0, LAKE_Y - 1.6, v, 90, KERB - (LAKE_Y - 1.6), "Water")
    ladder(345.0, LAKE_Y - 1.6, 307.1, 180, KERB - (LAKE_Y - 1.6), "Water")
    ladder(345.0, LAKE_Y - 1.6, 120.4, 0, KERB - (LAKE_Y - 1.6), "Water")
    with grouped("pier"):
        box(330.6, -0.2, 166.0, 352.0, KERB, 174.0, "wood", kind="pier_deck")         # boat pier
        for u in (334, 341, 348):
            for v in (166.5, 173.5):
                box(u - 0.3, LAKE_BED, v - 0.3, u + 0.3, -0.2, v + 0.3, "wood", kind="piling")
    ladder(352.4, LAKE_Y - 1.6, 170.0, 90, KERB - (LAKE_Y - 1.6), "Water", "wood")
    for k, v in enumerate((164.0, 176.0)):
        with grouped("boat"):
            box(336 + k * 6, LAKE_Y - 0.2, v - 1.2, 340 + k * 6, LAKE_Y + 0.4, v + 1.2, "red", kind="boat")   # rowboats
    with grouped("boathouse"):
        stall(321.5, 160, 328.5, 166, "E", "wood", place="Boathouse")
    label("BOATS", 342, 178)
    # The flume's outflow pontoon: swim out from the Splash Zone and climb on to leave.
    with grouped("pontoon"):
        box(337.0, -0.9, 291.0, 349.0, -0.5, 301.0, "wood", kind="pontoon")
    ladder(336.6, LAKE_Y - 1.6, 296.0, -90, -0.5 - (LAKE_Y - 1.6), "Water", "wood")
    ladder(349.4, LAKE_Y - 1.6, 296.0, 90, -0.5 - (LAKE_Y - 1.6), "Water", "wood")
    x, z = G(343, 296)
    extracts.append(("FlumeOut", "FLUME OUTFLOW", x, -0.5, z))
    label("FLUME OUT", 343, 287)
    with grouped("boathouse"):
        stall(334, 314, 346, 324, "W", "wood")                      # boat store by the south kerb


# ---------------------------------------------------------------- the resort hotel and the monorail (west)

def hotel():
    """The park's resort hotel: 22 x 170 m, four storeys, two stairwells, a lobby, diner and rooms."""
    with grouped("hotel"):
        _hotel()


def _hotel():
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
    # (0.40.93, owner: no more "one big ass long hallway") the ground corridor's bends, one a wing: a wall across it, and
    # the way round takes a corner off the gift shop and the kitchen
    fill(g, 3, 4, 16, 18, "L")
    fill(g, 3, 4, 78, 80, "L")
    rows = ["".join(r) for r in g]
    doors = [(4, 3, "E"), (4, 20, "E"), (4, 12, "E"), (7, 13, "W"), (7, 26, "W"), (4, 64, "E"), (4, 76, "E"),
             (7, 58, "W"), (7, 70, "W"), (10, 64, "E"), (10, 41, "E"), (10, 43, "E"), (0, 42, "W"), (5, 0, "N"),
             (6, 84, "S")]
    grid_building(U0, V0, CELL, rows, 0.0, 4.0 - SLAB_T, "wall", doors, win_every=3, win_phase=1, floor=None,
                  roof=None, styles=lambda i, j, ch: {"m": "office", "g": "shop", "o": "office", "p": "office",
                                                      "k": "kitchen", "r": "diner"}.get(ch) or
                  ("hotel_lobby" if 33 <= j <= 51 else "hotel_corridor"))
    for v in (125.0, 249.0):
        wall("u", v, 14.0, 18.0, 0.0, 4.0 - SLAB_T, "wall")
    for y in (4.0, 7.5, 11.0):
        _hotel_floor(U0, V0, CELL, NI, NJ, y)
    cut = [(su, su + 8.0, sv, sv + 14.0) for su, sv in stairs]
    for y in (4.0, 7.5, 11.0, 14.5):
        slab(U0, U0 + NI * CELL, V0, V0 + NJ * CELL, y, "concrete" if y < 14 else "roof",
             cut + ([ATRIUM] if y < 14 else []))
    _atrium()
    with kinded("parapet"):
        wall("u", V0, U0, U0 + 22, 14.5, 1.8, "wall")              # roof parapet
        wall("u", V0 + 170, U0, U0 + 22, 14.5, 1.8, "wall")
        wall("v", U0, V0, V0 + 170, 14.5, 1.8, "wall")
        wall("v", U0 + 22, V0, V0 + 170, 14.5, 1.8, "wall")
    # Roof plant: lift motor rooms, AC units and water tanks across the roof (rooftop views stay short).
    for k, v in enumerate(range(112, 246, 16)):
        u0, u1 = (U0 + 1.0, U0 + 14.0) if k % 2 else (U0 + 8.0, U0 + 21.0)
        box(u0, 14.5, v, u1, 17.0, v + 4.0, "concrete", kind="roof_plant")
    _hotel_ground()
    footprint(U0, V0, U0 + 22, V0 + 170)
    label("RESORT HOTEL", 15, 175, 1)
    spawn(15, 297)
    # The pool terrace south of the hotel.
    paint(4, 262, 30, 300, "path")
    with grouped("pool_terrace"):
        with kinded("pool_rim"):
            box(8, 0, 270, 24, 0.5, 271, "concrete")
            box(8, 0, 285, 24, 0.5, 286, "concrete")
            box(8, 0, 271, 9, 0.5, 285, "concrete")
            box(23, 0, 271, 24, 0.5, 285, "concrete")
        with kinded("pool_water"):
            paint(9, 271, 23, 285, "pool", 0.05)
        for u in (10, 14, 18):
            box(u, 0, 290, u + 2, 0.5, 291, "wood", kind="lounger")                   # sun loungers
    add_loot("Hotel", "crate", 26, 0, 292, table="field", look="deck_box")    # (the pool's deck box)


ATRIUM = (10.35, 19.65, 162.35, 187.65)      # the hotel lobby's opening through the floors above (u0, u1, v0, v1)


def _hotel_floor(U0, V0, CELL, NI, NJ, y):
    """(0.40.93) One upper floor of the hotel. The corridor (C) starts by the stairwell at each end, steps sideways halfway
    down its wing and again before the lobby, so no floor has one line down the whole building; the middle (H) is the
    gallery round the open lobby. A letter of its own for every room, so a wall stands between any two."""
    g = [[" "] * NI for _ in range(NJ)]
    names = iter("abdefghijklmnopqrstuvwxyzABDEFGIJKLMNOPQRSTUVWXYZ")
    doors, rooms_ = [], []

    def fill(i0, i1, j0, j1, ch):
        for j in range(j0, j1 + 1):
            for i in range(i0, i1 + 1):
                g[j][i] = ch
    fill(0, 10, 33, 51, "H")
    fill(7, 10, 0, 6, "#")
    fill(7, 10, 78, 84, "#")
    for i0, i1, j0, j1 in ((5, 6, 0, 16), (3, 6, 15, 16), (3, 4, 15, 32), (3, 6, 31, 32),
                           (3, 8, 52, 53), (3, 4, 52, 68), (3, 6, 67, 68), (5, 6, 67, 84)):
        fill(i0, i1, j0, j1, "C")
    doors += [(6, 33, "N"), (7, 51, "S")]
    west = [(4, j, j + 2) for j in range(0, 15, 3)] + [(2, j, j + 2) for j in range(15, 33, 3)] + \
           [(2, 52, 54), (2, 55, 57), (2, 58, 60), (2, 61, 63), (2, 64, 68)] + \
           [(4, 69, 71), (4, 72, 74), (4, 75, 77), (4, 78, 80), (4, 81, 84)]
    east = [(7, 7, 9), (7, 10, 12), (7, 13, 16), (5, 17, 19), (5, 20, 22), (5, 23, 26), (5, 27, 30),
            (5, 54, 56), (5, 57, 59), (5, 60, 62), (5, 63, 66), (7, 67, 69), (7, 70, 73), (7, 74, 77)]
    for i1, j0, j1 in west:
        fill(0, i1, j0, j1, next(names))
        doors.append((i1, (j0 + j1) // 2, "E"))
    for i0, j0, j1 in east:
        fill(i0, 10, j0, j1, next(names))
        doors.append((i0, (j0 + j1) // 2, "W"))
    # two little rooms by the lobby: the linen store (north) and the ice and drinks room (south)
    fill(7, 10, 31, 32, "0")
    fill(9, 10, 52, 53, "1")
    doors += [(7, 31, "W"), (9, 53, "W")]
    grid_building(U0, V0, CELL, ["".join(r) for r in g], y, 3.5 - SLAB_T, "wall", doors, win_every=3, win_phase=1,
                  roof=None, styles=lambda i, j, ch: {"C": "hotel_corridor", "H": "hotel_lobby", "0": "hotel_corridor",
                                                      "1": "hotel_corridor"}.get(ch, "hotel_room"))
    # (park round 2, interiors) every guest room furnished; the loot spots are the room's wardrobe (locker) or chest of
    # drawers (crate) by the door; the ones that stood where the lobby now opens are on the galleries
    loot_west = {jj: ("crate" if k % 2 else "locker") for k, jj in enumerate(range(1, NJ - 2, 9))}
    loot_east = {jj: "crate" for jj in range(12, 76, 9)}
    for n, (i1, j0, j1) in enumerate(west):
        _guest_room(U0, U0 + (i1 + 1) * CELL, V0 + j0 * CELL, V0 + (j1 + 1) * CELL, y,
                    next((kd for jj, kd in loot_west.items() if j0 <= jj <= j1), None), n)
        if n % 2 and j0 not in (15, 69):                     # pictures down the corridor, where two rooms' wall ends
            wdeco("fu_picture", "W", U0 + (i1 + 1) * CELL, V0 + j0 * CELL, y + 1.3, 0.9, 0.65)
    for n, (i0, j0, j1) in enumerate(east):
        _guest_room(U0 + NI * CELL, U0 + i0 * CELL, V0 + j0 * CELL, V0 + (j1 + 1) * CELL, y,
                    next((kd for jj, kd in loot_east.items() if j0 <= jj <= j1), None), n + 1)
        if n % 2 and j0 not in (17, 67):
            wdeco("fu_picture", "E", U0 + i0 * CELL, V0 + j0 * CELL, y + 1.3, 0.9, 0.65)
    for u in (20.6, 23.2):
        wfurn("fu_shelf", "N", 152, u, 2.1, 0.45, 2.0, y)
    wfurn("fu_cooler", "N", 194, 24.6, 1.0, 0.7, 2.0, y)
    wfurn("fu_water_cooler", "S", 198, 25.2, 0.4, 0.4, 1.4, y)
    # the galleries: a seating group at each corner as downstairs, plants, pictures, the lifts' doors, the loot
    for cu, chair_u, chair_yaw in ((6.2, 8.8, 90.0), (23.8, 21.2, -90.0)):
        for vm in (166.5, 186.5):
            furn("fu_rug", cu, vm, 3.6, 4.0, 0.02, y=y, solid=False)
            furn("fu_sofa", cu, vm - 1.6, 2.4, 0.9, 0.9, 180.0, y=y)
            furn("fu_low_table", cu, vm, 1.4, 0.7, 0.45, y=y)
            furn("fu_sofa", cu, vm + 1.6, 2.4, 0.9, 0.9, 0.0, y=y)
            furn("fu_armchair", chair_u, vm, 0.85, 0.85, 0.95, chair_yaw, y=y)
    for side, at in (("W", 4), ("E", 26)):
        wloot("Hotel", "locker" if side == "W" else "crate", side, at, 174.0, "wardrobe" if side == "W" else "dresser", y)
        wloot("Hotel", "crate", side, at, 180.0, "dresser", y)
    for u, v in ((4.6, 156.9), (25.4, 156.9), (4.6, 193.1), (25.4, 193.1)):
        furn("fu_plant", u, v, 0.6, 0.6, 1.4, y=y)
    for u in (7.4, 10.6):
        wdeco("fu_lift_doors", "S", 194, u, y, 1.6, 2.5, t=0.08)
    for u in (8.0, 12.0, 22.5):
        wdeco("fu_picture", "N", 156, u, y + 1.4, 1.4, 0.9)
    wdeco("fu_picture", "S", 194, 15.5, y + 1.4, 1.4, 0.9)


def _atrium():
    """(0.40.93, owner: the lobby opens up through every floor, "a stair in the middle") The grand stair in the hotel
    lobby's opening: up from the lobby's south side to a bridge across the first floor (over the fountain), on north to
    the second floor's gallery, and back south to a bridge across the third."""
    u0, u1, v0, v1 = ATRIUM
    ba, bb = 172.0, 178.0                                   # the bridges, across the middle
    mid, a, b = (12.5, 17.5), (u0, 14.35), (15.65, u1)      # the flights' lanes (u): up, on, back
    top = 1.0

    def rail(axis, at, r0, r1, y, gaps=()):
        edges = [r0] + [e for gap in sorted(gaps) for e in gap] + [r1]
        for e0, e1 in zip(edges[::2], edges[1::2]):
            if e1 - e0 > 0.05:
                wall(axis, at, e0, e1, y, top, "wood", t=0.12)

    def flight(lane, y0, va, y1, vb):
        ramp(((lane[0] + lane[1]) / 2, y0, va), ((lane[0] + lane[1]) / 2, y1, vb), lane[1] - lane[0], "wood")
        for u in (lane[0] + 0.06, lane[1] - 0.06):
            beam((u, y0 + top / 2 - 0.05, va), (u, y1 + top / 2 - 0.05, vb), 0.12, top, "wood", kind="balustrade")
    for y in (4.0, 11.0):
        slab(u0, u1, ba, bb, y, "concrete")
    flight(mid, 0.0, 187.0, 4.0, bb)
    flight(a, 4.0, ba, 7.5, v0)
    flight(b, 7.5, v0, 11.0, ba)
    with kinded("balustrade"):
        for y in (4.0, 7.5, 11.0):
            bridge = [(ba, bb)] if y != 7.5 else []
            rail("v", u0 - 0.06, v0, v1, y, bridge)
            rail("v", u1 + 0.06, v0, v1, y, bridge)
            rail("u", v1 + 0.06, u0 - 0.12, u1 + 0.12, y)
            rail("u", v0 - 0.06, u0 - 0.12, u1 + 0.12, y, [a, b] if y == 7.5 else [])
        rail("u", bb - 0.06, u0, u1, 4.0, [mid])
        rail("u", ba + 0.06, u0, u1, 4.0, [a])
        rail("u", bb - 0.06, u0, u1, 11.0)
        rail("u", ba + 0.06, u0, u1, 11.0, [b])
    for u in (10.0, 20.0):                                  # the lobby's columns go on up to the roof
        for v in (162.0, 168.0, 182.0, 188.0):
            for y in (4.0, 7.5, 11.0):
                box(u - 0.35, y, v - 0.35, u + 0.35, y + 3.5 - SLAB_T, v + 0.35, "wall", kind="fu_column")


def _guest_room(uw, ud, v0, v1, y, loot_kind, n):
    """(Park round 2, interiors) A hotel guest room between the window wall (u = uw) and the corridor wall with its
    door (u = ud), the party walls at v0, v1: the bed's head on the north wall between its night stands, the TV on
    a chest of drawers facing it, an armchair and a side table by the window, a writing desk and its chair and the
    wardrobe by the door. `loot_kind`: this room's loot spot takes the wardrobe's place."""
    s = 1 if ud > uw else -1
    W = abs(ud - uw)

    def at(d):                     # metres in from the window wall
        return uw + s * d
    bed_u = at(min(4.5, W * 0.45))
    wfurn("fu_bed", "N", v0, bed_u, 1.6, 2.1, 1.0, y)
    for k in (-1, 1):
        wfurn("fu_nightstand", "N", v0, bed_u + k * 1.1, 0.5, 0.42, 0.9, y)
    wdeco("fu_picture", "N", v0, bed_u, y + 1.35, 1.0, 0.7)
    wfurn("fu_tv_dresser", "S", v1, bed_u, 1.4, 0.5, 1.45, y)
    furn("fu_armchair", at(0.65), v1 - 1.5, 0.8, 0.8, 0.95, FACE["W"] if s > 0 else FACE["E"], y=y)
    furn("fu_low_table", at(0.55), v1 - 0.6, 0.5, 0.5, 0.55, y=y)
    desk_u = ud - s * 1.25
    wfurn("fu_desk", "N", v0, desk_u, 1.1, 0.55, 0.78, y)
    furn("fu_chair", desk_u, v0 + 0.15 + 0.03 + 0.55 + 0.35, 0.45, 0.45, 0.95, 0.0, y=y)
    wr_u = ud - s * 0.85
    if loot_kind:
        wloot("Hotel", loot_kind, "S", v1, wr_u, "wardrobe" if loot_kind == "locker" else "dresser", y)
    else:
        wfurn("fu_wardrobe", "S", v1, wr_u, 1.0, 0.55, 2.0, y)
    furn("fu_rug", bed_u, v0 + 3.2, 2.2, 1.4, 0.02, y=y, solid=False)
    if n % 2:
        furn("fu_lamp", at(0.45), v1 - 2.3, 0.45, 0.45, 1.6, y=y)
    if W > 11.0:                       # (0.40.93) a suite: a sitting corner between the bed and the door
        wfurn("fu_sofa", "S", v1, at(7.8), 2.4, 0.9, 0.9, y)
        furn("fu_low_table", at(7.8), v1 - 1.7, 1.2, 0.6, 0.45, y=y)
        wfurn("fu_bookcase", "N", v0, at(8.0), 1.6, 0.4, 2.0, y)


def _hotel_ground():
    """(Park round 2, interiors) The hotel's ground floor, room by room (the grid in _hotel: m the manager's office,
    g the gift shop and lounge, o and p the back offices, L the lobby, k the kitchen, r the diner)."""
    # the manager's office (u 4..14, v 90..104, its door on the corridor at v 97): a desk facing the door with room
    # behind it, two visitors' chairs, filing cabinets, a bookcase, the safe's place taken by a filing cabinet
    furn("fu_desk", 7.2, 97.0, 1.8, 0.8, 1.3, 90.0)
    furn("fu_chair", 6.0, 97.0, 0.5, 0.5, 1.05, -90.0)
    for v in (96.3, 97.7):
        furn("fu_chair", 8.6, v, 0.45, 0.45, 0.95, 90.0)
    for u in (9.8, 10.4):
        wfurn("fu_filing", "N", 90, u, 0.5, 0.6, 1.3)
    wloot("Hotel", "crate", "N", 90, 11.4, "filing")
    wfurn("fu_bookcase", "S", 104, 7.5, 2.0, 0.4, 2.0)
    wfurn("fu_plant", "S", 104, 13.2, 0.6, 0.6, 1.3)
    wdeco("fu_clock", "N", 90, 10.1, 1.9, 0.4, 0.4)
    wdeco("fu_portrait", "S", 104, 10.5, 1.3, 0.8, 1.0)
    # the gift shop (v 104..127): wall shelves of stock, the display tables (the old desks, gray box), a T-shirt rail,
    # the till; low shelves under the west windows
    for v in (110, 120):
        box(6, 0, v, 9, 0.6, v + 1.5, "metal", kind="fu_display")
        x, z = G(7.5, v + 0.75)             # (the stock piled on the table, to 0.9 m: players-only, as furn's)
        prop_boxes.append((round(x, 3), 0.75, round(z, 3), 2.8, 0.3, 1.3, 0.0))
    for v in (106.4, 113.5, 117.6):
        wfurn("fu_shelf", "W", 4, v, 2.0, 0.45, 0.95)
    for u in (6.0, 8.3, 10.6):
        wfurn("fu_shelf", "N", 104, u, 2.1, 0.45, 2.0)
    wfurn("fu_plush", "W", 4, 125.0, 2.0, 0.45, 1.0)
    furn("fu_rack", 11.0, 110.5, 1.6, 0.5, 1.5)
    furn("fu_rack", 7.4, 124.6, 1.6, 0.5, 1.5)
    furn("fu_counter", 11.6, 120.6, 2.4, 0.7, 1.0, 90.0)
    furn("fu_register", 11.6, 120.0, 0.4, 0.35, 0.3, 90.0, y=1.0, solid=False)
    furn("fu_jars", 11.6, 121.3, 0.6, 0.2, 0.25, 90.0, y=1.0, solid=False)
    wdeco("fu_poster", "W", 4, 108.5, 1.4, 0.7, 0.9)
    # the lounge (v 127..156): two seating groups round the low tables (the old desks), a fireplace, a bookcase, the
    # cloakroom's wardrobe (the loot spot)
    for v in (130, 140):
        box(6, 0, v, 9, 0.6, v + 1.5, "metal", kind="fu_low_table")              # (the old desks, gray box)
    furn("fu_rug", 7.5, 135.5, 4.0, 3.0, 0.02, solid=False)
    for tv_, sofa_v, sofa_yaw in ((130, 132.75, 0.0), (140, 138.25, 180.0)):
        furn("fu_sofa", 7.5, sofa_v, 2.4, 0.9, 0.9, sofa_yaw)
        furn("fu_armchair", 10.35, tv_ + 0.75, 0.85, 0.85, 0.95, 90.0)
    wfurn("fu_fireplace", "S", 156, 6.5, 2.0, 0.6, 1.45)
    wdeco("fu_portrait", "S", 156, 6.5, 1.8, 0.8, 1.0)
    wfurn("fu_bookcase", "S", 156, 10.0, 1.6, 0.4, 2.0)
    wloot("Hotel", "locker", "S", 156, 12.6, "wardrobe")
    furn("fu_lamp", 5.0, 146.0, 0.45, 0.45, 1.6)
    wfurn("fu_plant", "W", 4, 152.5, 0.6, 0.6, 1.3)
    # the back offices (o: v 104..130, p: v 130..156, doors on the corridor at v 117 / 143, windows east): desks facing
    # the corridor side with their chairs, filing cabinets, a copier, a water cooler; o's locker and p's safe
    for vb in (104, 130):
        for v in (vb + 4, vb + 8, vb + 18, vb + 22):
            furn("fu_desk", 22.4, v, 1.5, 0.75, 1.3, 90.0)
            furn("fu_chair", 21.3, v, 0.5, 0.5, 1.0, -90.0)
        for u in (19.0, 19.6, 20.2):
            wfurn("fu_filing", "N", vb, u, 0.5, 0.6, 1.3)
        wfurn("fu_copier", "N", vb, 24.6, 1.0, 0.7, 1.1)
        wfurn("fu_water_cooler", "S", vb + 26, 19.0, 0.4, 0.4, 1.4)
        wdeco("fu_notice", "N", vb, 22.3, 1.2, 1.2, 0.9)
        wdeco("fu_clock", "S", vb + 26, 21.0, 1.9, 0.4, 0.4)
    wloot("Hotel", "locker", "S", 130, 22.5, "filing")
    wloot("Hotel", "safe", "S", 156, 24.5, "safe", table="safe")
    # the lobby (u 4..26, v 156..194; the corridor runs on north and south through u 14..18, the doors are east at
    # v 172-178 and west at v 175). (Touch-up 2026-12-19, Tavish approved, cover included) the reception on the north
    # side (a U counter, the key cubbies, clocks, bell, RECEPTION sign, rope queue), the bell stand and luggage carts,
    # a dry fountain in the middle with benches round it, two rows of square columns with planters, a runner from the
    # doors to the desk, seating groups by the windows, chandeliers, a brochure rack, a WELCOME banner, a coat stand,
    # the lift doors (fake) on the south wall.
    furn("fu_counter", 9.0, 160.0, 7.0, 0.7, 1.1, 180.0)                     # the counter's front (u 5.5..12.5)
    furn("fu_counter", 5.85, 158.425, 2.45, 0.7, 1.1, -90.0)                 # its west return, back to the wall
    furn("fu_counter", 12.15, 158.9, 1.5, 0.7, 1.1, 90.0)                    # the east return (the staff gap north)
    furn("fu_register", 7.6, 160.0, 0.4, 0.35, 0.3, 180.0, y=1.1, solid=False)
    furn("fu_bell", 9.4, 160.05, 0.16, 0.16, 0.1, 180.0, y=1.1, solid=False)
    furn("fu_tv", 11.0, 159.9, 0.5, 0.06, 0.35, 180.0, y=1.1, solid=False)
    wfurn("fu_cubbies", "N", 156, 9.0, 3.6, 0.25, 1.25, y=1.0, gap=0.01)
    for u in (7.6, 9.0, 10.4):
        wdeco("fu_clock", "N", 156, u, 2.38, 0.4, 0.4)
    wdeco("fu_sign_reception", "N", 156, 9.0, 2.9, 2.6, 0.45, t=0.05)
    for u in (6.4, 8.8):                                                      # the rope queue (posts and ropes)
        furn("fu_stanchions", u, 162.2, 2.8, 0.12, 0.95, 90.0)
    furn("fu_bell_stand", 19.6, 157.3, 0.6, 0.5, 1.15, 180.0)
    for u in (22.0, 24.0):
        furn("fu_luggage", u, 157.0, 1.0, 0.55, 1.5, 0.0)
    wfurn("fu_brochures", "E", 26, 161.0, 0.9, 0.35, 1.5)
    furn("fu_coat_stand", 4.7, 171.4, 0.5, 0.5, 1.8)
    # the fountain (dry, cracked): an octagonal rim 4 m across, waist high, the tiered middle; real cover (solid gray
    # boxes, the AI's too: the navigation is baked round it); the rim's 8 stones a centimetre apart in height where they
    # cross at the inner corners (nothing coplanar to flicker)
    fu, fv = 15.0, 175.0
    side = 4.0 / (1.0 + math.sqrt(2.0))
    for k in range(8):
        a = math.radians(45.0 * k)
        h = 0.8 + 0.01 * (k % 2)
        obox(fu + math.sin(a) * 1.825, h / 2, fv + math.cos(a) * 1.825, side, h, 0.35, 45.0 * k, "concrete",
             kind="fu_fountain_rim")
    obox(fu, 0.03, fv, 3.4, 0.06, 3.4, 0.0, "concrete", solid=False, kind="fu_fountain_basin")
    box(fu - 0.3, 0, fv - 0.3, fu + 0.3, 1.0, fv + 0.3, "concrete", kind="fu_fountain_stem")
    box(fu - 0.65, 1.0, fv - 0.65, fu + 0.65, 1.3, fv + 0.65, "concrete", kind="fu_fountain_bowl")
    box(fu - 0.15, 1.3, fv - 0.15, fu + 0.15, 1.9, fv + 0.15, "concrete", kind="fu_fountain_top")
    for k in range(4):                                        # benches round it, their backs to the rim
        a = 45.0 + 90.0 * k
        furn("fu_bench", fu + math.sin(math.radians(a)) * 3.0, fv + math.cos(math.radians(a)) * 3.0, 1.6, 0.45, 0.45,
             a + 180.0)
    # two rows of square columns (u 10 and 20, every 6 m, clear of the doors' line) with planters round their feet
    for u in (10.0, 20.0):
        for v in (162.0, 168.0, 182.0, 188.0):
            box(u - 0.35, 0, v - 0.35, u + 0.35, 4.0 - SLAB_T, v + 0.35, "wall", kind="fu_column")
            furn("fu_planter", u, v, 1.1, 1.1, 0.85)
    # the runner: from the west door along the doors' line, then north to the desk; and from the east door to the rim
    furn("fu_runner", 7.9, 175.0, 7.4, 1.2, 0.02, solid=False)
    furn("fu_runner", 11.1, 167.425, 13.95, 1.0, 0.02, 90.0, solid=False)
    furn("fu_runner", 21.7, 175.0, 8.2, 1.2, 0.02, solid=False)
    # seating groups in the aisles by the windows (west u 4..9.7, east u 20.3..26): a rug, two sofas across a low
    # table, an armchair, a lamp; and two window nooks (two armchairs across a little table)
    for cu, chair_u, chair_yaw, vm in ((6.2, 8.8, 90.0, 166.5), (23.8, 21.2, -90.0, 166.5),
                                       (6.2, 8.8, 90.0, 186.5), (23.8, 21.2, -90.0, 186.5)):
        furn("fu_rug", cu, vm, 3.6, 4.0, 0.02, solid=False)
        furn("fu_sofa", cu, vm - 1.6, 2.4, 0.9, 0.9, 180.0)
        furn("fu_low_table", cu, vm, 1.4, 0.7, 0.45)
        furn("fu_sofa", cu, vm + 1.6, 2.4, 0.9, 0.9, 0.0)
        furn("fu_armchair", chair_u, vm, 0.85, 0.85, 0.95, chair_yaw)
        furn("fu_lamp", cu - 1.6 if chair_yaw > 0 else cu + 1.6, vm - 1.6, 0.45, 0.45, 1.6)
    for cu in (5.0, 25.0):
        furn("fu_armchair", cu, 180.3, 0.85, 0.85, 0.95, 180.0)
        furn("fu_low_table", cu, 182.0, 0.7, 0.7, 0.5)
        furn("fu_armchair", cu, 183.7, 0.85, 0.85, 0.95, 0.0)
    for u, v in ((4.6, 157.6), (25.4, 157.6), (4.6, 192.4), (25.4, 192.4)):
        furn("fu_plant", u, v, 0.6, 0.6, 1.4)
    furn("fu_chandelier", 15.0, 175.0, 1.4, 1.4, 0.7, y=4.0 - SLAB_T - 0.7, solid=False)   # under the bridge (looks only)
    for v in (168.0, 175.0, 182.0):                           # and at the top of the lobby's opening
        furn("fu_chandelier", 15.0, v, 1.4, 1.4, 0.7, y=14.5 - SLAB_T - 0.7, solid=False)
    wdeco("fu_banner", "E", 26, 175.0, 2.75, 4.4, 0.6, t=0.03)
    for u in (7.4, 10.6):                                     # the lift doors (fake: no lifts in the game)
        wdeco("fu_lift_doors", "S", 194, u, 0.0, 1.6, 2.5, t=0.08)
    wdeco("fu_picture", "N", 156, 22.0, 1.7, 1.4, 0.9)
    wdeco("fu_picture", "S", 194, 22.0, 1.5, 1.4, 0.9)
    # the kitchen (u 4..14, v 194..260, doors on the corridor at v 219 / 243): the cooking line along the west wall and
    # the island (gray box), fridges at the south end, the pantry shelves north, the loot in kitchen cabinets
    box(4.5, 0, 200, 6, 1.0, 250, "metal", kind="fu_kitchen_line")
    box(9.5, 0, 210, 11, 1.0, 240, "metal", kind="fu_kitchen_line")
    for u in (7.4, 8.7, 10.0):
        wfurn("fu_fridge", "S", 260, u, 1.2, 0.8, 2.0)
    for u in (6.0, 8.3, 10.6):
        wfurn("fu_shelf", "N", 194, u, 2.1, 0.45, 2.0)
    for v in (200.0, 206.0, 230.0, 236.0, 254.5):
        wfurn("fu_shelf", "E", 14, v, 2.0, 0.45, 2.0)
    for v in (213.0, 225.0):
        wfurn("fu_stove", "E", 14, v, 1.2, 0.8, 1.9)
    wloot("Diner", "crate", "W", 4, 252.6, "kitchen")
    wloot("Diner", "crate", "W", 4, 253.8, "kitchen")
    wdeco("fu_clock", "S", 260, 12.5, 2.3, 0.4, 0.4)      # (over the window head at 2.2 m)
    # the diner (u 18..26, v 194..246): the tables (gray box) with their chairs, the serving counter and its stools
    # at the south end, the back bar behind it, menus
    for u, v in ((20, 200), (23, 208), (20, 216), (23, 224), (20, 232), (23, 240)):
        box(u - 0.9, 0, v - 0.9, u + 0.9, 0.8, v + 0.9, "wood", kind="fu_table_set")
    for v in (200.5, 215.5, 232.0):                     # booths along the east wall, their table ends to it
        wfurn("fu_booth", "E", 26, v, 2.6, 1.4, 1.1)
    furn("fu_counter", 22.0, 243.9, 5.0, 0.7, 1.05)
    for u in (20.0, 21.3, 22.6, 23.9):
        furn("fu_stool", u, 242.95, 0.42, 0.42, 0.75)
    wfurn("fu_backbar", "S", 246, 22.0, 4.0, 0.5, 2.0)
    furn("fu_register", 24.0, 244.0, 0.4, 0.35, 0.3, 0.0, y=1.05, solid=False)
    for u in (20.0, 24.0):
        wdeco("fu_menu", "N", 194, u, 1.5, 1.0, 1.2)


def monorail():
    """The monorail beam along the hotel's east side, and its station (an extract that needs power)."""
    with grouped("monorail"):
        box(27.2, 4.0, 40.0, 28.8, 5.0, 300.0, "concrete", kind="monorail_beam")
        for v in range(44, 300, 20):
            if 60 <= v <= 86:
                continue
            box(27.5, 0, v - 0.5, 28.5, 4.0, v + 0.5, "concrete", kind="monorail_pier")
        box(26.6, 5.0, 64.0, 29.4, 8.4, 82.0, "teal", kind="train")               # the train
    with grouped("monorail_station"):
        box(29.5, 6.0 - SLAB_T, 62.0, 44.0, 6.0, 84.0, "concrete", kind="platform")  # platform
        for u, v in ((30, 62.5), (43.5, 62.5), (30, 83.5), (43.5, 83.5), (36.5, 62.5), (36.5, 83.5)):
            box(u - 0.4, 0, v - 0.4, u + 0.4, 6.0 - SLAB_T, v + 0.4, "concrete", kind="post")
        with kinded("rail"):
            wall("u", 62.2, 29.5, 44.0, 6.0, 1.1, "metal", t=0.2)
            wall("u", 83.8, 29.5, 44.0, 6.0, 1.1, "metal", t=0.2)
        box(29.5, 6.0, 64.0, 29.7, 6.3, 82.0, "yellow", kind="platform_edge")
        box(31, 6.0, 70, 33, 9.0, 72, "concrete", kind="pillar")
        box(29.5, 9.5, 62.0, 44.0, 9.75, 84.0, "roof", kind="roof")
        for u, v in ((43.6, 62.4), (43.6, 83.6)):
            box(u - 0.2, 6.0, v - 0.2, u + 0.2, 9.5, v + 0.2, "metal", kind="post")
    stairwell(44.0, 66.0, [6.0, 3.0, 0.0], {0: "W", 2: "E"})
    x, z = G(36.5, 74.0)
    extracts.append(("Monorail", "MONORAIL", x, 6.0, z, "monorail"))
    footprint(29.5, 62.0, 44.0, 84.0)
    label("MONORAIL", 38, 56)
    add_loot("Monorail", "crate", 32, 6.0, 80, table="crate", look="duffel")


# ---------------------------------------------------------------- the Main Gate (south)

def gate():
    """The Main Gate: the gift shop, the turnstiles under an arch (the way in is centred on u 180), the clock tower
    (a Volt perch) and the ticket office east of it, ticket booths at the sides."""
    with grouped("gift_shop"):
        room(156, 173.7, 300, 311, 0, 5.75, "wall", n=[door(165)], s=[door(164, 3.0)], w=[window(305.5, 2.0)],
             e=[], roof="roof")
        for v in (302.5, 306.5):
            box(158, 0, v, 170, 1.4, v + 1.0, "wood", kind="fu_gondola")     # (two-sided shelving islands)
    # (park round 2, interiors) the gift shop: wall shelves, a T-shirt rail, a drinks cooler, the till counter by the
    # east wall with the stock boxes (loot) behind it, the staff locker (loot) by the west window
    for u in (159.5, 168.5):
        wfurn("fu_shelf", "N", 300, u, 2.0, 0.45, 2.0)
    wfurn("fu_shelf", "S", 311, 168.5, 2.0, 0.45, 2.0)
    wfurn("fu_cooler", "S", 311, 158.0, 1.0, 0.7, 2.0)
    furn("fu_rack", 160.6, 309.8, 1.4, 0.5, 1.5)
    wfurn("fu_shelf", "W", 156, 301.6, 1.6, 0.45, 2.0)
    furn("fu_counter", 172.2, 305.0, 3.0, 0.7, 1.0, 90.0)
    furn("fu_register", 172.2, 304.2, 0.4, 0.35, 0.3, 90.0, y=1.0, solid=False)
    furn("fu_jars", 172.2, 305.8, 0.7, 0.22, 0.25, 90.0, y=1.0, solid=False)
    wloot("GiftShop", "crate", "E", 173.7, 301.4, "stock_boxes")
    wloot("GiftShop", "locker", "W", 156, 309.6, "locker")
    wdeco("fu_poster", "E", 173.7, 308.8, 1.3, 0.7, 0.9)
    wdeco("fu_poster", "W", 156, 304.0, 1.3, 0.6, 0.8)
    wdeco("fu_clock", "S", 311, 170.8, 2.4, 0.4, 0.4)
    footprint(156, 300, 174, 311)
    with grouped("gate_arch"):
        box(174, 5.5, 300, 186, 6.5, 311, "red", kind="arch")                           # the arch over the turnstiles
        for u in (176.5, 179.5, 182.5):
            box(u, 0, 305, u + 0.6, 1.0, 306, "metal", kind="turnstile")
    with grouped("clock_tower"):
        stairwell(186.0, 297.0, [16.0, 12.0, 8.0, 4.0, 0.0], {0: "S", 2: "S", 4: "W"}, colour="red", flip=True)
        way_down(186.0, 194.0, 311.0, 314.0, 8.0, 192.5, 8.0, "MainGate", colour="concrete")
        box(186, 16.0 - SLAB_T, 311.0, 194, 16.0, 314.0, "concrete", kind="balcony")      # the clock balcony
        with kinded("rail"):
            wall("u", 313.9, 186, 194, 16.0, 1.1, "red", t=0.2)
            wall("v", 186.1, 311.0, 314.0, 16.0, 1.1, "red", t=0.2)
            wall("v", 193.9, 311.0, 314.0, 16.0, 1.1, "red", t=0.2)
        box(188, 20.0, 296.6, 192, 23.0, 297.0, "yellow", kind="clock_face")                  # clock faces
        box(188, 20.0, 311.0, 192, 23.0, 311.4, "yellow", kind="clock_face")
    x, z = G(190, 312.5)
    perches.append((x, 16.0, z, 0, 1, G(182.0, 309.5)))   # (ground: out of the stair's door, for his spotters)
    with grouped("ticket_office"):
        room(194.3, 204, 300, 311, 0, 4.0, "wall", n=[door(199)], e=[window(305.5, 2.4, 1.0, 2.0)], s=[window(199, 2.0)])
    # (park round 2, interiors) the ticket office: a ticket counter and chair under each window, filing cabinets,
    # the cash safe (loot) in the corner, notices and a clock
    wfurn("fu_counter", "E", 204, 305.5, 2.6, 0.6, 1.0)
    furn("fu_chair", 202.6, 305.5, 0.45, 0.45, 0.95, -90.0)
    furn("fu_register", 203.3, 305.5, 0.4, 0.35, 0.3, -90.0, y=1.0, solid=False)
    wfurn("fu_counter", "S", 311, 199.0, 2.2, 0.6, 1.0)
    furn("fu_chair", 199.0, 309.9, 0.45, 0.45, 0.95, 180.0)
    for v in (302.0, 302.6, 303.2):
        wfurn("fu_filing", "W", 194.3, v, 0.5, 0.6, 1.3)
    wfurn("fu_water_cooler", "W", 194.3, 309.8, 0.4, 0.4, 1.4)
    wloot("Tickets", "safe", "E", 204, 309.6, "safe", table="safe")
    wdeco("fu_notice", "W", 194.3, 306.0, 1.2, 1.2, 0.9)
    wdeco("fu_clock", "N", 300, 201.8, 2.2, 0.35, 0.35)
    footprint(194.3, 300, 204, 311)
    label("MAIN GATE", 180, 318, 1)
    for u in (146, 208):
        with grouped("ticket_booth"):
            room(u, u + 6, 312, 319, 0, 2.6, "teal", n=[door(u + 3)], s=[window(u + 3, 2.0)])
        # (park round 2, interiors) a ticket booth: the counter and stool under the window, the cash drawer cabinet
        wfurn("fu_counter", "S", 319, u + 3, 2.4, 0.6, 1.0)
        furn("fu_stool", u + 3, 317.6, 0.42, 0.42, 0.75)
        furn("fu_register", u + 3.6, 318.4, 0.4, 0.35, 0.3, 180.0, y=1.0, solid=False)
        wloot("Tickets", "crate", "W", u, 314.2, "filing")
        wdeco("fu_notice", "E", u + 6, 314.5, 1.1, 0.8, 0.6)
    x, z = G(180, 324)
    extracts.append(("MainGate", "MAIN GATE", x, 0.0, z))
    x, z = G(42, 346)
    extracts.append(("BusLot", "BUS LOT", x, 0.0, z))
    for u, v in ((150, 345), (260, 345)):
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
    n0 = len(boxes)
    with kinded("ground"):
        octagon(180, 180, 21, 0.035, 0.045, "path", solid=False)
    ground_paint.extend(range(n0, len(boxes)))
    # A low hedge ring round the Hub, open where the paths come in.
    ins = [22, 90, 158, 209, 270, 331]
    for k in range(16):
        deg = 360.0 * (k + 0.5) / 16
        if k in (2, 5) or any(abs((deg - d + 180) % 360 - 180) < 16 for d in ins):
            continue
        a = math.radians(deg)
        pu, pv = 180 + 18.5 * math.cos(a), 180 + 18.5 * math.sin(a)
        with grouped("hub_ring"):
            obox(pu, 0.225, pv, 4.6, 0.45, 1.6, -90 - deg, "concrete", kind="planter")
            obox(pu, 0.8, pv, 4.2, 0.7, 1.2, -90 - deg, "bush", solid=False, kind="bush")
    label("THE HUB", 180, 158, 1)


def hub():
    """The Hub: the carousel in the middle, the food courts south of it, the staff tunnel's stairs."""
    with grouped("carousel"):
        with kinded("carousel_base"):
            octagon(180, 180, 7.0, 0, 0.35, "wood")
        box(178.6, 0.35, 178.6, 181.4, 4.6, 181.4, "purple", kind="carousel_core")
        with kinded("carousel_canopy"):
            octagon(180, 180, 7.4, 4.6, 5.0, "red")
        box(179.4, 5.0, 179.4, 180.6, 6.6, 180.6, "yellow", kind="carousel_top")
        for k in range(12):
            a = 2 * math.pi * k / 12
            pu, pv = 180 + 6.6 * math.cos(a), 180 + 6.6 * math.sin(a)
            box(pu - 0.12, 0.35, pv - 0.12, pu + 0.12, 4.6, pv + 0.12, "yellow", kind="carousel_pole")
            if k % 2:
                hu, hv = 180 + 4.6 * math.cos(a), 180 + 4.6 * math.sin(a)
                obox(hu, 1.25, hv, 0.5, 1.0, 1.6, -math.degrees(a), "wall", kind="horse")     # horses
    label("CAROUSEL", 180, 190)
    for u0 in (156, 188):
        with grouped("food_court"):
            room(u0, u0 + 16, 196, 206, 0, 3.6, "wall",
                 n=[window(u0 + 4, 3.0, 1.0, 2.2), window(u0 + 12, 3.0, 1.0, 2.2)],
                 s=[door(u0 + 8)], w=[door(201)] if u0 == 156 else [], e=[door(201)] if u0 == 188 else [])
            box(u0 + 1, 0, 197, u0 + 15, 1.0, 198, "metal", kind="fu_counter")     # the serving counter (hatches north)
        # (park round 2, interiors) the kitchen behind it: the range and prep counters on the south wall either side
        # of the door, fridges and shelves on the end walls, registers on the counter, the menu between the hatches
        for u, k in ((u0 + 4, "fu_register"), (u0 + 12, "fu_register")):
            furn(k, u, 197.5, 0.4, 0.35, 0.3, 180.0, y=1.0, solid=False)
        furn("fu_jars", u0 + 8, 197.5, 0.9, 0.22, 0.25, y=1.0, solid=False)
        wdeco("fu_menu", "N", 196, u0 + 8, 1.4, 1.4, 1.0)
        wfurn("fu_stove", "S", 206, u0 + 3.6, 1.2, 0.8, 1.9)
        wfurn("fu_prep", "S", 206, u0 + 5.6, 1.8, 0.7, 1.0)
        wfurn("fu_prep", "S", 206, u0 + 10.4, 1.8, 0.7, 1.0)
        wfurn("fu_stove", "S", 206, u0 + 12.4, 1.2, 0.8, 1.9)
        far = "E" if u0 == 156 else "W"                       # (the end wall without a door)
        wfurn("fu_fridge", far, u0 + 16 if u0 == 156 else u0, 199.6, 1.0, 0.75, 2.0)
        wfurn("fu_shelf", far, u0 + 16 if u0 == 156 else u0, 202.6, 1.6, 0.45, 1.9)
        wloot("Diner", "crate", "S", 206, u0 + 1.0, "kitchen")
        wloot("Diner", "crate", "S", 206, u0 + 15.0, "kitchen")
        wdeco("fu_clock", "S", 206, u0 + 8, 2.6, 0.35, 0.35)
        footprint(u0, 196, u0 + 16, 206)
    label("FOOD COURT", 180, 210)
    for u, v in ((168, 165), (192, 165), (165, 187), (195, 187)):
        with grouped("bench"):
            box(u - 0.9, 0, v - 0.4, u + 0.9, 0.5, v + 0.4, "wood", kind="bench")        # benches
    holes.append((160.0, 146.0, 168.0, 160.0))
    stairwell(160.0, 146.0, [0.0, TUNNEL_Y], {0: "W", 1: "W"}, colour="purple")
    # (park sweep) the bay beside the stairs, down in the tunnel: the staff's store
    furn("fu_crates", 167.2, 150.0, 1.2, 0.8, 1.1, -90.0, y=TUNNEL_Y)
    furn("fu_barrel", 167.3, 151.4, 0.65, 0.65, 0.95, y=TUNNEL_Y)
    wfurn("fu_shelf", "E", 168, 153.4, 1.6, 0.45, 2.0, y=TUNNEL_Y)
    label("STAFF TUNNEL", 164, 142)


WORKS_Y = -8.0        # The Works: the machine hall's floor (its catwalk is at TUNNEL_Y)
WORKS_TOP = -1.0      # every ceiling down here


def dig(spaces, doors, skip=(), wells=(), group="staff_tunnel"):
    """Rooms and passages cut out of the ground on a 1 m grid. spaces: {name: (floor y, height, [(u0, v0, u1, v1)...],
    room look)}: floors, ceilings, and walls wherever a space ends or meets another one. doors: (axis, at, centre, width,
    bottom y, height) cut through those walls; skip: (axis, at, from, to) stretches of wall another space builds; wells: (u0, u1, v0, v1, floor too?) stairs that come
    down through the ceiling."""
    cell = {}
    for name, (y, h, rects, look) in spaces.items():
        for u0, v0, u1, v1 in rects:
            with grouped(group, 9001), room_style(look):
                _room(u0, u1, v0, v1, y, y + h)
                with kinded("floor"):
                    slab(u0, u1, v0, v1, y, "concrete", [w[:4] for w in wells if w[4]])
                with kinded("ceiling"):
                    slab(u0, u1, v0, v1, y + h + SLAB_T, "concrete", [w[:4] for w in wells])
            for i in range(round(u0), round(u1)):
                for j in range(round(v0), round(v1)):
                    assert cell.get((i, j), name) == name, (name, "runs into", cell[i, j], i, j)
                    cell[i, j] = name
    edges = {}
    for i, j in cell:
        for axis, at, along, other in (("v", i, j, (i - 1, j)), ("v", i + 1, j, (i + 1, j)), ("u", j, i, (i, j - 1)),
                                       ("u", j + 1, i, (i, j + 1))):
            pair = frozenset((cell[i, j], cell.get(other)))
            if len(pair) > 1 and not any(axis == a and at == w and p <= along < q for a, w, p, q in skip):
                edges.setdefault((axis, at, pair), set()).add(along)
    used = set()
    for (axis, at, pair), cells in sorted(edges.items(), key=lambda e: (e[0][0], e[0][1], min(e[1]))):
        lo = min(spaces[n][0] for n in pair if n)
        hi = max(spaces[n][0] + spaces[n][1] for n in pair if n)
        run = sorted(cells)
        while run:
            a0 = a1 = run.pop(0)
            while run and run[0] == a1 + 1:
                a1 = run.pop(0)
            cuts = []
            for k, (ax, w, c, width, y, h) in enumerate(doors):
                if ax == axis and w == at and a0 <= c <= a1 + 1:
                    assert a0 <= c - width / 2 and c + width / 2 <= a1 + 1, ("door too wide", doors[k])
                    cuts.append((c, width, y - lo, y - lo + h))
                    used.add(k)
            with grouped(group, 9001):
                wall(axis, float(at), float(a0), a1 + 1.0, lo, hi - lo, "concrete", cuts)
    assert len(used) == len(doors), [d for k, d in enumerate(doors) if k not in used]


def staff_tunnel():
    """The Works (0.40.82, owner picked it 2026-12-22: "dont make it just one big ass long hallway give it some depth,
    have rooms, multiple routes"): what runs the park, under it. A machine hall on two floors in the middle (the machines
    at WORKS_Y, a catwalk round them at TUNNEL_Y), and three ways down to it: the lockers from the Hub's stair hut, the
    costume store from the coaster's station, the winch room from the Drop Tower's stairs. Two ways on to the exit hall
    (an extract): the pump passage off the hall's floor, or the upper passage past the ride control room."""
    t, b = TUNNEL_Y, WORKS_Y
    dig({
        "hall": (b, WORKS_TOP - b, [(126, 80, 168, 122)], "works_hall"),
        "winches": (t, 3.0, [(168, 70, 198, 92)], "works_hall"),
        "costumes": (t, 3.0, [(100, 118, 126, 142)], "works_costumes"),
        "lockers": (t, 3.0, [(138, 146, 150, 161)], "works_staff"),
        "break": (t, 3.0, [(138, 130, 158, 146)], "works_staff"),
        "hub_way": (t, 3.0, [(150, 156, 160, 160)], "works_passage"),
        "south_way": (t, 3.0, [(140, 126, 157, 130), (152, 122, 157, 126)], "works_passage"),
        "west_way": (t, 3.0, [(119, 150, 138, 154), (119, 142, 123, 150)], "works_passage"),
        "upper_way": (t, 3.0, [(158, 64, 162, 80), (162, 64, 174, 68), (170, 68, 174, 70), (170, 46, 174, 64),
                               (156, 46, 170, 50), (156, 34, 160, 46), (152, 34, 156, 38)], "works_passage"),
        "control": (t, 3.0, [(160, 50, 170, 64)], "works_staff"),
        "incline": (b, WORKS_TOP - b, [(132, 42, 136, 58)], "works_passage"),
        "exit": (t, 3.0, [(124, 24, 152, 42)], "works_exit"),
    }, [
        ("v", 150, 158.4, 2.4, t, 2.5), ("u", 146, 141.0, 2.4, t, 2.5), ("v", 138, 152.0, 2.4, t, 2.5),
        ("u", 130, 142.0, 2.4, t, 2.5), ("u", 122, 154.5, 2.8, t, 2.6), ("u", 142, 121.0, 2.4, t, 2.5),
        ("v", 126, 120.0, 2.6, t, 2.6),      # costumes to the catwalk
        ("v", 168, 84.0, 3.0, t, 2.6),       # winches to the catwalk
        ("u", 80, 160.0, 2.8, t, 2.6), ("u", 80, 146.0, 3.2, b, 2.8),
        ("u", 70, 172.0, 2.8, t, 2.6), ("u", 64, 165.0, 2.2, t, 2.4), ("v", 170, 55.0, 2.2, t, 2.4),
        ("u", 50, 162.0, 2.2, t, 2.4), ("v", 152, 36.0, 3.0, t, 2.6), ("u", 42, 134.0, 3.2, t, 2.6),
        ("u", 58, 134.0, 3.2, b, 2.8),
        ("v", 168, 104.0, 2.4, b, 2.45),     # the Count Room's vault door
    ], wells=[(103.5, 111.5, 130.2, 132.8, False), (176, 184, 75, 89, True)],
        skip=[("v", 160, 156, 160)])      # (the Hub's stairs have their own wall and door)
    dig({
        "low_way": (b, 3.2, [(144, 62, 148, 80), (132, 58, 148, 62)], "works_passage"),
        "pumps": (b, 3.2, [(148, 62, 160, 77)], "works_hall"),
    }, [("v", 148, 71.0, 2.6, b, 2.5), ("v", 148, 64.0, 2.2, b, 2.5)], skip=[("u", 80, 144, 148), ("u", 58, 132, 136)])
    dig({"count": (b, 3.2, [(168, 100, 176, 108)], "works_staff")}, [], skip=[("v", 168, 100, 108)])
    with grouped("staff_tunnel", 9001):
        # up to the exit hall
        ramp((134.0, t, 45.0), (134.0, b, 57.0), 3.7)
        box(132, b, 42, 136, t, 45.0, "concrete", kind="landing")
        _works_hall(t, b)
        _works_rooms(t, b)
        _count_room(b)
    x, z = G(130, 30)
    extracts.append(("StaffTunnel", "STAFF TUNNEL", x, t, z))


def _count_room(b):
    """The Count Room (0.43.20, owner picked it 2027-01-02: "give the park a key in the works"): where the park's takings
    were counted, behind a round vault door off the machine hall's floor, in Volt's troops' part. Two safes and a case."""
    x, z = G(168, 104)
    key_doors.append(("CountRoomDoor", x, b, z, 90.0, "count_room_key", "CountRoom", 2.4))
    wloot("CountRoom", "safe", "E", 176, 103.3, "safe", y=b)
    wloot("CountRoom", "safe", "E", 176, 104.7, "safe", y=b)
    wloot("CountRoom", "crate", "N", 100, 173.4, "hard_case", y=b)
    for v0, v1, y0 in ((100.15, 102.8, b), (105.2, 107.85, b), (102.8, 105.2, b + 2.45)):      # (tiles on the hall's long wall)
        box(168.15, y0, v0, 168.2, b + 3.2, v1, "concrete", kind="wall")
    # the counting tables (a way between them and the walls all round), what was being counted still on them
    for v in (102.6, 105.4):
        furn("fu_prep", 172.0, v, 2.4, 0.8, 1.0, 0.0 if v > 104 else 180.0, y=b)
        for u in (171.3, 172.7):
            furn("fu_register", u, v, 0.4, 0.35, 0.3, 0.0 if v > 104 else 180.0, y=b + 1.0, solid=False)
    wfurn("fu_shelf", "S", 108, 170.0, 1.6, 0.45, 2.0, y=b)
    wfurn("fu_shelf", "S", 108, 171.6, 1.6, 0.45, 2.0, y=b)
    for u in (169.4, 169.9, 170.4):
        wfurn("fu_filing", "N", 100, u, 0.5, 0.6, 1.3, y=b)
    desk_chair("S", 108, 174.4, y=b)
    wdeco("fu_clock", "E", 176, 104.0, b + 2.2, 0.4, 0.4)
    wdeco("fu_notice", "S", 108, 173.9, b + 1.6, 1.0, 0.7)


def _works_hall(t, b):
    """The machine hall: the catwalk all round (3 m) and across, two stairs down, the machines between."""
    u0, v0, u1, v1 = 126.0, 80.0, 168.0, 122.0
    with kinded("catwalk"):
        slab(u0, u1, v0, v1, t, "steel", [(129, 165, 83, 99), (129, 165, 102, 119)])
    with kinded("catwalk_rail"):                                    # (gaps at the stairs' tops)
        for v, gap in ((83.1, (130.3, 2.4)), (98.9, None), (102.1, None), (118.9, (163.7, 2.4))):
            wall("u", v, 129, 165, t, 1.1, "yellow", [(*gap, 0, 1.1)] if gap else (), t=0.12)
        for u in (128.9, 165.1):
            for a, c in ((83, 99), (102, 119)):
                wall("v", u, a, c, t, 1.1, "yellow", t=0.12)
    for u, va, vb in ((130.3, 83.0, 91.0), (163.7, 119.0, 111.0)):
        ramp((u, t, va), (u, b, vb), 2.4, "steel")
        for du in (-1.25, 1.25):
            beam((u + du, t + 0.5, va), (u + du, b + 0.5, vb), 0.1, 1.0, "yellow", kind="stair_side")
    for u in (129.3, 141.0, 153.0, 164.7):                          # what holds it all up
        for v in (99.3, 101.7):
            box(u - 0.25, b, v - 0.25, u + 0.25, t - SLAB_T, v + 0.25, "steel", kind="works_column")
    for u, v in ((129.3, 94.0), (164.7, 83.3), (164.7, 91.0), (129.3, 110.0), (129.3, 118.7), (141, 118.7), (153, 118.7),
                 (141, 83.3), (153, 83.3)):
        box(u - 0.25, b, v - 0.25, u + 0.25, t - SLAB_T, v + 0.25, "steel", kind="works_column")
    # the great flywheel: its wheel stands higher than the catwalk, so nobody sees right through the hall
    box(138.0, b, 87.0, 150.0, b + 0.9, 93.6, "concrete", kind="works_plinth")
    box(141.6, b + 0.9, 87.6, 147.1, b + 6.4, 88.8, "red", kind="works_flywheel")
    box(139.0, b + 0.9, 89.6, 143.4, b + 3.4, 93.0, "teal", kind="works_engine")
    box(144.6, b + 0.9, 89.8, 149.2, b + 2.7, 92.8, "teal", kind="works_engine")
    # the winding drum for the lift hill's chain, over by the west wall
    box(134.6, b, 106.6, 145.4, b + 0.6, 113.4, "concrete", kind="works_plinth")
    box(136.6, b + 0.6, 107.6, 143.4, b + 4.4, 112.4, "yellow", kind="works_drum")
    box(134.9, b + 0.6, 108.6, 136.4, b + 3.0, 111.4, "teal", kind="works_engine")
    # two generators and the boiler (up to the ceiling: the other half of the view stopped)
    for v in (106.0, 111.4):
        box(150.6, b, v - 1.4, 156.4, b + 2.6, v + 1.4, "teal", kind="works_generator")
    box(153.4, b, 87.4, 157.6, b + 7.0, 91.6, "red", kind="works_boiler")
    # switchgear along the west wall under the catwalk, stores under the east one
    for v in (87.0, 95.6, 103.8, 114.4):
        box(126.2, b, v - 1.5, 127.1, b + 2.3, v + 1.5, "metal", kind="works_switchgear")
    for u, v in ((167.0, 96.0), (160.8, 107.6), (160.6, 95.4), (147.6, 116.4), (133.4, 96.0)):
        box(u - 0.6, b, v - 0.6, u + 0.6, b + 1.2, v + 0.6, "metal", kind="cable_drum")
    for u, v in ((166.9, 100.4), (133.2, 104.4), (159.2, 104.6), (149.2, 97.0)):
        box(u - 0.7, b, v - 0.7, u + 0.7, b + 1.4, v + 0.7, "wood", kind="crate")
    wloot("Tunnel", "crate", "E", 168, 113.4, "toolbox", y=b)
    wfurn("fu_workbench", "E", 168, 110.8, 2.4, 0.8, 1.8, y=b)
    wfurn("fu_workbench", "S", 122, 137.0, 2.4, 0.8, 1.8, y=b)
    wloot("Tunnel", "crate", "S", 122, 139.4, "hard_case", y=b)
    for u, k in ((134.0, "fu_barrel"), (134.8, "fu_barrel")):
        furn(k, u, 121.3, 0.65, 0.65, 0.95, y=b)
    # up on the catwalk: lockers and a notice by the doors (3 m wide: kept to the wall)
    wfurn("fu_lockers", "S", 122, 146.0, 2.4, 0.5, 1.9, y=t)
    wdeco("fu_notice", "N", 80, 156.6, t + 1.1, 1.0, 0.7)
    wdeco("fu_notice", "S", 122, 151.4, t + 1.1, 1.0, 0.7)


def _works_rooms(t, b):
    # ---- the lockers: two banks down the middle, benches between them
    for u in (142.4, 146.0):
        for v in (150.6, 153.0):
            box(u - 0.5, t, v - 1.2, u + 0.5, t + 2.0, v + 1.2, "metal", kind="works_lockers")
    furn("fu_bench", 144.2, 151.8, 1.8, 0.45, 0.45, 90.0, y=t)
    wloot("Tunnel", "locker", "E", 150, 149.6, "locker", y=t)
    wloot("Tunnel", "locker", "W", 138, 157.6, "locker", y=t)
    wfurn("fu_lockers", "E", 150, 152.0, 2.4, 0.5, 1.9, y=t)
    wfurn("fu_lockers", "S", 161, 146.4, 2.4, 0.5, 1.9, y=t)
    wdeco("fu_notice", "N", 146, 147.0, t + 1.1, 1.0, 0.7)
    # ---- the break room: tables, a kitchen corner, a screen wall so you don't see door to door
    wall("v", 147.0, 134.0, 141.4, t, 3.0, "concrete")
    furn("fu_table_set", 151.0, 141.6, 2.0, 2.0, 0.8, y=t)
    furn("fu_table_set", 154.6, 137.6, 2.0, 2.0, 0.8, y=t)
    furn("fu_table_set", 141.6, 138.4, 2.0, 2.0, 0.8, y=t)
    box(149.8, t, 135.8, 151.0, t + 2.0, 138.2, "metal", kind="works_lockers")
    for v in (134.2, 136.2):
        wfurn("fu_shelf", "W", 138, v, 1.6, 0.45, 2.0, y=t)
    wfurn("fu_stove", "E", 158, 142.6, 1.2, 0.8, 1.9, y=t)
    wfurn("fu_prep", "E", 158, 140.8, 1.8, 0.7, 1.0, y=t)
    wfurn("fu_fridge", "E", 158, 144.6, 1.0, 0.75, 2.0, y=t)
    wloot("Diner", "crate", "S", 146, 155.0, "kitchen", y=t)
    furn("fu_sofa", 151.4, 131.1, 2.2, 0.9, 0.9, 180.0, y=t)
    wfurn("fu_water_cooler", "W", 138, 133.0, 0.4, 0.4, 1.2, y=t)
    wdeco("fu_clock", "N", 130, 147.0, t + 2.1, 0.4, 0.4)
    # ---- the costume store (up the stair: the coaster's station): rails of costumes in rows, the parade's heads
    for v in (124.0, 128.2):
        for a, c in ((107.0, 112.6), (114.4, 119.6)):
            box(a, t, v - 0.45, c, t + 1.9, v + 0.45, "purple", kind="costume_rail")
    for v in (135.4, 138.4):
        box(108.0, t, v - 0.45, 116.0, t + 1.9, v + 0.45, "purple", kind="costume_rail")
    for u, v in ((104.0, 122.0), (113.9, 131.9), (122.6, 136.2)):
        box(u - 0.3, t, v - 0.3, u + 0.3, t + 3.0, v + 0.3, "concrete", kind="works_pillar")
    box(121.6, t, 121.6, 122.5, t + 1.9, 126.6, "purple", kind="costume_rail")       # (nobody sees in from the hall)
    box(119.4, t, 133.4, 120.3, t + 1.9, 139.0, "purple", kind="costume_rail")
    for u, v, h in ((103.2, 135.4, 1.6), (104.8, 136.0, 1.2), (124.6, 124.6, 1.6)):
        box(u - h / 2, t, v - h / 2, u + h / 2, t + h, v + h / 2, "wood", kind="crate")
    wloot("Costumes", "locker", "W", 100, 126.4, "wardrobe", y=t)
    wloot("Costumes", "crate", "E", 126, 138.2, "stock_boxes", y=t)
    for u in (106.6, 108.2):
        wfurn("fu_vanity", "N", 118, u, 1.3, 0.5, 1.5, y=t)
    wfurn("fu_mirror", "N", 118, 110.2, 0.9, 0.3, 2.0, y=t)
    wfurn("fu_shelf", "W", 100, 122.6, 1.8, 0.45, 2.0, y=t)
    wfurn("fu_shelf", "E", 126, 128.4, 1.8, 0.45, 2.0, y=t)
    furn("fu_plush", 124.8, 131.2, 0.8, 0.8, 1.0, 45.0, y=t)
    furn("fu_crates", 101.0, 141.0, 1.2, 0.8, 1.1, 0.0, y=t)
    # ---- the winch room: the Drop Tower's stairs come down in the middle of it, its hoist to the east
    box(187.6, t, 74.6, 194.4, t + 0.4, 80.4, "concrete", kind="works_plinth")
    box(188.6, t + 0.4, 75.4, 193.4, t + 2.7, 79.6, "red", kind="works_drum")
    box(187.6, t, 84.6, 191.4, t + 2.1, 86.8, "teal", kind="works_generator")
    for v in (74.0, 79.0):
        box(170.6, t, v - 1.5, 171.8, t + 1.3, v + 1.5, "wood", kind="crate")
    box(171.0, t, 88.6, 172.2, t + 1.2, 89.8, "metal", kind="cable_drum")
    box(195.8, t, 88.0, 197.0, t + 1.2, 89.2, "metal", kind="cable_drum")
    for u, v, h in ((179.6, 90.6, 1.2), (193.6, 71.4, 1.6), (186.4, 89.4, 1.6)):
        box(u - h / 2, t, v - h / 2, u + h / 2, t + h, v + h / 2, "wood", kind="crate")
    wloot("Tunnel", "crate", "E", 198, 82.6, "toolbox", y=t)
    wloot("Tunnel", "crate", "N", 70, 181.0, "hard_case", y=t)
    wfurn("fu_workbench", "S", 92, 183.4, 2.4, 0.8, 1.8, y=t)
    wfurn("fu_pallet_rack", "N", 70, 187.0, 5.0, 0.9, 2.6, y=t)
    # ---- the ride control room (between the two arms of the upper passage)
    wfurn("fu_console", "W", 160, 55.0, 2.6, 0.8, 1.2, y=t)
    wfurn("fu_console", "W", 160, 58.0, 2.6, 0.8, 1.2, y=t)
    for v in (55.0, 58.0):
        furn("fu_chair", 161.8, v, 0.5, 0.5, 1.0, 90.0, y=t)
    box(164.6, t, 55.4, 165.6, t + 2.1, 60.6, "metal", kind="works_switchgear")
    wloot("ControlRoom", "crate", "E", 170, 59.0, "filing", y=t)
    wloot("ControlRoom", "locker", "N", 50, 166.4, "arms_locker", y=t)
    wfurn("fu_filing", "E", 170, 61.0, 0.5, 0.6, 1.3, y=t)
    # ---- the pump room, off the lower passage
    box(152.0, b, 66.0, 156.0, b + 2.4, 68.6, "teal", kind="works_pump")
    box(152.0, b, 71.6, 156.0, b + 2.4, 74.2, "teal", kind="works_pump")
    box(149.0, b, 66.6, 150.2, b + 1.2, 67.8, "wood", kind="crate")
    wloot("Tunnel", "crate", "E", 160, 70.0, "toolbox", y=b)
    wfurn("fu_shelf", "E", 160, 74.6, 1.8, 0.45, 2.0, y=b)
    furn("fu_barrel", 159.3, 63.0, 0.65, 0.65, 0.95, y=b)
    # ---- the exit hall: a loading bay, its shutter in the west wall
    wloot("Tunnel", "crate", "N", 24, 149.0, "cargo_crate", y=t)
    wfurn("fu_pallet_rack", "N", 24, 140.0, 5.0, 0.9, 2.6, y=t)
    wfurn("fu_workbench", "S", 42, 143.4, 1.8, 0.6, 1.6, y=t)
    for u, v in ((139.0, 34.0), (146.0, 30.0)):
        box(u - 0.35, t, v - 0.35, u + 0.35, t + 3.0, v + 0.35, "concrete", kind="works_pillar")


# ---------------------------------------------------------------- Frontier Street (south-west)

def frontier():
    """Frontier Street's buildings: saloon, sheriff, arcade, photo studio, candy shop."""
    with grouped("saloon"):
        room(134, 152, 252, 266, 0, 4.5, "wood", w=[door(259, 3.0)], n=[door(143, 3.0)], e=[window(256), window(262)],
             s=[door(146)])
        with kinded("facade"):
            wall("v", 133.5, 251.5, 266.5, 0, 7.0, "wood", openings=[door(259, 3.0)])     # the false front, on the street
        box(137, 0, 256, 146, 1.1, 257, "wood", kind="fu_bar")                                   # the bar
    # (park round 2, interiors) the saloon: the back bar with its mirror and bottles, stools along the bar, round
    # tables (decor only: no game to play), an upright piano by the east wall, portraits; the loot in the stock
    # boxes behind the bar and the kitchen cabinet in the corner
    wfurn("fu_backbar", "N", 252, 138.5, 4.0, 0.5, 2.4)
    wfurn("fu_backbar", "N", 252, 148.0, 3.0, 0.5, 2.4)
    for u in (137.8, 139.3, 140.8, 142.3, 143.8, 145.3):
        furn("fu_stool", u, 257.65, 0.42, 0.42, 0.75)
    furn("fu_card_table", 138.5, 262.6, 2.2, 2.2, 0.8)
    furn("fu_table_set", 143.3, 262.6, 2.0, 2.0, 0.8)
    furn("fu_card_table", 149.0, 262.6, 2.2, 2.2, 0.8)
    wfurn("fu_piano", "E", 152, 259.0, 1.5, 0.6, 1.3)
    wloot("Saloon", "crate", "W", 134, 253.4, "stock_boxes")
    wloot("Diner", "crate", "N", 252, 151.0, "kitchen")
    furn("fu_bottles", 140.0, 256.5, 0.5, 0.2, 0.3, y=1.1, solid=False)
    for u in (139.0, 149.5):                            # (clear of the back door at u 146)
        wdeco("fu_portrait", "S", 266, u, 1.5, 0.8, 1.0)
    wdeco("fu_clock", "E", 152, 254.0, 2.2, 0.4, 0.4)
    wdeco("fu_poster", "W", 134, 263.5, 1.4, 0.6, 0.9)
    footprint(134, 252, 152, 266)
    label("SALOON", 143, 270)
    with grouped("sheriff"):
        room(98, 112, 248, 260, 0, 4.0, "wall", e=[door(254)], n=[window(102), window(110)], s=[door(106)])
        for u in (99, 103):
            with kinded("cell_bars"):
                wall("v", u + 3.5, 249, 254, 0, 4.0, "metal", t=0.15)                  # cells
    # (park round 2, interiors) the sheriff's office: two cells (bars across their fronts, the cell doors open: the
    # way in stays), a cot in each; the sheriff's desk and chair, a visitors' bench, filing cabinets, wanted posters;
    # the gun cabinet (loot) and a filing cabinet (loot)
    for c0, c1 in ((98.15, 102.4), (102.6, 106.4)):
        furn("fu_cell", c0 + 1.3, 253.85, 2.6, 0.08, 4.0 - 0.02, solid=True)
        wfurn("fu_cot", "N", 248, c0 + 0.9, 0.8, 1.9, 0.6)
    furn("fu_desk", 108.6, 257.2, 1.6, 0.8, 0.78, 180.0)
    furn("fu_chair", 108.6, 258.45, 0.5, 0.5, 1.05)
    furn("fu_chair", 108.3, 255.95, 0.45, 0.45, 0.95, 180.0)
    wfurn("fu_filing", "S", 260, 110.8, 0.5, 0.6, 1.3)
    wfurn("fu_filing", "S", 260, 111.4, 0.5, 0.6, 1.3)
    wloot("Police", "locker", "E", 112, 250.0, "gun_cabinet")
    wloot("Police", "crate", "W", 98, 258.6, "filing")
    wfurn("fu_bookcase", "S", 260, 101.0, 1.4, 0.4, 1.8)
    for u in (103.2, 104.2):
        wdeco("fu_poster", "S", 260, u, 1.4, 0.5, 0.7)
    wdeco("fu_notice", "E", 112, 257.5, 1.3, 1.0, 0.8)
    wdeco("fu_clock", "S", 260, 108.6, 2.4, 0.4, 0.4)
    footprint(98, 248, 112, 260)
    label("SHERIFF", 105, 264)
    with grouped("arcade"):
        room(82, 96, 238, 248, 0, 4.0, "wall", n=[door(89, 3.0)], s=[window(89, 3.0)])
        for v in (240, 243, 246):
            box(83, 0, v - 0.6, 84.2, 1.8, v + 0.6, "purple", kind="cabinet")                      # arcade cabinets
    # (park round 2, interiors) the arcade: more cabinets down the east wall, the prize counter by the door with the
    # prize stock (loot), posters
    for v in (240.0, 241.4, 242.8):
        wfurn("fu_arcade", "E", 96, v, 1.0, 0.8, 1.9)
    wloot("Arcade", "crate", "E", 96, 246.6, "stock_boxes")
    wfurn("fu_plush", "N", 238, 85.0, 2.0, 0.45, 1.8)
    wfurn("fu_counter", "N", 238, 93.0, 2.4, 0.6, 1.0)
    furn("fu_jars", 93.0, 238.5, 0.9, 0.22, 0.25, y=1.0, solid=False)
    for u in (86.0, 92.0):
        wdeco("fu_poster", "S", 248, u, 1.3, 0.6, 0.9)
    footprint(82, 238, 96, 248)
    label("ARCADE", 89, 252)
    with grouped("photo_studio"):
        room(140, 158, 218, 230, 0, 4.0, "wall", s=[door(149)], w=[window(224, 2.4)], e=[door(224)])
    # (park round 2, interiors) the old-time photo studio: a painted backdrop and the posing chair, the camera on its
    # tripod facing them, a costume rail, a counter by the door, sample photos on the walls; the safe (loot) and a
    # chest of drawers for the costumes (loot)
    wfurn("fu_backdrop", "N", 218, 149.0, 4.0, 0.3, 2.6)
    furn("fu_armchair", 149.0, 220.4, 0.85, 0.85, 1.0, 180.0)
    furn("fu_camera", 149.0, 224.8, 0.8, 0.8, 1.6)
    furn("fu_lamp", 146.3, 221.4, 0.5, 0.5, 1.8)
    furn("fu_lamp", 151.7, 221.4, 0.5, 0.5, 1.8)
    wfurn("fu_rack", "W", 140, 220.4, 1.4, 0.5, 1.5)
    wfurn("fu_rack", "W", 140, 227.6, 1.4, 0.5, 1.5)
    wfurn("fu_counter", "S", 230, 154.0, 2.2, 0.6, 1.0)
    furn("fu_register", 154.0, 229.4, 0.4, 0.35, 0.3, y=1.0, solid=False)
    wloot("BigHouse1", "safe", "N", 218, 142.4, "safe")
    wloot("BigHouse1", "crate", "E", 158, 220.0, "dresser")
    for u in (143.0, 145.0, 153.0, 155.0):
        wdeco("fu_portrait", "N", 218, u, 1.4, 0.6, 0.8)
    wdeco("fu_picture", "E", 158, 227.8, 1.4, 0.9, 0.7)
    footprint(140, 218, 158, 230)
    label("PHOTO STUDIO", 149, 214)
    with grouped("candy_shop"):
        room(151, 165, 240, 250, 0, 3.6, "wall", w=[door(245)], s=[window(158, 3.0)], n=[door(158)])
    # (park round 2, interiors) the candy shop: sloped candy bins along the east and south walls, jar shelves on the
    # north wall, the counter with its jars and till, the stock boxes (loot) in the corner
    wfurn("fu_candy", "E", 165, 245.8, 3.0, 0.8, 1.5)
    wfurn("fu_candy", "S", 250, 162.6, 2.4, 0.8, 1.5)
    for u in (153.0, 162.4):
        wfurn("fu_plush", "N", 240, u, 2.4, 0.45, 1.9)
    furn("fu_counter", 153.2, 248.6, 2.4, 0.7, 1.0)
    furn("fu_jars", 152.8, 248.6, 1.1, 0.22, 0.25, y=1.0, solid=False)
    furn("fu_register", 154.0, 248.7, 0.4, 0.35, 0.3, y=1.0, solid=False)
    wloot("Grocery", "crate", "E", 165, 241.2, "stock_boxes")
    wdeco("fu_poster", "W", 151, 242.0, 1.3, 0.6, 0.8)
    footprint(151, 240, 165, 250)
    label("CANDY", 158, 254)
    for u, v in ((136, 288), (118, 245), (124, 222), (150, 268)):
        with grouped("wagon"):
            box(u - 1.4, 0, v - 0.8, u + 1.4, 1.3, v + 0.8, "wood", kind="wagon")               # wagons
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
             (3, 1, "S"), (10, 1, "S")]
    # (0.43.8) No lobby door in the west wall: the candy shop stands 70 cm off it, too tight to walk through.
    with grouped("theater"):
        grid_building(166, 226, 2.0, rows, 0, 7.0, "wall", doors, win_every=0)
        box(172, 0, 230.5, 188, 1.2, 234, "wood", kind="stage")                                    # the stage
        ramp((174, 0, 236.5), (174, 1.2, 234), 2.0, "wood")
        for k, v in enumerate((237.5, 239.5, 241.3)):
            box(176, 0, v, 186, 0.5 + 0.3 * k, v + 0.7, "red", kind="seats")                    # seats
        box(184, 0, 244, 190, 1.1, 245, "wood", kind="counter")
    _theater_rooms()
    footprint(166, 226, 194, 248)
    label("THEATER", 180, 252)


def _theater_rooms():
    """(Park round 2, agent G) The BIG TOP theater furnished: the hall's seat rows and stage, the backstage strip
    (costume rails, scenery flats, prop trunks), the dressing room (west wing), the stage manager's / lighting room
    (east wing), the lobby's concession counter."""
    # The hall: a red curtain across the back of the stage (clear of the two backstage doors at u 173 and 187),
    # the piano and two floodlights on the stage, seat rows on the floor in front of each riser and in the side blocks.
    wfurn("fu_curtain", "N", 230, 180.0, 11.0, 0.3, 5.5, y=1.2)
    furn("fu_piano", 185.5, 232.4, 1.5, 0.6, 1.3, 90.0, y=1.2)
    for u in (175.0, 185.0):
        furn("fu_lamp", u, 233.4, 0.45, 0.45, 1.6, y=1.2)
    for v in (236.9, 238.85, 240.65):
        furn("fu_seat_row", 181.0, v, 9.6, 0.6, 1.0)
    for v in (238.85, 240.65):
        furn("fu_seat_row", 173.8, v, 2.4, 0.6, 1.0)
        furn("fu_seat_row", 187.8, v, 1.6, 0.6, 1.0)
    wdeco("fu_clock", "S", 242, 180.0, 4.5, 0.5, 0.5)
    # Backstage (v 226-230): costume rails, scenery flats, a workbench, the prop trunk (loot).
    wfurn("fu_rack", "N", 226, 168.5, 1.4, 0.5, 1.5)
    wfurn("fu_rack", "N", 226, 170.5, 1.4, 0.5, 1.5)
    wloot("Theater", "crate", "N", 226, 175.0, "chest")
    wfurn("fu_backdrop", "N", 226, 186.0, 3.2, 0.3, 2.6)
    wfurn("fu_workbench", "N", 226, 190.5, 1.8, 0.7, 1.8)
    wfurn("fu_crates", "E", 194, 228.0, 1.0, 0.7, 1.1)
    wdeco("fu_notice", "S", 230, 181.0, 1.4, 1.0, 0.7)
    # The dressing room (west wing, u 166-170): mirrors with bulbs and stools, a costume rail, the wardrobe (loot).
    for v in (231.4, 233.4):
        wfurn("fu_vanity", "W", 166, v, 1.4, 0.5, 1.8)
        furn("fu_stool", 167.2, v, 0.42, 0.42, 0.75)
    wloot("Theater", "locker", "W", 166, 236.6, "wardrobe")
    wfurn("fu_rack", "E", 170, 233.0, 1.4, 0.5, 1.5)
    wfurn("fu_sofa", "W", 166, 240.6, 1.6, 0.8, 0.9)
    wdeco("fu_poster", "E", 170, 236.5, 1.4, 0.6, 0.9)
    # The stage manager's / lighting room (east wing, u 190-194): the lighting desk, a follow-spot, stock shelves.
    wfurn("fu_console", "E", 194, 232.5, 1.8, 0.8, 1.5)
    furn("fu_chair", 192.3, 232.5, 0.5, 0.5, 1.0, -90.0)
    furn("fu_camera", 191.2, 236.0, 0.8, 0.8, 1.6, 90.0)
    wfurn("fu_shelf", "E", 194, 240.6, 1.6, 0.5, 2.0)
    wdeco("fu_tv", "E", 194, 235.6, 1.4, 0.7, 0.45)
    # The lobby: the concession counter's till, a cooler and stock behind it (loot), posters, plants by the doors.
    furn("fu_register", 187.0, 244.5, 0.45, 0.4, 0.3, 180.0, y=1.1, solid=False)
    furn("fu_jars", 189.0, 244.5, 0.8, 0.22, 0.25, 180.0, y=1.1, solid=False)
    wloot("Theater", "crate", "E", 194, 243.4, "stock_boxes")
    wfurn("fu_cooler", "E", 194, 246.6, 1.2, 0.7, 2.0)
    for u in (170.5, 180.0, 189.5):
        wdeco("fu_poster", "S", 248, u, 1.4, 0.7, 1.0)
    for u in (168.0, 175.2):
        wdeco("fu_poster", "N", 242, u, 1.4, 0.7, 1.0)
    furn("fu_plant", 167.0, 247.2, 0.6, 0.6, 1.3)
    furn("fu_plant", 180.0, 247.2, 0.6, 0.6, 1.3)
    for u in (170.0, 186.5):
        wfurn("fu_bench", "S", 248, u, 2.0, 0.45, 0.45)
    wfurn("fu_sofa", "N", 242, 180.0, 1.8, 0.8, 0.9)


# ---------------------------------------------------------------- the Midway (south-east) and small things

def midway():
    """The Midway's game booths, the prize shop, the bumper cars and the swings."""
    for u0, v0, u1, v1, face, col in ((196, 271, 208, 277, "S", "red"), (212, 257, 224, 263, "S", "yellow"),
                                      (228, 246, 238, 252, "S", "teal"), (238, 228, 244, 239, "E", "purple"),
                                      (222, 288, 232, 293, "N", "yellow"), (248, 266, 255, 274, "W", "red"),
                                      (256, 244, 261, 252, "W", "teal"), (206, 292, 214, 297, "N", "purple")):
        booth(u0, v0, u1, v1, face, col)
        _booth_back(u0, v0, u1, v1, face)
    # (park round 2, agent G) the booths' spare prizes and stock in their back corners
    wloot("Midway", "crate", "N", 271, 199.0, "stock_boxes")
    wloot("Midway", "crate", "N", 246, 234.5, "stock_boxes")
    wloot("Midway", "crate", "E", 255, 272.0, "stock_boxes")
    label("THE MIDWAY", 236, 282, 1)
    with grouped("prize_shop"):
        room(256, 274, 194, 205, 0, 4.0, "wall", s=[door(265)], w=[door(199.5)], n=[window(265, 3.0)])
        box(258, 0, 197, 270, 1.2, 198, "wood", kind="counter")
    # (park round 2, agent G) The prize shop: walls of plush prizes behind the counter (either side of the window),
    # the till, a glass case and a rail of prize T-shirts in the shop, the office safe in the back corner.
    wfurn("fu_plush", "N", 194, 259.6, 3.0, 0.45, 1.8)
    wfurn("fu_plush", "N", 194, 269.0, 3.0, 0.45, 1.8)
    furn("fu_register", 264.0, 197.5, 0.45, 0.4, 0.3, 180.0, y=1.2, solid=False)
    furn("fu_jars", 267.5, 197.5, 0.9, 0.22, 0.25, 180.0, y=1.2, solid=False)
    wloot("Bank", "safe", "E", 274, 195.6, "safe")
    wfurn("fu_glass_case", "E", 274, 200.5, 1.6, 0.6, 1.0)
    wfurn("fu_rack", "E", 274, 203.2, 1.4, 0.5, 1.5)
    wloot("PrizeShop", "crate", "W", 256, 203.2, "stock_boxes")
    wfurn("fu_candy", "W", 256, 196.4, 1.2, 0.6, 1.2)
    for u in (259.0, 270.0):
        wdeco("fu_poster", "S", 205, u, 1.4, 0.7, 1.0)
    wdeco("fu_clock", "W", 256, 202.0, 2.4, 0.4, 0.4)
    footprint(256, 194, 274, 205)
    label("PRIZE SHOP", 265, 190)
    # Bumper cars: a raised floor under a roof on posts, a low rail round it.
    with grouped("bumper_cars"):
        box(206, 0, 212, 232, 0.25, 228, "metal", kind="bumper_floor")
        for u in (206.3, 231.7):
            for v in (212.3, 220, 227.7):
                box(u - 0.25, 0.25, v - 0.25, u + 0.25, 5.0, v + 0.25, "yellow", kind="bumper_post")
        box(205.5, 5.0, 211.5, 232.5, 5.4, 228.5, "red", kind="bumper_roof")
        with kinded("bumper_rail"):
            wall("u", 212.3, 206.3, 231.7, 0.25, 0.6, "yellow", openings=[(219, 3.0, 0, 1)])
            wall("u", 227.7, 206.3, 231.7, 0.25, 0.6, "yellow")
            wall("v", 206.3, 212.3, 227.7, 0.25, 0.6, "yellow", openings=[(220, 3.0, 0, 1)])
            wall("v", 231.7, 212.3, 227.7, 0.25, 0.6, "yellow")
        for k, (u, v) in enumerate(((210, 216), (216, 223), (222, 215), (227, 221), (213, 225))):
            box(u - 1.0, 0.25, v - 0.7, u + 1.0, 1.0, v + 0.7, "car_a" if k % 2 else "car_b", kind="bumper_car")
    footprint(206, 212, 232, 228)
    label("BUMPER CARS", 219, 232)
    # The swings: a mast with a hat and seats on chains.
    with grouped("swings"):
        box(213.5, 0, 149.5, 214.5, 9.0, 150.5, "steel", kind="swing_mast")
        with kinded("swing_hat"):
            octagon(214, 150, 4.0, 8.0, 8.6, "yellow")
        with kinded("swing_base"):
            octagon(214, 150, 3.0, 0, 0.3, "concrete")
        for k in range(10):
            a = 2 * math.pi * k / 10
            pu, pv = 214 + 6.0 * math.cos(a), 150 + 6.0 * math.sin(a)
            box(pu - 0.05, 2.2, pv - 0.05, pu + 0.05, 8.2, pv + 0.05, "metal", solid=False, kind="swing_chain")
            box(pu - 0.35, 1.6, pv - 0.35, pu + 0.35, 2.2, pv + 0.35, "red", kind="swing_seat")
    label("SWINGS", 214, 140)


def stalls():
    """Snack stalls, food carts and planters along the paths."""
    for u, v, face, place in ((132, 110, "S", "Snacks"), (216, 180, "W", "Snacks"), (104, 192, "E", None),
                              (126, 316, "N", None), (220, 318, "N", None)):
        with grouped("stall"):
            stall(u, v, u + 8, v + 6, face, place=place)
    for u, v in ((158, 274), (204, 268), (122, 248), (243, 246), (110, 214), (250, 222), (170, 135), (195, 132),
                 (102, 238), (300, 200), (316, 160), (46, 170), (62, 126), (230, 160), (140, 145), (100, 100),
                 (210, 46), (150, 46), (88, 76), (306, 126)):
        with grouped("food_cart"):
            box(u - 1.2, 0, v - 0.7, u + 1.2, 1.2, v + 0.7, "teal", kind="cart")                    # food carts
            box(u - 1.3, 1.9, v - 0.8, u + 1.3, 2.1, v + 0.8, "red", solid=False, kind="cart_awning")
    for u0, v0, u1, v1 in ((168, 282, 174, 284), (186, 282, 192, 284), (100, 270, 102, 278), (258, 290, 260, 298),
                           (84, 226, 86, 232), (264, 212, 270, 214), (172, 112, 176, 114), (186, 112, 190, 114),
                           (40, 182, 42, 190), (36, 100, 38, 108), (290, 150, 296, 152), (124, 186, 128, 188),
                           (232, 186, 236, 188)):
        planter(u0, v0, u1, v1)


def shelter(u0, v0, u1, v1, tables=2):
    """A picnic shelter: four posts, a roof, tables."""
    with grouped("shelter"):
        for u in (u0 + 0.2, u1 - 0.2):
            for v in (v0 + 0.2, v1 - 0.2):
                box(u - 0.15, 0, v - 0.15, u + 0.15, 3.2, v + 0.15, "wood", kind="post")
        box(u0 - 0.4, 3.2, v0 - 0.4, u1 + 0.4, 3.5, v1 + 0.4, "red", kind="shelter_roof")
        for k in range(tables):
            tv = v0 + (v1 - v0) * (k + 0.5) / tables
            box((u0 + u1) / 2 - 1.5, 0, tv - 0.5, (u0 + u1) / 2 + 1.5, 0.8, tv + 0.5, "wood", kind="table")


def fillers():
    """Shelters, the paratrooper ride, the shooting gallery, kiosks, maintenance carts."""
    shelter(124, 76, 136, 86)
    shelter(84, 88, 92, 98, 1)
    shelter(300, 160, 310, 170, 2)
    with grouped("paratrooper"):
        with kinded("para_base"):
            octagon(140, 104, 3.0, 0, 0.3, "concrete")
        box(139.5, 0.3, 103.5, 140.5, 7.0, 104.5, "steel", kind="para_mast")
        for k in range(8):
            a = 2 * math.pi * k / 8
            pu, pv = 140 + 6.0 * math.cos(a), 104 + 6.0 * math.sin(a)
            tilt = 1.5 * math.cos(a)
            beam((140, 7.0, 104), (pu, 6.4 + tilt, pv), 0.3, 0.3, kind="para_arm")
            box(pu - 0.6, 3.6 + tilt, pv - 0.6, pu + 0.6, 4.6 + tilt, pv + 0.6, "purple" if k % 2 else "yellow",
                kind="para_car")
    label("PARATROOPER", 140, 114)
    with grouped("shooting_gallery"):
        room(296, 314, 132, 146, 0, 3.6, "wall", w=[door(139, 3.0)], n=[window(305, 4.0, 1.1, 2.4)])
        box(297, 0, 141, 313, 1.1, 142, "wood", kind="counter")
    # (park round 2, agent G) Shooters stand north of the counter (in by the west door) and fire south at the target
    # wall; toy rifles chained along the counter, the attendant's cabinet in the north-east corner (loot).
    wfurn("fu_targets", "S", 146, 305.0, 15.0, 0.6, 2.3)
    furn("fu_gallery_guns", 305.0, 141.5, 14.0, 0.6, 0.15, y=1.1, solid=False)
    wloot("Gallery", "crate", "E", 314, 134.2, "gun_cabinet")
    wfurn("fu_bench", "N", 132, 300.0, 2.0, 0.4, 0.45)
    furn("fu_stool", 311.0, 139.0, 0.42, 0.42, 0.75)
    wdeco("fu_poster", "E", 314, 137.5, 1.3, 0.6, 0.9)
    wdeco("fu_clock", "W", 296, 135.0, 2.4, 0.4, 0.4)
    footprint(296, 132, 314, 146)
    label("SHOOTING GALLERY", 305, 150)
    with grouped("stall"):
        stall(31, 140, 39, 146, "E", place="Snacks")
    with grouped("stall"):
        stall(31, 250, 39, 256, "E")
    for u, v in ((96, 30), (168, 34), (214, 28)):
        with grouped("maintenance_cart"):
            box(u - 1.5, 0, v - 0.9, u + 1.5, 1.5, v + 0.9, "yellow", kind="cart")                # maintenance carts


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
    with grouped("haunted_house"):
        grid_building(36, 206, 5.0, rows, 0, 5.0, "purple", doors, win_every=0)
        with kinded("facade"):
            wall("v", 76.3, 220, 238, 0, 9.0, "purple", openings=[door(233.5, 3.0)])     # the facade
        box(68, 5.25, 220, 76, 12.0, 226, "purple", kind="tower")                                    # the tower
        for u, v in ((44, 213), (52, 216), (40, 222)):
            box(u, 0, v, u + 3, 1.0, v + 1.2, "wood", kind="coffin")                                 # coffins (props)
        box(68, 0, 217, 75, 0.9, 219, "wood", kind="counter")
        for v in (207, 214):
            box(56.5, 0, v, 59, 2.2, v + 4, "wood", kind="cabinet")
        for u, v in ((47, 238), (51, 241), (55, 237), (49, 244)):
            box(u, 0, v, u + 0.6, 1.2, v + 1.0, "concrete", kind="gravestone")                           # gravestones
    _haunted_rooms()
    footprint(36, 206, 76, 246)
    label("HAUNTED HOUSE", 56, 250)
    ladder(35.55, 0, 232.5, -90, 5.25, "Roof")
    # The pirate ship: an A-frame and the hull.
    with grouped("pirate_ship"):
        for u in (54, 72):
            beam((u, 0, 189), (63, 9, 194.5), 0.5, 0.5, kind="pirate_frame")
            beam((u, 0, 200), (63, 9, 194.5), 0.5, 0.5, kind="pirate_frame")
        box(56, 2.4, 192.5, 70, 5.0, 196.5, "wood", kind="pirate_hull")
        box(62.5, 5.0, 194.2, 63.5, 9.0, 194.8, "metal", kind="pirate_mast")
    label("PIRATE SHIP", 63, 186)


def _haunted_rooms():
    """(Park round 2, interiors) The Haunted House's rooms done spooky (fun, never gory: closed coffins, old faces in
    the portraits, dust sheets), every doorway (the grid in haunted_house: 5 m cells from u 36, v 206) kept clear.
    a the foyer (u 66..76, v 226..241): the grandfather clock, sheeted furniture, portraits
    e the master's study (u 66..76, v 206..216): the desk, bookcases, the safe and an old chest (loot)
    d the dining room (u 56..66, v 206..221): the long table set for a feast nobody came to, the wardrobe (loot)
    c the great hall (u 36..56, v 206..226): the coffins (gray box) and two more, the organ, sheeted things, a chest
    h the bedroom (u 36..46, v 226..236): the bed, the night stand, the wardrobe, a mirror, a chest (loot)
    i the library (u 46..56, v 226..231); g the seance parlour (u 56..66, v 221..231); b the portrait gallery;
    j the crypt (coffins); k the graveyard room (gray box gravestones) with an old chest (loot)"""
    # a: the foyer
    wfurn("fu_tall_clock", "N", 226, 73.5, 0.6, 0.45, 2.3)
    wfurn("fu_sheeted", "S", 241, 73.0, 1.8, 0.9, 1.0)
    wfurn("fu_sheeted", "W", 66, 229.0, 1.0, 0.9, 1.2)
    for v in (230.0, 238.0):
        wdeco("fu_portrait", "W", 66, v, 1.4, 0.8, 1.0)
    # e: the study
    wloot("Bank", "safe", "E", 76, 208.0, "safe")
    wloot("Bank", "crate", "W", 66, 208.0, "chest")
    furn("fu_desk", 72.0, 210.4, 1.6, 0.8, 0.78, 180.0)
    furn("fu_chair", 72.0, 211.6, 0.5, 0.5, 1.1)
    for u in (69.2, 71.6):
        wfurn("fu_bookcase", "N", 206, u, 1.6, 0.4, 2.4)
    wfurn("fu_sheeted", "S", 216, 73.5, 1.6, 0.8, 0.9)
    wdeco("fu_portrait", "E", 76, 212.0, 1.4, 0.8, 1.0)
    # d: the dining room (the two cabinets west are gray box)
    wloot("Haunted", "locker", "N", 206, 62.0, "wardrobe")
    furn("fu_table_set", 62.6, 216.4, 3.6, 2.0, 0.8)
    wdeco("fu_portrait", "N", 206, 64.5, 1.4, 0.8, 1.0)
    wdeco("fu_clock", "S", 221, 63.5, 2.2, 0.4, 0.4)
    # c: the great hall
    wloot("Haunted", "crate", "W", 36, 209.0, "chest")
    for u, v in ((49.5, 210.5), (40.5, 216.5)):
        furn("fu_coffin", u, v, 0.8, 2.0, 0.6, 90.0)
    wfurn("fu_piano", "W", 36, 218.0, 1.6, 0.6, 1.4)
    wfurn("fu_sheeted", "S", 226, 47.5, 2.0, 1.0, 1.1)
    wfurn("fu_sheeted", "S", 226, 52.5, 1.2, 0.9, 1.3)
    for k, u in enumerate((39.0, 48.5, 53.0)):
        wdeco("fu_portrait", "N", 206, u, 1.6, 0.9, 1.1)
    for v in (212.0, 222.0):
        wdeco("fu_portrait", "W", 36, v, 1.5, 0.8, 1.0)
    # h: the bedroom
    wloot("Haunted", "crate", "N", 226, 44.6, "chest")
    wfurn("fu_bed", "N", 226, 41.4, 1.6, 2.1, 1.3)
    wfurn("fu_nightstand", "N", 226, 42.8, 0.5, 0.42, 0.9)
    wfurn("fu_wardrobe", "S", 236, 42.5, 1.0, 0.55, 2.2)
    wfurn("fu_sheeted", "S", 236, 44.4, 1.0, 0.8, 1.0)
    wdeco("fu_mirror", "E", 46, 229.0, 1.2, 0.7, 1.0)
    # i: the library
    for u in (47.6, 49.8, 52.0, 54.2):
        wfurn("fu_bookcase", "N", 226, u, 1.9, 0.4, 2.6)
    wfurn("fu_sheeted", "E", 56, 228.5, 1.0, 0.9, 1.0)
    # g: the seance parlour
    furn("fu_card_table", 61.8, 226.5, 2.4, 2.4, 0.8)
    wfurn("fu_sheeted", "E", 66, 223.5, 1.4, 0.9, 1.1)
    wfurn("fu_tall_clock", "E", 66, 229.6, 0.6, 0.45, 2.3)
    wdeco("fu_portrait", "W", 56, 228.5, 1.4, 0.8, 1.0)
    # b: the portrait gallery (a passage: walls only)
    for side, at, us in (("N", 231, (52.0, 62.0)), ("S", 236, (47.5, 58.0, 63.0))):
        for u in us:
            wdeco("fu_portrait", side, at, u, 1.4, 0.7, 0.9)
    # j: the crypt
    for u in (40.0, 43.0):
        wfurn("fu_coffin", "S", 246, u, 0.8, 2.0, 0.6)
    wfurn("fu_coffin", "W", 36, 240.5, 0.8, 2.0, 0.6)
    # k: the graveyard room's chest; l, m: sheeted furniture
    wloot("Haunted", "crate", "S", 246, 57.0, "chest")
    wfurn("fu_sheeted", "W", 61, 238.5, 0.9, 0.8, 1.0)
    wfurn("fu_sheeted", "N", 241, 73.5, 1.4, 0.8, 1.0)
    wdeco("fu_portrait", "E", 76, 243.5, 1.4, 0.7, 0.9)


def west_rides():
    """Go-karts, kiddie land, the spinner, mini golf."""
    paint(56, 150, 96, 176, "asphalt")
    with grouped("go_karts"):
        with kinded("tyre_wall"):
            wall("u", 150.2, 56, 96, 0, 0.8, "car_a", openings=[(76, 4.0, 0, 1)], t=0.4)     # tyre walls
            wall("u", 175.8, 56, 96, 0, 0.8, "car_a", openings=[(62, 4.0, 0, 1)], t=0.4)
            wall("v", 56.2, 150, 176, 0, 0.8, "car_a", t=0.4)
            wall("v", 95.8, 150, 176, 0, 0.8, "car_a", openings=[(163, 4.0, 0, 1)], t=0.4)
        box(66, 0, 158, 86, 0.8, 168, "car_b", kind="kart_island")
        for k, (u, v) in enumerate(((60, 154), (74, 172), (90, 160), (80, 153), (61, 168))):
            box(u - 0.9, 0, v - 0.6, u + 0.9, 0.7, v + 0.6, "yellow" if k % 2 else "red", kind="kart")
    with grouped("pit_hut"):
        room(62, 70, 178, 183, 0, 3.0, "wall", s=[door(66)])                                # pit hut
    # (park round 2, interiors) the go-kart pit hut: the workbench with its pegboard, tyre stacks, a fuel drum, the
    # tool chest (loot)
    wloot("Garage", "crate", "N", 178, 63.4, "toolbox")
    wfurn("fu_workbench", "N", 178, 67.0, 2.0, 0.7, 1.8)
    for u in (68.6, 69.4):
        furn("fu_tyres", u, 182.3, 0.65, 0.65, 0.95)
    furn("fu_barrel", 62.7, 182.3, 0.65, 0.65, 0.95)
    wdeco("fu_poster", "W", 62, 180.5, 1.3, 0.6, 0.8)
    footprint(62, 178, 70, 183)
    label("GO-KARTS", 76, 147)
    # Kiddie land: a low fence, teacups, a little train, a hut.
    with grouped("kiddie_land"):
        with kinded("fence"):
            wall("u", 150, 122, 156, 0, 1.0, "teal", openings=[(139, 3.0, 0, 1.0)], t=0.15)
            wall("u", 174, 122, 156, 0, 1.0, "teal", openings=[(150, 3.0, 0, 1.0)], t=0.15)
            wall("v", 122, 150, 174, 0, 1.0, "teal", openings=[(162, 3.0, 0, 1.0)], t=0.15)
            wall("v", 156, 150, 174, 0, 1.0, "teal", t=0.15)
    with grouped("teacups"):
        with kinded("teacup_base"):
            octagon(132, 162, 6.0, 0, 0.3, "wood")
        for k in range(6):
            a = 2 * math.pi * k / 6
            pu, pv = 132 + 3.8 * math.cos(a), 162 + 3.8 * math.sin(a)
            box(pu - 1.1, 0.3, pv - 1.1, pu + 1.1, 1.3, pv + 1.1, "purple" if k % 2 else "yellow", kind="teacup")
    with grouped("kiddie_train"):
        for k in range(4):
            box(143 + k * 2.6, 0, 168, 145.2 + k * 2.6, 1.3, 169.6, "red", kind="kiddie_train")
    with grouped("kiddie_hut"):
        room(146, 154, 152, 158, 0, 3.0, "wall", s=[door(150)])
    # (park round 2, interiors) the ride operator's hut: the control desk, prize plush, spare stock (the loot spot)
    wloot("KiddieLand", "crate", "N", 152, 147.4, "stock_boxes")
    wfurn("fu_desk", "N", 152, 151.6, 1.4, 0.6, 1.1)
    furn("fu_chair", 151.6, 153.4, 0.45, 0.45, 0.95)
    wfurn("fu_plush", "W", 146, 155.8, 1.6, 0.45, 1.7)
    wfurn("fu_plush", "E", 154, 155.8, 1.6, 0.45, 1.7)
    wdeco("fu_poster", "N", 152, 149.4, 1.3, 0.6, 0.8)
    label("KIDDIE LAND", 139, 146)
    # The spinner.
    with grouped("spinner"):
        with kinded("spinner_base"):
            octagon(110, 72, 8.0, 0, 0.35, "concrete")
        box(108.8, 0.35, 70.8, 111.2, 4.5, 73.2, "steel", kind="spinner_hub")
        for k in range(6):
            a = 2 * math.pi * k / 6
            pu, pv = 110 + 6.5 * math.cos(a), 72 + 6.5 * math.sin(a)
            beam((110, 4.2, 72), (pu, 3.6, pv), 0.4, 0.4, kind="spinner_arm")
            box(pu - 1.0, 0.35, pv - 1.0, pu + 1.0, 1.6, pv + 1.0, "yellow", kind="spinner_car")
    label("SPINNER", 110, 84)
    # Mini golf: a low wall round a lawn, borders, a windmill, a castle, the club hut.
    with grouped("mini_golf"):
        for a, b, along, at in ((36, 82, "u", 262), (36, 82, "u", 292), (262, 292, "v", 36), (262, 292, "v", 82)):
            with kinded("garden_wall"):
                wall(along, at, a, b, 0, 0.5, "concrete", openings=[((a + b) / 2, 3.0, 0, 1)], t=0.3)
        paint(36, 262, 82, 292, "lawn")
        for u0, v0, u1 in ((40, 268, 56), (60, 266, 78), (42, 278, 60), (64, 276, 78)):
            with kinded("golf_border"):
                wall("u", v0, u0, u1, 0, 0.35, "wood", t=0.2)
        box(48, 0, 270, 52, 6.0, 274, "red", kind="windmill")
        beam((50, 6.0, 269.5), (50, 9.0, 269.5), 0.3, 6.0, "wood", solid=False, kind="windmill_blade")
        box(68, 0, 282, 74, 4.0, 288, "concrete", kind="castle")
        for u in (68, 72.5):
            box(u, 4.0, 282, u + 1.5, 5.0, 288, "concrete", kind="castle")
    with grouped("golf_hut"):
        room(37, 45, 284, 291, 0, 3.0, "wood", e=[door(287.5)])
    # (park round 2, interiors) the club hut: the counter facing the door, a putter rack, the ball stock (loot)
    furn("fu_counter", 41.6, 287.5, 2.4, 0.7, 1.0, -90.0)
    furn("fu_register", 41.6, 288.2, 0.4, 0.35, 0.3, -90.0, y=1.0, solid=False)
    wfurn("fu_golf_rack", "N", 284, 43.0, 1.6, 0.4, 1.3)
    wfurn("fu_golf_rack", "S", 291, 43.2, 1.4, 0.4, 1.3)
    wloot("MiniGolf", "crate", "W", 37, 285.4, "stock_boxes")
    wdeco("fu_poster", "W", 37, 288.6, 1.3, 0.6, 0.8)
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
            beam(pa, pb, 1.6, 0.6, "red", kind="coaster_track")
            in_station = 98 <= pa[0] <= 122 and 126 <= pa[2] <= 134
            if in_station:
                continue
            if pa[1] > 2.0:
                box(pa[0] - 0.3, 0, pa[2] - 0.3, pa[0] + 0.3, pa[1] - 0.3, pa[2] + 0.3, "steel", kind="coaster_post")
    label("COASTER", 108, 100, 1)
    # The station: the track runs through its north half; the platform is up a stair.
    with grouped("coaster_station"):
        _coaster_station()
    with grouped("lift_hill"):
        _lift_hill()


def _coaster_station():
    room(98, 122, 127, 143, 0, 3.75, "wall", w=[door(138)], e=[door(138)], s=[door(110)], roof=None)
    # (0.41.24, owner: "that roof is like disconnected, so you could see inside the building") The platform is half a
    # metre over the walls: close that slit (west, east, south up to the stairwell), and the one under its north edge.
    top = 4.5 - SLAB_T
    for u in (98, 122):
        wall("v", u, 133, 143, 3.75, top - 3.75, "wall")
    wall("u", 143, 98, 114, 3.75, top - 3.75, "wall")
    wall("u", 133.15, 98, 122, 3.65, top - 3.65, "wall")
    box(98, 3.65, 127, 122, 3.9, 133, "concrete", kind="floor")
    box(98, 4.5 - SLAB_T, 133, 122, 4.5, 143, "concrete", kind="platform")
    for v in (135.5, 138, 140.5):
        with kinded("queue_rail"):
            wall("u", v, 101, 118, 0, 1.0, "metal", openings=[(101.5 if v == 138 else 117.5, 2.4, 0, 1)], t=0.1)
    box(98, 8.5, 126.5, 122, 8.75, 143.5, "roof", kind="roof")
    for u in (98.3, 110, 121.7):
        for v in (126.8, 142.7):
            box(u - 0.2, 4.5 if v > 130 else 4.0, v - 0.2, u + 0.2, 8.5, v + 0.2, "steel", kind="post")
    with kinded("rail"):
        wall("u", 142.8, 98, 114, 4.5, 1.1, "metal", t=0.2)
    _station_rooms()
    # (0.40.82) a stair down to The Works' costume store, under the track bed
    holes.append((103.5, 130.2, 111.5, 132.8))
    with modeled("park_tunnel"):
        ramp((103.5, 0.0, 131.5), (111.5, TUNNEL_Y, 131.5), 2.6)
    for a, c, e, f in ((103.5, 111.5, 130.0, 130.2), (103.5, 111.5, 132.8, 133.0), (111.5, 111.7, 130.0, 133.0),
                       (103.3, 103.5, 130.0, 133.0)):
        box(a, WORKS_TOP + SLAB_T, e, c, -0.02, f, "concrete", kind="stair_lining")
    with kinded("rail"):
        wall("u", 130.1, 103.5, 111.5, 0, 1.1, "metal", t=0.2)
        wall("u", 132.9, 103.5, 111.5, 0, 1.1, "metal", t=0.2)
        wall("v", 111.6, 130.0, 133.0, 0, 1.1, "metal", t=0.2)
    stairwell(114.0, 143.0, [4.5, 0.0], {0: "N", 1: "S"})
    footprint(98, 127, 122, 143)
    label("COASTER STATION", 110, 122)


def _station_rooms():
    """(Park round 2, agent G) The coaster station. Ground floor: the queue maze (south) and, under the track bed, the
    maintenance bay (a bench, spare wheels, parts racks; the old gun store's cabinet: loot). Up on the platform: the
    operator's console and the dispatch case."""
    wloot("GunStore", "crate", "N", 127, 101.0, "gun_cabinet")
    wfurn("fu_workbench", "N", 127, 105.0, 2.4, 0.8, 1.8)
    wfurn("fu_pallet_rack", "N", 127, 113.0, 5.0, 0.9, 3.0)
    furn("fu_tyres", 119.5, 128.3, 0.65, 0.65, 0.95)
    furn("fu_tyres", 120.4, 128.3, 0.65, 0.65, 0.95)
    furn("fu_barrel", 121.2, 130.5, 0.65, 0.65, 0.95)
    furn("fu_crates", 99.0, 133.0, 1.2, 0.8, 1.1, -90.0)
    wloot("GunStore", "locker", "E", 122, 141.6, "arms_locker")
    for u in (104.0, 115.0):
        wdeco("fu_poster", "S", 143, u, 1.3, 0.7, 1.0)
    wdeco("fu_notice", "W", 98, 135.2, 1.3, 1.0, 0.7)
    furn("fu_console", 106.0, 142.27, 1.8, 0.8, 1.2, 0.0, y=4.5)
    add_loot("GunStore", "crate", 101.0, 4.5, 142.37, 0.0, look="hard_case")


def way_down(u0, u1, v0, v1, y, at, height, place, colour="steel"):
    """(0.40.93, owner: "the stairway loops are bad game design") A steel landing outside a stair's halfway door, its north
    edge on the stair's south wall, railed on the other three sides, with a ladder to the ground at u = `at` on the south."""
    box(u0, y - SLAB_T, v0, u1, y, v1, colour, kind="platform")
    with kinded("rail"):
        wall("u", v1 - 0.1, u0, u1, y, 1.1, colour, openings=[(at, 1.3, 0, 1.1)], t=0.2)
        wall("v", u0 + 0.1, v0 + 0.15, v1 - 0.2, y, 1.1, colour, t=0.2)
        wall("v", u1 - 0.1, v0 + 0.15, v1 - 0.2, y, 1.1, colour, t=0.2)
    box(at - 0.4, y - height, v1 - 0.12, at + 0.4, y - SLAB_T, v1, colour, kind="ladder_plate")
    ladder(at, y - height, v1 + 0.1, 0, height, place)


def _lift_hill():
    # The lift hill: a service stair up to the crest platform.
    stairwell(48.0, 46.0, [21.0, 17.5, 14.0, 10.5, 7.0, 3.5, 0.0], {0: "E", 3: "S", 6: "W"}, colour="steel")
    # halfway: a catwalk under the climbing track, for greasing the chain, and a ladder off its end
    way_down(49.5, 56.2, 60.0, 80.0, 10.5, 50.6, 10.5, "LiftHill")
    # (map design, 2026-12-25: the crest was a dead end) and from its end the chain crew's own stair, up beside the track to
    # the crest: the second way up and the second way out
    ramp((53.45, 10.5, 77.0), (57.45, 21.0, 61.0), 2.6, "steel")
    for off in (-1.25, 1.25):
        beam((53.45 + off, 11.0, 77.0 + off * 0.25), (57.45 + off, 21.5, 61.0 + off * 0.25), 0.1, 1.0, "steel", kind="stair_side")
    box(56, 21.0 - SLAB_T, 58, 58.9, 21.0, 60.6, "steel", kind="platform")
    obox(57.6, 21.0 - SLAB_T / 2, 60.42, 2.6, SLAB_T, 1.2, math.degrees(math.atan2(4.0, -16.0)), "steel", kind="platform")   # (square to the stair)
    with kinded("rail"):
        wall("v", 56.1, 60.0, 60.6, 21.0, 1.1, "steel", t=0.2)
    for v in (66.0, 72.0):
        box(53.4, 0, v - 0.15, 53.7, 10.5 - SLAB_T, v + 0.15, "steel", kind="post")
    box(56, 21.0 - SLAB_T, 44, 64, 21.0, 58, "steel", kind="platform")
    with kinded("rail"):
        wall("u", 44.2, 56, 64, 21.0, 1.1, "steel", t=0.2)
        wall("v", 63.8, 44, 58, 21.0, 1.1, "steel", t=0.2)
    x, z = G(60, 50)
    perches.append((x, 21.0, z, 1, 1, G(44.0, 47.5)))
    label("LIFT HILL", 52, 40)
    add_loot("LiftHill", "crate", 63.37, 21.0, 47.0, 90.0, look="hard_case")


TOWER_DECKS = [0.0, 10.5, 21.0, 31.5, 42.0]


def _tower_core(u0, v0):
    """The Drop Tower's core, 8 x 14 m (the map design pass, Tavish 2026-12-24: "all the fights on there happen on the
    stairwell and there's not much cover"). Only two of the four stages climb in here: the ground to the winch deck and the
    balcony to the ride controls, three flights each, from the deck's south side to the next one's north. The other two
    climb outside (`_tower_outside_stair`), so what was stairs is now two rooms, open to their deck on two sides: the winch
    hall at 10.5 and the control room at 31.5. Below the ground one flight goes on down to The Works' winch room."""
    u1, v1, b = u0 + 8.0, v0 + 14.0, TUNNEL_Y
    um = u0 + 4.0
    a, c = u0 + 1.9, u0 + 6.1                     # the two lanes
    north, south = v0 + 3.0, v1 - 3.0
    doors = {"N": [], "S": [], "W": [], "E": []}
    base = b - SLAB_T
    top = 42.0 + 3.2

    def opening(side, at, y, w=DOOR_W, lo=0.0, hi=DOOR_H):
        doors[side].append((at, w, y + lo - base, y + hi - base))
    with kinded("landing"):
        slab(u0, u1, v0, v1, b, "concrete")
        slab(u0, u1, v0, v1, 0.0, "concrete", cut=[(u0, u0 + 4.2, north, south)])
        slab(u0, u1, v0, v1, 21.0, "concrete")
        slab(u0, u1, v0, v1, 35.25, "concrete")                # (the control room's ceiling)
        slab(u0, u1, v0, v1, 42.0, "concrete")
    ramp((a, 0.0, north), (a, b, south), 3.8)
    opening("W", v0 + 1.5, b)
    opening("E", v1 - 1.5, b)
    opening("W", v0 + 1.5, 0.0)
    opening("E", v1 - 1.5, 0.0)
    box(u0 + 3.8, base, north, u0 + 4.2, 0.0, south, "steel", kind="stair_core")
    for y in (0.0, 21.0):
        ya, yb, yc = y + 3.5, y + 7.0, y + 10.5
        with kinded("landing"):
            slab(u0, u1, v0, north, ya, "concrete")
            slab(u0, u1, south, v1, yb, "concrete")
            slab(u0, u1, v0, v1, yc, "concrete", cut=[(u0, u0 + 4.2, north, south)])
        ramp((a, ya, north), (a, y, south), 3.8)
        ramp((c, yb, south), (c, ya, north), 3.8)
        ramp((a, yc, north), (a, yb, south), 3.8)
        box(u0 + 3.8, y, north, u0 + 4.2, yc + 1.1, south, "steel", kind="stair_core")
        box(u0 + WALL_T / 2, yc, south, u0 + 4.2, yc + 1.1, south + 0.2, "metal", kind="stair_rail")
        opening("N", um + 2.0, ya, *((2.4, 1.0, 2.3) if y == 0.0 else (2.6, 0.0, DOOR_H)))   # (a look out; out to the seats)
        opening("S", um - 2.0, yb, 2.4, 1.0, 2.3)
        opening("E", v0 + 7.0, yb, 3.0, 0.4, 1.7)
        # the room it comes up in
        opening("N", um, yc, 7.4, -SLAB_T, 2.8)
        opening("S", um + 1.0, yc, 4.0, 0.0, 2.8)
    # the winch hall: the big winch by the east wall, its cable going up; the control room: glass (gone) on two sides
    opening("E", v0 + 4.3, 10.5, 2.4, 1.0, 2.3)
    opening("E", v0 + 7.0, 31.5, 7.0, 1.0, 2.5)
    opening("W", v0 + 7.0, 31.5, 5.0, 1.0, 2.5)
    # the balcony's stair door, and the ways under the flights
    opening("S", um, 21.0, 7.4, -SLAB_T, 2.8)
    opening("N", um + 2.0, 21.0)
    # the top: in on both sides, a screen between them (Volt's hiding spot is behind it, on the north side)
    opening("N", u0 + 2.0, 42.0)
    opening("S", u0 + 2.0, 42.0)
    _room(u0, u1, v0, v1, base, top + SLAB_T)
    wall("u", v0 + 7.5, u0, u1 - 3.0, 42.0, 3.2, "steel")
    wall("u", v0, u0, u1, base, top - base, "steel", doors["N"])
    wall("u", v1, u0, u1, base, top - base, "steel", doors["S"])
    wall("v", u0, v0, v1, base, top - base, "steel", doors["W"])
    wall("v", u1, v0, v1, base, top - base, "steel", doors["E"])
    slab(u0, u1, v0, v1, top + SLAB_T, "roof")


STAIR_V = (74.2, 89.8)      # the outside stairs run between these, along the decks


def _tower_outside_stair(side, y, foot):
    """One stage of the Drop Tower's stairs outside the decks: two flights along `side` ("E" / "W") with a step of landing
    half way, solid sides to duck behind, and a landing at each end as wide as its way in (the AI needs all 2.4 m). `foot` "S" or "N": the end it starts from at height y."""
    cu, e = (189.8, 1) if side == "E" else (170.4, -1)
    v0, v1 = STAIR_V
    mid, half = (v0 + v1) / 2, y + 5.25
    near, far, d = (v1, v0, -1) if foot == "S" else (v0, v1, 1)
    top = y + 10.5
    ramp((cu, y, near), (cu, half, mid - 0.6 * d), 2.8, "steel")
    ramp((cu, half, mid + 0.6 * d), (cu, top, far), 2.8, "steel")
    inner, outer = cu - 1.4 * e, cu + 1.4 * e
    with kinded("platform"):
        box(inner, half - SLAB_T, mid - 0.6, outer, half, mid + 0.6, "steel")
        for end, h, dd in ((near, y, -d), (far, top, d)):
            edge = 180.0 + e * (8.0 if h == 42.0 else 7.6)
            box(edge, h - SLAB_T, end, outer, h, end + dd * 2.6, "steel")
    for at in (inner + 0.05 * e, outer - 0.05 * e):
        for (ya, va), (yb, vb) in (((y, near), (half, mid - 0.6 * d)), ((half, mid - 0.6 * d), (half, mid + 0.6 * d)), ((half, mid + 0.6 * d), (top, far))):
            beam((at, ya + 0.5, va), (at, yb + 0.5, vb), 0.1, 1.0, "steel", kind="stair_side")
    with kinded("rail"):
        for end, h, dd in ((near, y, -d), (far, top, d)):
            edge = 180.0 + e * (8.0 if h == 42.0 else 7.6)
            wall("v", outer - 0.1 * e, min(end, end + dd * 2.6), max(end, end + dd * 2.6), h, 1.1, "steel", t=0.2)
            wall("u", end + dd * 2.55, min(edge, outer), max(edge, outer), h, 1.1, "steel", t=0.1)
            wall("u", end + dd * 0.05, min(edge, inner), max(edge, inner), h, 1.1, "steel", t=0.1)
    if side == "E":
        for v in (near + d * -1.4, mid):
            box(outer - 0.45 * e, 0.0, v - 0.15, outer - 0.15 * e, (y if v != mid else half) - SLAB_T, v + 0.15, "steel", kind="post")


def _tower_catwalk():
    """The second way onto the winch deck: a service stair on the west side, by the coaster's track, and a catwalk off it."""
    cu = 167.4
    ramp((cu, 0.0, 98.4), (cu, 5.25, 90.4), 2.8, "steel")
    ramp((cu, 5.25, 88.4), (cu, 10.5, 80.4), 2.8, "steel")
    with kinded("platform"):
        box(cu - 1.4, 5.25 - SLAB_T, 88.4, cu + 1.4, 5.25, 90.4, "steel")
        box(cu - 1.4, 10.5 - SLAB_T, 77.6, 172.4, 10.5, 80.4, "steel")
    for at in (cu - 1.35, cu + 1.35):
        for (ya, va), (yb, vb) in (((0.0, 98.4), (5.25, 90.4)), ((5.25, 90.4), (5.25, 88.4)), ((5.25, 88.4), (10.5, 80.4))):
            beam((at, ya + 0.5, va), (at, yb + 0.5, vb), 0.1, 1.0, "steel", kind="stair_side")
    with kinded("rail"):
        wall("v", cu - 1.3, 77.6, 80.4, 10.5, 1.1, "steel", t=0.2)
        wall("u", 77.7, cu - 1.4, 172.4, 10.5, 1.1, "steel", t=0.2)
        wall("u", 80.3, cu + 1.4, 172.4, 10.5, 1.1, "steel", t=0.2)
    for v, h in ((89.4, 5.25), (79.0, 10.5)):
        box(cu - 1.35, 0.0, v - 0.15, cu - 1.05, h - SLAB_T, v + 0.15, "steel", kind="post")
        box(cu + 1.05, 0.0, v - 0.15, cu + 1.35, h - SLAB_T, v + 0.15, "steel", kind="post")


def drop_tower():
    """The Drop Tower (45 m, the tallest point, Volt's): four open decks (10.5 the winch deck, 21 the balcony, 31.5 the ride
    controls, 42 the top) round a core. Up: inside, then outside on the east, inside, outside on the west, so each stage
    starts across its deck from where the last one ended; a ladder outside from deck to deck; the catwalk to the winch deck.
    The seats are stuck at 24.5: walk round them, and drop to the balcony."""
    holes.append((176.0, 75.0, 184.0, 89.0))
    with grouped("stairwell"):
        _tower_core(176.0, 75.0)
    with grouped("tower_stair"):
        _tower_outside_stair("E", 10.5, "S")
        _tower_outside_stair("W", 31.5, "N")
        _tower_catwalk()
    # the decks' ways out to them: (centre, width) in the east and west rails
    gates = {10.5: {1: (91.15, 2.4), -1: (79.0, 2.4)}, 21.0: {1: (72.85, 2.4)}, 31.5: {-1: (72.85, 2.4)}, 42.0: {-1: (91.15, 2.4)}}
    # each deck's hatch (u0, v0, u1, v1), its ladder up from the deck below against a steel plate
    west, east = (172.65, 81.0, 173.7, 82.3), (186.3, 84.5, 187.35, 85.8)
    for k, y in enumerate(TOWER_DECKS[1:]):
        hu0, hv0, hu1, hv1 = west if k % 2 == 0 else east
        du0, du1, dv0, dv1 = (172.0, 188.0, 71.0, 93.0) if y == 42.0 else (172.4, 187.6, 71.5, 92.5)
        with kinded("deck"):
            slab(du0, du1, dv0, dv1, y, "steel", [(176, 184, 75, 89), (hu0, hu1, hv0, hv1)])
        with kinded("rail"):
            inset = 0.2 if y == 42.0 else 0.1
            for at in (dv0 + inset, dv1 - inset):
                wall("u", at, du0, du1, y, 1.1, "steel", t=0.2)
            for at, e in ((du0 + inset, -1), (du1 - inset, 1)):
                gate = gates[y].get(e)
                wall("v", at, dv0, dv1, y, 1.1, "steel", openings=[(gate[0], gate[1], 0, 1.1)] if gate else (), t=0.2)
            inner = hu1 + 0.05 if k % 2 == 0 else hu0 - 0.05
            wall("v", inner, hv0, hv1 + 0.1, y, 1.1, "steel", t=0.1)
            wall("u", hv1 + 0.05, hu0, hu1, y, 1.1, "steel", t=0.1)
        below, mid = TOWER_DECKS[k], (hu0 + hu1) / 2
        box(mid - 0.4, below, hv0 - 0.12, mid + 0.4, y - SLAB_T, hv0, "steel", kind="ladder_plate")
        ladder(mid, below, hv0 + 0.1, 0, y - below, "DropTower", hook=False)
    box(172, 46.2, 71, 188, 46.5, 93, "red", solid=False, kind="drop_hat")                     # the hat
    for u0, v0, u1, v1 in ((179.8, 71.1, 180.2, 71.5), (179.8, 92.5, 180.2, 92.9), (171.9, 81.8, 172.3, 82.2),
                           (187.7, 81.8, 188.1, 82.2)):
        box(u0, 0, v0, u1, 41.7, v1, "steel", kind="guide_rail")
    # what stands on the decks: cover, and why they're there
    # 10.5, the winches
    box(177.2, 10.5, 90.8, 180.4, 11.9, 92.2, "red", kind="works_drum")
    box(174.6, 10.5, 71.8, 176.8, 11.8, 72.5, "teal", kind="works_engine")
    box(182.2, 10.5, 80.4, 183.8, 12.7, 84.2, "red", kind="works_drum")                 # (in the hall)
    box(186.4, 10.5, 76.0, 187.3, 11.8, 78.4, "teal", kind="works_engine")
    # 21, the balcony, where the queue waited: benches between half walls
    for u0, u1, v in ((172.6, 173.8, 76.4), (172.6, 173.8, 87.6), (186.2, 187.4, 81.6), (186.2, 187.4, 90.4)):
        box(u0, 21.0, v - 0.15, u1, 22.2, v + 0.15, "teal", kind="lounge_wall")
    furn("fu_bench", 173.1, 78.6, 1.8, 0.6, 0.9, -90.0, y=21.0)
    furn("fu_bench", 173.1, 85.4, 1.8, 0.6, 0.9, -90.0, y=21.0)
    box(172.7, 21.0, 73.6, 173.9, 22.2, 74.8, "wood", kind="crate")
    box(172.7, 21.0, 89.4, 173.9, 22.2, 90.6, "wood", kind="crate")
    # 31.5, the ride controls
    box(181.6, 31.5, 91.5, 184.4, 33.4, 92.2, "metal", kind="works_switchgear")
    box(174.6, 31.5, 71.8, 176.8, 32.8, 72.5, "metal", kind="works_switchgear")
    box(172.7, 31.5, 85.6, 173.4, 33.4, 88.0, "metal", kind="works_switchgear")
    box(186.6, 31.5, 76.4, 187.3, 33.4, 78.8, "metal", kind="works_switchgear")
    furn("fu_console", 183.4, 82.0, 2.4, 0.8, 1.0, 90.0, y=31.5)
    # 42, the masts' feet and Volt's supplies
    box(172.6, 42.0, 77.4, 173.8, 43.2, 78.6, "wood", kind="crate")
    box(186.2, 42.0, 87.4, 187.4, 43.2, 88.6, "wood", kind="crate")
    box(181.8, 42.0, 90.6, 183.0, 43.2, 91.8, "wood", kind="crate")
    x, z = G(180, 91)
    perches.append((x, 42.0, z, 0, 1, G(180.0, 98.0)))
    # (0.40.21, owner 2026-12-13: Volt stays on the tower and patrols it) his spots up here: lookouts round the deck's
    # edge, one inside the stair core at the top (where he hides for a bit) and the mid balcony.
    for u, v, fu, fv in ((180, 72.4, 0, -1), (180, 91.6, 0, 1), (173.4, 82, -1, 0), (186.6, 82, 1, 0),
                         (173.6, 72.6, -1, -1), (186.4, 72.6, 1, -1), (173.6, 91.4, -1, 1), (186.4, 91.4, 1, 1)):
        volt_spots.append((*G(u, v), 42.0, fu, fv, "look"))
    volt_spots.append((*G(179.0, 77.0), 42.0, 0, 1, "hide"))
    volt_spots.append((*G(186.2, 77.5), 21.0, 1, 0, "low"))
    # (park round 2, agent G) the top deck's stash: off the stair's landing and Volt's corner lookouts, backs to the
    # rails, facing in.
    add_loot("Bunker", "crate", 187.3, 42.0, 77.0, 90.0, look="cargo_crate")
    add_loot("Bunker", "safe", 182.0, 42.0, 92.3, 0.0, look="safe")
    add_loot("Bunker", "locker", 172.6, 42.0, 86.0, -90.0, look="arms_locker")
    add_loot("DropTower", "crate", 187.0, 21.0, 80.0, 90.0, look="hard_case")
    # the seats, stuck at 24.5: a walkway behind them all the way round, and a gangway to it from the stairs' turn
    with kinded("seat_deck"):
        slab(170.7, 189.3, 70.0, 94.0, 24.5, "yellow", [(172.4, 186.9, 72.5, 91.5)])       # (narrow on the west, past the ladder)
        box(180.4, 24.5 - SLAB_T, 72.5, 183.4, 24.5, 74.85, "yellow")
    with kinded("seat_ring"):
        for u0, v0, u1, v1 in ((170.7, 70.0, 189.3, 70.15), (170.7, 93.85, 189.3, 94.0), (170.7, 70.15, 170.85, 93.85),
                               (189.15, 70.15, 189.3, 93.85)):
            box(u0, 24.5, v0, u1, 25.6, v1, "yellow")
    with kinded("drop_base"):
        wall("u", 70, 170, 190, 0, 1.0, "red", openings=[(180, 3.0, 0, 1)], t=0.3)   # base wall
        wall("u", 94, 170, 190, 0, 1.0, "red", openings=[(180, 3.0, 0, 1)], t=0.3)
        wall("v", 170, 70, 94, 0, 1.0, "red", t=0.3)
        wall("v", 190, 70, 94, 0, 1.0, "red", openings=[(88, 3.0, 0, 1)], t=0.3)
    add_loot("Bunker", "crate", 172.0, 0, 70.6, 180.0, look="cargo_crate")         # (back to the base wall)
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
                 (cu + r * math.cos(a1), cy + r * math.sin(a1), cv + dv), 0.4, 0.4, kind="wheel_rim")
    for k in range(8):
        a = 2 * math.pi * k / 8
        beam((cu, cy, cv), (cu + r * math.cos(a), cy + r * math.sin(a), cv), 0.3, 0.3, solid=False, kind="wheel_spoke")
    for k in range(12):
        a = 2 * math.pi * (k + 0.5) / 12
        gu, gy = cu + r * math.cos(a), cy + r * math.sin(a)
        box(gu - 1.1, gy - 2.6, cv - 1.1, gu + 1.1, gy - 0.4, cv + 1.1, "teal" if k % 2 else "yellow", kind="gondola")
    box(cu - 1, cy - 1, cv - 3.5, cu + 1, cy + 1, cv + 3.5, "steel", kind="wheel_axle")         # axle
    for dv in (-3.2, 3.2):
        beam((cu - 9, 0, cv + dv * 2.2), (cu, cy, cv + dv), 0.7, 0.7, kind="wheel_leg")
        beam((cu + 9, 0, cv + dv * 2.2), (cu, cy, cv + dv), 0.7, 0.7, kind="wheel_leg")
    box(258, 0, 164, 278, 0.6, 172, "wood", kind="platform")                                   # loading deck
    ramp((262, 0, 175), (262, 0.6, 172), 3.0, "wood")
    with grouped("wheel_hut"):
        room(284, 306, 184, 192, 0, 3.4, "wall", n=[door(290), window(300, 3.0)], w=[door(188)])
    # (park round 2, agent G) The wheel's operator hut: the control desk under the north window (it looks out at the
    # wheel), lockers and a filing cabinet on the south wall, a desk and a cooler.
    wfurn("fu_console", "N", 184, 300.0, 2.6, 0.8, 1.0)
    furn("fu_chair", 300.0, 186.2, 0.5, 0.5, 1.0, 0.0)
    wloot("SkyWheel", "locker", "S", 192, 286.6, "locker")
    wfurn("fu_lockers", "S", 192, 288.8, 2.4, 0.5, 2.0)
    wloot("Offices", "crate", "S", 192, 304.6, "filing")
    desk_chair("E", 306, 187.6)
    wfurn("fu_water_cooler", "S", 192, 296.0, 0.4, 0.4, 1.4)
    wdeco("fu_notice", "S", 192, 300.5, 1.3, 1.0, 0.7)
    wdeco("fu_clock", "W", 284, 190.6, 2.3, 0.4, 0.4)
    footprint(284, 184, 306, 192)
    label("SKY WHEEL", 268, 196, 1)
    with grouped("wheel_tower"):
        stairwell(288.0, 161.0, [24.0, 20.0, 16.0, 12.0, 8.0, 4.0, 0.0], {0: "N", 3: "S", 6: "W"}, colour="steel")
        way_down(290.5, 296.0, 175.0, 178.0, 12.0, 291.5, 12.0, "SkyWheel")
        box(286, 24.0 - SLAB_T, 155, 298, 24.0, 161, "steel", kind="platform")
        with kinded("rail"):
            wall("u", 155.2, 286, 298, 24.0, 1.1, "steel", t=0.2)
            wall("v", 286.2, 155, 161, 24.0, 1.1, "steel", t=0.2)
            wall("v", 297.8, 155, 161, 24.0, 1.1, "steel", t=0.2)
    x, z = G(292, 157)
    perches.append((x, 24.0, z, -1, 0, G(284.0, 162.5)))
    add_loot("SkyWheel", "crate", 297.3, 24.0, 159.5, 90.0, look="hard_case")


def stunt_arena():
    """The stunt show arena: stands both sides, gateways at the ends, a jump ramp and wrecked cars."""
    with grouped("stunt_arena"):
        _stunt_arena()


def _stunt_arena():
    u0, u1, v0, v1 = 222.0, 258.0, 108.5, 132.5
    cv = (v0 + v1) / 2
    for side, sign in ((v0, 1), (v1, -1)):
        for k in range(3):
            a, b = side + sign * (6 - 2 * k), side + sign * (6 - 2 * (k + 1))
            box(u0 + 2, 0, a, u1 - 2, 1.0 * (k + 1), b, "concrete", kind="stands")
        wall("u", side, u0, u1, 0, 4.5, "wall")
    wall("v", u0, v0, v1, 0, 4.5, "wall", openings=[gateway(cv, 5.0)])
    wall("v", u1, v0, v1, 0, 4.5, "wall", openings=[gateway(cv, 5.0)])
    with kinded("jump_ramp"):
        ramp((u0 + 10, 0, cv), (u0 + 14, 1.4, cv), 4.0, "wood")
    box(u0 + 14, 0, cv - 2, u0 + 15, 1.4, cv + 2, "wood", kind="jump_ramp")
    for u, v in ((u0 + 22, cv - 4), (u0 + 28, cv + 4), (u0 + 32, cv - 5)):
        box(u - 1.2, 0, v - 0.8, u + 1.2, 1.2, v + 0.8, "car_a", kind="wreck")
    add_loot("Arena", "crate", u0 + 4, 0, v0 + 6.4, 180.0, look="cargo_crate")    # (backs to the stands' fronts)
    add_loot("Arena", "crate", u1 - 4, 0, v1 - 6.4, 0.0, look="cargo_crate")
    footprint(u0, v0, u1, v1)
    label("STUNT ARENA", 240, 104)


def backlot():
    """The Backlot (staff yard): fence and gates, the control room with the monorail's power switch (the Raiders'
    base), the float warehouse, the workshop, the staff offices, yard trucks."""
    with grouped("fence"), kinded("fence"):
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
    with grouped("control_room"):
        grid_building(252, 38, 2.0, rows, 0, 4.0, "wall", doors, win_every=2, win_phase=1, windows_on=("S", "W", "E"))
        for u in range(268, 284, 3):
            box(u, 0, 38.6, u + 2, 1.1, 39.6, "metal", kind="desk")                     # control desks
        box(256, 0, 38.6, 262, 2.0, 39.4, "metal", kind="panel")                           # the power panel
    x, z = G(259, 39.75)     # (on the panel's face: the switch box is 0.7 deep, the panel's face is at v 39.4)
    switches.append(("MonorailPower", "monorail", "Turn on the monorail's power", x, 1.1, z, 20.0))
    label("CONTROL ROOM", 268, 36)
    _control_rooms()
    footprint(252, 38, 284, 62)
    # The float warehouse: parade floats inside, a roof ladder.
    with grouped("warehouse"):
        room(290, 324, 36, 62, 0, 9.0, "wall", s=[gateway(300, 6.0, 5.0), door(318)], w=[door(48)],
             n=[window(298, 3.0, 4.0, 6.0), window(316, 3.0, 4.0, 6.0)])
        for u, v, col in ((294, 40, "yellow"), (306, 42, "purple"), (296, 52, "teal"), (312, 52, "red")):
            with grouped("float"):
                box(u, 0, v, u + 8, 4.0, v + 5, col, kind="float")
                box(u + 2, 4.0, v + 1, u + 6, 6.5, v + 4, col, kind="float_top")
        for a, b, along, at, gap in ((290, 324, "u", 36.15, ()), (290, 324, "u", 61.85, ()), (36, 62, "v", 290.15, ()),
                                     (36, 62, "v", 323.85, [(48, 3.0, 0, 2)])):
            with kinded("parapet"):
                wall(along, at, a, b, 9.25, 1.8, "wall", openings=gap, t=0.3)     # roof parapet, open at the ladder
    # (park round 2, agent G) racking along the east wall and between the north windows, crate stacks, the stock.
    wfurn("fu_pallet_rack", "E", 324, 41.5, 6.0, 1.1, 4.0)
    wfurn("fu_pallet_rack", "E", 324, 55.5, 6.0, 1.1, 4.0)
    wfurn("fu_pallet_rack", "N", 36, 307.0, 6.0, 1.1, 4.0)
    wfurn("fu_crates", "W", 290, 40.0, 1.2, 0.8, 1.3)
    wfurn("fu_crates", "W", 290, 56.0, 1.2, 0.8, 1.3)
    wfurn("fu_barrel", "S", 62, 309.5, 0.65, 0.65, 0.95)
    wfurn("fu_barrel", "S", 62, 310.4, 0.65, 0.65, 0.95)
    wloot("Warehouse", "crate", "N", 36, 311.4, "stock_boxes")
    wloot("Warehouse", "crate", "S", 62, 292.0, "cargo_crate")
    wdeco("fu_notice", "W", 290, 44.5, 1.4, 1.0, 0.8)
    ladder(324.45, 0, 48, 90, 9.25, "Roof")
    footprint(290, 36, 324, 62)
    label("FLOAT WAREHOUSE", 307, 30)
    # The workshop.
    with grouped("workshop"):
        room(250, 278, 72, 104, 0, 7.0, "wall", n=[gateway(264, 6.0, 5.0)], e=[door(96)], s=[door(256)],
             w=[window(80, 2.0, 1.5, 3.0), window(92, 2.0, 1.5, 3.0)])
        for u, v in ((254, 76), (254, 86), (254, 96)):
            box(u, 0, v, u + 6, 1.0, v + 2, "metal", kind="workbench")
        box(266, 0, 88, 274, 3.0, 98, "yellow", kind="machine")
    # (park round 2, agent G) stools at the benches, benches and a tool chest on the east wall, tyres, drums, a
    # rack of parts; the Raiders' guns in a case by the south wall.
    for v in (79.0, 89.0, 99.0):
        furn("fu_stool", 257.0, v, 0.42, 0.42, 0.75)
    wfurn("fu_workbench", "E", 278, 80.0, 2.4, 0.8, 1.8)
    wfurn("fu_workbench", "E", 278, 84.0, 2.4, 0.8, 1.8)
    wloot("Workshop", "crate", "E", 278, 75.2, "toolbox")
    wloot("Workshop", "locker", "W", 250, 101.6, "locker")
    wfurn("fu_shelf", "W", 250, 86.0, 2.0, 0.5, 2.2)
    wfurn("fu_pallet_rack", "E", 278, 90.5, 4.8, 1.0, 3.2)
    wfurn("fu_sheeted", "S", 104, 266.0, 2.4, 1.6, 1.3)                      # a ride car under a dust sheet
    for u in (262.0, 262.8):
        furn("fu_tyres", u, 102.9, 0.65, 0.65, 0.95)
    furn("fu_barrel", 252.0, 73.0, 0.65, 0.65, 0.95)
    furn("fu_barrel", 252.0, 73.8, 0.65, 0.65, 0.95)
    wloot("Raiders", "crate", "S", 104, 270.0, "weapon_case", table="raider")
    wfurn("fu_crates", "S", 104, 273.0, 1.2, 0.8, 1.3)
    wfurn("fu_sandbags", "S", 104, 252.4, 2.0, 0.7, 1.0)
    for v in (78.0, 90.0):
        wdeco("fu_poster", "W", 250, v, 1.6, 0.6, 0.8)
    wdeco("fu_clock", "E", 278, 90.0, 2.6, 0.4, 0.4)
    footprint(250, 72, 278, 104)
    label("WORKSHOP", 264, 110)
    # The staff offices: two storeys round a stairwell, a corridor (h) between the rooms.
    with grouped("staff_offices"):
        _staff_offices()
    # Yard trucks, crates, the staff car park east of the fence.
    for u, v in ((300, 66), (316, 70)):
        with grouped("truck"):
            box(u - 4, 0, v - 1.3, u + 4, 3.2, v + 1.3, "car_b", kind="truck")
    for u, v in ((286, 66), (248, 40), (248, 100), (326, 44)):
        crate_stack(u, v, 2)
    for u, v in ((338, 40), (346, 40), (338, 60), (346, 60), (354, 80)):
        car(u, v, "v", "car_a")
    for v in (92, 102):
        with grouped("shed"):
            box(334, 0, v, 344, 2.0, v + 3.0, "wood", kind="shed")
    spawn(230, 26)
    spawn(106, 22)
    spawn(6, 27)


def _staff_offices():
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
    with kinded("parapet"):
        wall("u", 100, 286, 324, 8.0, 1.8, "wall")         # roof parapet (high: the roof sees over the fence)
        wall("v", 324, 74, 100, 8.0, 1.8, "wall")
        wall("u", 74, 294, 324, 8.0, 1.8, "wall")
        wall("v", 286, 88, 100, 8.0, 1.8, "wall")
    _office_rooms()
    footprint(286, 74, 324, 100)
    label("STAFF OFFICES", 305, 104)


def _control_rooms():
    """(Park round 2, agent G) The control room building, the Raiders' base: (a) the power room round the monorail
    switch panel, (b) the ride-control room (its desks along the north wall) with banks of monitors, (c) the corridor
    with a sandbag barricade, (d) the Raiders' bunk room (cots, the arms locker, ammo), (e) the break room, (f) the
    locker room, (g) the security office."""
    # (a) u 252-264, v 38-46: cots under the west windows, ammo stacked by the panel, a filing cabinet.
    for v in (41.0, 44.6):
        furn("fu_cot", 253.2, v, 0.8, 1.9, 0.6, -90.0)
    wfurn("fu_crates", "N", 38, 263.0, 1.2, 0.8, 1.3)
    wfurn("fu_filing", "E", 264, 44.5, 0.5, 0.6, 1.3)
    wdeco("fu_notice", "E", 264, 41.5, 1.3, 1.0, 0.8)
    # (b) u 264-284: chairs at the desks, monitors on the wall over them, the safe and a water cooler.
    for u in range(268, 281, 3):
        furn("fu_chair", u + 1.0, 40.4, 0.5, 0.5, 1.0, 0.0)
    for u in (270.0, 274.5, 279.0):
        wdeco("fu_tv", "N", 38, u, 1.8, 1.2, 0.7)
    wloot("Checkpoint", "safe", "E", 284, 43.0, "safe")
    wfurn("fu_water_cooler", "S", 46, 266.0, 0.4, 0.4, 1.4)
    wfurn("fu_console", "S", 46, 279.0, 2.0, 0.8, 1.0)
    # (c) the corridor: a sandbag wall inside the east door, notices.
    wfurn("fu_sandbags", "N", 46, 280.0, 2.4, 0.7, 1.0)
    wdeco("fu_notice", "S", 50, 261.0, 1.3, 1.0, 0.8)
    # (d) u 252-260, v 50-62: the Raiders' bunks, the arms locker, ammo, their gun case.
    for v in (53.6, 57.6):
        furn("fu_cot", 253.2, v, 0.8, 1.9, 0.6, -90.0)
    furn("fu_cot", 258.9, 60.8, 0.8, 1.9, 0.6, 90.0)
    wloot("Checkpoint", "locker", "E", 260, 55.0, "arms_locker")
    wfurn("fu_crates", "E", 260, 52.0, 1.2, 0.8, 1.3)
    wloot("Raiders", "crate", "S", 62, 254.8, "weapon_case", table="raider")
    # (e) u 260-268: the break room.
    furn("fu_table_set", 264.0, 56.5, 1.6, 1.6, 0.8)
    wfurn("fu_fridge", "E", 268, 52.2, 0.8, 0.7, 1.8)
    wfurn("fu_counter", "E", 268, 54.2, 1.2, 0.6, 0.95)
    wfurn("fu_sofa", "S", 62, 264.0, 1.8, 0.8, 0.9)
    wdeco("fu_clock", "W", 260, 56.5, 2.3, 0.4, 0.4)
    # (f) u 268-276: the locker room (its outside door south at u 269).
    wfurn("fu_lockers", "W", 268, 54.5, 4.0, 0.5, 2.0)
    wfurn("fu_lockers", "E", 276, 56.0, 4.0, 0.5, 2.0)
    furn("fu_bench", 272.0, 56.0, 3.0, 0.4, 0.45, 90.0)
    wdeco("fu_mirror", "S", 62, 273.5, 1.1, 0.8, 0.9)
    # (g) u 276-284: the security office.
    desk_chair("W", 276, 57.0)
    wloot("Raiders", "locker", "E", 284, 55.0, "gun_cabinet")
    wloot("Offices", "crate", "W", 276, 60.6, "filing")
    wfurn("fu_filing", "W", 276, 59.9, 0.5, 0.6, 1.3)
    wdeco("fu_tv", "W", 276, 54.0, 1.6, 1.0, 0.6)


def _office_rooms():
    """(Park round 2, agent G) The staff offices furnished. Ground: (a) the reception, (b, c) offices, (d) the
    records room, (e) the break room, (f) the locker room, (g) the store. Upstairs: (a) the meeting room, (b, c)
    offices, (d) the Raiders' lieutenant (a cot, the safe, a gun case), (e) the copy room, (f) the records, (g) the
    first-aid store. Doors: b/c/d south at u 299/309/319 (v 84), e/f/g north at u 301/309/319 (v 88); windows every
    other 2 m cell on the outside walls (tall things stand between them)."""
    for y in (0.0, 4.0):
        for u0 in (294, 304):                       # b and c: two desks under the north windows
            for du in ((4.0, 7.2) if u0 == 294 else (2.6, 7.0)):     # (b: clear of the stair door at v 75.5)
                desk_chair("N", 74, u0 + du, y, 1.4, monitor=False)
            wfurn("fu_bookcase", "S", 84, u0 + 2.0, 1.2, 0.4, 1.8, y=y)
            wdeco("fu_clock", "S", 84, u0 + 8.5, y + 2.4, 0.4, 0.4)
            wfurn("fu_plant", "W" if u0 == 294 else "E", u0 if u0 == 294 else u0 + 10, 82.5, 0.6, 0.6, 1.2, y=y)
            desk_chair("W", u0, 78.0, y, 1.4)                                       # a desk on each side wall
            desk_chair("E", u0 + 10, 78.0, y, 1.4)
            wfurn("fu_filing", "E" if u0 == 294 else "W", u0 + 10 if u0 == 294 else u0, 80.6, 0.5, 0.6, 1.3, y=y)
        wdeco("fu_notice", "S", 88, 312.0, y + 1.3, 1.0, 0.8)                      # the corridor
        wdeco("fu_poster", "N", 84, 314.5, y + 1.3, 0.6, 0.8)
    # ground (a) u 286-294, v 88-100: the reception (outside door south at u 289, the hall door east at v 93).
    furn("fu_counter", 290.0, 91.0, 3.0, 0.7, 1.05, 180.0)
    furn("fu_chair", 290.0, 89.9, 0.5, 0.5, 1.0, 180.0)
    wfurn("fu_sofa", "W", 286, 96.0, 1.8, 0.8, 0.9)
    furn("fu_low_table", 288.2, 96.0, 0.6, 1.0, 0.45)
    wfurn("fu_plant", "E", 294, 98.8, 0.6, 0.6, 1.2)
    # ground (b) the filing cabinet (loot) between the north windows; (d) records: filing rows, the copier.
    wloot("Offices", "crate", "N", 74, 303.0, "filing")
    for u in (315.4, 316.0, 316.6, 322.6):
        wfurn("fu_filing", "S", 84, u, 0.5, 0.6, 1.3)
    wfurn("fu_copier", "E", 324, 75.4, 0.9, 0.7, 1.1)
    furn("fu_table_set", 319.0, 78.5, 1.6, 1.6, 0.8)
    # ground (e) u 298-304, v 88-100: break room; (f) locker room; (g) store (the locker: loot).
    furn("fu_table_set", 301.0, 94.5, 1.6, 1.6, 0.8)
    wfurn("fu_fridge", "W", 298, 97.0, 0.8, 0.7, 1.8)
    wfurn("fu_water_cooler", "E", 304, 98.6, 0.4, 0.4, 1.4)
    wfurn("fu_prep", "E", 304, 91.6, 1.6, 0.6, 0.95)
    wdeco("fu_tv", "W", 298, 92.0, 1.6, 0.9, 0.55)
    wfurn("fu_lockers", "W", 304, 94.0, 4.0, 0.5, 2.0)
    wfurn("fu_lockers", "E", 314, 94.0, 4.0, 0.5, 2.0)
    furn("fu_bench", 309.0, 94.5, 3.0, 0.4, 0.45, 90.0)
    wloot("Offices", "locker", "E", 324, 95.0, "locker")
    wfurn("fu_shelf", "W", 314, 98.0, 2.0, 0.5, 2.2)
    wfurn("fu_crates", "S", 100, 321.6, 1.2, 0.8, 1.0)
    # upstairs (a): the meeting room (reached from the hall at v 93).
    furn("fu_table_set", 290.0, 94.0, 1.8, 1.8, 0.8, y=4.0)
    wdeco("fu_picture", "W", 286, 95.3, 5.5, 1.0, 0.7)
    # upstairs (d) u 314-324, v 74-84: the Raiders' lieutenant.
    furn("fu_cot", 322.9, 81.0, 0.8, 1.9, 0.6, 90.0, y=4.0)
    wloot("Offices", "safe", "E", 324, 78.6, "safe", y=4.0)
    wloot("Raiders", "crate", "N", 74, 315.0, "weapon_case", y=4.0, table="raider")
    wfurn("fu_sandbags", "S", 84, 316.0, 1.6, 0.6, 0.9, y=4.0)
    furn("fu_table_set", 318.5, 78.5, 1.4, 1.4, 0.8, y=4.0)
    # upstairs (e) copy room, (f) records (the filing cabinet: loot), (g) first-aid store.
    wfurn("fu_copier", "W", 298, 94.0, 0.9, 0.7, 1.1, y=4.0)
    wfurn("fu_shelf", "E", 304, 95.0, 2.0, 0.5, 2.2, y=4.0)
    wloot("Offices", "crate", "S", 100, 307.0, "filing", y=4.0)
    for u in (310.4, 311.0, 311.6):
        wfurn("fu_filing", "S", 100, u, 0.5, 0.6, 1.3, y=4.0)
    for v in (92.0, 96.0):
        wfurn("fu_bookcase", "W", 304, v, 1.6, 0.4, 1.8, y=4.0)
    wfurn("fu_shelf", "W", 314, 93.0, 2.0, 0.5, 2.2, y=4.0)
    wfurn("fu_shelf", "W", 314, 97.0, 2.0, 0.5, 2.2, y=4.0)
    wfurn("fu_crates", "E", 324, 95.0, 1.2, 0.8, 1.0, y=4.0)


# ---------------------------------------------------------------- the Splash Zone (by the lake)

def splash_zone():
    """The Splash Zone: the slide tower, the wave pool, the flume out to the lake, first aid, changing rooms."""
    paint(262, 232, 324, 302, "path", 0.025)
    with grouped("slide_tower"):
        stairwell(304.0, 248.0, [12.0, 8.0, 4.0, 0.0], {0: "N", 3: "S"}, colour="teal")
        box(300, 12.0 - SLAB_T, 242, 316, 12.0, 248, "teal", kind="platform")
        with kinded("rail"):
            wall("u", 242.2, 300, 316, 12.0, 1.1, "teal", t=0.2)
            wall("v", 315.8, 242, 248, 12.0, 1.1, "teal", t=0.2)
        # (park cover round: each slide runs out over its own splash-down pool, below)
        for k, (eu, ev) in enumerate(((284.2, 268.5), (292.0, 278.0))):
            beam((301 - k * 0.1, 11.3, 244 + k * 3), (eu, 0.65, ev), 1.4, 1.2, "yellow" if k else "red", kind="slide")   # slides
    label("SLIDE TOWER", 308, 240)
    add_loot("SlideTower", "crate", 314.0, 12.0, 243.0, 180.0, look="deck_box")    # (back to the north rail)
    with grouped("wave_pool"):
        # (park cover round, Tavish 2026-12-18: "I don't know if it has like proper water") A real sunken wave pool:
        # deep (swim) at the north end under the wave machine's grilles, a beach sloping out of the water at the south.
        sunk_pool(270, 274, 286, 290, 2.4, ladders=(("N", 274), ("N", 282), ("W", 278), ("E", 278)), beach=6.0)
    pts = [(268, 256), (292, 262), (300, 270), (320, 288), (328.8, 292)]                           # the flume
    for (au, av), (bu, bv) in zip(pts, pts[1:]):
        dx, dy = bu - au, bv - av
        length = math.hypot(dx, dy)
        nu, nv = -dy / length * 1.8, dx / length * 1.8
        with grouped("flume"):
            for s in (-1, 1):
                beam((au + s * nu, 0.4, av + s * nv), (bu + s * nu, 0.4, bv + s * nv), 0.3, 0.8, "concrete", kind="flume_wall")
            beam((au, 0.55, av), (bu, 0.55, bv), 3.3, 0.02, "water", solid=False, kind="flume_water")   # (full: 25 cm under the rim)
    label("SPLASH ZONE", 293, 228, 1)
    with grouped("first_aid"):
        room(266, 288, 292, 301, 0, 3.5, "wall", n=[door(272), window(282, 3.0)], w=[door(296.5)])
    # (park round 2, agent G) First aid: two treatment couches along the south wall with a screen-curtain rail, the
    # nurse's desk, the medicine cabinet and stock (loot), a green-and-white sign over the north door (never red).
    for u in (269.5, 273.5):
        wfurn("fu_exam_bed", "S", 301, u, 0.8, 1.9, 0.8)
    desk_chair("E", 288, 297.8)
    wloot("Pharmacy", "crate", "E", 288, 294.6, "med_cabinet")
    wloot("Pharmacy", "locker", "S", 301, 284.6, "stock_meds")
    wfurn("fu_shelf", "S", 301, 277.6, 1.6, 0.5, 2.0)
    wfurn("fu_glass_case", "S", 301, 280.4, 1.6, 0.6, 1.0)
    furn("fu_cot", 267.2, 293.4, 0.7, 1.9, 0.55, -90.0)                         # a stretcher
    wfurn("fu_filing", "E", 288, 300.2, 0.5, 0.6, 1.3)
    wdeco("fu_poster", "S", 301, 271.5, 1.3, 0.6, 0.8)
    wfurn("fu_water_cooler", "W", 266, 299.6, 0.4, 0.4, 1.4)
    for u in (276.4, 277.2, 278.0):                         # the waiting chairs along the north wall
        wfurn("fu_chair", "N", 292, u, 0.5, 0.5, 1.0)
    wdeco("fu_aid_sign", "S", 292, 272.0, 2.6, 0.7, 0.6)
    wdeco("fu_aid_sign", "N", 292, 276.5, 1.7, 0.6, 0.5)
    wdeco("fu_notice", "W", 266, 293.8, 1.3, 0.9, 0.7)
    wdeco("fu_clock", "N", 292, 268.5, 2.4, 0.4, 0.4)
    footprint(266, 292, 288, 301)
    label("FIRST AID", 277, 305)
    with grouped("changing_rooms"):
        room(296, 312, 286, 300, 0, 3.5, "wall", n=[door(300)], w=[door(296)], e=[window(293, 2.0)])
        wall("v", 304, 286, 296, 0, 3.49, "wall", t=0.15)
    # (park round 2, agent G) lockers both sides of the partition, benches, mirrors, the lost-property lockers (loot).
    wfurn("fu_lockers", "E", 304, 290.0, 4.0, 0.5, 2.0)
    wfurn("fu_lockers", "W", 304, 290.0, 4.0, 0.5, 2.0)
    furn("fu_bench", 301.0, 291.0, 3.0, 0.4, 0.45, 90.0)
    furn("fu_bench", 308.0, 291.0, 3.0, 0.4, 0.45, 90.0)
    wloot("Changing", "locker", "W", 296, 299.0, "locker")
    wloot("Changing", "locker", "E", 312, 288.0, "locker")
    wfurn("fu_lockers", "E", 312, 297.5, 2.4, 0.5, 2.0)
    for u in (300.0, 309.0):
        wdeco("fu_mirror", "S", 300, u, 1.1, 1.2, 0.9)
    wdeco("fu_notice", "N", 286, 302.4, 1.3, 0.8, 0.6)
    footprint(296, 286, 312, 300)
    # (park cover round) The slides' splash-down pools: each slide's run-out ends over deep water, ladders out.
    with grouped("splash_pool"):
        sunk_pool(279, 264, 289, 272, 2.2, ladders=(("S", 281.5), ("W", 267.5), ("E", 269.5)))
    with grouped("splash_pool"):
        sunk_pool(288.5, 275.5, 296, 284, 2.2, ladders=(("S", 291), ("E", 281), ("W", 279)))
    spawn(346, 105)
    spawn(330, 270, KERB)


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


# Spots the dressing kept off before The Works and the Drop Tower's decks (0.40.82): still kept off, so changing what is
# under the ground or up the tower doesn't reshuffle every rock and planter on the map.
OLD_CLEAR = [(126.43, 30.0, 3.5), (149.55, 90.0, 3.5), (189.3, 79.6, 3.5)]


def _keep_clear_points():
    pts = list(OLD_CLEAR)
    for item in loot:
        u, v = item[2] + HALF, item[4] + HALF
        if item[3] < -1.0 or item[7] == "DropTower":
            continue
        # (park round 2, agent G) loot inside a building's footprint is left out: the footprint keeps the dressing
        # away already, and moving a spot indoors no longer reshuffles every rock and planter on the map.
        if any(u0 <= u <= u1 and v0 <= v <= v1 for u0, v0, u1, v1 in footprints):
            continue
        pts.append((u, v, 3.5))
    for x, y, z, yaw, h, place, _, _ in ladders:
        if place != "DropTower":
            pts.append((x + HALF, z + HALF, 3.5))
    for e in extracts:
        pts.append((e[2] + HALF, e[4] + HALF, 10.0))
    for u, v in SCATTER_STARTS:
        pts.append((u, v, 5.0))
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
        self.rects = list(footprints) + list(keep_out)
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
    with grouped("shop"):
        obox(cu, height / 2, cv, length, height, depth, yaw, colour, kind="shop")
        obox(cu, height + 0.15, cv, length + 0.4, 0.3, depth + 0.4, yaw, "roof", solid=False, kind="shop_roof")


def rocks(cu, cv, size, height, rng):
    """Themed rockwork: a few overlapping turned boxes."""
    with grouped("rockwork"):
        for k in range(3):
            du, dv = rng.uniform(-size * 0.25, size * 0.25), rng.uniform(-size * 0.25, size * 0.25)
            h = height * (1.0 - 0.25 * k)
            s = size * (0.9 - 0.15 * k)
            obox(cu + du, h / 2, cv + dv, s, h, s * rng.uniform(0.6, 0.9), rng.uniform(0, 90), "rock", kind="rock")


# ---------------------------------------------------------------- (park cover round) park furniture as cover
# Tavish, 2026-12-18: "I don't understand why all like the coverage is big ass rocks in the amusement park... in the
# grass... you got like benches, gazebo type things. Like there can be some rocks." The open lawns' cover is now what
# a park really has there, on the same spots the rockwork stood (same grid, same keep-clear rules), most of it
# stand-high (hedged bench pairs, hedge beds, picnic shelters with a windbreak, statues, bin stores, map boards,
# maintenance carts), some crouch-high (raised flower beds, bandstands, fountains). Themed rockwork stays round the
# Frontier, the Haunted House and the coaster; on paving the rockwork stays park junk (park_props.junk).
_GROUND_MASK = []


def _lawn(u, v):
    """True where the ground's art is lawn (assets/textures/park_ground_mask.png, written by park_ground.py)."""
    if not _GROUND_MASK:
        import sys
        sys.path.insert(0, os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "art_source", "scripts"))
        import make_building
        _GROUND_MASK.append(make_building.read_png(GROUND_MASK) if os.path.exists(GROUND_MASK) else None)
    got = _GROUND_MASK[0]
    if got is None:
        return True
    w, h, rows = got
    px = max(0, min(w - 1, int(u * 2)))
    pz = max(0, min(h - 1, int(v * 2)))
    return rows[h - 1 - pz][px][2] > 128


def _rocky(u, v):
    """The themed corners where rockwork belongs: the Frontier's canyon, round the Haunted House, the coaster's hill."""
    return (100 <= u <= 182 and 200 <= v <= 296) or (24 <= u <= 96 and 194 <= v <= 262) or (u < 150 and v < 150)


def _lbox(cu, cv, yaw, x, y0, z, sx, sy, sz, colour, kind, solid=True, turn=0.0):
    """A box in a piece of furniture's own frame (x across, z along (sin yaw, cos yaw)): centre x, z, bottom y0."""
    c, s = math.cos(math.radians(yaw)), math.sin(math.radians(yaw))
    obox(cu + x * c + z * s, y0 + sy / 2, cv - x * s + z * c, sx, sy, sz, yaw + turn, colour, solid=solid, kind=kind)


def _clamp(x, lo, hi):
    return max(lo, min(hi, x))


def furniture_size(kind, size):
    """(across, along) footprint in metres of a piece on a rockwork spot `size` metres across."""
    if kind == "hedge_nook":
        return _clamp(size * 0.9, 3.2, 5.0), _clamp(size * 1.05, 3.6, 6.0)
    if kind == "bench_pair":
        return 2.7, _clamp(size * 1.05, 3.6, 6.0)
    if kind == "topiary":
        d = _clamp(size * 0.9, 3.0, 5.0)
        return d, d
    if kind == "statue":
        return 2.4, 5.2
    if kind == "shelter":
        return 4.2, 5.4
    if kind == "bins":
        return 2.0, 3.8
    if kind == "shed":
        return _clamp(size * 0.8, 2.8, 4.2), _clamp(size, 3.6, 5.6)
    if kind == "map_board":
        return 0.8, 3.4
    if kind == "cart":
        return 1.5, 5.4
    if kind == "flower_bed":
        return 2.6, 4.2
    if kind == "bandstand":
        return 5.6, 5.6
    return 4.4, 4.4                     # fountain


def furniture(kind, cu, cv, yaw, size, height, rng):
    """One piece of park furniture standing as cover (gray boxes: the collision; park_cover.py draws them)."""
    W, L = furniture_size(kind, size)
    with grouped({"shelter": "picnic_shelter", "shed": "groundskeeper_shed"}.get(kind, kind)):
        if kind == "hedge_nook":         # a bench in a nook of clipped hedge (three sides, in stone kerbs)
            t = 1.0
            hh = _clamp(height * 0.6, 2.0, 2.6)
            _lbox(cu, cv, yaw, -W / 2 + t / 2, 0.0, 0.0, t, hh, L, "hedge", "hedge_planter")
            for sz in (-1, 1):
                _lbox(cu, cv, yaw, t / 2, 0.0, sz * (L / 2 - t / 2), W - t, hh, t, "hedge", "hedge_planter")
            _lbox(cu, cv, yaw, -W / 2 + t + 0.35, 0.0, 0.0, 0.6, 0.45, min(2.4, L - 2 * t - 0.3), "wood", "bench")
        elif kind == "bench_pair":       # two benches back to back, a clipped hedge in a kerbed bed between them
            _lbox(cu, cv, yaw, 0.0, 0.0, 0.0, 1.1, 2.2, L, "hedge", "hedge_planter")
            for sx in (-1, 1):
                _lbox(cu, cv, yaw, sx * 0.85, 0.0, 0.0, 0.6, 0.45, L - 0.8, "wood", "bench")
        elif kind == "topiary":          # clipped topiary in round stone beds: a big one and one or two smaller
            big = W * 0.62
            _lbox(cu, cv, yaw, -W / 2 + big / 2, 0.0, -W / 2 + big / 2, big, 0.45, big, "concrete", "topiary_bed")
            th = _clamp(height * 0.75, 2.4, 3.4)        # (two clipped tiers, each its own box: no empty corners)
            _lbox(cu, cv, yaw, -W / 2 + big / 2, 0.45, -W / 2 + big / 2, big - 0.4, th * 0.55, big - 0.4, "hedge",
                  "topiary")
            _lbox(cu, cv, yaw, -W / 2 + big / 2, 0.45 + th * 0.55, -W / 2 + big / 2, (big - 0.4) * 0.62, th * 0.45,
                  (big - 0.4) * 0.62, "hedge", "topiary")
            small = W - big - 0.1
            for k, (x, z) in enumerate(((W / 2 - small / 2, -W / 2 + small / 2), (-W / 2 + small / 2, W / 2 - small / 2),
                                         (W / 2 - small / 2, W / 2 - small / 2))[:2 + (height > 3.5)]):
                _lbox(cu, cv, yaw, x, 0.0, z, small, 0.4, small, "concrete", "topiary_bed")
                _lbox(cu, cv, yaw, x, 0.4, z, small - 0.3, _clamp(height * 0.45, 1.6, 2.3), small - 0.3, "hedge", "topiary")
        elif kind == "shelter":          # a picnic shelter: roof on four posts, windbreaks on its back and one end
            for sx in (-1, 1):
                for sz in (-1, 1):
                    _lbox(cu, cv, yaw, sx * 1.95, 0.0, sz * 2.5, 0.2, 2.6, 0.2, "wood", "picnic_post")
            _lbox(cu, cv, yaw, 0.0, 2.6, 0.0, 4.2, 0.5, 5.4, "roof", "picnic_roof")
            _lbox(cu, cv, yaw, -1.95, 0.0, 0.0, 0.12, 1.9, 4.8, "wood", "picnic_screen")
            _lbox(cu, cv, yaw, 0.1, 0.0, 2.5, 3.7, 1.9, 0.12, "wood", "picnic_screen")
            for sz in (-1, 1):
                _lbox(cu, cv, yaw, 0.35, 0.0, sz * 1.1 - 0.15, 1.5, 0.75, 1.7, "wood", "table")
        elif kind == "statue":           # a statue of the park's mascot on a stone plinth
            _lbox(cu, cv, yaw, 0.0, 0.0, 0.0, 2.4, 0.4, 2.4, "concrete", "plinth_step")
            _lbox(cu, cv, yaw, 0.0, 0.4, 0.0, 1.8, 1.4, 1.8, "concrete", "plinth")
            _lbox(cu, cv, yaw, 0.0, 1.8, 0.0, 1.3, 2.5, 1.0, "metal", "statue")
            for sz in (-1, 1):                   # (clipped hedges either side of it)
                _lbox(cu, cv, yaw, 0.0, 0.0, sz * 2.0, 1.4, 1.9, 1.2, "hedge", "hedge_planter")
        elif kind == "bins":             # a bin store: wheelie bins in a three-sided timber screen
            _lbox(cu, cv, yaw, -0.94, 0.0, 0.0, 0.12, 1.9, 3.8, "wood", "bin_screen")
            for sz in (-1, 1):
                _lbox(cu, cv, yaw, 0.06, 0.0, sz * 1.84, 1.88, 1.9, 0.12, "wood", "bin_screen")
            _lbox(cu, cv, yaw, -0.25, 0.0, 0.0, 1.0, 1.15, 3.3, "teal", "bin")
        elif kind == "shed":             # a groundskeeper's shed (locked up), a pitched roof over it
            _lbox(cu, cv, yaw, 0.0, 0.0, 0.0, W, 2.7, L, "wood", "park_shed")
            _lbox(cu, cv, yaw, 0.0, 2.7, 0.0, W + 0.4, 0.9, L + 0.4, "roof", "park_shed_roof", solid=False)
        elif kind == "map_board":        # a park map board on two legs, a little roof over it
            for sz in (-1, 1):
                _lbox(cu, cv, yaw, 0.0, 0.0, sz * 1.5, 0.15, 0.8, 0.15, "wood", "sign_leg")
            _lbox(cu, cv, yaw, 0.0, 0.8, 0.0, 0.2, 1.75, 3.3, "wood", "map_board")
            _lbox(cu, cv, yaw, 0.0, 2.55, 0.0, 0.7, 0.2, 3.5, "roof", "map_cap", solid=False)
        elif kind == "cart":             # a maintenance cart and its trailer of crates
            _lbox(cu, cv, yaw, 0.0, 0.0, 1.35, 1.35, 1.1, 2.6, "yellow", "util_cart")      # (the body)
            _lbox(cu, cv, yaw, 0.0, 1.1, 1.3, 1.35, 0.8, 1.3, "yellow", "cart_cab")        # (the canopy over the seat)
            _lbox(cu, cv, yaw, 0.0, 0.0, -1.45, 1.3, 1.3, 2.3, "wood", "cart_trailer")
        elif kind == "flower_bed":       # a raised flower bed (crouch-high)
            _lbox(cu, cv, yaw, 0.0, 0.0, 0.0, 2.6, 1.15, 4.2, "wall", "flower_bed")
        elif kind == "bandstand":        # an octagonal bandstand: a low railed base, eight posts, a roof (walk in)
            R = 2.7                              # (the octagon's corners)
            n0 = len(boxes)
            for k in range(7):                   # (the deck: seven strips, each as wide as the circle at its middle)
                va, vb = cv - R + 2 * R * k / 7, cv - R + 2 * R * (k + 1) / 7
                half = math.sqrt(max(R * R - ((va + vb) / 2 - cv) ** 2, 0.0))
                box(cu - half, 0.0, va, cu + half, 0.3, vb, "wood", kind="platform")
            for i in range(n0, len(boxes)):
                box_meta[i][1] = "band_floor"
            gap = rng.randrange(8)
            for k in range(8):
                a0 = math.radians(yaw + 22.5 + 45 * k)
                a1 = math.radians(yaw + 22.5 + 45 * (k + 1))
                p0 = (cu + R * math.cos(a0), cv + R * math.sin(a0))
                p1 = (cu + R * math.cos(a1), cv + R * math.sin(a1))
                obox(p0[0], 1.8, p0[1], 0.2, 3.0, 0.2, 0.0, "wood", kind="band_post")
                if k != gap:
                    beam((p0[0], 0.7, p0[1]), (p1[0], 0.7, p1[1]), 0.1, 0.8, "wood", kind="band_rail")
            obox(cu, 4.2, cv, 2 * R + 0.6, 1.8, 2 * R + 0.6, yaw, "roof", solid=False, kind="band_roof")
        elif kind == "fountain":         # a square stone basin, a tiered fountain in the middle
            for sx, sz, w, l in ((-1, 0, 0.35, 4.4), (1, 0, 0.35, 4.4), (0, -1, 3.7, 0.35), (0, 1, 3.7, 0.35)):
                _lbox(cu, cv, yaw, sx * 2.025, 0.0, sz * 2.025, w, 0.65, l, "concrete", "fountain_rim")
            _lbox(cu, cv, yaw, 0.0, 0.0, 0.0, 0.9, 2.6, 0.9, "concrete", "fountain_tier")
            _lbox(cu, cv, yaw, 0.0, 0.4, 0.0, 3.7, 0.02, 3.7, "pool", "fountain_water", solid=False)


def _pick_furniture(size, height, rng):
    """Which piece stands on a rockwork spot: big spots can take the big pieces; mostly stand-high, as the rockwork
    was (sightlines), a few crouch-high."""
    kinds = [("hedge_nook", 20), ("bench_pair", 8), ("topiary", 20), ("statue", 7), ("shelter", 6), ("bins", 7),
             ("shed", 14), ("map_board", 2), ("cart", 3), ("flower_bed", 2 if height < 3.6 else 0),
             ("bandstand", 7 if size > 4.4 else 0), ("fountain", 3 if size > 4.2 else 0)]
    total = sum(w for _, w in kinds)
    r = rng.uniform(0, total)
    for k, w in kinds:
        r -= w
        if r <= 0:
            return k
    return kinds[0][0]


def _path_yaw(free, cu, cv):
    """The direction of the nearest path (furniture lines up with the paths, as a park's does)."""
    best, yaw = 1e9, 0.0
    for a, b, w in free.segs:
        d = _seg_dist(cu, cv, a, b)
        if d < best:
            best, yaw = d, math.degrees(math.atan2(b[0] - a[0], b[1] - a[1]))
    return yaw


KIOSK_DEPTH, KIOSK_WIDTH = 1.8, 3.0


# (owner, 2026-12-22) food carts that stood on a path, moved beside it: (where stalls() puts it) -> where it stands. Moved
# after the dressing, so the rest of the park stays as it was.
CART_MOVES = {(110, 214): (113.0, 219.5), (250, 222): (251.0, 222.0), (316, 160): (314.0, 160.0),
              (46, 170): (49.0, 171.5), (210, 46): (214.5, 50.0), (306, 126): (304.5, 128.5)}


def move_carts():
    for i, (b, meta) in enumerate(zip(boxes, box_meta)):
        if meta[2] != "food_cart":
            continue
        for (u, v), (nu, nv) in CART_MOVES.items():
            if abs(b[0] + HALF - u) < 0.1 and abs(b[2] + HALF - v) < 0.1:
                boxes[i] = (b[0] + nu - u, b[1], b[2] + nv - v) + tuple(b[3:])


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
        with grouped("hotel_garden"):
            box(u0, 0, v - 0.3, u1, 3.0, v + 0.3, "wall", kind="garden_wall")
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
              lambda: box(u - 1.3, 0, v0, u + 1.3, 3.2, v0 + 12.0, rng.choice(("yellow", "teal", "wall")), kind="bus"), EDGE)
    # Vans and pickups fill most bays (taller than cars, so they hide you); pay stations along the front.
    for u in range(6, 330, 6):
        for v in (337.5, 352.5):
            if rng.random() < 0.55:
                h = rng.choice((1.9, 2.2, 2.4))
                col = rng.choice(("car_a", "car_b", "wall", "metal"))
                place(u + 3, v, 2.0, 4.6, 0.0, h, 0.6, 0.6,
                      lambda: (box(u + 2, 0, v - 2.3, u + 4, h, v + 2.3, col, kind="van")), EDGE)
    for u in list(range(20, 170, 24)) + list(range(196, 330, 24)):
        place(u, 358.0, 3.0, 2.0, 0.0, 1.9, 0.6, 0.5, lambda: box(u - 1.5, 0, 357.0, u + 1.5, 1.9, 359.0, "teal",
                                                                     kind="pay_station"), EDGE)
    for u in (30, 52, 75, 98, 120, 140, 160, 205, 228, 250, 272, 292, 315):
        place(u, 330.8, 3.0, 2.4, 0.0, 2.6, 0.3, 0.5,
              lambda: (box(u - 1.5, 0, 329.6, u + 1.5, 2.6, 332.0, "metal", kind="kiosk"),
                       box(u - 1.8, 2.6, 329.3, u + 1.8, 2.8, 332.3, "roof", solid=False, kind="kiosk_roof")), EDGE)
    for k, v in enumerate((50.0, 74.0, 98.0)):
        u0, u1 = (329.0, 351.0) if k % 2 else (337.0, 359.5)
        place((u0 + u1) / 2, v, u1 - u0, 1.0, 0.0, 2.4, 0.5, 0.5,
              lambda: (box(u0, 0, v - 0.5, u1, 1.2, v + 0.5, "concrete", kind="barrier"),
                       box(u0, 1.2, v - 0.5, u1, 2.4, v + 0.5, "concrete", kind="barrier")), EDGE)
    for v in range(32, 106, 9):
        for u in (334.0, 342.0, 350.0):
            if rng.random() < 0.6:
                place(u, v, 2.0, 4.6, 0.0, 2.2, 0.8, 0.8,
                      lambda: box(u - 1.0, 0, v - 2.3, u + 1.0, 2.2, v + 2.3, rng.choice(("car_a", "car_b", "wall")),
                                  kind="van"), EDGE)
    # The staff yard under the highway: containers across the yard.
    for k, u in enumerate(range(14, 340, 20)):
        v = 23.5
        place(u, v, 2.5, 8.0, 0.0, 2.6, 0.5, 0.5,
              lambda: box(u - 1.25, 0, v - 4.0, u + 1.25, 2.6, v + 4.0, rng.choice(("red", "teal", "metal", "steel")),
                          kind="container"), EDGE)
    # The lake walk: boat sheds against the kerb every 40 m (walk round them on the park side).
    for v in (135.0, 182.0, 226.0, 262.0):
        place(325.5, v, 6.0, 7.0, 0.0, 3.5, 0.5, 1.0,
              lambda: (box(322.5, 0, v - 3.5, 330.6, 3.5, v + 3.5, "wood", kind="shed"),
                       box(330.6, LAKE_BED, v - 3.5, 337.0, 3.5, v + 3.5, "wood", kind="shed"),     # the boathouse over the water
                       box(322.2, 3.5, v - 3.8, 337.3, 3.8, v + 3.8, "roof", solid=False, kind="shed_roof")), EDGE)
    # Along the paths: kiosks, photo spots and topiary stands at alternating edges every 15 m, so you can walk
    # a path but not see down it for more than a few dozen metres.
    stalls_at = []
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
                # which stalls there are is still picked by the spot on the path they used to stand on (so the rest of
                # the park doesn't reshuffle); (owner, 2026-12-22: "I think we should just move them") each one then
                # stands beside the path, its front flush with the edge, at the first free spot near there.
                if free.ok(cu, cv, across, 2.4, yaw, 2.6, 0.8, -w, (4.0, 24.0, 326.0, 326.0)):
                    for dt, sd in [(d, s) for d in (0.0, 1.5, -1.5, 3.0, -3.0, 4.5, -4.5) for s in (side, -side)]:
                        off = (w / 2 + 0.1 + KIOSK_DEPTH / 2) * sd
                        cu, cv = a[0] + ux * (t + dt) - uz * off, a[1] + uz * (t + dt) + ux * off
                        # the box's local x runs across the path (yaw = the path's direction)
                        if all(math.hypot(cu - pu, cv - pv) > KIOSK_WIDTH + 0.5 for pu, pv in stalls_at) and free.ok(
                                cu, cv, KIOSK_DEPTH, KIOSK_WIDTH, yaw, 2.6, 0.5, 0.05, (4.0, 24.0, 326.0, 326.0)):
                            stalls_at.append((cu, cv))
                            with grouped("kiosk_row"):
                                obox(cu, 1.3, cv, KIOSK_DEPTH, 2.6, KIOSK_WIDTH, yaw, col, kind="kiosk")
                                obox(cu, 2.75, cv, KIOSK_DEPTH + 0.4, 0.3, KIOSK_WIDTH + 0.4, yaw, "roof",
                                     solid=False, kind="kiosk_roof")
                            break
                t += 11.0
    # The Hub: kiosks and photo spots round the carousel; the gate plaza: planters with topiary on stands.
    for k in range(10):
        a = 2 * math.pi * (k + 0.25) / 10
        cu, cv = 180 + 13.5 * math.cos(a), 180 + 13.5 * math.sin(a)
        yaw = -math.degrees(a)
        place(cu, cv, 3.0, 2.0, yaw, 2.6, 0.5, -10.0,
              lambda: (obox(cu, 1.3, cv, 3.0, 2.6, 2.0, yaw, rng.choice(("teal", "red", "yellow")), kind="kiosk"),
                       obox(cu, 2.75, cv, 3.4, 0.3, 2.4, yaw, "roof", solid=False, kind="kiosk_roof")))
    for u in range(146, 216, 12):
        for v in (304.0, 316.0):
            if abs(u - 180) < 9:
                continue
            place(u, v, 3.0, 3.0, 0.0, 2.4, 1.0, 1.0,
                  lambda: (box(u - 1.5, 0, v - 1.5, u + 1.5, 2.4, v + 1.5, "concrete", kind="topiary_stand"),
                           box(u - 1.3, 2.4, v - 1.3, u + 1.3, 3.4, v + 1.3, "bush", solid=False, kind="bush")))
    # Cover in what is left of the open ground: park furniture on the lawns, themed rockwork round the Frontier, the
    # Haunted House and the coaster, junk piles (the rockwork's look on paving) on the paving. (park cover round:
    # a second random stream picks the furniture, so the spots themselves stay where the rockwork stood.)
    frng = random.Random(11)
    for v in range(26, 326, 7):
        for u in range(8, 326, 7):
            cu, cv = u + rng.uniform(-2.5, 2.5), v + rng.uniform(-2.5, 2.5)
            size = rng.uniform(3.0, 6.0)
            height = rng.uniform(2.5, 5.0)
            if not _lawn(cu, cv) or (_rocky(cu, cv) and frng.random() < 0.5):
                place(cu, cv, size, size, 0.0, height, 2.0, 2.2, lambda: rocks(cu, cv, size, height, rng))
                continue
            if not free.ok(cu, cv, size, size, 0.0, height, 2.0, 2.2):
                continue                                # (only where the rockwork stood)
            kind = _pick_furniture(size, height, frng)
            lu, lv = furniture_size(kind, size)
            yaw = _path_yaw(free, cu, cv) + frng.choice((0.0, 90.0, 180.0, 270.0))
            done = place(cu, cv, lu, lv, yaw, height, 2.0, 2.2, lambda: furniture(kind, cu, cv, yaw, size, height, frng))
            if not done:
                # (the piece didn't fit on this spot: a smaller one may, set square to the spot as the rockwork was)
                kind = frng.choice(("topiary", "hedge_nook", "bins", "topiary", "shed"))
                yaw = 0.0
                lu, lv = furniture_size(kind, size * 0.85)
                done = place(cu, cv, lu, lv, yaw, height, 2.0, 2.2,
                             lambda: furniture(kind, cu, cv, yaw, size * 0.85, height, frng))
            if done:
                free.take(cu, cv, size, size, 0.0)      # (keeps the rockwork's spacing: about as much cover as before)


# ---------------------------------------------------------------- cover at the extracts

# (Park sweep, 2026-12-22, owner: "the extracts are a big issue too. They're like way too in the open. You need to give
# them more cover.") `dress` keeps 10 m round every extract clear; these stand in that circle, a different set at each
# one, as on Frontlines (0.34.4): tall pieces across the long views, ways in at least 2 m wide, and a few lines left open
# to shoot along. (kind, colour, u0, v0, u1, v1, height[, y]). Check: tools/extract_camps.gd -- map=park corners=1.
EXTRACT_COVER = {
    # hedges round the plaza's end, a shuttle bus across the car park side, an info kiosk
    "MainGate": [("bus", "teal", 174.5, 329.0, 185.0, 331.6, 3.2), ("hedge_planter", "hedge", 174.4, 319.8, 175.6, 326.6, 2.3),
                 ("hedge_planter", "hedge", 177.4, 314.6, 182.0, 315.8, 2.3), ("kiosk", "yellow", 184.2, 318.6, 187.2, 320.6, 2.6),
                 ("hedge_planter", "hedge", 184.6, 323.2, 185.8, 327.0, 2.3), ("bus", "yellow", 190.6, 329.4, 200.6, 332.0, 3.2),
                 ("hedge_planter", "hedge", 187.4, 314.0, 192.4, 315.2, 2.3), ("crate", "wood", 176.4, 326.6, 177.6, 327.8, 1.2)],
    # buses drawn up round it, a kiosk and the bus lanes' hedges
    "BusLot": [("bus", "teal", 49.0, 340.4, 51.6, 351.0, 3.2), ("kiosk", "red", 35.2, 342.6, 37.2, 345.8, 2.6),
               ("hedge_planter", "hedge", 38.6, 339.6, 45.8, 340.8, 2.3),
               ("hedge_planter", "hedge", 32.2, 346.6, 33.4, 352.0, 2.3), ("crate", "wood", 45.2, 348.4, 46.4, 349.6, 1.2)],
    # the staff yard's containers and a lorry, a low barrier to the road
    "ServiceGate": [("container", "red", 310.4, 17.0, 312.9, 25.0, 2.6), ("truck", "car_b", 323.4, 17.5, 326.0, 25.5, 3.2),
                    ("barrier", "concrete", 315.2, 18.0, 320.8, 18.6, 1.3), ("container", "teal", 313.6, 11.6, 321.6, 14.0, 2.6),
                    ("barrier", "concrete", 315.8, 32.2, 320.4, 32.8, 2.4), ("crate", "wood", 320.9, 25.2, 322.1, 26.4, 1.2),
                    ("barrier", "concrete", 302.0, 24.6, 302.6, 27.9, 2.4)],
    # the station's waiting screens and luggage
    "Monorail": [("wall", "teal", 32.4, 66.4, 39.6, 66.7, 2.3, 6.0), ("wall", "teal", 34.6, 80.4, 41.6, 80.7, 2.3, 6.0),
                 ("crate", "wood", 39.6, 77.2, 40.8, 78.4, 1.2, 6.0), ("crate", "wood", 33.4, 76.4, 34.6, 77.6, 1.2, 6.0)],
    # the loading bay's stacks: pallets between the exit and both of the ways in
    "StaffTunnel": [("crate", "wood", 133.6, 27.4, 135.4, 29.2, 1.8, TUNNEL_Y), ("crate", "wood", 133.6, 29.2, 135.0, 30.6, 1.3, TUNNEL_Y),
                    ("crate", "wood", 135.6, 33.4, 137.2, 35.0, 1.6, TUNNEL_Y), ("crate", "wood", 129.2, 35.6, 131.0, 37.4, 1.8, TUNNEL_Y),
                    ("crate", "wood", 131.0, 35.6, 132.2, 36.8, 1.2, TUNNEL_Y), ("crate", "wood", 143.0, 36.4, 144.6, 38.0, 1.6, TUNNEL_Y),
                    ("crate", "wood", 142.0, 27.0, 143.6, 28.6, 1.6, TUNNEL_Y), ("crate", "wood", 125.4, 38.6, 127.0, 40.2, 1.6, TUNNEL_Y)],
    # the pontoon's windbreaks and crates (its ladders are in the middle of the west and east ends)
    "FlumeOut": [("wall", "wood", 339.9, 294.8, 340.2, 298.4, 2.0, -0.5), ("wall", "wood", 345.9, 293.6, 346.2, 297.2, 2.0, -0.5),
                 ("wall", "wood", 340.2, 291.3, 346.4, 291.6, 2.0, -0.5), ("wall", "wood", 339.6, 300.4, 345.8, 300.7, 2.0, -0.5),
                 ("crate", "wood", 338.4, 292.0, 339.8, 293.4, 1.4, -0.5), ("crate", "wood", 338.4, 293.4, 339.8, 294.8, 1.4, -0.5),
                 ("crate", "wood", 346.4, 297.2, 347.8, 298.6, 1.4, -0.5), ("crate", "wood", 346.4, 298.6, 347.8, 300.0, 1.4, -0.5),
                 ("wall", "wood", 333.0, 310.6, 341.0, 310.9, 2.4), ("wall", "wood", 344.0, 311.8, 352.0, 312.1, 2.4),
                 ("shed", "wood", 330.8, 312.0, 332.6, 316.0, 2.4)],
}


def extract_cover():
    solids, bad = _solid_obstacles(), []
    at = {e[0]: (e[2] + HALF, e[4] + HALF) for e in extracts}
    for name, pieces in EXTRACT_COVER.items():
        eu, ev = at[name]
        for kind, colour, u0, v0, u1, v1, h, *y in pieces:
            y = y[0] if y else 0.0
            assert not (u0 < eu + 2.2 and u1 > eu - 2.2 and v0 < ev + 2.2 and v1 > ev - 2.2), (name, "stands in the zone", kind)
            for a0, b0, a1, b1, lo, hi in solids:
                if a0 < u1 - 0.02 and a1 > u0 + 0.02 and b0 < v1 - 0.02 and b1 > v0 + 0.02 and lo < y + h - 0.05 and hi > y + 0.05:
                    bad.append((name, kind, (u0, v0, u1, v1), "stands in", tuple(round(k, 1) for k in (a0, b0, a1, b1, lo, hi))))
            with grouped("extract_cover"):
                box(u0, y, v0, u1, y + h, v1, colour, kind=kind)
                if kind == "kiosk":
                    box(u0 - 0.2, y + h, v0 - 0.2, u1 + 0.2, y + h + 0.3, v1 + 0.2, "roof", solid=False, kind="kiosk_roof")
    assert not bad, bad


# Cover in the open ground (the map design pass, 2026-12-25: the north-west corner was twice as open as the rest of the
# park, and the south car park had nothing to go there for). Each piece is something this park would have left lying about.
QUEUE_SHELTERS = [(62.0, 84.6, 72.0, 87.8, "S"), (119.6, 72.0, 122.8, 82.0, "E"), (72.0, 112.4, 82.0, 115.4, "N")]
TICKET_HUTS = [(128.0, 44.6, "red"), (62.0, 45.2, "teal"), (148.4, 84.6, "yellow"), (56.8, 106.6, "red")]
# derailed coaster cars: (u, v, yaw, colour)
COASTER_WRECKS = [(88.4, 41.4, 78.0, "red"), (92.1, 42.6, 64.0, "red"), (95.6, 40.6, 118.0, "yellow"),
                  (125.0, 97.9, 20.0, "red"), (129.2, 96.0, 38.0, "red"), (77.4, 91.6, 100.0, "yellow"), (81.2, 90.8, 84.0, "red")]
CARS_LEFT = [(138.0, 342.2, "u", "car_b"), (142.3, 345.0, "v", "car_a"), (137.5, 347.0, "u", "wall")]


def tour_bus(u0, v0, u1, v1):
    """The broken-down tour bus: stripped out and walk-in, its doors on opposite sides at opposite ends."""
    t, low, eave, top = 0.12, 1.15, 2.15, 2.9
    with grouped("tour_bus"):
        with kinded("bus_side"):
            for v, door in ((v0 + t / 2, (u0 + 1.0, u0 + 2.7)), (v1 - t / 2, (u1 - 2.9, u1 - 1.2))):
                for a, b in ((u0, door[0]), (door[1], u1)):
                    box(a, 0.0, v - t / 2, b, low, v + t / 2, "teal")
                    n = max(1, round((b - a) / 1.7))
                    for k in range(n + 1):                      # (the window posts)
                        c = min(max(a + (b - a) * k / n, a + 0.06), b - 0.06)
                        box(c - 0.06, low, v - t / 2, c + 0.06, eave, v + t / 2, "teal")
                box(u0, eave, v - t / 2, u1, top, v + t / 2, "teal")
            for u in (u0 + t / 2, u1 - t / 2):
                box(u - t / 2, 0.0, v0 + t, u + t / 2, low, v1 - t, "teal")
                box(u - t / 2, eave, v0 + t, u + t / 2, top, v1 - t, "teal")
        box(u0, top, v0, u1, top + 0.12, v1, "metal", kind="bus_roof")
        for k in range(4):
            for side in (0, 1):
                if (k, side) in ((3, 1),):
                    continue
                u = u0 + 3.3 + k * 1.25
                a, b = (v0 + t, v0 + t + 0.8) if side == 0 else (v1 - t - 0.8, v1 - t)
                box(u, 0.0, a, u + 0.45, 1.2, b, "red", kind="bus_seat")


def open_ground():
    solids = _solid_obstacles()
    first = len(boxes)
    for u0, v0, u1, v1, back in QUEUE_SHELTERS:
        with grouped("queue_shelter"):
            box(u0, 2.7, v0, u1, 2.9, v1, "roof", kind="shelter_roof")
            along = back in "NS"
            b = {"N": v0, "S": v1 - 0.2, "E": u1 - 0.2, "W": u0}[back]
            a0, a1 = (u0, u1) if along else (v0, v1)
            for a, c, h in ((a0, a0 + 3.4, 2.7), (a0 + 3.4, a1 - 2.4, 1.2)):        # a poster panel, a low wall, a gap to slip out by
                if along:
                    box(a, 0.0, b, c, h, b + 0.2, "teal", kind="queue_panel")
                else:
                    box(b, 0.0, a, b + 0.2, h, c, "teal", kind="queue_panel")
            for pu in (u0 + 0.15, u1 - 0.15):
                for pv in (v0 + 0.15, v1 - 0.15):
                    box(pu - 0.1, 0.0, pv - 0.1, pu + 0.1, 2.7, pv + 0.1, "steel", kind="post")
    for u, v, col in TICKET_HUTS:
        with grouped("ticket_hut"):
            box(u, 0.0, v, u + 2.6, 2.5, v + 2.4, col, kind="kiosk")
            box(u - 0.2, 2.5, v - 0.2, u + 2.8, 2.8, v + 2.6, "roof", solid=False, kind="kiosk_roof")
    for u, v, yaw, col in COASTER_WRECKS:
        with grouped("coaster_wreck"):
            obox(u, 0.75, v, 1.7, 1.5, 3.2, yaw, col, kind="coaster_wreck")
    for u, v, along, col in CARS_LEFT:
        car(u, v, along, col)
    tour_bus(269.4, 342.4, 279.8, 345.4)
    bad = []
    for b, meta in zip(boxes[first:], box_meta[first:]):
        r = max(b[3], b[5]) / 2 if b[6] else 0
        hu, hv = (r, r) if b[6] else (b[3] / 2, b[5] / 2)
        u0, u1, v0, v1 = b[0] + HALF - hu, b[0] + HALF + hu, b[2] + HALF - hv, b[2] + HALF + hv
        for a0, b0, a1, b1, lo, hi in solids:
            if a0 < u1 + 0.9 and a1 > u0 - 0.9 and b0 < v1 + 0.9 and b1 > v0 - 0.9 and lo < 2.9:
                bad.append((meta[2], tuple(round(k, 1) for k in (u0, v0, u1, v1)), "by", tuple(round(k, 1) for k in (a0, b0, a1, b1, lo, hi))))
    assert not bad, "\n".join(map(str, sorted(set(bad))))
    add_loot("Parking", "crate", 278.9, 0, 343.5, 90.0, table="field", look="cargo_crate")     # (in the bus; from the staff yard)
    add_loot("Parking", "crate", 140.2, 0, 344.6, 90.0, table="field", look="cargo_crate")     # (between the cars; from the staff yard)
    label("TOUR BUS", 274, 340)


# ---------------------------------------------------------------- AI (placeholder numbers until Tavish sets them)

# Zones: (name, u, v, y, radius, scavs, raiders, trickle, height). height: how far up or down from y the zone reaches (0 =
# any): The Works lie under Volt's coaster and tower, so his zone stops at the ground and theirs under it.
# (0.41.105, owner: enemies "always grouped up together") Later arrivals go more to the zones with several buildings and
# less to those with one (the Midway's three or four all sat in the Prize Shop), and some to the east lawn's two
# huts, which nobody ever held. The totals are the same.
AI_ZONES = [
    ("Hub", 180, 180, 0.0, 40, 0, 0, 1.1, 0.0),   # (its scav at the start went to The Works: LATER_SCAVS)
    ("Frontier", 130, 255, 0.0, 40, 1, 0, 1.4, 0.0),
    ("Midway", 238, 255, 0.0, 40, 1, 0, 0.4, 0.0),
    ("Volt", 125, 95, 0.0, 85, 0, 0, 0.0, 3.5),   # (his troops, TROOP_POSTS; was the coaster's scavs)
    ("Haunted", 56, 226, 0.0, 26, 1, 0, 0.5, 0.0),
    ("Splash", 293, 262, 0.0, 35, 1, 0, 0.7, 0.0),
    ("East Lawn", 300, 163, 0.0, 34, 0, 0, 0.7, 0.0),   # (the Wheel Hut and the Shooting Gallery: later scavs only)
    ("Hotel", 15, 175, 0.0, 90, 1, 0, 1.4, 0.0),
    ("Backlot", 286, 68, 0.0, 44, 0, 1, 1.5, 0.0),
    ("Gate", 180, 300, 0.0, 26, 0, 0, 0.6, 0.0),
    # The Works (owner, 2026-12-23: "raiders and scavs more on outskirts and the volts troops more on inner part"): a scav and
    # a Raider in the outer rooms, moved from the Hub and the Backlot; the machine hall and round it is Volt's troops' only.
    ("Works", 130, 97, WORKS_Y + 2.0, 70, 1, 1, 1.0, 3.0),
    ("Works Inner", 158.5, 99, WORKS_Y + 2.0, 50, 0, 0, 0.0, 3.0),
]
LATER_SCAVS = {"Hub", "East Lawn"}   # no scav there at the start, but later ones still come (its trickle)
ZONE_SPOTS = {
    "Hub": [(180, 160), (200, 180), (160, 180), (180, 212), (150, 170)],
    "Frontier": [(125, 256), (150, 285), (112, 232), (134, 240)],
    "Midway": [(215, 282), (245, 262), (252, 232), (230, 240)],
    # (no AI starts at the coaster's any more, but the cover on the map was placed round them)
    "Coaster": [(80, 115), (110, 60), (150, 112), (100, 150), (150, 60)],
    "Haunted": [(41, 211), (71, 243.5), (51, 238.5)],
    "Splash": [(275, 245), (318, 240), (296, 275), (318, 210)],
    "Hotel": [(14, 180), (22, 120), (8, 230), (26, 270)],
    "Backlot": [(260, 67), (308, 66), (282, 90), (264, 80), (305, 49.5)],
    "Gate": [(165, 292), (195, 292), (180, 318)],
}
# Inside the buildings (0.40.66, owner: "that map is a sniper haven so make sure most ai stay inside"): the AI start and
# patrol here. building: (zone, [(u, v, floor)]); zone "" = only the roamers go there. Found by
# tools/park_indoor_spots.gd (walkable, roofed, spread out): run that again when a building moves or changes inside.
INDOOR_SPOTS = {
    "Food Court West": ("Hub", [(164.6, 200.7, 0.0), (158.1, 204.6, 0.0), (169.8, 204.6, 0.0)]),
    "Food Court East": ("Hub", [(196.6, 200.7, 0.0), (190.1, 204.6, 0.0), (201.8, 204.6, 0.0)]),
    "Theater": ("Hub", [(179.8, 235.9, 0.0), (192.8, 246.3, 0.0), (168.1, 246.3, 0.0), (192.8, 228.1, 0.0), (168.1, 228.1, 0.0)]),
    "Saloon": ("Frontier", [(142.6, 259.3, 0.0), (150.4, 254.1, 0.0), (150.4, 264.5, 0.0), (136.1, 254.1, 0.0)]),
    "Sheriff": ("Frontier", [(105.3, 254.7, 0.0), (100.1, 250.1, 0.0), (100.1, 257.9, 0.0)]),
    "Arcade": ("Frontier", [(89.3, 242.7, 0.0), (94.3, 246.6, 0.0), (94.5, 240.1, 0.0)]),
    "Photo Studio": ("Frontier", [(148.6, 224.0, 0.0), (156.4, 227.9, 0.0), (156.3, 220.1, 0.0), (142.1, 220.1, 0.0)]),
    "Candy Shop": ("Frontier", [(158.3, 244.7, 0.0), (163.5, 248.6, 0.0), (153.1, 247.2, 0.0)]),
    "Prize Shop": ("Midway", [(264.6, 200.0, 0.0), (272.3, 196.1, 0.0), (257.2, 201.2, 0.0), (271.1, 202.6, 0.0)]),
    "Gift Shop": ("Gate", [(164.6, 304.7, 0.0), (172.4, 308.6, 0.0), (158.1, 308.6, 0.0), (171.1, 302.1, 0.0)]),
    "Ticket Office": ("Gate", [(198.7, 306.0, 0.0), (202.6, 302.1, 0.0), (202.6, 308.6, 0.0)]),
    "Coaster Station": ("Volt", [(110.5, 134.3, 0.0), (100.1, 140.8, 0.0), (100.1, 129.1, 0.0), (119.6, 140.8, 0.0), (119.6, 129.1, 0.0)]),
    "Haunted House": ("Haunted", [(57.6, 226.3, 0.0), (38.1, 244.5, 0.0), (38.1, 208.1, 0.0), (74.5, 244.5, 0.0), (74.5, 208.1, 0.0), (56.3, 244.4, 0.0), (39.8, 227.6, 0.0), (74.5, 227.6, 0.0)]),
    "First Aid": ("Splash", [(277.2, 296.7, 0.0), (267.1, 295.4, 0.0), (286.3, 299.3, 0.0), (283.7, 294.1, 0.0)]),
    "Changing Rooms": ("Splash", [(305.9, 293.3, 0.0), (297.2, 297.1, 0.0), (298.1, 288.1, 0.0), (309.8, 288.1, 0.0)]),
    "Hotel": ("Hotel", [(17.8, 175.3, 0.0), (16.7, 259.7, 0.0), (12.7, 91.2, 0.0), (8.6, 135.3, 4.0), (7.4, 216.9, 0.0), (24.3, 114.2, 4.0), (24.3, 235.1, 4.0), (24.3, 150.6, 0.0), (24.3, 198.7, 0.0), (6.1, 158.4, 4.0), (6.1, 190.9, 4.0), (6.1, 242.9, 4.0), (6.1, 109.0, 0.0), (24.3, 132.4, 4.0)]),
    "Workshop": ("Backlot", [(263.8, 88.4, 0.0), (276.8, 74.1, 0.0), (276.8, 102.7, 0.0), (252.1, 74.8, 0.0), (252.1, 102.7, 0.0)]),
    "Control Room": ("Backlot", [(268.4, 47.9, 0.0), (254.1, 59.6, 0.0), (282.7, 59.6, 0.0), (254.1, 40.1, 0.0), (282.7, 41.4, 0.0), (269.7, 60.9, 0.0)]),
    "Warehouse": ("Backlot", [(306.4, 48.5, 0.0), (322.0, 60.2, 0.0), (322.0, 38.1, 0.0), (292.1, 60.2, 0.0), (292.1, 38.1, 0.0)]),
    "Staff Offices": ("Backlot", [(309.1, 86.5, 0.0), (296.1, 98.2, 4.0), (322.1, 98.2, 4.0), (296.1, 76.1, 4.0), (322.1, 76.1, 4.0), (309.1, 98.2, 4.0)]),
    "Wheel Hut": ("East Lawn", [(295.2, 187.4, 0.0), (304.3, 190.0, 0.0), (286.1, 190.0, 0.0)]),
    "Shooting Gallery": ("East Lawn", [(304.6, 139.3, 0.0), (312.4, 135.4, 0.0), (298.1, 134.1, 0.0), (305.9, 134.1, 0.0)]),
}
# Volt's own people (0.40.66, owner approved 2026-12-22): 8 troops round his tower, by when they come (s) and where, and
# his two guards on the tower: the top of the stairs (0), the middle balcony and the landing behind it (1).
INDOOR_SPOTS["Drop Tower"] = ("Volt", [(178, 76.5, 0.0), (182, 76.5, 0.0), (178, 87.5, 0.0), (182, 87.5, 0.0)])
# The Works, picked by hand (walkable, roofed, out of sight of the stairs down): the outer rooms (lockers, break room,
# costumes, the passages, the exit hall), then the inner part (hall floor, catwalk, winches, control, pumps).
INDOOR_SPOTS["The Works"] = ("Works", [
    (140.5, 148.5, TUNNEL_Y), (145.0, 156.0, TUNNEL_Y), (142.0, 143.0, TUNNEL_Y), (154.0, 133.5, TUNNEL_Y),
    (117.5, 132.5, TUNNEL_Y), (105.5, 126.5, TUNNEL_Y), (110.0, 120.5, TUNNEL_Y), (121.5, 152.0, TUNNEL_Y),
    (154.5, 126.0, TUNNEL_Y), (147.5, 38.5, TUNNEL_Y), (138.5, 28.0, TUNNEL_Y)])
INDOOR_SPOTS["Machine Hall"] = ("Works Inner", [
    (133.0, 115.5, WORKS_Y), (161.5, 87.0, WORKS_Y), (152.5, 94.5, WORKS_Y), (158.0, 67.5, WORKS_Y),
    (145.0, 100.5, TUNNEL_Y), (128.5, 100.5, TUNNEL_Y), (172.0, 84.5, TUNNEL_Y), (191.5, 81.5, TUNNEL_Y),
    (163.5, 53.0, TUNNEL_Y)])
INDOOR_SPOTS["Lift Hill"] = ("Volt", [(50, 48, 0.0), (54, 48, 0.0), (50, 58, 0.0)])
TROOP_POSTS = [(0, "Drop Tower"), (0, "Machine Hall"), (0, "Coaster Station"), (0, "Lift Hill"),
               (200, "Machine Hall"), (200, "Drop Tower"), (400, "Lift Hill"), (400, "Machine Hall")]
TOWER_GUARDS = [(178, 76.6, 42.0, 0), (182, 76.6, 42.0, 0), (178, 78.6, 42.0, 0),
                (182, 76.8, 21.0, 1), (178, 76.8, 21.0, 1), (186.0, 77.5, 21.0, 1)]
ROAMER_SPOTS = [(45, 160), (318, 150), (200, 42), (240, 300)]
AI_ROAMERS = 0
AI_SCAV_TOTAL = 18     # whole raid, start + later (0.40.66: 8 fewer, Volt's 8 troops came in for them)
AI_RAIDER_TOTAL = 7
# Sniper scavs (owner, 2026-12-30: "turn some of the AIs on the park into snipers? I think there should be at least 5"): five of
# the 23 scavs, the two roamers and three of the later ones, so the raid's total is the same. Each raid picks five of these
# places: (name, floor, [lookouts: u, v, facing x, z], [rests: u, v]). scripts/sniper_scout.gd walks them at random, out of sight
# at the rests, for a look at the lookouts. Found by tools/park_sniper_spots.gd; each has a way up for players and none is near
# Volt's tower. At least five places must have two lookouts out of sight of every start (smoke section `park`).
AI_SNIPERS = 5
SNIPER_SPOTS = [
    ("Lift Hill", 21.0,
     [(63.0, 57.1, 0.77, 0.64), (57.6, 60.7, 0.73, 0.68), (63.0, 54.1, 0.90, 0.44), (58.2, 57.7, 0.63, 0.78), (63.0, 50.5, 0.97, 0.24), (63.0, 45.1, 0.97, 0.25)],
     [(59.4, 45.7), (57.6, 51.7), (60.6, 51.1), (58.8, 48.7), (62.4, 45.1), (62.4, 48.7)]),
    ("Sky Wheel", 24.0,
     [(287.1, 156.1, -0.90, -0.43), (287.1, 159.7, -1.00, 0.08), (295.5, 156.1, -0.33, -0.94), (290.7, 156.1, -0.43, -0.90), (296.1, 160.3, 0.43, 0.90)],
     [(290.7, 163.9), (291.3, 157.3), (294.3, 162.7), (294.3, 159.7), (289.5, 160.9), (294.3, 156.1)]),
    ("Clock Tower", 16.0,
     [(193.0, 313.0, 0.98, 0.18), (187.0, 313.0, -0.98, 0.20), (190.5, 313.0, -0.06, 1.00)],
     [(187.5, 308.5), (192.0, 310.0), (189.5, 309.5), (189.5, 312.0), (192.0, 312.5), (187.0, 312.5)]),
    ("Slide Tower", 12.0,
     [(301.1, 243.1, -1.00, 0.04), (301.1, 246.1, -0.96, 0.28), (304.1, 243.1, -1.00, -0.05), (304.1, 246.1, -0.92, 0.39), (307.1, 243.1, -0.92, -0.40), (311.9, 243.1, -0.67, -0.74)],
     [(309.5, 249.7), (311.3, 247.3), (310.7, 244.3), (305.3, 249.1), (308.3, 246.7), (313.7, 244.3)]),
    ("Hotel North", 11.0,
     [(25.3, 146.9, 1.00, 0.09), (25.3, 122.9, 0.99, 0.15), (25.3, 134.9, 0.98, 0.18), (25.3, 153.3, 0.99, -0.15), (25.3, 105.3, 0.99, -0.13), (25.3, 164.5, 0.99, 0.16)],
     [(19.7, 130.9), (11.7, 105.3), (11.7, 131.7), (11.7, 145.3), (11.7, 151.7), (12.5, 117.3)]),
    ("Hotel South", 7.5,
     [(25.3, 195.3, 0.94, -0.33), (25.3, 183.3, 0.97, -0.25), (25.3, 201.7, 0.90, -0.44), (25.3, 171.3, 0.99, -0.14), (25.3, 236.1, 0.81, 0.59), (25.3, 208.1, 0.73, -0.69)],
     [(19.7, 236.9), (21.3, 206.5), (21.3, 199.3), (11.7, 195.3), (11.7, 201.7), (11.7, 208.1)]),
    ("Haunted House", 5.25,
     [(72.5, 244.5, 0.21, 0.98), (74.5, 207.5, 0.59, -0.81), (66.5, 244.5, 0.19, 0.98), (74.5, 238.5, 0.15, 0.99), (60.5, 244.5, 0.21, 0.98), (74.5, 213.5, 0.63, -0.78)],
     [(75.5, 227.5), (65.5, 223.5), (63.5, 230.5), (55.5, 231.5), (69.5, 228.5)]),
    # (its west end has nothing to hide behind: only the east end, by the stairs, picked by hand from the tool's list)
    ("Coaster Station", 4.5,
     [(120.9, 134.3, 0.77, -0.63), (117.7, 134.3, 0.57, -0.82), (114.5, 134.3, 0.48, -0.88)],
     [(118.5, 143.9), (120.0, 145.0), (115.3, 145.5), (115.3, 141.5)]),
]
AI_LOOKS = {"sniper": "res://scenes/sniper_scout.tscn"}


def ai():
    for name, *_ in AI_ZONES:
        for u, v in ZONE_SPOTS.get(name, []):
            x, z = G(u, v)
            enemy_spawns.append((x, 0.0, z, name, ""))
    for building, (zone, spots) in INDOOR_SPOTS.items():
        for u, v, y in spots:
            x, z = G(u, v)
            enemy_spawns.append((x, y, z, zone, building))
    for u, v in ROAMER_SPOTS:
        x, z = G(u, v)
        enemy_spawns.append((x, 0.0, z, "", ""))


def spawner_meta():
    zones = ", ".join(
        f'{{"name": "{n}", "center": Vector3({fmt(G(u, v)[0])}, {fmt(y)}, {fmt(G(u, v)[1])}), "radius": '
        f'{fmt(r)}, "scavs": {s}, "raiders": {rd}, "trickle": {fmt(t)}'
        + (f', "height": {fmt(h)}' if h else "") + (', "later_scavs": true' if n in LATER_SCAVS else "") + "}"
        for n, u, v, y, r, s, rd, t, h in AI_ZONES)
    # (0.40.26, owner picked "Riptide-like start, trickle in" 2026-12-18: 27 AI at 0:00 jumped him at his spawn) the
    # zones start 6 scavs + 2 Raiders (and the snipers); the rest of the same totals come in over the raid
    # (0.40.56, owner: 2 Raiders each at 3:20 and 6:40 and 1 at 9:00; one each time only made 5 of the 7)
    # (one crew for each zone the posts are in: a troop keeps to its own zone's buildings)
    crews = {}
    for when, where in TROOP_POSTS:
        crews.setdefault(INDOOR_SPOTS[where][0], []).append(f'[{when}, "{where}"]')
    troops = ", ".join(f'{{"scene": "res://scenes/troop_volt.tscn", "zone": "{zone}", "posts": [{", ".join(posts)}]}}'
                       for zone, posts in crews.items())
    scavs = AI_SCAV_TOTAL
    raiders = AI_RAIDER_TOTAL
    looks = ", ".join(f'"{k}": "{v}"' for k, v in AI_LOOKS.items())
    return (f'metadata/spawner = {{"zones": [{zones}], "roamers": {AI_ROAMERS}, "snipers": {AI_SNIPERS}, '
            f'"initial_count": 0, "scav_keys": {{"count_room_key": 0.02}}, "bosses": [{VOLT}], "looks": {{{looks}}}, "max_alive": 32, "shelter": true, '
            f'"troops": [{troops}], "indoor_chance": 0.9, "scav_budget": {scavs}, '
            f'"raider_budget": {raiders}, "scav_interval_min": 25.0, "scav_interval_max": 40.0, '
            f'"raider_times": PackedFloat32Array(200, 200, 400, 400, 540), "min_distance_from_player": 40.0}}')


# Volt (0.40.21, owner OK'd 2026-12-12): the sniper boss on the four perches, his two spotters on the ground below him.
VOLT = ('{"perches": true, "guards": 2, "chance": 1.0, "scene": "res://scenes/boss_volt.tscn", '
        '"guard_scene": "res://scenes/spotter_volt.tscn", "guard_names": ["Volt\'s Spotter", "Volt\'s Spotter"], '
        '"tower_guards": ["shotgun", "smg"], "tower_guard_scene": "res://scenes/guard_volt.tscn"}')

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
        box_meta.append(list(box_meta[i]))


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
                    box(bu0, 0, bv0, bu1, h, bv1, rng.choice(colours), solid=False, kind="town_wall")
                    box(bu0 + 0.6, h, bv0 + 0.6, bu1 - 0.6, h + 0.8, bv1 - 0.6, "far_roof", solid=False, kind="town_roof")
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
                box(a0, LAKE_BED, b0, a1, LAKE_Y, b1, "water", solid=False, kind="far_water")
            else:
                box(a0, -0.4, b0, a1, -0.02, b1, "field", solid=False, kind="field")
    # A road round the fence (the park's ring road), and the bus loop's road going on south.
    with kinded("road"):
        box(-20, -0.3, -20, -6, 0.0, M + 20, "asphalt", solid=False)                 # west
        box(-20, -0.3, M + 6, FAR_WATER[0], 0.0, M + 20, "asphalt", solid=False)    # south
        box(-20, -0.3, -20, FAR_WATER[0], 0.0, -6, "asphalt", solid=False)           # north, under the highway
        box(150, -0.3, M + 20, 164, 0.0, M + 700, "asphalt", solid=False)            # the road south into town
        box(-700, -0.3, 160, -20, 0.0, 174, "asphalt", solid=False)                   # the road west to the city
    # The highway goes on both ways (deck, parapets, piers; over the water on the east).
    for a0, a1 in ((-OUT_R, 0.0), (M, M + OUT_R)):
        box(a0, 7.0, 2.0, a1, 8.0, 20.0, "concrete", solid=False, kind="highway_deck")
        box(a0, 8.0, 2.0, a1, 9.0, 2.6, "concrete", solid=False, kind="parapet")
        box(a0, 8.0, 19.4, a1, 9.0, 20.0, "concrete", solid=False, kind="parapet")
        u = a0 + 12
        while u < a1:
            low = LAKE_BED if FAR_WATER[0] < u < FAR_WATER[2] else 0.0
            for v in (3.5, 16.5):
                box(u - 0.8, low, v - 0.8, u + 0.8, 7.0, v + 0.8, "concrete", solid=False, kind="pier")
            u += 36
    for u, v, col in ((-60, 6, "car_a"), (-210, 14, "car_b"), (420, 13, "car_b"), (700, 7, "car_a"), (-480, 8, "yellow")):
        box(u - 4, 9.0, v - 1.3, u + 4, 11.8, v + 1.3, col, solid=False, kind="truck")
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
        box(u - w / 2, 0, v - w / 2, u + w / 2, h, v + w / 2, rng.choice(("far_wall", "concrete", "steel", "far_wall")), solid=False,
            kind="skyline")
        box(u - w / 2 + 2, h, v - w / 2 + 2, u + w / 2 - 2, h + 4, v + w / 2 - 2, "far_roof", solid=False, kind="skyline_roof")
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
            obox(hu, height * step / 3 + height / 6, hv, width * f, height / 3, 260 * f, yaw, "hill", solid=False, kind="hill")
    # Keep players in: an invisible wall over the fence, up past anything they can climb (not drawn). It stops
    # people only (`bars`; hitbox sweep, 2026-12-23): bullets hit it and left their marks hanging in the sky.
    for u0, v0, u1, v1 in ((-0.4, -0.4, 0.2, M + 0.4), (M - 0.2, -0.4, M + 0.4, M + 0.4),
                           (-0.4, -0.4, M + 0.4, 0.2), (-0.4, M - 0.2, M + 0.4, M + 0.4)):
        x, z = G((u0 + u1) / 2, (v0 + v1) / 2)
        _add((x, (LAKE_BED + 80) / 2, z, u1 - u0, 80 - LAKE_BED, v1 - v0, 0.0, 0.0, C["fence"], 3), "boundary")
        bars.append((*boxes[-1][:6], 0.0))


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
    # (park cover round) The Splash Zone's sunken pools: swim water over the deep part, a clear blue surface over the
    # tiles (the same kind of material as the lake's, so no new shader).
    if pools:
        subs += ['[sub_resource type="StandardMaterial3D" id="pool_mat"]', "transparency = 1",
                 "albedo_color = Color(0.2, 0.52, 0.6, 0.62)", "roughness = 0.08", "metallic_specular = 0.7", ""]
    for i, (pu0, pv0, pu1, pv1, y, d0, d1, bottom) in enumerate(pools):
        x, z = G((pu0 + pu1) / 2, (d0 + d1) / 2)
        out += [f'[node name="Swim{i + 1}" type="Area3D" parent="Level"]',
                f"transform = Transform3D(1, 0, 0, 0, 1, 0, 0, 0, 1, {fmt(x)}, {fmt(y)}, {fmt(z)})",
                'script = ExtResource("10_swim")', f"size = Vector3({fmt(pu1 - pu0)}, {fmt(y - bottom + 1.0)}, {fmt(d1 - d0)})", ""]
        x, z = G((pu0 + pu1) / 2, (pv0 + pv1) / 2)
        subs += [f'[sub_resource type="PlaneMesh" id="pool_mesh{i}"]', f"size = Vector2({fmt(pu1 - pu0)}, {fmt(pv1 - pv0)})", ""]
        out += [f'[node name="PoolWater{i + 1}" type="MeshInstance3D" parent="Level"]',
                f"transform = Transform3D(1, 0, 0, 0, 1, 0, 0, 0, 1, {fmt(x)}, {fmt(y)}, {fmt(z)})",
                f'mesh = SubResource("pool_mesh{i}")', 'material_override = SubResource("pool_mat")', "cast_shadow = 0", ""]
    return subs, out


# ---------------------------------------------------------------- the art pass: which model draws what

# Groups that run across the map (the edge fence, the highway, the lake walk...): each of their boxes goes to the
# model it stands in; every other group is drawn whole by the model its middle is in.
LINEAR_GROUPS = ("fence", "highway", "lake_walk", "monorail", "flume", "hotel_garden")


def _box_bounds(b):
    cx, cy, cz, sx, sy, sz, yaw, pitch = b[:8]
    if yaw or pitch:
        r = 0.5 * math.sqrt(sx * sx + sy * sy + sz * sz)
        return cx - r, cz - r, cx + r, cz + r
    return cx - sx / 2, cz - sz / 2, cx + sx / 2, cz + sz / 2


def assign_models():
    """Each drawn box's model (None for the ground's paint and anything never drawn); the openings' models."""
    ground = set(ground_paint)
    spans = {}
    for i, (b, (forced, kind, group, gid)) in enumerate(zip(boxes, box_meta)):
        if gid and not forced and group not in LINEAR_GROUPS:
            x0, z0, x1, z1 = _box_bounds(b)
            s0 = spans.setdefault(gid, [x0, z0, x1, z1])
            s0[:] = [min(s0[0], x0), min(s0[1], z0), max(s0[2], x1), max(s0[3], z1)]
    group_model = {gid: region((sp[0] + sp[2]) / 2 + HALF, (sp[1] + sp[3]) / 2 + HALF) for gid, sp in spans.items()}
    out = []
    for i, (b, (forced, kind, group, gid)) in enumerate(zip(boxes, box_meta)):
        if b[9] not in (0, 1) or i in ground:
            out.append(None)
        elif forced:
            out.append(forced)
        elif gid in group_model:
            out.append(group_model[gid])
        else:
            out.append(region(b[0] + HALF, b[2] + HALF))
    for o in openings:
        if not o[0]:
            o[0] = group_model.get(o[8]) or region((o[3] + o[4]) / 2 + HALF if o[1] == "x" else o[2] + HALF,
                                                   o[2] + HALF if o[1] == "x" else (o[3] + o[4]) / 2 + HALF)
    return out


# Model origins pinned (park cover, 2026-12-19): the make_park_<zone>.py scripts place some pieces (false fronts,
# boards, signs) in hard-coded local metres ("x = u - 65, z = v - 233"), so a model's origin must not move when its
# box set (and so its middle) changes. New models fall back to the middle of their boxes.
MODEL_ORIGIN = {"park_backlot": (119, -121), "park_coaster": (-40, -83), "park_drop_tower": (0, -98),
                "park_east": (98, -4), "park_frontier": (-41, 77), "park_gate": (1, 130), "park_highway": (0, -165),
                "park_hotel": (-153, 0), "park_hub": (-10, -8), "park_lake": (157, 35), "park_midway": (62, 76),
                "park_north": (53, -91), "park_north_west": (-90, -94), "park_outside_e": (1030, 0),
                "park_outside_n": (-325, -1030), "park_outside_s": (-348, 1030), "park_outside_w": (-1030, -33),
                "park_parking": (0, 155), "park_sky_wheel": (97, -8), "park_splash": (112, 91), "park_tunnel": (-37, -86),
                "park_west": (-115, 53)}


# Hitboxes that follow the drawing (2026-12-22): art_source/scripts/park_shapes.py keeps, for each rock, hedge, vehicle,
# shop, railing..., the triangles make_park.py drew for its box. Those boxes don't collide any more: people and shots meet
# the drawing (`shaped`), or for see-through things (`shots`) the box still stops people (`bars`) and shots go through the
# gaps. After changing any such piece: run this, make_park.py <model>, then this again (a moved piece keeps its plain box
# until then; `main` says how many).
SHAPES_DIR = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "art_source", "scripts")
shaped, shots, bars = [], [], []      # corner points (three a triangle), and [x, y, z, size x, y, z, yaw] boxes
unshaped = []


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


def shape_boxes(owner, origins, drawn):
    """The boxes with a drawn hitbox stop colliding (flag 3) and their triangles go to `shaped` / `shots`."""
    sys.path.insert(0, SHAPES_DIR)
    import park_shapes
    if not os.path.exists(park_shapes.PATH):
        return drawn
    with open(park_shapes.PATH) as f:
        known = json.load(f)
    out = list(drawn)
    for i, (b, m) in enumerate(zip(boxes, owner)):
        if m not in known or m not in origins or drawn[i][9] not in (2, 3):
            continue
        ox, oz = origins[m]
        row = {"kind": box_meta[i][1], "pos": [round(b[0] - ox, 3), round(b[1], 3), round(b[2] - oz, 3)],
               "size": [round(v, 3) for v in b[3:6]], "yaw": round(b[6], 3), "pitch": round(b[7], 3), "solid": b[9] == 1}
        if not park_shapes.wanted(row):
            continue
        shape = known[m].get(park_shapes.key(row))
        if shape is None:
            unshaped.append((m, row["kind"]))
            continue
        tris = park_shapes.triangles(shape, (b[0], b[1], b[2]))
        out[i] = b[:9] + (3,)
        if row["kind"] in park_shapes.OPEN and not b[7]:
            shots.extend(tris)
            bars.append((*b[:6], b[6]))
        else:
            shaped.extend(tris)
    for m, shapes in sorted(known.items()):          # (the zone's own dressing: girders, frames, braces)
        if m in origins and "details" in shapes:
            shaped.extend(park_shapes.triangles(shapes["details"], (origins[m][0], 0.0, origins[m][1])))
    return out


def write_models(owner):
    """art_source/buildings/<model>.json for every model, park_ground.json for the ground; returns
    {model: origin (x, z)} and the boxes with the flags the scene gets (a model's boxes hidden once it's built)."""
    names = {i: n for n, i in C.items()}
    os.makedirs(MODEL_JSON_DIR, exist_ok=True)
    members = {}
    for i, m in enumerate(owner):
        if m:
            members.setdefault(m, []).append(i)
    origins = {}
    for m, ids in sorted(members.items()):
        xs = [v for i in ids for v in _box_bounds(boxes[i])[0::2]]
        zs = [v for i in ids for v in _box_bounds(boxes[i])[1::2]]
        ox, oz = round((min(xs) + max(xs)) / 2), round((min(zs) + max(zs)) / 2)
        ox, oz = MODEL_ORIGIN.get(m, (ox, oz))
        origins[m] = (ox, oz)
        bx0, bz0, bx1, bz1 = min(xs) - 1.0, min(zs) - 1.0, max(xs) + 1.0, max(zs) + 1.0
        rows = []
        for i in ids:
            b = boxes[i]
            forced, kind, group, gid = box_meta[i]
            rows.append({"pos": [round(b[0] - ox, 3), round(b[1], 3), round(b[2] - oz, 3)],
                         "size": [round(v, 3) for v in b[3:6]], "yaw": round(b[6], 3), "pitch": round(b[7], 3),
                         "colour": names[b[8]], "solid": b[9] == 1, "kind": kind, "group": group, "gid": gid})
        opens = [{"axis": o[1], "at": round(o[2] - (oz if o[1] == "x" else ox), 3),
                  "a0": round(o[3] - (ox if o[1] == "x" else oz), 3), "a1": round(o[4] - (ox if o[1] == "x" else oz), 3),
                  "y0": round(o[5], 3), "y1": round(o[6], 3), "t": o[7], "gid": o[8], "kind": o[9],
                  "door": o[10] < 0.05}
                 for o in openings if o[0] == m]
        inside = [[round(r[0] - ox, 3), round(r[1], 3), round(r[2] - oz, 3), round(r[3] - ox, 3), round(r[4], 3),
                   round(r[5] - oz, 3), r[6]] for r in rooms if r[3] > bx0 and r[0] < bx1 and r[5] > bz0 and r[2] < bz1]
        with open(os.path.join(MODEL_JSON_DIR, m + ".json"), "w") as f:
            f.write('{"note": "Generated by tools/gen_park.py: the gray-box pieces this model draws, in Godot space (y up, '
                    '-z north) relative to the model\'s origin.",\n"map": "park",\n'
                    f'"origin": [{ox}, 0, {oz}],\n"openings": [\n' + ",\n".join(json.dumps(o) for o in opens) + '\n],\n'
                    '"rooms": [\n' + ",\n".join(json.dumps(r) for r in inside) + '\n],\n'
                    '"boxes": [\n' + ",\n".join(json.dumps(r) for r in rows) + "\n]}\n")
    paint_rows = [{"pos": [round(boxes[i][0], 3), round(boxes[i][1], 3), round(boxes[i][2], 3)],
                   "size": [round(v, 3) for v in boxes[i][3:6]], "yaw": round(boxes[i][6], 3),
                   "colour": names[boxes[i][8]]} for i in ground_paint]
    floors = [[round(r[0], 3), round(r[2], 3), round(r[3], 3), round(r[5], 3), r[6]] for r in rooms if abs(r[1]) < 0.05]
    # the footpaths as lines with round joins, and the Hub's round plaza (its paint is too thin to be a box)
    path_rows = [{"points": [list(G(u, v)) for u, v in pts], "width": w} for pts, w in PATHS]
    plazas = [[*G(180, 180), 21.0]]
    with open(GROUND_JSON, "w") as f:
        f.write('{"note": "Generated by tools/gen_park.py: the flat paint on the park\'s ground (Godot metres) and the '
                'ground-floor rooms (x0, z0, x1, z1), for art_source/scripts/make_park.py ground.",\n'
                f'"size": {fmt(M)},\n"paths": {json.dumps(path_rows)},\n"plazas": {json.dumps(plazas)},\n'
                '"paint": [\n' + ",\n".join(json.dumps(r) for r in paint_rows) + '\n],\n'
                '"footprints": ' + json.dumps([[round(G(f[0], f[1])[0], 3), round(G(f[0], f[1])[1], 3), round(G(f[2], f[3])[0], 3),
                                                round(G(f[2], f[3])[1], 3)] for f in footprints]) + ',\n'
                '"rooms": [\n' + ",\n".join(json.dumps(r) for r in floors) + "\n]}\n")
    built = {m for m in members if os.path.exists(model_path(m))}
    ground_built = os.path.exists(GROUND_MASK)
    ground = set(ground_paint)
    out = []
    for i, b in enumerate(boxes):
        hide = (owner[i] in built) or (i in ground and ground_built)
        out.append(b[:9] + ({1: 2, 0: 3}[b[9]],) if hide and b[9] in (0, 1) else b)
    return origins, built, shape_boxes(owner, origins, out)


# The room over the extracts under a roof (m): their masts are made to fit (ExtractZone.headroom).
EXTRACT_ROOM = {"StaffTunnel": 3.2, "Monorail": 3.3}


LOCKED_PLACES = {"CountRoom"}   # (loot behind a key door)


def write_scene():
    origins, built, drawn = write_models(assign_models())
    shown = sorted(built)
    xs, zs, hs, cells = terrain()
    subs, lake = lake_nodes()
    scenes = {"crate": "res://scenes/loot_crate.tscn", "locker": "res://scenes/loot_locker.tscn",
              "safe": "res://scenes/loot_safe.tscn", "ladder": "res://scenes/ladder.tscn",
              "door": "res://scenes/key_door.tscn"}
    out = ["[gd_scene format=3]", "",
           '[ext_resource type="Script" path="res://scripts/box_map.gd" id="1_boxmap"]',
           '[ext_resource type="PackedScene" path="res://scenes/extract_zone.tscn" id="2_extract"]',
           '[ext_resource type="Script" path="res://scripts/map_switch.gd" id="9_switch"]',
           '[ext_resource type="Script" path="res://scripts/swim_zone.gd" id="10_swim"]']
    ids = {}
    for n, (kind, p) in enumerate(scenes.items(), start=3):
        ids[kind] = f"{n}_{kind}"
        out.append(f'[ext_resource type="PackedScene" path="{p}" id="{ids[kind]}"]')
    ground_built = os.path.exists(GROUND_MASK)
    if ground_built:     # (art pass: the paved, path, asphalt and lawn ground, assets/materials/park_ground.tres)
        out.append('[ext_resource type="Material" path="res://assets/materials/park_ground.tres" id="12_ground"]')
    if shown:
        out.append('[ext_resource type="Script" path="res://scripts/pixel_model.gd" id="m_pixel"]')
    for m in shown:
        out.append(f'[ext_resource type="PackedScene" path="res://assets/models/buildings/{m}.glb" id="m_{m}"]')
    out += [""] + subs
    out += ["; Generated by tools/gen_park.py: edit that script and re-run it, don't edit this file.", "",
            '[node name="Park" type="Node3D"]',
            'metadata/map_name = "The Park"',
            spawner_meta(),
            'metadata/raid = {"raid_time": 720.0}',
            'metadata/look = "res://assets/looks/sunset_park.tres"',
            minimap_meta(),
            "",
            '[node name="Level" type="Node3D" parent="."]', "",
            '[node name="Blocks" type="StaticBody3D" parent="Level"]',
            'script = ExtResource("1_boxmap")',
            "colors = PackedColorArray(" + ", ".join(f"{fmt(r)}, {fmt(g)}, {fmt(b)}, 1" for _, (r, g, b) in COLOURS) + ")",
            "boxes = PackedFloat32Array(" + ", ".join(fmt(v) for b in drawn for v in b) + ")",
            "colour_names = PackedStringArray(" + ", ".join(f'"{name}"' for name, _ in COLOURS) + ")",
            f"terrain_colour = {C['paving']}"] + (
            ["prop_boxes = PackedFloat32Array(" + ", ".join(fmt(v) for b in prop_boxes for v in b) + ")"]
            if prop_boxes else []) + (
            ["bar_boxes = PackedFloat32Array(" + ", ".join(fmt(v) for b in bars for v in b) + ")"] if bars else []) + [
            line for name, corners in (("shaped", shaped), ("shot", shots)) if corners for pts, ids in [mesh(corners)]
            for line in (f"{name}_points = PackedVector3Array(" + ", ".join(v for p in pts for v in p) + ")",
                         f"{name}_indices = PackedInt32Array(" + ", ".join(str(k) for k in ids) + ")")] + (['ground_material = ExtResource("12_ground")'] if ground_built else []) + [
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
    if shown:
        out += ['[node name="Models" type="Node3D" parent="Level"]', ""]
    for m in shown:
        out += [f'[node name="{m}" parent="Level/Models" instance=ExtResource("m_{m}")]',
                f"transform = {xform(origins[m][0], 0.0, origins[m][1])}", 'script = ExtResource("m_pixel")', ""]
    out += ['[node name="Ladders" type="Node3D" parent="Level"]', ""]
    for i, (x, y, z, yaw, height, place, made, hook) in enumerate(ladders):
        out += [f'[node name="Ladder{i + 1}" parent="Level/Ladders" instance=ExtResource("{ids["ladder"]}")]',
                f"transform = {xform(x, y, z, yaw)}", f"height = {fmt(height)}"]
        out += [f"made_of = {made}"] * (made > 0) + ["hooked = true"] * hook + [f'metadata/place = "{place}"', ""]
    out += ['[node name="Loot" type="Node3D" parent="."]', ""]
    for name, kind, x, y, z, yaw, table, place, look in loot:
        x, z = x + LOOT_NUDGE.get(name, (0, 0))[0], z + LOOT_NUDGE.get(name, (0, 0))[1]
        if look == "chest":      # (its open lid leans back 8 cm past its box, into the wall)
            x, z = x - 0.1 * math.sin(math.radians(yaw)), z - 0.1 * math.cos(math.radians(yaw))
        out += [f'[node name="{name}" parent="Loot" instance=ExtResource("{ids[kind]}")]',
                f"transform = {xform(x, y, z, yaw)}", f'metadata/place = "{place}"']
        out += ([f'metadata/look = "{look}"'] if look else [])
        out += [f'loot_table = "{table}"'] if table != kind else []
        out += (["metadata/locked = true"] if place in LOCKED_PLACES else []) + [""]   # (behind a key door: the AI leave it)
    out += ['[node name="KeyDoors" type="Node3D" parent="."]', ""]
    for name, x, y, z, yaw, key, place, width in key_doors:     # (a door leaf filling the doorway, a bit wider than it)
        out += [f'[node name="{name}" parent="KeyDoors" instance=ExtResource("{ids["door"]}")]',
                f"transform = {xform(x, y, z, yaw)}", f'key = "{key}"', f"size = Vector3({fmt(width + 0.2)}, 2.5, 0.12)",
                f'metadata/place = "{place}"', ""]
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
    for i, (x, y, z, zone, building) in enumerate(enemy_spawns):
        out += [f'[node name="EnemySpawn{i + 1}" type="Marker3D" parent="EnemySpawns"]', f"transform = {xform(x, y + 0.1, z)}"]
        out += [f'metadata/zone = "{zone}"'] if zone else []
        out += ([f'metadata/building = "{building}"', "metadata/indoor = true"] if building else []) + [""]
    for i, (x, y, z, fx, fz, (gx, gz)) in enumerate(perches):
        # (0.40.21: "ground" is where Volt's spotters keep watch while he is up there)
        out += [f'[node name="Perch{i + 1}" type="Marker3D" parent="EnemySpawns"]', f"transform = {xform(x, y + 0.3, z)}",
                "metadata/perch = true", f"metadata/face = Vector3({fx}, 0, {fz})",
                f"metadata/ground = Vector3({fmt(gx)}, 0, {fmt(gz)})", ""]
    for i, (x, z, y, fx, fz, kind) in enumerate(volt_spots):
        out += [f'[node name="VoltSpot{i + 1}" type="Marker3D" parent="EnemySpawns"]', f"transform = {xform(x, y + 0.3, z)}",
                f'metadata/volt_spot = "{kind}"', f"metadata/face = Vector3({fx}, 0, {fz})", ""]
    for i, (u, v, y, post) in enumerate(TOWER_GUARDS):
        x, z = G(u, v)
        out += [f'[node name="VoltGuardSpot{i + 1}" type="Marker3D" parent="EnemySpawns"]', f"transform = {xform(x, y + 0.3, z)}",
                f"metadata/volt_guard = {post}", ""]
    def packed(points):
        return "PackedVector3Array(" + ", ".join(f"{fmt(round(c, 2))}" for p in points for c in p) + ")"
    for i, (what, y, lookouts, rests) in enumerate(SNIPER_SPOTS):
        x, z = G(*lookouts[0][:2])
        out += [f'[node name="SniperSpot{i + 1}" type="Marker3D" parent="EnemySpawns"]', f"transform = {xform(x, y + 0.3, z)}",
                f'metadata/sniper_spot = "{what}"',
                "metadata/lookouts = " + packed((G(u, v)[0], y, G(u, v)[1]) for u, v, _, _ in lookouts),
                "metadata/ways = " + packed((fx, 0, fz) for _, _, fx, fz in lookouts),
                "metadata/rests = " + packed((G(u, v)[0], y, G(u, v)[1]) for u, v in rests), ""]
    with open(OUT, "w") as f:
        f.write("\n".join(out))


def main():
    edges()
    with modeled("park_hotel"):
        hotel()
        monorail()
    gate()
    paths()
    hub()
    with modeled("park_tunnel"):
        staff_tunnel()
    frontier()
    theater()
    midway()
    stalls()
    haunted_house()
    west_rides()
    with modeled("park_coaster"):
        coaster()
    with modeled("park_drop_tower"):
        drop_tower()
    with modeled("park_sky_wheel"):
        sky_wheel()
    stunt_arena()
    backlot()
    splash_zone()
    fillers()
    dress()
    move_carts()
    extract_cover()
    open_ground()
    outside()
    ai()
    settle_tops()
    lift_ground_floors()
    write_scene()
    solid = sum(1 for b in boxes if b[9] in (1, 2))
    print(f"park hitboxes: {len(shaped) // 3} triangles that follow the drawing, {len(shots) // 3} for shots only over "
          f"{len(bars)} boxes; {len(unshaped)} pieces keep their box")
    print(f"park: {len(boxes)} boxes ({solid} solid, ~{solid * 12} collision triangles), {len(loot)} loot, "
          f"{len(ladders)} ladders, {len(extracts)} extracts, {len(player_spawns)} player spawns, "
          f"{len(enemy_spawns)} enemy spawns, {len(perches)} perches -> {os.path.normpath(OUT)}")


if __name__ == "__main__":
    main()
