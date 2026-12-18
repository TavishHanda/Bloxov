"""The Backlot (park_backlot, art step 2): the staff yard and the Raiders' base.

The control room's ride-control consoles (a sloped button deck, a row of dead screens) and the power panel (a bank
of grey electrical cabinets; the monorail's switch box sits on its face), the workshop's workbenches (a worktop on a
steel frame, a shelf under) and its big yellow generator (louvres, a skid, an exhaust), the float warehouse's four
parade floats (fringed skirts, tiered decks in faded paint, a figure on each: a cupcake, a castle turret, a globe, a
top hat), strip lights on every ceiling, signs over the buildings' doors and STAFF ONLY at the gates. The fence,
lorries, cars and crates are park_props'.
"""
import math
import os
import sys

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import park_props as P   # noqa: E402
import park_kit as K     # noqa: E402
from park_kit import Canvas, C, shade   # noqa: E402


# ------------------------------------------------------------------------------------------------ kit
def console(rng):
    """A ride-control console's deck: grey steel, rows of square buttons in faded colours, key switches."""
    base = "5e6264"
    c = Canvas(64, 64, C(base))
    c.noise(0, 0, 64, 64, [shade(base, 0.92), shade(base, 1.06)], 0.15, rng)
    for y in range(6, 60, 9):
        for x in range(4, 60, 6):
            col = rng.choice(["8a4a3c", "9a8442", "4f7a5a", "8f8c80", "3d3f41"])
            c.rect(x, y, x + 3, y + 3, C(col))
    for x in range(64):
        c.put(x, 0, shade(base, 0.7))
    return c


def screens(rng):
    """A row of dead monitors in a grey bezel (1 m each), dust on the glass."""
    c = Canvas(64, 64, C("4a4d4f"))
    for x0 in range(0, 64, 16):
        c.rect(x0 + 2, 2, x0 + 14, 62, C("1f2629"))
        c.noise(x0 + 2, 2, x0 + 14, 62, [C("2a3236"), C("262d30")], 0.3, rng)
    return c


def elec(rng):
    """Electrical cabinets: grey doors (1 m), louvres low down, a yellow warning label, handles."""
    base = "6d7170"
    c = Canvas(64, 64, C(base))
    c.noise(0, 0, 64, 64, [shade(base, 0.93), shade(base, 1.05)], 0.12, rng)
    for x0 in range(0, 64, 16):
        c.frame(x0, 0, x0 + 16, 64, shade(base, 0.62))
        for y in range(6, 14, 2):
            c.rect(x0 + 4, y, x0 + 12, y + 1, shade(base, 0.55))
        c.rect(x0 + 5, 40, x0 + 11, 44, C("a98a3e"))
        c.rect(x0 + 13, 26, x0 + 14, 32, C("2a2b2d"))
    K.streaks(c, [shade(base, 0.8), C(K.RUST)], 8, rng)
    return c


def louvre(rng):
    base = "8f7a3c"
    c = Canvas(64, 64, C(base))
    for y in range(0, 64, 3):
        for x in range(64):
            c.put(x, y, shade(base, 0.55))
    K.streaks(c, [C(K.RUST)], 10, rng)
    return c


def skirt(col):
    def paint(rng):
        """A parade float's skirt: gathered fabric fringe in faded colour, a gold band at the top, grime below."""
        base = K.PAINT[col]
        c = Canvas(64, 64, C(base))
        for x in range(64):
            if x % 3 == 0:
                for y in range(64):
                    c.put(x, y, shade(base, 0.78))
        for y in range(56, 64):
            for x in range(64):
                c.put(x, y, C("9a8448") if y < 62 else C("6f5f34"))
        for x in range(0, 64, 8):
            for y in range(44, 56):
                if abs((y - 50)) < 6 - abs((x % 8) - 4):
                    c.put(x + 4, y, C("9a8448"))
        K.soot_bottom(c, base, rng, rows=16, strength=0.55)
        return c
    return paint


K.KIT.setdefault("pk_console", console)
K.KIT.setdefault("pk_screens", screens)
K.KIT.setdefault("pk_elec", elec)
K.KIT.setdefault("pk_louvre", louvre)
for _c in ("yellow", "purple", "teal", "red"):
    K.KIT.setdefault("pk_skirt_" + _c, skirt(_c))


# ------------------------------------------------------------------------------------------------ styles
def desk(m, row):
    """A ride-control console facing into the room (+z: the desks stand against the north wall)."""
    if row.get("group") != "control_room":
        return False
    f, W, H, L = P.row_frame(m, row)
    hz = L / 2
    prof = [(-hz, 0.0), (hz, 0.0), (hz, 0.72), (hz - 0.45, 0.86), (-hz + 0.3, H - 0.02), (-hz, H - 0.02)]
    mats = {2: "pk_console", 3: "pk_screens"}
    f.extrude_x(prof, -W / 2 + 0.01, W / 2 - 0.01, "pk_steel_grey", lambda k: None if k == 0 else mats.get(k, "pk_steel_grey"), 0.5)
    return True


def panel(m, row):
    c, s = row["pos"], row["size"]

    def st(n, mid, q):
        if n[1] > 0.7:
            return "pk_steel_grey"
        if n[1] < -0.7:
            return None
        return "pk_elec" if n[2] > 0.7 else "pk_steel_grey"
    m.box(c, s, st)
    return True


def workbench(m, row):
    f, W, H, L = P.row_frame(m, row, turn_long=True)
    f.box(0.0, H - 0.04, 0.0, W, 0.08, L, lambda n: "pk_planks" if n[1] > 0.7 else "pk_wood_dark", bottom=True)
    for sx in (-1, 1):
        for sz in (-1, 1):
            f.box(sx * (W / 2 - 0.06), (H - 0.08) / 2, sz * (L / 2 - 0.06), 0.06, H - 0.08, 0.06, "pk_steel_blue")
    f.box(0.0, 0.22, 0.0, W - 0.14, 0.04, L - 0.14, "pk_steel_blue", bottom=True)
    f.box(0.0, 0.32, 0.0, W - 0.4, 0.16, L * 0.4, "pk_crate_b")           # a box of parts on the shelf
    return True


def machine(m, row):
    """A big diesel generator on a skid: louvred yellow housing, a control box, the exhaust stack."""
    f, W, H, L = P.row_frame(m, row, turn_long=True)
    f.box(0.0, 0.1, 0.0, W, 0.2, L, "pk_iron")
    hh = H - 0.45

    f.box(0.0, 0.2 + hh / 2, -0.4, W - 0.3, hh, L - 1.2, lambda n: "pk_steel_yellow")
    for sx in (-1, 1):                       # louvre bands on the long sides (2 cm proud)
        f.poly([(sx * (W / 2 - 0.14), 0.6, -L / 2 + 1.2), (sx * (W / 2 - 0.14), 0.6, L / 2 - 2.0),
                (sx * (W / 2 - 0.14), 0.2 + hh - 0.5, L / 2 - 2.0), (sx * (W / 2 - 0.14), 0.2 + hh - 0.5, -L / 2 + 1.2)],
               "pk_louvre", inside=(0.0, 1.0, 0.0))
    f.box(0.0, 0.2 + (hh - 0.1) / 2, L / 2 - 0.62, W - 0.5, hh - 0.1, 0.84,      # the radiator end
          lambda n: "pk_louvre" if abs(n[2]) > 0.7 else "pk_steel_yellow")
    f.box(0.0, 0.2 + 0.8, L / 2 - 0.5, W * 0.4, 1.6, 0.8, "pk_elec")       # the control box at the front
    f.cyl(W / 4, 0.2 + hh + 0.2, -L / 4, 0.18, 0.4 + 0.02, "pk_iron", sides=8)
    f.box(0.0, 0.2 + hh + 0.1, 0.0, W * 0.5, 0.2, L * 0.3, "pk_steel_grey")   # the radiator cap housing
    return True


FIGURES = ("cupcake", "turret", "globe", "hat")


def float_base(m, row):
    f, W, H, L = P.row_frame(m, row, turn_long=True)
    col = row["colour"] if row["colour"] in ("yellow", "purple", "teal", "red") else "red"
    paint = "pk_steel_" + col
    sk = 1.3
    f.box(0.0, 0.12, 0.0, W - 0.6, 0.24, L - 0.6, "pk_iron")              # the chassis under the skirt
    for sx in (-1, 1):                                                     # wheels, just showing under the skirt
        for z in (-L / 2 + 1.2, L / 2 - 1.2):
            f.cyl(sx * (W / 2 - 0.45), 0.28, z, 0.3, 0.25, "pk_rubber", axis="x", sides=8)   # (flat at the bottom)
    f.box(0.0, 0.25 + (sk - 0.25) / 2, 0.0, W - 0.04, sk - 0.25, L - 0.04, "pk_skirt_" + col)
    f.box(0.0, sk + 0.1, 0.0, W, 0.2, L, lambda n: "pk_planks" if n[1] > 0.7 else "pk_brass")
    # tiered decks up to the top
    rng = P.seed(m, row)
    base = P.chamfer_ring(W / 2 - 0.05, L / 2 - 0.05, 0.4, 9.0)
    t = H - sk - 0.2
    y0 = sk + 0.2
    rings = [(y0, 0.95, (0, 0)), (y0 + t * 0.45, 0.95, (0, 0)), (y0 + t * 0.47, 0.92, (0, 0)), (H - 0.02, 0.92, (0, 0))]
    P.loft(f, base, rings, None, paint, "pk_steel_white", rng, jit=0.0)
    return True


def float_top(m, row):
    """The float's upper tier fills its whole (solid) box: a draped deck like the base's, a brass band and planks on
    top; the figure stands on it, above the box (out of reach from the float's deck, under the warehouse roof)."""
    f, W, H, L = P.row_frame(m, row, turn_long=True)
    k = [r["gid"] for r in m.rows_of("float_top")].index(row["gid"]) % 4
    fig = FIGURES[k]
    col = row["colour"] if row["colour"] in ("yellow", "purple", "teal", "red") else "red"
    paint = "pk_steel_" + col
    rng = P.seed(m, row)
    f.box(0.0, (H - 0.2) / 2, 0.0, W - 0.04, H - 0.2, L - 0.04, "pk_skirt_" + col)
    f.box(0.0, H - 0.1, 0.0, W, 0.2, L, lambda n: "pk_planks" if n[1] > 0.7 else "pk_brass")
    Y, Hf = H, 1.7
    r = min(W, L) / 2 - 0.25
    if fig == "cupcake":
        f.cyl(0.0, Y + Hf * 0.25, 0.0, r * 0.8, Hf * 0.5, "pk_booth_" + col, sides=12)
        ring = [(r * math.cos(2 * math.pi * i / 12), r * math.sin(2 * math.pi * i / 12)) for i in range(12)]
        P.loft(f, ring, [(Y + Hf * 0.5, 0.8, (0, 0)), (Y + Hf * 0.62, 1.0, (0, 0)), (Y + Hf * 0.85, 0.7, (0, 0))],
               (0.0, Y + Hf, 0.0), "pk_steel_white", "pk_steel_white", rng, jit=0.0)
    elif fig == "turret":
        f.cyl(0.0, Y + Hf * 0.3, 0.0, r * 0.7, Hf * 0.6, "pk_block_grey", sides=10)
        ring = [(r * math.cos(2 * math.pi * i / 10), r * math.sin(2 * math.pi * i / 10)) for i in range(10)]
        P.loft(f, ring, [(Y + Hf * 0.6, 0.7, (0, 0)), (Y + Hf * 0.64, 0.85, (0, 0))], (0.0, Y + Hf, 0.0), paint, paint,
               rng, jit=0.0)
    elif fig == "globe":
        ring = [(r * math.cos(2 * math.pi * i / 12), r * math.sin(2 * math.pi * i / 12)) for i in range(12)]
        rings = []
        for j in range(1, 6):
            a = -math.pi / 2 + math.pi * j / 6
            rings.append((Y + Hf * 0.5 + Hf * 0.5 * math.sin(a), max(0.25, math.cos(a)), (0, 0)))
        f.cyl(0.0, Y + 0.1, 0.0, r * 0.3, 0.2, "pk_brass", sides=8)
        P.loft(f, ring, [(Y + 0.2, 0.3, (0, 0))] + [q for q in rings if q[0] > Y + 0.2], (0.0, Y + Hf, 0.0), paint,
               paint, rng, jit=0.0)
    else:
        f.cyl(0.0, Y + 0.06, 0.0, r, 0.12, "pk_iron", sides=12)
        f.cyl(0.0, Y + 0.12 + (Hf - 0.12) / 2, 0.0, r * 0.62, Hf - 0.12, "pk_iron", sides=12)
        f.cyl(0.0, Y + 0.45, 0.0, r * 0.63, 0.3, paint, sides=12, caps=(False, False))
    return True


STYLES = {"desk": desk, "panel": panel, "workbench": workbench, "machine": machine, "float": float_base,
          "float_top": float_top}


# ------------------------------------------------------------------------------------------------ details
def outside_doors(m, gid):
    out = []
    for o in m.openings:
        if o.get("gid") != gid or not o.get("door") or o["kind"] != "wall" or o["y0"] > 0.1:
            continue
        mid = (o["a0"] + o["a1"]) / 2
        sides = []
        for sg in (-1, 1):
            p = (mid, 1.2, o["at"] + sg * 0.6) if o["axis"] == "x" else (o["at"] + sg * 0.6, 1.2, mid)
            sides.append(m.in_room(p))
        if sides.count(True) == 1:
            out.append(o)
    return out


def details(m):
    for gid, text in ((178, "CONTROL ROOM"), (179, "WAREHOUSE"), (184, "WORKSHOP"), (185, "OFFICES")):
        doors = sorted(outside_doors(m, gid), key=lambda o: -(o["a1"] - o["a0"]))
        if doors:
            P.sign_over_door(m, doors[0], text, height=0.4 if doors[0]["a1"] - doors[0]["a0"] > 3 else 0.3)
    # STAFF ONLY beside the two park-side gates, on the fence's outside
    for o in m.openings:
        if o["kind"] == "fence" and o["axis"] == "x":
            sg = -1 if o["at"] < 0 else 1
            P.sign_board(m, (o["a1"] + 1.4, 1.7, o["at"] + sg * 0.12), 0.0 if sg > 0 else 180.0, "STAFF ONLY", 0.3)
    # strip lights on the ceilings (above reach)
    for x0, y0, z0, x1, y1, z1 in m.rooms:
        if y1 - y0 < 2.8:
            continue
        lx, lz = x1 - x0, z1 - z0
        along_x = lx >= lz
        n = max(1, int(max(lx, lz) / 4.0))
        for k in range(n):
            t = (k + 0.5) / n
            cx = x0 + lx * t if along_x else (x0 + x1) / 2
            cz = (z0 + z1) / 2 if along_x else z0 + lz * t
            f = P.Frame(m, (cx, y1 - 0.08, cz), 90.0 if along_x else 0.0)
            f.box(0.0, 0.04, 0.0, 0.2, 0.08, 1.2, lambda n: "pk_lamp_lens" if n[1] < -0.7 else "pk_steel_white",
                  bottom=True, top=False)
