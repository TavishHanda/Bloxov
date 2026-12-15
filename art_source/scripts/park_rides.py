"""Shared drawing helpers for the park's ride set-pieces (map 3 art step 2: hub carousel, Sky Wheel, coaster, Drop Tower,
the north-west and north rides): tubes, rods, polygon rings and cones, and the ride signs (painted onto kit cells of
the park atlas as strips, shown with uv_fit, like Riptide's decal signs).

Used by make_park_hub.py, make_park_sky_wheel.py, make_park_coaster.py, make_park_drop_tower.py,
make_park_north_west.py and make_park_north.py. Everything here is looks only; the gray box stays the collision.
"""
import math
import os
import random
import sys

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import make_building as mb   # noqa: E402
import park_kit as K         # noqa: E402
from make_building import Canvas, uv_fit, dot, cross, v_sub, v_add, v_scale, norm, rot   # noqa: E402


def mat(name):
    return lambda n, mid, q: name


# ------------------------------------------------------------------------------------------------ shapes
def rod(m, p0, p1, w, h, style, cull=False):
    """A w x h box from p0 to p1 (the gray box's beam convention: yaw about y, then pitch)."""
    if isinstance(style, str):
        style = mat(style)
    d = v_sub(p1, p0)
    L = math.sqrt(dot(d, d))
    if L < 1e-4:
        return
    horiz = math.hypot(d[0], d[2])
    yaw = math.degrees(math.atan2(d[0], d[2])) if horiz > 1e-4 else 0.0
    pitch = -math.degrees(math.asin(max(-1.0, min(1.0, d[1] / L))))
    m.box(v_scale(v_add(p0, p1), 0.5), (w, h, L), style, yaw=yaw, pitch=pitch, cull=cull)


def frame_of(d):
    d = norm(d)
    u = norm(cross(d, (0.0, 1.0, 0.0) if abs(d[1]) < 0.9 else (1.0, 0.0, 0.0)))
    v = norm(cross(d, u))
    return d, u, v


def tube(m, p0, p1, r, mat_name, sides=8, caps=(True, True), r1=None):
    """A round tube (n-sided) from p0 to p1, radius r (r1 at p1: a cone or taper)."""
    r1 = r if r1 is None else r1
    d, u, v = frame_of(v_sub(p1, p0))
    ring = [(math.cos(2 * math.pi * (k + 0.5) / sides), math.sin(2 * math.pi * (k + 0.5) / sides)) for k in range(sides)]
    a = [v_add(p0, v_add(v_scale(u, c * r), v_scale(v, s * r))) for c, s in ring]
    b = [v_add(p1, v_add(v_scale(u, c * r1), v_scale(v, s * r1))) for c, s in ring]
    uv = m.uv()
    for k in range(sides):
        k1 = (k + 1) % sides
        c, s = (ring[k][0] + ring[k1][0]) / 2, (ring[k][1] + ring[k1][1]) / 2
        n = norm(v_add(v_scale(u, c), v_scale(v, s)))
        if abs(r - r1) > 1e-6:
            L = math.dist(p0, p1)
            n = norm(v_add(n, v_scale(d, (r - r1) / L)))
        if r1 < 1e-4:
            m.b.poly([a[k], a[k1], p1], n, mat_name, uv)
        else:
            m.b.poly([a[k], a[k1], b[k1], b[k]], n, mat_name, uv)
    if caps[0] and r > 1e-4:
        m.b.poly(a, v_scale(d, -1.0), mat_name, uv)
    if caps[1] and r1 > 1e-4:
        m.b.poly(b, d, mat_name, uv)


def ring_pts(c, r, y, n, phase=0.0):
    return [(c[0] + r * math.cos(phase + 2 * math.pi * k / n), y, c[2] + r * math.sin(phase + 2 * math.pi * k / n))
            for k in range(n)]


def prism(m, c, r, y0, y1, n, side, top=None, bottom=None, phase=0.0, alt=None):
    """An upright n-sided prism round c (x, _, z) from y0 to y1 (alt: every other side in another paint)."""
    lo, hi = ring_pts(c, r, y0, n, phase), ring_pts(c, r, y1, n, phase)
    uv = m.uv()
    for k in range(n):
        k1 = (k + 1) % n
        a = phase + 2 * math.pi * (k + 0.5) / n
        mt = alt if (alt and k % 2) else side
        m.b.poly([lo[k], lo[k1], hi[k1], hi[k]], (math.cos(a), 0.0, math.sin(a)), mt, uv)
    if top:
        m.b.poly(hi, (0.0, 1.0, 0.0), top, uv)
    if bottom:
        m.b.poly(lo, (0.0, -1.0, 0.0), bottom, uv)


def cone(m, c, r0, y0, r1, y1, n, side, phase=0.0, alt=None, inner=None):
    """A frustum (or cone with r1 = 0) round c: ring r0 at y0 to ring r1 at y1. inner: also draw the faces from
    below (a canopy seen from under it) in that paint."""
    lo, hi = ring_pts(c, r0, y0, n, phase), ring_pts(c, r1, y1, n, phase)
    uv = m.uv()
    slope = (r0 - r1) / max(1e-6, (y1 - y0))
    for k in range(n):
        k1 = (k + 1) % n
        a = phase + 2 * math.pi * (k + 0.5) / n
        nn = norm((math.cos(a), slope, math.sin(a)))
        mt = alt if (alt and k % 2) else side
        pts = [lo[k], lo[k1], hi[k1]] if r1 < 1e-4 else [lo[k], lo[k1], hi[k1], hi[k]]
        if r1 < 1e-4:
            pts = [lo[k], lo[k1], (c[0], y1, c[2])]
        m.b.poly(pts, nn, mt, uv)
        if inner:                    # 1 cm under the outside, so a ray from below meets it first (no tie)
            m.b.poly(behind(pts, nn), v_scale(nn, -1.0), inner, uv)


def behind(pts, n, d=0.01):
    """A face's points moved d behind it (its back copy: two-sided pieces never share a plane)."""
    return [v_sub(p, v_scale(n, d)) for p in pts]


def disc(m, c, r, y, n, mat_name, up=True, phase=0.0):
    m.b.poly(ring_pts(c, r, y, n, phase), (0.0, 1.0 if up else -1.0, 0.0), mat_name, m.uv())


def blob(m, c, r, mat_name):
    """A small ball (an octahedron): lamp bulbs, finials."""
    x, y, z = c
    pts = [(x + r, y, z), (x, y, z + r), (x - r, y, z), (x, y, z - r)]
    uv = m.uv()
    for k in range(4):
        a, b = pts[k], pts[(k + 1) % 4]
        for top in (y + r, y - r):
            mid = ((a[0] + b[0]) / 2 - x, (top - y) / 2, (a[2] + b[2]) / 2 - z)
            m.b.poly([a, b, (x, top, z)], norm(mid), mat_name, uv)


def panel2(m, pts, n, mat_name):
    """A thin flat piece seen from both sides (pennants, scallops, chairs' backs out of reach)."""
    uv = m.uv()
    m.b.poly(list(pts), n, mat_name, uv)
    m.b.poly(behind(pts, n), v_scale(n, -1.0), mat_name, uv)


def chain(m, p0, p1, w=0.05):
    rod(m, p0, p1, w, w, "pk_chain")


# ------------------------------------------------------------------------------------------------ paints
def _steel(base, panel=16):
    return K.steel(base, panel=panel)


def lattice_paint(base, rust_k=0.75):
    """Painted steel with rust weeping from the joints (the rides' faded tubes and girders)."""
    def paint(rng):
        c = K.steel(base, panel=32, rivets=False)(rng)
        K.streaks(c, [K.C(K.RUST), K.shade(base, rust_k)], 22, rng, starts=(63, 31), length=(3, 12))
        K.chips(c, [K.C(K.RUST), K.C(K.RUST_DARK)], 14, rng)
        return c
    return paint


def bulbs(rng):
    """A strip of old lamp bulbs in their sockets on painted board (the rides' light rows)."""
    c = Canvas(64, 64, K.C("8d8270"))
    for y in range(0, 64, 8):
        for x in range(2, 64, 8):
            c.rect(x, y + 2, x + 4, y + 6, K.C("b9a774"))
            c.put(x + 1, y + 4, K.C("d2c08a"))
            if rng.random() < 0.25:
                c.rect(x, y + 2, x + 4, y + 6, K.C("4a463e"))       # (a dead one)
    K.streaks(c, [K.C("6e6556")], 18, rng)
    return c


def rounding_board(base, trim, panel_w=16):
    """A carousel's painted rounding boards: framed panels with a gilt edge and a mirror oval, worn."""
    def paint(rng):
        c = Canvas(64, 64, K.C(base))
        for x0 in range(0, 64, panel_w):
            c.frame(x0 + 1, 1, x0 + panel_w - 1, 63, K.C(trim))
            c.frame(x0 + 3, 4, x0 + panel_w - 3, 60, K.shade(trim, 0.7))
            cx, cy = x0 + panel_w // 2, 32
            for y in range(-12, 13):
                for x in range(-5, 6):
                    if (x / 5.5) ** 2 + (y / 12.5) ** 2 <= 1.0:
                        c.put(cx + x, cy + y, K.C("7f8a8a") if (x + y) % 5 else K.C("98a2a0"))
                    elif (x / 6.8) ** 2 + (y / 14.0) ** 2 <= 1.0:
                        c.put(cx + x, cy + y, K.C(trim))
        K.chips(c, [K.shade(base, 0.7), K.C("8a8274")], 26, rng)
        K.streaks(c, [K.shade(base, 0.75)], 14, rng)
        return c
    return paint


def stripes_radial(a, b):
    """Canopy panels: one paint each (alternate them per facet), weathered."""
    def paint(rng):
        c = Canvas(64, 64, K.C(a))
        K.chips(c, [K.shade(a, 0.8), K.C(b)], 30, rng)
        K.streaks(c, [K.shade(a, 0.7)], 20, rng, starts=(0,), length=(4, 16))
        return c
    return paint


def bulb_ceiling(rng):
    """A ride's underside: grey steel with a lamp every metre (marquee lights), some dead."""
    c = K.steel("6f7272", panel=32, rivets=False)(rng)
    for y in range(6, 64, 16):
        for x in range(6, 64, 16):
            dead = rng.random() < 0.3
            c.rect(x, y, x + 4, y + 4, K.C("4a463e") if dead else K.C("b9a774"))
            if not dead:
                c.put(x + 1, y + 2, K.C("d2c08a"))
    return c


KIT_ADD = {
    "pk_bulb_ceiling": bulb_ceiling,
    "pk_ride_white": lattice_paint("8f8a7c", 0.8), "pk_ride_red": lattice_paint("8a4538"),
    "pk_ride_yellow": lattice_paint("a8873e"), "pk_ride_teal": lattice_paint("3f7572"),
    "pk_ride_purple": lattice_paint("62527a"), "pk_ride_blue": lattice_paint("52687e"),
    "pk_bulbs": bulbs,
    "pk_round_red": rounding_board("7f4136", "a98d4a"), "pk_round_teal": rounding_board("3c6a66", "a98d4a"),
    "pk_canopy_cream": stripes_radial("a09783", "8a4538"), "pk_canopy_red": stripes_radial("8a4538", "a09783"),
    "pk_canopy_teal": stripes_radial("3f7572", "a09783"),
}


# ------------------------------------------------------------------------------------------------ signs
# Each sign is a strip of a 64 x 64 kit cell: (key, text, scale, board, letters). Scale 2 fits up to ~30 px of
# scale-1 text; longer names are scale 1. The board shows exactly its strip (uv_fit).
SIGN_CELLS = {
    "pk_signs_c1": [("carousel", "CAROUSEL", 2, "a39a84", "8a4135"), ("swings", "SWINGS", 2, "3e6763", "b39046"),
                    ("teacups", "TEACUPS", 2, "a39a84", "5f4d7a"), ("spinner", "SPINNER", 2, "7f3f34", "b5ab92")],
    "pk_signs_c2": [("wheel", "SKY WHEEL", 1, "3e6763", "b8ad93"), ("cyclone", "THE CYCLONE", 1, "7f3f34", "b8ad93"),
                    ("drop", "DROP ZONE", 1, "a39a84", "8a4135"), ("para", "PARATROOPER", 1, "5a4a72", "b39046"),
                    ("stunt", "STUNT ARENA", 1, "8f7536", "2e2b28"), ("kiddie", "KIDDIE LAND", 1, "3e6763", "b8ad93"),
                    ("wheel_hut", "SKY WHEEL", 1, "a39a84", "3e6763")],
}
# The Drop Tower's tall sign: the letters stacked down a column (x 0..11 of its own cell).
TALL = {"pk_sign_tall": [("drop_tall", "DROP ZONE", "8a4135", "b8ad93")]}
SIGN_RECTS = {}      # key -> (cell, (u0, v0, u1, v1), (px wide, px high))


def _layout():
    for cell, signs in SIGN_CELLS.items():
        y = 64
        for key, text, scale, bg, fg in signs:
            h = 5 * scale + (6 if scale == 2 else 4)
            y0 = y - h
            assert y0 >= 0, cell
            SIGN_RECTS[key] = (cell, (0.0, y0 / 64, 1.0, y / 64), (64, h))
            y = y0
    for cell, signs in TALL.items():
        x = 0
        for key, text, bg, fg in signs:
            SIGN_RECTS[key] = (cell, (x / 64, 0.0, (x + 11) / 64, 1.0), (11, 64))
            x += 11


_layout()


def _sign_painter(cell):
    def paint(rng):
        c = Canvas(64, 64, K.C("3a3a38"))
        y = 64
        for key, text, scale, bg, fg in SIGN_CELLS[cell]:
            h = 5 * scale + (6 if scale == 2 else 4)
            y0 = y - h
            c.rect(0, y0, 64, y, K.C(bg))
            c.frame(0, y0, 64, y, K.shade(bg, 0.6))
            c.ctext(1, 63, y0 + (h - 5 * scale) // 2, text, K.C(fg), scale)
            r = random.Random(key)
            for yy in range(y0 + 1, y - 1):           # worn: chipped letters, grime on the board
                for xx in range(1, 63):
                    q = r.random()
                    if c.px[yy][xx] == K.C(fg) and q < (0.03 if scale == 2 else 0.0):
                        c.put(xx, yy, K.shade(bg, 0.85))
                    elif c.px[yy][xx] == K.C(bg) and q < 0.06:
                        c.put(xx, yy, K.shade(bg, 0.8))
            y = y0
        return c
    return paint


def _tall_painter(cell):
    def paint(rng):
        c = Canvas(64, 64, K.C("3a3a38"))
        x = 0
        for key, text, bg, fg in TALL[cell]:
            c.rect(x, 0, x + 11, 64, K.C(bg))
            c.frame(x, 0, x + 11, 64, K.shade(bg, 0.6))
            letters = [ch for ch in text if ch != " "]
            step = 62 // len(letters)
            top = 64 - (64 - step * len(letters)) // 2
            for i, ch in enumerate(letters):
                gw = Canvas.text_width(ch, 1)
                c.text(x + (11 - gw) // 2, top - (i + 1) * step + (step - 5) // 2, ch, K.C(fg), 1)
            r = random.Random(key)
            for yy in range(1, 63):
                for xx in range(x + 1, x + 10):
                    if c.px[yy][xx] == K.C(bg) and r.random() < 0.06:
                        c.put(xx, yy, K.shade(bg, 0.8))
            x += 11
        return c
    return paint


for _cell in SIGN_CELLS:
    KIT_ADD[_cell] = _sign_painter(_cell)
for _cell in TALL:
    KIT_ADD[_cell] = _tall_painter(_cell)
K.KIT.update(KIT_ADD)


def sign(m, key, centre, n, width, depth=0.08, back="pk_steel_grey"):
    """A sign board: its front (facing n, horizontal) shows the sign's strip; returns the board's height."""
    cell, rect, (pw, ph) = SIGN_RECTS[key]
    h = width * ph / pw
    n = norm((n[0], 0.0, n[2]))
    yaw = math.degrees(math.atan2(n[0], n[2]))

    def style(fn, mid, corners):
        if dot(fn, n) > 0.99:
            return (cell, uv_fit(rect))
        return back
    m.box(centre, (width, h, depth), style, yaw=yaw, cull=False)
    return h


def sign_on_wall(m, key, row, side, width, y_mid, along=None, proud=0.06, back="pk_steel_grey"):
    """A sign on a wall row's face: side is the outward normal (+-x or +-z), y_mid its middle height, along the
    position along the wall (default: the wall's middle)."""
    c, s = row["pos"], row["size"]
    if side[0]:
        at = c[0] + side[0] * (s[0] / 2 + proud / 2)
        p = (at, y_mid, c[2] if along is None else along)
    else:
        at = c[2] + side[2] * (s[2] / 2 + proud / 2)
        p = (c[0] if along is None else along, y_mid, at)
    return sign(m, key, p, side, width, depth=proud, back=back)


# ------------------------------------------------------------------------------------------------ rows
def recolour_wall(m, row, swap, plinth=None):
    """A wall row drawn by the base pass's wall style, its outside paint swapped ({kit name: kit name}); plinth: a
    paint for its first 0.6 m above the ground."""
    import make_park as MP
    base = MP.wall_style(m, row)

    def st(n, mid, corners):
        got = base(n, mid, corners)
        if isinstance(got, str) and got in swap:
            if plinth:
                yb = min(p[1] for p in corners)
                h = MP.face_height(corners)
                out = [(0.0, 1e9, 0.0, 0.6 - yb, plinth)] if yb < 0.6 else []
                return out + [(0.0, 1e9, max(0.0, 0.6 - yb), h, swap[got])]
            return swap[got]
        return got
    m.box(row["pos"], row["size"], st)
    return True



def row_frame(row):
    """(centre, right, up, fwd, half sizes) of a gray-box row in model space."""
    c = tuple(row["pos"])
    s = row["size"]
    return c, rot((1.0, 0.0, 0.0), row["yaw"], row["pitch"]), rot((0.0, 1.0, 0.0), row["yaw"], row["pitch"]), \
        rot((0.0, 0.0, 1.0), row["yaw"], row["pitch"]), (s[0] / 2, s[1] / 2, s[2] / 2)


def local_pt(row, x, y, z):
    c, r, u, f, _ = row_frame(row)
    return v_add(c, v_add(v_scale(r, x), v_add(v_scale(u, y), v_scale(f, z))))


def railing(m, row, paint="pk_ride_grey", top="pk_ride_white"):
    """A deck rail (the gray box's solid 1.1 m rail): a steel panel with posts, a kick plate and a round top rail.
    Stays a full panel (you can't shoot through it, so you shouldn't see through it)."""
    c, s = row["pos"], row["size"]
    m.box(c, s, lambda n, mid, q: "pk_steel_grey" if abs(n[1]) < 0.7 else "pk_ride_white")
    long_x = s[0] >= s[2]
    L = max(s[0], s[2])
    t = min(s[0], s[2])
    y0, y1 = c[1] - s[1] / 2, c[1] + s[1] / 2
    a0 = (c[0] if long_x else c[2]) - L / 2

    def P(a, y, off=0.0):
        return (a, y, c[2] + off) if long_x else (c[0] + off, y, a)
    tube(m, P(a0, y1 + 0.04), P(a0 + L, y1 + 0.04), 0.06, top, sides=6)
    nposts = max(1, int(L / 1.8))
    for k in range(nposts + 1):
        a = a0 + 0.05 + (L - 0.1) * k / nposts
        for sg in (-1, 1):
            q = P(a, (y0 + y1) / 2, sg * (t / 2 + 0.015))
            m.box(q, (0.08, y1 - y0, 0.03) if long_x else (0.03, y1 - y0, 0.08), mat(top))
        for sg in (-1, 1):
            q = P(a0 + L / 2, y0 + 0.08, sg * (t / 2 + 0.01))
            m.box(q, (L, 0.16, 0.02) if long_x else (0.02, 0.16, L), mat("pk_ride_red"))


K.KIT.setdefault("pk_ride_grey", lattice_paint("6f7272"))
KIT_ADD["pk_ride_grey"] = K.KIT["pk_ride_grey"]
