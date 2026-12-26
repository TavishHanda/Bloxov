"""Draws the faces the models left out where a player can see they're missing (0.41.68, owner: "make sure these textures
are filled in and it doesn't look like we could see through them").

To save triangles most pieces are drawn without their bottom (make_building.py no_bottom) and some without their back or
top. That's right for a table leg on the floor, but a lamp, a raised hut or a roof edge seen from below showed its
insides. Builder.box notes every face it leaves out (Builder.left_out); fill() looks from each one towards where a
player's eyes can be (standing, crouching, prone; at least LOW over a floor) and draws those that can be seen. Then it
does the same for the backs of what is drawn (a roof's tin without its boards, a sign without its back).

Needs `pip install embreex` (ray casting; only for building the models, the game doesn't use it).
"""
import math

import numpy as np

try:
    from embreex import rtcore_scene
    from embreex.mesh_construction import TriangleMesh
except ImportError as e:
    raise SystemExit("fill_gaps.py needs embreex: pip install embreex") from e

DIRS = 96                                   # looks per point, over the half sphere the face looks into
SIDES = np.array([(1, 0.1, 0), (-1, 0.1, 0), (0, 0.1, 1), (0, 0.1, -1), (0, 1, 0.1)], dtype=np.float64)
AWAY = (0.4, 0.8, 1.5, 3.0, 6.0, 10.0)      # metres: how far off the eyes are tried
LOW, HIGH = 0.35, 2.3                       # metres over a floor the eyes can be (prone .. a jump)
SMALLEST = 0.02                             # a face looking smaller than this (its size over its distance) isn't worth it
FEW = 8                                     # looks from one point that must get out for a back to be drawn (not a sliver under a box)
RIM = 0.05                                  # metres: how near a big face's edges it is looked at
SKIN = 0.005                                # metres: how far in front of a face its back is drawn, so anything drawn right
                                            # behind it (a roof's tin over its boards) still covers it
TOUCH = 0.004                               # metres: a face this close to what it stands on is covered


def _sphere():
    k = np.arange(DIRS)
    y = (k + 0.5) / DIRS                    # (even over the half sphere: 0 along the face .. 1 straight off it)
    a = k * math.pi * (3.0 - math.sqrt(5.0))
    r = np.sqrt(1.0 - y * y)
    return np.stack([r * np.cos(a), r * np.sin(a), y], axis=1)


class Looker:
    def __init__(self, builders, see_through, ground, footprint):
        tris, normals = [], []
        for b in builders:
            clear = {i for i, m in enumerate(b.mat_names) if m.partition("@")[0] in see_through}
            for face, n, m in zip(b.faces, b.normals, b.mats):
                if m in clear:
                    continue
                # (a hair out along its own look: of two faces back to back in one plane, a ray meets the right one)
                p = [tuple(b.verts[i][a] + n[a] * 0.0004 for a in range(3)) for i in face]
                for k in range(1, len(p) - 1):
                    tris.append((p[0], p[k], p[k + 1]))
                    normals.append(n)
        self.normals = np.array(normals, dtype=np.float64)
        self.scene = rtcore_scene.EmbreeScene()
        self.mesh = TriangleMesh(self.scene, np.array(tris, dtype=np.float32))
        self.ground, self.footprint = ground, footprint

    def cast(self, o, d):
        """Per ray: how far to the first face (inf: none), and that face's normal."""
        got = self.scene.run(o.astype(np.float32), d.astype(np.float32), query="INTERSECT", output=1)
        prim = got["primID"]
        far = np.where(prim >= 0, got["tfar"], np.inf)
        return far, np.where((prim >= 0)[:, None], self.normals[prim], 0.0)

    def over_floor(self, p):
        """How far under each point the floor is (inf: none; something else in the way: 0)."""
        far, n = self.cast(p, np.tile([0.0, -1.0, 0.0], (len(p), 1)))
        out = np.where(np.isfinite(far), np.where(n[:, 1] > 0.5, far, 0.0), np.inf)
        if self.ground is None:
            return out
        x0, z0, x1, z1 = self.footprint or (1.0, 1.0, 0.0, 0.0)
        outside = (p[:, 0] < x0) | (p[:, 0] > x1) | (p[:, 2] < z0) | (p[:, 2] > z1)
        ground = np.where(outside, p[:, 1] - self.ground(p), np.inf)
        return np.where(ground < 0.0, 0.0, np.minimum(out, ground))


    def inside(self, p):
        """True for points inside something hollow (a counter, a thick wall): most of what's round them shows its back."""
        backs = np.zeros(len(p), int)
        for d in SIDES:
            _far, n = self.cast(p, np.tile(d, (len(p), 1)))
            backs += (n * d).sum(axis=1) > 0.01
        return backs >= 3


def _seen(look, quads, normals, depths, sizes):
    """Which of these faces can be seen from somewhere a player's eyes can be."""
    mid = quads.mean(axis=1)
    sides = (quads + np.roll(quads, -1, axis=1)) / 2
    out_to = np.concatenate([quads, sides], axis=1) - mid[:, None]                                  # (F, 8, 3)
    long_ = np.maximum(np.linalg.norm(out_to, axis=2), 1e-9)[:, :, None]
    pts = np.concatenate([mid[:, None], mid[:, None] + out_to[:, :4] * 0.8,
                          mid[:, None] + out_to * np.maximum(0.8, 1.0 - RIM / long_)], axis=1)      # (F, 13, 3)
    # (the points by the edges: a roof's overhang shows only a strip of it; small faces don't need them)
    use = np.ones(pts.shape[:2], bool)
    use[:, 5:] = (sizes > 0.5)[:, None]
    F, S = pts.shape[:2]
    own = np.repeat(np.arange(F), S)[use.reshape(-1)]
    p, pn = pts.reshape(-1, 3)[use.reshape(-1)], normals[own]
    # Standing on or stuck in something: a face looking the other way lies across the piece or right against it.
    # (depth 0, the back of a drawn face: that would be the face itself)
    back = np.minimum(depths[own] * 0.9, 0.3)[:, None]
    far, hn = look.cast(p - pn * back, pn)
    open_ = ~((far < back[:, 0] + TOUCH) & ((hn * pn).sum(axis=1) < -0.9)) | (depths[own] == 0.0)
    # Something looking the same way already lies there (a barn's outside boards right against its inside ones).
    far, hn = look.cast(p + pn * 0.03, -pn)
    open_ &= ~((far < 0.05) & ((hn * pn).sum(axis=1) > 0.9))
    p, pn, own = p[open_] + pn[open_] * 0.002, pn[open_], own[open_]
    if not len(p):
        return np.zeros(F, bool)
    ref = np.where(np.abs(pn[:, :1]) < 0.9, [[1.0, 0.0, 0.0]], [[0.0, 0.0, 1.0]])
    u = np.cross(pn, ref)
    u /= np.linalg.norm(u, axis=1)[:, None]
    v = np.cross(pn, u)
    s = _sphere()
    d = (u[:, None] * s[None, :, :1] + v[:, None] * s[None, :, 1:2] + pn[:, None] * s[None, :, 2:]).reshape(-1, 3)
    o, own = np.repeat(p, DIRS, axis=0), np.repeat(own, DIRS)
    slant, point = np.tile(s[:, 2], len(p)), np.repeat(np.arange(len(p)), DIRS)
    far, _hn = look.cast(o, d)
    clear = np.zeros(len(o), bool)          # looks that end at somebody's eyes
    for away in AWAY:
        ok = np.nonzero((far > away + 0.1) & (sizes[own] * np.sqrt(slant) / away > SMALLEST) & ~clear)[0]
        if len(ok):
            eyes = o[ok] + d[ok] * away
            h = look.over_floor(eyes)
            good = (h > LOW) & (h < HIGH)
            ok, eyes = ok[good], eyes[good]
            clear[ok[~look.inside(eyes)]] = True
    looks = np.bincount(point[clear], minlength=len(p))
    out = np.zeros(F, bool)
    first = np.repeat(np.arange(F), S)[use.reshape(-1)][open_]
    out[first[looks >= np.where(depths[first] == 0.0, FEW, 1)]] = True
    return out


def _quads(corners):
    """Faces of three or more corners as four points each (the outline's spread, for the looks' starting points)."""
    return np.array([[q[len(q) * k // 4] for k in range(4)] for q in corners], dtype=np.float64)


def _sizes(corners):
    """Each face's size: the side of a square as big."""
    out = []
    for q in corners:
        q = np.array(q, dtype=np.float64)
        area = np.cross(q[1:-1] - q[0], q[2:] - q[0]).sum(axis=0)
        out.append(math.sqrt(np.linalg.norm(area) / 2))
    return np.array(out)


def _which(look, corners, normals, depths):
    """The numbers of the faces that can be seen."""
    quads, sizes = _quads(corners), _sizes(corners)
    out = []
    for part in np.array_split(np.arange(len(corners)), max(1, len(corners) // 2000)):
        out += part[_seen(look, quads[part], normals[part], depths[part], sizes[part])].tolist()
    return out


def _draw(b, pts, normal, mat, uvs, group):
    b.faces.append(list(range(len(b.verts), len(b.verts) + len(pts))))
    b.verts += [tuple(p) for p in pts]
    b.normals.append(normal)
    b.uvs.append(uvs)
    b.mats.append(b.mat_index(mat))
    b.groups.append(group)


def fill(builders, see_through=(), ground=None, footprint=None, pictures=(), leave=None):
    """Draws what can be seen missing in `builders` (models that stand together). `ground(points)`: the height of the
    ground, which no model draws, outside `footprint` (x0, z0, x1, z1). `pictures`: materials whose back is plain.
    `leave(builder, face)`: True for faces to leave alone (what sways). Returns how many faces it drew."""
    look = Looker(builders, see_through, ground, footprint)
    drawn = 0
    rows = [(b, r) for b in builders for r in b.left_out]
    if rows:
        for b, r in rows:                   # (where the box is now: pieces are turned and laid down after drawing)
            if None not in r["verts"]:
                r["corners"] = [b.verts[i] for i in r["verts"]]
        q = np.array([r["corners"] for _b, r in rows], dtype=np.float64)
        normals = np.cross(q[:, 1] - q[:, 0], q[:, 2] - q[:, 0])
        normals /= np.maximum(np.linalg.norm(normals, axis=1), 1e-12)[:, None]
        for i in _which(look, q, normals, np.array([r["depth"] for _b, r in rows])):
            b, r = rows[i]
            n = tuple(normals[i].tolist())
            _draw(b, r["corners"], n, r["mat"], r["uv"](r["corners"], n), r["group"])
            drawn += 1
        look = Looker(builders, see_through, ground, footprint)
    for b in builders:
        b.left_out = []
    rows = [(b, i) for b in builders for i in range(len(b.faces))
            if b.mat_names[b.mats[i]].partition("@")[0] not in see_through and not (leave and leave(b, i))]
    corners = [[b.verts[k] for k in b.faces[i]] for b, i in rows]
    normals = -np.array([b.normals[i] for b, i in rows], dtype=np.float64)
    for k in _which(look, corners, normals, np.zeros(len(rows))):
        b, i = rows[k]
        mat, uvs = b.mat_names[b.mats[i]], b.uvs[i]
        if mat.partition("@")[0] in pictures:
            mat, uvs = "trim", [(0.0, 0.0), (0.5, 0.0), (0.5, 0.5), (0.0, 0.5)][:len(uvs)] + [(0.0, 0.0)] * (len(uvs) - 4)
        back = [tuple(p[a] - normals[k][a] * SKIN for a in range(3)) for p in corners[k][::-1]]
        _draw(b, back, tuple(normals[k].tolist()), mat, uvs[::-1], b.groups[i])
        drawn += 1
    return drawn
