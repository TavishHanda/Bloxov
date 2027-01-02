"""The park's shops, kiosks, carts, booth awnings and counters, everywhere in the map (art step 2, set-pieces): one look
for every row of kind shop, shop_roof, kiosk, kiosk_roof, cart, cart_awning, awning and counter, in every model
(make_park.py imports this before a model's own zone script, which may still override a kind).

Every shop and stand gets a name and a trade (food, a shop window, shut behind its roller shutter, Frontier Street's
boards), picked from its model and group number so the streets don't repeat; its sign is painted onto the park's
sign sheets (Riptide's way: the letters on a decal sheet, the sheet a few cells of the park atlas, pk_signs_<n>).
The sheets hold every sign of every model, planned from all the models' rows at import (so building one model never
moves another model's signs). Set-piece signs (the gate's name, the hotel's roof sign...) are listed in SET_SIGNS.

Nothing a person can walk into stands out of a gray box: openings are drawn sunk 20 cm into the box (reveals and a
back panel inside the collision), signs and trims are 3-5 cm proud, awnings and valances hang above 2.3 m.
Store rules: no prices, no money text, no odds; game booths are decoration (names only), no real brands.
"""
import math
import os
import random
import json

import make_building as mb
import park_kit as K
from make_building import Canvas, uv_fit, rot, norm, cross, dot, v_add, v_sub, v_scale

ROOT = mb.ROOT
BUILD_DIR = os.path.join(ROOT, "art_source", "buildings")
MINE = ("shop", "shop_roof", "kiosk", "kiosk_roof", "cart", "cart_awning", "awning", "counter")

# ------------------------------------------------------------------------------------------------ names
FOOD = ["POPCORN", "ICE CREAM", "HOT DOGS", "PRETZELS", "CHURROS", "DONUTS", "LEMONADE", "SODA POP", "COTTON CANDY",
        "FUNNEL CAKE", "CORN DOGS", "SNO CONES", "PIZZA", "BURGERS", "TACOS", "WAFFLES", "COFFEE", "NOODLES", "FRIES",
        "CANDY APPLES", "KETTLE CORN", "SMOOTHIES", "PEANUTS", "FUDGE"]
RETAIL = ["GIFTS", "SOUVENIRS", "TOYS", "T-SHIRTS", "HATS", "PHOTOS", "BALLOONS", "SUNGLASSES", "POSTCARDS", "PLUSH",
          "SWEETS", "KITES", "MAGIC SHOP", "SHELLS", "MAPS", "CAMERAS"]
WEST = ["GENERAL STORE", "TRADING POST", "BLACKSMITH", "BARBER", "ASSAY OFFICE", "OUTFITTERS", "TELEGRAPH",
        "LAND OFFICE", "LIVERY", "BAKERY", "DRY GOODS", "SWEETS", "MERCANTILE", "SADDLERY", "POST OFFICE"]
GAMES = ["RING TOSS", "HOOPS", "DUCK POND", "BALL TOSS", "MILK BOTTLES", "STRONGMAN", "SKEE BALL", "BUCKETS"]
CARTS = ["POPCORN", "ICE CREAM", "PRETZELS", "HOT DOGS", "LEMONADE", "CHURROS", "PEANUTS", "BALLOONS",
         "COTTON CANDY", "SNO CONES"]
TOPPER = {"POPCORN": "tub", "KETTLE CORN": "tub", "ICE CREAM": "cone", "SNO CONES": "cone", "LEMONADE": "cup",
          "SODA POP": "cup", "SMOOTHIES": "cup", "COFFEE": "cup", "HOT DOGS": "hotdog", "CORN DOGS": "hotdog",
          "DONUTS": "donut", "BALLOONS": "balloons", "COTTON CANDY": "cone", "TICKETS": "pyramid", "MAPS": "pyramid",
          "PRETZELS": "donut"}

# sign colours: (board, letters, frame) as hex, faded paint
SIGN_COL = {
    "red": ("844236", "c7b88f", "4a2820"), "yellow": ("a8843c", "3b2a1a", "5c4320"), "teal": ("3c6f6b", "c7b88f", "213e3b"),
    "cream": ("ada284", "6e3227", "5a4a38"), "purple": ("5c4a72", "cfbd86", "2e2440"), "wood": ("5c4834", "cdb68a", "2e2218"),
    "green": ("4d6842", "c7b88f", "29381f"), "blue": ("4b6280", "c7b88f", "26323f"), "black": ("2f2f31", "c19c4a", "171718"),
    "white": ("b3ad9d", "3c3a36", "6a665c"),
}
PAINT_SIGN = {"red": "red", "yellow": "yellow", "teal": "teal", "purple": "purple", "wood": "wood", "wall": "cream",
              "steel": "blue", "concrete": "white", "metal": "white", "car_a": "red", "car_b": "blue"}


def _h(*parts):
    return random.Random("|".join(str(p) for p in parts))


# ------------------------------------------------------------------------------------------------ the sign sheets
class Sheets:
    """Signs packed into 64 x 64 px cells of the park atlas (pk_signs_0, 1, ...), in rows (a shelf packer)."""

    def __init__(self):
        self.specs = {}          # key -> (painter(c, x, y), w, h)
        self.late = []           # keys placed after the rest, in this order (LATE_SIGNS)
        self.regions = {}        # key -> (cell name, (u0, v0, u1, v1))

    def add(self, key, w, h, painter):
        if key not in self.specs:
            self.specs[key] = (painter, w, h)
        return key

    def pack(self):
        """First fit by height then width: rows of one height across 64 px cells."""
        cells, rows = [], []          # rows: [cell index, y, height, x used]
        free_y = []                   # per cell: the first free row's y
        order = sorted((k for k in self.specs if k not in self.late),
                       key=lambda k: (-self.specs[k][2], -self.specs[k][1], str(k))) + self.late
        for key in order:
            painter, w, h = self.specs[key]
            fits = [r for r in rows if r[2] >= h and r[2] - h <= 2 and r[3] + w <= 64]
            row = min(fits, key=lambda r: 64 - r[3] - w) if fits else None      # (best fit)
            if row is None:
                ci = next((i for i, y in enumerate(free_y) if y + h <= 64), None)
                if ci is None:
                    cells.append([])
                    free_y.append(0)
                    ci = len(cells) - 1
                row = [ci, free_y[ci], h, 0]
                free_y[ci] += h + 1
                rows.append(row)
            x, y = row[3], row[1]
            cells[row[0]].append((key, x, y, w, h))
            self.regions[key] = ("pk_signs_%d" % row[0],
                                 ((x + 0.02) / 64, (y + 0.02) / 64, (x + w - 0.02) / 64, (y + h - 0.02) / 64))
            row[3] += w + 1
        for i, placed in enumerate(cells):
            def paint(rng, placed=placed):
                c = Canvas(64, 64, K.C("3a3836"))
                for key, px, py, w, h in placed:
                    self.specs[key][0](c, px, py, w, h)
                return c
            name = "pk_signs_%d" % i
            K.KIT[name] = paint
            path = os.path.join(ROOT, K.KIT_DIR, name + ".png")   # (planned here: painted again every run)
            rows = mb.styled(paint(random.Random(name)), random.Random(name))
            mb.write_png(path, len(rows[0]), len(rows), rows)


SHEETS = Sheets()


SIGN_SIZE = {}     # key -> (board width, board height) in metres


def text_sign(text, style, bw, bh, worn=0.03):
    """A painted board: `text` (lines split by "|") centred in the park's pixel font (one texel a font pixel,
    square), a frame. The board is bh high and as wide as its letters need (shrunk to fit bw). Returns its key;
    SIGN_SIZE[key] is the board's size."""
    text = text.upper()
    lines = text.split("|")
    tw = max(Canvas.text_width(t, 1) for t in lines)
    if tw + 6 > 64 and len(lines) == 1 and " " in text:     # (too long for a sheet row: two lines)
        sp = min((i for i, ch in enumerate(text) if ch == " "), key=lambda i: abs(i - len(text) / 2))
        lines = [text[:sp], text[sp + 1:]]
        tw = max(Canvas.text_width(t, 1) for t in lines)
    wpx = tw + 6
    hpx = 6 * len(lines) + 3
    assert wpx <= 64, text
    px = min(bh / hpx, bw / wpx)
    s = 1
    bg, fg, fr = SIGN_COL[style]

    def paint(c, x, y, w, h):
        rng = _h(text, style, w, h)
        c.rect(x, y, x + w, y + h, K.C(bg))
        for k in range(w * h // 6):
            c.put(x + rng.randrange(w), y + rng.randrange(h), K.shade(bg, rng.choice((0.9, 0.94, 1.05))))
        c.frame(x, y, x + w, y + h, K.C(fr))
        for i, t in enumerate(lines):
            tx = x + (w - Canvas.text_width(t, s)) // 2
            c.text(tx, y + h - 2 - 6 * (i + 1) + 1, t, K.C(fg), s)
        board = K.C(bg)
        for k in range(int(w * h * worn)):         # chipped board (round the letters, never through them)
            px, py = x + 1 + rng.randrange(w - 2), y + 1 + rng.randrange(h - 2)
            if c.px[py][px] == board:
                c.put(px, py, K.shade(bg, 0.8))
        for k in range(w // 4):                    # grime running down from the top edge
            px = x + rng.randrange(w)
            for d in range(rng.randrange(1, 3)):
                if c.px[y + h - 2 - d][px] == board:
                    c.put(px, y + h - 2 - d, K.shade(bg, 0.78))
    key = SHEETS.add(("text", text, style, wpx, hpx), wpx, hpx, paint)
    SIGN_SIZE[key] = (wpx * px, hpx * px)
    return key


def menu_board(style="black"):
    """A chalk menu board: a title bar and rows of chalk scribbles (no prices, no words to read)."""
    bg, fg, fr = SIGN_COL[style]

    def paint(c, x, y, w, h):
        rng = _h("menu", style)
        c.rect(x, y, x + w, y + h, K.C("2c312c"))
        c.frame(x, y, x + w, y + h, K.C("5c4834"))
        c.rect(x + 2, y + h - 5, x + w - 2, y + h - 2, K.C(bg))
        for row in range(6):
            yy = y + h - 8 - row * 3
            if yy < y + 2:
                break
            n = rng.randrange(w // 2, w - 6)
            for xx in range(x + 3, x + 3 + n):
                if rng.random() < 0.8:
                    c.put(xx, yy, K.C("9a9a8c"))
            c.put(x + w - 4, yy, K.C("b0a070"))
    return SHEETS.add(("menu", style), 14, 22, paint)


def poster(kind):
    """A faded ride poster: a coloured ground, a big simple shape (a wheel, a coaster hill, a star), a border."""
    def paint(c, x, y, w, h):
        rng = _h("poster", kind)
        base = {"wheel": "4b6280", "coaster": "844236", "star": "5c4a72", "balloon": "3c6f6b"}[kind]
        c.rect(x, y, x + w, y + h, K.C(base))
        c.frame(x, y, x + w, y + h, K.C("b3ad9d"))
        cx, cy = x + w // 2, y + h // 2 + 1
        ink = K.C("c7b88f")
        if kind == "wheel":
            for a in range(24):
                t = 2 * math.pi * a / 24
                c.put(round(cx + 4 * math.cos(t)), round(cy + 4 * math.sin(t)), ink)
            for a in range(8):
                t = 2 * math.pi * a / 8
                for r in range(4):
                    c.put(round(cx + r * math.cos(t)), round(cy + r * math.sin(t)), ink)
        elif kind == "coaster":
            for xx in range(x + 1, x + w - 1):
                yy = round(cy - 2 + 4 * math.sin((xx - x) / w * 2 * math.pi))
                c.put(xx, yy, ink)
                c.put(xx, yy - 1, K.C("a8843c"))
        elif kind == "star":
            for d in range(-4, 5):
                c.put(cx + d, cy, ink)
                c.put(cx, cy + d, ink)
                if abs(d) < 3:
                    c.put(cx + d, cy + d, ink)
                    c.put(cx + d, cy - d, ink)
        else:
            c.rect(cx - 2, cy - 1, cx + 3, cy + 4, K.C("a8843c"))
            for d in range(6):
                c.put(cx, cy - 2 - d, ink)
        for k in range(w * h // 8):
            c.put(x + rng.randrange(w), y + rng.randrange(h), K.shade(base, 0.82))
    return SHEETS.add(("poster", kind), 12, 17, paint)


def door_panel(kind):
    """Door leaves (a 1 x 2.2 m door at 16 px/m): "glass" a shop door with a glazed top, "plank" a ledged board door,
    "steel" a staff door."""
    def paint(c, x, y, w, h):
        rng = _h("door", kind)
        base = {"glass": "4f5f56", "plank": "5c4834", "steel": "6b6e6c"}[kind]
        c.rect(x, y, x + w, y + h, K.C(base))
        c.frame(x, y, x + w, y + h, K.shade(base, 0.7))
        if kind == "glass":
            c.rect(x + 2, y + 13, x + w - 2, y + h - 2, K.C("2f3a3d"))
            c.rect(x + 2, y + 3, x + w - 2, y + 11, K.shade(base, 0.85))
            c.rect(x + w - 4, y + 15, x + w - 2, y + 17, K.C("a8843c"))   # the handle
            for k in range(6):
                c.put(x + 3 + k, y + h - 4 - k, K.C("56676a"))           # a glint
        elif kind == "plank":
            for xx in range(x + 3, x + w, 3):
                for yy in range(y, y + h):
                    c.put(xx, yy, K.shade(base, 0.8))
            for yy in (y + 4, y + h - 6):
                c.rect(x + 1, yy, x + w - 1, yy + 2, K.shade(base, 1.12))
            c.rect(x + w - 4, y + 15, x + w - 3, y + 17, K.C("3e4043"))
        else:
            c.rect(x + 3, y + h - 12, x + w - 3, y + h - 4, K.shade(base, 0.85))
            c.rect(x + w - 4, y + 15, x + w - 2, y + 16, K.C("3e4043"))
        for k in range(w * h // 10):
            c.put(x + rng.randrange(w), y + rng.randrange(max(1, h // 3)), K.shade(base, 0.82))
    return SHEETS.add(("door", kind), 16, 35, paint)


# Set-piece signs (zone scripts draw them by key; their sizes are planned here so every model's sheet agrees):
# key -> (text, style, board width, board height)
SET_SIGNS = {
    "gate_name": ("WONDERLAND|PARK", "cream", 8.0, 2.4),
    "gate_welcome": ("WELCOME", "red", 4.0, 0.6),
    "gate_tickets": ("TICKETS", "teal", 2.4, 0.45),
    "gate_gifts": ("GIFT SHOP", "red", 4.6, 0.7),
    "gate_office": ("TICKET OFFICE", "teal", 5.4, 0.6),
    "gate_exit": ("EXIT", "white", 1.6, 0.4),
    "gate_entry": ("ENTRANCE", "white", 2.4, 0.4),
    "frontier_saloon": ("SALOON", "wood", 6.0, 1.2),
    "frontier_sheriff": ("SHERIFF", "black", 4.0, 0.7),
    "frontier_jail": ("JAIL", "black", 1.6, 0.5),
    "frontier_arcade": ("PENNY ARCADE", "purple", 5.6, 0.7),
    "frontier_photo": ("OLD TIME PHOTOS", "wood", 7.0, 0.8),
    "frontier_candy": ("CANDY SHOP", "red", 5.0, 0.7),
    "frontier_street": ("FRONTIER STREET", "wood", 6.0, 0.8),
    "frontier_court": ("CHUCK WAGON", "wood", 6.0, 0.8),
    "midway_bumper": ("BUMPER CARS", "red", 9.0, 1.2),
    "midway_theater": ("BIG TOP THEATER", "purple", 9.0, 1.0),
    "midway_food": ("MIDWAY EATS", "yellow", 6.0, 0.8),
    "midway_arch": ("THE MIDWAY", "red", 6.0, 0.9),
    "hotel_name": ("GRAND LAKESIDE|HOTEL", "cream", 16.0, 3.6),
    "hotel_entry": ("HOTEL", "teal", 3.2, 0.6),
    "hotel_reception": ("RECEPTION", "cream", 2.6, 0.45),       # (touch-up 2026-12-19: the lobby's)
    "hotel_welcome": ("WELCOME GUESTS", "red", 4.4, 0.6),
    "hotel_diner": ("DINER", "red", 3.0, 0.6),
    "hotel_pool": ("POOL", "teal", 2.0, 0.45),
    "hotel_monorail": ("MONORAIL", "teal", 5.0, 0.6),
    "west_haunted": ("HAUNTED MANSION", "black", 7.0, 0.9),
    "west_karts": ("GO KARTS", "yellow", 4.0, 0.7),
    "west_golf": ("MINI GOLF", "green", 4.0, 0.7),
    "west_arcade": ("ARCADE", "purple", 4.0, 0.7),
    "west_pit": ("PIT LANE", "white", 3.0, 0.5),
    "west_pirate": ("PIRATE SHIP", "wood", 5.0, 0.8),
    "west_stall": ("SNACKS", "red", 3.0, 0.5),
    "tunnel_staff": ("STAFF ONLY", "yellow", 2.0, 0.4),
    "tunnel_exit": ("EXIT", "white", 1.2, 0.35),
    "tunnel_a": ("TUNNEL A", "white", 2.0, 0.4),
}
# Signs added since: they take the space the others left on the sheets, so no other model's signs move (and no other
# model needs drawing again). Add new ones at the end of these. (0.40.82) The Works: the boards over its doors.
LATE_SIGNS = {
    "works_works": ("THE WORKS", "yellow", 2.4, 0.35),
    "works_exit": ("EXIT", "green", 1.4, 0.35),
    "works_lockers": ("LOCKERS", "white", 2.0, 0.35),
    "works_hub": ("THE HUB", "white", 2.0, 0.35),
    "works_costumes": ("COSTUMES", "purple", 2.2, 0.35),
    "works_winches": ("WINCHES", "white", 2.0, 0.35),
    "works_control": ("CONTROL", "white", 2.0, 0.35),
    "works_pumps": ("PUMPS", "white", 1.6, 0.35),
    "works_count": ("COUNT ROOM", "yellow", 2.4, 0.35),      # (0.43.17)
}


def set_sign(key):
    text, style, bw, bh = SET_SIGNS.get(key) or LATE_SIGNS[key]
    return text_sign(text, style, bw, bh)


# ------------------------------------------------------------------------------------------------ looks per row
def zone_of(model):
    return {"park_frontier": "west", "park_midway": "midway", "park_gate": "gate", "park_parking": "parking"}.get(model,
                                                                                                                 "park")


def name_style(name, styles):
    """One sign colour per name (so a name's signs share one sheet picture)."""
    return styles[sum(ord(ch) for ch in name) % len(styles)]


def shop_look(model, row):
    rng = _h(model, row["gid"], "shop")
    z = zone_of(model)
    if z == "west" or row["colour"] == "wood":
        name, trade = rng.choice(WEST), "west"
    else:
        trade = rng.choice(("food", "food", "retail", "retail", "closed"))
        name = rng.choice(FOOD if trade == "food" else RETAIL)
    style = name_style(name, ("red", "yellow", "teal", "cream", "purple", "green", "blue", "white"))
    if trade == "west":
        style = name_style(name, ("wood", "wood", "cream", "black", "red"))
    paint = rng.choice(("red", "yellow", "teal", "purple", "green", "blue"))
    return {"name": name, "trade": trade, "style": style, "paint": paint, "awning": rng.random() < 0.7,
            "hatches": rng.choice((1, 2)), "door_left": rng.random() < 0.5, "poster": rng.choice(("wheel", "coaster",
                                                                                                "star", "balloon"))}


def kiosk_look(model, row):
    rng = _h(model, row["gid"], "kiosk", row["pos"][0], row["pos"][2])
    if row.get("group") == "kiosk" or model == "park_parking":
        name = rng.choice(("TICKETS", "TICKETS", "MAPS", "INFO")) if model != "park_gate" else "TICKETS"
    else:
        name = rng.choice(FOOD[:12] + ["BALLOONS", "GIFTS", "HATS", "MAPS", "TICKETS"])
    return {"name": name, "style": name_style(name, ("red", "yellow", "teal", "cream", "purple", "green", "blue", "white")), "topper": TOPPER.get(name, "sign" if rng.random() < 0.5
                                                                                  else None)}


def cart_look(model, row):
    rng = _h(model, row["gid"], "cart")
    if row.get("group") == "maintenance_cart":
        return {"name": "MAINTENANCE", "style": "black"}
    name = rng.choice(CARTS)
    return {"name": name, "style": name_style(name, ("red", "yellow", "teal", "cream", "purple", "green", "blue", "white"))}


def booth_name(model, gid):
    rng = _h(model, gid, "booth")
    return rng.choice(GAMES), rng.choice(("red", "yellow", "purple", "teal", "blue"))


# Board sizes (metres): the planner and the drawing use the same numbers.
def shop_board(width):
    return width - 1.3, 0.72


def kiosk_board(width):
    return width - 0.3, 0.42


CART_BOARD = (1.6, 0.36)
BOOTH_BOARD = (5.0, 0.75)


def plan():
    """Every sign of every model, so the sheets come out the same whichever model is built."""
    for f in sorted(os.listdir(BUILD_DIR)):
        if not f.startswith("park_") or not f.endswith(".json") or f == "park_ground.json":
            continue
        model = f[:-5]
        data = json.load(open(os.path.join(BUILD_DIR, f)))
        for r in data["boxes"]:
            k = r.get("kind")
            if k == "shop":
                lk = shop_look(model, r)
                text_sign(lk["name"], lk["style"], *shop_board(r["size"][2]))
                if lk["trade"] == "food":
                    menu_board()
                poster(lk["poster"])
            elif k == "kiosk":
                lk = kiosk_look(model, r)
                w = kiosk_front(r)[1]
                text_sign(lk["name"], lk["style"], *kiosk_board(w))
                if lk["topper"] == "sign":
                    text_sign(lk["name"], lk["style"], 2.2, 0.55)
            elif k == "cart":
                lk = cart_look(model, r)
                text_sign(lk["name"], lk["style"], *CART_BOARD)
            elif k == "awning" and r.get("group") == "booth":
                name, style = booth_name(model, r["gid"])
                text_sign(name, style, *BOOTH_BOARD)
    for key in SET_SIGNS:
        set_sign(key)
    menu_board()
    for kd in ("glass", "plank", "steel"):
        door_panel(kd)
    for p in ("wheel", "coaster", "star", "balloon"):
        poster(p)
    first = set(SHEETS.specs)
    for key in LATE_SIGNS:
        set_sign(key)
    SHEETS.late = [k for k in SHEETS.specs if k not in first]
    SHEETS.pack()


def kiosk_front(row):
    """(local axis, front width) a kiosk serves from: kiosk rows on a path serve across it (local x); others their
    long side."""
    s = row["size"]
    if row.get("group") == "kiosk_row":
        return "x", s[2]
    return ("z", s[0]) if s[0] >= s[2] else ("x", s[2])


# ------------------------------------------------------------------------------------------------ canvas colours
def canvas_cloth(base):
    def paint(rng):
        c = Canvas(64, 64, K.C(base))
        c.noise(0, 0, 64, 64, [K.shade(base, 0.92), K.shade(base, 1.05)], 0.12, rng)
        K.streaks(c, [K.shade(base, 0.82)], 10, rng, starts=(63,), length=(6, 18))
        K.chips(c, [K.shade(base, 0.85)], 6, rng)
        return c
    return paint


def plush(base):
    def paint(rng):
        c = Canvas(64, 64, K.C(base))
        c.noise(0, 0, 64, 64, [K.shade(base, 0.86), K.shade(base, 1.08)], 0.35, rng)
        c.blotch([K.shade(base, 0.8)], 8, rng)
        return c
    return paint


for _n, _b in (("red", "8a4a3e"), ("cream", "a39e8f"), ("yellow", "a88a46"), ("teal", "467a75"), ("purple", "64527a"),
               ("blue", "52698a"), ("green", "587548")):
    K.KIT.setdefault("pk_cloth_" + _n, canvas_cloth(_b))
for _n, _b in (("pink", "a8747a"), ("brown", "7a5a40"), ("blue", "5c7896"), ("yellow", "b0964e"), ("green", "6a8a55")):
    K.KIT.setdefault("pk_plush_" + _n, plush(_b))

plan()


# ------------------------------------------------------------------------------------------------ drawing helpers
def solid(mat):
    return lambda n, mid, q: mat


class Face:
    """An upright face to draw on: its bottom-left point `base` (world, on the face plane), outward normal n
    (horizontal); a along it (right as seen from outside), y up, d out of it (negative: into the box)."""

    def __init__(self, m, base, n, width, height):
        self.m, self.base, self.n, self.w, self.h = m, base, n, width, height
        self.r = (n[2], 0.0, -n[0])
        self.yaw = math.degrees(math.atan2(n[0], n[2]))

    def P(self, a, y, d=0.0):
        b, r, n = self.base, self.r, self.n
        return (b[0] + r[0] * a + n[0] * d, b[1] + y, b[2] + r[2] * a + n[2] * d)

    def quad(self, a0, a1, y0, y1, d, mat, nrm=None, uv=None):
        if a1 - a0 < 0.004 or y1 - y0 < 0.004:
            return
        pts = [self.P(a0, y0, d), self.P(a1, y0, d), self.P(a1, y1, d), self.P(a0, y1, d)]
        self.m.b.poly(pts, nrm or self.n, mat, uv or self.m.uv())

    def rects(self, pieces, d=0.0):
        for a0, a1, y0, y1, mat in pieces:
            self.quad(max(0.0, a0), min(self.w, a1), max(0.0, y0), min(self.h, y1), d, mat)

    def block(self, a0, a1, y0, y1, d0, d1, style):
        if isinstance(style, str):
            style = solid(style)
        if abs(d0) < 1e-6:            # (pressed on the face: no back, it would lie in the wall's plane)
            inner, nn = style, self.n
            style = lambda n, mid, q: None if dot(n, nn) < -0.9 else inner(n, mid, q)
        c = self.P((a0 + a1) / 2, (y0 + y1) / 2, (d0 + d1) / 2)
        self.m.box(c, (a1 - a0, y1 - y0, d1 - d0), style, yaw=self.yaw, cull=False)

    def recess(self, a0, a1, y0, y1, depth, back, side="pk_frame", sill=None):
        """A hole sunk `depth` into the face: four reveals and the back panel (back: a material, or a function
        drawing it at -depth)."""
        n, r = self.n, self.r
        self.m.b.poly([self.P(a0, y0, 0), self.P(a0, y0, -depth), self.P(a0, y1, -depth), self.P(a0, y1, 0)], r, side,
                      self.m.uv())
        self.m.b.poly([self.P(a1, y0, 0), self.P(a1, y0, -depth), self.P(a1, y1, -depth), self.P(a1, y1, 0)],
                      (-r[0], 0.0, -r[2]), side, self.m.uv())
        self.m.b.poly([self.P(a0, y1, 0), self.P(a1, y1, 0), self.P(a1, y1, -depth), self.P(a0, y1, -depth)],
                      (0.0, -1.0, 0.0), side, self.m.uv())
        if y0 > 0.01:
            self.m.b.poly([self.P(a0, y0, 0), self.P(a1, y0, 0), self.P(a1, y0, -depth), self.P(a0, y0, -depth)],
                          (0.0, 1.0, 0.0), sill or side, self.m.uv())
        if callable(back):
            back(a0, a1, y0, y1, -depth)
        else:
            self.quad(a0, a1, y0, y1, -depth, back)

    def decal(self, key, a0, a1, y0, y1, d0=0.0, d1=0.03, edge="pk_iron"):
        """A board d0..d1 proud of the face with a sheet picture on its front."""
        cell, rect = SHEETS.regions[key]
        n = self.n

        def st(nn, mid, q):
            if dot(nn, n) > 0.9:
                return (cell, uv_fit(rect))
            return edge
        self.block(a0, a1, y0, y1, d0, d1, st)

    def decal_flat(self, key, a0, a1, y0, y1, d):
        cell, rect = SHEETS.regions[key]
        self.quad(a0, a1, y0, y1, d, cell, uv=uv_fit(rect))


def row_face(m, row, local_dir):
    """The Face of a (turned) box row on its local side local_dir (one of (+-1, 0, 0), (0, 0, +-1))."""
    c, s = row["pos"], row["size"]
    n = rot(local_dir, row["yaw"], 0.0)
    n = (round(n[0], 6), 0.0, round(n[2], 6))
    if local_dir[0]:
        half, width = s[0] / 2, s[2]
    else:
        half, width = s[2] / 2, s[0]
    r = (n[2], 0.0, -n[0])
    base = (c[0] + n[0] * half - r[0] * width / 2, c[1] - s[1] / 2, c[2] + n[2] * half - r[2] * width / 2)
    return Face(m, base, n, width, s[1])


def frustum(m, c, r0, r1, h, mat, sides=8, top=True, bottom=False, cap_mat=None):
    """A round post or cone from c (its bottom centre) up h, radius r0 at the bottom, r1 at the top."""
    ring = [(math.cos(2 * math.pi * (k + 0.5) / sides), math.sin(2 * math.pi * (k + 0.5) / sides)) for k in range(sides)]
    for k in range(sides):
        (u0, v0), (u1, v1) = ring[k], ring[(k + 1) % sides]
        pts = [(c[0] + u0 * r0, c[1], c[2] + v0 * r0), (c[0] + u1 * r0, c[1], c[2] + v1 * r0),
               (c[0] + u1 * r1, c[1] + h, c[2] + v1 * r1), (c[0] + u0 * r1, c[1] + h, c[2] + v0 * r1)]
        if r1 < 1e-4:
            pts = pts[:3]
            pts[2] = (c[0], c[1] + h, c[2])
        elif r0 < 1e-4:
            pts = [(c[0], c[1], c[2]), pts[2], pts[3]]
        nm = norm(((u0 + u1) / 2, (r0 - r1) / max(h, 1e-6) * 0.5, (v0 + v1) / 2))
        m.b.poly(pts, nm, mat, m.uv())
    if top and r1 > 1e-4:
        m.b.poly([(c[0] + u * r1, c[1] + h, c[2] + v * r1) for u, v in ring], (0.0, 1.0, 0.0), cap_mat or mat, m.uv())
    if bottom and r0 > 1e-4:
        m.b.poly([(c[0] + u * r0, c[1], c[2] + v * r0) for u, v in ring], (0.0, -1.0, 0.0), cap_mat or mat, m.uv())


def back_poly(m, pts, n, mat, gap=0.004):
    """The back of a thin sheet drawn as one polygon facing n: the same polygon turned round, set `gap` behind it
    (two faces in one plane give a ray, and the depth test at a glance, either one: 4 mm apart they cull each
    other cleanly)."""
    off = v_scale(n, -gap)
    m.b.poly([v_add(p, off) for p in reversed(pts)], v_scale(n, -1.0), mat, m.uv())


def rod(m, p0, p1, w, mat):
    """A thin square bar between two points (a frame rod, a string, a pole)."""
    d = norm(v_sub(p1, p0))
    u = norm(cross(d, (0.0, 1.0, 0.0) if abs(d[1]) < 0.9 else (1.0, 0.0, 0.0)))
    v = norm(cross(d, u))
    h = w / 2
    for a, b in ((u, v), (v, v_scale(u, -1.0)), (v_scale(u, -1.0), v_scale(v, -1.0)), (v_scale(v, -1.0), u)):
        off, side = v_scale(a, h), v_scale(b, h)
        pts = [v_add(v_add(p0, off), v_scale(side, -1.0)), v_add(v_add(p0, off), side),
               v_add(v_add(p1, off), side), v_add(v_add(p1, off), v_scale(side, -1.0))]
        m.b.poly(pts, a, mat, m.uv())


def valance(m, p0, p1, drop, n, mat, two_sided=True):
    """A scalloped valance hanging from the edge p0 -> p1 (both at its top), one scallop per 50 cm stripe of the
    awning cloth (cut where the stripes change, in world metres, so it matches the awning above)."""
    r = norm(v_sub(p1, p0))
    L = math.dist(p0, p1)
    ox, oz = m.origin
    w0 = (p0[0] + ox) * r[0] + (p0[2] + oz) * r[2]
    cuts = [0.0]
    k = math.floor(w0 / 0.5) + 1
    while k * 0.5 - w0 < L - 0.02:
        cuts.append(k * 0.5 - w0)
        k += 1
    cuts.append(L)
    for a0, a1 in zip(cuts, cuts[1:]):
        if a1 - a0 < 0.03:
            continue
        am = (a0 + a1) / 2
        P = lambda a, dy: (p0[0] + r[0] * a, p0[1] - dy, p0[2] + r[2] * a)
        pts = [P(a0, 0), P(a1, 0), P(a1, drop * 0.6), P(am, drop), P(a0, drop * 0.6)]
        m.b.poly(pts, n, mat, m.uv())
        if two_sided:
            back_poly(m, pts, n, mat)
            off = v_scale(n, -0.004)            # (the scallop's lower edges closed across the 4 mm between the sides)
            for a, b in ((pts[2], pts[3]), (pts[3], pts[4])):
                c = norm(cross(n, v_sub(b, a)))
                if c[1] > 0:
                    c = v_scale(c, -1.0)
                m.b.poly([a, b, v_add(b, off), v_add(a, off)], c, mat, m.uv())


def awning_on(face, a0, a1, y_top, out, slope, cloth, frame="pk_iron", drop=0.22, sides=True):
    """A canvas awning on a face: from (a, y_top) on the wall out `out` metres, falling `slope`, a valance at its
    front, its arms (thin rods in the awning's own plane) along the sides."""
    m = face.m
    y_front = y_top - slope
    pts = [face.P(a0, y_top, 0.01), face.P(a1, y_top, 0.01), face.P(a1, y_front, out), face.P(a0, y_front, out)]
    up = norm(cross(v_sub(pts[1], pts[0]), v_sub(pts[3], pts[0])))
    if up[1] < 0:
        up = v_scale(up, -1.0)
    m.b.poly(pts, up, cloth, m.uv())
    back_poly(m, pts, up, cloth)
    valance(m, face.P(a0, y_front, out), face.P(a1, y_front, out), drop, face.n, cloth)
    if sides:
        for a in (a0, a1):
            tri = [face.P(a, y_top, 0.01), face.P(a, y_front, out), face.P(a, y_front - drop * 0.6, out)]
            m.b.poly(tri, face.r, cloth, m.uv())
            back_poly(m, tri, face.r, cloth)
    rod(m, face.P(a0, y_front, out), face.P(a1, y_front, out), 0.04, frame)


# ------------------------------------------------------------------------------------------------ shops
def body_mat(row):
    col = row["colour"]
    if col == "wood":
        return "pk_siding_wood"
    if col in ("steel", "concrete"):
        return "pk_conc_block"
    return ("pk_block_sand", "pk_block_grey", "pk_block_buff", "pk_brick")[(row.get("gid") or 0) % 4]


def front_dir(m, row):
    """The local x side of a shop that faces its path."""
    c = row["pos"]
    ya = math.radians(row["yaw"])
    ax = (math.cos(ya), -math.sin(ya))
    best = None
    for sg in (-1, 1):
        px, pz = c[0] + ax[0] * sg * row["size"][0] / 2, c[2] + ax[1] * sg * row["size"][0] / 2
        d = min((seg_dist((px, pz), a, b) for a, b, w in m.paths), default=99.0)
        if best is None or d < best[0]:
            best = (d, sg)
    return best[1]


def seg_dist(p, a, b):
    du, dv = b[0] - a[0], b[1] - a[1]
    L2 = du * du + dv * dv
    t = 0.0 if L2 == 0 else max(0.0, min(1.0, ((p[0] - a[0]) * du + (p[1] - a[1]) * dv) / L2))
    return math.hypot(p[0] - (a[0] + du * t), p[1] - (a[1] + dv * t))


# ------------------------------------------------------------------------------------------------ goods (park round 2)
# (Park round 2, interiors) The shops and kiosks are solid boxes (no way in: the layout is frozen), so what each sells
# shows in 3D in its openings: a food hatch opens on a 0.6 m deep counter with the machines of its trade, a retail or
# Frontier window on a lit display of its goods, a kiosk's hatch on its counter. Everything stays inside the box (its
# collision), so nothing changes for players or the AI.
DRINKS = ("LEMONADE", "SODA POP", "SMOOTHIES", "COFFEE")
POPPED = ("POPCORN", "KETTLE CORN", "PEANUTS", "COTTON CANDY")
FROZEN = ("ICE CREAM", "SNO CONES")
SWEET = ("CANDY APPLES", "FUDGE", "SWEETS")


def _cyl(f, a, y, d, r, h, mat, sides=8, r1=None):
    frustum(f.m, f.P(a, y, d), r, r if r1 is None else r1, h, mat, sides=sides)


def slot(f, b0, b1, c0, c1, d, depth, back="pk_iron", floor="pk_planks", side="pk_plywood", top="pk_plywood"):
    """An opening's inside: two side walls, a ceiling, a floor and a back, from d into the box by `depth`."""
    m, r = f.m, f.r
    e = d - depth
    m.b.poly([f.P(b0, c0, d), f.P(b0, c0, e), f.P(b0, c1, e), f.P(b0, c1, d)], r, side, m.uv())
    m.b.poly([f.P(b1, c0, d), f.P(b1, c1, d), f.P(b1, c1, e), f.P(b1, c0, e)], v_scale(r, -1.0), side, m.uv())
    m.b.poly([f.P(b0, c1, d), f.P(b0, c1, e), f.P(b1, c1, e), f.P(b1, c1, d)], (0.0, -1.0, 0.0), top, m.uv())
    m.b.poly([f.P(b0, c0, d), f.P(b1, c0, d), f.P(b1, c0, e), f.P(b0, c0, e)], (0.0, 1.0, 0.0), floor, m.uv())
    f.quad(b0, b1, c0, c1, e, back)


def counter_goods(f, name, b0, b1, y, d0, d1, hmax, rng):
    """What stands on a serving counter (top at y, from d0 (front, inside the opening) back to d1), by the trade's
    name; nothing taller than hmax."""
    W = b1 - b0
    dm = (d0 + d1) / 2
    h = min(hmax, 0.55)
    # the till at one end, always
    t = b0 + 0.08 if rng.random() < 0.5 else b1 - 0.42
    f.block(t, t + 0.34, y, y + 0.12, d0 - 0.32, d0 - 0.04, "pk_steel_grey")
    f.block(t + 0.04, t + 0.3, y + 0.12, y + min(h, 0.3), d0 - 0.3, d0 - 0.24, lambda n, mid, q:
            "pk_fu_screen" if dot(n, f.n) > 0.9 else "pk_steel_grey")
    lo, hi = (t + 0.42, b1 - 0.06) if t < (b0 + b1) / 2 else (b0 + 0.06, t - 0.08)
    if hi - lo < 0.3:
        return
    if name in DRINKS or name in ("TICKETS",):
        if name == "TICKETS":
            # ticket rolls and a ticket printer, a stack of park maps
            f.block(lo, lo + 0.3, y, y + min(h, 0.26), d0 - 0.4, d0 - 0.1, "pk_steel_grey")
            f.block(lo + 0.05, lo + 0.25, y + min(h, 0.26), y + min(h, 0.28), d0 - 0.35, d0 - 0.15, "pk_rubber")
            for k in range(min(4, int((hi - lo - 0.4) / 0.16))):
                _cyl(f, lo + 0.45 + k * 0.16, y, d0 - 0.2, 0.06, 0.07, ("pk_steel_red", "pk_steel_yellow")[k % 2])
            return
        # a dispenser (lit front), a stack of cups, a jug
        f.block(lo, lo + 0.4, y, y + h, d1 + 0.05, d1 + 0.4, lambda n, mid, q:
                "pk_fu_drinks" if dot(n, f.n) > 0.9 else "pk_steel_white")
        for k in range(min(3, int((hi - lo - 0.45) / 0.14))):
            _cyl(f, lo + 0.55 + k * 0.14, y, d0 - 0.15, 0.04, h * 0.6, "pk_cloth_cream", r1=0.05)
        if hi - lo > 1.1:
            _cyl(f, hi - 0.2, y, dm, 0.09, h * 0.55, "pk_glass_dark")
            _cyl(f, hi - 0.2, y + h * 0.4, dm, 0.08, h * 0.12, "pk_steel_yellow")
    elif name in POPPED:
        # the machine: a glass cabinet full of it on a red base, bags by it
        mw = min(0.6, hi - lo)
        f.block(lo, lo + mw, y, y + 0.12, d1 + 0.05, d0 - 0.05, "pk_steel_red")
        f.block(lo + 0.03, lo + mw - 0.03, y + 0.12, y + h * 0.55, d1 + 0.08, d0 - 0.08,
                "pk_fu_candy" if name == "COTTON CANDY" else "pk_steel_yellow")
        f.block(lo, lo + mw, y + h * 0.55, y + h - 0.04, d1 + 0.05, d0 - 0.05, "pk_glass_dark")
        f.block(lo - 0.01, lo + mw + 0.01, y + h - 0.04, y + h, d1 + 0.04, d0 - 0.04, "pk_steel_red")
        for k in range(min(4, int((hi - lo - mw - 0.1) / 0.14))):
            a = lo + mw + 0.1 + k * 0.14
            f.block(a, a + 0.1, y, y + h * 0.45, d0 - 0.2, d0 - 0.12, ("pk_steel_red", "pk_cloth_cream")[k % 2])
    elif name in FROZEN:
        # a chest freezer with sliding lids, cones in a rack, syrup bottles
        fw = min(0.9, hi - lo)
        f.block(lo, lo + fw, y, y + h * 0.5, d1 + 0.05, d0 - 0.05, "pk_steel_white")
        for k in (0, 1):
            f.block(lo + 0.03 + k * fw / 2, lo + (k + 1) * fw / 2 - 0.03, y + h * 0.5, y + h * 0.5 + 0.02,
                    d1 + 0.1, d0 - 0.1, "pk_glass_dark")
        for k in range(min(4, int((hi - lo - fw - 0.1) / 0.12))):
            a = lo + fw + 0.12 + k * 0.12
            f.block(a - 0.05, a + 0.05, y, y + 0.04, d0 - 0.2, d0 - 0.1, "pk_steel_grey")       # the cone stand
            _cyl(f, a, y + 0.04, d0 - 0.15, 0.0, 0.14, "pk_planks", r1=0.035)
            _cyl(f, a, y + 0.18, d0 - 0.15, 0.035, 0.04, ("pk_steel_white", "pk_plush_pink")[k % 2], r1=0.02)
            _cyl(f, a, y, dm - 0.1, 0.03, 0.22, ("pk_steel_red", "pk_steel_teal", "pk_steel_yellow")[k % 3])
    elif name in SWEET:
        n = max(1, min(5, int((hi - lo) / 0.2)))
        for k in range(n):
            a = lo + 0.1 + k * (hi - lo - 0.2) / max(1, n - 1) if n > 1 else (lo + hi) / 2
            _cyl(f, a, y, dm, 0.08, h * 0.55, "pk_fu_candy")
            _cyl(f, a, y + h * 0.55, dm, 0.06, 0.04, ("pk_steel_red", "pk_steel_teal")[k % 2])
    elif name in FOOD:
        # a griddle or fryer, the warmer, the sauce bottles and a napkin box
        gw = min(0.7, hi - lo)
        f.block(lo, lo + gw, y, y + 0.2, d1 + 0.05, d0 - 0.05, "pk_steel_grey")
        f.block(lo + 0.03, lo + gw - 0.03, y + 0.2, y + 0.22, d1 + 0.08, d0 - 0.08, "pk_rubber")
        f.block(lo, lo + gw, y + 0.2, y + min(h, 0.45), d1 + 0.02, d1 + 0.07, "pk_steel_grey")   # the splash back
        if hi - lo > gw + 0.4:
            a = lo + gw + 0.08
            f.block(a, a + 0.36, y, y + min(h, 0.32), d1 + 0.1, d0 - 0.1, "pk_glass_dark")       # the warmer
            f.block(a, a + 0.36, y + min(h, 0.32), y + min(h, 0.34), d1 + 0.1, d0 - 0.1, "pk_steel_red")
            f.block(a + 0.03, a + 0.33, y + 0.02, y + 0.1, d1 + 0.14, d0 - 0.14, "pk_planks")      # (the food in it)
            for k, mat in enumerate(("pk_steel_red", "pk_steel_yellow")):
                if a + 0.48 + k * 0.1 < hi:
                    _cyl(f, a + 0.46 + k * 0.1, y, d0 - 0.12, 0.035, 0.2, mat, r1=0.025)
    else:
        # retail and kiosk odds and ends: a rack of its goods, a basket
        f.block(lo, hi, y, y + 0.04, d1 + 0.05, d0 - 0.05, "pk_planks_dark")
        mat = {"BALLOONS": "pk_plush_pink", "HATS": "pk_fu_shirts", "MAPS": "pk_cloth_cream", "GIFTS": "pk_fu_goods"}\
            .get(name, "pk_fu_goods")
        n = max(1, min(4, int((hi - lo) / 0.25)))
        for k in range(n):
            a = lo + 0.05 + k * (hi - lo - 0.1) / n
            f.block(a, a + (hi - lo - 0.1) / n - 0.04, y + 0.04, y + rng.uniform(0.15, h * 0.7), d0 - 0.35, d0 - 0.08,
                    mat if k % 2 == 0 else "pk_fu_goods")


def display(f, trade, name, b0, b1, c0, c1, d, depth, rng):
    """A shop window's display: a back wall, a raised stand, two shelves of the shop's goods (3D blocks of their
    stock textures), frame mullions at the front."""
    back = {"west": "pk_wallpaper"}.get(trade, "pk_plaster")
    slot(f, b0, b1, c0, c1, d, depth, back=back, floor="pk_planks_dark", side=back, top="pk_ceiling")
    e = d - depth
    stock = {"T-SHIRTS": "pk_fu_shirts", "HATS": "pk_fu_shirts", "PLUSH": "pk_plush_blue", "TOYS": "pk_fu_candy",
             "BALLOONS": "pk_plush_pink", "SWEETS": "pk_fu_candy", "MAGIC SHOP": "pk_fu_books", "MAPS": "pk_fu_books",
             "POSTCARDS": "pk_fu_pics", "PHOTOS": "pk_fu_pics", "BAKERY": "pk_fu_candy", "SADDLERY": "pk_wood_dark",
             "DRY GOODS": "pk_fu_goods", "OUTFITTERS": "pk_fu_shirts", "LAND OFFICE": "pk_fu_books",
             "POST OFFICE": "pk_fu_books", "TELEGRAPH": "pk_fu_books", "ASSAY OFFICE": "pk_fu_books"}.get(name, "pk_fu_goods")
    W = b1 - b0
    H = c1 - c0
    # the back shelves (two, wall to wall) with stock on them
    for k, y in enumerate((c0 + H * 0.35, c0 + H * 0.68)):
        f.block(b0, b1, y - 0.03, y, e, e + 0.3, "pk_wood_dark")
        f.block(b0 + 0.06, b1 - 0.06, y, y + min(0.28, H * 0.25), e + 0.02, e + 0.24, stock)
    # the stand in front: a step, and what it shows
    f.block(b0 + 0.1, b1 - 0.1, c0, c0 + 0.12, e + 0.32, d - 0.08, "pk_cloth_red" if trade != "west" else "pk_planks")
    y = c0 + 0.12
    n = max(1, min(4, int(W / 0.5)))
    for k in range(n):
        a = b0 + 0.2 + (k + 0.5) * (W - 0.4) / n
        what = rng.choice(("box", "cyl", "stack")) if trade != "west" else rng.choice(("barrel", "sack", "box"))
        if what == "cyl":
            _cyl(f, a, y, (d + e) / 2 + 0.05, 0.09, 0.3, rng.choice(("pk_steel_teal", "pk_steel_red", "pk_plush_yellow")))
        elif what == "barrel":
            _cyl(f, a, y, (d + e) / 2 + 0.05, 0.14, 0.4, "pk_planks_dark", sides=10)
            _cyl(f, a, y + 0.4, (d + e) / 2 + 0.05, 0.13, 0.02, "pk_fu_candy" if name == "SWEETS" else "pk_iron")
        elif what == "sack":
            _cyl(f, a, y, (d + e) / 2 + 0.05, 0.14, 0.32, "pk_cloth_cream", r1=0.08)
        elif what == "stack":
            for j in range(3):
                f.block(a - 0.14 + j * 0.02, a + 0.14 - j * 0.02, y + j * 0.12, y + (j + 1) * 0.12 - 0.01,
                        (d + e) / 2 - 0.08, (d + e) / 2 + 0.16, stock if j % 2 == 0 else "pk_fu_goods")
        else:
            f.block(a - 0.15, a + 0.15, y, y + 0.28, (d + e) / 2 - 0.05, (d + e) / 2 + 0.17, stock)
    # the window's frame: mullions and a transom, the glass long gone
    nm = max(2, round(W / 1.0))
    for k in range(1, nm):
        am = b0 + W * k / nm
        f.block(am - 0.03, am + 0.03, c0, c1, d - 0.04, d + 0.01, "pk_frame")
    f.block(b0, b1, c0 + H * 0.72, c0 + H * 0.72 + 0.05, d - 0.04, d + 0.01, "pk_frame")


def shop(m, row):
    lk = shop_look(m.name, row)
    sg = front_dir(m, row)
    body = body_mat(row)
    west = lk["trade"] == "west"
    if west:
        body = ("pk_siding_wood", "pk_siding_red", "pk_siding_yellow", "pk_siding_teal")[row["gid"] % 4]
    front_n = rot((sg, 0.0, 0.0), row["yaw"], 0.0)

    def st(n, mid, q):
        if n[1] > 0.7 or n[1] < -0.7:
            return None                                 # (the roof cap covers the top)
        if dot(n, front_n) > 0.9:
            return None                                 # (drawn below)
        h = max(p[1] for p in q) - min(p[1] for p in q)
        return [(0.0, 1e9, 0.0, 0.45, "pk_plinth"), (0.0, 1e9, 0.45, h, body)]
    m.box(row["pos"], row["size"], st, yaw=row["yaw"])
    f = row_face(m, row, (sg, 0.0, 0.0))
    W, H = f.w, f.h
    paint = "pk_steel_" + lk["paint"] if lk["paint"] != "green" else "pk_frame"
    trim = "pk_coping" if not west else "pk_wood_dark"
    # the face: plinth, pilasters, the shop front between them, a lintel, the sign band, the wall above
    pw = 0.45
    sb0, sb1 = 2.95, 3.65
    lo, hi = pw, W - pw
    holes = []
    if lk["trade"] == "closed":
        holes = [(lo + 0.1, hi - 0.1, 0.0, 2.6, "shutter")]
    elif lk["trade"] == "retail":
        dw = 1.1
        da = (W - dw) / 2
        holes = [(lo + 0.15, da - 0.35, 0.6, 2.5, "window"), (da, da + dw, 0.0, 2.4, "door"),
                 (da + dw + 0.35, hi - 0.15, 0.6, 2.5, "window")]
    elif lk["trade"] == "food":
        dw = 1.0
        da = lo + 0.3 if lk["door_left"] else hi - 0.3 - dw
        holes = [(da, da + dw, 0.0, 2.3, "door_steel")]
        span0, span1 = (da + dw + 0.5, hi - 0.2) if lk["door_left"] else (lo + 0.2, da - 0.5)
        if lk["hatches"] == 2 and span1 - span0 > 3.6:
            mid = (span0 + span1) / 2
            holes += [(span0, mid - 0.25, 1.0, 2.3, "hatch"), (mid + 0.25, span1, 1.0, 2.3, "hatch")]
        else:
            holes += [(span0, span1, 1.0, 2.3, "hatch")]
    else:   # west: double board door in the middle, a window each side
        dw = 1.6
        da = (W - dw) / 2
        holes = [(lo + 0.5, da - 0.6, 0.9, 2.4, "window"), (da, da + dw, 0.0, 2.5, "door_plank"),
                 (da + dw + 0.6, hi - 0.5, 0.9, 2.4, "window")]
    holes = [h for h in holes if h[1] - h[0] > 0.5]
    # wall pieces around the holes (rows between the holes' height breaks, columns between their sides)
    ys = sorted({0.0, 0.45, 2.75, sb0, sb1, H} | {h[2] for h in holes} | {h[3] for h in holes})
    ys = [y for y in ys if 0.0 <= y <= H]
    for y0, y1 in zip(ys, ys[1:]):
        if y1 - y0 < 0.005:
            continue
        ym = (y0 + y1) / 2
        mat = "pk_plinth" if ym < 0.45 else (paint if sb0 <= ym <= sb1 else body)
        if ym < 0.45 and not west:
            mat = "pk_plinth"
        elif ym < 0.45:
            mat = "pk_wood_dark"
        cuts = sorted([(h[0], h[1]) for h in holes if h[2] <= ym <= h[3]])
        a = 0.0
        for c0, c1 in cuts:
            f.quad(a, c0, y0, y1, 0.0, mat)
            a = c1
        f.quad(a, W, y0, y1, 0.0, mat)
    # pilasters and the cornice (proud: 5 cm by the door, the cornice above reach)
    for a0, a1 in ((0.0, pw), (W - pw, W)):
        f.block(a0, a1, 0.45, H - 0.3, 0.0, 0.05, trim)
    f.block(-0.05, W + 0.05, H - 0.3, H, 0.0, 0.14, trim)
    f.block(0.0, W, 2.75, 2.83, 0.0, 0.05, trim)                   # the lintel's moulding
    # the openings
    shutter = "pk_shutter_" + ("red" if lk["paint"] == "red" else "teal" if lk["paint"] in ("teal", "green") else
                               "yellow" if lk["paint"] == "yellow" else "grey")
    for a0, a1, y0, y1, kind in holes:
        if kind == "shutter":
            f.recess(a0, a1, y0, y1, 0.12, shutter, "pk_steel_grey")
            f.block(a0, a1, y1 - 0.22, y1, -0.12, 0.0, "pk_steel_grey")           # the shutter's box
        elif kind == "window":
            display(f, lk["trade"], lk["name"], a0, a1, y0, y1, 0.0, 0.7, _h(m.name, row["gid"], "goods", a0))
            f.block(a0 - 0.04, a1 + 0.04, y0 - 0.06, y0, 0.0, 0.06, "pk_coping")           # the sill
        elif kind == "door":
            f.recess(a0, a1, y0, y1, 0.2, lambda b0, b1, c0, c1, d: f.decal_flat(door_panel("glass"), b0, b1, c0, c1, d),
                     "pk_frame")
        elif kind == "door_steel":
            f.recess(a0, a1, y0, y1, 0.15, lambda b0, b1, c0, c1, d: f.decal_flat(door_panel("steel"), b0, b1, c0, c1, d),
                     "pk_frame")
        elif kind == "door_plank":
            def doors(b0, b1, c0, c1, d):
                mid = (b0 + b1) / 2
                f.decal_flat(door_panel("plank"), b0, mid, c0, c1, d)
                f.decal_flat(door_panel("plank"), mid, b1, c0, c1, d)
            f.recess(a0, a1, y0, y1, 0.15, doors, "pk_wood_dark")
        elif kind == "hatch":
            def hatch(b0, b1, c0, c1, d):
                mid = c0 + (c1 - c0) * 0.45                 # the shutter pulled half down, the dark shop behind it
                f.quad(b0, b1, mid, c1, d, shutter)
                f.quad(b0, b1, c0, mid, d - 0.6, "pk_iron")
                for a in (b0, b1):
                    f.m.b.poly([f.P(a, c0, d), f.P(a, c0, d - 0.6), f.P(a, mid, d - 0.6), f.P(a, mid, d)],
                               f.r if a == b0 else v_scale(f.r, -1.0), "pk_iron", f.m.uv())
                f.m.b.poly([f.P(b0, mid, d), f.P(b1, mid, d), f.P(b1, mid, d - 0.6), f.P(b0, mid, d - 0.6)],
                           (0.0, -1.0, 0.0), shutter, f.m.uv())
                f.m.b.poly([f.P(b0, c0, d), f.P(b1, c0, d), f.P(b1, c0, d - 0.6), f.P(b0, c0, d - 0.6)],
                           (0.0, 1.0, 0.0), "pk_planks", f.m.uv())
                counter_goods(f, lk["name"], b0, b1, c0, d - 0.03, d - 0.58, mid - c0 - 0.04,
                              _h(m.name, row["gid"], "goods", b0))
            f.recess(a0, a1, y0, y1, 0.22, hatch, paint, sill="pk_planks")
            f.block(a0, a1, y0 - 0.06, y0, -0.22, 0.0, "pk_planks")              # the serving ledge (in the hole)
    # the sign
    key = text_sign(lk["name"], lk["style"], *shop_board(W))
    bw, bh = SIGN_SIZE[key]
    a_mid = W / 2
    f.decal(key, a_mid - bw / 2, a_mid + bw / 2, (sb0 + sb1) / 2 - bh / 2, (sb0 + sb1) / 2 + bh / 2, 0.0, 0.04)
    # dressing: an awning over the openings, a menu board, a poster
    if lk["awning"] and lk["trade"] != "closed" and not west:
        cloth = "pk_awning_" + {"green": "teal", "blue": "teal"}.get(lk["paint"], lk["paint"])
        awning_on(f, lo + 0.05, hi - 0.05, 2.92, 1.1, 0.2, cloth, drop=0.18)     # (its lowest point 2.54 m: out of reach)
    if lk["trade"] == "food":
        door = [h for h in holes if h[4] == "door_steel"][0]
        a = door[0] - 0.85 if lk["door_left"] is False else door[1] + 0.12
        if lo + 0.05 < a and a + 0.7 < hi:
            f.decal(menu_board(), a, a + 0.7, 1.05, 2.15, 0.0, 0.03, "pk_wood_dark")
    elif lk["trade"] == "closed":
        f.decal(poster(lk["poster"]), lo + 0.4, lo + 1.1, 1.0, 2.0, -0.12, -0.105, "pk_cloth_cream")   # (on the shutter)
    if west:
        # a hanging sign on an iron bracket off the front corner, above reach
        a = W - 0.25
        f.block(a - 0.03, a + 0.03, 3.85, 3.9, 0.0, 0.9, "pk_iron")
        for d in (0.25, 0.75):
            rod(m, f.P(a, 3.87, d), f.P(a, 3.4, d), 0.02, "pk_iron")
        f.block(a - 0.02, a + 0.02, 2.95, 3.4, 0.05, 0.95, solid("pk_wood_dark"))
    return True


def shop_roof(m, row):
    """The roof cap: tar on top, a fascia edge, an eave underneath; Frontier Street's shops get a false front
    standing up over the street."""
    owner = [r for r in m.data["boxes"] if r.get("gid") == row["gid"] and r.get("kind") == "shop"]
    west = bool(owner) and shop_look(m.name, owner[0])["trade"] == "west"
    m.box(row["pos"], row["size"], lambda n, mid, q: "pk_roof_tar" if n[1] > 0.7 else
          ("pk_iron" if n[1] < -0.7 else "pk_fascia"), yaw=row["yaw"], cull=False)
    if west and owner:
        o = owner[0]
        sg = front_dir(m, o)
        f = row_face(m, row, (sg, 0.0, 0.0))
        W = f.w
        # a stepped false front (planks), 1.4 m over the roof, just inside the roof's front edge
        steps = [(0.0, W, 0.0, 0.8), (W * 0.15, W * 0.85, 0.8, 1.2), (W * 0.35, W * 0.65, 1.2, 1.5)]
        for a0, a1, y0, y1 in steps:
            f.block(a0, a1, row["size"][1] + y0, row["size"][1] + y1, -0.16, -0.02,
                    lambda n, mid, q: "pk_wood_dark" if n[1] > 0.7 else "pk_siding_wood")
        f.block(-0.08, W + 0.08, row["size"][1] + 0.8, row["size"][1] + 0.88, -0.2, 0.04, "pk_wood_dark")   # a cap
    return True


# ------------------------------------------------------------------------------------------------ kiosks
def kiosk_front_dir(m, row):
    axis, width = kiosk_front(row)
    c = row["pos"]
    if axis == "x":                 # serving across the path: toward the path's middle
        ya = math.radians(row["yaw"])
        ax = (math.cos(ya), -math.sin(ya))
        best = None
        for sg in (-1, 1):
            p = (c[0] + ax[0] * sg * 0.5, c[2] + ax[1] * sg * 0.5)
            d = min((seg_dist(p, a, b) for a, b, w in m.paths), default=99.0)
            if best is None or d < best[0]:
                best = (d, sg)
        return (best[1], 0.0, 0.0)
    if m.name == "park_hub" and row.get("group") is None:          # round the carousel: face it
        ox, oz = m.origin
        to = (-(c[0] + ox), -(c[2] + oz))
        cand = [(0.0, 0.0, 1.0), (0.0, 0.0, -1.0)]
        return max(cand, key=lambda d: dot(rot(d, row["yaw"], 0.0), (to[0], 0.0, to[1])))
    best = None
    for d in ((0.0, 0.0, 1.0), (0.0, 0.0, -1.0)):
        n = rot(d, row["yaw"], 0.0)
        blocked = False
        for out in (0.6, 1.2, 1.8):
            p = (c[0] + n[0] * (row["size"][2] / 2 + out), c[2] + n[2] * (row["size"][2] / 2 + out))
            blocked = blocked or any(b[0] <= p[0] <= b[3] and b[2] <= p[1] <= b[5] and b[1] < 1.0 < b[4]
                                     for b in (m.solid[i] for i in m.near((p[0], 1.0, p[1]))))
        dd = min((seg_dist(p, a, b) for a, b, w in m.paths), default=99.0) + (100 if blocked else 0)
        if best is None or dd < best[0]:
            best = (dd, d)
    return best[1]


def kiosk(m, row):
    lk = kiosk_look(m.name, row)
    d = kiosk_front_dir(m, row)
    col = row["colour"]
    p = {"wood": "yellow", "metal": "grey", "wall": "grey"}.get(col, col if col in ("red", "yellow", "teal") else "grey")
    lower = {"wood": "pk_siding_wood", "metal": "pk_corr"}.get(col, "pk_booth_" + p if p != "grey" else "pk_steel_grey")
    upper = {"wood": "pk_siding_wood", "metal": "pk_steel_grey"}.get(col, "pk_steel_" + p if p != "grey" else
                                                                      "pk_steel_grey")
    shutter = "pk_shutter_" + (p if p in ("red", "yellow", "teal") else "grey")
    front_n = rot(d, row["yaw"], 0.0)
    H = row["size"][1]

    def st(n, mid, q):
        if n[1] > 0.7:
            return "pk_roof_corr"
        if n[1] < -0.7:
            return None
        if dot(n, front_n) > 0.9:
            return None
        return [(0.0, 1e9, 0.0, 0.2, "pk_plinth"), (0.0, 1e9, 0.2, 0.95, lower), (0.0, 1e9, 0.95, 1.0, "pk_iron"),
                (0.0, 1e9, 1.0, H, upper)]
    m.box(row["pos"], row["size"], st, yaw=row["yaw"])
    f = row_face(m, row, d)
    W = f.w
    w0, w1 = 0.25, W - 0.25
    y0, y1 = 0.95, min(2.0, H - 0.55)
    f.rects([(0.0, W, 0.0, 0.2, "pk_plinth"), (0.0, W, 0.2, y0, lower), (0.0, w0, y0, y1, upper),
             (w1, W, y0, y1, upper), (0.0, W, y1, H, upper)])

    def window(b0, b1, c0, c1, dd):
        mid = c0 + (c1 - c0) * 0.55
        f.quad(b0, b1, mid, c1, dd, shutter)
        slot(f, b0, b1, c0, mid, dd, 0.55)
        counter_goods(f, lk["name"], b0, b1, c0, dd - 0.03, dd - 0.53, mid - c0 - 0.04,
                      _h(m.name, row["gid"], "goods", row["pos"][0], row["pos"][2]))
    f.recess(w0, w1, y0, y1, 0.2, window, "pk_frame", sill="pk_planks")
    f.block(w0, w1, y0 - 0.05, y0, -0.2, 0.0, "pk_planks")
    if lk["name"] == "TICKETS":          # a ticket window: glass with a speaking grille
        # (the screen over the top half only: the counter below it open, its goods in sight)
        f.block(w0 + 0.1, w1 - 0.1, y0 + (y1 - y0) * 0.55 + 0.02, y1 - 0.05, -0.17, -0.15, solid("pk_glass_dark"))
    key = text_sign(lk["name"], lk["style"], *kiosk_board(W))
    bw, bh = SIGN_SIZE[key]
    f.decal(key, W / 2 - bw / 2, W / 2 + bw / 2, H - 0.29 - bh / 2, H - 0.29 + bh / 2, 0.0,
            0.035)
    if not any(r.get("kind") == "kiosk_roof" and r.get("gid") == row["gid"] for r in m.data["boxes"]):
        # (the gate's and the parking's ticket kiosks have no roof row: a hipped tin roof over the eaves, above reach)
        roof = dict(row, pos=(row["pos"][0], row["pos"][1] + H / 2 + 0.1, row["pos"][2]),
                    size=(row["size"][0] + 0.4, 0.2, row["size"][2] + 0.4), kind="kiosk_roof")
        kiosk_roof(m, roof, owner=row)
    # a menu or poster on one side
    side = row_face(m, row, (d[2], 0.0, -d[0]) if d[0] == 0 else (0.0, 0.0, d[0]))
    if side.w > 1.4:
        key = poster(("wheel", "coaster", "star", "balloon")[row["gid"] % 4]) if lk["name"] in ("TICKETS", "MAPS") \
            else menu_board()
        side.decal(key, side.w / 2 - 0.35, side.w / 2 + 0.35, 1.05, 2.1 if H > 2.5 else 1.9, 0.0, 0.025,
                   "pk_wood_dark")
    return True


def kiosk_roof(m, row, owner=None):
    """A kiosk's roof: corrugated on top, a fascia, a scalloped valance all round, and what it sells on top."""
    owner = [owner] if owner else [r for r in m.data["boxes"] if r.get("gid") == row["gid"] and r.get("kind") == "kiosk"]
    m.box(row["pos"], row["size"], lambda n, mid, q: "pk_roof_corr" if n[1] > 0.7 else
          ("pk_iron" if n[1] < -0.7 else "pk_fascia"), yaw=row["yaw"], cull=False)
    if not owner:
        return True
    k = owner[0]
    lk = kiosk_look(m.name, k)
    cloth = "pk_awning_" + {"teal": "teal", "red": "red", "yellow": "yellow"}.get(k["colour"], "red")
    y0 = row["pos"][1] - row["size"][1] / 2
    for dd in ((1, 0, 0), (-1, 0, 0), (0, 0, 1), (0, 0, -1)):
        f = row_face(m, row, dd)
        valance(m, f.P(0.0, 0.0, 0.0), f.P(f.w, 0.0, 0.0), max(0.08, min(0.24, y0 - 2.5)), f.n, cloth)
    top = row["pos"][1] + row["size"][1] / 2
    c = (row["pos"][0], top, row["pos"][2])
    t = lk["topper"]
    d = kiosk_front_dir(m, k)
    if t == "tub":                    # a striped popcorn tub, popcorn heaped on it
        frustum(m, c, 0.32, 0.42, 0.7, "pk_awning_red", sides=8, top=True, cap_mat="pk_cloth_yellow")
        for dx, dz, r in ((0, 0, 0.3), (0.15, 0.1, 0.18), (-0.15, -0.05, 0.2), (0.0, -0.18, 0.16)):
            frustum(m, (c[0] + dx, c[1] + 0.7, c[2] + dz), r, r * 0.4, r * 0.9, "pk_cloth_yellow", sides=6)
    elif t == "cone":                 # an ice-cream cone and its scoops
        frustum(m, c, 0.18, 0.18, 0.12, "pk_steel_grey", sides=6)
        frustum(m, (c[0], c[1] + 0.12, c[2]), 0.02, 0.34, 0.8, "pk_planks", sides=8, top=False)
        frustum(m, (c[0], c[1] + 0.92, c[2]), 0.34, 0.38, 0.16, "pk_plush_pink", sides=8, top=False)
        frustum(m, (c[0], c[1] + 1.08, c[2]), 0.38, 0.0, 0.42, "pk_plush_pink", sides=8)
    elif t == "cup":                  # a drink cup, lid and straw
        frustum(m, c, 0.26, 0.36, 0.85, "pk_cloth_cream", sides=8, top=False)
        frustum(m, (c[0], c[1] + 0.83, c[2]), 0.4, 0.36, 0.12, "pk_steel_red", sides=8)   # (sat 2 cm down on the rim)
        rod(m, (c[0] + 0.08, c[1] + 0.95, c[2]), (c[0] + 0.2, c[1] + 1.5, c[2] + 0.06), 0.05, "pk_steel_red")
    elif t == "hotdog":               # a hot dog in its bun, on a stand
        n = rot((1, 0, 0) if d[0] == 0 else (0, 0, 1), k["yaw"], 0.0)
        yaw = math.degrees(math.atan2(n[0], n[2]))
        m.box((c[0], c[1] + 0.15, c[2]), (0.12, 0.3, 0.12), solid("pk_iron"), cull=False)
        m.box((c[0], c[1] + 0.45, c[2]), (0.5, 0.3, 1.4), solid("pk_cloth_yellow"), yaw=yaw, cull=False)
        m.box((c[0], c[1] + 0.66, c[2]), (0.3, 0.2, 1.7), solid("pk_cloth_red"), yaw=yaw, cull=False)
    elif t == "donut":                # a donut on edge, facing the path
        n = rot(d, k["yaw"], 0.0)
        r_ = (n[2], 0.0, -n[0])
        cy = c[1] + 0.62
        for i in range(10):
            a0, a1 = 2 * math.pi * i / 10, 2 * math.pi * (i + 1) / 10
            p0 = (c[0] + r_[0] * 0.42 * math.cos(a0), cy + 0.42 * math.sin(a0), c[2] + r_[2] * 0.42 * math.cos(a0))
            p1 = (c[0] + r_[0] * 0.42 * math.cos(a1), cy + 0.42 * math.sin(a1), c[2] + r_[2] * 0.42 * math.cos(a1))
            rod(m, p0, p1, 0.2, "pk_plush_brown" if i % 3 else "pk_plush_pink")
        m.box((c[0], c[1] + 0.1, c[2]), (0.1, 0.2, 0.1), solid("pk_iron"), cull=False)
    elif t == "balloons":             # a bunch of balloons on strings, tied to the roof
        for i, (dx, dz, hh, mat) in enumerate(((0.0, 0.0, 1.2, "pk_cloth_red"), (0.3, 0.1, 1.0, "pk_cloth_teal"),
                                                (-0.25, 0.2, 1.05, "pk_cloth_yellow"), (0.1, -0.3, 0.95, "pk_cloth_purple"),
                                                (-0.2, -0.2, 1.3, "pk_cloth_blue"))):
            top_p = (c[0] + dx, c[1] + hh, c[2] + dz)
            rod(m, (c[0], c[1], c[2]), top_p, 0.015, "pk_iron")
            frustum(m, (top_p[0], top_p[1], top_p[2]), 0.012, 0.22, 0.25, mat, sides=6, top=False)   # (on its string)
            frustum(m, (top_p[0], top_p[1] + 0.25, top_p[2]), 0.22, 0.0, 0.2, mat, sides=6)
    elif t == "pyramid":              # a little hipped roof with a ball finial
        s = row["size"]
        hx, hz = s[0] / 2 - 0.1, s[2] / 2 - 0.1
        apex = (c[0], c[1] + 0.6, c[2])
        cs = [v_add(c, rot((sx * hx, 0.0, sz * hz), row["yaw"], 0.0)) for sx, sz in ((-1, -1), (1, -1), (1, 1), (-1, 1))]
        for i in range(4):
            a, b = cs[i], cs[(i + 1) % 4]
            nn = norm(cross(v_sub(b, a), v_sub(apex, a)))
            if nn[1] < 0:
                nn = v_scale(nn, -1.0)
            m.b.poly([a, b, apex], nn, "pk_roof_red", m.uv())
        frustum(m, apex, 0.015, 0.05, 0.25, "pk_brass", sides=6)        # (a finial spike, its point on the apex)
    elif t == "sign":                 # a name board on the roof's front edge
        f = row_face(m, row, d)
        key = text_sign(lk["name"], lk["style"], 2.2, 0.55)
        bw, bh = SIGN_SIZE[key]
        f.decal(key, f.w / 2 - bw / 2, f.w / 2 + bw / 2, row["size"][1] + 0.05, row["size"][1] + 0.05 + bh, -0.3,
                -0.24, "pk_iron")
        for a in (f.w / 2 - bw / 2 + 0.2, f.w / 2 + bw / 2 - 0.2):        # (its legs, under the board)
            f.block(a - 0.03, a + 0.03, row["size"][1], row["size"][1] + 0.05, -0.3, -0.24, "pk_iron")
    return True


# ------------------------------------------------------------------------------------------------ carts
def cart(m, row):
    """A food cart: a painted box body on an iron frame, two spoked wheels and a stand, a push handle, its name on
    both long sides (all inside the cart's box)."""
    lk = cart_look(m.name, row)
    c, s, yaw = row["pos"], row["size"], row["yaw"]
    maint = row.get("group") == "maintenance_cart"
    col = row["colour"]
    paint = {"teal": "pk_steel_teal", "red": "pk_steel_red", "yellow": "pk_steel_yellow"}.get(col, "pk_steel_grey")
    y0 = c[1] - s[1] / 2
    L, D, H = s[0], s[2], s[1]

    def P(x, y, z):
        o = rot((x, 0.0, z), yaw, 0.0)
        return (c[0] + o[0], y0 + y, c[2] + o[2])

    def bx(x0, x1, yy0, yy1, z0, z1, style):
        m.box(P((x0 + x1) / 2, (yy0 + yy1) / 2, (z0 + z1) / 2), (x1 - x0, yy1 - yy0, z1 - z0),
              solid(style) if isinstance(style, str) else style, yaw=yaw, cull=False)
    if maint:
        # a utility cart: a low body on four wheels, a cargo bed with sides, a seat back, a toolbox
        bx(-L / 2 + 0.05, L / 2 - 0.05, 0.25, 0.85, -D / 2 + 0.12, D / 2 - 0.12,
           lambda n, mid, q: "pk_steel_yellow" if n[1] > -0.7 else "pk_iron")
        for x in (-L / 2 + 0.55, L / 2 - 0.55):
            for z in (-1, 1):
                cyl_wheel(m, P(x, 0.27, z * (D / 2 - 0.1)), rot((0, 0, z), yaw, 0.0), 0.27, 0.18, spokes=False)
        bx(-L / 2 + 0.05, -L / 2 + 1.0, 0.85, H, -D / 2 + 0.05, D / 2 - 0.05, "pk_steel_yellow")      # the seat box
        bx(0.0, L / 2 - 0.05, 0.85, 0.9, -D / 2 + 0.05, D / 2 - 0.05, "pk_deck_steel")               # the bed
        for z in (-1, 1):
            bx(0.0, L / 2 - 0.05, 0.9, 1.25, z * (D / 2 - 0.05) - 0.03, z * (D / 2 - 0.05) + 0.03, "pk_steel_yellow")
        bx(L / 2 - 0.11, L / 2 - 0.05, 0.9, 1.25, -D / 2 + 0.05, D / 2 - 0.05, "pk_steel_yellow")
        bx(0.3, 1.0, 0.9, 1.25, -0.3, 0.2, "pk_steel_red")                                         # a toolbox
        bx(-L / 2 + 1.0, -L / 2 + 1.08, 0.85, H, -D / 2 + 0.05, D / 2 - 0.05, "pk_iron")
        for z in (-1, 1):
            f = row_face(m, row, (0, 0, z))
            key = text_sign(lk["name"], lk["style"], *CART_BOARD)
            bw, bh = SIGN_SIZE[key]
            f.decal(key, f.w / 2 - bw / 2, f.w / 2 + bw / 2, 0.4, 0.4 + bh,
                    -0.12, -0.1, "pk_iron")
        return True
    # body: the upper box to the cart's full size, the frame under it inset so the wheels show
    hl = L / 2
    bx(-hl, hl - 0.25, 0.55, H, -D / 2, D / 2,
       lambda n, mid, q: "pk_steel_grey" if n[1] > 0.7 else ("pk_iron" if n[1] < -0.7 else paint))
    bx(-hl + 0.1, hl - 0.35, 0.5, 0.55, -D / 2 + 0.22, D / 2 - 0.22, "pk_iron")
    bx(-hl + 0.2, -hl + 0.3, 0.0, 0.5, -0.05, 0.05, "pk_iron")                    # the stand
    bx(-hl + 0.12, -hl + 0.38, 0.0, 0.04, -0.15, 0.15, "pk_iron")
    for z in (-1, 1):
        cyl_wheel(m, P(hl - 0.75, 0.42, z * (D / 2 - 0.06)), rot((0, 0, z), yaw, 0.0), 0.42, 0.06, spokes=True)
    rod(m, P(hl - 0.75, 0.42, -D / 2 + 0.1), P(hl - 0.75, 0.42, D / 2 - 0.1), 0.05, "pk_iron")          # the axle
    for z in (-0.4, 0.4):                                                                          # the handle
        rod(m, P(hl - 0.25, 0.95, z), P(hl - 0.04, 1.0, z), 0.04, "pk_iron")
    rod(m, P(hl - 0.04, 1.0, -0.45), P(hl - 0.04, 1.0, 0.45), 0.05, "pk_wood_dark")
    # two legs under the awning's posts at the handle end (the body stops short of it)
    for z in (-1, 1):
        rod(m, P(hl - 0.06, 0.0, z * (D / 2 - 0.06)), P(hl - 0.06, H, z * (D / 2 - 0.06)), 0.06, "pk_iron")
    # a glass display window in the top of the body (2 cm proud)
    bx(-hl + 0.35, hl - 0.6, H, H + 0.02, -D / 2 + 0.2, D / 2 - 0.2,
       lambda n, mid, q: "pk_glass_dark" if n[1] > 0.7 else "pk_iron")
    for z in (-1, 1):
        f = row_face(m, row, (0, 0, z))
        key = text_sign(lk["name"], lk["style"], *CART_BOARD)
        bw, bh = SIGN_SIZE[key]
        mid_a = f.w / 2 - 0.125 * (1 if dot(f.r, rot((1, 0, 0), yaw, 0.0)) > 0 else -1)
        f.decal(key, mid_a - bw / 2, mid_a + bw / 2, 0.72, 0.72 + bh, 0.0,
                0.025, "pk_iron")
    return True


def cyl_wheel(m, c, axis, r, w, spokes=True, sides=10):
    """A wheel at c turning on `axis` (horizontal unit vector), radius r, width w."""
    up = (0.0, 1.0, 0.0)
    side = norm(cross(axis, up))
    ring = [(math.cos(2 * math.pi * (k + 0.5) / sides), math.sin(2 * math.pi * (k + 0.5) / sides)) for k in range(sides)]

    def pt(e, u, v, rr=r):
        return (c[0] + axis[0] * e * w / 2 + side[0] * u * rr, c[1] + v * rr, c[2] + axis[2] * e * w / 2 + side[2] * u * rr)
    for k in range(sides):
        (u0, v0), (u1, v1) = ring[k], ring[(k + 1) % sides]
        nrm = norm((side[0] * (u0 + u1), (v0 + v1), side[2] * (u0 + u1)))
        m.b.poly([pt(-1, u0, v0), pt(-1, u1, v1), pt(1, u1, v1), pt(1, u0, v0)], nrm, "pk_rubber", m.uv())
    if spokes:
        for e in (-1, 1):
            rim = [pt(e, u, v) for u, v in ring]
            inner = [pt(e, u, v, r * 0.82) for u, v in ring]
            nrm = v_scale(axis, e)
            for k in range(sides):
                m.b.poly([rim[k], rim[(k + 1) % sides], inner[(k + 1) % sides], inner[k]], nrm, "pk_wood_dark", m.uv())
        for k in range(0, sides, 2):
            u, v = ring[k]
            rod(m, (c[0], c[1], c[2]), pt(0, u, v, r * 0.85), 0.035, "pk_wood_dark")
        frustum(m, (c[0], c[1] - 0.06, c[2]), 0.07, 0.07, 0.12, "pk_iron", sides=6, bottom=True)
    else:
        for e in (-1, 1):
            m.b.poly([pt(e, u, v) for u, v in ring], v_scale(axis, e), "pk_iron", m.uv())


def cart_awning(m, row):
    """A cart's canopy: a striped peaked top over a flat frame, a scalloped valance all round."""
    c, s, yaw = row["pos"], row["size"], row["yaw"]
    cloth = "pk_awning_" + {"red": "red", "yellow": "yellow", "teal": "teal"}.get(row["colour"], "red")
    if row.get("group") == "maintenance_cart":
        cloth = "pk_awning_yellow"
    yb = c[1] - s[1] / 2                     # (the frame sits on the posts' tops)
    m.box((c[0], yb + 0.03, c[2]), (s[0], 0.06, s[2]), lambda n, mid, q: cloth if n[1] > 0.7 else
          ("pk_iron" if n[1] < -0.7 else cloth), yaw=yaw, cull=False)
    def P(x, y, z):
        o = rot((x, 0.0, z), yaw, 0.0)
        return (c[0] + o[0], y, c[2] + o[2])
    hx, hz = s[0] / 2, s[2] / 2
    ridge = yb + 0.06 + 0.35
    yt = yb + 0.06
    for z in (-1, 1):
        pts = [P(-hx, yt, z * hz), P(hx, yt, z * hz), P(hx, ridge, 0.0), P(-hx, ridge, 0.0)]
        nn = norm(cross(v_sub(pts[1], pts[0]), v_sub(pts[3], pts[0])))
        if nn[1] < 0:
            nn = v_scale(nn, -1.0)
        m.b.poly(pts, nn, cloth, m.uv())
    for x in (-1, 1):
        tri = [P(x * hx, yt, -hz), P(x * hx, yt, hz), P(x * hx, ridge, 0.0)]
        m.b.poly(tri, rot((x, 0, 0), yaw, 0.0), cloth, m.uv())
    for dd in ((1, 0, 0), (-1, 0, 0), (0, 0, 1), (0, 0, -1)):
        f = row_face(m, {"pos": c, "size": s, "yaw": yaw}, dd)
        valance(m, f.P(0.0, 0.0, 0.0), f.P(f.w, 0.0, 0.0), 0.16, f.n, cloth)
    return True


# ------------------------------------------------------------------------------------------------ booths, counters
def awning(m, row):
    """A game booth's top: a striped canopy, a scalloped valance round it, the game's name on a board standing on
    its front edge, prizes (blocky plush toys) hanging under its front (decoration only: no odds, no prices)."""
    c, s = row["pos"], row["size"]
    cloth = "pk_awning_" + {"yellow": "yellow", "red": "red", "teal": "teal", "purple": "purple"}.get(row["colour"],
                                                                                                    "red")
    name, style = booth_name(m.name, row["gid"])
    cloth = "pk_awning_" + {"blue": "teal"}.get(style, style)
    m.box(c, s, lambda n, mid, q: cloth if n[1] > 0.7 else ("pk_planks_dark" if n[1] < -0.7 else "pk_fascia"))
    counter = [r for r in m.data["boxes"] if r.get("gid") == row["gid"] and r.get("kind") == "counter"]
    for dd in ((1, 0, 0), (-1, 0, 0), (0, 0, 1), (0, 0, -1)):
        f = row_face(m, row, dd)
        valance(m, f.P(0.0, 0.0, 0.0), f.P(f.w, 0.0, 0.0), 0.3, f.n, cloth)
    if not counter:
        return True
    k = counter[0]
    # the front: the side of the booth the counter is on
    dx, dz = k["pos"][0] - c[0], k["pos"][2] - c[2]
    d = (1 if dx > 0 else -1, 0, 0) if abs(dx) > abs(dz) else (0, 0, 1 if dz > 0 else -1)
    f = row_face(m, row, d)
    key = text_sign(name, style, *BOOTH_BOARD)
    bw, bh = SIGN_SIZE[key]
    a = f.w / 2
    f.decal(key, a - bw / 2, a + bw / 2, s[1] + 0.12, s[1] + 0.12 + bh, -0.32, -0.26,
            "pk_iron")
    for x in (a - bw / 2 + 0.3, a + bw / 2 - 0.3):
        f.block(x - 0.04, x + 0.04, s[1], s[1] + 0.12, -0.32, -0.26, "pk_iron")
    # prizes: plush toys hanging on a rail right under the canopy, over the middle of the counter (1.1 m high, above
    # a jump: nobody stands under them, and a capsule beside the counter stays clear of them)
    kf = row_face(m, k, d)
    rail_d = -(k["size"][0] if d[0] else k["size"][2]) / 2
    yr = (c[1] - s[1] / 2) - 0.02
    top = yr - (k["pos"][1] - k["size"][1] / 2)
    rod(m, kf.P(0.3, top, rail_d), kf.P(kf.w - 0.3, top, rail_d), 0.04, "pk_iron")
    rng = _h(m.name, row["gid"], "prizes")
    a = 0.6
    mats = ("pk_plush_pink", "pk_plush_brown", "pk_plush_blue", "pk_plush_yellow", "pk_plush_green")
    while a < kf.w - 0.6:
        mat = rng.choice(mats)
        sz = rng.choice((0.28, 0.34, 0.4))
        rod(m, kf.P(a, top, rail_d), kf.P(a, top - 0.12, rail_d), 0.015, "pk_iron")
        teddy(m, kf, a, top - 0.12, rail_d, sz, mat)
        a += rng.uniform(0.55, 0.8)
    return True


def teddy(m, f, a, top, d, sz, mat):
    """A blocky plush bear hanging by its head: head, ears, body, arms, legs (all boxes)."""
    hd = sz * 0.55
    f.block(a - hd / 2, a + hd / 2, top - hd, top, d - hd / 2, d + hd / 2, mat)
    for e in (-1, 1):
        f.block(a + e * hd * 0.4 - 0.04, a + e * hd * 0.4 + 0.04, top - 0.02, top + 0.06, d - 0.03, d + 0.03, mat)
    f.block(a - 0.03, a + 0.03, top - hd * 0.55, top - hd * 0.35, d + hd / 2, d + hd / 2 + 0.025, "pk_iron")  # nose
    bw_ = sz * 0.6
    by1 = top - hd
    by0 = by1 - sz * 0.7
    f.block(a - bw_ / 2, a + bw_ / 2, by0, by1, d - bw_ * 0.4, d + bw_ * 0.4, mat)
    for e in (-1, 1):
        f.block(min(a + e * bw_ / 2, a + e * (bw_ / 2 + 0.08)), max(a + e * bw_ / 2, a + e * (bw_ / 2 + 0.08)),
                by0 + 0.08, by1 - 0.03, d - 0.05, d + 0.05, mat)
        f.block(a + e * bw_ * 0.25 - 0.05, a + e * bw_ * 0.25 + 0.05, by0 - 0.1, by0, d - 0.05, d + 0.07, mat)


def counter(m, row):
    """A counter: a plank top with a lip, panelled front and ends, a dark kick plate (all inside its box). Game
    booths' counters are painted in the booth's stripes."""
    col = row["colour"]
    c, s = row["pos"], row["size"]
    booth = row.get("group") in ("booth", "prize_shop", "shooting_gallery")
    if booth:
        name, style = booth_name(m.name, row["gid"])
        panel = "pk_booth_" + {"blue": "teal", "white": "teal"}.get(style, style)
    elif col == "wood":
        panel = "pk_wood_dark"
    elif col == "metal":
        panel = "pk_steel_grey"
    else:
        panel = "pk_steel_" + col if col in ("red", "yellow", "teal", "purple") else "pk_steel_grey"
    top = "pk_planks" if col == "wood" else "pk_steel_grey"
    H = s[1]
    m.box(c, s, lambda n, mid, q: top if n[1] > 0.7 else (None if n[1] < -0.7 else
          [(0.0, 1e9, 0.0, 0.12, "pk_iron"), (0.0, 1e9, 0.12, H - 0.08, panel), (0.0, 1e9, H - 0.08, H, top)]),
          yaw=row["yaw"])
    return True


STYLES = {"shop": shop, "shop_roof": shop_roof, "kiosk": kiosk, "kiosk_roof": kiosk_roof, "cart": cart,
          "cart_awning": cart_awning, "awning": awning, "counter": counter}
