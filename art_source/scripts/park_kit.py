"""The park's kit textures (map 3, The Park, art step 1): every tiling texture the park's models and its ground use,
painted pixel by pixel at 16 px/m (64 x 64 px = 4 x 4 m, like Riptide's and Frontlines' kits) into
art_source/textures/park/<name>.png and packed into the park's own sheet, assets/textures/park_atlas.png (the same
16 x 16 cell layout and shader as the kit atlas, so Frontlines and Riptide never change).

The look (Tavish, firm): real masonry with a visible block pattern on building outsides (sandstone, pale grey block,
buff block; never flat stucco or flat cladding), muted mid-tone weathered colours (grime, chips, soot), base walls
around #9e9886 or darker so the locked sun never blinds; the bright amusement-park colours go on trims, awnings, signs
and ride paint as faded, chipped paint (an abandoned park). Paving with joints, asphalt with worn lines, painted wood,
painted / rusty steel, corrugated or shingled roofs, overgrown lawn, wood crates, stained concrete.

A texture is painted once; delete its PNG to paint it again (or PARK_REPAINT=1 repaints them all). Zone scripts
(make_park_<zone>.py) add their own with `KIT["pk_<name>"] = painter`.
"""
import json
import math
import os
import random
import sys

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import make_building as mb   # noqa: E402
from make_building import Canvas   # noqa: E402

ROOT = mb.ROOT
KIT_DIR = os.path.join("art_source", "textures", "park")
ATLAS_ORDER = os.path.join(ROOT, "art_source", "textures", "park_atlas.json")
ATLAS_PNG = os.path.join(ROOT, "assets", "textures", "park_atlas.png")


# ------------------------------------------------------------------------------------------------ colours
def C(hexstr):
    """A palette colour by its hex (registered on first use)."""
    hexstr = hexstr.lower().lstrip("#")
    mb.PALETTE.setdefault("pk" + hexstr, hexstr)
    return "pk" + hexstr


def shade(hexstr, k):
    """The colour times k (k < 1 darker), as a palette name."""
    hexstr = hexstr.lstrip("#")
    r, g, b = (int(hexstr[i:i + 2], 16) for i in (0, 2, 4))
    return C("%02x%02x%02x" % tuple(max(0, min(255, round(c * k))) for c in (r, g, b)))


def mix(a, b, t):
    a, b = a.lstrip("#"), b.lstrip("#")
    ca = [int(a[i:i + 2], 16) for i in (0, 2, 4)]
    cb = [int(b[i:i + 2], 16) for i in (0, 2, 4)]
    return "%02x%02x%02x" % tuple(round(x + (y - x) * t) for x, y in zip(ca, cb))


# Base colours (mid-tone, weathered; nothing brighter than the sandstone at about #a09378 on a building).
SAND, GREY, BUFF, BRICK = "6a6253", "6e6d68", "6b6356", "784b3e"   # muted: the locked sun lifts a lit wall ~1.6x (lit sand ~#ac9e88)
CONC, CONC_DARK = "8a8780", "6c6a64"
WOOD, WOOD_DARK, WOOD_GREY = "6e573f", "4c3b2b", "7d7568"
PAINT = {   # faded amusement-park paint (ride steel, booths, trims, awnings)
    "red": "93473a", "yellow": "b08b3a", "teal": "3f7c78", "purple": "6a5580", "blue": "566f86", "grey": "7b7e7f",
    "white": "aaa596", "green": "5b7a4a", "orange": "a9663a",
}
SIDING = {  # painted boards on walls: duller than ride paint
    "teal": "4f7874", "purple": "5d4f68", "yellow": "9a8248", "red": "844a3e", "white": "a19c8e", "green": "5f7350",
}
RUST, RUST_DARK = "7a4a2c", "5a3521"
IRON, IRON_DARK = "3e4043", "2a2b2d"


# ------------------------------------------------------------------------------------------------ helpers
def streaks(c, colours, n, rng, starts=(63,), length=(4, 14)):
    """Grime or rust running down from a line (or from anywhere)."""
    for _ in range(n):
        x = rng.randrange(c.w)
        y = rng.choice(starts) if rng.random() < 0.7 else rng.randrange(c.h)
        col = rng.choice(colours)
        for k in range(rng.randrange(*length)):
            if rng.random() < 0.85:
                c.put(x, y - k, col)
            if rng.random() < 0.08:
                x = (x + rng.choice((-1, 1))) % c.w


def soot_bottom(c, base, rng, rows=10, strength=0.5):
    """Splash grime along the bottom (walls stand in dirt)."""
    dark = shade(base, 0.82)
    darker = shade(base, 0.72)
    for y in range(rows):
        p = strength * (1 - y / rows)
        for x in range(c.w):
            if rng.random() < p:
                c.put(x, y, darker if rng.random() < 0.4 else dark)


def chips(c, colours, n, rng, size=(1, 3)):
    """Chipped paint: small patches of what's under it."""
    for _ in range(n):
        x, y = rng.randrange(c.w), rng.randrange(c.h)
        w, h = rng.randint(*size), rng.randint(*size)
        col = rng.choice(colours)
        for yy in range(h):
            for xx in range(w):
                if rng.random() < 0.8:
                    c.put((x + xx) % c.w, (y + yy) % c.h, col)


def weeds(c, rng, joints, n=30):
    """Grass and moss coming up in the joints (the park has been shut for years)."""
    greens = [C("5a6b3a"), C("4b5c31"), C("6c7a45")]
    for _ in range(n):
        x, y = rng.choice(joints)
        for k in range(rng.randint(1, 4)):
            c.put(x + rng.choice((-1, 0, 1)) if k else x, y + (k if rng.random() < 0.5 else 0), rng.choice(greens))


# ------------------------------------------------------------------------------------------------ masonry
def blocks(base, bw=8, bh=4, joint=0.64, soot=True):
    def paint(rng):
        """Masonry: blocks (bw x bh px, staggered), dark joints, a few blocks a shade off, soot at the foot, stains
        running from the joints, a few chips."""
        c = Canvas(64, 64, C(base))
        c.noise(0, 0, 64, 64, [shade(base, 0.93), shade(base, 1.06)], 0.14, rng)
        for _ in range(14):
            bx = rng.randrange(64 // bw) * bw + (bw // 2 if rng.random() < 0.5 else 0)
            by = rng.randrange(64 // bh) * bh
            col = rng.choice([shade(base, 0.9), shade(base, 1.07), shade(base, 0.95)])
            c.rect(bx + 1, by + 1, bx + bw, by + bh, col)
            for xx in range(bx + 1, bx + bw):
                for yy in range(by + 1, by + bh):
                    c.put(xx % 64, yy, col)
        j = shade(base, joint)
        for row in range(64 // bh):
            y = row * bh
            for x in range(64):
                c.put(x, y, j)
            off = bw // 2 if row % 2 else 0
            for x in range(off, 64 + off, bw):
                for k in range(bh):
                    c.put(x % 64, y + k, j)
        streaks(c, [shade(base, 0.8), shade(base, 0.86)], 10, rng, starts=(63, 47, 31), length=(3, 12))
        chips(c, [shade(base, 0.78), shade(base, 1.1)], 6, rng)
        if soot:
            soot_bottom(c, base, rng, rows=10, strength=0.45)
        return c
    return paint


def bricks(base):
    def paint(rng):
        """Red brick, stretcher bond (25 x 7.5 cm courses would be sub-pixel: 50 x 19 cm reads as brick here)."""
        c = blocks(base, bw=8, bh=3, joint=0.66)(rng)
        for _ in range(16):            # burnt headers and paler bricks
            x, y = rng.randrange(8) * 8, rng.randrange(21) * 3
            c.rect(x + 1, y + 1, x + 8, y + 3, rng.choice([shade(base, 0.82), shade(base, 1.12)]))
        return c
    return paint


def conc_block(base):
    return blocks(base, bw=16, bh=8, joint=0.75)


def plinth(rng):
    """The dark, splashed concrete base along a wall's foot."""
    c = Canvas(64, 64, C(CONC_DARK))
    c.noise(0, 0, 64, 64, [shade(CONC_DARK, 0.9), shade(CONC_DARK, 1.1)], 0.25, rng)
    for x in (0, 32):
        for y in range(64):
            c.put(x, y, shade(CONC_DARK, 0.8))
    c.blotch([shade(CONC_DARK, 0.85), C("5b5a4b")], 8, rng, size=(2, 4))
    return c


def coping(rng):
    """Concrete coping and sills: pale, stained, a joint every metre."""
    c = Canvas(64, 64, C("8f8c84"))
    c.noise(0, 0, 64, 64, [C("85827a"), C("989590")], 0.2, rng)
    for x in range(0, 64, 16):
        for y in range(64):
            c.put(x, y, C("6e6c66"))
    c.blotch([C("7a776f"), C("6f6c64")], 8, rng, size=(2, 4))
    return c


# ------------------------------------------------------------------------------------------------ wood
def siding(base, board=4, vertical=False):
    def paint(rng):
        """Painted weatherboards (25 cm), dark gaps, the paint peeling to grey wood, nail lines, grime from below."""
        c = Canvas(64, 64, C(base))
        c.noise(0, 0, 64, 64, [shade(base, 0.92), shade(base, 1.06)], 0.12, rng)
        gap = shade(base, 0.6)
        for k in range(0, 64, board):
            for t in range(64):
                if vertical:
                    c.put(k, t, gap)
                else:
                    c.put(t, k, gap)
                    if rng.random() < 0.1:
                        c.put(t, k + 1, shade(base, 0.85))
        for _ in range(9):             # peeled paint: bare grey wood
            x, y = rng.randrange(64), rng.randrange(64)
            for k in range(rng.randint(2, 7)):
                for t in range(rng.randint(1, 2)):
                    c.put((x + k) % 64 if not vertical else (x + t) % 64,
                          (y + t) % 64 if not vertical else (y + k) % 64, rng.choice([C(WOOD_GREY), C("6f675b")]))
        for x in range(0, 64, 16):     # nail lines (studs behind)
            for y in range(1, 64, board):
                c.put(x + 1 if not vertical else (y + 2) % 64, y + 1 if not vertical else x + 1, shade(base, 0.75))
        streaks(c, [shade(base, 0.82)], 6, rng)
        soot_bottom(c, base, rng, rows=6, strength=0.25)
        return c
    return paint


def planks(base, board=3):
    def paint(rng):
        """Deck boards: grey-brown, a board every 19 cm, staggered butt joints, worn paths, a few dark knots."""
        c = Canvas(64, 64, C(base))
        c.noise(0, 0, 64, 64, [shade(base, 0.9), shade(base, 1.08)], 0.18, rng)
        for k, y in enumerate(range(0, 64, board)):
            col = rng.choice([shade(base, 0.94), shade(base, 1.04), C(base)])
            c.rect(0, y + 1, 64, y + board, col)
            for x in range(64):
                c.put(x, y, shade(base, 0.62))
            j = (k * 23) % 64
            for t in range(board):
                c.put(j, y + t, shade(base, 0.62))
                c.put((j + 32) % 64, y + t, shade(base, 0.62))
        for _ in range(8):
            c.put(rng.randrange(64), rng.randrange(64), shade(base, 0.55))
        return c
    return paint


def crate(rng):
    """A wooden shipping crate's side: a frame of boards, planks across, a diagonal brace, stencil-free."""
    base = "7a6346"
    c = Canvas(64, 64, C(base))
    c.noise(0, 0, 64, 64, [shade(base, 0.9), shade(base, 1.07)], 0.15, rng)
    for y in range(0, 64, 4):
        for x in range(64):
            c.put(x, y, shade(base, 0.7))
    dark = shade(base, 0.8)
    for k in range(64):                 # the brace
        for t in range(3):
            c.put((k + t) % 64, k, dark)
    for x0, y0, x1, y1 in ((0, 0, 64, 4), (0, 60, 64, 64), (0, 0, 4, 64), (60, 0, 64, 64)):
        c.rect(x0, y0, x1, y1, shade(base, 0.86))
    for x, y in ((2, 2), (61, 2), (2, 61), (61, 61)):
        c.put(x, y, C(IRON))
    return c


# ------------------------------------------------------------------------------------------------ metal
def steel(base, panel=16, rivets=True):
    def paint(rng):
        """Painted steel: panel seams, rivets, the paint faded and chipped to dark primer and rust, rust streaks."""
        c = Canvas(64, 64, C(base))
        c.noise(0, 0, 64, 64, [shade(base, 0.92), shade(base, 1.07)], 0.1, rng)
        seam = shade(base, 0.72)
        for k in range(0, 64, panel):
            for t in range(64):
                c.put(k, t, seam)
        for t in range(64):
            c.put(t, 0, seam)
        if rivets:
            for k in range(0, 64, panel):
                for t in range(2, 64, 4):
                    c.put(k + 1, t, shade(base, 1.15))
        chips(c, [C(RUST), C("4a4440"), C(RUST_DARK)], 14, rng)
        streaks(c, [C(RUST), shade(base, 0.8)], 8, rng, starts=(63, 31), length=(3, 12))
        return c
    return paint


def corrugated(base, rib=4):
    def paint(rng):
        """Corrugated sheeting: a rib every 25 cm, lap joints every 2 m, rust at the laps and the foot."""
        c = Canvas(64, 64, C(base))
        for y in range(64):
            for x in range(64):
                m = x % rib
                if m == 0:
                    c.put(x, y, shade(base, 0.74))
                elif m == rib // 2:
                    c.put(x, y, shade(base, 1.12))
        c.noise(0, 0, 64, 64, [shade(base, 0.9), shade(base, 1.05)], 0.06, rng)
        for x in range(64):
            c.put(x, 32, shade(base, 0.68))
        streaks(c, [C(RUST), C(RUST_DARK)], 12, rng, starts=(32, 63), length=(3, 12))
        c.blotch([C(RUST), shade(base, 0.8)], 8, rng, size=(2, 4))
        soot_bottom(c, base, rng, rows=5, strength=0.35)
        return c
    return paint


def fence_panel(rng):
    """The perimeter and yard fence: galvanised corrugated panels between posts (opaque, as its collision is)."""
    base = "7d8180"
    c = corrugated(base, rib=4)(rng)
    for x in (0, 1, 32, 33):           # posts every 2 m
        for y in range(64):
            c.put(x, y, C("55595b"))
    for y in (6, 7, 56, 57):           # rails
        for x in range(64):
            c.put(x, y, C("6a6e70"))
    return c


def diamond_plate(base):
    def paint(rng):
        """Steel floor plate with a raised tread, scuffed, rust in the low spots."""
        c = Canvas(64, 64, C(base))
        for y in range(64):
            for x in range(64):
                if (x % 4 == 0 and y % 4 == 0) or (x % 4 == 2 and y % 4 == 2):
                    c.put(x, y, shade(base, 1.15))
        c.noise(0, 0, 64, 64, [shade(base, 0.88), shade(base, 1.05)], 0.06, rng)
        for x in range(64):
            c.put(x, 0, shade(base, 0.7))
        for y in range(64):
            c.put(0, y, shade(base, 0.7))
            c.put(32, y, shade(base, 0.7))
        c.blotch([C(RUST), shade(base, 0.8)], 8, rng, size=(2, 4))
        return c
    return paint


def rust(rng):
    c = Canvas(64, 64, C(RUST))
    c.noise(0, 0, 64, 64, [C(RUST_DARK), C("8a5634"), C("6b3f25")], 0.35, rng)
    c.blotch([C("3a2c22"), C("8f5d3a")], 14, rng, size=(2, 5))
    return c


def iron(rng):
    """Dark steel: frames, door and window frames, under things."""
    c = Canvas(64, 64, C(IRON))
    c.noise(0, 0, 64, 64, [C(IRON_DARK), C("4a4c50")], 0.12, rng)
    c.blotch([C(RUST_DARK)], 4, rng, size=(2, 3))
    return c


def frame(rng):
    """Painted door and window frames: dark green-grey gloss gone dull, worn to wood at the edges."""
    base = "3d4640"
    c = Canvas(64, 64, C(base))
    c.noise(0, 0, 64, 64, [shade(base, 0.85), shade(base, 1.15)], 0.12, rng)
    chips(c, [C(WOOD_DARK), C("5d5346")], 10, rng, size=(1, 2))
    return c


def shutter(base):
    def paint(rng):
        """A roller shutter pulled down over a shop front: a slat every 8 cm, faded paint, grime and dents."""
        c = Canvas(64, 64, C(base))
        for y in range(64):
            col = shade(base, 0.8) if y % 2 == 0 else shade(base, 1.04 if y % 4 == 1 else 0.96)
            for x in range(64):
                c.put(x, y, col)
        c.noise(0, 0, 64, 64, [shade(base, 0.86), shade(base, 1.08)], 0.08, rng)
        streaks(c, [C(RUST), shade(base, 0.7)], 10, rng, starts=(63, 40), length=(4, 16))
        c.blotch([shade(base, 0.75), C(RUST)], 6, rng, size=(2, 4))
        return c
    return paint


def stripes(a, b, width=8, vertical=True, scallop=False):
    def paint(rng):
        """Painted stripes (awning canvas, booth boards; 50 cm): each stripe a faded flat coat with only its own soft
        mottling (never the other colour sprinkled over it), a few chips down to grey primer, grime running down."""
        c = Canvas(64, 64, C(a))
        for y in range(64):
            for x in range(64):
                k = x if vertical else y
                col = b if (k // width) % 2 else a
                v = rng.random()
                c.put(x, y, shade(col, 0.95) if v < 0.1 else (shade(col, 1.03) if v < 0.16 else C(col)))
        primer = C("6b675d")
        chips(c, [primer, shade(b, 0.82)], 5, rng, size=(1, 2))
        streaks(c, [shade(a, 0.86), shade(b, 0.86)], 8, rng, starts=(63,), length=(6, 20))
        for x in range(64):        # a darker grubby band at the foot
            for y in range(4):
                if rng.random() < 0.35 - y * 0.08:
                    k = x if vertical else y
                    c.put(x, y, shade(b if (k // width) % 2 else a, 0.82))
        if scallop:
            for x in range(64):
                if x % 8 in (0, 7):
                    c.put(x, 0, C(IRON_DARK))
        return c
    return paint


# ------------------------------------------------------------------------------------------------ roofs
def roof_tar(rng):
    """A flat roof: grey bitumen felt with lapped seams, gravel, puddle stains, moss."""
    base = "5f5e5b"
    c = Canvas(64, 64, C(base))
    c.noise(0, 0, 64, 64, [shade(base, 0.85), shade(base, 1.15), C("6e6c66")], 0.3, rng)
    for y in (0, 16, 32, 48):
        for x in range(64):
            c.put(x, y, shade(base, 0.75))
    c.blotch([shade(base, 0.8), C("4e5a3a"), shade(base, 0.88)], 12, rng, size=(3, 7))
    return c


def roof_corr(base):
    def paint(rng):
        """A corrugated metal roof seen from above: ribs, rust at the laps, bird mess."""
        c = corrugated(base, rib=4)(rng)
        for _ in range(10):
            c.put(rng.randrange(64), rng.randrange(64), C("b9b5aa"))
        return c
    return paint


def shingles(base):
    def paint(rng):
        """Asphalt shingles: staggered tabs, a few missing, moss."""
        c = Canvas(64, 64, C(base))
        c.noise(0, 0, 64, 64, [shade(base, 0.85), shade(base, 1.12)], 0.25, rng)
        for row in range(16):
            y = row * 4
            for x in range(64):
                c.put(x, y, shade(base, 0.65))
            off = 4 if row % 2 else 0
            for x in range(off, 64, 8):
                for k in range(4):
                    c.put(x % 64, y + k, shade(base, 0.7))
        for _ in range(6):
            x, y = rng.randrange(8) * 8, rng.randrange(16) * 4
            c.rect(x + 1, y + 1, x + 8, y + 4, C(WOOD_DARK))
        c.blotch([C("4e5a3a"), C("5d6a42")], 6, rng, size=(2, 4))
        return c
    return paint


def fascia(base):
    def paint(rng):
        """A roof edge or canopy fascia: painted board, faded, a darker drip line along the bottom."""
        c = Canvas(64, 64, C(base))
        c.noise(0, 0, 64, 64, [shade(base, 0.9), shade(base, 1.06)], 0.1, rng)
        for x in range(64):
            for y in (0, 1):
                c.put(x, y, shade(base, 0.72))
        chips(c, [C(WOOD_GREY), shade(base, 0.8)], 8, rng)
        streaks(c, [shade(base, 0.8)], 6, rng)
        return c
    return paint


# ------------------------------------------------------------------------------------------------ concrete, inside
def concrete(base, board=False):
    def paint(rng):
        """Weathered concrete: blotchy, water stains running down, joints every 2 m, a few cracks."""
        c = Canvas(64, 64, C(base))
        c.noise(0, 0, 64, 64, [shade(base, 0.92), shade(base, 1.06)], 0.25, rng)
        c.blotch([shade(base, 0.88), shade(base, 1.05)], 14, rng, size=(3, 7))
        for k in (0, 32):
            for t in range(64):
                c.put(k, t, shade(base, 0.76))
                c.put(t, k, shade(base, 0.8))
        if board:
            for y in range(0, 64, 3):
                for x in range(64):
                    if rng.random() < 0.6:
                        c.put(x, y, shade(base, 0.9))
        for _ in range(3):
            x, y = rng.randrange(64), rng.randrange(64)
            for k in range(rng.randint(6, 14)):
                c.put(x % 64, y % 64, shade(base, 0.7))
                x += rng.choice((0, 1, 1))
                y += rng.choice((-1, 0, 1))
        streaks(c, [shade(base, 0.82), C("6d6a5e")], 10, rng, starts=(63, 31), length=(4, 16))
        return c
    return paint


def conc_floor(rng):
    base = "838078"
    c = concrete(base)(rng)
    c.blotch([C("6f6b60"), C("767367")], 10, rng, size=(3, 8))     # oil and water stains
    return c


def plaster(base):
    def paint(rng):
        """Painted plaster inside: grubby, damp patches, flaking near the floor, a dark skirting stripe."""
        c = Canvas(64, 64, C(base))
        c.noise(0, 0, 64, 64, [shade(base, 0.94), shade(base, 1.04)], 0.15, rng)
        c.blotch([shade(base, 0.86), C("8a8470")], 10, rng, size=(3, 7))
        chips(c, [shade(base, 0.78), C("8f8a7d")], 6, rng, size=(1, 3))
        soot_bottom(c, base, rng, rows=8, strength=0.3)
        return c
    return paint


def wallpaper(rng):
    """The Haunted House's rooms: faded, peeling damask (spooky-fun, not gory)."""
    base = "4b3f4f"
    c = Canvas(64, 64, C(base))
    pat = shade(base, 1.25)
    for y in range(64):
        for x in range(64):
            cx, cy = x % 16, y % 16
            if abs(cx - 8) + abs(cy - 8) in (5,) or (cx == 8 and cy % 4 == 0):
                c.put(x, y, pat)
    c.noise(0, 0, 64, 64, [shade(base, 0.85), shade(base, 1.1)], 0.12, rng)
    chips(c, [C("6f655a"), C("5a5248")], 12, rng, size=(2, 5))
    soot_bottom(c, base, rng, rows=10, strength=0.4)
    return c


def ceiling(rng):
    """Ceiling tiles (60 cm) in a grid, water-stained, a few missing."""
    base = "8b877c"
    c = Canvas(64, 64, C(base))
    c.noise(0, 0, 64, 64, [shade(base, 0.95), shade(base, 1.04)], 0.2, rng)
    for k in range(0, 64, 8):
        for t in range(64):
            c.put(k, t, C("6a675f"))
            c.put(t, k, C("6a675f"))
    for _ in range(3):
        x, y = rng.randrange(8) * 8, rng.randrange(8) * 8
        c.rect(x + 1, y + 1, x + 8, y + 8, C("2e2d2a"))
    c.blotch([C("7d7260"), C("766c5b")], 6, rng, size=(3, 6))
    return c


def lino(rng):
    """Worn floor tiles (50 cm) inside: two greys, scuffed."""
    a, b = "77746c", "6b6861"
    c = Canvas(64, 64, C(a))
    for y in range(64):
        for x in range(64):
            if ((x // 8) + (y // 8)) % 2:
                c.put(x, y, C(b))
    c.noise(0, 0, 64, 64, [C("5f5c56"), C("828077")], 0.12, rng)
    c.blotch([C("5a5750")], 8, rng, size=(2, 6))
    return c


# ------------------------------------------------------------------------------------------------ ground
def paving(rng, base="8a857a"):
    """The park's paving: 50 cm concrete flags in rows, dark joints with weeds, cracked and sunken ones."""
    c = Canvas(64, 64, C(base))
    c.noise(0, 0, 64, 64, [shade(base, 0.93), shade(base, 1.06)], 0.2, rng)
    joints = []
    for row in range(8):
        for col in range(8):
            x0, y0 = col * 8, row * 8
            k = rng.choice([0.92, 0.97, 1.0, 1.03, 1.06])
            if k != 1.0:
                for y in range(y0 + 1, y0 + 8):
                    for x in range(x0 + 1, x0 + 8):
                        if rng.random() < 0.85:
                            c.put(x, y, shade(base, k))
    for k in range(0, 64, 8):
        for t in range(64):
            c.put(k, t, shade(base, 0.68))
            c.put(t, k, shade(base, 0.68))
            joints += [(k, t), (t, k)]
    for _ in range(4):                  # cracks
        x, y = rng.randrange(64), rng.randrange(64)
        for k in range(rng.randint(4, 9)):
            c.put(x % 64, y % 64, shade(base, 0.62))
            x += rng.choice((1, 1, 0))
            y += rng.choice((-1, 0, 1))
    weeds(c, rng, joints, 26)
    c.blotch([shade(base, 0.85), C("706b5f")], 6, rng, size=(2, 5))
    return c


def paving_b(rng):
    return paving(rng)


def path_pavers(base="8a7262"):
    def paint(rng):
        """The walkways: warm clay block pavers laid in a running bond across the path (each 6 x 3 px with its joint,
        ~37 x 19 cm), every block a shade off its neighbours, sand in the joints, faded, a few weeds and chips."""
        c = Canvas(64, 64, C(base))
        joint = shade(base, 0.72)
        tones = [shade(base, 0.9), shade(base, 0.96), C(base), shade(base, 1.05), shade(base, 1.1), C("8d7a6a")]
        for row in range(64 // 4):
            y0 = row * 4
            off = 0 if row % 2 == 0 else 4
            for bx in range(-8 + off, 64, 8):
                col = rng.choice(tones)
                for y in range(y0, y0 + 4):
                    for x in range(bx, bx + 8):
                        edge = y == y0 + 3 or x == bx + 7
                        c.put(x % 64, y, joint if edge else col)
        c.noise(0, 0, 64, 64, [shade(base, 0.86), shade(base, 1.08)], 0.06, rng)
        weeds(c, rng, [(rng.randrange(8) * 8 + 7, rng.randrange(64)) for _ in range(14)], 6)
        c.blotch([shade(base, 0.84), C("6f685d")], 4, rng, size=(2, 4))
        return c
    return paint


def asphalt(base="47484a"):
    def paint(rng):
        """Asphalt: dark, grainy, patched, cracked, a weed in a crack."""
        c = Canvas(64, 64, C(base))
        c.noise(0, 0, 64, 64, [shade(base, 0.82), shade(base, 1.18), C("555654")], 0.35, rng)
        c.blotch([shade(base, 0.85), shade(base, 1.12)], 10, rng, size=(3, 8))
        cracks = []
        for _ in range(5):
            x, y = rng.randrange(64), rng.randrange(64)
            for k in range(rng.randint(8, 20)):
                c.put(x % 64, y % 64, C("26272a"))
                cracks.append((x % 64, y % 64))
                x += rng.choice((0, 1, 1))
                y += rng.choice((-1, 0, 1, 1))
        weeds(c, rng, cracks, 8)
        return c
    return paint


def lawn(base="5c6a3c"):
    def paint(rng):
        """Overgrown grass: tufts of two greens, dry straw patches, a few weeds and clover."""
        c = Canvas(64, 64, C(base))
        c.noise(0, 0, 64, 64, [shade(base, 0.85), shade(base, 1.12), C("6b743f"), C("4f5d33")], 0.45, rng)
        c.blotch([C("7f7b4c"), C("8a8352"), C("75703f")], 10, rng, size=(3, 8))
        c.blotch([C("4a5a30"), C("566a35")], 10, rng, size=(2, 5))
        for _ in range(12):
            c.put(rng.randrange(64), rng.randrange(64), rng.choice([C("a59a6a"), C("8f8a4f")]))
        return c
    return paint


def mud(rng):
    """The lake bed: silt."""
    base = "5a5344"
    c = Canvas(64, 64, C(base))
    c.noise(0, 0, 64, 64, [shade(base, 0.88), shade(base, 1.1)], 0.3, rng)
    c.blotch([C("4c463a"), C("635b4a")], 10, rng, size=(3, 7))
    return c


def line_paint(base):
    def paint(rng):
        """Road paint, worn through to the tarmac in places."""
        c = Canvas(64, 64, C(base))
        c.noise(0, 0, 64, 64, [shade(base, 0.9), C("5a5a58"), C("6f6f6b")], 0.2, rng)
        return c
    return paint


# ------------------------------------------------------------------------------------------------ plants, rock, water
def leaves(base, dark=0.7):
    def paint(rng):
        """Leaves: clumps of light and dark green, gaps of shadow (bushes are walk-through: they look it)."""
        c = Canvas(64, 64, C(base))
        for _ in range(260):
            x, y = rng.randrange(64), rng.randrange(64)
            col = rng.choice([shade(base, 1.18), shade(base, 1.08), shade(base, 0.9)])
            for dx, dy in ((0, 0), (1, 0), (0, 1), (-1, 0), (0, -1)):
                c.put((x + dx) % 64, (y + dy) % 64, col)
        for _ in range(140):
            c.put(rng.randrange(64), rng.randrange(64), shade(base, dark))
        for _ in range(10):
            c.put(rng.randrange(64), rng.randrange(64), C("7c6e45"))
        return c
    return paint


def rock(rng):
    """The rides' themed rockwork: sculpted concrete painted as layered sandstone, weathered: uneven strata, dark
    cracks between them, sun-faded tops, green-black damp streaks."""
    base = "7b6c58"
    c = Canvas(64, 64, C(base))
    y = 0
    while y < 64:
        h = rng.randint(4, 9)
        col = rng.choice([shade(base, 0.9), C(base), shade(base, 1.06), C("837563"), C("706352")])
        for yy in range(y, min(64, y + h)):
            for x in range(64):
                c.put(x, yy, col)
        wob = 0
        for x in range(64):
            wob = max(-1, min(1, wob + rng.choice((-1, 0, 0, 1))))
            yy = (y + h - 1 + wob) % 64
            c.put(x, yy, shade(base, 0.62))
        y += h
    c.noise(0, 0, 64, 64, [shade(base, 0.86), shade(base, 1.1), C("6e6250")], 0.25, rng)
    for _ in range(8):
        x, yy = rng.randrange(64), rng.randrange(64)
        for k in range(rng.randint(4, 10)):
            c.put(x % 64, yy % 64, shade(base, 0.55))
            x += rng.choice((-1, 0, 1))
            yy += 1
    streaks(c, [shade(base, 0.78), C("55603a")], 8, rng)
    return c


def water(base="2e4f5c"):
    def paint(rng):
        """Still water: dark, a few lighter ripples, scum at the edges."""
        c = Canvas(64, 64, C(base))
        c.noise(0, 0, 64, 64, [shade(base, 0.9), shade(base, 1.1)], 0.2, rng)
        for _ in range(30):
            x, y = rng.randrange(64), rng.randrange(64)
            for k in range(rng.randint(2, 6)):
                c.put((x + k) % 64, y, shade(base, 1.3))
        c.blotch([C("3e5a45"), C("4b5f4a")], 4, rng, size=(2, 4))
        return c
    return paint


def pool_tiles(rng):
    """A drained-looking pool's tiles under green water."""
    base = "4c7779"
    c = Canvas(64, 64, C(base))
    for k in range(0, 64, 4):
        for t in range(64):
            c.put(k, t, shade(base, 0.8))
            c.put(t, k, shade(base, 0.8))
    c.blotch([C("556b4a"), C("4a6045")], 12, rng, size=(3, 7))
    return c


# ------------------------------------------------------------------------------------------------ vehicles, props
def car_paint(base):
    def paint(rng):
        """A car's body: faded paint, a darker swage line, rust round the arches, grime."""
        c = Canvas(64, 64, C(base))
        c.noise(0, 0, 64, 64, [shade(base, 0.92), shade(base, 1.06)], 0.1, rng)
        for x in range(64):
            c.put(x, 40, shade(base, 0.8))
        chips(c, [C(RUST), C(RUST_DARK)], 12, rng)
        soot_bottom(c, base, rng, rows=8, strength=0.4)
        return c
    return paint


def glass_dark(rng):
    """Dirty dark glass (vehicle windows out of reach of breaking: painted on)."""
    base = "2b3439"
    c = Canvas(64, 64, C(base))
    for k in range(64):
        for t in range(2):
            c.put((k + t + 8) % 64, k, C("44525a"))
    c.noise(0, 0, 64, 64, [C("3a4247"), C("232a2e")], 0.15, rng)
    c.blotch([C("4f5552")], 6, rng, size=(2, 4))
    return c


def rubber(rng):
    base = "2c2c2e"
    c = Canvas(64, 64, C(base))
    c.noise(0, 0, 64, 64, [C("232325"), C("3a3a3c")], 0.2, rng)
    return c


def tyres(rng):
    """A wall of old tyres, stacked and painted red and white in turn (the go-kart track)."""
    c = Canvas(64, 64, C("2b2b2d"))
    for row in range(5):
        cy = row * 13 + 6
        for col in range(5):
            cx = col * 13 + (6 if row % 2 == 0 else 12)
            paint_col = C("8f4639") if (row + col) % 2 else C("9d988b")
            for y in range(64):
                for x in range(64):
                    d = math.hypot(((x - cx + 32) % 64) - 32, y - cy)
                    if d < 6.4:
                        c.put(x, y, C("1e1e20") if d < 2.6 else (paint_col if d < 3.6 else C("3a3a3c")))
    c.noise(0, 0, 64, 64, [C("232325"), C("454547")], 0.08, rng)
    return c


def soil(rng):
    base = "4f4434"
    c = Canvas(64, 64, C(base))
    c.noise(0, 0, 64, 64, [shade(base, 0.85), shade(base, 1.15), C("5a6b3a")], 0.35, rng)
    return c


def brass(rng):
    """The carousel's poles: brass twisted with red paint (a barber-pole spiral), tarnished."""
    c = Canvas(64, 64, C("9a8445"))
    for y in range(64):
        for x in range(64):
            if ((x + y) // 4) % 3 == 0:
                c.put(x, y, C("7e3a30"))
    c.noise(0, 0, 64, 64, [C("6f6a45"), C("a99355")], 0.15, rng)
    return c


def carousel_panel(rng):
    """The carousel's centre drum: purple panels framed in tarnished gold, an oval mirror in each, flaking."""
    base = PAINT["purple"]
    c = Canvas(64, 64, C(base))
    gold = C("9a8445")
    for k in range(0, 64, 16):
        c.rect(k, 0, k + 2, 64, gold)
    for y in (0, 1, 62, 63):
        for x in range(64):
            c.put(x, y, gold)
    for k in range(0, 64, 16):
        cx = k + 9
        for y in range(16, 48):
            for x in range(k + 3, k + 16):
                if ((x - cx) / 5.5) ** 2 + ((y - 32) / 13.0) ** 2 <= 1.0:
                    c.put(x, y, C("6f7a7d") if ((x - cx) / 4.5) ** 2 + ((y - 32) / 11.5) ** 2 <= 1.0 else gold)
    chips(c, [C("4a4040"), C("8a8270")], 10, rng)
    return c


def horse(rng):
    """A carousel horse's paint: cream, a red saddle cloth, chipped to grey filler."""
    base = "a29a86"
    c = Canvas(64, 64, C(base))
    c.noise(0, 0, 64, 64, [shade(base, 0.92), shade(base, 1.05)], 0.12, rng)
    c.rect(20, 20, 44, 44, C(PAINT["red"]))
    c.rect(20, 20, 44, 22, C("9a8445"))
    chips(c, [C("6f6a62"), C("5a554e")], 16, rng)
    return c


def clock(rng):
    """The clock tower's face: cream dial, dark hour marks and hands stopped at ten to six, a gilt rim, grime."""
    c = Canvas(64, 64, C("8f7a3e"))
    for y in range(64):
        for x in range(64):
            d = math.hypot(x - 31.5, y - 31.5)
            if d < 27:
                c.put(x, y, C("aaa391"))
            elif d < 30:
                c.put(x, y, C("9a8445"))
    for k in range(12):
        a = 2 * math.pi * k / 12
        for r in range(21, 25 if k % 3 else 26):
            c.put(round(31.5 + r * math.cos(a)), round(31.5 + r * math.sin(a)), C("2c2a26"))
    for r in range(0, 15):                 # hour hand to ten to six: hour near 6 (down), minute to 10 (upper left)
        a = math.radians(-90 - 25)
        c.put(round(31.5 + r * math.cos(a)), round(31.5 + r * math.sin(a)), C("2c2a26"))
    for r in range(0, 21):
        a = math.radians(150)
        c.put(round(31.5 + r * math.cos(a)), round(31.5 + r * math.sin(a)), C("2c2a26"))
    c.noise(0, 0, 64, 64, [C("8a8270"), C("7d7562")], 0.06, rng)
    return c


def coaster_track(rng):
    """A coaster's track from above: two rails on a red spine, cross ties every 50 cm."""
    base = PAINT["red"]
    c = steel(base, panel=64, rivets=False)(rng)
    for y in range(0, 64, 8):
        for x in range(64):
            c.put(x, y, C(IRON))
            c.put(x, y + 1, C(IRON))
    for x in (14, 15, 48, 49):
        for y in range(64):
            c.put(x, y, C("8b8d8c"))
    return c


def chain(rng):
    c = Canvas(64, 64, C("4a4c4e"))
    for y in range(64):
        if y % 4 == 0:
            for x in range(64):
                c.put(x, y, C("2a2b2d"))
    c.blotch([C(RUST)], 8, rng, size=(2, 3))
    return c


def picket(base):
    def paint(rng):
        """A low painted picket fence (the kiddie land's), faded and missing paint."""
        c = Canvas(64, 64, C(base))
        for x in range(64):
            if x % 4 == 3:
                for y in range(64):
                    c.put(x, y, shade(base, 0.62))
        for y in (12, 13, 44, 45):
            for x in range(64):
                c.put(x, y, shade(base, 0.8))
        chips(c, [C(WOOD_GREY)], 16, rng)
        return c
    return paint


# ------------------------------------------------------------------------------------------------ the town outside
def town_facade(base, glass="3c4448", frame_col="6a665e"):
    def paint(rng):
        """A building far outside the fence: its wall and a grid of windows (2 across, a floor every 4 m)."""
        c = Canvas(64, 64, C(base))
        c.noise(0, 0, 64, 64, [shade(base, 0.92), shade(base, 1.05)], 0.1, rng)
        for wx in (6, 38):
            for wy in (20,):
                lit = rng.random() < 0.15
                c.rect(wx, wy, wx + 20, wy + 26, C(frame_col))
                c.rect(wx + 2, wy + 2, wx + 18, wy + 24, C("8a7d55") if lit else C(glass))
                c.rect(wx + 9, wy + 2, wx + 11, wy + 24, C(frame_col))
        for x in range(64):
            c.put(x, 0, shade(base, 0.8))
        return c
    return paint


def skyline(rng):
    """A far office tower: a glass curtain wall in a 1 m grid, a dark band at every floor."""
    c = Canvas(64, 64, C("56636b"))
    for y in range(64):
        for x in range(64):
            if x % 16 == 0 or y % 14 == 0:
                c.put(x, y, C("7a7f80"))
            elif y % 14 > 10:
                c.put(x, y, C("444c52"))
    c.noise(0, 0, 64, 64, [C("5f6d76"), C("4d5960")], 0.1, rng)
    return c


def field(rng):
    """The land round the park: rough grass in the lawn's greens (seen from far off, so broad patches and mown strips
    rather than fine noise, which a far mip would average to a flat mustard)."""
    base = "56633a"
    c = Canvas(64, 64, C(base))
    for y in range(64):            # broad strips, 2 m, alternately a shade lighter
        if (y // 16) % 2:
            for x in range(64):
                c.put(x, y, C("5e6a3f"))
    c.noise(0, 0, 64, 64, [shade(base, 0.9), shade(base, 1.08), C("4d5a33")], 0.25, rng)
    c.blotch([C("4a5631"), C("66703f"), C("6a6a44")], 14, rng, size=(4, 10))
    return c


def hill(rng):
    base = "4e5a39"                # (greener than the fields: the haze lifts the far ring towards yellow)
    c = Canvas(64, 64, C(base))
    c.noise(0, 0, 64, 64, [shade(base, 0.9), shade(base, 1.08)], 0.3, rng)
    c.blotch([C("44502f"), C("56623f"), C("525a40")], 14, rng, size=(4, 10))
    return c


# ------------------------------------------------------------------------------------------------ the kit
KIT = {
    # masonry: building outsides
    "pk_block_sand": blocks(SAND), "pk_block_grey": blocks(GREY), "pk_block_buff": blocks(BUFF),
    "pk_brick": bricks(BRICK), "pk_conc_block": conc_block("858279"), "pk_plinth": plinth, "pk_coping": coping,
    # wood
    "pk_siding_wood": siding(WOOD), "pk_siding_teal": siding(SIDING["teal"]), "pk_siding_purple": siding(SIDING["purple"]),
    "pk_siding_yellow": siding(SIDING["yellow"]), "pk_siding_red": siding(SIDING["red"]),
    "pk_siding_white": siding(SIDING["white"]), "pk_planks": planks("75654f"), "pk_planks_dark": planks("57463a"),
    "pk_wood_dark": siding(WOOD_DARK, board=8, vertical=True), "pk_crate": crate,
    # metal
    "pk_steel_red": steel(PAINT["red"]), "pk_steel_yellow": steel(PAINT["yellow"]), "pk_steel_teal": steel(PAINT["teal"]),
    "pk_steel_purple": steel(PAINT["purple"]), "pk_steel_blue": steel(PAINT["blue"]), "pk_steel_grey": steel(PAINT["grey"]),
    "pk_steel_white": steel(PAINT["white"]), "pk_corr": corrugated("7a7c7b"), "pk_corr_fence": fence_panel,
    "pk_deck_steel": diamond_plate("6e7070"), "pk_rust": rust, "pk_iron": iron, "pk_frame": frame,
    "pk_cont_red": corrugated("7f4234"), "pk_cont_teal": corrugated("3f6764"), "pk_cont_grey": corrugated("6f7271"),
    "pk_cont_blue": corrugated("4a5f73"),
    # shop fronts, awnings, roofs
    "pk_shutter_grey": shutter("7a7b78"), "pk_shutter_teal": shutter("50726e"), "pk_shutter_red": shutter("7d4c42"),
    "pk_shutter_yellow": shutter("94804e"),
    "pk_awning_red": stripes(PAINT["red"], "a39e8f"), "pk_awning_yellow": stripes(PAINT["yellow"], "a39e8f"),
    "pk_awning_teal": stripes(PAINT["teal"], "a39e8f"), "pk_awning_purple": stripes(PAINT["purple"], "a39e8f"),
    "pk_booth_red": stripes(SIDING["red"], "8b8677", width=8), "pk_booth_yellow": stripes(SIDING["yellow"], "8b8677", width=8),
    "pk_booth_teal": stripes(SIDING["teal"], "8b8677", width=8), "pk_booth_purple": stripes(SIDING["purple"], "8b8677", width=8),
    "pk_roof_tar": roof_tar, "pk_roof_corr": roof_corr("6f716f"), "pk_roof_red": roof_corr("7a4538"),
    "pk_shingles": shingles("4f4b48"), "pk_fascia": fascia("5b5e5c"), "pk_fascia_red": fascia(PAINT["red"]),
    "pk_fascia_yellow": fascia(PAINT["yellow"]), "pk_fascia_teal": fascia(PAINT["teal"]),
    # concrete and inside
    "pk_concrete": concrete(CONC), "pk_conc_dark": concrete("75736c"), "pk_conc_floor": conc_floor,
    "pk_plaster": plaster("8f897a"), "pk_plaster_green": plaster("7d8676"), "pk_wallpaper": wallpaper,
    "pk_ceiling": ceiling, "pk_lino": lino,
    # ground
    "pk_paving": paving, "pk_paving_b": paving_b, "pk_path": path_pavers(), "pk_path_b": path_pavers(),
    "pk_asphalt": asphalt(), "pk_asphalt_b": asphalt(), "pk_lawn": lawn(), "pk_lawn_b": lawn(),
    "pk_mud": mud, "pk_line_white": line_paint("a19e94"), "pk_line_yellow": line_paint("a98f45"),
    # plants, rock, water
    "pk_bush": leaves("4f6b3a"), "pk_hedge": leaves("46603a", dark=0.6), "pk_rock": rock, "pk_water": water(),
    "pk_pool": pool_tiles, "pk_soil": soil,
    # vehicles and rides
    "pk_car_red": car_paint("7f4135"), "pk_car_blue": car_paint("455d74"), "pk_car_white": car_paint("9c988c"),
    "pk_car_yellow": car_paint("a6863c"), "pk_car_teal": car_paint("43706c"), "pk_glass_dark": glass_dark,
    "pk_rubber": rubber, "pk_tyres": tyres, "pk_brass": brass, "pk_carousel": carousel_panel, "pk_horse": horse,
    "pk_clock": clock, "pk_track": coaster_track, "pk_chain": chain, "pk_picket_teal": picket(SIDING["teal"]),
    # outside
    "pk_town_a": town_facade("8c867a"), "pk_town_b": town_facade("807a6c"), "pk_town_c": town_facade("777671"),
    "pk_town_red": town_facade("7a5246"), "pk_town_yellow": town_facade("968353"), "pk_town_teal": town_facade("56716c"),
    "pk_town_roof": roof_tar, "pk_skyline": skyline, "pk_field": field, "pk_hill": hill,
}


def textures():
    """Paints any kit texture that has no PNG yet (PARK_REPAINT=1: all of them)."""
    repaint = os.environ.get("PARK_REPAINT") == "1"
    os.makedirs(os.path.join(ROOT, KIT_DIR), exist_ok=True)
    for name, painter in KIT.items():
        path = os.path.join(ROOT, KIT_DIR, name + ".png")
        if os.path.exists(path) and not repaint:
            continue
        canvas = painter(random.Random(name))
        rows = mb.styled(canvas, random.Random(name))
        mb.write_png(path, len(rows[0]), len(rows), rows)


def park_atlas():
    """The park's sheet: the kit atlas's 16 x 16 cell layout (so its shader draws it), its own order file and image.
    Returns {kit name: cell corner in 8 x 8 grid units}."""
    textures()
    order = json.load(open(ATLAS_ORDER)) if os.path.exists(ATLAS_ORDER) else []
    for name in KIT:
        if name not in order:
            order.append(name)
    assert len(order) <= mb.ATLAS_COLS * mb.ATLAS_ROWS, "park atlas full"
    with open(ATLAS_ORDER, "w") as f:
        json.dump(order, f, indent=0)
    cell_px = mb.ATLAS_CELL
    wide, high = mb.ATLAS_COLS * cell_px, mb.ATLAS_ROWS * cell_px
    used_rows = max(mb.atlas_cell(i)[1] for i in range(len(order))) + 1
    high = max(8, used_rows) * cell_px if used_rows <= 8 else high
    top = [[[0, 0, 0, 255] for _ in range(wide)] for _ in range(mb.ATLAS_ROWS * cell_px)]
    cells = {}
    for i, name in enumerate(order):
        path = os.path.join(ROOT, KIT_DIR, name + ".png")
        if not os.path.exists(path):
            continue
        w, h, rows = mb.read_png(path)
        src = list(reversed(rows))
        cx, cy = mb.atlas_cell(i)
        for y in range(cell_px):
            line = src[y * h // cell_px]
            out = top[cy * cell_px + y]
            for x in range(cell_px):
                out[cx * cell_px + x] = list(line[x * w // cell_px])
        cells[name] = (cx / 8, cy / 8)
    mb.write_png(ATLAS_PNG, wide, mb.ATLAS_ROWS * cell_px, list(reversed(top)))
    return cells
