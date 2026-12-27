"""The park's models and ground (map 3, The Park, art step 1: the pipeline and a full base texture pass).

The gray box is the truth (tools/gen_park.py): every box still collides exactly as before. The generator writes each
model's boxes to art_source/buildings/<model>.json (with a `kind`, a `group` and its number `gid`, the openings cut in
the walls and the rooms' inside volumes) and hides them once assets/models/buildings/<model>.glb exists. This script
draws them: every box by its kind first, its colour second, with a fallback by colour so nothing is ever left
untextured. It borrows make_building.py's mesh builder, pixel painting, light bake and .glb writer (as Riptide does);
the textures are the park's own kit (park_kit.py, its own atlas assets/textures/park_atlas.png, material
assets/materials/park_atlas.tres), so Frontlines and Riptide never change.

Nothing is drawn that a person can walk into without a gray box behind it: details are boxes' own faces cut into
pieces (plinths, shop fronts, bands: no overlapping faces, so nothing flickers), frames 4 cm proud of a wall, sills
6 cm. Faces pressed against other boxes are left out, faces lying on other faces are dropped or cut (drop_buried).
UVs run in world metres (16 px/m, the same as Riptide), along each face's own edges, so turned and sloped boxes don't
stretch.

    python3 art_source/scripts/make_park.py <model> [<model> ...]   (park_hub, park_midway... see art_source/buildings)
    python3 art_source/scripts/make_park.py all                     (every model, then the ground)
    python3 art_source/scripts/make_park.py ground                  (the ground's mask and material only: park_ground.py)
then re-run tools/gen_park.py (it hides the gray boxes once the .glb exists) and import.

Adding a zone's set-pieces (later steps): write art_source/scripts/make_park_<zone>.py for model park_<zone>
(park_midway -> make_park_midway.py). It is imported before the model is drawn and may define:
    KIT additions     park_kit.KIT["pk_<name>"] = painter (a Canvas painter, 64 x 64 px = 4 x 4 m)
    STYLES            {kind: fn(m, row) -> True if it drew the row}: tried before the base style
    def details(m)    extra geometry after the base pass (m.box(...), m.rects(...), m.data, m.rows_of(kind))
Rows carry `kind`, `group` and `gid` (one booth, one shop...), so a set-piece can find "every booth" or "this shop".
"""
import importlib
import json
import math
import os
import random
import sys

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import make_building as mb   # noqa: E402
import bake_light            # noqa: E402
import park_kit as K         # noqa: E402
import park_themes as T      # noqa: E402  (the themed ground and room looks: registers their kit textures)
import built_from            # noqa: E402  (which gray box each model was drawn from, for the smoke test)
import park_props            # noqa: E402  (the generic props everywhere: rockwork, vehicles, fences...)
from make_building import Builder, uv_fit, dot, cross, v_sub, v_add, v_scale, norm, rot   # noqa: E402
from make_riptide import drop_buried   # noqa: E402

ROOT = mb.ROOT
BUILD_DIR = os.path.join(ROOT, "art_source", "buildings")
TILE = 4.0                  # metres a kit texture covers (64 px: 16 px/m)
FAR_TILE = 8.0              # the land and hills outside the fence (seen from far off)
GROUND_PX = 2               # the ground mask's pixels a metre
MASONRY = ("pk_block_sand", "pk_block_grey", "pk_block_buff")

# What a box's colour is drawn as when nothing more is known (every colour of the generator has one).
BY_COLOUR = {
    "paving": "pk_paving", "path": "pk_path", "asphalt": "pk_asphalt", "lawn": "pk_lawn", "bush": "pk_bush",
    "concrete": "pk_concrete", "wall": "pk_block_sand", "wood": "pk_planks", "metal": "pk_steel_grey",
    "steel": "pk_steel_blue", "red": "pk_steel_red", "yellow": "pk_steel_yellow", "teal": "pk_steel_teal",
    "purple": "pk_steel_purple", "roof": "pk_roof_tar", "fence": "pk_corr_fence", "car_a": "pk_car_red",
    "car_b": "pk_car_blue", "water": "pk_water", "pool": "pk_pool", "rock": "pk_rock", "hedge": "pk_hedge",
    "field": "pk_field", "hill": "pk_hill", "far_wall": "pk_town_a", "far_roof": "pk_town_roof",
}
# Walls (outside faces) by colour; "wall" is masonry, picked per building.
WALL_OUT = {"wood": "pk_siding_wood", "red": "pk_brick", "teal": "pk_siding_teal", "purple": "pk_siding_purple",
            "yellow": "pk_siding_yellow", "concrete": "pk_conc_block", "steel": "pk_steel_blue", "metal": "pk_corr",
            "fence": "pk_corr_fence", "car_a": "pk_tyres"}
PAINTED = {"red": "red", "yellow": "yellow", "teal": "teal", "purple": "purple", "car_a": "red", "car_b": "teal",
           "wall": "grey", "wood": "grey", "metal": "grey", "steel": "teal", "concrete": "grey"}
CAR = {"car_a": "pk_car_red", "car_b": "pk_car_blue", "wall": "pk_car_white", "metal": "pk_car_white",
       "yellow": "pk_car_yellow", "teal": "pk_car_teal", "red": "pk_car_red"}
CONT = {"red": "pk_cont_red", "teal": "pk_cont_teal", "metal": "pk_cont_grey", "steel": "pk_cont_blue",
        "car_a": "pk_cont_red", "car_b": "pk_cont_blue", "yellow": "pk_cont_grey"}
STEEL = {"red": "pk_steel_red", "yellow": "pk_steel_yellow", "teal": "pk_steel_teal", "purple": "pk_steel_purple",
         "steel": "pk_steel_blue", "metal": "pk_steel_grey", "wall": "pk_steel_white", "concrete": "pk_concrete",
         "wood": "pk_wood_dark", "car_a": "pk_steel_red", "car_b": "pk_steel_blue"}
FLOOR_KINDS = ("floor", "roof", "landing", "platform", "balcony", "deck", "ceiling", "highway_deck", "pier_deck",
               "pontoon", "bumper_floor", "stage", "platform_edge")
WALL_KINDS = ("wall", "facade", "parapet", "garden_wall", "tower", "roof_plant")
SEE_THROUGH_KINDS = ("bush", "swing_chain", "wheel_spoke", "marking", "pool_water", "wave_water", "flume_water",
                     "far_water", "cart_awning", "windmill_blade")
INSIDE_BACKLOT = ("control_room", "warehouse", "workshop", "staff_offices")


# ------------------------------------------------------------------------------------------------ uv
def uv_face(origin, tile=TILE):
    """World-metre UVs along a face's own edges (no stretch on turned or sloped boxes), anchored in the world (the
    model's origin added back) so neighbouring faces and models line up."""
    ox, oz = origin

    def f(pts, n):
        if abs(n[1]) > 0.7:
            e1 = v_sub(pts[1], pts[0])
            e2 = v_sub(pts[-1], pts[0])
            r = e1 if abs(e1[0]) + 1e-6 >= abs(e2[0]) else e2
            r = norm((r[0], 0.0, r[2])) if abs(r[0]) + abs(r[2]) > 1e-6 else (1.0, 0.0, 0.0)
            if r[0] < -1e-6 or (abs(r[0]) < 1e-6 and r[2] < 0):
                r = v_scale(r, -1.0)
            up = norm(cross(n, r))
        else:
            up = (0.0, 1.0, 0.0)
            r = norm(cross(up, n))
            up = norm(cross(n, r))
            if up[1] < 0:
                up = v_scale(up, -1.0)
        return [(dot((p[0] + ox, p[1], p[2] + oz), r) / tile, dot((p[0] + ox, p[1], p[2] + oz), up) / tile) for p in pts]
    return f


# ------------------------------------------------------------------------------------------------ the model
class ParkModel:
    def __init__(self, name, data):
        self.name, self.data = name, data
        self.origin = (data["origin"][0], data["origin"][2])
        self.b = Builder()
        self.rng = random.Random(name)
        self.outside = name.startswith("park_outside")
        self.cell = 64.0 if self.outside else 4.0
        self.solid, self.grid = [], {}
        for r in data["boxes"]:
            if r["pitch"] or r["yaw"] % 90 or r.get("kind") in SEE_THROUGH_KINDS or r["colour"] in ("water", "bush"):
                continue
            c, s = r["pos"], r["size"]
            if r["yaw"] % 180:
                s = (s[2], s[1], s[0])
            bb = tuple(c[k] - s[k] / 2 for k in range(3)) + tuple(c[k] + s[k] / 2 for k in range(3))
            self._index(len(self.solid), bb)
            self.solid.append(bb)
        self.rooms = [tuple(r) for r in data.get("rooms", [])]
        self.openings = data.get("openings", [])
        self.paths = []
        gpath = os.path.join(BUILD_DIR, "park_ground.json")
        if os.path.exists(gpath):
            g = json.load(open(gpath))
            for p in g["paths"]:
                pts = [(x - self.origin[0], z - self.origin[1]) for x, z in p["points"]]
                self.paths += [(a, b, p["width"]) for a, b in zip(pts, pts[1:])]

    def _index(self, i, bb):
        c = self.cell
        for gx in range(math.floor(bb[0] / c), math.floor(bb[3] / c) + 1):
            for gz in range(math.floor(bb[2] / c), math.floor(bb[5] / c) + 1):
                self.grid.setdefault((gx, gz), []).append(i)

    def near(self, p):
        return self.grid.get((math.floor(p[0] / self.cell), math.floor(p[2] / self.cell)), ())

    def uv(self, tile=TILE):
        return uv_face(self.origin, tile)

    def in_room(self, p):
        return any(r[0] <= p[0] <= r[3] and r[1] <= p[1] <= r[4] and r[2] <= p[2] <= r[5] for r in self.rooms)

    def room_at(self, p):
        """The room a point is in (x0, y0, z0, x1, y1, z1, look) or None."""
        for r in self.rooms:
            if r[0] <= p[0] <= r[3] and r[1] <= p[1] <= r[4] and r[2] <= p[2] <= r[5]:
                return r
        return None

    def uv_from(self, y0):
        """World-metre UVs with the height counted from y0 (a room's floor: banded walls' dado sits on it)."""
        base = self.uv()
        return lambda pts, n: base([(p[0], p[1] - y0, p[2]) for p in pts], n)

    def flat_pieces(self, n, corners, pick, default):
        """A level face cut along the rooms over (or under) it: pick(room) -> kit name or None (default). Draws the
        pieces itself (strips along x, merged where they match) and returns None, or returns `default` when no room
        changes anything."""
        y = corners[0][1]
        x0, x1 = min(q[0] for q in corners), max(q[0] for q in corners)
        z0, z1 = min(q[2] for q in corners), max(q[2] for q in corners)
        hits = []
        for r in self.rooms:
            if r[3] <= x0 + 0.005 or r[0] >= x1 - 0.005 or r[5] <= z0 + 0.005 or r[2] >= z1 - 0.005:
                continue
            probe = y + 0.2 if n[1] > 0 else y - 0.2
            if not (r[1] <= probe <= r[4]):
                continue
            mat = pick(r)
            if mat and mat != default:
                hits.append((max(r[0], x0), max(r[2], z0), min(r[3], x1), min(r[5], z1), mat))
        if not hits:
            return default
        xs = sorted({x0, x1} | {h[0] for h in hits} | {h[2] for h in hits})
        for xa, xb in zip(xs, xs[1:]):
            if xb - xa < 0.005:
                continue
            xm = (xa + xb) / 2
            spans = sorted((h[1], h[3], h[4]) for h in hits if h[0] <= xm <= h[2])
            pieces, z = [], z0
            for za, zb, mat in spans:
                if za > z + 0.005:
                    pieces.append([z, za, default])
                pieces.append([max(za, z), zb, mat])
                z = max(z, zb)
            if z < z1 - 0.005:
                pieces.append([z, z1, default])
            merged = []
            for pc in pieces:
                if merged and merged[-1][2] == pc[2] and abs(merged[-1][1] - pc[0]) < 0.005:
                    merged[-1][1] = pc[1]
                elif pc[1] - pc[0] > 0.005:
                    merged.append(pc)
            for za, zb, mat in merged:
                if mat:
                    self.b.poly([(xa, y, za), (xb, y, za), (xb, y, zb), (xa, y, zb)], n, mat, self.uv())
        return None

    def hidden(self, n, mid, corners):
        """A face whose points (pushed 2 cm out) are all inside other boxes (not the one it belongs to)."""
        back = tuple(mid[k] - n[k] * 0.02 for k in range(3))

        def covered(p):
            q = tuple(p[k] + n[k] * 0.02 for k in range(3))
            for i in self.near(q):
                b = self.solid[i]
                if b[0] <= back[0] <= b[3] and b[1] <= back[1] <= b[4] and b[2] <= back[2] <= b[5]:
                    continue
                if b[0] <= q[0] <= b[3] and b[1] <= q[1] <= b[4] and b[2] <= q[2] <= b[5]:
                    return True
            return False
        c0, c1, c3 = corners[0], corners[1], corners[3]
        lu, lv = math.dist(c0, c1), math.dist(c0, c3)
        # samples 2 cm in from the edges (not 5 %: an eave 20 cm past a 5 m wall is under 5 % and was left open)
        eu, ev = min(0.25, 0.02 / lu) if lu else 0.25, min(0.25, 0.02 / lv) if lv else 0.25
        pts = [mid] + [tuple(c0[k] + (c1[k] - c0[k]) * u + (c3[k] - c0[k]) * v for k in range(3))
                       for u in (eu, 1 - eu) for v in (ev, 1 - ev)]
        if not all(covered(p) for p in pts):
            return False
        nu = max(2, min(60, int(lu / 0.4) + 1))
        nv = max(2, min(60, int(lv / 0.4) + 1))
        for i in range(nu):
            for j in range(nv):
                u, v = eu + (1 - 2 * eu) * i / (nu - 1), ev + (1 - 2 * ev) * j / (nv - 1)
                if not covered(tuple(c0[k] + (c1[k] - c0[k]) * u + (c3[k] - c0[k]) * v for k in range(3))):
                    return False
        return True

    def box(self, c, s, style, yaw=0.0, pitch=0.0, cull=True, ground=True):
        """style(n, mid, corners) -> None (left out), a kit name, (name, uv), or a list of rectangles on the face
        [(along0, along1, up0, up1, name)] in metres from its bottom-left corner as seen from outside."""
        def st(n, mid, corners):
            if ground and n[1] < -0.7 and -0.5 <= mid[1] <= 0.021 and not UNDERGROUND[0]:
                return None                           # (standing on the ground)
            if self.outside and n[1] < 0.7 and max(q[1] for q in corners) <= 0.011:
                return None                           # (the sides of the land and roads outside: under the ground)
            if cull and not yaw % 90 and not pitch and self.hidden(n, mid, corners):
                return None
            got = style(n, mid, corners)
            if got is None:
                return None
            if isinstance(got, str):
                return (got, self.uv())
            if isinstance(got, list):
                self.rects(n, corners, got)
                return None
            return got
        self.b.box(tuple(c), tuple(s), yaw, pitch, style=st)

    def rects(self, n, corners, rects):
        """Pieces of an upright face (no overlaps: nothing to flicker)."""
        bl, br, tl = face_corners(n, corners)
        along = v_sub(br, bl)
        width = math.sqrt(dot(along, along))
        ax = v_scale(along, 1.0 / width) if width else (1.0, 0.0, 0.0)
        height = tl[1] - bl[1]
        for a0, a1, h0, h1, mat_name in rects:
            a0, a1 = max(0.0, a0), min(width, a1)
            h0, h1 = max(0.0, h0), min(height, h1)
            if a1 - a0 < 0.005 or h1 - h0 < 0.005 or not mat_name:
                continue
            p0 = v_add(bl, v_scale(ax, a0))
            p1 = v_add(bl, v_scale(ax, a1))
            pts = [(p0[0], bl[1] + h0, p0[2]), (p1[0], bl[1] + h0, p1[2]), (p1[0], bl[1] + h1, p1[2]),
                   (p0[0], bl[1] + h1, p0[2])]
            uv = mat_name[1] if isinstance(mat_name, tuple) else self.uv()
            self.b.poly(pts, n, mat_name[0] if isinstance(mat_name, tuple) else mat_name, uv)

    def rows_of(self, kind):
        return [r for r in self.data["boxes"] if r.get("kind") == kind]


def face_corners(n, corners):
    """(bottom-left, bottom-right, top-left) of an upright face seen from outside."""
    r = norm(cross((0.0, 1.0, 0.0), n))
    ys = sorted(corners, key=lambda p: p[1])
    bottom, top = ys[:2], ys[2:]
    bl, br = sorted(bottom, key=lambda p: dot(p, r))
    tl = min(top, key=lambda p: dot(p, r))
    return bl, br, tl


def bands(height_bands, height):
    """[(from, to, name)] (metres from the face's bottom, None = to the top) -> rectangles across the whole face."""
    out = []
    for h0, h1, name in height_bands:
        out.append((0.0, 1e9, h0, height if h1 is None else h1, name))
    return out


def face_height(corners):
    return max(p[1] for p in corners) - min(p[1] for p in corners)


# ------------------------------------------------------------------------------------------------ styles
def masonry(row):
    return MASONRY[(row.get("gid") or 0) % 3]


def wall_material(row):
    col, group = row["colour"], row.get("group")
    if group == "booth" and col in ("red", "yellow", "teal", "purple"):
        return "pk_booth_" + col
    if group == "stairwell" or group in ("clock_tower", "wheel_tower", "slide_tower", "lift_hill", "drop_tower"):
        if col == "teal":
            return "pk_steel_teal"
    if col == "wall":
        return masonry(row)
    return WALL_OUT.get(col, BY_COLOUR.get(col, "pk_concrete"))


def inside_material(row):
    col, group = row["colour"], row.get("group")
    if group == "haunted_house":
        return "pk_wallpaper"
    if col in ("concrete", "red", "steel", "teal") or group == "stairwell":
        return "pk_concrete" if col != "steel" else "pk_steel_grey"
    if col == "wood":
        return "pk_siding_wood"
    if group in INSIDE_BACKLOT:
        return "pk_plaster_green"
    if group == "booth":
        return "pk_planks_dark"
    return "pk_plaster"


def opening_at(m, axis, plane, along, y0, y1, t):
    """An opening in the wall plane (axis "x": a wall along x at z = plane) with an edge at `along` and overlapping
    y0..y1."""
    for o in m.openings:
        if o["axis"] != axis or abs(o["at"] - plane) > max(t, o["t"]) / 2 + 0.01:
            continue
        if o["y1"] <= y0 + 0.01 or o["y0"] >= y1 - 0.01:
            continue
        if along is None or abs(o["a0"] - along) < 0.02 or abs(o["a1"] - along) < 0.02:
            return o
    return None


def wall_style(m, row):
    c, s = row["pos"], row["size"]
    long_x = s[0] >= s[2]
    axis = "x" if long_x else "z"
    plane = c[2] if long_x else c[0]
    t = min(s[0], s[2])
    y0, y1 = c[1] - s[1] / 2, c[1] + s[1] / 2
    out_mat = wall_material(row)
    in_mat = inside_material(row)
    on_ground = abs(y0) < 0.05
    plinth = on_ground and out_mat not in ("pk_corr_fence", "pk_tyres", "pk_corr") and not out_mat.startswith("pk_steel") \
        and row.get("group") != "booth"

    def style(n, mid, corners):
        if n[1] > 0.7:
            return "pk_coping"
        if n[1] < -0.7:
            o = opening_at(m, axis, plane, None, mid[1] - 0.05, mid[1] + 0.05, t)
            return "pk_frame" if o and abs(o["y1"] - mid[1]) < 0.03 else "pk_concrete"
        end = abs(n[0]) > 0.7 if long_x else abs(n[2]) > 0.7
        if end:
            along = mid[0] if long_x else mid[2]
            if opening_at(m, axis, plane, along, y0, y1, t):
                return "pk_frame"
        p = tuple(mid[k] + n[k] * 0.2 for k in range(3))
        room = m.room_at(p) if not end else None
        if room is not None:
            look = T.room_look(room[6] if len(room) > 6 else "")[1]
            # (painted block only in masonry rooms: a wooden or steel hut keeps its own inside)
            if look and (row["colour"] in ("wall", "concrete") or look != "pk_t_w_block"):
                return room_wall(m, look, room[1], corners)
            return in_mat
        if plinth:
            return bands([(0.0, 0.45, "pk_plinth"), (0.45, None, out_mat)], face_height(corners))
        return out_mat
    return style


def room_wall(m, look, y0, corners):
    """A room's banded wall (dado on the room's floor); over 4 m up, 2 m pieces of the tile's plain upper half."""
    bottom, top = min(q[1] for q in corners), max(q[1] for q in corners)
    if top - y0 <= 4.05:
        return (look, m.uv_from(y0))
    rects = [(0.0, 1e3, 0.0, y0 + 4.0 - bottom, (look, m.uv_from(y0)))]
    k = 0
    while y0 + 4.0 + 2.0 * k < top - 0.005:
        a = y0 + 4.0 + 2.0 * k
        rects.append((0.0, 1e3, a - bottom, a + 2.0 - bottom, (look, m.uv_from(a - 2.0))))
        k += 1
    return rects


def floor_style(m, row):
    kind, col = row["kind"], row["colour"]
    top = {"roof": "pk_roof_tar", "highway_deck": "pk_asphalt", "platform_edge": "pk_line_yellow"}.get(kind)
    if top is None:
        top = {"wood": "pk_planks", "steel": "pk_deck_steel", "metal": "pk_deck_steel", "teal": "pk_steel_teal",
               "red": "pk_steel_red", "yellow": "pk_line_yellow", "roof": "pk_roof_tar"}.get(col, "pk_conc_floor")
    side = {"roof": "pk_fascia", "wood": "pk_wood_dark", "steel": "pk_steel_blue", "metal": "pk_steel_grey",
            "teal": "pk_steel_teal", "red": "pk_steel_red", "yellow": "pk_steel_yellow"}.get(col, "pk_concrete")
    under = {"wood": "pk_planks_dark", "steel": "pk_steel_grey", "metal": "pk_steel_grey", "teal": "pk_steel_teal",
             "red": "pk_steel_red"}.get(col, "pk_concrete")

    level = not row["yaw"] % 90 and not row["pitch"]

    def look(r, k):
        return T.room_look(r[6] if len(r) > 6 else "")[k]

    def style(n, mid, corners):
        if n[1] > 0.7:
            if level and top == "pk_conc_floor":
                return m.flat_pieces(n, corners, lambda r: look(r, 0), top)
            return top
        if n[1] < -0.7:
            if m.in_room(tuple(mid[k] - 0.2 * (k == 1) for k in range(3))) and col in ("concrete", "roof", "wall"):
                if level:
                    return m.flat_pieces(n, corners, lambda r: look(r, 2), "pk_ceiling")
                return "pk_ceiling"
            return under
        return side
    return style


def per_face(top, side, bottom=None):
    def style(n, mid, corners):
        if n[1] > 0.7:
            return top
        if n[1] < -0.7:
            return bottom or side
        return side
    return style


def banded(height_bands, top, bottom=None):
    def style(n, mid, corners):
        if n[1] > 0.7:
            return top
        if n[1] < -0.7:
            return bottom or top
        return bands(height_bands, face_height(corners))
    return style


def shop_style(m, row):
    """A closed little shop along a path: masonry (or boards on Frontier Street), a roller shutter and a sign band on
    the side that faces the path, a plinth."""
    col = row["colour"]
    body = "pk_siding_wood" if col == "wood" else ("pk_conc_block" if col in ("steel", "concrete") else masonry(row))
    paint = {"red": "red", "yellow": "yellow", "teal": "teal", "purple": "teal", "wall": "red", "wood": "yellow",
             "steel": "teal", "concrete": "yellow"}[col]
    shutter = {"red": "pk_shutter_red", "yellow": "pk_shutter_yellow", "teal": "pk_shutter_teal"}.get(col, "pk_shutter_grey")
    sign = "pk_fascia_" + paint
    c = row["pos"]
    # which of the two long-axis ends faces the nearest path (local x is across the path)
    ya = math.radians(row["yaw"])
    ax = (math.cos(ya), -math.sin(ya))       # local +x in (x, z)
    best = None
    for sg in (-1, 1):
        px, pz = c[0] + ax[0] * sg * row["size"][0] / 2, c[2] + ax[1] * sg * row["size"][0] / 2
        d = min((seg_dist((px, pz), a, b) for a, b, w in m.paths), default=99.0)
        if best is None or d < best[0]:
            best = (d, sg)
    front = (ax[0] * best[1], 0.0, ax[1] * best[1])

    def style(n, mid, corners):
        if n[1] > 0.7:
            return "pk_roof_tar"
        if n[1] < -0.7:
            return None
        h = face_height(corners)
        if dot(n, front) > 0.9:
            bl, br, _ = face_corners(n, corners)
            w = math.dist(bl, br)
            sa, sb = w * 0.12, w * 0.88
            return [(0.0, w, 0.0, 0.45, "pk_plinth"), (0.0, sa, 0.45, 2.75, body), (sb, w, 0.45, 2.75, body),
                    (sa, sb, 0.45, 2.75, shutter), (0.0, w, 2.75, 3.4, sign), (0.0, w, 3.4, h, body)]
        return bands([(0.0, 0.45, "pk_plinth"), (0.45, None, body)], h)
    return style


def seg_dist(p, a, b):
    du, dv = b[0] - a[0], b[1] - a[1]
    L2 = du * du + dv * dv
    t = 0.0 if L2 == 0 else max(0.0, min(1.0, ((p[0] - a[0]) * du + (p[1] - a[1]) * dv) / L2))
    return math.hypot(p[0] - (a[0] + du * t), p[1] - (a[1] + dv * t))


def vehicle_bands(kind, h, paint):
    if kind == "car_body":
        return [(0.0, 0.3, "pk_rubber"), (0.3, None, paint)]
    if kind == "car_cabin":
        return [(0.0, h - 0.08, "pk_glass_dark"), (h - 0.08, None, paint)]
    if kind == "van":
        return [(0.0, 0.35, "pk_rubber"), (0.35, h - 0.8, paint), (h - 0.8, h - 0.2, "pk_glass_dark"), (h - 0.2, None, paint)]
    if kind == "bus":
        return [(0.0, 0.4, "pk_rubber"), (0.4, 1.5, paint), (1.5, 2.5, "pk_glass_dark"), (2.5, None, paint)]
    if kind == "train":
        return [(0.0, 1.0, paint), (1.0, 2.3, "pk_glass_dark"), (2.3, None, paint)]
    if kind == "gondola":
        return [(0.0, 0.9, paint), (0.9, 1.8, "pk_glass_dark"), (1.8, None, paint)]
    return [(0.0, 0.25, "pk_rubber"), (0.25, None, paint)]


def draw_row(m, row):
    """The base pass: one gray-box row drawn by its kind, then its colour."""
    kind, col, c, s = row.get("kind") or "", row["colour"], row["pos"], row["size"]
    yaw, pitch = row["yaw"], row["pitch"]
    hook = STYLES.get(kind)
    if hook and hook(m, row):
        return

    if kind == "truck":                       # (outside: the gray box's lorries hang 1 m over the highway deck)
        bottom = c[1] - s[1] / 2
        decks = [r["pos"][1] + r["size"][1] / 2 for r in m.rows_of("highway_deck")
                 if abs(c[0] - r["pos"][0]) <= r["size"][0] / 2 and abs(c[2] - r["pos"][2]) <= r["size"][2] / 2
                 and 0.05 < bottom - (r["pos"][1] + r["size"][1] / 2) < 1.5]
        if decks:
            c = (c[0], c[1] - (bottom - max(decks)), c[2])
    elif kind == "marking" and 0.0 <= c[1] - s[1] / 2 < 0.05:
        c, s = (c[0], 0.006, c[2]), (s[0], 0.012, s[2])   # (painted on the ground: 1.2 cm up, not 4)
    elif kind in ("town_wall", "skyline") and m.outside and -0.01 <= c[1] - s[1] / 2 <= 0.05:
        top = c[1] + s[1] / 2                 # (stood 2-3 cm proud of the land: drawn down into it)
        c, s = (c[0], (top - 0.04) / 2, c[2]), (s[0], top + 0.04, s[2])
    elif kind in ("flume_wall", "wave_pool_wall", "flume_water"):
        # neighbouring segments of a curved channel overlap at their ends in one plane (they flickered): they're drawn
        # 0, 8 or 16 mm in on each side and 0, 12 or 24 mm lower in turn (inside their collision; nothing you'd see)
        salt = ((1 if kind == "flume_water" else 2) if m.name == "park_lake" else 0)   # (where the lake's flume meets)
        k = ([r for r in m.data["boxes"] if r.get("kind") == kind].index(row) + salt) % 3
        if k and kind == "flume_water":     # (only its top is drawn: 7 or 14 mm lower)
            c = (c[0], c[1] - 0.007 * k, c[2])
        elif k:
            c, s = (c[0], c[1] - 0.006 * k, c[2]), (s[0] - 0.016 * k, s[1] - 0.012 * k, s[2] - 0.016 * k)

    def put(style, cull=True):
        m.box(c, s, style, yaw=yaw, pitch=pitch, cull=cull)
    paint = STEEL.get(col, BY_COLOUR.get(col, "pk_concrete"))
    if kind in WALL_KINDS and not pitch and not yaw % 90 and kind != "roof_plant":
        put(wall_style(m, row))
    elif kind == "pier_deck":               # (over the water: its underside is seen by swimmers)
        m.box(c, s, floor_style(m, row), yaw=yaw, pitch=pitch, ground=False)
    elif kind in FLOOR_KINDS:
        put(floor_style(m, row))
    elif kind in ("ramp", "jump_ramp", "stands"):
        put(per_face("pk_planks" if col == "wood" else "pk_conc_floor", "pk_wood_dark" if col == "wood" else "pk_concrete"))
    elif kind == "stair_core":
        put(per_face("pk_coping", wall_material(row) if col != "concrete" else "pk_concrete"))
    elif kind == "roof_plant":
        put(per_face("pk_roof_tar", "pk_conc_block"))
    elif kind == "crate":
        put(lambda n, mid, q: "pk_crate")
    elif kind in ("counter", "bar", "shelf", "table", "bench", "lounger", "wagon", "coffin", "seats", "workbench",
                  "desk", "kitchen_counter", "cabinet", "stage"):
        if col == "wood":
            put(per_face("pk_planks", "pk_wood_dark"))
        elif col == "metal":
            put(per_face("pk_steel_grey", "pk_steel_grey"))
        else:
            put(per_face(paint, paint))
    elif kind in ("cart",):
        put(banded([(0.0, 0.25, "pk_rubber"), (0.25, None, paint)], "pk_steel_grey"))
    elif kind in ("awning", "cart_awning"):
        stripe = "pk_awning_" + PAINTED.get(col, "red")
        put(per_face(stripe, stripe, "pk_iron"), cull=False)
    elif kind == "kiosk":
        p = PAINTED.get(col, "grey")
        lower = {"wood": "pk_siding_wood", "metal": "pk_corr"}.get(col, STEEL.get(col, "pk_steel_grey"))
        shutter = "pk_shutter_" + (p if p in ("red", "yellow", "teal") else "grey")
        fas = "pk_fascia_" + p if p in ("red", "yellow", "teal") else "pk_fascia"
        h = s[1]
        put(banded([(0.0, 0.2, "pk_plinth"), (0.2, 0.95, lower), (0.95, min(2.0, h - 0.4), shutter),
                    (min(2.0, h - 0.4), None, fas)], "pk_roof_corr"))
    elif kind in ("kiosk_roof", "shop_roof", "shed_roof", "shelter_roof", "bumper_roof", "drop_hat"):
        top = "pk_roof_red" if col == "red" else "pk_roof_corr"
        side = "pk_fascia_red" if col == "red" else "pk_fascia"
        put(per_face(top, side, "pk_iron" if kind != "shelter_roof" else "pk_planks_dark"))
    elif kind == "shop":
        put(shop_style(m, row))
    elif kind == "shed":
        put(per_face("pk_roof_corr", "pk_siding_wood", "pk_planks_dark"))
    elif kind in ("planter", "topiary_stand"):
        put(per_face("pk_soil" if kind == "planter" else "pk_coping", "pk_conc_dark"))
    elif kind in ("bush", "hedge"):
        leaf = "pk_bush" if kind == "bush" else "pk_hedge"
        put(lambda n, mid, q: leaf, cull=kind == "hedge")
    elif kind == "rock":
        put(lambda n, mid, q: "pk_rock")
    elif kind == "marking":
        if col == "pool":
            put(lambda n, mid, q: "pk_pool" if n[1] > 0.7 else None, cull=False)
        else:
            line = "pk_line_yellow" if col == "yellow" else "pk_line_white"
            put(lambda n, mid, q: line if n[1] > 0.7 else None, cull=False)
    elif kind in ("pool_water", "wave_water", "flume_water"):
        put(lambda n, mid, q: ("pk_pool" if kind == "pool_water" else "pk_water") if n[1] > 0.7 else None, cull=False)
    elif kind == "far_water":
        put(lambda n, mid, q: "pk_water" if n[1] > -0.7 else None, cull=False)
    elif kind in ("pool_rim", "wave_pool_wall", "flume_wall", "kerb", "barrier", "pier", "pier_cap", "monorail_pier",
                  "monorail_beam", "pillar") or (kind == "post" and col == "concrete") or \
            (kind == "parapet" and col == "concrete"):
        put(per_face("pk_coping", "pk_concrete"))
    elif kind in ("piling", "cable_drum"):
        put(lambda n, mid, q: "pk_wood_dark")
    elif kind == "boat":
        put(per_face("pk_planks_dark", "pk_siding_red"))
    elif kind == "fence":
        side = "pk_picket_teal" if col == "teal" else "pk_corr_fence"
        put(per_face("pk_iron" if col != "teal" else "pk_siding_teal", side))
    elif kind in ("rail", "queue_rail", "bumper_rail", "cell_bars", "golf_border", "drop_base"):
        mat = {"golf_border": "pk_planks", "cell_bars": "pk_block_grey", "drop_base": "pk_brick"}.get(kind, paint)
        put(per_face("pk_coping" if kind == "drop_base" else mat, mat))
    elif kind == "tyre_wall" or kind == "kart_island":
        put(per_face("pk_rubber", "pk_tyres"))
    elif kind in ("car_body", "car_cabin", "van", "bus", "train", "gondola", "bumper_car", "kart", "kiddie_train"):
        car = CAR.get(col, paint) if kind not in ("gondola", "kiddie_train") else paint
        if kind == "train":
            car = "pk_car_teal"
        put(banded(vehicle_bands(kind, s[1], car), car))
    elif kind in ("truck",):
        body = CONT.get(col, "pk_cont_grey")
        put(banded([(0.0, 0.45, "pk_rubber"), (0.45, None, body)], body))
    elif kind == "container":
        body = CONT.get(col, "pk_cont_grey")
        put(lambda n, mid, q: body)
    elif kind == "wreck":
        put(lambda n, mid, q: "pk_rust")
    elif kind == "carousel_base" or kind == "teacup_base":
        put(per_face("pk_planks", "pk_fascia_red"))
    elif kind == "carousel_core":
        put(per_face("pk_steel_purple", "pk_carousel"))
    elif kind == "carousel_canopy":
        put(per_face("pk_awning_red", "pk_fascia_yellow", "pk_steel_red"))
    elif kind in ("carousel_top", "carousel_pole"):
        put(lambda n, mid, q: "pk_brass")
    elif kind == "horse":
        put(lambda n, mid, q: "pk_horse")
    elif kind == "swing_hat":
        put(per_face("pk_awning_yellow", "pk_fascia_yellow", "pk_steel_yellow"))
    elif kind == "swing_chain":
        pass                                  # (drawn swung out to the hat's rim by hangers())
    elif kind == "coaster_track":
        put(per_face("pk_track", "pk_steel_red"))
    elif kind == "clock_face":
        put(lambda n, mid, q: ("pk_clock", uv_fit((0.0, 0.0, 1.0, 1.0))) if abs(n[2]) > 0.7 else "pk_steel_yellow")
    elif kind in ("windmill",):
        put(per_face("pk_roof_red", "pk_siding_red"))
    elif kind == "windmill_blade":
        put(lambda n, mid, q: "pk_planks", cull=False)
    elif kind == "castle":
        put(per_face("pk_coping", "pk_block_grey"))
    elif kind == "gravestone":
        put(lambda n, mid, q: "pk_conc_dark")
    elif kind == "shelter_back":
        put(per_face("pk_iron", "pk_corr"))
    elif kind in ("town_wall",):
        face = {"far_wall": ("pk_town_a", "pk_town_b")[int(abs(c[0] + c[2])) % 2],
                "wall": "pk_town_b", "concrete": "pk_town_c", "red": "pk_town_red", "yellow": "pk_town_yellow",
                "teal": "pk_town_teal"}.get(col, "pk_town_a")
        put(per_face("pk_town_roof", face), cull=False)
    elif kind in ("town_roof", "skyline_roof"):
        put(per_face("pk_town_roof", "pk_conc_dark"), cull=False)
    elif kind == "skyline":
        put(per_face("pk_town_roof", "pk_skyline"), cull=False)
    elif kind in ("field", "hill"):
        tex = "pk_field" if kind == "field" else "pk_hill"
        m.box(c, s, lambda n, mid, q: None if n[1] < -0.7 else (tex, m.uv(FAR_TILE)), yaw=yaw, pitch=pitch, cull=False)
    elif kind == "road":
        put(lambda n, mid, q: "pk_asphalt" if n[1] > 0.7 else ("pk_conc_dark" if n[1] > -0.7 else None), cull=False)
    else:
        # everything else (ride parts, props, posts, beams...) by colour: painted steel, wood, concrete
        put(lambda n, mid, q: paint)


STYLES = {}     # kind -> fn(m, row) -> True if drawn (zone scripts fill it)


# ------------------------------------------------------------------------------------------------ frames, corners
def frames(m):
    """A dark frame round every door and window (both faces of the wall), a concrete sill under a window outside."""
    fw, fd = 0.1, 0.04
    for o in m.openings:
        if o["kind"] not in ("wall", "facade") or o["y1"] - o["y0"] < 1.5:
            continue
        a0, a1, y0, y1, t, at = o["a0"], o["a1"], o["y0"], o["y1"], o["t"], o["at"]
        window = not o["door"] and o["y1"] - o["y0"] < 2.0     # (a 2 m+ opening is a doorway: no sill on the floor)
        for sg in (-1, 1):
            face = at + sg * t / 2
            pieces = [(a0 - fw, a0, y0 - (fw if window else 0.0), y1 + fw), (a1, a1 + fw, y0 - (fw if window else 0.0), y1 + fw),
                      (a0, a1, y1, y1 + fw)]
            if window:
                pieces.append((a0, a1, y0 - fw, y0))
            for pa, pb, ya, yb in pieces:
                if o["axis"] == "x":
                    m.box(((pa + pb) / 2, (ya + yb) / 2, face + sg * fd / 2), (pb - pa, yb - ya, fd), lambda n, mid, q: "pk_frame")
                else:
                    m.box((face + sg * fd / 2, (ya + yb) / 2, (pa + pb) / 2), (fd, yb - ya, pb - pa), lambda n, mid, q: "pk_frame")
            if window:
                mid = ((a0 + a1) / 2, y0 + 0.3, face + sg * 0.3) if o["axis"] == "x" else (face + sg * 0.3, y0 + 0.3, (a0 + a1) / 2)
                if not m.in_room(mid):
                    sd = 0.06
                    if o["axis"] == "x":
                        m.box(((a0 + a1) / 2, y0 - fw - 0.04, face + sg * sd / 2), (a1 - a0 + 0.3, 0.08, sd), lambda n, mid, q: "pk_coping")
                    else:
                        m.box((face + sg * sd / 2, y0 - fw - 0.04, (a0 + a1) / 2), (sd, 0.08, a1 - a0 + 0.3), lambda n, mid, q: "pk_coping")


def beam(m, p0, p1, w, mat):
    """A thin square bar from p0 to p1 (looks only: chains, rods), its four sides."""
    d = norm(v_sub(p1, p0))
    u = norm(cross(d, (0.0, 1.0, 0.0) if abs(d[1]) < 0.9 else (1.0, 0.0, 0.0)))
    v = norm(cross(d, u))
    h = w / 2
    for a, b in ((u, v), (v, v_scale(u, -1.0)), (v_scale(u, -1.0), v_scale(v, -1.0)), (v_scale(v, -1.0), u)):
        off = v_scale(a, h)
        side = v_scale(b, h)
        pts = [v_add(v_add(p0, off), v_scale(side, -1.0)), v_add(v_add(p0, off), side),
               v_add(v_add(p1, off), side), v_add(v_add(p1, off), v_scale(side, -1.0))]
        m.b.poly(pts, a, mat, m.uv())


def top_under(m, x, z, below, kinds=None):
    """The highest top of a solid box under (x, z) that is no higher than `below`."""
    best = None
    for r in m.data["boxes"]:
        if not r["solid"] or r["pitch"] or (kinds and r.get("kind") not in kinds):
            continue
        c, s = r["pos"], r["size"]
        lx, lz = x - c[0], z - c[2]
        ya = math.radians(r["yaw"])
        ax, az = lx * math.cos(ya) - lz * math.sin(ya), lx * math.sin(ya) + lz * math.cos(ya)
        if abs(ax) > s[0] / 2 or abs(az) > s[2] / 2:
            continue
        t = c[1] + s[1] / 2
        if t <= below + 0.01 and (best is None or t > best):
            best = t
    return best


def hangers(m):
    """What the gray box leaves hanging (art step 1 audit): the parts that hold up its ride seats, horses, awnings,
    clock faces and the drop tower's hat. All looks only, all inside or over the solid boxes they join."""
    rows = m.data["boxes"]
    by_gid = {}
    for r in rows:
        by_gid.setdefault(r.get("gid"), []).append(r)
    masts = [r for r in rows if r.get("kind") in ("swing_mast", "para_mast")]
    hats = [r for r in rows if r.get("kind") == "swing_hat"]
    for r in rows:
        k, c, s = r.get("kind"), r["pos"], r["size"]
        if k == "cart_awning":                  # four corner posts from the cart's top up to its awning
            cart = next((q for q in by_gid.get(r.get("gid"), []) if q.get("kind") == "cart"), None)
            if cart is None:
                continue
            t0, t1 = cart["pos"][1] + cart["size"][1] / 2, c[1] - s[1] / 2
            if t1 - t0 < 0.05:
                continue
            hx, hz = cart["size"][0] / 2 - 0.06, cart["size"][2] / 2 - 0.06
            for sx, sz in ((-1, -1), (1, -1), (1, 1), (-1, 1)):
                o = rot((sx * hx, 0.0, sz * hz), cart["yaw"], 0.0)
                m.box((cart["pos"][0] + o[0], (t0 + t1) / 2, cart["pos"][2] + o[2]), (0.06, t1 - t0, 0.06),
                      lambda n, mid, q: "pk_iron", cull=False)
        elif k == "swing_seat" and masts and hats:   # the chains run from the seat out to the hat's rim, swung out
            mast = min(masts, key=lambda q: math.hypot(q["pos"][0] - c[0], q["pos"][2] - c[2]))
            hat_r = max(max(h["size"][0], h["size"][2]) for h in hats) / 2 - 0.25
            hat_y = min(h["pos"][1] - h["size"][1] / 2 for h in hats)
            dx, dz = c[0] - mast["pos"][0], c[2] - mast["pos"][2]
            dl = math.hypot(dx, dz) or 1.0
            top = (mast["pos"][0] + dx / dl * hat_r, hat_y, mast["pos"][2] + dz / dl * hat_r)
            side = (-dz / dl * 0.28, 0.0, dx / dl * 0.28)
            for sg in (-1, 1):
                beam(m, (c[0] + side[0] * sg, c[1] + s[1] / 2, c[2] + side[2] * sg),
                     (top[0] + side[0] * sg, top[1], top[2] + side[2] * sg), 0.05, "pk_chain")
        elif k == "para_car":                    # a rod from the car's roof up to the end of its arm
            arms = [q for q in rows if q.get("kind") == "para_arm"]
            best = None
            for a in arms:
                L = a["size"][2] / 2
                for sg in (-1, 1):
                    e = v_add(tuple(a["pos"]), rot((0.0, 0.0, sg * L), a["yaw"], a["pitch"]))
                    dd = math.hypot(e[0] - c[0], e[2] - c[2])
                    if best is None or dd < best[0]:
                        best = (dd, e)
            if best and best[0] < 0.6 and best[1][1] > c[1] + s[1] / 2:
                beam(m, (c[0], c[1] + s[1] / 2, c[2]), (c[0], best[1][1], c[2]), 0.1, "pk_steel_grey")
        elif k == "horse":                      # a brass pole through the horse, platform to canopy
            base = top_under(m, c[0], c[2], c[1] - s[1] / 2)
            canopy = [q["pos"][1] - q["size"][1] / 2 for q in rows if q.get("kind") == "carousel_canopy"]
            if base is not None and canopy:
                y1 = min(canopy)
                m.box((c[0], (base + y1) / 2, c[2]), (0.08, y1 - base, 0.08), lambda n, mid, q: "pk_brass", cull=False)
        elif k == "clock_face":                 # the clock's plinth down onto the tower's roof
            y0 = c[1] - s[1] / 2
            tops = [top_under(m, c[0], c[2] + dz, y0, ("roof",)) for dz in (-0.3, 0.3)]
            under = max((t for t in tops if t is not None), default=None)
            if under is not None and 0.05 < y0 - under < 3.0:
                m.box((c[0], (under + y0) / 2, c[2]), (s[0] - 0.4, y0 - under, s[2]),
                      per_face("pk_coping", "pk_brick"))
        elif k == "drop_hat":                   # a collar from the stair tower's roof up to the hat
            y0 = c[1] - s[1] / 2
            under = top_under(m, c[0], c[2], y0)
            if under is not None and 0.05 < y0 - under < 3.0:
                m.box((c[0], (under + y0) / 2, c[2]), (6.0, y0 - under, 6.0), per_face("pk_steel_grey", "pk_steel_red"))


def corner_fills(m):
    """Where two walls meet at their ends round a corner, the outside corner has a notch half a wall thick (the gray
    box's walls run to their centre lines): fill it with the walls' own masonry, so a corner reads solid."""
    walls = []
    for r in m.data["boxes"]:
        if r.get("kind") not in WALL_KINDS or r["yaw"] % 180 or r["pitch"] or r.get("kind") == "roof_plant":
            continue
        c, s = r["pos"], r["size"]
        walls.append((r, c[0] - s[0] / 2, c[1] - s[1] / 2, c[2] - s[2] / 2, c[0] + s[0] / 2, c[1] + s[1] / 2, c[2] + s[2] / 2))
    xs = [w for w in walls if w[4] - w[1] > w[6] - w[3]]
    zs = [w for w in walls if w[6] - w[3] > w[4] - w[1]]
    done = set()
    for a in xs:
        ta = a[6] - a[3]
        za = (a[3] + a[6]) / 2
        for b in zs:
            tb = b[4] - b[1]
            xb = (b[1] + b[4]) / 2
            y0, y1 = max(a[2], b[2]), min(a[5], b[5])
            if y1 - y0 < 0.05:
                continue
            for ex in (a[1], a[4]):
                if abs(ex - xb) > 0.01:
                    continue
                for ez in (b[3], b[6]):
                    if abs(ez - za) > 0.01:
                        continue
                    sx = -1 if abs(ex - a[1]) < 0.01 else 1          # the notch lies past a's end ...
                    sz = -1 if abs(ez - b[3]) < 0.01 else 1          # ... and past b's end
                    x0, x1 = sorted((ex, ex + sx * tb / 2))
                    z0, z1 = sorted((ez, ez + sz * ta / 2))
                    key = (round(x0, 2), round(z0, 2), round(y0, 2), round(y1, 2))
                    if key in done:
                        continue
                    done.add(key)
                    mid = ((x0 + x1) / 2, (y0 + y1) / 2, (z0 + z1) / 2)
                    if any(bb[0] < mid[0] < bb[3] and bb[1] < mid[1] < bb[4] and bb[2] < mid[2] < bb[5] for bb in m.solid):
                        continue
                    style = wall_style(m, a[0])
                    m.box(mid, (x1 - x0, y1 - y0, z1 - z0), style)


# ------------------------------------------------------------------------------------------------ the light bake
def fast_sky(points, normals, lo, hi):
    """bake_light.sky on a grid: each point only tests the boxes within REACH of its cell (same answer, far faster
    on a map-sized model)."""
    import numpy as np
    out = np.empty(len(points))
    reach = bake_light.REACH
    cell = 8.0
    buckets = {}
    for k, p in enumerate(points):
        buckets.setdefault((math.floor(p[0] / cell), math.floor(p[1] / cell), math.floor(p[2] / cell)), []).append(k)
    for (gx, gy, gz), ids in buckets.items():
        x0, x1 = gx * cell - reach, (gx + 1) * cell + reach
        y0, y1 = gy * cell - reach, (gy + 1) * cell + reach      # (park round 2: and by height, for the hotel's floors)
        z0, z1 = gz * cell - reach, (gz + 1) * cell + reach
        sel = ((hi[:, 0] >= x0) & (lo[:, 0] <= x1) & (hi[:, 2] >= z0) & (lo[:, 2] <= z1) & (hi[:, 1] >= y0)
               & (lo[:, 1] <= y1))
        l, h = lo[sel], hi[sel]
        if not len(l):
            out[ids] = 1.0
            continue
        out[ids] = bake_light.__dict__["_sky_orig"]([points[k] for k in ids], [normals[k] for k in ids], l, h)
    if LAMPS or UNDERGROUND[0]:
        lamplight(points, normals, out)
    return out


LAMPS = bake_light.LAMPS    # (0.40.82) a zone's lamps: (its room's x0, y0, z0, x1, y1, z1, where it hangs, how strong)
UNDERGROUND = [False]   # this model reaches down into The Works: what's under the ground sees no sky


def lamplight(points, normals, out):
    """Adds the lamps' light to the sky each point sees (rooms with no windows: brightest under a lamp, dim between)."""
    import numpy as np
    p, n = np.array(points), np.array(normals)
    if UNDERGROUND[0]:
        deep = p[:, 1] < -0.9
        out[deep] = np.minimum(out[deep], 0.05)
    full = 1.0 / bake_light.GAIN
    for x0, y0, z0, x1, y1, z1, at, k in LAMPS:
        i = np.nonzero((p[:, 0] > x0 - 0.3) & (p[:, 0] < x1 + 0.3) & (p[:, 1] > y0 - 0.3) & (p[:, 1] < y1 + 0.3)
                       & (p[:, 2] > z0 - 0.3) & (p[:, 2] < z1 + 0.3))[0]
        if len(i):
            d = np.array(at) - p[i]
            r = np.linalg.norm(d, axis=1) + 1e-6
            facing = np.clip((d * n[i]).sum(1) / r, 0.0, 1.0)
            out[i] += full * k * (0.3 + 0.7 * facing) / (1.0 + (r / 4.5) ** 2)


def bake(m, builder=None):
    rows = []
    for r in m.data["boxes"]:
        if r.get("kind") in SEE_THROUGH_KINDS or r["colour"] in ("water", "bush") or r["yaw"] % 90 or r["pitch"] \
                or (r.get("kind") or "").startswith("fu_"):     # (park round 2: indoor furniture shades nothing)
            continue
        if min(r["size"]) < 0.05:
            continue
        rows.append({"pos": r["pos"], "size": r["size"], "yaw": r["yaw"], "pitch": 0.0})
    if "_sky_orig" not in bake_light.__dict__:
        bake_light._sky_orig = bake_light.sky
        bake_light.sky = fast_sky
    bake_light.CELL = 2.5
    bake_light.REACH = 16.0
    bake_light.DARK = 0.55
    bake_light.bake(builder or m.b, rows)


# ------------------------------------------------------------------------------------------------ build
INTERIOR_CELL = 20.0


def zone_module(name):
    zone = name[len("park_"):] if name.startswith("park_") else name
    path = os.path.join(os.path.dirname(os.path.abspath(__file__)), "make_park_%s.py" % zone)
    if not os.path.exists(path):
        return None
    return importlib.import_module("make_park_%s" % zone)


def build(name):
    with open(os.path.join(BUILD_DIR, name + ".json")) as f:
        data = json.load(f)
    assert data.get("map") == "park", f"{name}: not a park model"
    mb.BUILDING_NAME[0] = name
    STYLES.clear()
    STYLES.update(park_props.STYLES)
    import park_shapes
    import park_colours                            # (each building's roof and walls)
    import park_shops                              # (art step 2: shops, kiosks, carts, booths everywhere)
    STYLES.update(park_shops.STYLES)
    import park_cover                              # (park cover round: the lawns' park furniture)
    STYLES.update(park_cover.STYLES)
    import park_furniture                          # (park round 2: the buildings' interiors, fu_* kinds)
    STYLES.update(park_furniture.STYLES)
    zone = zone_module(name)
    if zone is not None:
        STYLES.update(getattr(zone, "STYLES", {}))
    LAMPS.clear()
    UNDERGROUND[0] = getattr(zone, "UNDERGROUND", False)
    m = ParkModel(name, data)
    # (park round 2, interiors) the furniture (fu_* kinds) goes in its own meshes, one per 20 m square
    # ("Interior_<x>_<z>"): tools/building_import.gd gives them no sun shadow and draws them only near the camera
    # (rooms are seen from inside or through a window close by), so furnishing a big building costs little.
    main = m.b
    interiors = {}
    for row in data["boxes"]:
        if (row.get("kind") or "").startswith("fu_"):
            key = (math.floor(row["pos"][0] / INTERIOR_CELL), math.floor(row["pos"][2] / INTERIOR_CELL))
            m.b = interiors.setdefault(key, Builder())
        first = len(m.b.faces)
        draw_row(m, row)
        if park_shapes.wanted(row):        # (its hitbox follows the drawing: park_shapes.py)
            park_shapes.add(m, row, first)
        m.b = main
    first = len(m.b.faces)
    if not m.outside:
        frames(m)
        corner_fills(m)
        hangers(m)
    if zone is not None and hasattr(zone, "details"):
        zone.details(m)
    if not m.outside:
        park_shapes.add_details(m, first)
    b = m.b
    drop_buried(b, {})
    park_colours.paint(b, m, name)
    if name in ("park_outside_w", "park_outside_e"):
        # the west and east land overlap the north and south land at the corners, in one plane (it flickered from
        # the towers): these two sit 1.2 cm lower
        b.verts = [(v[0], v[1] - 0.012, v[2]) for v in b.verts]
    if m.outside:
        b.colors = [[(1.0, 1.0, 1.0)] * len(f) for f in b.faces]
    else:
        bake(m)
        mb.tint(b, name, K.KIT)                    # (the buildings' tints and slow ageing)
        for ib in interiors.values():
            bake(m, ib)
        if zone is not None and hasattr(zone, "after_bake"):
            zone.after_bake(m)
    cells = K.park_atlas()
    missing = sorted({mn for mn in b.mat_names if mn not in cells})
    assert not missing, f"{name}: no kit texture for {missing}"
    parts = [{"name": "Interior_%d_%d" % k, "builder": ib} for k, ib in sorted(interiors.items()) if ib.faces]
    for part in parts:
        missing = sorted({mn for mn in part["builder"].mat_names if mn not in cells})
        assert not missing, f"{name}: no kit texture for {missing}"
    tris = sum(len(f) - 2 for f in b.faces) + sum(len(f) - 2 for p in parts for f in p["builder"].faces)
    out = os.path.join(ROOT, "assets", "models", "buildings", name + ".glb")
    mb.write_glb(out, b, {}, {}, atlas=cells, atlas_name="park_atlas", parts=parts)
    mb.set_import_script(out)
    hit = park_shapes.save(name)
    built_from.save(name)
    print(f"{name}: {tris} triangles, {hit} in hitboxes -> {os.path.relpath(out, ROOT)}")
    return tris


def models():
    return sorted(f[:-5] for f in os.listdir(BUILD_DIR) if f.startswith("park_") and f.endswith(".json")
                  and f != "park_ground.json")


if __name__ == "__main__":
    args = sys.argv[sys.argv.index("--") + 1:] if "--" in sys.argv else sys.argv[1:]
    if not args:
        sys.exit(__doc__)
    import park_ground
    if args == ["ground"]:
        park_ground.build()
    else:
        names = models() if args == ["all"] else args
        total = 0
        for n in names:
            total += build(n)
        print(f"{len(names)} models, {total} triangles")
        if args == ["all"]:
            park_ground.build()
