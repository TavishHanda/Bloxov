"""The geometry half of tools/park_art_audit.gd (map art audit, 2026-12): run by it in stages, never by hand.

Stage 1 reads the dump (<out>/d_*: drawn triangles with materials, c_*: collision, floors.f32: where a player can
stand) and runs the checks that need no physics (zfight, float, uv, the drawn half of invisible), then asks Godot
for physics answers (<out>/next.json): which drawn points have player collision near (walk), which undrawn
collision faces are open air (invisible), what rays from reachable eyes hit first (see), how far a floating piece
is off what's under it. Later stages read the answers, then write <out>/report.txt and <out>/findings.json.
Each finding: check, severity (high/med/low), pos (world x, y, z), what (model or box, material), detail, n.

Whitelists (things meant to be that way) are the *_OK lists below: add to them by material or node name; on the
park, KIND_OK / FOR_LEAD judge a finding by the gray-box row it lies in (park_judge). After editing them,
`python3 tools/park_art_audit.py out=<out> stage=judge` re-judges the last run without Godot.
"""

import json
import math
import os
import pickle
import re
import sys
import time

import numpy as np

# Materials/nodes a player may walk through or that have no collision on purpose (substrings, lower case).
WALK_OK = ["bush", "leaves", "glass", "water", "sea", "lake", "pool", "ground", "road", "lot", "decal", "flag",
           "smoke", "ladder", "extract", "grass", "foliage", "cable", "wire", "rope", "chain", "lamp", "light",
           "far_wall", "far_roof", "field", "hill", "loot", "sign"]
# Pieces allowed to hang in the air (or float on nothing): lamps on cables, signs on wires, flags, birds, glass.
FLOAT_OK = ["glass", "lamp", "light", "cable", "wire", "rope", "chain", "flag", "bunting", "balloon", "bird",
            "cloud", "sign", "banner", "smoke", "leaves", "water", "sea", "lake", "pool", "far_wall", "far_roof",
            "hill", "field", "ladder",
            "extract"]          # (the extract zones' beams and mast whips: game markers that hang by design)
# Back faces it's fine to see (two-sided by design or see-through).
SEE_OK = ["glass", "water", "sea", "lake", "pool", "leaves", "bush", "decal", "fence", "flag", "smoke", "grass",
          "foliage"]
# Coplanar pairs that don't flicker (see-through or blended overlays drawn on purpose).
ZF_OK = ["decal"]

PLAYER_MASK = 1 | 16 | 128 | 256 | 512
EYE = 1.6
BAND = 2.0          # reachable volume: 0..BAND m above a reachable floor
ZF_EPS = 0.006      # faces this close (m) and parallel can z-fight
FLOAT_TOL = 0.03    # pieces closer than this touch
UV_STRETCH = 3.0    # one axis this many times the other
UV_DENSITY = 3.0    # texel density this many times off the model's own (either way)


# ------------------------------------------------------------------------------------------------- options and IO
def opts():
    o = {"out": "/tmp/park_audit", "only": "zfight,walk,see,float,uv,invisible", "step": "1.0", "shots": "0",
         "see_step": "3", "see_rays": "192", "pin_rays": "1500"}
    for a in sys.argv[1:]:
        k, _, v = a.partition("=")
        o[k] = v if v else "1"
    o["checks"] = set(o["only"].split(","))
    return o


O = opts()
OUT = O["out"]


def rd(name, dt, k=1):
    a = np.fromfile(os.path.join(OUT, name), dtype=dt)
    return a.reshape(-1, k) if k > 1 else a


def wr(name, arr):
    np.ascontiguousarray(arr).tofile(os.path.join(OUT, name))


def log(*a):
    print("park_art_audit.py:", *a, flush=True)


def area_rect():
    if "area" in O:
        f = [float(x) for x in O["area"].split(",")]
        return min(f[0], f[2]), min(f[1], f[3]), max(f[0], f[2]), max(f[1], f[3])
    return None


def in_area(p, margin=0.0):
    r = area_rect()
    if r is None:
        return np.ones(len(p), bool)
    return (p[:, 0] >= r[0] - margin) & (p[:, 0] <= r[2] + margin) & (p[:, 2] >= r[1] - margin) & (p[:, 2] <= r[3] + margin)


def load():
    meta = rd("d_meta.i32", np.int32, 4)
    V = rd("d_verts.f32", np.float32, 3)
    I = rd("d_idx.i32", np.int32)
    UVv = rd("d_uv.f32", np.float32, 2)
    C = rd("d_col.f32", np.float32, 4)
    srcs = json.load(open(os.path.join(OUT, "d_srcs.json")))
    mats = json.load(open(os.path.join(OUT, "d_mats.json")))
    tri, src, mat = [], [], []
    vo = io = 0
    for s, m, nv, ni in meta:
        t = (I[io:io + ni].reshape(-1, 3) + vo) if ni else np.arange(vo, vo + nv).reshape(-1, 3)
        tri.append(t)
        src.append(np.full(len(t), s, np.int32))
        mat.append(np.full(len(t), m, np.int32))
        vo += nv
        io += ni
    tri = np.concatenate(tri) if tri else np.zeros((0, 3), np.int64)
    G = {"P": V[tri].astype(np.float64), "UV": UVv[tri].astype(np.float64), "COL": C[tri][:, :, :3].mean(1),
         "SRC": np.concatenate(src) if src else np.zeros(0, np.int32),
         "MAT": np.concatenate(mat) if mat else np.zeros(0, np.int32), "srcs": srcs, "mats": mats}
    P = G["P"]
    N = np.cross(P[:, 2] - P[:, 0], P[:, 1] - P[:, 0])     # (Godot: clockwise is the front)
    A = np.linalg.norm(N, axis=1)
    G["N"] = N / np.maximum(A, 1e-12)[:, None]
    G["A"] = A / 2
    # collision
    CT = rd("c_tris.f32", np.float32, 9).reshape(-1, 3, 3).astype(np.float64)
    G["CP"] = CT
    G["CL"] = rd("c_layer.i32", np.int32)
    G["CB"] = rd("c_body.i32", np.int32)
    G["cbodies"] = json.load(open(os.path.join(OUT, "c_bodies.json")))
    F = rd("floors.f32", np.float32, 5).astype(np.float64)
    G["floors"] = F
    # names (lower case) per triangle source and material, for whitelists
    G["sname"] = [(s.get("name", "") + " " + s.get("model", "") + " " + s.get("colour", "")).lower() for s in srcs]
    G["mname"] = [(m.get("name", "") + " " + " ".join(m.get("tags", []))).lower() for m in mats]
    return G


def tri_name(G, t):
    s = G["srcs"][G["SRC"][t]]
    m = G["mats"][G["MAT"][t]]
    if s.get("kind") == "box":
        return "box %d (%s, %s)" % (s["box"], s.get("colour", "?"), "solid" if s.get("flag") == 1 else "looks only")
    return "%s [%s] %s" % (s.get("model", ""), m.get("name", ""), s.get("name", ""))


def whitelisted(G, tris, words):
    """Per triangle: its source's or material's name has one of `words`."""
    sbad = np.array([any(w in n for w in words) for n in G["sname"]], bool) if G["sname"] else np.zeros(0, bool)
    mbad = np.array([any(w in n for w in words) for n in G["mname"]], bool) if G["mname"] else np.zeros(0, bool)
    return sbad[G["SRC"][tris]] | mbad[G["MAT"][tris]]


def model_mask(G, tris):
    if "model" not in O:
        return np.ones(len(tris), bool)
    want = O["model"].lower()
    ok = np.array([want in (s.get("model", "") + " " + s.get("name", "")).lower() for s in G["srcs"]], bool)
    return ok[G["SRC"][tris]]


# ------------------------------------------------------------------------------------------------- geometry helpers
def tri_samples(P, step, idx=None):
    """Points spread over triangles (about one per step x step, plus each centroid); returns (points, triangle)."""
    if idx is None:
        idx = np.arange(len(P))
    T = P[idx]
    pts = [T.mean(1)]
    own = [idx]
    a, b, c = T[:, 0], T[:, 1], T[:, 2]
    area = 0.5 * np.linalg.norm(np.cross(b - a, c - a), axis=1)
    n = np.minimum((area / (step * step)).astype(np.int64), 20000)
    big = n > 0
    if big.any():
        rep = np.repeat(np.nonzero(big)[0], n[big])
        u, v = np.random.default_rng(1).random((2, len(rep)))
        flip = u + v > 1
        u[flip], v[flip] = 1 - u[flip], 1 - v[flip]
        pts.append(a[rep] + (b[rep] - a[rep]) * u[:, None] + (c[rep] - a[rep]) * v[:, None])
        own.append(idx[rep])
    return np.concatenate(pts), np.concatenate(own)


def closest_on_tri(p, a, b, c):
    """Closest points on triangles (a, b, c) to points p (all (n, 3)), Ericson's method, vectorized."""
    ab, ac, ap = b - a, c - a, p - a
    d1 = (ab * ap).sum(1); d2 = (ac * ap).sum(1)
    bp = p - b
    d3 = (ab * bp).sum(1); d4 = (ac * bp).sum(1)
    cp = p - c
    d5 = (ab * cp).sum(1); d6 = (ac * cp).sum(1)
    va = d3 * d6 - d5 * d4; vb = d5 * d2 - d1 * d6; vc = d1 * d4 - d3 * d2
    denom = va + vb + vc
    denom = np.where(np.abs(denom) < 1e-18, 1e-18, denom)
    v = vb / denom; w = vc / denom
    res = a + ab * v[:, None] + ac * w[:, None]
    # edges and corners
    with np.errstate(divide="ignore", invalid="ignore"):
        m = (vc <= 0) & (d1 >= 0) & (d3 <= 0)
        t = np.clip(d1 / (d1 - d3), 0, 1); res = np.where(m[:, None], a + ab * t[:, None], res)
        m2 = (vb <= 0) & (d2 >= 0) & (d6 <= 0)
        t = np.clip(d2 / (d2 - d6), 0, 1); res = np.where(m2[:, None], a + ac * t[:, None], res)
        m3 = (va <= 0) & ((d4 - d3) >= 0) & ((d5 - d6) >= 0)
        t = np.clip((d4 - d3) / ((d4 - d3) + (d5 - d6)), 0, 1); res = np.where(m3[:, None], b + (c - b) * t[:, None], res)
    res = np.where(((d1 <= 0) & (d2 <= 0))[:, None], a, res)
    res = np.where(((d3 >= 0) & (d4 <= d3))[:, None], b, res)
    res = np.where(((d6 >= 0) & (d5 <= d6))[:, None], c, res)
    return res


def components(n, ea, eb):
    """Connected components of n nodes joined by edges ea-eb: a label per node (min node index of its part)."""
    lab = np.arange(n)
    if len(ea) == 0:
        return lab
    ea = np.asarray(ea); eb = np.asarray(eb)
    while True:
        m = np.minimum(lab[ea], lab[eb])
        new = lab.copy()
        np.minimum.at(new, ea, m)
        np.minimum.at(new, eb, m)
        new = new[new]
        new = new[new]
        if np.array_equal(new, lab):
            return lab
        lab = new


def cell_clusters(pts, cell, payload=None):
    """Groups points into clumps of touching `cell`-sized cells. Returns a list of index arrays, biggest first."""
    if len(pts) == 0:
        return []
    k = np.floor(pts / cell).astype(np.int64)
    uk, inv = np.unique(k, axis=0, return_inverse=True)
    inv = inv.reshape(-1)
    look = {tuple(x): i for i, x in enumerate(uk)}
    ea, eb = [], []
    for i, x in enumerate(uk):
        for d in ((1, 0, 0), (0, 1, 0), (0, 0, 1), (1, 1, 0), (1, 0, 1), (0, 1, 1), (1, -1, 0), (1, 0, -1), (0, 1, -1)):
            j = look.get((x[0] + d[0], x[1] + d[1], x[2] + d[2]))
            if j is not None:
                ea.append(i); eb.append(j)
    lab = components(len(uk), ea, eb)[inv]
    order = np.argsort(lab, kind="stable")
    cuts = np.nonzero(np.diff(lab[order]))[0] + 1
    groups = np.split(order, cuts)
    groups.sort(key=len, reverse=True)
    return groups


def finding(check, sev, pos, what, detail, n=1, extra=None):
    f = {"check": check, "severity": sev, "pos": [round(float(x), 2) for x in pos], "what": what, "detail": detail,
         "n": int(n)}
    if extra:
        f.update(extra)
    return f


def band_keys(G, lateral=1):
    """Hash keys (x, z cells of `step`, y cells of 0.25 m) of the reachable volume, 0..BAND above reachable floors."""
    step = float(O["step"])
    F = G["floors"][G["floors"][:, 3] > 0]
    keys = []
    ys = np.arange(-2, int(BAND / 0.25) + 2)
    for dx in range(-lateral, lateral + 1):
        for dz in range(-lateral, lateral + 1):
            ix = np.floor(F[:, 0] / step).astype(np.int64) + dx
            iz = np.floor(F[:, 2] / step).astype(np.int64) + dz
            iy = np.floor(F[:, 1] / 0.25).astype(np.int64)
            for y in ys:
                keys.append(_key(ix, iy + y, iz))
    return np.unique(np.concatenate(keys)) if keys else np.zeros(0, np.int64)


def _key(ix, iy, iz):
    return ((ix + 100000) * 200003 + (iz + 100000)) * 40009 + (iy + 20000)


def in_band(pts, keys):
    step = float(O["step"])
    k = _key(np.floor(pts[:, 0] / step).astype(np.int64), np.floor(pts[:, 1] / 0.25).astype(np.int64),
             np.floor(pts[:, 2] / step).astype(np.int64))
    return np.isin(k, keys)


# ------------------------------------------------------------------------------------------------- 1. z-fighting
def colour_at(G, t, w, tex_cache):
    """The colour face t shows at barycentric weights w (vertex colour x albedo x texture), or None if unknown."""
    m = G["mats"][G["MAT"][t]]
    rgb = G["COL"][t] if m.get("vcol", True) else np.ones(3)
    rgb = rgb * np.array(m.get("albedo", [1, 1, 1]))
    if m.get("shader") and not m.get("tex"):
        return None
    if m.get("tex"):
        fn = m["tex"]
        if fn not in tex_cache:
            try:
                from PIL import Image
                tex_cache[fn] = np.asarray(Image.open(fn).convert("RGBA"), dtype=np.float32) / 255
            except Exception:
                tex_cache[fn] = None
        tx = tex_cache[fn]
        if tx is None:
            return None
        uv = (G["UV"][t] * w[:, None]).sum(0)
        h, wd = tx.shape[:2]
        px = tx[int(np.clip((uv[1] % 1.0) * h, 0, h - 1)), int(np.clip((uv[0] % 1.0) * wd, 0, wd - 1))]
        if px[3] < 0.3:
            return np.array([9.0, 9.0, 9.0])
        rgb = rgb * px[:3]
    return rgb


def clip_area(a, b):
    """Overlap of two 2D triangles (Sutherland-Hodgman): area and polygon."""
    def ccw(t):
        if (t[1][0] - t[0][0]) * (t[2][1] - t[0][1]) - (t[1][1] - t[0][1]) * (t[2][0] - t[0][0]) < 0:
            return [t[0], t[2], t[1]]
        return list(t)

    def inter(s, e, p1, p2):
        dc = (p1[0] - p2[0], p1[1] - p2[1]); dp = (s[0] - e[0], s[1] - e[1])
        n1 = p1[0] * p2[1] - p1[1] * p2[0]; n2 = s[0] * e[1] - s[1] * e[0]
        den = dc[0] * dp[1] - dc[1] * dp[0]
        if abs(den) < 1e-15:
            return e
        return ((n1 * dp[0] - n2 * dc[0]) / den, (n1 * dp[1] - n2 * dc[1]) / den)

    a = ccw(a); b = ccw(b); poly = a
    for i in range(3):
        p1, p2 = b[i], b[(i + 1) % 3]
        inside = lambda p: (p2[0] - p1[0]) * (p[1] - p1[1]) - (p2[1] - p1[1]) * (p[0] - p1[0]) >= 0
        res = []
        for k in range(len(poly)):
            cur, prev = poly[k], poly[k - 1]
            ic, ip = inside(cur), inside(prev)
            if ic:
                if not ip:
                    res.append(inter(prev, cur, p1, p2))
                res.append(cur)
            elif ip:
                res.append(inter(prev, cur, p1, p2))
        poly = res
        if not poly:
            return 0.0, None
    s = 0.0
    for k in range(len(poly)):
        s += poly[k - 1][0] * poly[k][1] - poly[k][0] * poly[k - 1][1]
    return abs(s) / 2, poly


def bary(q, c):
    T = np.array([[q[1][0] - q[0][0], q[2][0] - q[0][0]], [q[1][1] - q[0][1], q[2][1] - q[0][1]]])
    try:
        l = np.linalg.solve(T, np.array(c) - np.array(q[0]))
    except np.linalg.LinAlgError:
        return None
    return np.array([1 - l[0] - l[1], l[0], l[1]])


def check_zfight(G):
    P, N, A = G["P"], G["N"], G["A"]
    keep = (A > 1e-5) & in_area(P.mean(1), 2) & ~whitelisted(G, np.arange(len(P)), ZF_OK)
    idx = np.nonzero(keep)[0]
    Pk, Nk = P[idx], N[idx]
    d = (Nk * Pk[:, 0]).sum(1)
    nq = np.round(Nk * 50).astype(np.int64)
    dq = np.floor(d / ZF_EPS).astype(np.int64)
    key = (((nq[:, 0] + 60) * 128 + nq[:, 1] + 60) * 128 + nq[:, 2] + 60) * 4000003 + dq
    order = np.argsort(key, kind="stable")
    ks = key[order]
    cuts = np.nonzero(np.diff(ks))[0] + 1
    starts = np.concatenate([[0], cuts]); ends = np.concatenate([cuts, [len(ks)]])
    groups = {int(ks[s]): order[s:e] for s, e in zip(starts, ends)}
    want_model = model_mask(G, idx)
    hits = {}
    tex_cache = {}
    boxes = box_table(G)
    for k, base in groups.items():
        cand = np.concatenate([base, groups.get(k + 1, np.zeros(0, np.int64))])
        if len(cand) < 2:
            continue
        nb = len(base)
        n = Nk[cand[0]]
        ax = int(np.argmax(np.abs(n)))
        uu = [i for i in range(3) if i != ax]
        Q = Pk[cand][:, :, uu]
        lo = Q.min(1); hi = Q.max(1)
        o = np.argsort(lo[:, 0])
        los, his = lo[o], hi[o]
        for oi in range(len(o)):
            i = o[oi]
            # (sweep along the first in-plane axis)
            j_end = np.searchsorted(los[:, 0], his[oi, 0] - 1e-4, side="left")
            for oj in range(oi + 1, j_end):
                j = o[oj]
                if i >= nb and j >= nb:
                    continue
                if lo[j, 1] >= hi[i, 1] - 1e-4 or lo[i, 1] >= hi[j, 1] - 1e-4:
                    continue
                a, b = cand[i], cand[j]
                ta, tb = idx[a], idx[b]
                if G["SRC"][ta] == G["SRC"][tb] and G["srcs"][G["SRC"][ta]].get("kind") == "box":
                    continue
                if not (want_model[a] or want_model[b]):
                    continue
                if abs(d[a] - d[b]) > ZF_EPS or Nk[a] @ Nk[b] < 0.999:
                    continue
                ar, poly = clip_area([tuple(x) for x in Q[i]], [tuple(x) for x in Q[j]])
                if ar < 0.0004:
                    continue
                c = np.mean(np.array(poly), 0)
                wa, wb = bary(Q[i], c), bary(Q[j], c)
                pos = (Pk[a] * wa[:, None]).sum(0) if wa is not None else Pk[a].mean(0)
                # hidden: the overlap is inside another drawn box (both faces buried)
                if boxes is not None and point_in_boxes(boxes, (pos + Nk[a] * 0.02)[None], exclude={G["SRC"][ta], G["SRC"][tb]})[0]:
                    continue
                ca = colour_at(G, ta, wa, tex_cache) if wa is not None else None
                cb = colour_at(G, tb, wb, tex_cache) if wb is not None else None
                if ca is not None and cb is not None and np.abs(ca - cb).max() < 0.06:
                    continue
                pk = (min(G["SRC"][ta], G["SRC"][tb]), max(G["SRC"][ta], G["SRC"][tb]), G["MAT"][ta], G["MAT"][tb])
                h = hits.setdefault(pk, [0.0, [], ta, tb, 0.0])
                h[0] += ar
                h[1].append(pos)
                h[4] = max(h[4], abs(d[a] - d[b]))
    out = []
    for pk, (ar, ps, ta, tb, gap) in hits.items():
        ps = np.array(ps)
        # split one pair's overlaps into places 3 m apart
        for g in cell_clusters(ps, 3.0):
            frac = len(g) / len(ps)
            a2 = ar * frac
            sev = "high" if a2 > 0.05 else ("med" if a2 > 0.005 else "low")
            out.append(finding("zfight", sev, ps[g].mean(0), tri_name(G, ta) + "  vs  " + tri_name(G, tb),
                               "coplanar overlap %.3f m2, %.1f mm apart" % (a2, gap * 1000), len(g),
                               {"normal": [round(float(x), 3) for x in N[ta]], "area": a2}))
    return out


def box_table(G):
    """The drawn boxes (gray box map), for inside tests: centre, half size, yaw, pitch, source."""
    rows = [(i, s) for i, s in enumerate(G["srcs"]) if s.get("kind") == "box"]
    if not rows:
        return None
    src = np.array([i for i, _ in rows])
    # centre = mean of the box's triangles' vertices
    P = G["P"]
    isbox = np.isin(G["SRC"], src)
    tb = np.nonzero(isbox)[0]
    sums = np.zeros((len(G["srcs"]), 3)); cnt = np.zeros(len(G["srcs"]))
    np.add.at(sums, G["SRC"][tb], P[tb].mean(1)); np.add.at(cnt, G["SRC"][tb], 1)
    c = sums[src] / np.maximum(cnt[src], 1)[:, None]
    h = np.array([s["size"] for _, s in rows], float) / 2
    yaw = np.radians([s.get("yaw", 0) for _, s in rows])
    pitch = np.radians([s.get("pitch", 0) for _, s in rows])
    bush = np.array([any(w in G["sname"][i] for w in ("bush", "leaves", "water")) or s.get("colour") in ("bush", "water")
                     for i, s in rows])
    return {"src": src, "c": c, "h": h, "yaw": yaw, "pitch": pitch, "skip": bush}


def point_in_boxes(B, pts, exclude=(), margin=0.0):
    """Is each point inside a drawn box (not in `exclude` sources, not see-through)?"""
    res = np.zeros(len(pts), bool)
    near = np.ones(len(B["src"]), bool)
    for i, p in enumerate(pts):
        r = np.linalg.norm(B["h"], axis=1) + 0.1
        cand = np.nonzero((np.linalg.norm(B["c"] - p, axis=1) < r) & ~B["skip"])[0]
        for k in cand:
            if B["src"][k] in exclude:
                continue
            q = p - B["c"][k]
            cy, sy = math.cos(B["yaw"][k]), math.sin(B["yaw"][k])
            x = q[0] * cy - q[2] * sy
            z = q[0] * sy + q[2] * cy
            y = q[1]
            cp, sp = math.cos(B["pitch"][k]), math.sin(B["pitch"][k])
            y, z = y * cp + z * sp, -y * sp + z * cp
            hh = B["h"][k] - margin
            if abs(x) < hh[0] and abs(y) < hh[1] and abs(z) < hh[2]:
                res[i] = True
                break
    return res


# ------------------------------------------------------------------------------------------------- 4. floating
def pieces(G, tris):
    """Splits triangles into pieces: a box each, and each model's parts by shared corners (1 mm)."""
    P = G["P"][tris]
    src = G["SRC"][tris]
    v = np.round(P.reshape(-1, 3) * 1000).astype(np.int64)
    vk = np.concatenate([np.repeat(src, 3)[:, None].astype(np.int64), v], 1)
    _, vid = np.unique(vk, axis=0, return_inverse=True)
    vid = vid.reshape(-1, 3)
    nv = vid.max() + 1 if len(vid) else 0
    ea = np.concatenate([vid[:, 0], vid[:, 1]])
    eb = np.concatenate([vid[:, 1], vid[:, 2]])
    lab = components(nv, ea, eb)
    tl = lab[vid[:, 0]]
    _, piece = np.unique(tl, return_inverse=True)
    return piece.reshape(-1)


def check_float(G):
    _tick()
    P = G["P"]
    kinds = np.array([s.get("kind", "") for s in G["srcs"]])
    k = kinds[G["SRC"]]
    support = (k == "ground") | (k == "water") | whitelisted(G, np.arange(len(P)), ["water", "sea", "lake", "pool"])
    cand = np.nonzero(~support & (k != "glass") & (G["A"] > 1e-7) & in_area(P.mean(1), 5))[0]
    if len(cand) == 0:
        return [], []
    piece = pieces(G, cand)
    _tick("float pieces")
    npc = piece.max() + 1
    lo = np.full((npc, 3), np.inf); hi = np.full((npc, 3), -np.inf)
    np.minimum.at(lo, piece, P[cand].min(1)); np.maximum.at(hi, piece, P[cand].max(1))
    # ground/water support: a 2D grid of their triangles; a piece is held if its lowest corners are at or under it
    sup = np.nonzero(support)[0]
    anchored = np.zeros(npc, bool)
    if len(sup):
        S = P[sup]
        cell = 4.0
        smin = np.floor(S[:, :, [0, 2]].min(1) / cell).astype(int); smax = np.floor(S[:, :, [0, 2]].max(1) / cell).astype(int)
        grid = {}
        for t in range(len(S)):
            for gx in range(smin[t, 0], smax[t, 0] + 1):
                for gz in range(smin[t, 1], smax[t, 1] + 1):
                    grid.setdefault((gx, gz), []).append(t)
        # lowest corners of each piece, a cell at a time
        V = P[cand].reshape(-1, 3)
        vp = np.repeat(piece, 3)
        low = V[:, 1] <= lo[vp, 1] + 0.05
        V, vp = V[low], vp[low]
        vc = np.floor(V[:, [0, 2]] / cell).astype(int)
        order = np.lexsort((vc[:, 1], vc[:, 0]))
        vc, V, vp = vc[order], V[order], vp[order]
        cuts = np.nonzero(np.any(np.diff(vc, axis=0) != 0, axis=1))[0] + 1
        for g in np.split(np.arange(len(V)), cuts):
            if len(g) == 0:
                continue
            ts = grid.get((int(vc[g[0], 0]), int(vc[g[0], 1])))
            if not ts:
                continue
            h = _heights_on(S[ts], V[g, 0], V[g, 2])
            ok = V[g, 1] <= h + FLOAT_TOL
            anchored[vp[g[ok]]] = True
    _tick("float anchors")
    # contacts between pieces: overlapping boxes (grown by FLOAT_TOL), then checked closely unless both are plain boxes
    order_tris = np.argsort(piece, kind="stable")
    cuts = np.nonzero(np.diff(piece[order_tris]))[0] + 1
    ptris = np.split(cand[order_tris], cuts)
    cell = 2.0
    glo = np.floor((lo - FLOAT_TOL) / cell).astype(int); ghi = np.floor((hi + FLOAT_TOL) / cell).astype(int)
    big = np.prod(ghi - glo + 1, axis=1) > 4000
    grid = {}
    for p in np.nonzero(~big)[0]:
        for gx in range(glo[p, 0], ghi[p, 0] + 1):
            for gy in range(glo[p, 1], ghi[p, 1] + 1):
                for gz in range(glo[p, 2], ghi[p, 2] + 1):
                    grid.setdefault((gx, gy, gz), []).append(p)
    pairs = set()
    for lst in grid.values():
        if len(lst) < 2:
            continue
        arr = np.array(lst)
        L, H = lo[arr] - FLOAT_TOL, hi[arr] + FLOAT_TOL
        ov = np.all((L[:, None, :] <= H[None, :, :]) & (L[None, :, :] <= H[:, None, :]), axis=2)
        ii, jj = np.nonzero(np.triu(ov, 1))
        for a, b in zip(arr[ii], arr[jj]):
            pairs.add((int(a), int(b)) if a < b else (int(b), int(a)))
    for p in np.nonzero(big)[0]:   # (huge pieces: test against all)
        L, H = lo - FLOAT_TOL, hi + FLOAT_TOL
        ov = np.nonzero(np.all((L[p] <= H) & (L <= H[p]), axis=1))[0]
        for q in ov:
            if q != p:
                pairs.add((min(p, q), max(p, q)))
    _tick("float pairs")
    corners, axes = _box_shapes(G, ptris)
    ea, eb = [], []
    pairs = np.array(sorted(pairs), dtype=np.int64).reshape(-1, 2)
    boxy = (corners[pairs[:, 0], 0, 0] == corners[pairs[:, 0], 0, 0]) & (corners[pairs[:, 1], 0, 0] == corners[pairs[:, 1], 0, 0])
    if boxy.any():
        bp = pairs[boxy]
        t = _sat_touch(corners[bp[:, 0]], axes[bp[:, 0]], corners[bp[:, 1]], axes[bp[:, 1]])
        ea += list(bp[t, 0]); eb += list(bp[t, 1])
    for a, b in pairs[~boxy]:
        if _touch(G, ptris[a], ptris[b], lo[b] - FLOAT_TOL, hi[b] + FLOAT_TOL) or \
                _touch(G, ptris[b], ptris[a], lo[a] - FLOAT_TOL, hi[a] + FLOAT_TOL):
            ea.append(a); eb.append(b)
    _tick("float contacts")
    lab = components(npc, ea, eb)
    held = np.zeros(npc, bool)
    held[np.unique(lab[anchored])] = True
    floating = ~held[lab]
    ok = np.array([bool(whitelisted(G, t[:1], FLOAT_OK)[0]) for t in ptris])
    out = []
    probes = []
    want = model_mask(G, cand)
    for root in np.unique(lab[floating]):
        mem = np.nonzero(lab == root)[0]
        if ok[mem].all():
            continue
        ts = np.concatenate([ptris[m] for m in mem])
        if not want[np.isin(cand, ts)].any():
            continue
        L, H = lo[mem].min(0), hi[mem].max(0)
        size = H - L
        centre = (L + H) / 2
        sev = "high" if size.max() > 0.5 else ("med" if size.max() > 0.15 else "low")
        f = finding("float", sev, [centre[0], L[1], centre[2]], tri_name(G, ts[0]),
                    "%d piece(s) touching nothing that reaches the ground, %.2f x %.2f x %.2f m" % (len(mem), *size),
                    len(mem))
        out.append(f)
        probes.append([centre[0], L[1] - 0.005, centre[2], centre[0], L[1] - 60, centre[2]])
    return out, probes


def _heights_on(T, xs, zs):
    """Highest of triangles T (n, 3, 3) over each point (xs, zs); -inf where none is."""
    out = np.full(len(xs), -np.inf)
    a, b, c = T[:, 0], T[:, 1], T[:, 2]
    v0 = (c - a)[:, [0, 2]]; v1 = (b - a)[:, [0, 2]]
    d00 = (v0 * v0).sum(1); d01 = (v0 * v1).sum(1); d11 = (v1 * v1).sum(1)
    den = d00 * d11 - d01 * d01
    good = np.abs(den) > 1e-12
    den = np.where(good, den, 1)
    for s0 in range(0, len(xs), 512):
        q = np.stack([xs[s0:s0 + 512], zs[s0:s0 + 512]], 1)
        v2 = q[:, None, :] - a[None, :, [0, 2]]
        d20 = (v2 * v0[None]).sum(2); d21 = (v2 * v1[None]).sum(2)
        u = (d11 * d20 - d01 * d21) / den; v = (d00 * d21 - d01 * d20) / den
        inside = good[None] & (u >= -1e-6) & (v >= -1e-6) & (u + v <= 1 + 1e-6)
        h = a[None, :, 1] + u * (c - a)[None, :, 1] + v * (b - a)[None, :, 1]
        out[s0:s0 + 512] = np.where(inside, h, -np.inf).max(1)
    return out


def _height_on(T, x, z):
    """Height at (x, z) on the first of triangles T (n, 3, 3) whose xz footprint holds the point."""
    a, b, c = T[:, 0], T[:, 1], T[:, 2]
    v0 = c[:, [0, 2]] - a[:, [0, 2]]; v1 = b[:, [0, 2]] - a[:, [0, 2]]; v2 = np.array([x, z]) - a[:, [0, 2]]
    d00 = (v0 * v0).sum(1); d01 = (v0 * v1).sum(1); d11 = (v1 * v1).sum(1); d20 = (v2 * v0).sum(1); d21 = (v2 * v1).sum(1)
    den = d00 * d11 - d01 * d01
    ok = np.abs(den) > 1e-12
    den = np.where(ok, den, 1)
    u = (d11 * d20 - d01 * d21) / den; v = (d00 * d21 - d01 * d20) / den
    inside = ok & (u >= -1e-6) & (v >= -1e-6) & (u + v <= 1 + 1e-6)
    if not inside.any():
        return None
    k = np.nonzero(inside)[0]
    hs = a[k, 1] + u[k] * (c[k, 1] - a[k, 1]) + v[k] * (b[k, 1] - a[k, 1])
    return float(hs.max())


def _box_shapes(G, ptris):
    """Pieces that are boxes (12 triangles, 8 corners): their corners and 3 face directions (NaN otherwise)."""
    n = len(ptris)
    corners = np.full((n, 8, 3), np.nan)
    axes = np.full((n, 3, 3), np.nan)
    for i, t in enumerate(ptris):
        if len(t) != 12:
            continue
        v = np.unique(np.round(G["P"][t].reshape(-1, 3), 4), axis=0)
        if len(v) != 8:
            continue
        ns = []
        for nn in G["N"][t]:
            if not any(abs(nn @ m) > 0.999 for m in ns):
                ns.append(nn)
        if len(ns) != 3:
            continue
        corners[i] = v
        axes[i] = ns
    return corners, axes


def _sat_touch(ca, aa, cb, ab):
    """Separating-axis test for pairs of boxes (corners (n, 8, 3), axes (n, 3, 3)): closer than FLOAT_TOL?"""
    cr = np.cross(aa[:, :, None, :], ab[:, None, :, :]).reshape(len(ca), 9, 3)
    ax = np.concatenate([aa, ab, cr], 1)
    ln = np.linalg.norm(ax, axis=2)
    ok = ln > 1e-6
    ax = ax / np.where(ok, ln, 1)[:, :, None]
    pa = np.einsum("nkd,nvd->nkv", ax, ca)
    pb = np.einsum("nkd,nvd->nkv", ax, cb)
    gap = np.maximum(pb.min(2) - pa.max(2), pa.min(2) - pb.max(2))
    gap = np.where(ok, gap, -1)
    return (gap <= FLOAT_TOL).all(1)


def _touch(G, ta, tb, blo, bhi):
    """Does piece a (triangles ta) come within FLOAT_TOL of piece b (triangles tb)? Samples of a vs triangles of b."""
    P = G["P"]
    pts, _ = tri_samples(P, 0.2, ta)
    pts = np.concatenate([pts, P[ta].reshape(-1, 3), ((P[ta] + np.roll(P[ta], 1, axis=1)) / 2).reshape(-1, 3)])
    if not (G["N"][ta][:, 1] < -0.7).any():
        # (sweep) a box drawn without its underside (park_furniture's Frame leaves bottoms out): its footprint at
        # its lowest point is the bottom, so a table top on its legs' tops touches them
        ylo = P[ta][:, :, 1].min()
        flat = pts.copy()
        flat[:, 1] = ylo
        pts = np.concatenate([pts, flat])
        lo, hi = P[ta].min((0, 1)), P[ta].max((0, 1))
        bv = P[tb].reshape(-1, 3)
        if (np.all((bv[:, [0, 2]] >= lo[[0, 2]] - FLOAT_TOL) & (bv[:, [0, 2]] <= hi[[0, 2]] + FLOAT_TOL), axis=1)
                & (np.abs(bv[:, 1] - ylo) <= FLOAT_TOL)).any():
            return True
    pts = pts[np.all((pts >= blo) & (pts <= bhi), axis=1)]
    if len(pts) == 0:
        return False
    plo, phi = pts.min(0) - FLOAT_TOL, pts.max(0) + FLOAT_TOL
    B = P[tb]
    B = B[np.all((B.max(1) >= plo) & (B.min(1) <= phi), axis=1)]
    if len(B) == 0:
        return False
    for s in range(0, len(pts), 256):
        q = pts[s:s + 256]
        qq = np.repeat(q, len(B), axis=0)
        bb = np.tile(B, (len(q), 1, 1))
        if len(qq) > 4_000_000:
            for k in range(0, len(q)):
                c = closest_on_tri(np.repeat(q[k:k + 1], len(B), 0), B[:, 0], B[:, 1], B[:, 2])
                if (np.linalg.norm(c - q[k], axis=1) <= FLOAT_TOL).any():
                    return True
            continue
        c = closest_on_tri(qq, bb[:, 0], bb[:, 1], bb[:, 2])
        if (np.linalg.norm(c - qq, axis=1) <= FLOAT_TOL).any():
            return True
    return False


# ------------------------------------------------------------------------------------------------- 5. stretched UVs
_T = [0.0]


def _tick(what=None):
    if what and O.get("verbose"):
        log("  %s %.1f s" % (what, time.time() - _T[0]))
    _T[0] = time.time()


def check_uv(G):
    mats = G["mats"]
    tex = np.array([bool(m.get("tex")) and m.get("tw", 0) > 0 and not m.get("no_uv") for m in mats], bool)
    if not len(tex):
        return []
    P, UV, A = G["P"], G["UV"], G["A"]
    sel = np.nonzero(tex[G["MAT"]] & (A > 0.005) & in_area(P.mean(1), 2) & model_mask(G, np.arange(len(P))))[0]
    if len(sel) == 0:
        return []
    T = P[sel]
    tw = np.array([m.get("tw", 1) for m in mats], float)[G["MAT"][sel]]
    th = np.array([m.get("th", 1) for m in mats], float)[G["MAT"][sel]]
    U = UV[sel] * np.stack([tw, th], 1)[:, None, :]
    e1 = T[:, 1] - T[:, 0]; e2 = T[:, 2] - T[:, 0]
    x = e1 / np.maximum(np.linalg.norm(e1, axis=1), 1e-12)[:, None]
    n = np.cross(e1, e2); n /= np.maximum(np.linalg.norm(n, axis=1), 1e-12)[:, None]
    y = np.cross(n, x)
    W = np.stack([np.stack([(e1 * x).sum(1), (e1 * y).sum(1)], 1), np.stack([(e2 * x).sum(1), (e2 * y).sum(1)], 1)], 1)
    D = np.stack([U[:, 1] - U[:, 0], U[:, 2] - U[:, 0]], 1)          # rows: edge 1, edge 2 in pixels
    # J (2x2) maps world (x, y) to pixels: W @ J = D
    det = W[:, 0, 0] * W[:, 1, 1] - W[:, 0, 1] * W[:, 1, 0]
    det = np.where(np.abs(det) < 1e-12, 1e-12, det)
    Wi = np.stack([np.stack([W[:, 1, 1], -W[:, 0, 1]], 1), np.stack([-W[:, 1, 0], W[:, 0, 0]], 1)], 1) / det[:, None, None]
    J = Wi @ D
    s = np.linalg.svd(J, compute_uv=False)
    s1, s2 = s[:, 0], np.maximum(s[:, 1], 1e-6)
    dens = np.sqrt(s1 * s2)
    aniso = s1 / s2
    key = G["SRC"][sel].astype(np.int64) * 100000 + G["MAT"][sel]
    model_key = np.array([hash(G["srcs"][s].get("model", "")) % 100000 for s in G["SRC"][sel]]) * 100000 + G["MAT"][sel]
    med = np.zeros(len(sel))
    for k in np.unique(model_key):
        m = model_key == k
        w = A[sel][m]
        o = np.argsort(dens[m])
        cw = np.cumsum(w[o])
        med[m] = dens[m][o][np.searchsorted(cw, cw[-1] / 2)]
    ratio = dens / np.maximum(med, 1e-6)
    bad = (aniso > UV_STRETCH) | (ratio > UV_DENSITY) | (ratio < 1 / UV_DENSITY)
    out = []
    b = np.nonzero(bad)[0]
    if len(b) == 0:
        return out
    cent = T[b].mean(1)
    for g in cell_clusters(cent, 1.0):
        tt = sel[b[g]]
        area = A[tt].sum()
        if area < 0.02:
            continue
        sev = "high" if area > 0.5 else ("med" if area > 0.1 else "low")
        i0 = b[g][np.argmax(A[tt])]
        out.append(finding("uv", sev, cent[g].mean(0), tri_name(G, sel[i0]),
                           "%.2f m2 of texture %s: stretch %.1fx, density %.0f px/m vs the model's %.0f" %
                           (area, "stretched" if aniso[i0] > UV_STRETCH else "off-scale", aniso[i0], dens[i0], med[i0]),
                           len(g)))
    return out


# ------------------------------------------------------------------------------------------------- 2. walk-through
_SAME = None


def same_as_collision(G):
    """(drawn triangles that are also collision triangles, collision triangles that are also drawn), by corners."""
    global _SAME
    if _SAME is None:
        def tkey(T):
            k = np.round(T * 200).astype(np.int64)
            k = k[np.arange(len(T))[:, None], np.lexsort((k[:, :, 2], k[:, :, 1], k[:, :, 0]), axis=1)] if len(T) else k
            return k.reshape(len(T), 9)
        dk = tkey(G["P"]); ck = tkey(G["CP"])
        allk = np.concatenate([dk, ck])
        _, inv = np.unique(allk, axis=0, return_inverse=True)
        inv = inv.reshape(-1)
        di, ci = inv[:len(dk)], inv[len(dk):]
        _SAME = (np.isin(di, ci), np.isin(ci, di))
    return _SAME


def walk_points(G, keys):
    P = G["P"]
    ok = ~whitelisted(G, np.arange(len(P)), WALK_OK) & (G["A"] > 1e-6) & model_mask(G, np.arange(len(P)))
    kinds = np.array([s.get("kind", "") for s in G["srcs"]])
    flags = np.array([s.get("flag", -1) for s in G["srcs"]])
    ok &= ~np.isin(kinds[G["SRC"]], ["ground", "water", "road", "glass"])
    ok &= ~same_as_collision(G)[0]
    sel = np.nonzero(ok & in_area(P.mean(1), 1))[0]
    lo = P[sel].min(1); hi = P[sel].max(1)
    # (cheap pre-cut: triangles whose box touches the band)
    pts, own = tri_samples(P, 0.2, sel)
    pts = np.concatenate([pts, P[sel].reshape(-1, 3)])
    own = np.concatenate([own, np.repeat(sel, 3)])
    m = in_band(pts, keys)
    return pts[m], own[m]


def report_walk(G, pts, own, lvl):
    out = []
    names = {4: "high", 3: "med", 2: "low"}
    for level, sev in ((4, "high"), (3, "med"), (2, "low")):
        m = lvl >= level if level < 4 else lvl == 4
        if level < 4:
            m = lvl == level
        idx = np.nonzero(m)[0]
        for g in cell_clusters(pts[idx], 0.35):
            if len(g) < 3:
                continue
            q = pts[idx[g]]
            size = q.max(0) - q.min(0)
            if size.max() < 0.2:
                continue
            t = own[idx[g]]
            vals, cnt = np.unique(t, return_counts=True)
            far = {4: "> 0.35 m", 3: "0.15-0.35 m", 2: "0.05-0.15 m"}[level]
            out.append(finding("walk", sev, q.mean(0), tri_name(G, vals[np.argmax(cnt)]),
                               "drawn %.1f x %.1f x %.1f m in reach with no player collision within %s" % (*size, far),
                               len(g)))
    return out


# ------------------------------------------------------------------------------------------------- 6. invisible walls
def invisible_points(G, keys):
    CP, CL = G["CP"], G["CL"]
    if len(CP) == 0:
        return np.zeros((0, 3)), np.zeros((0, 3)), np.zeros(0, int)
    use = (CL & PLAYER_MASK) != 0
    # collision triangles drawn exactly (the gray box's own boxes and ground) are fine: drop them first
    same = same_as_collision(G)[1]
    A = 0.5 * np.linalg.norm(np.cross(CP[:, 1] - CP[:, 0], CP[:, 2] - CP[:, 0]), axis=1)
    sel = np.nonzero(use & ~same & (A > 1e-5) & in_area(CP.mean(1), 1))[0]
    if len(sel) == 0:
        return np.zeros((0, 3)), np.zeros((0, 3)), np.zeros(0, int)
    pts, own = tri_samples(CP, 0.25, sel)
    m = in_band(pts, keys)
    pts, own = pts[m], own[m]
    if len(pts) == 0:
        return pts, pts, own
    # drawn surfaces near (0.3 m cells, neighbours counted): drawn samples in the same region only
    lo, hi = pts.min(0) - 1, pts.max(0) + 1
    P = G["P"]
    near = np.nonzero(np.all((P.max(1) >= lo) & (P.min(1) <= hi), axis=1))[0]
    near = near[~np.isin(np.array([s.get("kind", "") for s in G["srcs"]])[G["SRC"][near]], ["water"])]
    dp, _ = tri_samples(P, 0.2, near)
    dp = np.concatenate([dp, P[near].reshape(-1, 3)])
    cell = 0.3
    dkeys = np.unique(_key(*[np.floor(dp[:, k] / cell).astype(np.int64) for k in (0, 1, 2)]))
    seen = np.zeros(len(pts), bool)
    base = [np.floor(pts[:, k] / cell).astype(np.int64) for k in (0, 1, 2)]
    for dx in (-1, 0, 1):
        for dy in (-1, 0, 1):
            for dz in (-1, 0, 1):
                seen |= np.isin(_key(base[0] + dx, base[1] + dy, base[2] + dz), dkeys)
    pts, own = pts[~seen], own[~seen]
    n = np.cross(CP[own, 2] - CP[own, 0], CP[own, 1] - CP[own, 0])
    n /= np.maximum(np.linalg.norm(n, axis=1), 1e-12)[:, None]
    return pts, n, own


def report_invisible(G, pts, own, free):
    out = []
    idx = np.nonzero(free)[0]
    for g in cell_clusters(pts[idx], 0.4):
        if len(g) < 4:
            continue
        q = pts[idx[g]]
        size = q.max(0) - q.min(0)
        b = G["cbodies"][G["CB"][own[idx[g[0]]]]]
        area = len(g) * 0.0625
        sev = "high" if area > 0.5 else ("med" if area > 0.15 else "low")
        out.append(finding("invisible", sev, q.mean(0), "%s (layer %d)" % (b["name"], b["layer"]),
                           "collision %.1f x %.1f x %.1f m in reach with nothing drawn within ~0.3 m" % tuple(size),
                           len(g)))
    return out


# ------------------------------------------------------------------------------------------------- 3. see-through
def fib_dirs(n, min_y=-0.8):
    i = np.arange(n) + 0.5
    phi = np.arccos(1 - 2 * i / n)
    th = math.pi * (1 + 5 ** 0.5) * i
    d = np.stack([np.cos(th) * np.sin(phi), np.cos(phi), np.sin(th) * np.sin(phi)], 1)
    return d[d[:, 1] >= min_y]


def see_eyes(G):
    F = G["floors"]
    F = F[(F[:, 3] > 0) & (F[:, 4] == 0)]
    step = float(O["step"])
    k = max(1, int(round(float(O["see_step"]) / step)))
    ix = np.floor(F[:, 0] / step).astype(int); iz = np.floor(F[:, 2] / step).astype(int)
    F = F[(ix % k == 0) & (iz % k == 0)]
    eyes = F[:, :3] + np.array([0, EYE, 0])
    return eyes[in_area(eyes)]


def see_rays(eyes, dirs, length=150.0):
    o = np.repeat(eyes, len(dirs), 0)
    d = np.tile(dirs, (len(eyes), 1))
    return np.concatenate([o, o + d * length], 1).astype(np.float32), d


def report_backfaces(G, eyes, dirs, ids, dist):
    out = []
    n = len(dirs)
    hit = ids >= 0
    t = np.where(hit, ids, 0)
    D = np.tile(dirs, (len(eyes), 1))
    back = hit & ((G["N"][t] * D).sum(1) > 0.05)
    cull = np.array([m.get("cull", 1) == 1 and not m.get("alpha") for m in G["mats"]], bool)
    back &= cull[G["MAT"][t]] & ~whitelisted(G, t, SEE_OK) & model_mask(G, t)
    b = np.nonzero(back)[0]
    if len(b) == 0:
        return out
    E = np.repeat(eyes, n, 0)
    hp = E[b] + D[b] * dist[b][:, None]
    for g in cell_clusters(hp, 1.0):
        rays = b[g]
        eyes_n = len(np.unique(rays // n))
        tt = ids[rays]
        vals, cnt = np.unique(tt, return_counts=True)
        dmin = float(dist[rays].min())
        sev = "high" if (len(g) >= 3 or dmin < 8) else "med"
        e = E[rays[np.argmin(dist[rays])]]
        out.append(finding("see", sev, hp[g].mean(0), tri_name(G, vals[np.argmax(cnt)]),
                           "back face seen (missing face / see-through) by %d ray(s) from %d spot(s), nearest %.1f m" %
                           (len(g), eyes_n, dmin), len(g), {"eye": [round(float(x), 2) for x in e]}))
    return out


def indoor(eyes, dirs, ids, dist):
    n = len(dirs)
    I = ids.reshape(len(eyes), n); Dd = dist.reshape(len(eyes), n)
    up = dirs[:, 1] > 0.9
    flat = np.abs(dirs[:, 1]) < 0.3
    roof = (I[:, up] >= 0).all(1) & (Dd[:, up] < 30).all(1)
    walls = ((I[:, flat] >= 0) & (Dd[:, flat] < 30)).mean(1) >= 0.85
    return roof & walls


def perp(d):
    a = np.where(np.abs(d[:, 1:2]) < 0.9, np.array([[0, 1, 0]]), np.array([[1, 0, 0]]))
    u = np.cross(d, a); u /= np.linalg.norm(u, axis=1)[:, None]
    v = np.cross(d, u)
    return u, v


# ------------------------------------------------------------------------------------------------- stages
def save_state(st):
    pickle.dump(st, open(os.path.join(OUT, "state.pkl"), "wb"))


def load_state():
    return pickle.load(open(os.path.join(OUT, "state.pkl"), "rb"))


def nxt(queries=None, done=False, shots=None):
    json.dump({"queries": queries or [], "done": done, "shots": shots or []}, open(os.path.join(OUT, "next.json"), "w"))


def stage1():
    t0 = time.time()
    G = load()
    log("%d drawn triangles, %d collision triangles, %d floors (%d reachable)" %
        (len(G["P"]), len(G["CP"]), len(G["floors"]), int((G["floors"][:, 3] > 0).sum())))
    st = {"findings": [], "times": {}}
    ck = O["checks"]
    keys = band_keys(G)
    q = []
    if "zfight" in ck:
        t = time.time(); f = check_zfight(G); st["zfight"] = f; st["times"]["zfight"] = time.time() - t
        log("zfight: %d before the buried test (%.1f s)" % (len(f), time.time() - t))
        if f:
            # (an overlap inside solid collision or under the ground is never seen)
            wr("q_zf.f32", np.array([np.array(x["pos"]) + np.array(x["normal"]) * 0.02 for x in f], np.float32))
            q.append({"kind": "cover", "in": "q_zf.f32", "out": "r_zf", "radii": []})
    if "uv" in ck:
        t = time.time(); f = check_uv(G); st["findings"] += f; st["times"]["uv"] = time.time() - t
        log("uv: %d (%.1f s)" % (len(f), time.time() - t))
    if "float" in ck:
        t = time.time(); f, probes = check_float(G); st["times"]["float"] = time.time() - t
        st["float"] = f
        log("float: %d (%.1f s)" % (len(f), time.time() - t))
        if probes:
            wr("q_float.f32", np.array(probes, np.float32))
            q.append({"kind": "rays", "in": "q_float.f32", "out": "r_float", "mask": "drawn"})
    if "walk" in ck:
        t = time.time(); pts, own = walk_points(G, keys); st["walk"] = (pts, own)
        wr("q_walk.f32", pts.astype(np.float32))
        q.append({"kind": "cover", "in": "q_walk.f32", "out": "r_walk"})
        st["times"]["walk"] = time.time() - t
        log("walk: %d points in reach to test" % len(pts))
    if "invisible" in ck:
        t = time.time(); pts, n, own = invisible_points(G, keys); st["inv"] = (pts, own)
        both = np.concatenate([pts + n * 0.04, pts - n * 0.04]).astype(np.float32)
        wr("q_inv.f32", both)
        q.append({"kind": "cover", "in": "q_inv.f32", "out": "r_inv", "radii": [0.02]})
        st["times"]["invisible"] = time.time() - t
        log("invisible: %d undrawn collision points in reach to test" % len(pts))
    if "see" in ck:
        eyes = see_eyes(G)
        dirs = fib_dirs(int(O["see_rays"]))
        rays, _ = see_rays(eyes, dirs)
        wr("q_see.f32", rays)
        q.append({"kind": "rays", "in": "q_see.f32", "out": "r_see", "mask": "drawn"})
        st["see"] = (eyes, dirs)
        log("see: %d eyes x %d rays" % (len(eyes), len(dirs)))
    st["t_py"] = time.time() - t0
    save_state(st)
    nxt(q)


def stage2():
    G = load()
    st = load_state()
    q = []
    if "zfight" in st:
        f = st.pop("zfight")
        if f:
            lv = rd("r_zf.u8", np.uint8)
            f = [x for x, l in zip(f, lv) if l != 0]
        st["findings"] += f
        log("zfight: %d" % len(f))
    if "float" in st:
        if os.path.exists(os.path.join(OUT, "r_float.f32")):
            dist = rd("r_float.f32", np.float32)
            for f, d in zip(st["float"], dist):
                f["detail"] += "; %s below" % ("nothing" if d < 0 else "%.2f m gap to what's" % (d + 0.005))
        st["findings"] += st.pop("float")
    if "walk" in st:
        pts, own = st.pop("walk")
        lvl = rd("r_walk.u8", np.uint8) if len(pts) else np.zeros(0, np.uint8)
        f = report_walk(G, pts, own, lvl)
        st["findings"] += f
        log("walk: %d" % len(f))
    if "inv" in st:
        pts, own = st.pop("inv")
        if len(pts):
            lv = rd("r_inv.u8", np.uint8).reshape(2, -1)
            free = (lv[0] >= 2) | (lv[1] >= 2)
        else:
            free = np.zeros(0, bool)
        f = report_invisible(G, pts, own, free)
        st["findings"] += f
        log("invisible: %d" % len(f))
    if "see" in st:
        eyes, dirs = st.pop("see")
        ids = rd("r_see.i32", np.int32) if len(eyes) else np.zeros(0, np.int32)
        dist = rd("r_see.f32", np.float32) if len(eyes) else np.zeros(0, np.float32)
        f = report_backfaces(G, eyes, dirs, ids, dist)
        st["findings"] += f
        log("see (back faces): %d" % len(f))
        # pinholes: indoor eyes, a dense fan; rays that escape while rays a hair either side hit the same thing
        ins = eyes[indoor(eyes, dirs, ids, dist)] if len(eyes) else eyes
        if len(ins):
            pd = fib_dirs(int(O["pin_rays"]), -0.5)
            rays, D = see_rays(ins, pd, 300.0)
            wr("q_pin.f32", rays)
            q.append({"kind": "rays", "in": "q_pin.f32", "out": "r_pin", "mask": "drawn"})
            st["pin"] = (ins, pd)
            log("see: %d indoor eyes x %d rays for pinholes" % (len(ins), len(pd)))
    save_state(st)
    if q:
        nxt(q)
    else:
        stage3(G, st)


def stage3(G=None, st=None):
    G = G or load()
    st = st or load_state()
    q = []
    if "pin" in st:
        ins, pd = st.pop("pin")
        ids = rd("r_pin.i32", np.int32); dist = rd("r_pin.f32", np.float32)
        esc = np.nonzero(ids < 0)[0]
        E = np.repeat(ins, len(pd), 0); D = np.tile(pd, (len(ins), 1))
        if len(esc):
            u, v = perp(D[esc])
            a = math.radians(0.15)
            nb = []
            for s in (u, -u, v, -v):
                d2 = D[esc] * math.cos(a) + s * math.sin(a)
                nb.append(np.concatenate([E[esc], E[esc] + d2 * 300.0], 1))
            wr("q_pin2.f32", np.concatenate(nb).astype(np.float32))
            q.append({"kind": "rays", "in": "q_pin2.f32", "out": "r_pin2", "mask": "drawn"})
            st["pin2"] = (E[esc], D[esc])
    if q:
        save_state(st)
        nxt(q)
        return
    stage4(G, st)


def stage4(G=None, st=None):
    G = G or load()
    st = st or load_state()
    q = []
    if "pin2" in st:
        E, D = st.pop("pin2")
        ids = rd("r_pin2.i32", np.int32).reshape(4, -1); dist = rd("r_pin2.f32", np.float32).reshape(4, -1)
        mid = []
        for a, b in ((0, 1), (2, 3)):
            ok = (ids[a] >= 0) & (ids[b] >= 0) & (np.abs(dist[a] - dist[b]) < 0.25 * np.maximum(dist[a], dist[b]) + 0.05)
            ok &= G["SRC"][np.maximum(ids[a], 0)] == G["SRC"][np.maximum(ids[b], 0)]
            mid.append(ok)
        slit = mid[0] | mid[1]
        k = np.nonzero(slit)[0]
        if len(k):
            dd = np.where(mid[0][k], (dist[0][k] + dist[1][k]) / 2, (dist[2][k] + dist[3][k]) / 2)
            hp = E[k] + D[k] * dd[:, None]
            tt = np.where(mid[0][k], ids[0][k], ids[2][k])
            for g in cell_clusters(hp, 1.0):
                w = 2 * dd[g].min() * math.tan(math.radians(0.15))
                st["findings"].append(finding("see", "high" if len(g) >= 2 else "med", hp[g].mean(0), tri_name(G, tt[g[0]]),
                                              "pinhole/slit: from inside, sky shows through a gap under %.0f mm wide (%d ray(s))" %
                                              (w * 1000, len(g)), len(g),
                                              {"eye": [round(float(x), 2) for x in E[k[g[0]]]]}))
        log("see (pinholes): %d" % int(sum(1 for f in st["findings"] if f["detail"].startswith("pinhole"))))
    # filters: area and model (findings outside are dropped)
    fs = st["findings"]
    if area_rect() is not None:
        fs = [f for f in fs if in_area(np.array([f["pos"]]))[0]]
    sev_rank = {"high": 0, "med": 1, "low": 2}
    fs.sort(key=lambda f: (sev_rank[f["severity"]], -f["n"]))
    st["findings"] = fs
    shots = int(O.get("shots", "0"))
    if shots and fs and "views" not in st:
        # pick an eye per shot: the finding's own (see), else reachable spots 2-10 m away with a clear line
        F = G["floors"][G["floors"][:, 3] > 0]
        top = fs[:shots]
        cand = []
        for i, f in enumerate(top):
            p = np.array(f["pos"])
            if "eye" in f:
                cand.append((i, f["eye"]))
                continue
            E = F[:, :3] + np.array([0, EYE, 0])
            d = np.linalg.norm(E - p, axis=1)
            o = np.nonzero((d > 2) & (d < 10))[0]
            o = o[np.argsort(d[o])][:12]
            for k in o:
                cand.append((i, list(E[k])))
            if len(o) == 0:
                cand.append((i, list(p + np.array([2.0, 1.5, 2.0]))))
        rays = np.array([list(e) + list(np.array(fs[i]["pos"])) for i, e in cand], np.float32)
        wr("q_view.f32", rays)
        st["views"] = cand
        save_state(st)
        nxt([{"kind": "rays", "in": "q_view.f32", "out": "r_view", "mask": "drawn"}])
        return
    views = []
    if "views" in st:
        cand = st["views"]
        dist = rd("r_view.f32", np.float32)
        best = {}
        for (i, e), d in zip(cand, dist):
            full = float(np.linalg.norm(np.array(fs[i]["pos"]) - np.array(e)))
            clear = d < 0 or d >= full - 0.15
            if i not in best or (clear and not best[i][1]):
                best[i] = (e, clear)
        for i, (e, clear) in sorted(best.items()):
            fs[i]["shot"] = "shot_%02d_%s" % (i, fs[i]["check"])
            views.append({"eye": [float(x) for x in e], "at": fs[i]["pos"], "name": fs[i]["shot"]})
    write_report(G, st)
    nxt(done=True, shots=views)


# ------------------------------------------------------------------------------------------------- the park's own judgement
# A park model is one mesh per zone, so names can't tell its pieces apart: on map=park each finding on a model is
# matched to the gray-box row it lies in (art_source/buildings/<model>.json, written by tools/gen_park.py) and judged
# by that row's kind. Whitelisted findings go to <out>/whitelisted.json with the reason; gray-box matters that need a
# collision or layout change (frozen in art passes) go to <out>/for_lead.json. Neither counts as a finding.
KIND_OK = {
    "walk": {
        "bush": "bushes are looks-only on purpose (you push through them; the gray box gives them no collision)",
        "flume_water": "water: you wade or swim through it", "wave_water": "water: you wade or swim through it",
        "pool_water": "water: you wade or swim through it", "far_water": "water",
        "fountain_water": "a fountain basin's still water (0.4 m deep): you wade through it",
        "fountain_tier": "the still water round a fountain's tiered middle (the water's centre lies in the tier's box, "
                         "so it carries the tier's name); the tier itself is solid to its box",
        "field": "the land outside the fence, below the park's ground (never reached)",
        "hill": "the land outside the fence", "road": "the roads outside the fence, below the park's ground",
        "marking": "paint on the ground",
        "band_roof": "the bandstand's eaves 3.0 m over its 0.3 m deck: over a 1.8 m capsule's head even at the top of "
                     "a jump from the deck (0.3 + 1.8 + 0.99 = 3.09 m) or the lawn; only a jump off the 10 cm railing reaches it",
        "kiosk_roof": "a kiosk's eave 2.6 m up: over a 1.8 m capsule's head, and beside the kiosk the capsule stays "
                      "0.4 m off it",
        "jump_ramp": "the stunt ramp's closed plank sides and bracing, under its sloped deck: the deck's edge keeps the "
                     "capsule out (under the high end the deck is 0.9-1.4 m up, below a 1.8 m capsule's head)",
        "stair_core": "the Drop Tower carriage's seats, 29 m up outside the core walls: the only floors near are the "
                      "stair landings inside the core (the wall's collision is between)",
        "deck": "the Drop Tower's deck brackets under the 42 m deck slab, outside the core: the floors near are the deck "
                "above them and the landings inside the core walls",
        "balcony": "the Drop Tower balcony's bearers, under its 21 m slab outside the core: the floors near are the "
                   "balcony above them and the landings inside the core walls",
        "wheel_rim": "the Sky Wheel's lowest rim pieces, just under the rim's box (2.1 m, 1.5 m over the platform): "
                     "nobody fits under it, and beside it a capsule's side stops at the box's edge",
        "cart_awning": "1.9 m up and only 0.1 m past the cart under it: the capsule (0.4 m round, 1.8 m tall) stays "
                       "0.4 m off the cart and fits under 1.9 m, and the 1.2 m cart is above a jump (0.99 m)",
    },
    "float": {
        "marking": "paint on the ground", "flume_water": "water surface", "wave_water": "water surface",
        "fountain_water": "water surface",
        "bench": "a bench's middle slats: they rest on its iron bearers, crossing them mid-edge (no corner near "
                 "the bearer, so the contact test can't see it; checked in a picture, 2026-12-18)",
    },
    "zfight": {
        "wheel_spoke": "spokes crossing at the Sky Wheel's hub (one paint, 0.02 m2): the wheel is a step 2 set-piece",
        "coaster_track": "track pieces meeting at a bend (one paint, 0.001 m2): the track is a step 2 set-piece",
    },
    "uv": {
        "fu_tall_clock": "the longcase clock's dial (0.09 m2): one painted clock face, drawn sharper than the case round it "
                         "(denser than the model, never blurred or stretched)",
    },
}
# Pinholes ("sky through a gap from inside") are real in open lattice rides and between far town blocks (streets).
PINHOLE_OK_MODELS = {"park_sky_wheel": "the wheel is an open lattice", "park_coaster": "the coaster is an open lattice",
                     "park_outside_n": "far town: gaps are streets", "park_outside_s": "far town: gaps are streets",
                     "park_outside_e": "far town: gaps are streets", "park_outside_w": "far town: gaps are streets"}
# Pieces hung off a solid box above its footprint (the capsule is kept 0.4 m off that box, and its top is above a
# jump): the carousel's poles over the horses.
OVER_OK = {"horse": "the carousel pole over a horse: the capsule stays 0.4 m off the horse, whose top (1.75 m) is "
                    "above a jump from the platform",
           "spinner_car": "the spinner's drop rod from the arm down to the middle of its car: 1 m in from the car's "
                          "2 m box, whose top (1.6 m) is above a jump",
           "gondola": "a Sky Wheel gondola's hanger, straight up from the middle of its roof (the gondola's box, 2.2 m "
                      "or more up, is above a jump)",
           "para_car": "the paratrooper seat's hanger rod: over its own car's box, 2.1 m up or more",
           "swing_seat": "a swing's chains just over its seat's box (1.6-2.2 m up: nobody fits under it or jumps onto "
                         "it, and beside it the capsule stays 0.4 m off)",
           "counter": "over a counter 1 m high or more (above a jump, so nobody stands there): the prizes hanging over a "
                      "game booth's counter, the jars and props standing on counters",
           "fu_kitchen_line": "the pots, boards and fryers on the hotel kitchen's steel cooking line (its box, 1.0 m, is above "
                              "a jump): set 0.15 m or more in from its edges, so the capsule beside it never meets them"}
# Single spots checked by eye (a picture from the reported eye): world (x, y, z), radius, reason.
SPOT_OK = [
    ((5.9, 17.0, 131.3), 0.6, "the clock balcony's west end: tower trim outside the tower wall and beyond the 1.1 m "
                              "balcony rail (no jump over it), 0.75 m or more from any capsule on the balcony"),
    ((14.15, 17.1, 131.25), 0.6, "the clock balcony's east end: tower trim outside the tower wall and beyond the 1.1 m "
                                 "balcony rail (no jump over it), 0.75 m or more from any capsule on the balcony"),
]
# Gray-box matters for the lead (need a collision or layout change, which art passes may not make): by kind, or by
# node name for things that aren't park models.
FOR_LEAD = {}
FOR_LEAD_NAMES = {
    ("float", "MonorailPower"): "the monorail power box (a gameplay node, Level/MonorailPower) hangs 0.65 m up, 0.45 m "
                                "in front of the control-room panel: move it onto the panel or the floor",
}
# The map's edge: invisible walls round the play area on purpose (as on every map).
EDGE = 180.0
# Walk findings this close to player collision: the eye sits on the capsule's axis, at least its radius (0.4 m) from
# any collision, so a surface within 0.15 m of collision is 0.25 m or more from every eye (door and window frames,
# sills, eaves, the corner fills at wall ends: art detail proud of a wall by design).
WALK_NEAR_OK = "0.05-0.15 m"


def _park_rows():
    rows = {}
    base = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "art_source", "buildings")
    if not os.path.isdir(base):
        return rows
    for f in os.listdir(base):
        if not (f.startswith("park_") and f.endswith(".json")):
            continue
        d = json.load(open(os.path.join(base, f)))
        if "origin" not in d:
            continue
        ox, _, oz = d["origin"]
        rows[f[:-5]] = [(b, (b["pos"][0] + ox, b["pos"][1], b["pos"][2] + oz)) for b in d["boxes"]]
    return rows


def _map_rows(name):
    """The gray-box rows of the other maps (only=depth): every model's, placed as the map scene places it, and Frontlines'
    outdoor pieces. Their kind is "<model>: <kind, or the box's colour>"."""
    base = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..")
    rows = {}
    if name == "old_bloxov":
        out = os.path.join(base, "art_source", "outdoor")
        for f in sorted(os.listdir(out)):
            if not re.fullmatch(r"outdoor_\d\d\.json", f):
                continue
            d = json.load(open(os.path.join(out, f)))
            ox, oz = d["origin"]
            rows[f[:-5]] = [(dict(b, kind="outdoor: " + p["kind"]), (b["pos"][0] + ox, b["pos"][1], b["pos"][2] + oz))
                            for p in d["pieces"] for b in p["boxes"]]
    scene = open(os.path.join(base, "scenes", "maps", name + ".tscn")).read()
    for node, model, xf in re.findall(r'\[node name="(\w+)"[^\]]*instance=ExtResource\("m_(\w+)"\)\]\ntransform = Transform3D\(([^)]*)\)', scene):
        path = os.path.join(base, "art_source", "buildings", model + ".json")
        if not os.path.exists(path):
            continue
        v = [float(q) for q in xf.split(",")]
        turn = math.degrees(math.atan2(v[2], v[0]))
        got = []
        for b in json.load(open(path))["boxes"]:
            x, y, z = b["pos"]
            got.append((dict(b, yaw=b["yaw"] + turn, kind="%s: %s" % (model, b.get("kind") or b["colour"])),
                        (v[0] * x + v[2] * z + v[9], y + v[10], v[6] * x + v[8] * z + v[11])))
        rows[node] = got
    return rows


def _row_at(rows, pos, tol=0.4):
    """The gray-box row a point lies in (or the nearest within tol m): its kind, or ""."""
    best = (tol, "")
    for b, c in rows:
        s = b["size"]
        d = [pos[0] - c[0], pos[1] - c[1], pos[2] - c[2]]
        if abs(d[0]) > max(s) + tol or abs(d[2]) > max(s) + tol or abs(d[1]) > max(s) + tol:
            continue
        # into the box's frame: undo yaw (about y), then pitch (about x)
        ya, pi = math.radians(b.get("yaw", 0.0)), math.radians(b.get("pitch", 0.0))
        x = d[0] * math.cos(ya) - d[2] * math.sin(ya)
        z = d[0] * math.sin(ya) + d[2] * math.cos(ya)
        y = d[1] * math.cos(pi) + z * math.sin(pi)
        z = -d[1] * math.sin(pi) + z * math.cos(pi)
        q = [max(abs(x) - s[0] / 2, 0.0), max(abs(y) - s[1] / 2, 0.0), max(abs(z) - s[2] / 2, 0.0)]
        dist = math.sqrt(sum(v * v for v in q))
        if dist < best[0] or (dist == 0.0 and best[0] == 0.0 and not b.get("solid")):
            best = (dist, b.get("kind") or "")
    return best[1]


def _over(rows, pos):
    """The kind of a solid row whose footprint (x, z) holds pos, under it."""
    for b, c in rows:
        if not b.get("solid") or b.get("pitch"):
            continue
        s = b["size"]
        dx, dz = pos[0] - c[0], pos[2] - c[2]
        ya = math.radians(b.get("yaw", 0.0))
        x, z = dx * math.cos(ya) - dz * math.sin(ya), dx * math.sin(ya) + dz * math.cos(ya)
        if abs(x) <= s[0] / 2 and abs(z) <= s[2] / 2 and c[1] + s[1] / 2 <= pos[1]:
            if b.get("kind") in OVER_OK and (b["kind"] != "counter" or c[1] + s[1] / 2 >= 1.0):
                return b["kind"]
    return ""


def _water_near(rows, pos, r=3.0):
    return any(b.get("kind") in ("flume_water", "wave_water", "pool_water") and abs(c[0] - pos[0]) < max(b["size"]) / 2 + r
               and abs(c[2] - pos[2]) < max(b["size"]) / 2 + r and abs(c[1] - pos[1]) < 0.3 for b, c in rows)


def _near_opening(openings, pos, r=0.6, depth=2.0):
    for o in openings:
        a = pos[0] if o["axis"] == "x" else pos[2]
        d = pos[2] if o["axis"] == "x" else pos[0]
        if abs(d - o["at"]) < depth and o["a0"] - r < a < o["a1"] + r and o["y0"] - r < pos[1] < o["y1"] + r:
            return True
    return False


def _park_openings():
    out = {}
    base = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "art_source", "buildings")
    for f in os.listdir(base) if os.path.isdir(base) else []:
        if f.startswith("park_") and f.endswith(".json"):
            d = json.load(open(os.path.join(base, f)))
            if "origin" not in d:
                continue
            ox, _, oz = d["origin"]
            out[f[:-5]] = [dict(o, at=o["at"] + (oz if o["axis"] == "x" else ox),
                                a0=o["a0"] + (ox if o["axis"] == "x" else oz), a1=o["a1"] + (ox if o["axis"] == "x" else oz))
                           for o in d.get("openings", [])]
    return out


def _drawn(detail):
    try:
        t = detail.split("drawn ")[1].split(" m")[0].split(" x ")
        return [float(v) for v in t]
    except (IndexError, ValueError):
        return None


_WALL = {}


def _seg_hits(e, q, T):
    """Per segment e[i] -> q[i]: does it cross any triangle of T (Moller-Trumbore, all pairs)?"""
    d = q - e
    e1, e2 = T[:, 1] - T[:, 0], T[:, 2] - T[:, 0]
    p = np.cross(d[:, None, :], e2[None, :, :])
    det = np.einsum("stk,tk->st", p, e1)
    ok = np.abs(det) > 1e-12
    inv = np.where(ok, 1.0 / np.where(ok, det, 1.0), 0.0)
    s = e[:, None, :] - T[None, :, 0]
    u = np.einsum("stk,stk->st", s, p) * inv
    qq = np.cross(s, e1[None, :, :])
    v = np.einsum("sk,stk->st", d, qq) * inv
    t = np.einsum("tk,stk->st", e2, qq) * inv
    return (ok & (u >= 0) & (v >= 0) & (u + v <= 1) & (t > 0.0) & (t < 1.0)).any(1)


def _walled_off(f):
    """True when a walk finding can't be touched: the band is 'within 1 m of a reachable floor' and so reaches through
    walls and slabs, so here every corner and the middle of the finding's drawn box is checked against every
    reachable floor cell within 2 m (and 0.5 m above to 2.25 m below the point): the segment from the capsule's axis
    over that cell (at the point's height, kept 0.3-1.7 m over the floor) to the point must cross player collision,
    for every pair, or the capsule's body (0.5, 1 and 1.5 m up) must be stopped on its way to it.
    (Cornices outside a parapet, Juliet balconies outside a window's wall, things under a deck.)"""
    if "F" not in _WALL:
        try:
            F = rd("floors.f32", np.float32, 5).astype(np.float64)
            CT = rd("c_tris.f32", np.float32, 9).reshape(-1, 3, 3).astype(np.float64)
            CL = rd("c_layer.i32", np.int32)
        except (OSError, ValueError):
            _WALL["F"] = None
            return False
        _WALL["F"] = F[F[:, 3] > 0][:, :3]
        CT = CT[(CL & PLAYER_MASK) != 0]
        _WALL["CT"], _WALL["lo"], _WALL["hi"] = CT, CT.min(1), CT.max(1)
    if _WALL["F"] is None:
        return False
    F, CT = _WALL["F"], _WALL["CT"]
    dr = _drawn(f["detail"])
    if not dr:
        return False
    c = np.array(f["pos"], np.float64)
    h = np.array(dr) * 0.45
    qs = [c] + [c + h * np.array(s) for s in ((sx, sy, sz) for sx in (-1, 1) for sy in (-1, 1) for sz in (-1, 1))]
    for q in qs:
        near = F[(np.abs(F[:, 0] - q[0]) <= 2.0) & (np.abs(F[:, 2] - q[2]) <= 2.0) & (F[:, 1] <= q[1] + 2.25) &
                 (F[:, 1] >= q[1] - 2.5)]
        if not len(near):
            continue
        e = near.copy()
        e[:, 1] = np.clip(q[1], near[:, 1] + 0.3, near[:, 1] + 1.7)
        lo = np.minimum(np.minimum(e.min(0), q), near.min(0) + [0, 0.5, 0])
        hi = np.maximum(np.maximum(e.max(0), q), near.max(0) + [0, 1.5, 0])
        m = np.all((_WALL["hi"] >= lo - 0.01) & (_WALL["lo"] <= hi + 0.01), 1)
        T = CT[m]
        if not len(T):
            return False
        blocked = _seg_hits(e, np.repeat(q[None, :], len(e), 0), T)
        # the body: the capsule (upright, rigid) must also get its whole height (0.5, 1.0, 1.5 m over the floor) to
        # under or beside the point: collision crossed on the way stops the capsule 0.4 m (its radius) before it, so
        # the point is out of its reach (a sill or a parapet under an opening keeps it out where the eye sees through)
        hv = q[None, [0, 2]] - e[:, [0, 2]]
        hl = np.linalg.norm(hv, axis=1)
        k = np.ones_like(hl)
        for dy in (0.5, 1.0, 1.5):
            a0 = near.copy()
            a0[:, 1] += dy
            a1 = a0.copy()
            a1[:, 0] += hv[:, 0] * k
            a1[:, 2] += hv[:, 1] * k
            blocked |= _seg_hits(a0, a1, T)
        if not blocked.all():
            return False
    return True


_EDGE = {}


def _on_edge(pos, tol=0.02):
    """Is a point within tol m of an edge of a drawn triangle (from the run's dump)?"""
    if "P" not in _EDGE:
        try:
            meta = rd("d_meta.i32", np.int32, 4)
            V = rd("d_verts.f32", np.float32, 3)
            I = rd("d_idx.i32", np.int32)
        except (OSError, ValueError):
            _EDGE["P"] = None
            return False
        tri, mat, vo, io = [], [], 0, 0
        for _s, _m, nv, ni in meta:
            t = (I[io:io + ni].reshape(-1, 3) + vo) if ni else np.arange(vo, vo + nv).reshape(-1, 3)
            tri.append(t)
            mat.append(np.full(len(t), _m, np.int32))
            vo += nv
            io += ni
        P = V[np.concatenate(tri)].astype(np.float64)
        mats = json.load(open(os.path.join(OUT, "d_mats.json")))
        clear = np.array([bool(mm.get("alpha")) or "glass" in mm.get("name", "").lower() for mm in mats], bool)
        _EDGE["P"], _EDGE["lo"], _EDGE["hi"] = P, P.min(1), P.max(1)
        _EDGE["solid"] = ~clear[np.concatenate(mat)]
    if _EDGE["P"] is None:
        return False
    q = np.array(pos, np.float64)
    m = np.all((_EDGE["lo"] <= q + tol) & (_EDGE["hi"] >= q - tol), 1)
    for T in _EDGE["P"][m]:
        for a, b in ((T[0], T[1]), (T[1], T[2]), (T[2], T[0])):
            d = b - a
            t = np.clip(np.dot(q - a, d) / max(np.dot(d, d), 1e-12), 0.0, 1.0)
            if np.linalg.norm(a + d * t - q) <= tol:
                return True
    return False


def _seg_seg(p1, q1, p2, q2):
    """Closest distance between segments p1q1 and p2q2."""
    d1, d2, r = q1 - p1, q2 - p2, p1 - p2
    a, e, f = np.dot(d1, d1), np.dot(d2, d2), np.dot(d2, r)
    c, b = np.dot(d1, r), np.dot(d1, d2)
    den = a * e - b * b
    s = np.clip((b * f - c * e) / den, 0.0, 1.0) if den > 1e-12 else 0.0
    t = (b * s + f) / e if e > 1e-12 else 0.0
    if t < 0.0:
        t, s = 0.0, np.clip(-c / a, 0.0, 1.0)
    elif t > 1.0:
        t, s = 1.0, np.clip((b - c) / a, 0.0, 1.0)
    return float(np.linalg.norm(p1 + d1 * s - (p2 + d2 * t)))


def _through_seam(eye, pos, tol=0.01):
    """Does the ray from eye to pos pass within tol m of a drawn triangle's edge on the way (a seam it slipped
    through), or end on one?"""
    _on_edge(pos)                                       # (loads the dump)
    if _EDGE.get("P") is None:
        return False
    e, q = np.array(eye, np.float64), np.array(pos, np.float64)
    m = np.all((_EDGE["lo"] <= np.maximum(e, q) + tol) & (_EDGE["hi"] >= np.minimum(e, q) - tol), 1)
    for T in _EDGE["P"][m]:
        for a, b in ((T[0], T[1]), (T[1], T[2]), (T[2], T[0])):
            if _seg_seg(e, q, a, b) <= tol:
                return True
    return False


def _hidden(eye, pos):
    """Is the spot hidden from the eye: an opaque drawn triangle crosses the straight line before it (the ray that
    reported it slipped through that triangle: the ray test's noise)?"""
    _on_edge(pos)
    if _EDGE.get("P") is None:
        return False
    e, q = np.array(eye, np.float64), np.array(pos, np.float64)
    m = np.all((_EDGE["lo"] <= np.maximum(e, q)) & (_EDGE["hi"] >= np.minimum(e, q)), 1) & _EDGE["solid"]
    T = _EDGE["P"][m]
    if not len(T):
        return False
    d = q - e
    e1, e2 = T[:, 1] - T[:, 0], T[:, 2] - T[:, 0]
    p = np.cross(d, e2)
    det = (p * e1).sum(1)
    ok = np.abs(det) > 1e-12
    inv = np.where(ok, 1.0 / np.where(ok, det, 1.0), 0.0)
    sv = e - T[:, 0]
    u = (sv * p).sum(1) * inv
    qq = np.cross(sv, e1)
    v = (qq * d).sum(1) * inv
    t = (qq * e2).sum(1) * inv
    return bool((ok & (u >= 0.02) & (v >= 0.02) & (u + v <= 0.98) & (t > 0.01) & (t < 0.97)).any())


def park_judge(fs):
    """Splits findings into (kept, whitelisted, for_lead) for map=park."""
    if O.get("map", "park") != "park":
        return fs, [], []
    rows = _park_rows()
    opens = _park_openings()
    keep, ok, lead = [], [], []
    for f in fs:
        model = f["what"].split(" ")[0]
        kind = _row_at(rows[model], f["pos"]) if model in rows else ""
        f["kind"] = kind
        why = None
        dr = _drawn(f["detail"]) if f["check"] == "walk" else None
        lead_name = next((v for (c, n), v in FOR_LEAD_NAMES.items() if c == f["check"] and n in f["what"]), None)
        if lead_name:
            f["why"] = lead_name
            lead.append(f)
            continue
        spot = next((r for (c, rr, r) in SPOT_OK if math.dist(c, f["pos"]) <= rr), None)
        if spot:
            why = spot
        elif f["check"] == "walk" and WALK_NEAR_OK in f["detail"]:
            why = "within 0.15 m of collision: 0.25 m or more from every eye"
        elif dr and "0.15-0.35 m" in f["detail"] and dr[0] <= 0.05 and dr[2] <= 0.05:
            why = ("the upright outer edge of a corner fill (0.21 m off both walls' collision): the eye, on the capsule's "
                   "axis, stays 0.28 m or more from it")
        elif dr and dr[1] < 0.01 and model in rows and _water_near(rows[model], f["pos"]):
            why = "a water surface: you wade through it"
        elif f["check"] == "walk" and _walled_off(f):
            why = ("walled off: from every reachable floor within 2 m, the way to it crosses player collision (behind a "
                   "wall, a parapet or a slab)")
        elif f["check"] == "walk" and model in rows and _over(rows[model], f["pos"]):
            why = OVER_OK[_over(rows[model], f["pos"])]
        elif f["check"] == "see" and "pinhole" in f["detail"] and model in PINHOLE_OK_MODELS:
            why = PINHOLE_OK_MODELS[model]
        elif f["check"] == "see" and "pinhole" in f["detail"] and kind == "fence":
            why = "between a fence's bars: the gaps are real (the fence is an open railing)"
        elif f["check"] == "see" and "pinhole" in f["detail"] and _near_opening(opens.get(model, []), f["pos"]):
            why = "a door or window: a real opening"
        elif f["check"] == "see" and "by 1 ray(s) from 1 spot(s)" in f["detail"] and \
                float(f["detail"].split("nearest ")[1].split(" m")[0]) >= 20.0:
            why = "one grazing ray from one spot 20 m+ away (of thousands): sampling noise on a thin edge"
        elif f["check"] == "see" and "back face" in f["detail"] and f["n"] <= 3 and "eye" in f and \
                _hidden(f["eye"], f["pos"]):
            why = ("1-3 rays to a spot the nearest eye can't see: an opaque face (well inside its edges) crosses the "
                   "line first, so the ray slipped through it (the ray test's noise, not a hole)")
        elif f["check"] == "see" and "back face" in f["detail"] and f["n"] <= 3 and "eye" in f and \
                _through_seam(f["eye"], f["pos"]):
            why = ("1-3 rays (of 192 from each of thousands of eyes) that pass within 1 cm of a drawn edge on the way: "
                   "a ray slipping through a seam where faces meet edge to edge (the ray test's noise: no gap is drawn)")
        elif kind in KIND_OK.get(f["check"], {}):
            why = KIND_OK[f["check"]][kind]
        elif f["check"] == "invisible" and max(abs(f["pos"][0]), abs(f["pos"][2])) >= EDGE:
            why = "the map's edge wall"
        if (f["check"], kind) in FOR_LEAD:
            f["why"] = FOR_LEAD[(f["check"], kind)]
            lead.append(f)
        elif why:
            f["why"] = why
            ok.append(f)
        else:
            keep.append(f)
    return keep, ok, lead


def write_report(G, st):
    fs = st["findings"]
    json.dump(fs, open(os.path.join(OUT, "findings_all.json"), "w"), indent=0)
    fs, ok, lead = park_judge(fs)
    json.dump(ok, open(os.path.join(OUT, "whitelisted.json"), "w"), indent=0)
    json.dump(lead, open(os.path.join(OUT, "for_lead.json"), "w"), indent=0)
    json.dump(fs, open(os.path.join(OUT, "findings.json"), "w"), indent=0)
    checks = ["zfight", "walk", "see", "float", "uv", "invisible"]
    lines = ["Map art audit: map=%s  only=%s%s%s" % (O.get("map", "park"), O["only"],
                                                    "  area=" + O["area"] if "area" in O else "",
                                                    "  model=" + O["model"] if "model" in O else ""),
             "drawn triangles %d, collision triangles %d, floors %d (%d reachable)" %
             (len(G["P"]), len(G["CP"]), len(G["floors"]), int((G["floors"][:, 3] > 0).sum())), "",
             "%-10s %6s %6s %6s" % ("check", "high", "med", "low")]
    for c in checks:
        if c not in O["checks"]:
            continue
        cnt = [sum(1 for f in fs if f["check"] == c and f["severity"] == s) for s in ("high", "med", "low")]
        lines.append("%-10s %6d %6d %6d" % (c, *cnt))
    total = len(fs)
    lines.append("")
    lines.append("ART AUDIT: " + ("OK" if total == 0 else "%d findings" % total) +
                 "  (%d whitelisted, %d gray-box for the lead)" % (len(ok), len(lead)))
    for key in sorted({(f["check"], f.get("kind", "")) for f in lead}):
        sel = [f for f in lead if (f["check"], f.get("kind", "")) == key]
        lines.append("  lead: %d x %s %s, e.g. at (%.1f, %.1f, %.1f) -- %s" % (len(sel), *key, *sel[0]["pos"], sel[0]["why"]))
    for c in checks:
        sel = [f for f in fs if f["check"] == c]
        if not sel:
            continue
        lines.append("")
        lines.append("== %s (%d) ==" % (c, len(sel)))
        for f in sel[:int(O.get("lines", "60"))]:
            lines.append("  %-4s at (%7.2f, %6.2f, %7.2f)  %s%s  -- %s%s" % (
                f["severity"], *f["pos"], f["what"], (" {%s}" % f["kind"]) if f.get("kind") else "", f["detail"],
                ("  [%s.png]" % f["shot"]) if "shot" in f else ""))
        if len(sel) > int(O.get("lines", "60")):
            lines.append("  ... %d more in findings.json" % (len(sel) - int(O.get("lines", "60"))))
    open(os.path.join(OUT, "report.txt"), "w").write("\n".join(lines) + "\n")
    print("\n".join(lines[:4 + len(checks) + 3]))


def depth_report():
    """stage=depth: the misses of only=depth, grouped by gray-box kind (park) and drawn material, then by place."""
    D = rd("depth.f32", np.float32, 10)
    rows = _park_rows() if O.get("map", "park") == "park" else _map_rows(O["map"])
    flat = [r for rs in rows.values() for r in rs]
    grid = {}
    for r in flat:
        b, c = r
        e = math.hypot(b["size"][0], b["size"][2]) / 2 + math.sin(abs(math.radians(b.get("pitch", 0)))) * b["size"][1] + 0.5
        for gx in range(math.floor((c[0] - e) / 8), math.floor((c[0] + e) / 8) + 1):
            for gz in range(math.floor((c[2] - e) / 8), math.floor((c[2] + e) / 8) + 1):
                grid.setdefault((gx, gz), []).append(r)
    mats = json.load(open(os.path.join(OUT, "d_mats.json")))
    srcs = json.load(open(os.path.join(OUT, "d_srcs.json")))
    meta = rd("d_meta.i32", np.int32, 4)
    n = np.where(meta[:, 3] > 0, meta[:, 3], meta[:, 2]) // 3
    ends = np.cumsum(n)
    groups = {}
    for d in D:
        p = tuple(float(v) for v in d[1:4])
        kind = _row_at(grid.get((math.floor(p[0] / 8), math.floor(p[2] / 8)), ()), p)
        what = ""
        if d[8] >= 0:
            s = int(np.searchsorted(ends, int(d[8]), side="right"))
            what = mats[meta[s, 1]]["name"].split("[")[0].strip() + " / " + "/".join(srcs[meta[s, 0]]["name"].split("/")[-2:])
        name = {0: "ghost", 1: "wall", 2: "back"}[int(d[0])]
        g = groups.setdefault((name, kind, what if name != "wall" else "layer %d" % d[9]), {})
        spot = (round(p[0] / 2) * 2, round(p[1] / 2) * 2, round(p[2] / 2) * 2)
        g.setdefault(spot, []).append((float(d[7]), p, tuple(float(v) for v in d[4:7])))
    with open(os.path.join(OUT, "depth.txt"), "w") as f:
        for (name, kind, what), spots in sorted(groups.items(), key=lambda kv: -sum(len(v) for v in kv[1].values())):
            total = [m for v in spots.values() for m in v]
            sizes = {r: sum(1 for m in total if abs(m[0] - r) < 0.01) for r in (0.1, 0.2, 0.4, 9.0)}
            f.write("%s %s [%s]: %d rays, %d places; within 10 cm %d, 20 cm %d, 40 cm %d, more %d\n" % (
                name, kind or "?", what, len(total), len(spots), *sizes.values()))
            for spot, v in sorted(spots.items(), key=lambda kv: -len(kv[1]))[:4]:
                w = max(v)
                f.write("    %d at (%.2f, %.2f, %.2f) seen from (%.2f, %.2f, %.2f)\n" % (len(v), *w[1], *w[2]))
    log("depth: %d misses in %d groups -> %s/depth.txt" % (len(D), len(groups), OUT))


def rejudge():
    """stage=judge: re-run the park's judgement on <out>/findings_all.json (no Godot) after editing the lists above."""
    class _G(dict):
        pass
    head = open(os.path.join(OUT, "report.txt")).read().splitlines()[1]
    n = [int(t) for t in head.replace("(", " ").replace(")", " ").replace(",", " ").split() if t.isdigit()]
    G = {"P": [0] * n[0], "CP": [0] * n[1], "floors": np.array([[0, 0, 0, 1, 0]] * 0)}
    G["floors"] = np.zeros((n[2], 5)); G["floors"][:n[3], 3] = 1
    write_report(G, {"findings": json.load(open(os.path.join(OUT, "findings_all.json")))})


if __name__ == "__main__":
    if O.get("stage") == "depth":
        depth_report()
        sys.exit(0)
    if O.get("stage") == "judge":
        rejudge()
        sys.exit(0)
    s = int(O.get("stage", "1"))
    {1: stage1, 2: stage2, 3: stage3, 4: stage4}.get(s, stage4)()
