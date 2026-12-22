"""Every inventory item that isn't a gun, a gun part or the medium backpack, in the square-block look the owner picked for
the backpacks and vests (0.40.53; 2026-12-22: "we should continue to redesign items in the same style please keep going").
Same rules as make_gear.py, which has the block tools: plain square blocks, no slopes, few big parts, big pixels.

    python3 art_source/scripts/make_items.py             (all; or names: medkit water ...)

Writes art_source/items/<item id>.glb and .blend; then re-run tools/render_icons.gd with ids=... . Sizes are "block
units" (two to a pixel), not real sizes: every picture is fitted to its tile, so small things are built just as chunky.
No real brands or logos; no red cross on white (docs/STORE_RULES.md).
"""
import os
import sys

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from make_gear import C, b, handle, pouch, reset, save, two

C.update({
    "olive": "5d6638", "olive_lt": "87915a", "tan_dk": "80683f", "coyote": "b3965f", "brown": "6e4a2d", "bone": "d6cdb0",
    "paper": "e6dfc6", "white": "eceae2", "red": "bf3a30", "red_dk": "7d231c", "orange": "d9792e", "yellow": "e8c637",
    "green": "3f8a4a", "green_dk": "2b5f35", "green_lt": "62c257", "blue": "3a72b0", "blue_lt": "7db6e6", "navy": "26375a",
    "glass": "a5d6ee", "cyan": "7fe6f2", "cyan_lt": "d2fbff", "steel_lt": "c9ced2", "steel_dk": "737b82", "brass": "d3a63f",
    "copper": "c8733c", "gold": "f0c038", "gold_dk": "b98a1f", "gold_lt": "ffe07a", "rust": "9c4f2c", "pcb": "2f7a43",
    "gem": "b06bf0", "gem_lt": "dcb2ff", "gem_dk": "7a3dbb",
})


def art(rows, key, x=0, y=0, z=0, p=2, d=2):
    """Pixel art made solid: each letter is a p x p block d deep, looked up in key. Centred on x, y; z is its middle."""
    for j, row in enumerate(rows):
        i = 0
        while i < len(row):
            n = 1
            while i + n < len(row) and row[i + n] == row[i]:
                n += 1
            if row[i] != ".":
                b(x + (i + n / 2 - len(row) / 2) * p, y + (len(rows) / 2 - j - .5) * p, z, n * p, p, d, key[row[i]])
            i += n


def cross(x, y, z, col, s=2):
    art([".#.", "###", ".#."], {"#": col}, x, y, z, s, .8)


BOLT = ["..#", ".##", "###", "##.", "#.."]
X1 = ["#.#.#", ".#..#", "#.#.#"]


# ------------------------------------------------------------------------------------------------ gear
def helmet_basic():
    b(0, 0, 0, 18, 5, 15, "olive")
    b(0, 3.8, 0, 14, 3, 12, "olive")
    b(0, 6, 0, 9, 1.6, 8, "olive_lt")
    b(0, -3.2, .3, 20.6, 1.8, 17.6, "olive_dk")
    two(8, -6.4, 1, 1.6, 5, 2, "brown")
    b(0, -8.4, 1, 17.6, 1.6, 2, "brown")
    b(4.4, .6, 7.6, 3, 2, .4, "olive_dk")            # the dent


def helmet_good():
    b(0, 1, 0, 18, 7, 15, "wood")
    b(0, 5.4, 0, 14, 2.4, 12, "wood")
    b(0, -3.2, -1.5, 18, 3, 12, "olive_dk")
    two(8.2, -5.6, 0, 3, 8, 7, "olive_dk")            # ear guards
    b(0, .6, 7.4, 19, 5, 1.2, "black")                # goggles
    two(4, .6, 8.2, 6, 3.4, 1.2, "glass")
    b(0, 5, 6.6, 4, 3, 2, "steel_dk")                 # the mount


def helmet_assault():
    b(0, 2, 0, 18, 7, 15, "raijin")
    b(0, 6.4, 0, 14, 2.4, 12, "purple")
    b(0, -5, 0, 18, 7.4, 14, "black")
    b(0, .2, 7.6, 16, 3.4, 1.4, "purple_lt")          # the visor
    b(0, -5, 7.4, 11, 6, 2, "raijin")                 # the face plate
    for y in (-3.6, -6):
        b(0, y, 8.6, 6, 1.2, .6, "purple_dk")
    two(9.4, -2, 0, 2, 6, 6, "purple")


def backpack_small():
    b(0, -1, 0, 14, 15, 7, "blue")
    b(0, 4.6, .4, 15, 6, 8, "navy")
    b(0, 2, 4.8, 3, 3, 1, "yellow")
    pouch(0, -4.4, 4.4, 10, 6, 2.4, "blue", "navy", "yellow")
    two(7.8, -4.6, 0, 2, 6, 5, "navy")
    handle(7.6, "black", -1)


# ------------------------------------------------------------------------------------------------ gun things
def ammo(box, w, h, n, case_h, tip, tip_h, round_w=2.6):
    b(0, h / 2, -4, w, h, 7, box)
    b(0, h + .6, -4, w + .8, 1.6, 7.8, "black" if box != "steel_dk" else "iron")
    b(0, h * .72, -.3, w * .6, h * .26, .6, "bone")
    gap = (w - n * round_w) / n
    for i in range(n):
        x = (i - (n - 1) / 2) * (round_w + gap)
        b(x, case_h / 2, 2, round_w, case_h, round_w, "brass")
        b(x, case_h + tip_h / 2, 2, round_w * .62, tip_h, round_w * .62, tip)


def shells():
    b(0, 5.5, -4, 17, 11, 7, "red_dk")
    b(0, 8.6, -.3, 11, 3, .6, "bone")
    for x in (-5.6, 0, 5.6):
        b(x, 1.2, 2.2, 4.4, 2.4, 4.4, "brass")
        b(x, 5, 2.2, 4, 5.4, 4, "red")


def mag(tab=None):
    """A chunky curved mag, stepping forward as it goes down."""
    for i, x in enumerate((-2, -1, 0, 1.6)):
        b(x, 6 - i * 4, 0, 7, 4, 5, "iron")
    for i, x in enumerate((-2, -1, 0)):
        b(x, 6 - i * 4, 2.7, 3, 2, .6, "black")
    b(1.8, -9, 0, 8.4, 2.4, 6, "steel_dk")
    b(-2, 8.8, 0, 5, 1.8, 3, "brass")
    if tab:
        b(3, -11.6, 0, 3, 3.4, 4, tab)


def ext_mag():
    mag()
    b(2.8, -12, 0, 8.4, 4, 5, "iron")
    b(2.8, -14.6, 0, 9, 1.6, 6, "steel_dk")


def drum_mag():
    art(["..####..", ".######.", "########", "########", "########", "########", ".######.", "..####.."], {"#": "iron"}, 0, -4, 0, 2.4, 7)
    b(0, -4, 3.8, 9, 9, 1, "steel_dk")
    b(0, -4, 4.6, 3.4, 3.4, 1, "black")
    b(0, 8, 0, 6, 7, 4.6, "iron")
    b(0, 12.2, 0, 4.4, 1.8, 3, "brass")


def grenade():
    b(0, -2, 0, 11, 11, 10, "olive")
    b(0, 4.4, 0, 7.6, 2, 7, "olive")
    b(0, -2, 5.2, 11.4, 1.2, .6, "olive_dk")
    for x in (-2.8, 2.8):
        b(x, -2, 5.2, 1.2, 11, .6, "olive_dk")
    b(0, 6.6, 0, 4.4, 3, 4.4, "steel_dk")
    b(3.4, 8.4, 0, 8, 1.6, 3, "steel")                # the lever
    b(6.8, 3.4, 0, 1.6, 9, 3, "steel")
    art(["###", "#.#", "###"], {"#": "gold"}, -5.6, 7.6, 0, 1.8, 1.6)


# ------------------------------------------------------------------------------------------------ meds and food
def bandage():
    art(["wwwwwww", "wbbbbbw", "wbwwwbw", "wbwbwbw", "wbwbbbw", "wbwwwww", "wwwwwww"], {"w": "white", "b": "tan"}, -2, 0, 0, 2, 10)
    b(9, -6, 0, 8, 2, 10, "white")


def medkit():
    b(0, 0, 0, 28, 14, 9, "red")
    b(0, 3.4, 0, 28.6, 1.6, 9.6, "red_dk")
    b(0, -1, 4.6, 3.2, 9, .8, "white")
    b(0, -1, 4.6, 9, 3.2, .8, "white")
    two(9.6, 3.2, 5, 3, 3.4, 1, "steel")
    handle(6.4, "black", 0)


def painkillers():
    b(0, -2, 0, 11, 13, 10, "orange")
    b(0, -2.6, .2, 11.6, 7, 10.4, "paper")
    b(-1, -1.4, 5.6, 6, 1.2, .5, "red")
    b(-2, -4, 5.6, 4, 1.2, .5, "steel_dk")
    b(0, 7, 0, 12.4, 5, 11.4, "white")


def trauma_kit():
    b(0, 0, 0, 22, 18, 9, "wood")
    b(0, 6.6, .3, 23, 5, 10, "olive_dk")
    b(0, -2, 4.8, 11, 11, .8, "white")
    b(0, -2, 5.4, 3, 8, .6, "green")
    b(0, -2, 5.4, 8, 3, .6, "green")
    two(8, 3.6, 5.6, 3, 3, 1, "steel")
    two(12.2, -3, 0, 3, 9, 6, "olive_dk")
    handle(9, "black", 0)


def med_supplies():
    b(0, -2, 0, 17, 11, 9, "white")
    b(0, 3.2, 0, 17.6, 1.4, 9.6, "blue")
    cross(0, -2.6, 4.7, "blue", 2.4)
    b(-3, 6, 1, 9, 3, 3, "glass")                     # the syringe
    b(-3, 6, 1.3, 4, 3.2, 3, "red")
    b(2.6, 6, 1, 2.4, 4, 4, "white")
    b(-8.6, 6, 1, 2.4, 1, 1, "steel")
    b(6, 6, 0, 3, 4.4, 3, "green_lt")


def beans():
    b(0, 0, 0, 13, 16, 12, "steel_lt")
    b(0, 0, .2, 13.6, 10, 12.4, "orange")
    b(0, 0, 6.4, 9, 6, .8, "paper")
    art(["##.", ".##"], {"#": "rust"}, 0, 0, 7, 2, .6)
    b(0, 8.2, 0, 11, .8, 10, "steel_dk")


def water():
    b(0, -2, 0, 10, 17, 9, "glass")
    b(0, -2, .2, 10.6, 6, 9.4, "blue")
    b(0, -2, 5, 4, 2, .6, "white")
    b(0, 7.6, 0, 6, 2.4, 5.4, "glass")
    b(0, 10, 0, 7, 3, 6.4, "navy")


def ration():
    b(0, 0, 0, 15, 19, 6, "coyote")
    b(0, 8.6, 0, 16, 2.4, 6.6, "tan_dk")
    b(0, -8.6, 0, 16, 2.4, 6.6, "tan_dk")
    b(0, 1, 3.2, 11, 8, .8, "paper")
    b(-1, 3, 3.8, 7, 1.4, .5, "iron")
    b(-2, .2, 3.8, 5, 1.4, .5, "iron")
    b(3.8, -4.6, 3.2, 3, 2, .8, "green")


def energy_drink():
    b(0, 0, 0, 11, 19, 10, "green_lt")
    b(0, 0, .2, 11.6, 11, 10.4, "black")
    art(BOLT, {"#": "yellow"}, 0, 0, 5.6, 2, .8)
    b(0, 10, 0, 9, 1.4, 8.4, "steel_lt")
    b(1, 11, 1, 4, .8, 2.4, "steel_dk")


# ------------------------------------------------------------------------------------------------ keys and tags
def key(col, tag=None):
    art([".####......", "##..##.....", "#....######", "#....######", "##..##.#..#", ".####..#..#"], {"#": col}, 0, 0, 0, 2, 3)
    if tag:                                           # a paper tag on the ring
        b(-9, -7.6, 0, 1.2, 4, 1.2, "bone")
        b(-9, -11.4, .4, 7, 5, 1.4, tag)


def tag(col, mark):
    for x in (-7, 7):
        b(x, 7.6, -1, 1.6, 5, 1.6, "steel_dk")
    b(0, 10.4, -1, 15.6, 1.6, 1.6, "steel_dk")
    b(4, -.8, -1.6, 9, 13, 1.6, "steel_dk")
    b(-2.6, -2.4, .6, 10, 14, 2, col)
    b(-2.6, 2.6, 1.8, 2, 2, .6, "black")
    for y, w in ((-1, 7), (-4, 5), (-7, 7)):
        b(-2.6 - (7 - w) / 2, y, 1.8, w, 1.6, .6, mark)


# ------------------------------------------------------------------------------------------------ papers
def folder(marks):
    b(0, 0, 0, 17, 21, 2, "coyote")
    b(-4, 11.4, 0, 8, 2.4, 2, "tan_dk")
    b(1, .8, 1.3, 13, 17, .8, "paper")
    for y, w in ((6.4, 9), (3.4, 9), (.4, 6)):
        b(1 - (9 - w) / 2, y, 1.9, w, 1.4, .5, "steel_dk")
    b(3.4, -4.6, 1.9, 6, 4, .5, "red")
    for i in range(marks):                            # one, two or three: which page it is
        b(-4 + i * 2.6, -4.6, 1.9, 1.6, 3.4, .5, "black")


def intel_novarra():
    b(-1, 0, 0, 17, 21, 2, "olive")
    b(1.4, 1, 1.4, 14, 18, .8, "paper")
    b(-1.6, 7, 2, 4, 3, .5, "blue")
    for y, w in ((3, 10), (0, 10), (-3, 7)):
        b(1.4 - (10 - w) / 2, y, 2, w, 1.4, .5, "steel_dk")
    b(4.6, -5.4, 2, 5, 3.4, .5, "red")


def intel_exion():
    b(0, 0, 0, 24, 16, 2, "iron")
    for i in range(5):                                # the envelope's flap, in steps
        b(0, 7 - i * 1.6, 1.2, 23 - i * 4.4, 1.6, .6, "black")
    b(0, -1.6, 1.8, 14, 9.6, 1.4, "red")
    art(X1, {"#": "paper"}, 0, -1.6, 2.7, 2.2, .5)


# ------------------------------------------------------------------------------------------------ tech
def phone():
    b(0, 0, 0, 12, 21, 3, "iron")
    b(0, 1, 1.6, 10, 16, .6, "navy")
    art(["#....", ".##..", "..#..", "..##.", "....#"], {"#": "steel_lt"}, 0, 3.4, 2, 1.8, .4)
    b(0, -8.8, 1.6, 3, 1.6, .6, "steel_dk")
    b(0, 0, -.6, 12.6, 4, 1.4, "black")


def laptop():
    b(0, -7, 2, 28, 2.4, 16, "steel_dk")
    b(0, -5.6, 1, 24, .6, 10, "black")
    b(0, 2, -6.4, 28, 17, 2, "steel_dk")
    b(0, 2.4, -5.2, 24, 13, .6, "blue")
    for y, w in ((6, 12), (3, 16), (0, 8)):
        b(-10 + w / 2, y, -4.8, w, 1.4, .4, "cyan_lt" if w == 12 else "blue_lt")


def battery():
    b(0, -2, 0, 23, 14, 12, "iron")
    b(0, 5.4, 0, 24, 3, 13, "black")
    b(-7.4, 8.4, 0, 4, 3.6, 4, "red")
    b(7.4, 8.4, 0, 4, 3.6, 4, "steel_lt")
    b(0, -2.4, 6.2, 13, 11, .8, "yellow")
    art(BOLT, {"#": "black"}, 0, -2.4, 6.8, 1.8, .6)


def cpu():
    b(0, 0, 0, 18, 18, 2, "pcb")
    b(0, 0, 1.6, 12, 12, 1.6, "steel_lt")
    b(0, 0, 2.6, 6, 1.6, .6, "steel_dk")
    for i in range(4):
        x = -6 + i * 4
        for y in (-9.6, 9.6):
            b(x, y, 0, 1.8, 2.4, 1.4, "gold")
    b(-7.4, -7.4, 1.2, 2, 2, .8, "gold")


def mil_chip():
    b(0, 0, 0, 23, 15, 2, "pcb")
    b(-2.4, 1, 1.8, 10, 10, 2, "iron")
    b(-2.4, 1, 3, 5, 5, .8, "red")
    b(7.6, 3.4, 1.6, 3, 4, 1.6, "black")
    b(7.6, -2, 1.6, 3, 3, 1.6, "steel")
    for i in range(6):
        b(-8.6 + i * 3.4, -7.6, .2, 2, 3, 2, "gold")


def hard_drive():
    b(0, 0, 0, 15, 20, 4, "steel_lt")
    b(0, 2.6, 2.2, 11, 11, .8, "iron")
    b(0, 5.4, 2.7, 7, 1.6, .5, "white")
    b(-1.6, 2.4, 2.7, 4, 1.6, .5, "blue_lt")
    b(0, -7, 2.2, 11, 3, .8, "pcb")
    b(0, -10.4, 0, 9, 1.6, 2.4, "gold")
    for x in (-6.4, 6.4):
        for y in (-8.6, 8.8):
            b(x, y, 2.2, 1.2, 1.2, .6, "steel_dk")


def gpu():
    b(0, 0, -2, 37, 14, 1.6, "pcb")
    b(0, .4, 1, 37, 13, 4.4, "iron")
    for x in (-9.4, 9.4):
        b(x, .4, 3.4, 11, 11, .8, "black")
        art(["##..#", ".#.##", "..#..", "##.#.", "#..##"], {"#": "steel"}, x, .4, 4, 2, .6)
    b(0, .4, 3.4, 3, 11, .8, "red")
    b(-19.4, 0, 0, 1.8, 17, 6.4, "steel_lt")
    b(4, -8, -2, 18, 2.4, 1.6, "gold")


# ------------------------------------------------------------------------------------------------ crafting parts
def duct_tape():
    art([".######.", "########", "##tttt##", "##t..t##", "##t..t##", "##tttt##", "########", ".######."], {"#": "steel", "t": "tan"}, 0, 0, 0, 2.2, 8)
    b(9, -7.8, 0, 7, 2, 8, "steel")


def scrap():
    b(-5, -4, 0, 20, 3, 11, "rust")
    b(-13.4, 0, 0, 3, 8, 11, "rust")
    b(8, -3.6, 1.6, 14, 2.4, 8, "steel_dk")
    b(1, 0, -1, 9, 5, 6, "steel")
    b(1, 0, 2.2, 3, 3, .8, "black")
    b(9.6, 2, -1, 3, 9, 3, "steel_dk")
    b(12, 6, -1, 8, 3, 3, "rust")


def bolts():
    for x, y in ((-5, 2), (4, -1)):
        b(x, y + 5, 0, 7, 3.4, 7, "steel_lt")
        b(x, y - 2, 0, 3.4, 11, 3.4, "steel")
        for k in range(3):
            b(x, y - 6 + k * 2.6, 0, 4, 1, 4, "steel_dk")
    art(["###", "#.#", "###"], {"#": "steel_lt"}, 5, -9, 3, 2.4, 3)
    b(-5, -9.6, 3, 5, 2.4, 5, "steel_dk")


def wires():
    art([".######.", "##....##", "#......#", "#......#", "#......#", "#......#", "##....##", ".######."], {"#": "copper"}, 0, 0, 0, 2.2, 7)
    for x in (-7.6, 7.6):
        b(x, 0, 0, 4, 3, 8, "black")
    b(8, 9.4, 1, 2, 5, 2, "red")
    b(10, 12, 1, 5, 2, 2, "red")
    b(13.4, 12, 1, 2.4, 1.2, 1.2, "copper")


def gunpowder():
    b(0, -1, 0, 15, 13, 13, "iron")
    b(0, 6.4, 0, 16, 3, 14, "steel_dk")
    b(0, 8.6, 0, 6, 1.6, 6, "steel")
    b(0, -1.4, 6.8, 11, 9, .8, "paper")
    art([".#..", ".##.", "####", "#yy#"], {"#": "orange", "y": "yellow"}, 0, -1.4, 7.4, 1.8, .6)


def fuel_can():
    b(0, -2, 0, 21, 20, 9, "red")
    art(["#.....#", ".#...#.", "..#.#..", "...#...", "..#.#..", ".#...#.", "#.....#"], {"#": "red_dk"}, 0, -2, 4.8, 2.2, 1)
    b(-3, 12, 0, 13, 2, 3, "red_dk")                  # the carry handle
    for x in (-8.5, -3, 2.5):
        b(x, 9.6, 0, 2, 3.4, 3, "red_dk")
    b(7.4, 10, 0, 5, 4, 5, "black")
    b(7.4, 12.8, 0, 6, 1.8, 6, "yellow")


# ------------------------------------------------------------------------------------------------ valuables
def gold_watch():
    b(0, 0, 0, 7, 25, 2.4, "gold_dk")
    for y in (-11, -8, 8, 11):
        b(0, y, .3, 7.6, 1.6, 2.8, "gold")
    b(0, 0, 1, 14, 13, 4, "gold")
    b(0, 0, 3.2, 10, 9, .8, "white")
    b(0, 1.4, 3.8, 1.4, 4, .5, "black")
    b(1.4, 0, 3.8, 4, 1.4, .5, "black")
    b(7.8, 0, 1, 2, 3, 2.4, "gold_dk")


def cash():
    for i in range(5):
        b(.6 * (i % 2), i * 2 - 4, 0, 21, 2, 12, "green" if i % 2 == 0 else "green_lt")
    b(0, .1, 0, 6, 10.8, 13, "paper")
    b(0, .1, 6.6, 3, 4, .5, "green_dk")
    b(0, 5.4, 0, 21, .8, 11.6, "green_dk")


def gold_bar():
    b(0, -3, 0, 24, 5, 13, "gold_dk")
    b(0, .6, 0, 21, 3, 10.6, "gold")
    b(0, 2.8, 0, 18, 2, 8.4, "gold_lt")
    b(0, -3, 6.8, 9, 2.4, .6, "gold")


def novarra_badge():
    art(["ggggggggg", "gbbbbbbbg", "gbbbwbbbg", "gbbwwwbbg", "gbwwwwwbg", "gbbwwwbbg", "gbbbwbbbg", ".gbbbbbg.", "..gbbbg..", "...ggg..."],
        {"g": "gold", "b": "blue", "w": "white"}, 0, 0, 0, 2, 2.4)


def exion_medal():
    for x, c in ((-3, "black"), (0, "red"), (3, "black")):
        b(x, 8, -.4, 3, 11, 1.6, c)
    b(0, 13.4, -.4, 11, 2, 2.4, "gold")
    b(0, 2.4, 0, 5, 1.6, 2, "gold")
    art(["..###..", ".#####.", "#######", "#######", "#######", ".#####.", "..###.."], {"#": "steel_dk"}, 0, -5.4, 0, 2, 2.4)
    b(0, -5.4, 1.4, 13, 9, .8, "black")
    art(X1, {"#": "red"}, 0, -5.4, 2, 2.2, .6)


def diamond_ring():
    art([".#####.", "##...##", "#.....#", "#.....#", "##...##", ".#####."], {"#": "gold"}, 0, -5, 0, 2, 3.4)
    b(0, 1.6, 0, 6, 2, 4.4, "gold_dk")
    art([".###.", "##w##", "####w", ".###.", "..#.."], {"#": "cyan", "w": "cyan_lt"}, 0, 7, 0, 2, 4.4)


def vase():
    for y, w, c in ((-12, 9, "blue"), (-9, 12, "white"), (-5, 17, "white"), (-1.4, 17.6, "blue"), (2, 17, "white"),
                    (5.6, 13, "white"), (8.6, 8, "blue"), (11, 8, "white"), (13, 12, "blue")):
        b(0, y, 0, w, 4 if w >= 12 and y < 10 else 2.6, w * .85, c)
    for x in (-5, 0, 5):
        b(x, 2.2, 7.4, 2, 2, .6, "blue")
        b(x, -5.4, 7.4, 2, 2, .6, "blue")
    two(9.4, 6, 0, 2, 7, 2.4, "blue")
    two(7.6, 9, 0, 3.6, 2, 2.4, "blue")


def crystal():
    b(0, -9, 0, 20, 3, 11, "steel_dk")
    b(-3, -7, 2, 10, 2, 8, "steel")
    for x, z, w, h in ((0, 0, 6, 17), (-6, 1.6, 4.4, 10), (6, 1, 4.4, 12), (2.6, 4.4, 3.4, 6)):
        b(x, -7.5 + h / 2, z, w, h, w, "gem")
        b(x, -7.5 + h + .8, z, w * .55, 1.8, w * .55, "gem_lt")
        b(x - w * .2, -7.5 + h * .55, z + w / 2, w * .3, h * .5, .5, "gem_lt")
        b(x + w / 2, -7.5 + h * .4, z, .5, h * .6, w * .7, "gem_dk")


def golden_toilet():
    b(0, 13, -6, 23, 16, 8, "gold")
    b(0, 22, -6, 25, 3, 10, "gold_dk")
    b(-7.4, 17.6, -1.6, 5, 2, 1.6, "gold_lt")          # the flush handle
    b(0, 7, -1, 19, 5, 3, "gold_lt")                  # the seat's back
    b(0, 3.4, 5, 22, 3, 17, "gold_dk")
    b(0, -.6, 4.4, 20, 5, 15, "gold")
    b(0, -5, 3, 15, 4, 12, "gold")
    b(0, -10, 1, 11, 6, 10, "gold_dk")
    b(0, -14, 1.4, 15, 3, 13, "gold")


def holy_grail():
    b(0, 12, 0, 23, 3, 19, "gold_dk")
    b(0, 7, 0, 21, 7, 17, "gold")
    b(0, 1.8, 0, 15, 4, 12, "gold")
    b(0, -2, 0, 5, 5, 5, "gold_dk")
    b(0, -5, 0, 8, 2.4, 8, "gold_lt")
    b(0, -8, 0, 5, 4, 5, "gold_dk")
    b(0, -11, 0, 12, 2.4, 11, "gold")
    b(0, -13, 0, 17, 2, 15, "gold_dk")
    b(0, 7, 8.8, 4, 4, 1.4, "red")
    two(7, 7, 8.8, 3, 3, 1.4, "blue_lt")


def tube(label):
    b(0, 0, 0, 12, 28, 11, "cyan")
    b(-3.4, 0, 5.6, 1.8, 26, .5, "cyan_lt")
    for y in (-15.4, 15.4):
        b(0, y, 0, 14, 4, 13, "steel_dk")
    label()


def storm_cell():
    def label():
        for y in (-10, 10):
            b(0, y, 0, 13, 2.4, 12, "yellow")
        art(BOLT, {"#": "yellow"}, 0, 0, 6, 2.6, 1)
        b(-3.4, 19, 0, 3.4, 4, 3.4, "red")
        b(3.4, 19, 0, 3.4, 4, 3.4, "black")
    tube(label)


def formula():
    def label():
        b(0, -1, 5.9, 9, 12, 1, "paper")
        b(0, 2, 6.5, 6, 2, .5, "red")
        b(-1, -2, 6.5, 4, 1.6, .5, "steel_dk")
        b(0, 18.6, 0, 7, 3, 7, "gold")
    tube(label)


ITEMS = {f.__name__: f for f in (
    helmet_basic, helmet_good, helmet_assault, backpack_small, shells, ext_mag, drum_mag, grenade, bandage, medkit,
    painkillers, trauma_kit, med_supplies, beans, water, ration, energy_drink, intel_novarra, intel_exion, phone, laptop,
    battery, cpu, mil_chip, hard_drive, gpu, duct_tape, scrap, bolts, wires, gunpowder, fuel_can, gold_watch, cash,
    gold_bar, novarra_badge, exion_medal, diamond_ring, vase, crystal, golden_toilet, holy_grail, storm_cell, formula)}
ITEMS.update({
    "rifle_ammo": lambda: ammo("olive", 17, 13, 4, 7, "copper", 3),
    "pistol_ammo": lambda: ammo("coyote", 17, 9, 4, 3.6, "copper", 1.6, 3),
    "smg_ammo": lambda: ammo("steel_dk", 17, 9, 5, 4, "steel_lt", 1.8, 2.4),
    "sniper_ammo": lambda: ammo("navy", 15, 17, 3, 10, "copper", 4, 3),
    "fast_mag": lambda: mag("orange"),
    "bunker_key": lambda: key("steel_dk", "olive"),
    "impound_key": lambda: key("steel_lt", "orange"),
    "bank_vault_key": lambda: key("gold"),
    "dog_tag": lambda: tag("steel", "steel_dk"),
    "player_tag": lambda: tag("steel_lt", "blue"),
    "bon_tag": lambda: tag("gold", "red"),
    "nine_file_1": lambda: folder(1),
    "nine_file_2": lambda: folder(2),
    "nine_file_3": lambda: folder(3),
})

if __name__ == "__main__":
    for item in sys.argv[1:] or ITEMS:
        reset()
        ITEMS[item]()
        save(item)
