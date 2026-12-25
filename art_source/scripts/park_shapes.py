"""Hitboxes that follow the drawing (the park, 2026-12-22, owner: "hitboxes on ... every model and material ... actually
matching as it visually shows ... as pixel perfect as possible"). make_park.py draws each gray-box row of these kinds
and hands what it drew to `add()`; the triangles, made simpler, go to art_source/park_shapes.json, and
tools/gen_park.py collides with them instead of the row's box (run it again after make_park.py).

- SOLID: closed things (rocks, hedges, vehicles, shops, roofs): people, the AI and shots all meet the drawing
  (BoxMap `shaped_points`).
- OPEN: things you can see through (railings, benches, tables, lattice posts): shots and eyes meet the drawing (BoxMap
  `shot_points`), the box still stops people (`bar_boxes`), so nobody squeezes into them, as on Frontlines.

Made simpler: flat pieces that lie in one plane and fill it become one piece, corners closer than MERGE become one, small
clutter (SMALL) and thin rods on closed things are left out, and so is anything that stands out less than TOL from what's
kept already (trims, boards, bolts). A row whose drawing fills its box to within TOL keeps the box (12 triangles), and so
does a row not in the file (or moved since).
"""
import json
import math
import os

try:
    import numpy as np
except ImportError:      # (the generator only reads the file)
    np = None

PATH = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "park_shapes.json")
TOL = 0.06
MERGE = 0.08
SMALL = 0.5
THIN = 0.12
DETAIL = 1.0

SOLID = {
    "rock", "hedge_planter", "hedge", "topiary", "topiary_bed", "topiary_stand", "planter", "flower_bed", "statue",
    "plinth", "van", "car_body", "car_cabin", "bus", "truck", "container", "wreck", "cart", "util_cart", "cart_cab",
    "cart_trailer", "wagon", "kart", "bumper_car", "kiddie_train", "train", "boat", "teacup", "spinner_car",
    "spinner_arm", "para_arm", "para_car", "gondola", "swing_seat", "horse", "carousel_pole", "pirate_hull",
    "pirate_frame", "pirate_mast", "coaster_track", "wheel_rim", "wheel_leg", "wheel_axle", "pier", "monorail_pier",
    "piling", "post", "bin", "park_shed", "shed", "kiosk", "shop", "float", "float_top", "machine", "coffin",
    "gravestone", "crate", "cable_drum", "castle", "windmill", "tyre_wall", "slide", "fountain_tier", "fountain_rim",
    "seats", "barrier", "workbench", "cabinet", "desk", "counter", "stage_prop", "band_post", "sign_leg", "map_board", "pillar",
    "swing_base", "swing_mast", "swing_hat", "para_base", "para_mast", "spinner_base", "spinner_hub",
    "coaster_wreck", "works_flywheel", "works_drum", "works_engine", "works_generator", "works_boiler", "works_pump",
    "fu_gondola", "fu_column", "fu_counter", "fu_kitchen_line", "fu_low_table", "fu_display", "fu_bar",
    "fu_fountain_rim", "fu_fountain_stem", "fu_fountain_bowl", "fu_fountain_top",
    # over your head, only drawn before: shots went through them
    "shop_roof", "kiosk_roof", "park_shed_roof", "cart_awning", "awning", "band_roof", "picnic_roof", "shed_roof",
    "shelter_roof", "bumper_roof", "drop_hat", "map_cap",
}
OPEN = {
    "coaster_post", "fence", "band_rail", "queue_rail", "cell_bars", "bench", "table", "lounger", "picnic_screen",
    "bin_screen", "turnstile", "fu_table_set",
}
# (rows of these kinds that weren't solid before, and are only over your head)
OVERHEAD = {"shop_roof", "kiosk_roof", "park_shed_roof", "cart_awning", "band_roof", "shed_roof", "drop_hat", "map_cap"}
SKIP_MATS = ("water", "bush", "barbed", "cable", "rope")


def key(row):
    return " ".join([str(row.get("kind"))] + ["%.2f" % (v + 0.0) for v in (*row["pos"], *row["size"], row["yaw"], row["pitch"])]
                    ).replace("-0.00", "0.00")


def wanted(row):
    k = row.get("kind")
    return (k in SOLID or k in OPEN) and (row["solid"] or k in OVERHEAD)


def _hull(pts):
    """Convex hull of 2D points, counter-clockwise, points on its edges left out."""
    p = sorted(set((round(float(a), 4), round(float(b), 4)) for a, b in pts))
    if len(p) < 3:
        return p

    def half(seq):
        h = []
        for q in seq:
            while len(h) > 1 and (h[-1][0] - h[-2][0]) * (q[1] - h[-2][1]) - (h[-1][1] - h[-2][1]) * (q[0] - h[-2][0]) <= 1e-6:
                h.pop()
            h.append(q)
        return h[:-1]
    return half(p) + half(reversed(p))


def _area(h):
    return 0.5 * abs(sum(a[0] * b[1] - b[0] * a[1] for a, b in zip(h, h[1:] + h[:1])))


def _dist(p, T):
    """Distance from points p (n, 3) to the nearest of triangles T (m, 3, 3)."""
    best = np.full(len(p), 1e9)
    a, b, c = T[:, 0], T[:, 1], T[:, 2]
    n = np.cross(b - a, c - a)
    ln = np.linalg.norm(n, axis=1)
    ok = ln > 1e-9
    n[ok] /= ln[ok, None]
    for k in range(len(T)):
        if not ok[k]:
            continue
        d = (p - a[k]) @ n[k]
        q = p - d[:, None] * n[k]
        inside = np.ones(len(p), bool)
        edge = np.full(len(p), 1e9)
        for u, v in ((a[k], b[k]), (b[k], c[k]), (c[k], a[k])):
            e = v - u
            inside &= (np.cross(e, q - u) @ n[k]) >= -1e-9
            t = np.clip(((p - u) @ e) / max(e @ e, 1e-12), 0, 1)
            edge = np.minimum(edge, np.linalg.norm(p - (u + t[:, None] * e), axis=1))
        best = np.minimum(best, np.where(inside, np.abs(d), edge))
    return best


def _merge_corners(t):
    """The triangles with corners closer than MERGE made one (round tubes and bevels get fewer sides)."""
    reps, out = np.zeros((0, 3)), []
    ids = np.empty((len(t), 3), int)
    for i, tri in enumerate(t):
        for j, q in enumerate(tri):
            if len(reps):
                d = np.abs(reps - q).max(1)
                k = int(d.argmin())
                if d[k] < MERGE:
                    ids[i, j] = k
                    continue
            ids[i, j] = len(reps)
            reps = np.vstack([reps, q])
    seen = set()
    for a, b, c in ids:
        if a == b or b == c or a == c or frozenset((a, b, c)) in seen:
            continue
        seen.add(frozenset((a, b, c)))
        if np.linalg.norm(np.cross(reps[b] - reps[a], reps[c] - reps[a])) > 1e-4:
            out.append((reps[a], reps[b], reps[c]))
    return np.array(out).reshape(-1, 3, 3)


def _like_box(t, row):
    """True if the drawing fills the row's box: every spot on the box's sides and top is within TOL of it."""
    hx, hy, hz = (v / 2 for v in row["size"])
    pts = []
    for axis, sgn in ((0, -1), (0, 1), (2, -1), (2, 1), (1, 1)):
        a, b = [k for k in range(3) if k != axis]
        h = (hx, hy, hz)
        for u in np.linspace(-1, 1, max(3, min(160, int(h[a] / 0.15)))):
            for v in np.linspace(-1, 1, max(3, min(24, int(h[b] / 0.15)))):
                p = [0.0, 0.0, 0.0]
                p[axis], p[a], p[b] = sgn * h[axis], u * h[a], v * h[b]
                pts.append(p)
    from make_building import rot
    world = np.array([rot(tuple(p), row["yaw"], row["pitch"]) for p in pts]) + np.array(row["pos"])
    if not (_dist(world, t) < TOL).all():
        return False
    # ...and nothing drawn sticks out of it
    ends = np.array([rot(v, row["yaw"], row["pitch"]) for v in ((1, 0, 0), (0, 1, 0), (0, 0, 1))])
    local = np.abs((t.reshape(-1, 3) - np.array(row["pos"])) @ ends.T) - np.array((hx, hy, hz))
    return bool(local.max() < 2 * TOL)


def simplify(faces, solid, small=SMALL):
    """faces: (corner points, normal) of convex faces -> triangles (n, 3, 3), wound to face their normals."""
    planes = {}
    for pts, n in faces:
        n = np.array(n, float)
        p = np.array(pts, float)
        d = float(n @ p[0])
        planes.setdefault((*np.round(n, 2), round(d, 2)), []).append((p, n))
    pieces = []                                # each: its triangles
    for group in planes.values():
        n = group[0][1]
        u = np.cross(n, (0, 1, 0) if abs(n[1]) < 0.9 else (1, 0, 0))
        u /= np.linalg.norm(u)
        v = np.cross(n, u)
        flat = [[(float(q @ u), float(q @ v)) for q in p] for p, _ in group]
        areas = sum(_area(f) for f in flat)
        hull = _hull([q for f in flat for q in f])
        d = float(np.mean([n @ q for p, _ in group for q in p]))
        if len(group) > 1 and len(hull) > 2 and abs(_area(hull) - areas) < 0.02 * areas:
            pts = [u * a + v * b + n * d for a, b in hull]
            pieces.append(np.array([(pts[0], pts[k], pts[k + 1]) for k in range(1, len(pts) - 1)]))
            continue
        for p, _ in group:
            pieces.append(np.array([(p[0], p[k], p[k + 1]) for k in range(1, len(p) - 1)]))
    # whole parts (faces that share corners) together: biggest first, one that stands out nowhere is left out
    index, parent = {}, []

    def find(i):
        while parent[i] != i:
            parent[i] = parent[parent[i]]
            i = parent[i]
        return i
    for i, t in enumerate(pieces):
        parent.append(i)
        for q in t.reshape(-1, 3):
            k = tuple(np.round(q, 2))
            if k in index:
                parent[find(i)] = find(index[k])
            else:
                index[k] = i
    parts = {}
    for i, t in enumerate(pieces):
        parts.setdefault(find(i), []).append(t)
    parts = [np.concatenate(p) for p in parts.values()]
    parts.sort(key=lambda t: -float(np.linalg.norm(t.reshape(-1, 3).max(0) - t.reshape(-1, 3).min(0))))
    kept = np.zeros((0, 3, 3))
    for t in parts:
        q = t.reshape(-1, 3)
        size = np.linalg.svd(q - q.mean(0), full_matrices=False)[2]          # (its own axes: rods lie any way)
        ext = np.sort(np.ptp(q @ size.T, axis=0))
        if len(kept) and (np.linalg.norm(ext) < small or (solid and ext[1] < THIN)):
            continue
        if len(t) > 12:
            t = _merge_corners(t)
            if not len(t):
                continue
        pts = np.concatenate([t.reshape(-1, 3), t.mean(1)])
        if len(kept):
            lo, hi = pts.min(0) - TOL, pts.max(0) + TOL
            near = kept[(kept.max(1) >= lo).all(1) & (kept.min(1) <= hi).all(1)]
            if len(near) and _dist(pts, near).max() < TOL:
                continue
        kept = np.concatenate([kept, t])
    return kept


SHAPES = {}


def add(m, row, first):
    """The faces make_park drew for this row (from face number `first`)."""
    b = m.b
    skip = {i for i, name in enumerate(b.mat_names) if any(w in name for w in SKIP_MATS)}
    faces = [([b.verts[i] for i in f], n) for f, n, mt in zip(b.faces[first:], b.normals[first:], b.mats[first:]) if mt not in skip]
    if len(b.faces) == first and row["kind"] == "car_cabin":      # (the car's body draws its cabin too)
        SHAPES[key(row)] = [[], []]
    if not faces:
        return
    t = simplify(faces, row["kind"] in SOLID)
    if not len(t) or (row["solid"] and _like_box(t, row)):
        return
    # wound as the faces' normals (make_building's Builder.poly turns every face to its normal already)
    SHAPES[key(row)] = _pack(t, row["pos"])


def add_details(m, first):
    """What the zone's own dressing added since face `first` (girders, sign frames, braces...): the big parts that stand
    clear of every solid box, so shots don't go through them. Kept under "details", from the model's origin."""
    b = m.b
    skip = {i for i, name in enumerate(b.mat_names) if any(w in name for w in SKIP_MATS + ("line", "chain", "cloth", "awning"))}
    faces = [([b.verts[i] for i in f], n) for f, n, mt in zip(b.faces[first:], b.normals[first:], b.mats[first:]) if mt not in skip]
    if not faces:
        return
    from make_building import rot
    t = simplify(faces, True, DETAIL)
    if not len(t):
        return
    clear = np.ones(len(t), bool)                   # a triangle within 12 cm of (or inside) a solid box adds nothing
    for r in m.data["boxes"]:
        if not r["solid"]:
            continue
        ax = np.array([rot(v, r["yaw"], r["pitch"]) for v in ((1, 0, 0), (0, 1, 0), (0, 0, 1))])
        d = np.abs((t.reshape(-1, 3) - np.array(r["pos"])) @ ax.T) - np.array(r["size"]) / 2
        clear &= ~(d.max(1).reshape(-1, 3) < 0.12).all(1)
    if clear.any():
        SHAPES["details"] = _pack(t[clear], (0.0, 0.0, 0.0))


def _pack(t, pos):
    pts, index, ids = [], {}, []
    for q in np.rint((t.reshape(-1, 3) - np.array(pos)) * 200).astype(int).tolist():
        if tuple(q) not in index:
            index[tuple(q)] = len(index)
            pts += q
        ids.append(index[tuple(q)])
    return [pts, ids]


def triangles(shape, pos):
    """A saved shape as corner points (three a triangle), moved to `pos`: half centimetres from the row's middle."""
    pts, ids = shape
    return [tuple(pts[i * 3 + k] / 200.0 + pos[k] for k in range(3)) for i in ids]


def save(name):
    data = json.load(open(PATH)) if os.path.exists(PATH) else {}
    data[name] = SHAPES.copy()
    SHAPES.clear()
    with open(PATH, "w") as f:
        f.write("{\n" + ",\n".join(json.dumps(k) + ": " + json.dumps(data[k], separators=(",", ":")) for k in sorted(data)) + "\n}\n")
    return sum(len(v[1]) for v in data[name].values()) // 3
