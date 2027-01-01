"""What people left behind inside the ship (0.42.0, owner, 2026-12-26: "the interior of Riptide is so barren ... give it
some life"). The pieces of gen_riptide.py's LAB_LIFE and BELOW_LIFE that no other script draws, for both models
(make_riptide_lab.py, make_riptide_below.py), and what hangs on the walls, runs over your head or is painted on the
floors of Site Zero: looks only, never where a person could bump into it.

- turned(): draws a piece the other way round. Consoles only knew how to face the stern (+z): right for the bridge, wrong
  for the lab's observation and control rooms, where every screen had its back to its chair.

Store rules: no blood, no bodies, nothing in the pods.
"""
import math
import random

import bake_light
import make_riptide as R
from make_building import uv_world
from make_riptide import cyl, flat, mat, t_item, t_part

OX = 48.0
LAB1, LAB2 = -12.25, -18.25
KINDS = ("pod_cart", "rov", "dive_rack", "map_table", "gurney", "gurney_down", "bio_bin", "fume_hood", "xray", "cart", "cooler",
         "whiteboard", "tank_lid", "barricade", "console_n", "shaft", "windlass", "chain", "boiler", "filter", "thruster")


# ------------------------------------------------------------------------------------------------ pictures
def switchboard(c):        # 1 m x 2 m of switchboard: breaker doors, meters, a yellow warning triangle
    c.rect(0, 0, c.w, c.h, "tp_bright")
    for x0 in (0, c.w // 2):
        c.frame(x0, 0, x0 + c.w // 2, c.h, "tp_bright_dark")
        c.rect(x0 + 3, 4, x0 + c.w // 2 - 3, 12, "rx_iron")          # meters
        for k in range(2):
            cx = x0 + 6 + k * 9
            c.rect(cx, 6, cx + 5, 10, "tp_paper")
            c.put(cx + 2, 8, "rh_red")
        for row in range(5):                                      # breakers
            y = 18 + row * 8
            for k in range(3):
                bx = x0 + 4 + k * 8
                c.rect(bx, y, bx + 5, y + 5, "rx_iron")
                c.rect(bx + 2, y + 1, bx + 3, y + 3, "rw_light" if (row + k) % 3 else "rh_red")
        c.rect(x0 + c.w // 2 - 6, 30, x0 + c.w // 2 - 4, 40, "rx_iron")   # handle
    for t in range(9):                                           # the warning triangle
        for x in range(c.w // 2 - t, c.w // 2 + t + 1):
            c.put(x, 54 + t, "ry_yel")
    c.rect(c.w // 2, 56, c.w // 2 + 1, 60, "rx_black")


def genpanel(c):           # a generator's control panel: a screen, dials, buttons
    c.rect(0, 0, c.w, c.h, "rx_iron")
    c.frame(0, 0, c.w, c.h, "rx_black")
    c.rect(3, 3, 13, 9, "tp_screen")
    c.rect(4, 4, 9, 5, "tp_screen_on")
    for k in range(3):
        c.rect(16 + k * 4, 4, 18 + k * 4, 6, "tp_paper")
    c.rect(3, 12, 6, 14, "rh_red")
    c.rect(8, 12, 11, 14, "tp_screen_on")


def lab_decals(a):
    """The lab's own pictures (the engine deck already has the switchboard and the generator's panel)."""
    a.add("switchboard", 32, 64, switchboard)
    a.add("genpanel", 28, 16, genpanel)
    a.add("high_voltage", *R._sign("HIGH VOLTAGE", "ry_yel", "rx_black"))

    def board(c):          # a whiteboard: a growth curve that got away from them, sums, a duck
        c.rect(0, 0, c.w, c.h, "rw_light")
        c.frame(0, 0, c.w, c.h, "tp_bright_dark")
        c.rect(6, 6, 7, 34, "rx_iron")
        c.rect(6, 6, 40, 7, "rx_iron")
        for k in range(32):
            c.rect(7 + k, 8 + min(26, int(1.11 ** k)), 9 + k, 10 + min(26, int(1.11 ** k)), "rh_red")
        r = random.Random("board")
        for row in range(4):
            x = 46
            while x < c.w - 8:
                w = r.randrange(2, 7)
                c.rect(x, 32 - row * 6, x + w, 34 - row * 6, "tp_navy")
                x += w + 2
        c.text(46, 5, "BIGGER?", "rh_red")
    a.add("board", 88, 40, board)

    def dives(c):          # the dive board: names, times out, times in. The last row has no time in
        c.rect(0, 0, c.w, c.h, "rx_black")
        c.frame(0, 0, c.w, c.h, "tp_wood" if "tp_wood" in R.mb.PALETTE else "rx_iron_light")
        c.text(4, c.h - 9, "DIVE OUT IN", "rw_light")
        for row, (n, t) in enumerate((("NINA 0110", "0155"), ("OLE  0112", "0154"), ("JUN  0240", "0301"), ("09   0309", "-"))):
            c.text(4, c.h - 18 - row * 7, n + " " + t, "ry_yel" if t == "-" else "rw_light")
    a.add("dives", 62, 44, dives)
    for key, text, bg, fg in (("p_gloves", "GLOVES ON", "rl_teal", "rw_light"), ("p_leak", "SEE A LEAK - SAY SO", "ry_yel", "rx_black"),
                              ("p_evac", "WAY OUT - BOW STAIRS", "rl_teal", "rw_light"), ("p_tap", "DO NOT TAP THE GLASS", "rw_light", "rh_red"),
                              ("p_crane", "MIND THE HOOK", "ry_yel", "rx_black"), ("p_coffee", "NO SAMPLES IN THE FRIDGE", "tp_paper", "rx_black")):
        a.add(key, *R._sign(text, bg, fg))


# ------------------------------------------------------------------------------------------------ the pieces
def turned(m, row, draw):
    """Draws a piece with `draw(m, row)`, then turns it half round about its own middle."""
    b, (cx, _, cz) = m.b, row["pos"]
    v0, f0, s0 = len(b.verts), len(b.faces), len(b.solids)
    solid, m.solid = m.solid, []             # (it isn't standing the way it will: nothing may count as hidden yet)
    draw(m, row)
    m.solid = solid
    for k in range(v0, len(b.verts)):
        x, y, z = b.verts[k]
        b.verts[k] = (2 * cx - x, y, 2 * cz - z)
    for k in range(f0, len(b.faces)):
        n = b.normals[k]
        b.normals[k] = (-n[0], n[1], -n[2])
    for k in range(s0, len(b.solids)):
        c, s, yaw, pitch = b.solids[k]
        b.solids[k] = ((2 * cx - c[0], c[1], 2 * cz - c[2]), s, yaw, -pitch)


def blade(m, hub, r, thick, t):
    """A propeller blade in the x-y plane out from `hub` at angle t: narrow at the root, broad, round at the tip, one edge
    forward of the other."""
    ux, uy, vx, vy = math.cos(t), math.sin(t), -math.sin(t), math.cos(t)
    # (how far out, half its width)
    span = [(0.42, 0.24), (r * 0.5, 0.5), (r * 0.78, 0.6), (r * 0.94, 0.42), (r, 0.16)]
    def at(a, w, e):
        return (hub[0] + ux * a + vx * w, hub[1] + uy * a + vy * w, hub[2] + w * 0.45 + e * thick / 2)
    for (a0, w0), (a1, w1) in zip(span, span[1:]):
        for e in (-1, 1):
            q = [at(a0, -w0, e), at(a1, -w1, e), at(a1, w1, e), at(a0, w0, e)]
            m.b.poly(q if e > 0 else q[::-1], (0, 0, e), "rip_bright", R.uv_world())
        for w in (-1, 1):
            q = [at(a0, w * w0, -1), at(a1, w * w1, -1), at(a1, w * w1, 1), at(a0, w * w0, 1)]
            m.b.poly(q if w < 0 else q[::-1], (vx * w, vy * w, 0), "rip_iron", R.uv_world())
    a, w = span[-1]
    m.b.poly([at(a, -w, -1), at(a, w, -1), at(a, w, 1), at(a, -w, 1)], (ux, uy, 0), "rip_iron", R.uv_world())


def prop(m, row):
    kind, c, s = row["kind"], row["pos"], row["size"]
    if kind == "console_n":
        turned(m, dict(row, kind="console"), R.t_prop)
        return
    x0, x1 = c[0] - s[0] / 2, c[0] + s[0] / 2
    y0, y1 = c[1] - s[1] / 2, c[1] + s[1] / 2
    z0, z1 = c[2] - s[2] / 2, c[2] + s[2] / 2
    cx, cz = c[0], c[2]
    b = m.b
    along = "x" if s[0] >= s[2] else "z"
    L, W = max(s[0], s[2]), min(s[0], s[2])
    rng = random.Random("%s%.1f%.1f%.1f" % (kind, cx, y0, cz))
    t_item(m)

    def part(a0, a1, w0, w1, h0, h1, mt):
        """A box from a0 to a1 along the piece, w0 to w1 across it (both from its middle), h0 to h1 over its foot."""
        if along == "x":
            t_part(m, cx + a0, y0 + h0, cz + w0, cx + a1, y0 + h1, cz + w1, mt)
        else:
            t_part(m, cx + w0, y0 + h0, cz + a0, cx + w1, y0 + h1, cz + a1, mt)

    def tube(a, w, h, r, length, mt, cap=None, axis=None, sides=10):
        """A cylinder with its middle a along, w across, h up; axis: "along", "across" or "y"."""
        p = (cx + a, y0 + h, cz + w) if along == "x" else (cx + w, y0 + h, cz + a)
        ax = {"along": along, "across": "z" if along == "x" else "x", "y": "y"}[axis or "along"]
        cyl(b, p, r, length, mt, cap or mt, axis=ax, sides=sides)

    def lit(paint):
        b.group = bake_light.GLOW
        paint()
        t_item(m)

    if kind == "pod_cart":                   # a specimen pod lying on its trolley: lit, or dark and empty
        on = rng.random() < 0.6
        for a in (-L / 2 + 0.3, L / 2 - 0.3):
            for w in (-W / 2 + 0.1, W / 2 - 0.1):
                tube(a, w, 0.12, 0.12, 0.08, "rip_iron", axis="across", sides=8)
        part(-L / 2, L / 2, -W / 2, W / 2, 0.24, 0.36, "rip_yellow")
        r = min(W / 2 - 0.06, (s[1] - 0.42) / 2)
        mid = 0.4 + r
        if on:
            lit(lambda: tube(0.0, 0.0, mid, r - 0.03, L - 0.7, "rip_fluid", sides=14))
        else:
            tube(0.0, 0.0, mid, r - 0.03, L - 0.7, "rip_glass", sides=14)
        for a, w in ((-L / 2 + 0.22, 0.36), (L / 2 - 0.22, 0.36), (0.0, 0.1)):
            tube(a, 0.0, mid, r, w, "rip_labwhite" if w > 0.2 else "rip_iron", "rip_iron", sides=14)
        for a in (-L / 4, L / 4):
            part(a - 0.05, a + 0.05, -W / 2 + 0.05, W / 2 - 0.05, 0.36, 0.5, "rip_iron")
    elif kind == "rov":                      # the ship's diving robot on its stand: floats, frame, thrusters, two arms
        for a in (-L / 2 + 0.15, L / 2 - 0.45):
            part(a, a + 0.3, -W / 2 + 0.1, W / 2 - 0.1, 0.0, 0.2, "rip_iron")
        for a in (-L / 2 + 0.2, 0.0, L / 2 - 0.3):
            for w in (-W / 2 + 0.05, W / 2 - 0.15):
                part(a, a + 0.1, w, w + 0.1, 0.2, 1.1, "rip_iron")
        part(-L / 2 + 0.1, L / 2 - 0.1, -W / 2 + 0.05, W / 2 - 0.05, 0.2, 0.32, "rip_iron")
        part(-L / 2 + 0.5, L / 2 - 0.6, -W / 2 + 0.35, W / 2 - 0.35, 0.32, 1.0, "rip_steel_in")
        part(-L / 2 + 0.05, L / 2 - 0.05, -W / 2, W / 2, 1.1, s[1] - 0.12, "rip_sub")
        part(-0.4, 0.4, -0.3, 0.3, s[1] - 0.12, s[1], "rip_iron")
        for w in (-W / 2 + 0.35, W / 2 - 0.35):
            tube(-L / 2 + 0.3, w, 0.72, 0.25, 0.34, "rip_iron", sides=10)
            lit(lambda w=w: tube(L / 2 - 0.2, w, 0.95, 0.11, 0.1, "rip_lamp", sides=8))
            part(L / 2 - 0.6, L / 2, w - 0.05, w + 0.05, 0.42, 0.52, "rip_bright")
        tube(L / 2 - 0.3, 0.0, 0.7, 0.2, 0.3, "rip_glass", sides=10)
    elif kind == "dive_rack":                # suits hanging on a rail, helmets over them, bottles under
        for a in (-L / 2, L / 2 - 0.06):
            part(a, a + 0.06, -W / 2, W / 2, 0.0, s[1], "rip_iron")
        part(-L / 2, L / 2, -0.03, 0.03, 1.62, 1.68, "rip_iron")
        part(-L / 2, L / 2, -W / 2, W / 2, 1.76, 1.8, "rip_steel_in")
        part(-L / 2, L / 2, -W / 2, W / 2, 0.05, 0.1, "rip_steel_in")
        n = int(L // 0.7)
        for k in range(n):
            a = -L / 2 + (k + 0.5) * L / n
            suit = "rip_navy" if k % 3 else "rip_orange"
            if k != 2:                       # (one hanger is empty)
                part(a - 0.24, a + 0.24, -0.12, 0.12, 0.95, 1.6, suit)
                for d in (-0.13, 0.13):
                    part(a + d - 0.1, a + d + 0.1, -0.1, 0.1, 0.42, 0.95, suit)
                tube(a, 0.0, 1.95, 0.15, 0.28, "rip_yellow", axis="y", sides=8)
            tube(a - 0.15, 0.1, 0.25, 0.1, 0.34, "rip_bright", axis="y", sides=8)
            tube(a + 0.15, 0.1, 0.25, 0.1, 0.34, "rip_teal", axis="y", sides=8)
    elif kind == "map_table":                # a lit plotting table: the lab's plan under glass, mugs, papers
        part(-L / 2 + 0.3, L / 2 - 0.3, -W / 2 + 0.3, W / 2 - 0.3, 0.0, s[1] - 0.2, "rip_iron")
        part(-L / 2, L / 2, -W / 2, W / 2, s[1] - 0.2, s[1], "rip_epoxy")
        q = [(cx + i * (s[0] / 2 - 0.18), y1 + 0.005, cz + j * (s[2] / 2 - 0.18)) for i, j in ((-1, 1), (1, 1), (1, -1), (-1, -1))]
        lit(lambda: b.poly(q, (0, 1, 0), "decals", m.d("status")))
        for a, w in ((-L / 2 + 0.09, 0.3), (L / 2 - 0.1, -0.4), (0.6, W / 2 - 0.09)):
            tube(a, w, s[1] + 0.05, 0.04, 0.1, "rip_labwhite", axis="y", sides=6)
    elif kind in ("gurney", "gurney_down"):  # a wheeled bed with its straps; or on its side, where they let go of it
        def bed(p):
            for a in (-L / 2 + 0.2, L / 2 - 0.2):
                for w in (-0.28, 0.28):
                    p(a - 0.025, a + 0.025, w - 0.025, w + 0.025, 0.1, 0.62, "rip_bright")
                    p(a - 0.07, a + 0.07, w - 0.03, w + 0.03, 0.0, 0.14, "rip_iron")
            p(-L / 2 + 0.2, L / 2 - 0.2, -0.3, 0.3, 0.25, 0.28, "rip_bright")
            p(-L / 2, L / 2, -W0 / 2, W0 / 2, 0.62, 0.68, "rip_bright")
            p(-L / 2 + 0.05, L / 2 - 0.05, -W0 / 2 + 0.05, W0 / 2 - 0.05, 0.68, 0.8, "rip_sheet")
            p(-L / 2 + 0.1, -L / 2 + 0.5, -W0 / 2 + 0.12, W0 / 2 - 0.12, 0.8, 0.88, "rip_labwhite")
            for a in (-0.2, 0.45):
                p(a - 0.04, a + 0.04, -W0 / 2 + 0.03, W0 / 2 - 0.03, 0.8, 0.82, "rip_navy")
        W0 = 0.75
        if kind == "gurney":
            bed(part)
        else:                                # (up becomes across, across becomes up)
            bed(lambda a0, a1, w0, w1, h0, h1, mt: part(a0, a1, h0 - W / 2, h1 - W / 2, w0 + W0 / 2, w1 + W0 / 2, mt))
    elif kind == "bio_bin":                  # yellow bins in a row, their lids, the warning
        n = max(1, int(round(L / 0.6)))
        for k in range(n):
            a0 = -L / 2 + k * L / n
            part(a0 + 0.03, a0 + L / n - 0.03, -W / 2 + 0.03, W / 2 - 0.03, 0.0, s[1] - 0.1, "rip_yellow")
            part(a0 + 0.01, a0 + L / n - 0.01, -W / 2, W / 2, s[1] - 0.1, s[1], "rip_red" if k == 1 else "rip_iron")
            part(a0 + 0.12, a0 + L / n - 0.12, -W / 2 + 0.02, W / 2 - 0.02, 0.35, 0.5, "rip_iron")
    elif kind == "fume_hood":                # a cabinet, a glass sash, the lit bench behind it, the hood to the top
        ax, sg = R._against(row)
        front = W / 2 * sg
        part(-L / 2, L / 2, -W / 2, W / 2, 0.0, 0.9, "rip_labpanel")
        part(-L / 2, L / 2, min(-front, -front + 0.08 * sg), max(-front, -front + 0.08 * sg), 0.9, 1.9, "rip_labwhite")
        part(-L / 2, L / 2, -W / 2, W / 2, 1.9, s[1], "rip_labwhite")
        part(-L / 2, L / 2, -W / 2, W / 2, 0.9, 0.95, "rip_epoxy")
        n = max(1, int(L // 1.5))
        for k in range(n + 1):
            a = -L / 2 + k * (L - 0.08) / n
            part(a, a + 0.08, -W / 2, W / 2, 0.95, 1.9, "rip_labwhite")
        for k in range(n):
            a = -L / 2 + (k + 0.5) * L / n
            tube(a - 0.3, 0.0, 1.07, 0.07, 0.24, "rip_teal", axis="y", sides=6)
            lit(lambda a=a: tube(a + 0.05, 0.05, 1.05, 0.09, 0.2, "rip_fluid", axis="y", sides=8))
            part(a + 0.3, a + 0.55, -0.12, 0.12, 0.95, 1.2, "rip_bright")
            lit(lambda a=a: part(a - 0.5, a + 0.5, -0.06, 0.06, 1.86, 1.9, "rip_lamp"))
        lo, hi = sorted((front - 0.012 * sg, front - 0.03 * sg))
        part(-L / 2 + 0.08, L / 2 - 0.08, lo, hi, 1.45, 1.5, "rip_bright")      # the sash's edge, half open
    elif kind == "xray":                     # the bag scanner at the way in: a belt through a hooded box, a screen
        part(-L / 2, L / 2, -W / 2 + 0.15, W / 2 - 0.15, 0.0, 0.62, "rip_steel_in")
        part(-L / 2, L / 2, -W / 2 + 0.2, W / 2 - 0.2, 0.62, 0.68, "rip_epoxy")
        part(-0.75, 0.75, -W / 2, W / 2, 0.3, s[1], "rip_labwhite")
        for e in (-1, 1):
            lo, hi = sorted((e * 0.75, e * 0.765))
            part(lo, hi, -W / 2 + 0.2, W / 2 - 0.2, 0.68, 1.15, "rip_iron")
        part(-L / 2 + 0.15, -L / 2 + 0.55, -0.2, 0.2, 0.68, 0.92, "rip_navy")   # a bag nobody came back for
        ax, sg = R._against(row)
        if along == "x":
            lit(lambda: flat(b, (0, 0, sg), cz + sg * (W / 2 + 0.006), cx - 0.35, cx + 0.35, y0 + 0.8, y0 + 1.22, "decals", m.d("monitor")))
    elif kind == "cart":                     # an instrument trolley: two shelves, a screen, bottles
        for a in (-L / 2 + 0.03, L / 2 - 0.06):
            for w in (-W / 2 + 0.03, W / 2 - 0.06):
                part(a, a + 0.03, w, w + 0.03, 0.08, 0.72, "rip_bright")
                part(a - 0.02, a + 0.05, w, w + 0.04, 0.0, 0.08, "rip_iron")
        for h in (0.2, 0.68):
            part(-L / 2, L / 2, -W / 2, W / 2, h, h + 0.04, "rip_bright")
        part(-L / 2 + 0.08, 0.02, -0.12, 0.12, 0.72, s[1], "rip_labwhite")
        part(-L / 2 + 0.1, L / 2 - 0.15, -0.15, 0.15, 0.24, 0.46, "rip_card")
        for k in range(3):
            tube(0.14 + k * 0.11, 0.05 * (k % 2), 0.81, 0.035, 0.18, ("rip_teal", "rip_glass", "rip_orange")[k], axis="y", sides=6)
    elif kind == "cooler":                   # a water cooler
        part(-L / 2, L / 2, -W / 2, W / 2, 0.0, s[1] - 0.38, "rip_labwhite")
        part(-L / 2 + 0.06, L / 2 - 0.06, -W / 2 - 0.004, W / 2 + 0.004, 0.55, 0.75, "rip_iron")
        tube(0.0, 0.0, s[1] - 0.19, min(L, W) / 2 - 0.05, 0.38, "rip_glass", "rip_teal", axis="y", sides=10)
    elif kind == "whiteboard":               # a board on wheels, written on both sides
        for a in (-L / 2 + 0.05, L / 2 - 0.1):
            part(a, a + 0.05, -0.025, 0.025, 0.08, s[1], "rip_bright")
            part(a - 0.02, a + 0.07, -W / 2, W / 2, 0.0, 0.08, "rip_iron")
        part(-L / 2, L / 2, -0.03, 0.03, 0.8, s[1] - 0.03, "rip_labwhite")
        for sg in (-1, 1):
            if along == "x":
                flat(b, (0, 0, sg), cz + sg * 0.036, x0 + 0.02, x1 - 0.02, y0 + 0.82, y1 - 0.05, "decals", m.d("board"))
            else:
                flat(b, (sg, 0, 0), cx + sg * 0.036, z0 + 0.02, z1 - 0.02, y0 + 0.82, y1 - 0.05, "decals", m.d("board"))
    elif kind == "tank_lid":                 # a growth tank's lid, thrown off, leaning on its broken pipes
        r = W / 2 - 0.05
        cyl(b, (cx, y0 + 0.3, cz), r, 0.5, "rip_iron", "rip_iron", sides=20)
        cyl(b, (cx, y0 + 0.31, cz), r + 0.03, 0.1, "rip_bright", "rip_bright", sides=20)
        cyl(b, (cx, y0 + 0.68, cz), 0.55, 0.26, "rip_bright", "rip_bright", sides=12)
        for d in (-0.4, 0.4):
            cyl(b, (cx + d, y0 + 0.72, cz + 0.2), 0.11, s[1] - 0.55, "rip_pipe", "rip_iron", sides=8)
    elif kind == "barricade":                # tables tipped on their sides, boxes pushed up behind them
        n = max(1, int(round(L / 1.5)))
        for k in range(n):
            a0, a1 = -L / 2 + k * L / n + 0.03, -L / 2 + (k + 1) * L / n - 0.03
            w = -W / 2 + (0.0 if k % 2 else 0.12)
            part(a0, a1, w, w + 0.06, 0.0, s[1] - (0.0 if k % 2 else 0.12), "rip_labwhite" if k % 2 else "rip_wood")
            for a in (a0 + 0.08, a1 - 0.13):
                for h in (0.12, s[1] - 0.3):
                    part(a, a + 0.05, w + 0.06, W / 2 - 0.05, h, h + 0.05, "rip_iron")
            part(a0 + 0.1, a0 + 0.75, -W / 2 + 0.3, W / 2, 0.0, 0.6, "rip_card")
            part(a0 + 0.2, a0 + 0.7, -W / 2 + 0.35, W / 2 - 0.08, 0.6, 1.0, "rip_cont_b" if k % 2 else "rip_card")
            part(a1 - 0.55, a1 - 0.05, -W / 2 + 0.3, W / 2 - 0.05, 0.0, 0.5, "rip_iron")
    elif kind == "shaft":                    # the propeller shaft on its bearings, a flange at each end
        r = min(W / 2 - 0.12, (s[1] - 0.2) / 2)
        mid = s[1] - r - 0.06
        tube(0.0, 0.0, mid, r, L - 0.1, "rip_bright", "rip_iron", sides=14)
        n = max(2, int(L // 2.6) + 1)
        for k in range(n):
            a = -L / 2 + 0.7 + k * (L - 1.4) / (n - 1)
            part(a - 0.3, a + 0.3, -W / 2, W / 2, 0.0, mid - 0.1, "rip_machine")
            tube(a, 0.0, mid, r + 0.05, 0.4, "rip_machine", "rip_iron", sides=14)
        for a in (-L / 2 + 0.08, L / 2 - 0.08):
            tube(a, 0.0, mid, r + 0.055, 0.16, "rip_iron", sides=14)
    elif kind == "thruster":                 # the spare propeller on its cradle, blades and boss facing down the ship
        mid = 0.35 + (s[1] - 0.35) / 2
        r = (s[1] - 0.35) / 2
        for e in (-1, 1):
            part(e * (L / 2 - 0.5) - 0.3, e * (L / 2 - 0.5) + 0.3, -W / 2, W / 2, 0.0, 0.9, "rip_yellow")
        part(-L / 2, L / 2, -W / 2 + 0.2, W / 2 - 0.2, 0.0, 0.35, "rip_iron")
        tube(0.0, 0.0, mid, 0.5, W - 0.5, "rip_bright", "rip_iron", axis="across", sides=12)
        for k in range(4):                   # four broad blades, each turned a little into the next
            blade(m, (cx, y0 + mid, cz), r, 0.14, math.radians(45 + 90 * k))
        tube(0.0, W / 2 - 0.2, mid, 0.3, 0.4, "rip_iron", axis="across", sides=10)
    elif kind == "windlass":                 # the anchors' winch: two drums of chain, the motor between them
        part(-L / 2, L / 2, -W / 2, W / 2, 0.0, 0.18, "rip_iron")
        r = min(W / 2, (s[1] - 0.18) / 2) - 0.02
        for e in (-1, 1):
            a = e * (L / 2 - 1.1)
            tube(a, 0.0, 0.18 + r, r * 0.72, 1.2, "rip_iron", axis="along", sides=12)
            for d in (-0.62, 0.62):
                tube(a + d, 0.0, 0.18 + r, r, 0.14, "rip_yellow", "rip_iron", axis="along", sides=14)
        part(-0.75, 0.75, -W / 2 + 0.3, W / 2 - 0.3, 0.18, 1.1, "rip_machine")
        tube(0.0, 0.0, 0.18 + r, 0.12, L - 0.3, "rip_bright", axis="along", sides=8)
        part(-0.25, 0.25, -0.2, 0.2, 1.1, s[1], "rip_red")
    elif kind == "chain":                    # the anchor chain, heaped where it comes down
        for ring, (n, rr, h) in enumerate(((11, 0.82, 0.1), (9, 0.66, 0.3), (6, 0.42, 0.5), (3, 0.2, 0.7))):
            for k in range(n):
                t = 2 * math.pi * (k + 0.5 * (ring % 2)) / n
                m.box((cx + math.cos(t) * rr * s[0] / 2, y0 + h, cz + math.sin(t) * rr * s[2] / 2), (0.46, 0.2, 0.26), mat("rip_iron" if (k + ring) % 3 else "rip_pipe"),
                      yaw=math.degrees(-t) + 90 + rng.uniform(-25, 25), pitch=rng.uniform(-14, 14), cull=False)
        cyl(b, (cx, y0 + s[1] * 0.3, cz), min(s[0], s[2]) * 0.3, s[1] * 0.6, "rip_iron", sides=8)
    elif kind == "boiler":                   # a boiler on its cradle: a fat drum, bands, the furnace door, valves
        r = min(W / 2, (s[1] - 0.45) / 2) - 0.05
        mid = 0.35 + r
        for a in (-L / 2 + 0.6, L / 2 - 0.9):
            part(a, a + 0.3, -W / 2 + 0.2, W / 2 - 0.2, 0.0, 0.6, "rip_iron")
        tube(0.0, 0.0, mid, r, L - 0.3, "rip_machine", "rip_machine", sides=16)
        for a in (-L / 2 + 0.8, 0.0, L / 2 - 0.8):
            tube(a, 0.0, mid, r + 0.03, 0.12, "rip_iron", sides=16)
        for e in (-1, 1):
            tube(e * (L / 2 - 0.1), 0.0, mid - 0.2, r * 0.45, 0.2, "rip_red" if e > 0 else "rip_bright", sides=12)
        for e in (-1, 1):                    # rivets round the furnace door, a gauge over it
            for t in range(10):
                w, h = math.cos(t * 0.628) * r * 0.7, math.sin(t * 0.628) * r * 0.7
                tube(e * (L / 2 - 0.14), w, mid + h, 0.05, 0.08, "rip_iron", sides=5)
            tube(e * (L / 2 - 0.1), 0.0, mid + r * 0.42, 0.13, 0.12, "rip_labwhite", sides=8)
        for a in (-0.7, 0.7):
            tube(a, 0.0, s[1] - 0.18, 0.1, 0.36, "rip_red", axis="y", sides=8)
            tube(a, 0.0, s[1] - 0.03, 0.2, 0.05, "rip_yellow", axis="y", sides=10)
    elif kind == "filter":                   # three upright filter bottles on a skid, joined top and bottom
        part(-L / 2, L / 2, -W / 2, W / 2, 0.0, 0.15, "rip_iron")
        r = min(W / 2 - 0.1, L / 6 - 0.04)
        for k in (-1, 0, 1):
            tube(k * L / 3, 0.0, 0.15 + (s[1] - 0.35) / 2, r, s[1] - 0.35, "rip_white", "rip_iron", axis="y", sides=12)
            tube(k * L / 3, 0.0, s[1] - 0.1, r * 0.45, 0.2, "rip_red" if k else "rip_yellow", axis="y", sides=8)
        for w, h, mt in ((-W / 2 + 0.08, 0.45, "rip_pipe"), (W / 2 - 0.08, 0.45, "rip_pipe"), (W / 2 - 0.08, s[1] - 0.6, "rip_red")):
            tube(0.0, w, h, 0.07, L - 0.1, mt, sides=6)
    b.group = None


# ------------------------------------------------------------------------------------------------ on the walls and floors
def lab_decor(m):
    """Site Zero's pipes, screens, posters and floor paint: nothing here stands where a person can be."""
    b = m.b

    def on(axis, at, n, mid, y, w, name, glow=False):
        """A picture flat on a wall (world x/z), as riptide_breach.story's."""
        u0, v0, u1, v1 = m.decals.regions[name]
        nn, p, c = ((0, 0, n), at, mid - OX) if axis == "x" else ((n, 0, 0), at - OX, mid)
        b.group = bake_light.GLOW if glow else None
        flat(b, nn, p + n * 0.02, c - w / 2, c + w / 2, y, y + w * (v1 - v0) / (u1 - u0), "graffiti", m.d(name))
        b.group = None

    def run(axis, at, a0, a1, y, pipes, wall):
        """Pipes side by side along a wall, brackets every 3 m; wall: which way the wall is (-1, 1)."""
        t_item(m)
        for k, (r, mt) in enumerate(pipes):
            off = 0.16 + k * 0.26
            p = ((a0 + a1) / 2 - OX, y, at - wall * off) if axis == "x" else (at - OX - wall * off, y, (a0 + a1) / 2)
            cyl(b, p, r, a1 - a0, mt, "rip_iron", axis=axis, sides=6)
        w = 0.1 + len(pipes) * 0.26
        a = a0 + 0.4
        while a < a1:
            c = (a - OX, y - 0.14, at - wall * w / 2) if axis == "x" else (at - OX - wall * w / 2, y - 0.14, a)
            m.box(c, (0.06, 0.05, w) if axis == "x" else (w, 0.05, 0.06), mat("rip_iron"), cull=False)
            a += 3.0
        b.group = None

    def paint(x0, x1, z0, z1, y, mt, glow=False, lift=0.013):
        b.group = bake_light.GLOW if glow else None
        b.poly([(x0 - OX, y + lift, z0), (x1 - OX, y + lift, z0), (x1 - OX, y + lift, z1), (x0 - OX, y + lift, z1)], (0, 1, 0), mt, uv_world(1.0))
        b.group = None

    def frame(x0, x1, z0, z1, y, t=0.1, mt="rip_yellow"):
        for q in ((x0, x1, z0, z0 + t), (x0, x1, z1 - t, z1), (x0, x0 + t, z0 + t, z1 - t), (x1 - t, x1, z0 + t, z1 - t)):
            paint(*q, y, mt)

    # the DOCK: a travelling crane over the floor, its wire down to the ROV; bays painted for the pods, a truck lane
    t_item(m)
    top = LAB1 + 3.62
    for z in (8.4, 25.4):
        m.box((45.4 - OX, top, z), (20.4, 0.28, 0.24), mat("rip_yellow"), cull=False)
    m.box((43.8 - OX, top - 0.24, 16.9), (0.34, 0.3, 17.2), mat("rip_yellow"), cull=False)
    m.box((43.8 - OX, top - 0.5, 11.6), (0.8, 0.34, 0.9), mat("rip_iron"), cull=False)
    m.box((43.8 - OX, (top - 0.6 + LAB1 + 1.7) / 2, 11.6), (0.05, top - 0.6 - LAB1 - 1.7, 0.05), mat("rip_iron"), cull=False)
    m.box((43.8 - OX, LAB1 + 1.82, 11.6), (0.26, 0.24, 0.16), mat("rip_red"), cull=False)
    b.group = None
    frame(41.6, 46.0, 9.8, 13.4, LAB1)
    for z in (11.6, 15.4, 19.2):
        frame(36.6, 38.4, z, z + 3.0, LAB1, 0.08, "rip_white")
    for z in range(9, 26, 2):
        paint(47.0, 47.1, z, z + 1.2, LAB1, "rip_yellow")
        paint(49.0, 49.1, z, z + 1.2, LAB1, "rip_yellow")
    run("x", 26.85, 36.4, 46.4, LAB1 + 3.05, ((0.1, "rip_pipe"), (0.07, "rip_red")), 1)
    run("x", 26.85, 49.6, 55.6, LAB1 + 3.05, ((0.1, "rip_pipe"), (0.07, "rip_red")), 1)
    on("x", 26.85, -1, 51.9, LAB1 + 1.25, 1.7, "dives")
    on("z", 55.85, -1, 12.6, LAB1 + 2.1, 2.0, "p_crane")
    on("x", 26.85, -1, 45.6, LAB1 + 1.6, 1.8, "p_evac")
    m.b.group = None
    # OBSERVATION: the watch's screens over the sofa, the board, a poster
    b.group = bake_light.GLOW
    for k in range(3):
        flat(b, (0, 0, 1), 27.176, 50.3 + k * 1.15 - OX, 51.4 + k * 1.15 - OX, LAB1 + 1.35, LAB1 + 2.05, "decals", m.d("monitor" if k != 1 else "screens"))
    b.group = None
    flat(b, (0, 0, 1), 27.168, 50.22 - OX, 53.78 - OX, LAB1 + 1.27, LAB1 + 2.13, "rip_iron", uv_world(1.0))
    on("x", 27.15, 1, 55.6, LAB1 + 1.35, 2.4, "p_coffee")
    on("z", 36.15, 1, 35.6, LAB1 + 1.3, 1.9, "board")
    on("x", 37.85, -1, 38.0, LAB1 + 2.75, 2.4, "p_tap")
    on("x", 37.85, -1, 58.0, LAB1 + 2.75, 2.4, "p_tap")
    # the INCUBATION HALL: a feed main round the walls, a drop to each pump, lit channels in the floor from every tank to
    # Raijin's, cables down out of the ceiling
    main = ((0.13, "rip_pipe"), (0.09, "rip_teal"))
    for a0, a1 in ((38.6, 61.4),):
        run("z", 36.15, a0, a1, LAB2 + 5.2, main, -1)
        run("z", 59.85, a0, a1, LAB2 + 5.2, main, 1)
    run("x", 61.85, 36.6, 59.4, LAB2 + 5.0, main, 1)
    t_item(m)
    for x, z in ((36.45, 47.6), (59.55, 52.4)):
        cyl(b, (x - OX, LAB2 + 3.3, z), 0.1, 3.8, "rip_pipe", sides=6)
    for x, z, high in ((44.2, 41.0, 2.2), (51.0, 46.6, 1.5), (43.4, 58.6, 2.8), (52.0, 60.0, 1.8), (54.0, 50.6, 2.4)):
        cyl(b, (x - OX, -8.25 - high / 2, z), 0.035, high, "rip_iron", sides=5)
        m.box((x - OX + 0.06, -8.25 - high - 0.12, z), (0.05, 0.3, 0.05), mat("rip_red"), pitch=30, cull=False)
    b.group = None
    for x, z in ((40.0, 44.0), (56.0, 44.0), (40.0, 56.0), (56.0, 56.0)):
        ex, ez = x + (1.6 if x < 48 else -1.6), 51.0 if z < 50 else 53.0
        zz = z + (0.9 if z < 50 else -0.9)
        in_x = 46.2 if x < 48 else 49.8
        turn = 44.7 if x < 48 else 51.3
        for wide, mt, glow, lift in ((0.21, "rip_iron", False, 0.010), (0.1, "rip_fluid", x < 48, 0.012)):
            lo, hi = sorted((ex, turn))
            paint(lo, hi + (wide if x < 48 else 0) - (0 if x < 48 else 0), zz - wide, zz + wide, LAB2, mt, glow, lift)
            za, zb = sorted((zz, ez))
            paint(turn - wide, turn + wide, za, zb, LAB2, mt, glow, lift + 0.0005)
            lo, hi = sorted((turn, in_x))
            paint(lo, hi, ez - wide, ez + wide, LAB2, mt, glow, lift + 0.001)
    on("x", 61.85, -1, 48.0, LAB2 + 2.85, 4.6, "status", glow=True)     # (the control room's board again, over the way out)
    # the RING: a white air duct over it all the way round, the way painted on the floor: teal round, yellow to the dock
    t_item(m)
    duct = mat("rip_labwhite")
    for x in (33.2, 62.8):
        m.box((x - OX, LAB2 + 4.9, 50.0), (0.9, 0.5, 30.7), duct, cull=False)
        for z in range(36, 66, 4):
            m.box((x - OX, LAB2 + 4.9, z), (0.96, 0.56, 0.08), mat("rip_bright"), cull=False)
            m.box((x - OX, LAB2 + 4.635, z + 2.0), (0.5, 0.03, 0.9), mat("rip_iron"), cull=False)
    for z in (35.1, 64.9):
        m.box((48.0 - OX, LAB2 + 4.9, z), (28.7, 0.5, 0.9), duct, cull=False)
        for x in range(36, 62, 4):
            m.box((x - OX, LAB2 + 4.9, z), (0.08, 0.56, 0.96), mat("rip_bright"), cull=False)
            m.box((x + 2.0 - OX, LAB2 + 4.635, z), (0.9, 0.03, 0.5), mat("rip_iron"), cull=False)
    for d, mt in ((0.0, "rip_teal"), (0.22, "rip_yellow")):
        x0, x1, z0, z1 = 34.7 + d, 61.3 - d, 36.0 + d, 64.0 - d
        for q in ((x0, x1, z0 - 0.05, z0 + 0.05), (x0, x1, z1 - 0.05, z1 + 0.05), (x0 - 0.05, x0 + 0.05, z0, z1), (x1 - 0.05, x1 + 0.05, z0, z1)):
            paint(*q, LAB2, mt, lift=0.007)
    for axis, at, n, mid, y, w, name in (("x", 67.85, -1, 51.6, LAB2 + 1.4, 1.8, "notice"), ("x", 62.15, 1, 42.4, LAB2 + 1.5, 1.6, "plan"),
                                         ("z", 60.15, 1, 60.0, LAB2 + 1.4, 1.8, "notice"), ("z", 35.85, -1, 40.4, LAB2 + 1.4, 1.8, "board"),
                                         ("z", 35.85, -1, 60.4, LAB2 + 1.5, 1.6, "plan")):
        on(axis, at, n, mid, y, w, name)
    # the RING's hull side, the corridors and the rooms along the hull: services over your head, posters at eye height
    for x, wall in ((30.25, -1), (65.75, 1)):
        run("z", x, 32.6, 67.4, LAB2 + 3.4, ((0.1, "rip_pipe"), (0.07, "rip_teal"), (0.07, "rip_red")), wall)
        run("z", x, -45.4, -10.6, LAB2 + 4.7, ((0.12, "rip_labwhite"), (0.08, "rip_teal")), wall) if x < 48 else None
        run("z", x, 45.4, 61.6, LAB1 + 3.0, ((0.1, "rip_pipe"), (0.08, "rip_yellow")), wall) if x > 48 else None
    run("x", -73.85, 53.0, 64.0, LAB1 + 3.0, ((0.12, "rip_pipe"), (0.08, "rip_red")), -1)
    run("x", 99.85, 37.4, 53.4, LAB1 + 3.0, ((0.12, "rip_pipe"), (0.08, "rip_red")), 1)
    for axis, at, n, mid, y, w, name in (
            ("x", 32.15, 1, 45.0, LAB2 + 1.7, 2.2, "p_leak"), ("x", 32.15, 1, 52.7, LAB2 + 1.35, 2.2, "board"),
            ("x", 62.15, 1, 52.6, LAB2 + 1.7, 2.6, "p_evac"), ("x", 67.85, -1, 43.3, LAB2 + 1.7, 2.2, "p_tap"),
            ("z", 40.65, 1, 74.6, LAB2 + 1.35, 1.9, "board"), ("x", 91.85, -1, 42.9, LAB2 + 1.7, 2.4, "p_evac"),
            ("z", 37.0 - 0.15, -1, 71.8, LAB2 + 1.6, 1.8, "p_gloves"), ("x", -45.85, 1, 52.4, LAB2 + 1.7, 2.0, "p_gloves"),
            ("x", -10.15, -1, 44.3, LAB2 + 1.8, 2.2, "p_leak"), ("z", 65.75, -1, -37.0, LAB1 + 1.3, 2.0, "board"),
            ("x", -56.15, -1, 53.0, LAB2 + 1.7, 2.4, "p_gloves"), ("z", 37.15, 1, 4.6, LAB2 + 1.7, 2.2, "p_evac")):
        on(axis, at, n, mid, y, w, name)


def stern_crane(m, x0, x1, z0, z1, at_x, at_z, top, hook):
    """The stern workshop's overhead crane (looks only, over everyone's heads): two rails along the ship, the yellow
    bridge between them, its trolley and the chain down to `hook`."""
    t_item(m)
    for x in (x0, x1):
        t_part(m, x - 0.12, top - 0.45, z0, x + 0.12, top - 0.05, z1, "rip_iron")
    for dz in (-0.45, 0.45):
        t_part(m, x0, top - 0.8, at_z + dz - 0.14, x1, top - 0.35, at_z + dz + 0.14, "rip_yellow")
    t_part(m, at_x - 0.55, top - 1.15, at_z - 0.6, at_x + 0.55, top - 0.8, at_z + 0.6, "rip_red")
    cyl(m.b, (at_x, (top - 1.15 + hook) / 2, at_z), 0.05, top - 1.15 - hook, "rip_iron", "rip_iron", axis="y", sides=6)
    m.b.group = None
