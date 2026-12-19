"""The park's indoor furniture (map 3, The Park, park round 2 "interiors", 2026-12-19; Tavish: "Just walked into an
absolutely barren building, nothing inside... make sure that we do the interiors for all the buildings"). Every kind
named fu_* is drawn here, in every model (make_park.py adds STYLES here to every model's). tools/gen_park.py places
them with `furn()` (a turned box: its front faces the box's local -z, the way a loot container faces) and `wdeco()`
(pictures, clocks, posters on a wall).

Every piece stays inside its gray box: the box is a players-only prop box (BoxMap prop_boxes) for what you bump into,
or nothing for what's flat on a wall or a counter. Kinds:
  rooms:    fu_bed, fu_cot, fu_nightstand, fu_tv_dresser, fu_wardrobe, fu_armchair, fu_sofa, fu_low_table, fu_desk,
            fu_chair, fu_filing, fu_bookcase, fu_plant, fu_rug, fu_fireplace, fu_tall_clock, fu_luggage
  shops:    fu_shelf (stocked wall shelving), fu_gondola (a two-sided island), fu_counter, fu_glass_case, fu_cooler,
            fu_candy (sloped candy bins), fu_rack (a rail of T-shirts), fu_plush (a plush toy bank), fu_ticket_window
  food:     fu_table_set (a table and its chairs), fu_stove, fu_prep (a steel counter with a sink), fu_fridge,
            fu_bar, fu_backbar, fu_stool, fu_booth (a diner bench pair and table)
  others:   fu_piano, fu_card_table (decor only: no chips, no cards to play), fu_cell (jail bars), fu_coffin,
            fu_sheeted (furniture under a dust sheet), fu_arcade, fu_tyres, fu_workbench, fu_camera, fu_backdrop,
            fu_barrel, fu_golf_rack, fu_lockers, fu_water_cooler, fu_copier
  agent G:  fu_seat_row (theatre seats), fu_curtain (stage curtain), fu_vanity (dressing-room mirror table), fu_console
            (control desk), fu_pallet_rack, fu_crates (supply/ammo crates), fu_sandbags, fu_bench, fu_exam_bed,
            fu_aid_sign (white cross on green), fu_targets (shooting-gallery wall), fu_gallery_guns (toy rifles)
  on walls / tops (looks only): fu_picture, fu_portrait, fu_poster, fu_clock, fu_mirror, fu_register, fu_jars,
            fu_menu, fu_notice, fu_tv, fu_bottles, fu_lamp
Store rules: nothing gory (the coffins are closed, the portraits are just old faces), no prices or money text.
"""
import math
import os
import random
import sys

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import make_building as mb    # noqa: E402
import park_kit as K          # noqa: E402
from park_kit import Canvas, C, shade   # noqa: E402
from make_building import uv_fit, dot, v_sub   # noqa: E402
from park_props import row_frame, seed   # noqa: E402


# ------------------------------------------------------------------------------------------------ kit textures
def _fabric(base, weave=2):
    def paint(rng):
        """Upholstery: a fine weave, worn patches."""
        c = Canvas(64, 64, C(base))
        for y in range(64):
            for x in range(64):
                if (x // weave + y // weave) % 2:
                    c.put(x, y, shade(base, 0.92))
        c.noise(0, 0, 64, 64, [shade(base, 0.82), shade(base, 1.08)], 0.08, rng)
        c.blotch([shade(base, 0.78)], 6, rng, size=(3, 7))
        return c
    return paint


def _linen(rng):
    """Bed linen and dust sheets: off-white with soft folds and a grey stain or two."""
    base = "c9c3b4"
    c = Canvas(64, 64, C(base))
    for x in range(0, 64, 9):
        for y in range(64):
            c.put((x + y // 6) % 64, y, shade(base, 0.9))
    c.noise(0, 0, 64, 64, [shade(base, 0.94), shade(base, 1.03)], 0.1, rng)
    c.blotch([shade(base, 0.82)], 5, rng, size=(3, 8))
    return c


def _stock(colours, bw=(3, 6), bh=(4, 7), gap=1):
    def paint(rng):
        """Shelf stock: rows of boxes, tins and packs in faded colours, a dark gap between shelves every 16 px."""
        c = Canvas(64, 64, C("2a2622"))
        for row in range(4):
            y0 = row * 16 + 2
            x = 0
            while x < 64:
                w = rng.randint(*bw)
                h = rng.randint(*bh) + 4
                col = rng.choice(colours)
                c.rect(x, y0, min(64, x + w), y0 + h, C(col))
                c.rect(x, y0 + h - 2, min(64, x + w), y0 + h - 1, shade(col, 1.2))
                x += w + gap
            c.rect(0, row * 16, 64, row * 16 + 2, C("6a5a48"))
        c.noise(0, 0, 64, 64, [C("1e1c1a")], 0.03, rng)
        return c
    return paint


def _pictures(rng):
    """16 framed pictures, 16 px each: faces (old portraits), landscapes, the park's rides, a clock face."""
    c = Canvas(64, 64, C("3a2c20"))
    for k in range(16):
        x0, y0 = (k % 4) * 16, (k // 4) * 16
        c.rect(x0, y0, x0 + 16, y0 + 16, C("5c4320") if k < 8 else C("6a665c"))
        c.rect(x0 + 2, y0 + 2, x0 + 14, y0 + 14, C(("3b3442", "2f3a33", "443026", "2e3440")[k % 4]))
        if k < 4:          # portraits: a head and shoulders
            c.rect(x0 + 4, y0 + 2, x0 + 12, y0 + 6, C("1c1a1c"))
            c.rect(x0 + 6, y0 + 6, x0 + 10, y0 + 11, C("a89880"))
            c.rect(x0 + 5, y0 + 10, x0 + 11, y0 + 12, C("2a2420"))
            c.put(x0 + 7, y0 + 8, C("1a1a1a"))
            c.put(x0 + 9, y0 + 8, C("1a1a1a"))
        elif k < 8:        # landscapes: hills, a lake, a sky
            c.rect(x0 + 2, y0 + 8, x0 + 14, y0 + 14, C("6f8296"))
            c.rect(x0 + 2, y0 + 5, x0 + 14, y0 + 8, C("4d6842"))
            c.rect(x0 + 2, y0 + 2, x0 + 14, y0 + 5, C("3c5a6a"))
            for x in range(x0 + 3, x0 + 13):
                c.put(x, y0 + 8 + (x * 7 % 3), C("4d6842"))
        elif k < 12:       # ride posters: a wheel, a coaster hill, a star, a balloon
            base = ("4b6280", "844236", "5c4a72", "3c6f6b")[k - 8]
            c.rect(x0 + 2, y0 + 2, x0 + 14, y0 + 14, C(base))
            ink = C("c7b88f")
            if k == 8:
                for a in range(16):
                    t = 2 * math.pi * a / 16
                    c.put(round(x0 + 8 + 4 * math.cos(t)), round(y0 + 8 + 4 * math.sin(t)), ink)
            elif k == 9:
                for x in range(x0 + 3, x0 + 13):
                    c.put(x, round(y0 + 7 + 3 * math.sin((x - x0) / 2.0)), ink)
            elif k == 10:
                for d in range(-3, 4):
                    c.put(x0 + 8 + d, y0 + 8, ink)
                    c.put(x0 + 8, y0 + 8 + d, ink)
            else:
                c.rect(x0 + 6, y0 + 7, x0 + 10, y0 + 12, C("a8843c"))
                for d in range(5):
                    c.put(x0 + 8, y0 + 2 + d, ink)
            c.rect(x0 + 3, y0 + 3, x0 + 13, y0 + 4, ink)        # (a title bar: no words)
        elif k == 12:      # a clock face
            c.rect(x0, y0, x0 + 16, y0 + 16, C("2a2420"))
            for y in range(16):
                for x in range(16):
                    if (x - 7.5) ** 2 + (y - 7.5) ** 2 < 49:
                        c.put(x0 + x, y0 + y, C("c9c3b4"))
            for a in range(12):
                t = 2 * math.pi * a / 12
                c.put(round(x0 + 7.5 + 5.5 * math.cos(t)), round(y0 + 7.5 + 5.5 * math.sin(t)), C("2a2420"))
            for d in range(4):
                c.put(x0 + 8, y0 + 8 + d, C("2a2420"))
                c.put(x0 + 8 + d, y0 + 8, C("2a2420"))
        elif k == 13:      # a notice board: pinned papers
            c.rect(x0 + 1, y0 + 1, x0 + 15, y0 + 15, C("8a6a48"))
            for px, py in ((2, 2), (8, 3), (3, 9), (9, 9)):
                c.rect(x0 + px, y0 + py, x0 + px + 5, y0 + py + 5, C("c9c3b4"))
                c.put(x0 + px + 2, y0 + py + 4, C("844236"))
        elif k == 14:      # a menu board: a title bar and chalk rows (no prices)
            c.rect(x0 + 1, y0 + 1, x0 + 15, y0 + 15, C("2c312c"))
            c.rect(x0 + 2, y0 + 12, x0 + 14, y0 + 14, C("844236"))
            for r in range(4):
                for x in range(x0 + 3, x0 + 13 - r):
                    c.put(x, y0 + 3 + r * 2, C("9a9a8c"))
        else:              # a mirror: grey glass with a highlight
            c.rect(x0 + 2, y0 + 2, x0 + 14, y0 + 14, C("6f7a7e"))
            for d in range(6):
                c.put(x0 + 4 + d, y0 + 5 + d, C("a8b2b4"))
        c.noise(x0, y0, x0 + 16, y0 + 16, [C("3a3430")], 0.04, rng)
    return c


def _screen(rng):
    """A dark screen with a faint glow and scan lines (arcade cabinets, TVs, monitors)."""
    c = Canvas(64, 64, C("1c2428"))
    for y in range(0, 64, 2):
        for x in range(64):
            c.put(x, y, C("22303a"))
    c.blotch([C("2e4450"), C("3a3a52")], 10, rng, size=(4, 10))
    return c


def _candy(rng):
    """Loose sweets in bins: bright little dots."""
    c = Canvas(64, 64, C("6a3a40"))
    cols = ["b85a5a", "c8a84a", "5a8a5a", "5a6aa8", "a86aa8", "c8c8b0", "d08a4a"]
    for _ in range(900):
        x, y = rng.randrange(64), rng.randrange(64)
        col = C(rng.choice(cols))
        c.put(x, y, col)
        c.put(x + 1, y, col)
    return c


def _tshirts(rng):
    """T-shirts on hangers, seen side-on: bands of colour with a hanger hook line on top."""
    c = Canvas(64, 64, C("3a3430"))
    x = 0
    while x < 64:
        w = rng.randint(2, 4)
        col = C(rng.choice(["844236", "3c6f6b", "a8843c", "4b6280", "c9c3b4", "5c4a72", "4d6842"]))
        c.rect(x, 4, x + w, 60, col)
        c.rect(x, 58, x + w, 60, shade("3a3430", 0.8))
        x += w + 1
    return c


def _felt(rng):
    c = Canvas(64, 64, C("2f5a3a"))
    c.noise(0, 0, 64, 64, [C("2a5034"), C("356440")], 0.2, rng)
    return c


K.KIT["pk_fu_linen"] = _linen
K.KIT["pk_fu_red"] = _fabric("7a3a34")
K.KIT["pk_fu_green"] = _fabric("44583c")
K.KIT["pk_fu_blue"] = _fabric("3e4e66")
K.KIT["pk_fu_goods"] = _stock(["844236", "3c6f6b", "a8843c", "4b6280", "c9c3b4", "5c4a72", "8a6a48", "4d6842"])
K.KIT["pk_fu_drinks"] = _stock(["7a2a24", "2e5a3a", "c8a84a", "3e4e66", "c9c3b4", "8a4a2a"], bw=(2, 3), bh=(6, 9))
K.KIT["pk_fu_books"] = _stock(["5c2a20", "2a3a2a", "3a2c4a", "6a5a38", "2a3440", "4a3020"], bw=(1, 2), bh=(7, 10), gap=0)
K.KIT["pk_fu_pics"] = _pictures
K.KIT["pk_fu_screen"] = _screen
K.KIT["pk_fu_candy"] = _candy
K.KIT["pk_fu_shirts"] = _tshirts
K.KIT["pk_fu_felt"] = _felt
K.KIT["pk_fu_sack"] = _fabric("8a7c5c", 3)      # (agent G) sandbags, canvas
K.KIT["pk_fu_olive"] = _fabric("4c5434", 4)     # (agent G) ammo boxes, army canvas

def _cubbies(rng):
    """The reception's key cubbies: a dark wood grid of 25 cm pigeonholes, a brass key or a note in some."""
    c = Canvas(64, 64, C("4a3a2c"))
    for y in range(64):
        for x in range(64):
            if x % 4 == 0 or y % 4 == 0:
                c.put(x, y, C("6a5440"))
    for by in range(0, 64, 4):
        for bx in range(0, 64, 4):
            r = rng.random()
            if r < 0.3:
                c.put(bx + 2, by + 2, C("9a8445"))
                c.put(bx + 2, by + 1, C("9a8445"))
            elif r < 0.45:
                c.rect(bx + 1, by + 1, bx + 3, by + 2, C("a39e8f"))
    return c


K.KIT["pk_fu_cubby"] = _cubbies

WOOD = "pk_wood_dark"
STEEL = "pk_steel_grey"
PICS = {"portrait": [0, 1, 2, 3], "landscape": [4, 5, 6, 7], "poster": [8, 9, 10, 11], "clock": [12],
        "notice": [13], "menu": [14], "mirror": [15]}


def _front(f):
    a, b = f.p(0.0, 0.0, -1.0), f.p(0.0, 0.0, 0.0)
    return v_sub(a, b)


def _faced(f, front_mat, other):
    """A material picker: `front_mat` on the face looking out the front (local -z), `other` elsewhere."""
    fd = _front(f)

    def pick(n):
        return front_mat if dot(n, fd) > 0.9 else other
    return pick


def _pic(k, aspect=1.0, flip=False):
    """Picture k of the 4 x 4 sheet; aspect (height / width) < 1: a band across its middle (no squashing)."""
    x, y = (k % 4) / 4.0, (k // 4) / 4.0
    h = 0.23 * min(1.0, aspect)
    y0 = y + 0.125 - h / 2
    return ("pk_fu_pics", uv_fit((x + 0.01, y0, x + 0.24, y0 + h), flip_u=flip))


def _legs(f, W, L, h, t, mat, inset=0.04):
    for sx in (-1, 1):
        for sz in (-1, 1):
            f.box(sx * (W / 2 - inset - t / 2), h / 2, sz * (L / 2 - inset - t / 2), t, h, t, mat)


# ------------------------------------------------------------------------------------------------ rooms
def bed(m, row, cot=False):
    rng = seed(m, row)
    f, W, H, L = row_frame(m, row)
    fr = "pk_iron" if cot else WOOD
    f.box(0, 0.2, 0, W - 0.04, 0.24, L - 0.1, fr)                                    # the base
    f.box(0, 0.4, -0.04, W - 0.1, 0.16, L - 0.2, "pk_fu_linen")                      # the mattress
    blanket = rng.choice(("pk_fu_red", "pk_fu_green", "pk_fu_blue")) if not cot else "pk_fu_green"
    f.box(0, 0.5, -0.2, W - 0.06, 0.06, (L - 0.2) * 0.7, blanket)                    # the blanket over the foot
    for sx in ((-0.25, 0.25) if W > 1.2 else (0.0,)):
        f.box(sx * W, 0.53, L / 2 - 0.36, 0.5 if W > 1.2 else 0.6, 0.12, 0.34, "pk_fu_linen")   # pillows
    f.box(0, H / 2, L / 2 - 0.04, W, H, 0.08, fr)                                    # the headboard
    if not cot:
        f.box(0, 0.3, -L / 2 + 0.04, W, 0.6, 0.06, fr)                               # the footboard
    return True


def nightstand(m, row):
    f, W, H, L = row_frame(m, row)
    body = min(H, 0.6)
    f.box(0, body / 2, 0, W, body, L, _faced(f, "pk_planks_dark", WOOD))
    f.box(0, body * 0.7, -L / 2 - 0.005, W * 0.8, 0.02, 0.01, "pk_brass")
    if H > 0.75:                                                                     # a lamp
        f.cyl(0, body + 0.03, 0.05, 0.07, 0.06, "pk_brass")
        f.box(0, body + 0.2, 0.05, 0.03, 0.3, 0.03, "pk_brass")
        f.cyl(0, H - 0.1, 0.05, min(W, L) * 0.35, 0.2, "pk_fu_linen", sides=8)
    return True


def tv_dresser(m, row):
    f, W, H, L = row_frame(m, row)
    body = 0.8
    f.box(0, body / 2, 0, W, body, L, _faced(f, "pk_planks_dark", WOOD))
    for k in range(3):
        f.box(0, 0.15 + k * 0.25, -L / 2 - 0.005, W * 0.85, 0.02, 0.01, "pk_brass")
    tw = min(W * 0.7, 1.0)
    f.box(0, body + (H - body) / 2, 0.05, tw, H - body - 0.06, 0.08, _faced(f, "pk_fu_screen", "pk_rubber"))
    f.box(0, body + 0.015, 0.05, 0.3, 0.03, 0.2, "pk_rubber")
    return True


def wardrobe(m, row):
    f, W, H, L = row_frame(m, row)
    f.box(0, H / 2, 0, W, H, L, _faced(f, "pk_planks_dark", WOOD))
    f.box(0, H / 2, -L / 2 - 0.005, 0.015, H - 0.1, 0.01, "pk_rubber")                # the doors' seam
    for sx in (-1, 1):
        f.box(sx * 0.06, H * 0.5, -L / 2 - 0.02, 0.03, 0.18, 0.03, "pk_brass")
    f.box(0, H - 0.04, 0, W + 0.04, 0.08, L + 0.04, WOOD)
    return True


def armchair(m, row, seats=1):
    rng = seed(m, row)
    f, W, H, L = row_frame(m, row)
    cloth = rng.choice(("pk_fu_red", "pk_fu_green", "pk_fu_blue"))
    arm = 0.16
    f.box(0, 0.22, -0.05, W - 2 * arm, 0.24, L - 0.15, cloth)                        # the seat
    f.box(0, 0.05, -0.02, W - 0.04, 0.1, L - 0.04, WOOD)                               # the plinth (tucked in)
    f.box(0, H / 2, L / 2 - 0.1, W, H, 0.2, cloth)                                   # the back
    for sx in (-1, 1):
        f.box(sx * (W / 2 - arm / 2), 0.33, -0.02, arm, 0.46, L - 0.04, cloth)       # the arms
    if seats > 1:
        cw = (W - 2 * arm) / seats
        for k in range(seats):
            f.box(-W / 2 + arm + cw * (k + 0.5), 0.36, -0.06, cw - 0.04, 0.06, L - 0.3, cloth)
    return True


def sofa(m, row):
    return armchair(m, row, seats=3)


def low_table(m, row):
    f, W, H, L = row_frame(m, row)
    f.box(0, H - 0.03, 0, W, 0.06, L, "pk_planks_dark")
    _legs(f, W, L, H - 0.06, 0.06, WOOD)
    if W > 0.8:
        f.box(W * 0.15, H + 0.02, 0, 0.3, 0.03, 0.22, "pk_fu_linen")                 # magazines
    return True


def desk(m, row):
    rng = seed(m, row)
    f, W, H, L = row_frame(m, row)
    top = 0.76
    f.box(0, top - 0.02, 0, W, 0.04, L, "pk_planks_dark")
    f.box(W / 2 - 0.25, (top - 0.04) / 2, 0.02, 0.44, top - 0.04, L - 0.08, _faced(f, WOOD, WOOD))   # a drawer pedestal
    f.box(-W / 2 + 0.03, (top - 0.04) / 2, 0, 0.05, top - 0.04, L - 0.06, WOOD)
    f.box(0, (top - 0.04) / 2 + 0.1, L / 2 - 0.03, W - 0.1, top - 0.24, 0.03, WOOD)  # the modesty panel
    if H > 1.0:      # a monitor facing the chair
        f.box(-W * 0.15, top + 0.24, L * 0.15, 0.5, 0.32, 0.05, _faced(f, "pk_fu_screen", "pk_rubber"))
        f.box(-W * 0.15, top + 0.05, L * 0.15, 0.06, 0.1, 0.06, "pk_rubber")
    f.box(W * 0.2, top + 0.01, -L * 0.1, 0.3, 0.02, 0.22, "pk_fu_linen")             # papers
    if rng.random() < 0.6:
        f.cyl(W * 0.38, top + 0.06, L * 0.2, 0.05, 0.1, "pk_steel_teal")             # a mug
    return True


def chair(m, row):
    rng = seed(m, row)
    f, W, H, L = row_frame(m, row)
    cloth = rng.choice(("pk_fu_blue", "pk_fu_red", "pk_rubber"))
    f.box(0, 0.46, 0, W - 0.04, 0.07, L - 0.06, cloth)
    f.box(0, 0.5 + (H - 0.5) / 2, L / 2 - 0.04, W - 0.06, H - 0.5, 0.06, cloth)
    _legs(f, W, L, 0.42, 0.04, "pk_iron")
    return True


def filing(m, row):
    f, W, H, L = row_frame(m, row)
    f.box(0, H / 2, 0, W, H, L, STEEL)
    n = max(2, int(H / 0.33))
    for k in range(n):
        y = (k + 0.5) * H / n
        f.box(0, y - H / n / 2 + 0.01, -L / 2 - 0.005, W - 0.04, 0.01, 0.01, "pk_rubber")
        f.box(0, y + 0.06, -L / 2 - 0.015, 0.14, 0.03, 0.03, "pk_iron")
    return True


def bookcase(m, row, mat="pk_fu_books"):
    f, W, H, L = row_frame(m, row)
    t = 0.04
    f.box(0, H / 2, L / 2 - t / 2, W - 2 * t, H, t, WOOD)                          # the back (between the sides)
    for sx in (-1, 1):
        f.box(sx * (W / 2 - t / 2), H / 2, 0, t, H, L, WOOD)
    n = max(2, int(H / 0.42))
    for k in range(n + 1):                          # (closed underneath: the high shelves are seen from below)
        f.box(0, min(H - t / 2, k * H / n + t / 2), -t / 2, W - 2 * t, t, L - t, WOOD, bottom=True)
    f.box(0, H / 2, L / 2 - t - 0.12, W - 2 * t - 0.02, H - 0.1, 0.22, _faced(f, mat, "pk_rubber"))   # what's on it
    return True


def plant(m, row):
    rng = seed(m, row)
    f, W, H, L = row_frame(m, row)
    r = min(W, L) / 2
    f.cyl(0, 0.2, 0, r * 0.6, 0.4, "pk_steel_red" if rng.random() < 0.5 else "pk_conc_dark", sides=8)
    f.cyl(0, 0.38, 0, r * 0.55, 0.02, "pk_soil", sides=8)
    for k in range(5):
        a = 2 * math.pi * k / 5 + rng.random()
        lh = (H - 0.38) * (0.78 + 0.05 * k)          # (staggered: five equal tops z-fought where the leaves cross)
        f.box(math.cos(a) * r * 0.35, 0.38 + lh / 2, math.sin(a) * r * 0.35, r * 0.7, lh, r * 0.7,
              "pk_hedge", yaw=math.degrees(a))
    return True


def rug(m, row):
    f, W, H, L = row_frame(m, row)
    f.box(0, 0.006, 0, W, 0.012, L, "pk_fu_red", bottom=False)
    f.box(0, 0.013, 0, W - 0.3, 0.002, L - 0.3, "pk_fu_blue", bottom=False)
    return True


def fireplace(m, row):
    f, W, H, L = row_frame(m, row)
    f.box(0, H / 2, 0.05, W, H, L - 0.1, _faced(f, "pk_brick", "pk_brick"))
    f.box(0, 0.55, -L / 2 + 0.06, W * 0.55, 0.9, 0.02, "pk_rubber")                  # the dark hearth opening
    f.box(0, 1.18, -0.02, W + 0.1, 0.08, L + 0.0, WOOD)                               # the mantel
    for k in range(3):
        f.cyl(-0.4 + k * 0.4, 1.3, 0.05, 0.04, 0.16, "pk_brass", sides=6)             # candlesticks
    return True


def tall_clock(m, row):
    f, W, H, L = row_frame(m, row)
    f.box(0, H / 2, 0, W * 0.8, H, L * 0.8, WOOD)
    f.box(0, H - 0.3, -L * 0.4 - 0.005, W * 0.6, W * 0.6, 0.01, "pk_brass")
    f.box(0, H - 0.3, -L * 0.4 - 0.012, W * 0.5, W * 0.5, 0.01, _faced(f, _pic(12), "pk_brass"))
    f.box(0, H * 0.4, -L * 0.4 - 0.005, 0.03, H * 0.4, 0.01, "pk_brass")               # the pendulum
    return True


def luggage(m, row):
    rng = seed(m, row)
    f, W, H, L = row_frame(m, row)
    f.box(0, 0.12, 0, W, 0.05, L, "pk_brass")                                         # a brass luggage cart
    for sx in (-1, 1):
        f.box(sx * (W / 2 - 0.03), H / 2, 0, 0.05, H, 0.05, "pk_brass")
    f.box(0, H - 0.03, 0, W, 0.05, 0.05, "pk_brass")
    y = 0.15
    for k in range(3):
        h = rng.uniform(0.25, 0.4)
        f.box(rng.uniform(-0.1, 0.1), y + h / 2, 0, W * 0.7, h, L * 0.75, rng.choice(("pk_fu_red", "pk_rubber", "pk_fu_blue", WOOD)))
        y += h
        if y > H - 0.4:
            break
    for sx in (-1, 1):
        f.cyl(sx * (W / 2 - 0.05), 0.06, 0, 0.06, 0.04, "pk_rubber", axis="x", sides=8)
    return True


# ------------------------------------------------------------------------------------------------ shops
def shelf(m, row, mat="pk_fu_goods"):
    return bookcase(m, row, mat)


def gondola(m, row, mat="pk_fu_goods"):
    f, W, H, L = row_frame(m, row)
    f.box(0, 0.06, 0, W, 0.12, L, "pk_rubber")
    f.box(0, H / 2, 0, W, H, 0.06, STEEL)                                             # the spine
    for k in range(1, 4):
        y = k * (H - 0.1) / 3
        for sz in (-1, 1):
            f.box(0, y, sz * L / 4, W - 0.04, 0.03, L / 2 - 0.04, STEEL)
    for sz in (-1, 1):
        f.box(0, (H + 0.1) / 2, sz * (L / 4), W - 0.08, H - 0.2, L / 2 - 0.12, mat)    # the stock
    for sx in (-1, 1):
        f.box(sx * (W / 2 - 0.02), H / 2, 0, 0.04, H, L, STEEL)
    return True


def counter(m, row, front="pk_planks_dark", top="pk_planks"):
    f, W, H, L = row_frame(m, row)
    f.box(0, (H - 0.05) / 2, 0.02, W - 0.04, H - 0.05, L - 0.06, _faced(f, front, WOOD))
    f.box(0, H - 0.025, 0, W, 0.05, L, top)
    f.box(0, 0.05, -0.02, W - 0.1, 0.1, L - 0.12, "pk_rubber")                        # the kick plate
    return True


def glass_case(m, row):
    f, W, H, L = row_frame(m, row)
    f.box(0, 0.25, 0, W, 0.5, L, WOOD)
    f.box(0, 0.52, 0, W - 0.1, 0.04, L - 0.1, "pk_fu_goods")                           # trinkets on the shelf
    f.box(0, (H + 0.5) / 2, 0, W, H - 0.5, L, "pk_glass_dark")
    f.box(0, H - 0.01, 0, W + 0.02, 0.02, L + 0.02, WOOD)
    return True


def cooler(m, row):
    f, W, H, L = row_frame(m, row)
    f.box(0, H / 2, 0.02, W, H, L - 0.04, "pk_steel_white")
    f.box(0, H * 0.48, -L / 2 + 0.03, W - 0.12, H * 0.78, 0.02, "pk_fu_drinks")           # bottles behind the glass
    f.box(0, H * 0.48, -L / 2 + 0.01, W - 0.1, H * 0.8, 0.005, "pk_glass_dark")
    f.box(0, H - 0.12, -L / 2 + 0.02, W - 0.06, 0.16, 0.04, "pk_steel_red")             # the lit header (on the front)
    return True


def candy(m, row):
    f, W, H, L = row_frame(m, row)
    f.box(0, 0.45, 0.05, W, 0.9, L - 0.1, _faced(f, "pk_planks_dark", WOOD))
    n = max(2, int(W / 0.4))
    for k in range(n):
        x = -W / 2 + (k + 0.5) * W / n
        for t, y in ((0, 0.95), (1, 1.25)):
            if y > H - 0.1:
                continue
            z = -L / 2 + 0.2 + t * 0.25
            if t and k == 0:                        # the step the upper tier stands on (to the back board)
                f.box(0, (0.9 + y - 0.07) / 2, (z - 0.18 + L / 2 - 0.12) / 2, W - 0.02, y - 0.07 - 0.9, L / 2 - 0.12 - z + 0.18,
                      "pk_planks_dark")
            f.box(x, y, z, W / n - 0.04, 0.14, 0.36, "pk_fu_candy", yaw=0)
            f.box(x, y + 0.08, z, W / n - 0.03, 0.02, 0.37, "pk_glass_dark")
    f.box(0, (H + 0.9) / 2, L / 2 - 0.08, W, H - 0.9, 0.1, WOOD)
    return True


def rack(m, row):
    f, W, H, L = row_frame(m, row)
    for sx in (-1, 1):
        f.box(sx * (W / 2 - 0.03), H / 2, 0, 0.04, H, 0.04, "pk_iron")
        f.box(sx * (W / 2 - 0.03), 0.02, 0, 0.06, 0.04, L, "pk_iron")
    f.box(0, H - 0.04, 0, W, 0.03, 0.03, "pk_iron")
    f.box(0, H * 0.55, 0, W - 0.12, H * 0.75, L * 0.8, "pk_fu_shirts")
    return True


def plush(m, row):
    return bookcase(m, row, "pk_fu_candy")


def ticket_window(m, row):
    f, W, H, L = row_frame(m, row)
    f.box(0, 0.5, 0.02, W - 0.04, 1.0, L - 0.06, _faced(f, "pk_planks_dark", WOOD))
    f.box(0, 1.02, 0, W, 0.04, L, "pk_planks")
    f.box(0, (H + 1.05) / 2 + 0.1, 0, W, H - 1.25, 0.02, "pk_glass_dark")            # the glass screen
    f.box(0, 1.12, 0, W * 0.3, 0.12, 0.04, "pk_rubber")                               # the slot
    return True


# ------------------------------------------------------------------------------------------------ food
def table_set(m, row):
    """A table and two or four chairs, all inside the box (the chairs tucked in)."""
    rng = seed(m, row)
    f, W, H, L = row_frame(m, row)
    tw, tl = W - 0.8, L - 0.8 if L > 1.5 else L - 0.1
    f.box(0, 0.74, 0, tw, 0.04, tl, rng.choice(("pk_planks", "pk_steel_white", "pk_planks_dark")))
    f.box(0, 0.37, 0, 0.08, 0.72, 0.08, "pk_iron")
    f.box(0, 0.02, 0, 0.5, 0.04, 0.5, "pk_iron")
    sides = [(-1, 0), (1, 0)] + ([(0, -1), (0, 1)] if L > 1.5 else [])
    for sx, sz in sides:
        cx, cz = sx * (W / 2 - 0.22), sz * (L / 2 - 0.22)
        f.box(cx, 0.45, cz, 0.4, 0.05, 0.4, WOOD)
        bx, bz = cx + sx * 0.18, cz + sz * 0.18
        top = min(0.95, H)                          # (the back's top: inside the box, so inside its collision)
        f.box(bx, (0.45 + top) / 2, bz, 0.04 if sx else 0.4, top - 0.45, 0.04 if sz else 0.4, WOOD)
        _legs_at(f, cx, cz, 0.4, 0.43)
    return True


def _legs_at(f, cx, cz, w, h):
    for sx in (-1, 1):
        for sz in (-1, 1):
            f.box(cx + sx * (w / 2 - 0.03), h / 2, cz + sz * (w / 2 - 0.03), 0.03, h, 0.03, "pk_iron")


def stove(m, row):
    f, W, H, L = row_frame(m, row)
    f.box(0, 0.45, 0, W, 0.9, L, _faced(f, "pk_steel_grey", STEEL))
    f.box(0, 0.42, -L / 2 - 0.005, W * 0.7, 0.4, 0.01, "pk_rubber")                   # the oven door
    f.box(0, 0.7, -L / 2 - 0.02, W * 0.6, 0.03, 0.03, "pk_iron")
    for sx in (-1, 1):
        for sz in (-1, 1):
            f.cyl(sx * W / 4, 0.91, sz * L / 4, 0.1, 0.02, "pk_iron", sides=8)        # burners
    if H > 1.2:
        f.box(0, H - 0.25, L / 2 - 0.25, W, 0.5, 0.5, STEEL)                          # the hood
    return True


def prep(m, row):
    rng = seed(m, row)
    f, W, H, L = row_frame(m, row)
    f.box(0, 0.44, 0, W, 0.88, L, _faced(f, STEEL, STEEL))
    f.box(0, 0.9, 0, W + 0.02, 0.04, L + 0.02, "pk_steel_white")
    if W > 1.4:
        f.box(-W / 2 + 0.45, 0.88, 0, 0.6, 0.02, L - 0.2, "pk_rubber")                # a sink
        f.box(-W / 2 + 0.45, 1.05, L / 2 - 0.1, 0.03, 0.3, 0.03, "pk_iron")
    x = rng.uniform(0, W / 2 - 0.4)
    f.box(x, 0.93, 0, 0.45, 0.03, 0.3, "pk_planks")                                   # a chopping board
    f.cyl(x + 0.35, 0.99, L * 0.2, 0.12, 0.14, STEEL)                                   # a pot
    return True


def fridge(m, row):
    f, W, H, L = row_frame(m, row)
    f.box(0, H / 2, 0, W, H, L, "pk_steel_white")
    f.box(0, H * 0.62, -L / 2 - 0.005, W - 0.02, 0.01, 0.01, "pk_rubber")
    f.box(W / 2 - 0.1, H * 0.75, -L / 2 - 0.02, 0.03, 0.4, 0.03, "pk_iron")
    f.box(W / 2 - 0.1, H * 0.35, -L / 2 - 0.02, 0.03, 0.4, 0.03, "pk_iron")
    return True


def bar(m, row):
    f, W, H, L = row_frame(m, row)
    counter(m, row, front="pk_planks_dark", top="pk_planks_dark")
    f.box(0, 0.18, -L / 2 - 0.12, W - 0.2, 0.04, 0.04, "pk_brass")                    # the foot rail
    nb = max(2, int(W / 1.5) + 1)
    for k in range(nb):                                                                # its brackets to the counter
        f.box(-(W - 0.3) / 2 + k * (W - 0.3) / (nb - 1), 0.18, -L / 2 - 0.025, 0.03, 0.03, 0.17, "pk_brass")
    return True


def backbar(m, row):
    f, W, H, L = row_frame(m, row)
    f.box(0, 0.45, 0, W, 0.9, L, _faced(f, "pk_planks_dark", WOOD))
    f.box(0, 1.575, L / 2 - 0.03, W, 1.35, 0.04, WOOD)                                # the back (on the body)
    f.box(0, 1.55, L / 2 - 0.06, W * 0.4, 0.8, 0.01, _faced(f, _pic(15), WOOD))              # the mirror
    for x in (-W * 0.35, W * 0.35):
        for y in (1.2, 1.6, 2.0):
            if y < H - 0.1:
                f.box(x, y - 0.12, L / 2 - 0.15, W * 0.25, 0.03, 0.2, WOOD)
                f.box(x, y + 0.0, L / 2 - 0.15, W * 0.24, 0.22, 0.12, _faced(f, "pk_fu_drinks", "pk_glass_dark"))
    return True


def stool(m, row):
    f, W, H, L = row_frame(m, row)
    f.cyl(0, H - 0.04, 0, min(W, L) / 2, 0.08, "pk_fu_red", sides=8)
    f.box(0, (H - 0.08) / 2, 0, 0.05, H - 0.08, 0.05, "pk_iron")
    f.cyl(0, 0.02, 0, min(W, L) / 2 * 0.8, 0.04, "pk_iron", sides=8)
    return True


def booth(m, row):
    """A diner booth: two padded benches back to back with the table between them (box: across, deep along z)."""
    f, W, H, L = row_frame(m, row)
    for sz in (-1, 1):
        z = sz * (L / 2 - 0.3)
        f.box(0, 0.22, z, W, 0.44, 0.5, "pk_fu_red")
        f.box(0, H / 2, sz * (L / 2 - 0.06), W, H, 0.12, "pk_fu_red")
    f.box(0, 0.74, 0, W - 0.1, 0.04, L - 1.25, "pk_steel_white")
    f.box(0, 0.37, 0, 0.08, 0.72, 0.08, "pk_iron")
    return True


def display(m, row):
    """A shop's display table: a cloth-topped table piled with stock (boxes, folded shirts, plush)."""
    rng = seed(m, row)
    f, W, H, L = row_frame(m, row, turn_long=True)
    f.box(0, H - 0.03, 0, W, 0.06, L, "pk_planks_dark")
    _legs(f, W, L, H - 0.06, 0.07, WOOD)
    z = -L / 2 + 0.15
    while z < L / 2 - 0.3:
        d = rng.uniform(0.25, 0.45)
        h = rng.uniform(0.08, 0.3)
        f.box(rng.uniform(-0.1, 0.1) * W, H + h / 2, z + d / 2, W * rng.uniform(0.5, 0.8), h, d,
              rng.choice(("pk_fu_goods", "pk_fu_shirts", "pk_fu_candy", "pk_fu_red", "pk_fu_blue")))
        z += d + 0.08
    return True


def kitchen_line(m, row):
    """A long steel kitchen counter: stations along it (a range with burners, a sink, prep boards, a fryer)."""
    rng = seed(m, row)
    f, W, H, L = row_frame(m, row, turn_long=True)
    f.box(0, (H - 0.04) / 2, 0, W - 0.04, H - 0.04, L, STEEL)
    f.box(0, H - 0.02, 0, W, 0.04, L, "pk_steel_white")
    n = max(1, int(L / 1.6))
    for k in range(n):
        z = -L / 2 + (k + 0.5) * L / n
        kind = (k * 7 + rng.randrange(3)) % 5
        if kind == 0:
            for sz in (-1, 1):
                for sx in (-1, 1):
                    f.cyl(sx * W * 0.22, H + 0.01, z + sz * 0.3, 0.12, 0.02, "pk_iron", sides=8)
            f.cyl(W * 0.22, H + 0.12, z + 0.3, 0.13, 0.2, STEEL, sides=8)
        elif kind == 1:
            f.box(0, H - 0.01, z, W * 0.6, 0.02, 0.8, "pk_rubber")
        elif kind == 2:
            f.box(0, H + 0.015, z, W * 0.5, 0.03, 0.6, "pk_planks")
        elif kind == 3:
            f.box(0, H + 0.15, z, W * 0.7, 0.3, 0.7, STEEL)
            f.box(0, H + 0.31, z, W * 0.5, 0.02, 0.5, "pk_rubber")
    return True


# ------------------------------------------------------------------------------------------------ others
def piano(m, row):
    f, W, H, L = row_frame(m, row)
    f.box(0, H / 2, 0.1, W, H, L - 0.2, WOOD)
    f.box(0, 0.72, -L / 2 + 0.14, W - 0.1, 0.06, 0.28, "pk_fu_linen")                 # the keys
    f.box(0, 0.75, -L / 2 + 0.14, W - 0.1, 0.02, 0.1, "pk_rubber")
    for sx in (-1, 1):
        f.box(sx * (W / 2 - 0.05), 0.35, -L / 2 + 0.14, 0.06, 0.7, 0.06, WOOD)
    f.box(0, 1.0, -0.12, W * 0.3, 0.25, 0.01, "pk_fu_linen")                           # sheet music
    return True


def card_table(m, row):
    """Decor only (store rules: no gambling to play): a round felt table and its chairs."""
    f, W, H, L = row_frame(m, row)
    r = min(W, L) / 2 - 0.45
    f.cyl(0, 0.74, 0, r, 0.05, "pk_fu_felt", sides=10)
    f.cyl(0, 0.37, 0, 0.06, 0.7, WOOD, sides=6)
    for k in range(4):
        a = math.pi / 2 * k + 0.4
        cx, cz = math.cos(a) * (r + 0.22), math.sin(a) * (r + 0.22)
        f.box(cx, 0.45, cz, 0.38, 0.05, 0.38, WOOD, yaw=math.degrees(a))
        _legs_at(f, cx, cz, 0.36, 0.43)
    return True


def cell(m, row):
    """Jail bars across the box (x across, a door in the middle third), a cot is placed separately."""
    f, W, H, L = row_frame(m, row)
    f.box(0, H - 0.04, 0, W, 0.08, L, "pk_iron")
    f.box(0, 0.04, 0, W, 0.08, L, "pk_iron")
    f.box(0, H * 0.5, 0, W, 0.05, L, "pk_iron")
    n = int(W / 0.14)
    for k in range(n + 1):
        f.box(-W / 2 + k * W / n, H / 2, 0, 0.03, H, 0.03, "pk_iron")
    f.box(W / 6, H * 0.45, -0.04, 0.08, 0.2, 0.06, "pk_brass")                         # the lock
    return True


def coffin(m, row):
    """A closed coffin, its lid trimmed in brass (Haunted House decoration)."""
    f, W, H, L = row_frame(m, row, turn_long=True)
    pts = [(-W * 0.32, -L / 2), (W * 0.32, -L / 2), (W / 2, L * 0.2), (W * 0.36, L / 2), (-W * 0.36, L / 2),
           (-W / 2, L * 0.2)]
    for y0, y1, mat in ((0.0, H * 0.8, WOOD), (H * 0.8, H, "pk_planks_dark")):
        f.poly([(x, y1, z) for x, z in pts], mat, inside=(0, -10, 0))
        if y0 == 0.0:
            f.poly([(x, y0 + 0.002, z) for x, z in reversed(pts)], mat, inside=(0, 10, 0))
        for k in range(6):
            (xa, za), (xb, zb) = pts[k], pts[(k + 1) % 6]
            f.poly([(xa, y0, za), (xb, y0, zb), (xb, y1, zb), (xa, y1, za)], mat, inside=(0, H / 2, 0))
    f.box(0, H + 0.005, 0, 0.06, 0.01, L * 0.5, "pk_brass")
    f.box(0, H + 0.005, -L * 0.1, W * 0.35, 0.01, 0.06, "pk_brass")
    return True


def sheeted(m, row):
    """Old furniture under a dust sheet: a lumpy loft of grey-white cloth, its hem on the floor."""
    rng = seed(m, row)
    f, W, H, L = row_frame(m, row)
    f.box(0, H * 0.45, 0, W - 0.04, H * 0.9, L - 0.04, "pk_fu_linen")
    f.box(rng.uniform(-W, W) * 0.15, H * 0.95, rng.uniform(-L, L) * 0.15, W * 0.6, H * 0.1, L * 0.6, "pk_fu_linen")
    for sx in (-1, 1):
        f.box(sx * (W / 2 - 0.02), 0.05, 0, 0.04, 0.1, L, "pk_fu_linen", yaw=rng.uniform(-2, 2))
    return True


def arcade(m, row):
    rng = seed(m, row)
    f, W, H, L = row_frame(m, row)
    body = rng.choice(("pk_steel_purple", "pk_steel_red", "pk_steel_teal", "pk_steel_yellow"))
    f.box(0, 0.45, 0, W, 0.9, L, body)
    f.box(0, 1.35, 0.15, W, 0.9, L - 0.3, body)
    f.box(0, 1.35, -L / 2 + 0.16, W - 0.12, 0.6, 0.02, "pk_fu_screen")
    f.box(0, 0.94, -L / 2 + 0.15, W - 0.06, 0.08, 0.3, "pk_rubber")                     # the control panel
    for k in range(3):
        f.cyl(-0.15 + k * 0.12, 1.0, -L / 2 + 0.12, 0.025, 0.03, "pk_steel_red", sides=6)
    f.box(0, H - 0.15, 0.0, W, 0.3, L - 0.1, _faced(f, _pic(8 + int(rng.random() * 4), 0.3 / W), body))   # the marquee
    return True


def tyres(m, row):
    f, W, H, L = row_frame(m, row)
    r = min(W, L) / 2
    n = max(1, int(H / 0.24))
    for k in range(n):
        f.cyl(0, 0.12 + k * H / n, 0, r * 0.96, H / n - 0.01, "pk_tyres", sides=10)
    return True


def workbench(m, row):
    rng = seed(m, row)
    f, W, H, L = row_frame(m, row)
    f.box(0, 0.88, 0, W, 0.06, L, "pk_planks")
    _legs(f, W, L, 0.85, 0.07, WOOD)
    f.box(0, 0.25, 0, W - 0.1, 0.03, L - 0.1, "pk_planks_dark")
    f.box(W * 0.35, 0.98, -L / 2 + 0.12, 0.2, 0.14, 0.18, "pk_iron")                 # a vice
    if H > 1.3:
        f.box(0, (H + 0.91) / 2, L / 2 - 0.02, W, H - 0.91, 0.03, "pk_planks")        # the pegboard (on the top)
        for k in range(6):
            f.box(-W / 2 + 0.2 + k * (W - 0.4) / 5, 1.4 + rng.uniform(-0.15, 0.2), L / 2 - 0.05, 0.05, 0.3, 0.03,
                  rng.choice(("pk_iron", "pk_steel_red", "pk_steel_yellow")))
    f.box(-W * 0.2, 0.96, 0, 0.5, 0.1, 0.25, "pk_steel_red")                         # a toolbox
    return True


def camera(m, row):
    f, W, H, L = row_frame(m, row)
    for k in range(3):
        a = 2 * math.pi * k / 3
        f.bar((0, H - 0.3, 0), (math.cos(a) * W * 0.4, 0.0, math.sin(a) * L * 0.4), 0.03, "pk_iron")
    f.box(0, H - 0.18, 0, 0.32, 0.26, 0.4, "pk_rubber")
    f.box(0, H - 0.18, -0.24, 0.16, 0.16, 0.1, "pk_iron")                              # the lens (faces -z)
    f.box(0, H - 0.02, 0.1, 0.4, 0.04, 0.4, "pk_fu_linen")                             # a hood cloth
    return True


def backdrop(m, row):
    f, W, H, L = row_frame(m, row)
    for sx in (-1, 1):
        f.box(sx * (W / 2 - 0.03), H / 2, 0, 0.04, H, 0.04, "pk_iron")
    f.box(0, H - 0.04, 0, W, 0.04, 0.05, "pk_iron")
    n = max(1, int(W / 2.0 + 0.5))                  # a painted landscape, mirrored panel to panel (one over 4 m blurred)
    for k in range(n):
        pw = (W - 0.1) / n
        f.box(-(W - 0.1) / 2 + (k + 0.5) * pw, (H - 0.1) / 2 + 0.05, 0, pw, H - 0.2, 0.02,
              _faced(f, _pic(5, flip=bool(k % 2)), "pk_iron"))
    return True


def barrel(m, row):
    f, W, H, L = row_frame(m, row)
    r = min(W, L) / 2
    f.cyl(0, H / 2, 0, r * 0.95, H, WOOD, sides=10)
    for y in (0.15, H - 0.15):
        f.cyl(0, y, 0, r * 0.98, 0.05, "pk_iron", sides=10, caps=(False, False))
    return True


def golf_rack(m, row):
    f, W, H, L = row_frame(m, row)
    f.box(0, 0.3, 0, W, 0.6, L, _faced(f, "pk_steel_teal", WOOD))
    n = max(3, int(W / 0.12))
    for k in range(n):
        f.box(-W / 2 + (k + 0.5) * W / n, 0.6 + (H - 0.6) / 2, 0, 0.02, H - 0.6, 0.02, "pk_iron")   # putters
        f.box(-W / 2 + (k + 0.5) * W / n, H - 0.03, -0.04, 0.03, 0.04, 0.1, "pk_rubber")
    f.box(0, 0.62, -L / 4, W * 0.6, 0.04, L / 3, "pk_fu_linen")                        # a bucket of balls (tray)
    return True


def lockers(m, row):
    f, W, H, L = row_frame(m, row)
    f.box(0, H / 2, 0, W, H, L, _faced(f, "pk_steel_teal", "pk_steel_grey"))
    n = max(1, int(W / 0.4))
    for k in range(n + 1):
        f.box(-W / 2 + k * W / n, H / 2, -L / 2 - 0.004, 0.015, H - 0.04, 0.01, "pk_rubber")
    for k in range(n):
        x = -W / 2 + (k + 0.5) * W / n
        for y in (H * 0.85, H * 0.8):
            f.box(x, y, -L / 2 - 0.004, W / n * 0.6, 0.012, 0.01, "pk_rubber")
    return True


def water_cooler(m, row):
    f, W, H, L = row_frame(m, row)
    f.box(0, 0.5, 0, W, 1.0, L, "pk_steel_white")
    f.cyl(0, 1.2, 0, min(W, L) * 0.4, 0.4, "pk_glass_dark", sides=8)
    return True


def copier(m, row):
    f, W, H, L = row_frame(m, row)
    f.box(0, H / 2, 0, W, H, L, "pk_steel_white")
    f.box(0, H + 0.0, 0, W * 0.8, 0.02, L * 0.8, "pk_rubber")
    f.box(-W / 2 - 0.0, H * 0.7, 0, 0.02, 0.05, L * 0.5, "pk_fu_linen")
    return True


# ------------------------------------------------------------------------------------------------ walls and tops
def _flat(m, row, k_choice, frame=WOOD):
    """A flat thing on a wall: a frame and its picture on the front (local -z)."""
    rng = seed(m, row)
    f, W, H, L = row_frame(m, row)
    k = rng.choice(k_choice)
    f.box(0, H / 2, 0.0, W, H, L, _faced(f, _pic(k), frame), bottom=True)
    return True


def picture(m, row):
    return _flat(m, row, PICS["landscape"] + PICS["poster"])


def portrait(m, row):
    return _flat(m, row, PICS["portrait"], "pk_brass")


def poster_(m, row):
    return _flat(m, row, PICS["poster"], "pk_fu_linen")


def clock(m, row):
    return _flat(m, row, PICS["clock"], "pk_rubber")


def mirror(m, row):
    return _flat(m, row, PICS["mirror"], "pk_brass")


def notice(m, row):
    return _flat(m, row, PICS["notice"], WOOD)


def menu(m, row):
    return _flat(m, row, PICS["menu"], WOOD)


def tv(m, row):
    f, W, H, L = row_frame(m, row)
    f.box(0, H / 2, 0, W, H, L, _faced(f, "pk_fu_screen", "pk_rubber"))
    return True


def register(m, row):
    f, W, H, L = row_frame(m, row)
    f.box(0, H * 0.3, 0, W, H * 0.6, L, "pk_steel_grey")
    f.box(0, H * 0.8, L * 0.2, W * 0.7, H * 0.4, L * 0.3, _faced(f, "pk_fu_screen", "pk_steel_grey"), yaw=0)
    f.box(0, H * 0.62, -L * 0.15, W * 0.8, 0.03, L * 0.4, "pk_rubber")
    return True


def jars(m, row):
    rng = seed(m, row)
    f, W, H, L = row_frame(m, row)
    n = max(1, int(W / 0.22))
    for k in range(n):
        x = -W / 2 + (k + 0.5) * W / n
        f.cyl(x, H * 0.4, 0, min(0.09, W / n / 2 - 0.01), H * 0.8, "pk_fu_candy", sides=8)
        f.cyl(x, H * 0.85, 0, min(0.07, W / n / 2 - 0.02), H * 0.1 + 0.02,
              rng.choice(("pk_steel_red", "pk_steel_teal", "pk_steel_yellow")), sides=8)
    return True


def bottles(m, row):
    f, W, H, L = row_frame(m, row)
    f.box(0, H / 2, 0, W, H, L, "pk_fu_drinks")
    return True


def lamp(m, row):
    f, W, H, L = row_frame(m, row)
    f.cyl(0, 0.03, 0, 0.08, 0.06, "pk_brass")
    f.box(0, (0.06 + H - 0.2) / 2, 0, 0.03, H - 0.26, 0.03, "pk_brass")              # (base top to inside the shade)
    f.cyl(0, H - 0.12, 0, min(W, L) / 2, 0.24, "pk_fu_linen", sides=8)
    return True


# ------------------------------------------------------------------------------------------------ (agent G) theater,
# backlot, splash, east: kept cheap (the busiest web view is near the triangle budget): plain boxes, few cylinders.
def seat_row(m, row):
    """A row of theatre seats: one long cushion and back, iron standards (arms) between the seats."""
    f, W, H, L = row_frame(m, row)
    n = max(1, int(W / 0.55))
    f.box(0, 0.42, -0.04, W - 0.06, 0.08, L - 0.2, "pk_fu_red")
    f.box(0, (H + 0.45) / 2, L / 2 - 0.08, W - 0.06, H - 0.45, 0.08, "pk_fu_red")
    for k in range(n + 1):
        f.box(-W / 2 + 0.025 + k * (W - 0.05) / n, 0.33, 0.0, 0.05, 0.66, L - 0.1, "pk_iron")
    return True


def curtain(m, row):
    """A stage curtain: heavy red folds (alternate shallow boxes) hanging from a pelmet."""
    f, W, H, L = row_frame(m, row)
    n = max(2, int(W / 0.6))
    for k in range(n):
        x = -W / 2 + (k + 0.5) * W / n
        fh = H - (0.2 if k % 2 else 0.22)           # (tops inside the pelmet, not one coplanar sheet)
        f.box(x, fh / 2, (0.06 if k % 2 else -0.04), W / n + 0.02, fh, L - 0.12, "pk_fu_red")
    f.box(0, H - 0.15, 0, W, 0.3, L, "pk_planks_dark", bottom=True)                   # the pelmet
    return True


def vanity(m, row):
    """A dressing-room table: a counter, a mirror with a bulb strip over it, a stool's worth of clutter."""
    rng = seed(m, row)
    f, W, H, L = row_frame(m, row)
    f.box(0, 0.74, 0, W, 0.04, L, "pk_planks")
    for sx in (-1, 1):
        f.box(sx * (W / 2 - 0.2), 0.36, 0, 0.36, 0.72, L - 0.06, WOOD)                    # drawer pedestals
    f.box(0, 1.16, L / 2 - 0.03, W * 0.8, 0.8, 0.03, _faced(f, _pic(15), "pk_brass"))   # the mirror (on the top)
    f.box(0, 1.595, L / 2 - 0.06, W * 0.8, 0.07, 0.07, "pk_steel_white")              # its bulb strip
    for k in range(3):
        f.box(rng.uniform(-W * 0.35, W * 0.35), 0.8, rng.uniform(-L * 0.2, L * 0.1), 0.08, 0.1, 0.08,
              rng.choice(("pk_brass", "pk_steel_red", "pk_fu_linen")))
    return True


def console(m, row):
    """A control desk: a sloped panel of switches, two monitors on a shelf behind it."""
    f, W, H, L = row_frame(m, row)
    f.box(0, 0.4, 0.05, W, 0.8, L - 0.1, _faced(f, "pk_steel_grey", "pk_steel_grey"))
    f.box(0, 0.86, -0.02, W - 0.04, 0.12, L - 0.2, "pk_rubber")                        # the switch deck
    for k in range(max(2, int(W / 0.5))):
        f.box(-W / 2 + 0.25 + k * 0.5, 0.94, -L * 0.15, 0.3, 0.04, 0.12,
              ("pk_steel_red", "pk_steel_yellow", "pk_steel_teal")[k % 3])            # rows of switches
    if H > 1.2:
        for sx in (-0.25, 0.25):
            f.box(sx * W, 1.12, L / 2 - 0.2, min(0.55, W * 0.4), 0.38, 0.06,
                  _faced(f, "pk_fu_screen", "pk_rubber"))                             # monitors
    return True


def pallet_rack(m, row):
    """Warehouse racking: orange-red uprights, three beam levels, crates and cartons on each."""
    rng = seed(m, row)
    f, W, H, L = row_frame(m, row)
    bays = max(1, int(W / 2.4))
    for k in range(bays + 1):
        x = -W / 2 + 0.04 + k * (W - 0.08) / bays
        for sz in (-1, 1):
            f.box(x, H / 2, sz * (L / 2 - 0.04), 0.07, H, 0.07, "pk_steel_red")
    levels = (0.1, H * 0.36, H * 0.7)
    for y in levels + (H - 0.04,):                  # (closed underneath: seen from below; the top deck caps it)
        f.box(0, y, 0, W, 0.06, L - 0.04, "pk_steel_grey", bottom=True)
    for y in levels:
        for k in range(bays):
            x = -W / 2 + (k + 0.5) * W / bays
            bw = W / bays - 0.3
            h = min(H * 0.3 - 0.1, rng.uniform(0.5, 0.9))
            f.box(x, y + 0.03 + h / 2, 0, bw, h, L - 0.2, rng.choice(("pk_crate", "pk_fu_goods", "pk_crate")))
    return True


def crates(m, row):
    """Stacked supply crates: wooden crates under a couple of olive ammo boxes."""
    rng = seed(m, row)
    f, W, H, L = row_frame(m, row)
    lower = min(H, 0.7)
    f.box(0, lower / 2, 0, W, lower, L, "pk_crate")
    if H > lower + 0.1:
        n = 2 if W > 0.9 else 1
        for k in range(n):
            x = (-W / 4 + k * W / 2) if n == 2 else 0.0
            f.box(x + rng.uniform(-0.03, 0.03), lower + (H - lower) / 2, 0, W / n - 0.08, H - lower, L - 0.15,
                  "pk_fu_olive")
    return True


def sandbags(m, row):
    """A sandbag barricade: staggered courses of bags."""
    f, W, H, L = row_frame(m, row)
    courses = max(2, int(H / 0.25))
    for c in range(courses):
        n = max(2, int(W / 0.6))
        off = 0.15 if c % 2 else -0.15
        f.box(off * 0.3, (c + 0.5) * H / courses, 0, W - 0.08, H / courses - 0.02, L - 0.05 * c, "pk_fu_sack")
        for k in range(1, n):
            f.box(-W / 2 + k * W / n + off, (c + 0.5) * H / courses, -L / 2 + 0.02 + 0.025 * c, 0.03,
                  H / courses - 0.04, 0.02, "pk_rubber")                               # the seams between bags
    return True


def bench(m, row):
    """A plain locker-room / waiting bench: a slatted top on two steel legs."""
    f, W, H, L = row_frame(m, row)
    f.box(0, H - 0.03, 0, W, 0.05, L, "pk_planks")
    for sx in (-1, 1):
        f.box(sx * (W / 2 - 0.2), (H - 0.05) / 2, 0, 0.05, H - 0.05, L - 0.06, "pk_iron")
    return True


def exam_bed(m, row):
    """A treatment couch: a padded green top on a white steel base, a paper roll over its head."""
    f, W, H, L = row_frame(m, row)
    f.box(0, 0.3, 0, W - 0.2, 0.6, L - 0.4, "pk_steel_white")
    f.box(0, 0.66, 0, W, 0.12, L, "pk_fu_green")
    f.box(0, 0.73, L / 4, W - 0.1, 0.02, L / 2, "pk_fu_linen")
    return True


def aid_sign(m, row):
    """The first aid sign: a white cross on green (never red)."""
    f, W, H, L = row_frame(m, row)
    f.box(0, H / 2, 0, W, H, L, "pk_steel_teal")
    s = min(W, H) * 0.7
    f.box(0, H / 2, -L / 2 - 0.005, s * 0.3, s, 0.01, "pk_steel_white")
    f.box(0, H / 2, -L / 2 - 0.006, s, s * 0.3, 0.01, "pk_steel_white")
    return True


def targets(m, row):
    """A shooting-gallery target wall: a dark back board, two rails of tin ducks, a row of round targets."""
    f, W, H, L = row_frame(m, row)
    f.box(0, H / 2, L / 2 - 0.05, W, H, 0.1, "pk_planks_dark")
    for y, mat in ((0.7, "pk_steel_yellow"), (1.3, "pk_steel_teal")):
        f.box(0, y, 0, W - 0.1, 0.06, L - 0.12, "pk_iron")                               # the rail
        n = max(3, int(W / 0.7))
        for k in range(n):
            f.box(-W / 2 + (k + 0.5) * W / n, y + 0.17, -0.05, 0.22, 0.28, 0.04, mat)    # tin ducks
    n = max(3, int(W / 1.4))
    for k in range(n):
        f.cyl(-W / 2 + (k + 0.5) * W / n, 1.85, L / 2 - 0.12, 0.2, 0.04, "pk_steel_red", axis="z", sides=8)
    return True


def gallery_guns(m, row):
    """Toy rifles chained along the gallery counter (decor, chunky and plainly toys)."""
    f, W, H, L = row_frame(m, row)
    n = max(2, int(W / 1.6))
    for k in range(n):
        x = -W / 2 + (k + 0.5) * W / n
        f.box(x, 0.05, 0, 0.07, 0.07, L * 0.9, "pk_steel_teal")
        f.box(x, 0.05, L * 0.35, 0.08, 0.1, 0.25, "pk_planks")
    return True


# ------------------------------------------------------------------------------------------------ (touch-up 2026-12-19)
# the hotel lobby: reception, fountain, columns, chandeliers and the rest
def _sign(f, key, W, H, L, edge=WOOD):
    import park_shops as S
    key = S.set_sign(key)
    cell, rect = S.SHEETS.regions[key]
    bw, bh = S.SIGN_SIZE[key]
    k = min(W / bw, H / bh)
    f.box(0, H / 2, 0, bw * k, bh * k, L, _faced(f, (cell, uv_fit(rect)), edge), bottom=True)
    return True


def sign_reception(m, row):
    f, W, H, L = row_frame(m, row)
    return _sign(f, "hotel_reception", W, H, L)


def banner(m, row):
    f, W, H, L = row_frame(m, row)
    return _sign(f, "hotel_welcome", W, H, L, edge="pk_fu_red")


def cubbies(m, row):
    f, W, H, L = row_frame(m, row)
    f.box(0, H / 2, 0, W, H, L, _faced(f, "pk_fu_cubby", WOOD), bottom=True)
    return True


def bell(m, row):
    f, W, H, L = row_frame(m, row)
    f.cyl(0, 0.01, 0, W / 2, 0.02, WOOD, sides=8)
    f.cyl(0, 0.02 + (H - 0.04) / 2, 0, W * 0.4, H - 0.04, "pk_brass", sides=8)
    f.cyl(0, H - 0.01, 0, 0.015, 0.02, "pk_brass", sides=6)
    return True


def stanchions(m, row):
    """A rope queue: brass posts on round feet every metre or so, red ropes between them."""
    f, W, H, L = row_frame(m, row)
    n = max(2, int(round(W / 0.9)) + 1)
    xs = [-W / 2 + 0.06 + (W - 0.12) * k / (n - 1) for k in range(n)]
    for x in xs:
        f.cyl(x, 0.015, 0, 0.06, 0.03, "pk_brass", sides=8)
        f.cyl(x, 0.03 + (H - 0.06) / 2, 0, 0.025, H - 0.06, "pk_brass", sides=6)
        f.cyl(x, H - 0.03, 0, 0.04, 0.06, "pk_brass", sides=6)
    for a, b in zip(xs, xs[1:]):
        f.box((a + b) / 2, H - 0.12, 0, b - a - 0.08, 0.035, 0.035, "pk_fu_red", bottom=True)
    return True


def bell_stand(m, row):
    """The bellhop's podium: a panelled wood stand, a brass top, the bell on it."""
    f, W, H, L = row_frame(m, row)
    f.box(0, (H - 0.05) / 2, 0.02, W * 0.85, H - 0.05, L * 0.85, WOOD)
    f.box(0, H - 0.04, 0, W, 0.04, L, "pk_brass")
    f.box(0, 0.04, 0.02, W * 0.95, 0.08, L * 0.95, "pk_planks_dark")
    return True


def brochures(m, row):
    """A brochure rack: a wood frame, tiers of folded leaflets on its front."""
    f, W, H, L = row_frame(m, row)
    f.box(0, H / 2, L * 0.25, W, H, L * 0.5, WOOD)
    for k in range(4):
        y = 0.45 + k * 0.26
        f.box(0, y + 0.1, -L * 0.15, W - 0.08, 0.2, L * 0.3, _faced(f, "pk_fu_goods", WOOD), bottom=True)
    return True


def coat_stand(m, row):
    rng = seed(m, row)
    f, W, H, L = row_frame(m, row)
    f.cyl(0, 0.03, 0, 0.18, 0.06, WOOD, sides=8)
    f.cyl(0, (H + 0.06) / 2, 0, 0.03, H - 0.06, WOOD, sides=6)
    for k in range(4):
        a = math.pi / 2 * k + 0.4
        f.box(math.cos(a) * 0.1, H - 0.12, math.sin(a) * 0.1, 0.16, 0.03, 0.03, "pk_brass", yaw=-math.degrees(a))
    for k, col in enumerate(rng.sample(["pk_fu_red", "pk_fu_blue", "pk_fu_green", WOOD], 2)):
        a = math.pi * k + 0.4
        f.box(math.cos(a) * 0.12, H - 0.62, math.sin(a) * 0.12, 0.32, 0.95, 0.12, col, yaw=-math.degrees(a))
    return True


def fountain_rim(m, row):
    """One of the dry fountain's 8 rim stones: cut stone sides, a coping top."""
    f, W, H, L = row_frame(m, row)
    f.box(0, (H - 0.08) / 2, 0, W, H - 0.08, L, "pk_t_cutstone", bottom=False)
    f.box(0, H - 0.04, 0, W, 0.08, L, "pk_coping", bottom=True)
    return True


def fountain_basin(m, row):
    f, W, H, L = row_frame(m, row)
    f.cyl(0, H / 2, 0, W / 2 / math.cos(math.pi / 8), H, "pk_pool", sides=8)
    return True


def fountain_stem(m, row):
    f, W, H, L = row_frame(m, row)
    f.cyl(0, 0.1, 0, W / 2, 0.2, "pk_t_cutstone", sides=8)
    f.cyl(0, 0.2 + (H - 0.2) / 2, 0, W * 0.38, H - 0.2, "pk_t_cutstone", sides=8, caps=(False, False))
    return True


def fountain_bowl(m, row):
    f, W, H, L = row_frame(m, row)
    f.cyl(0, H * 0.25, 0, W * 0.3, H * 0.5, "pk_t_cutstone", sides=8, caps=(True, False))
    f.cyl(0, H * 0.75, 0, W / 2, H * 0.5, "pk_coping", sides=8)
    return True


def fountain_top(m, row):
    f, W, H, L = row_frame(m, row)
    f.cyl(0, H * 0.3, 0, W * 0.35, H * 0.6, "pk_t_cutstone", sides=8, caps=(False, False))
    f.cyl(0, H * 0.7, 0, W / 2, H * 0.12, "pk_coping", sides=8)
    f.cyl(0, H * 0.88, 0, W * 0.22, H * 0.24, "pk_t_cutstone", sides=8, caps=(False, True))
    return True


def column(m, row):
    """A lobby column: the hall's wainscot and stripes on a square shaft, a moulded foot and head."""
    f, W, H, L = row_frame(m, row)
    f.box(0, 0.08, 0, W, 0.16, L, WOOD, bottom=False)
    f.box(0, 0.16 + (H - 0.38) / 2, 0, W - 0.08, H - 0.38, L - 0.08, "pk_t_w_hotel", top=False)
    f.box(0, H - 0.11, 0, W, 0.22, L, "pk_coping", top=False, bottom=True)
    return True


def planter(m, row):
    """A square planter round a column's foot: dark wood sides, soil, low shrubs."""
    rng = seed(m, row)
    f, W, H, L = row_frame(m, row)
    f.box(0, 0.25, 0, W, 0.5, L, WOOD, bottom=False, top=False)
    f.box(0, 0.46, 0, W - 0.02, 0.08, L - 0.02, "pk_soil")
    for k in range(4):
        a = math.pi / 2 * k + math.pi / 4
        lh = (H - 0.5) * (0.75 + 0.08 * k)
        f.box(math.cos(a) * 0.38, 0.45 + lh / 2, math.sin(a) * 0.38, 0.28, lh, 0.28, "pk_hedge",
              yaw=45.0 + rng.uniform(-10, 10))
    return True


def chandelier(m, row):
    """A brass chandelier hung from the ceiling: a rod, a body, a ring of arms with shaded bulbs (looks only)."""
    f, W, H, L = row_frame(m, row)
    f.cyl(0, H - 0.02, 0, 0.1, 0.04, "pk_brass", sides=6)
    f.box(0, H - 0.25, 0, 0.03, 0.46, 0.03, "pk_brass")
    f.cyl(0, 0.3, 0, 0.14, 0.26, "pk_brass", sides=8)
    f.cyl(0, 0.25, 0, W / 2 - 0.1, 0.03, "pk_brass", sides=8, caps=(True, True))
    for k in range(6):
        a = 2 * math.pi * k / 6
        x, z = math.cos(a) * (W / 2 - 0.1), math.sin(a) * (W / 2 - 0.1)
        f.cyl(x, 0.33, z, 0.07, 0.14, "pk_fu_linen", sides=6)
    f.cyl(0, 0.08, 0, 0.05, 0.16, "pk_brass", sides=6)
    return True


def lift_doors(m, row):
    """Lift doors (fake: no lifts in the game): a brass frame, two steel leaves, the floor dial over them."""
    f, W, H, L = row_frame(m, row)
    f.box(0, H / 2, L / 4, W, H, L / 2, "pk_brass", bottom=False)
    lw = (W - 0.24) / 2 - 0.01
    for sx in (-1, 1):
        f.box(sx * (lw / 2 + 0.01), (H - 0.42) / 2, -L / 4, lw, H - 0.42, L / 2, "pk_steel_grey", bottom=False)
    f.box(0, H - 0.2, -L / 4, 0.5, 0.18, L / 2, _faced(f, _pic(12), "pk_brass"))
    return True


STYLES = {
    "fu_bed": bed, "fu_cot": lambda m, r: bed(m, r, cot=True), "fu_nightstand": nightstand, "fu_tv_dresser": tv_dresser,
    "fu_wardrobe": wardrobe, "fu_armchair": armchair, "fu_sofa": sofa, "fu_low_table": low_table, "fu_desk": desk,
    "fu_chair": chair, "fu_filing": filing, "fu_bookcase": bookcase, "fu_plant": plant, "fu_rug": rug,
    "fu_fireplace": fireplace, "fu_tall_clock": tall_clock, "fu_luggage": luggage,
    "fu_shelf": shelf, "fu_gondola": gondola, "fu_counter": counter, "fu_glass_case": glass_case, "fu_cooler": cooler,
    "fu_candy": candy, "fu_rack": rack, "fu_plush": plush, "fu_ticket_window": ticket_window,
    "fu_table_set": table_set, "fu_stove": stove, "fu_prep": prep, "fu_fridge": fridge, "fu_bar": bar,
    "fu_backbar": backbar, "fu_display": display, "fu_kitchen_line": kitchen_line, "fu_stool": stool, "fu_booth": booth,
    "fu_piano": piano, "fu_card_table": card_table, "fu_cell": cell, "fu_coffin": coffin, "fu_sheeted": sheeted,
    "fu_arcade": arcade, "fu_tyres": tyres, "fu_workbench": workbench, "fu_camera": camera, "fu_backdrop": backdrop,
    "fu_barrel": barrel, "fu_golf_rack": golf_rack, "fu_lockers": lockers, "fu_water_cooler": water_cooler,
    "fu_copier": copier,
    "fu_seat_row": seat_row, "fu_curtain": curtain, "fu_vanity": vanity, "fu_console": console,
    "fu_pallet_rack": pallet_rack, "fu_crates": crates, "fu_sandbags": sandbags, "fu_bench": bench,
    "fu_exam_bed": exam_bed, "fu_aid_sign": aid_sign, "fu_targets": targets, "fu_gallery_guns": gallery_guns,
    "fu_picture": picture, "fu_portrait": portrait, "fu_poster": poster_, "fu_clock": clock, "fu_mirror": mirror,
    "fu_notice": notice, "fu_menu": menu, "fu_tv": tv, "fu_register": register, "fu_jars": jars,
    "fu_bottles": bottles, "fu_lamp": lamp,
    "fu_sign_reception": sign_reception, "fu_banner": banner, "fu_cubbies": cubbies, "fu_bell": bell,
    "fu_stanchions": stanchions, "fu_bell_stand": bell_stand, "fu_brochures": brochures, "fu_coat_stand": coat_stand,
    "fu_fountain_rim": fountain_rim, "fu_fountain_basin": fountain_basin, "fu_fountain_stem": fountain_stem,
    "fu_fountain_bowl": fountain_bowl, "fu_fountain_top": fountain_top, "fu_column": column, "fu_planter": planter,
    "fu_chandelier": chandelier, "fu_lift_doors": lift_doors, "fu_runner": rug,
}


def _one_light(fn):
    """Each piece of furniture is one small item for the light bake (bake_light: one sample at its middle, not a
    sample per corner: the hotel's thousands of pieces baked for an hour otherwise)."""
    def draw(m, row):
        m.b.group = ("fu", id(row))
        try:
            return fn(m, row)
        finally:
            m.b.group = None
    return draw


STYLES = {k: _one_light(v) for k, v in STYLES.items()}
