"""Every inventory item model that isn't a gun, a gun attachment or the medium backpack (0.40.58; owner 2026-12-22: keep the
shapes of the old pictures but make them "look detailed or finished", less blocky, and the backpacks and armor to match).
Round things are round, the colours are muted with small speckled pixels, and each thing has its real details: straps,
buckles, labels, stitching. No real brands or logos (docs/STORE_RULES.md). Blender runs without a window as a Python
package (`pip install bpy`):

    python3 art_source/scripts/make_items.py              (all; or names: backpack_large rifle_ammo ...)

Writes art_source/items/<item id>.glb, which tools/render_icons.gd draws, and a .blend of each to open in Blender (not in
git: run this to get them). Nothing here ships with the game, only the pictures. The shapes are in item_kit.py. A new item
needs a function named after its id here, and its name in ITEMS.
"""

import math
import sys

import bpy  # (first: bmesh and mathutils come with it)
import bmesh
from mathutils import Vector

from item_kit import *


def bullet(x, y, z, r, ch, th, tip, point=True, case="brass"):
    if not point:
        lathe(
            x,
            y,
            z,
            [(r * 0.9, 0), (r * 1.08, 0.25), (r * 1.08, 0.8), (r * 0.88, 1), (r * 0.88, 1.3), (r, 1.6), (r, ch)],
            case,
            n=14,
        )
    else:
        lathe(
            x,
            y,
            z,
            [
                (r * 0.9, 0),
                (r * 1.12, 0.25),
                (r * 1.12, 0.9),
                (r * 0.86, 1.1),
                (r * 0.86, 1.5),
                (r, 1.8),
                (r, ch * 0.82),
                (r * 0.8, ch * 0.92),
                (r * 0.8, ch),
            ],
            case,
            n=14,
        )
    pr = (
        [
            (r * 0.74, ch - 0.1),
            (r * 0.74, ch + th * 0.3),
            (r * 0.58, ch + th * 0.6),
            (r * 0.28, ch + th * 0.9),
            (r * 0.06, ch + th),
        ]
        if point
        else [(r * 0.88, ch - 0.1), (r * 0.86, ch + th * 0.4), (r * 0.68, ch + th * 0.75), (r * 0.35, ch + th)]
    )
    lathe(x, y, z, pr, tip, n=14)


def ammo(col, dk, stripe, w, h, n, r, ch, th, tip, point=True):
    block(0, h / 2, -4, w, h, 7, col, 0.35)
    block(0, h - 1.2, -3.9, w + 0.7, 2.4, 7.7, dk, 0.35)  # box and its lid
    block(w * 0.38, h * 0.62, -0.4, 1.6, h * 0.24, 0.5, stripe, 0)
    block(0, h * 0.62, -0.4, w * 0.62, h * 0.24, 0.5, "paper", 0)
    block(-w * 0.08, h * 0.65, -0.1, w * 0.34, 0.7, 0.3, dk, 0)
    block(-w * 0.14, h * 0.57, -0.1, w * 0.22, 0.6, 0.3, dk, 0)
    g = (w + 0.4) / n
    for i in range(n):
        bullet((i - (n - 1) / 2) * g, 0, 2.6 - 0.0 * i, r, ch, th, tip, point)


def rifle_ammo():
    ammo("olive", "olive_dk", "yellow", 17, 14, 5, 1.45, 7, 4.2, "copper")


def pistol_ammo():
    ammo("tan", "coyote_dk", "red", 17, 10.5, 5, 1.5, 4.2, 2.4, "copper", False)


def smg_ammo():
    ammo("grey", "iron", "orange", 17, 10.5, 6, 1.25, 4.6, 2.3, "steel_lt", False)


def sniper_ammo():
    ammo("navy", "blue_dk", "bone", 14, 18.5, 3, 1.9, 10.5, 5.6, "copper")


def shells():
    block(0, 5.4, -4, 18, 10.8, 7, "red_dk", 0.35)
    block(0, 9.7, -3.9, 18.7, 2.2, 7.7, "black", 0.35)
    block(0, 7, -0.4, 11, 2, 0.5, "paper", 0)
    for x in (-6.6, -2.2, 2.2, 6.6):
        lathe(x, 0, 2.6, [(1.9, 0), (2.15, 0.3), (2.15, 0.8), (1.95, 1), (1.95, 2.6)], "brass", n=16)
        lathe(x, 0, 2.6, [(1.88, 2.6), (1.88, 7.6), (1.65, 8), (1.3, 8), (1.1, 7.6)], "red_lt", n=16)
        for y in (3.6, 5.0):
            lathe(x, 0, 2.6, [(1.96, y), (1.96, y + 0.4)], "red", n=16)


def pill(x, y, z, a, c1="red_lt", c2="white"):
    d = Vector((math.cos(math.radians(a)), 0, math.sin(math.radians(a))))
    for s, c in ((-1, c1), (1, c2)):
        lathe(
            x + d.x * s * 0.05,
            y,
            z + d.z * s * 0.05,
            [(1.15, 0), (1.15, 1.3), (0.9, 1.9), (0.4, 2.25)],
            c,
            (0, -a + (0 if s > 0 else 180), -90),
            n=12,
        )


def painkillers():
    lathe(0, 0, 0, [(5, 0), (5.6, 0.5), (5.6, 12), (5.2, 12.8), (4.4, 13.2), (4.4, 14)], "orange", n=24)
    wrap(0, 6.4, 0, 5.6, 7.6, "paper", -100, 100)
    wrap(0, 9.3, 0, 5.9, 1.5, "red", -100, 100, 0.2)
    for w, y in ((38, 7.2), (38, 5.8), (22, 4.4)):
        wrap(0, y, 0, 5.9, 0.6, "steel_dk", -38, -38 + w * 1.5, 0.2)
    disc(0, 16, 0, 5.7, 4.4, "white", c=0.6, n=24)
    for k in range(20):
        a = 2 * math.pi * k / 20
        block(5.75 * math.sin(a), 15.7, 5.75 * math.cos(a), 0.7, 3, 0.5, "bone", 0, (0, math.degrees(a), 0))
    pill(6.4, 1.2, 5.4, 25)
    pill(1.2, 1.2, 8, -15)


def beans():
    lathe(
        0,
        0,
        0,
        [(5.8, 0), (6.4, 0.3), (6.4, 0.9), (6, 1.2), (6, 14.4), (6.4, 14.7), (6.4, 15.3), (5.8, 15.6), (5.6, 15.1)],
        "steel_lt",
        n=24,
    )
    lathe(0, 0, 0, [(6.12, 2.2), (6.12, 13.4)], "orange", n=24)
    for y in (3, 12.2):
        lathe(0, 0, 0, [(6.22, y), (6.22, y + 0.8)], "yellow", n=24)
    wrap(0, 7.8, 0, 6.15, 6, "paper", -42, 42)
    for x, y, a in ((-1.6, 8.4, 30), (1.3, 7, -25), (1.2, 9.4, 15)):
        lathe(x, y, 6.3, [(0.2, -1.3), (0.8, -1), (1, 0), (0.8, 1), (0.2, 1.3)], "rust", (0, 0, a + 60), n=10, sz=0.8)
    ring(1.6, 15.6, 1.6, 1.3, 0.3, "steel", (0, 0, 0), n=14)


def water():
    lathe(
        0,
        0,
        0,
        [
            (3.8, 0),
            (4.5, 0.6),
            (4.5, 3),
            (4.2, 3.4),
            (4.5, 3.8),
            (4.5, 12.6),
            (4.2, 13.6),
            (2.9, 15.6),
            (2, 16.6),
            (2, 18),
        ],
        "glass",
        n=22,
    )
    lathe(0, 0, 0, [(4.62, 5.4), (4.62, 10.6)], "blue", n=22)
    lathe(0, 0, 0, [(4.7, 10), (4.7, 10.6)], "white", n=22)
    lathe(0, 0, 0, [(4.7, 5.4), (4.7, 6)], "white", n=22)
    pixels(["..#..", ".##..", ".###.", "####.", "####.", ".##.."], {"#": "glass_lt"}, 0.2, 8, 4.75, 0.62, 0.3, bend=4.7)
    wrap(0, 14, 0, 4, 0.1, "white", -50, -44, 0.1)
    disc(0, 18.8, 0, 2.5, 2.4, "blue_dk", c=0.3)
    disc(0, 17.3, 0, 2.7, 0.6, "blue_dk", c=0.1)
    for k in range(14):
        a = 2 * math.pi * k / 14
        block(2.5 * math.sin(a), 18.7, 2.5 * math.cos(a), 0.45, 1.7, 0.4, "navy", 0, (0, math.degrees(a), 0))


def energy_drink():
    lathe(
        0, 0, 0, [(3.8, 0), (4.7, 1), (4.7, 16.4), (3.9, 17.8), (4.1, 18.1), (4.1, 18.6), (3.7, 18.4)], "green_lt", n=24
    )
    for y, h in ((0.6, 0.8), (16.9, 1.4)):
        pass
    lathe(0, 0, 0, [(4.75, 4.2), (4.75, 13.6)], "black", n=24)
    for y in (4.2, 12.9):
        lathe(0, 0, 0, [(4.85, y), (4.85, y + 0.7)], "yellow", n=24)
    pixels(
        ["...##", "..##.", ".##..", "#####", "..##.", ".##..", "##..."],
        {"#": "yellow"},
        0,
        8.9,
        4.9,
        0.95,
        0.3,
        bend=4.9,
    )
    lathe(0, 0, 0, [(3.6, 18.2), (3.6, 18.4)], "steel_lt", n=24)
    lathe(0, 0, 0, [(4.74, 0.9), (4.74, 1.9)], "steel_lt", n=24)
    block(0.4, 18.7, 1.4, 1.6, 0.3, 2.4, "steel", 0.1)


def grenade():
    lathe(0, 0, 0, [(2.6, -6.6), (4.2, -5.4), (5.3, -3), (5.6, 0), (5.2, 2.8), (4, 5), (2.4, 6)], "olive", n=20)
    for y, r in ((-3.2, 5.3), (0, 5.68), (3, 5.15)):
        lathe(0, 0, 0, [(r, y - 0.35), (r + 0.05, y), (r - 0.05, y + 0.35)], "olive_dk", n=20)
    for a in range(-60, 301, 30):
        rod(
            [
                (math.sin(math.radians(a)) * r, y, math.cos(math.radians(a)) * r)
                for r, y in ((4.2, -5.3), (5.3, -3), (5.62, 0), (5.2, 2.8), (4.1, 4.9))
            ],
            0.28,
            "olive_dk",
        )
    wrap(0, 1.5, 0, 5.45, 1.1, "yellow", -28, 28, 0.3)
    disc(0, 6.9, 0, 2.3, 2.4, "steel_dk")
    disc(0, 8.8, 0, 1.6, 1.8, "steel")
    rod([(-1, 10, 0), (2.4, 10, 0), (4.6, 8.6, 0), (6.4, 5.4, 0), (7, 1.6, 0), (6.6, -1.6, 0)], 0.75, "steel")
    block(0, 9.9, 0, 3.4, 1, 2, "steel_dk", 0.2)
    ring(-4.4, 9.4, 0.6, 2.3, 0.42, "steel_lt", (90, 0, 0))
    rod([(-2.4, 9, 0.4), (2, 9, 0.4)], 0.3, "steel_lt")


def bandage():
    r = (0, -28, 90)
    d = rotm((0, -28, 0)) @ Vector((1, 0, 0))
    disc(0, 0, 0, 6, 11, "white", r, c=0.5, n=24)
    f = -d
    for k, (q, c) in enumerate(
        ((5.2, "bone"), (4.5, "white"), (3.7, "bone"), (3, "white"), (2.2, "bone"), (1.4, "steel_dk"))
    ):
        for s in (1, -1):
            disc(d.x * s * (5.5 + 0.05 * k), 0, d.z * s * (5.5 + 0.05 * k), q, 0.1 + 0.06 * k, c, r, c=0, n=24)
    for o in (-3.6, -1.2, 1.2, 3.6):
        disc(d.x * o, 0, d.z * o, 6.06, 0.28, "bone", r, c=0, n=24)
    block(6, -5.6, 5.4, 11, 0.6, 9, "white", 0.1, (0, -28, 0))
    block(9.5, -5.4, 7.2, 0.6, 0.5, 9, "bone", 0, (0, -28, 0))


def medkit():
    block(0, 0, 0, 29, 15, 10, "red", 0.9)
    block(0, 2.6, 0, 29.3, 0.7, 10.3, "red_dk", 0)
    for s in (-1, 1):
        for y in (-6.2, 6.2):
            block(s * 13.2, y, 0, 3.2, 3.2, 10.5, "red_dk", 0.5)
        block(s * 8.6, 2.6, 5.3, 2.8, 3.6, 0.8, "steel", 0.25)
        block(s * 8.6, 1.8, 5.8, 1.6, 1.4, 0.4, "steel_dk", 0.1)
    block(0, -1.2, 5.15, 10.4, 10.4, 0.4, "red_dk", 0.2)
    block(0, -1.2, 5.4, 2.9, 8.6, 0.5, "white", 0)
    block(0, -1.2, 5.4, 8.6, 2.9, 0.5, "white", 0)
    rod([(-4.4, 7.4, 0), (-4.2, 9.4, 0), (-3.2, 10.1, 0), (3.2, 10.1, 0), (4.2, 9.4, 0), (4.4, 7.4, 0)], 0.75, "black")


def dome(col, r=10, h=9.4, y=0, sz=1.12):
    pr = [(r, 0)] + [
        (r * math.cos(math.radians(a)), h * math.sin(math.radians(a))) for a in (12, 25, 38, 50, 62, 74, 85)
    ]
    lathe(0, y, 0, pr, col, n=28, sz=sz)


def helmet_basic():
    dome("olive")
    lathe(0, 0, 0, [(10, -1.4), (11.9, -1.6), (12, -1.1), (10.3, 0.5)], "olive_dk", n=28, sz=1.12)
    lathe(0, 0, 0, [(10.1, 0.6), (9.95, 2)], "coyote_dk", n=28, sz=1.12)
    block(7.4, 1.4, 8, 2.4, 1.9, 0.7, "steel_dk", 0.2, (0, 38, 0))
    for s in (-1, 1):
        rod([(s * 9.2, -1.2, 2), (s * 8.4, -5, 3.4), (s * 4, -8.6, 4.6), (0, -9.4, 5)], 0.5, "brown")
    block(-1.6, -9.2, 5.2, 2, 1.8, 1, "steel", 0.2)
    pixels(["#..", ".#.", ".##", "..#"], {"#": "steel_dk"}, -4.6, 5.6, 8.4, 0.7, 0.5, (-35, -22, 0))
    for s in (-1, 1):
        disc(s * 8.4, 3.2, 5.4, 0.6, 0.6, "steel", (60, s * 50, 0), c=0.1, n=10)


def goggles(col, lens):
    lathe(0, 0, 0, [(10.25, 0.8), (10.1, 3.2)], "black", n=28, sz=1.12)
    for s in (-1, 1):
        block(s * 3.9, 2.2, 11, 6.8, 5, 1.8, "black", 1.2, (-8, s * 16, 0))
        block(s * 3.95, 2.2, 11.8, 5, 3.3, 0.8, lens, 0.8, (-8, s * 16, 0))
        block(s * 3.95 - 1, 3, 12.2, 1.6, 0.6, 0.3, "white", 0, (-8, s * 16, 0))
    block(0, 2.3, 11.5, 1.8, 1.2, 1.2, col, 0.2)


def helmet_good():
    dome("wood")
    lathe(0, 0, 0, [(9.9, -1.8), (10.35, -1.6), (10.3, 0.2), (10, 0.4)], "olive_dk", n=28, sz=1.12)
    goggles("olive_dk", "glass_lt")
    block(0, 7.2, 7, 3.6, 2.6, 1.4, "black", 0.3, (-42, 0, 0))
    block(0, 7.5, 7.6, 2, 1.4, 1, "steel_dk", 0.2, (-42, 0, 0))
    for s in (-1, 1):
        block(s * 9.6, -3.6, 0, 2.4, 6.6, 6.4, "olive_dk", 1)
        block(s * 9.5, 1.2, 3.4, 1.4, 2, 6, "black", 0.4, (0, s * -8, 0))
        rod([(s * 9, -6.4, 1), (s * 5.6, -9.4, 3.6), (0, -10.4, 4.4)], 0.45, "black")
    block(0, -10.3, 4.6, 4, 1.8, 1.2, "black", 0.4)


def helmet_assault():
    dome("raijin")
    lathe(0, 0, 0, [(9.9, -1.8), (10.35, -1.6), (10.3, 0.2), (10, 0.4)], "purple", n=28, sz=1.12)
    block(0, 2, 10.4, 15, 4.6, 2.6, "black", 1.2, (-6, 0, 0))
    block(0, 2.1, 11.6, 13, 2.6, 1, "purple_lt", 0.6, (-6, 0, 0))
    block(-3.6, 2.7, 12.1, 4, 0.6, 0.3, "white", 0, (-6, 0, 0))
    block(0, -4.8, 9.4, 11.6, 7, 3, "raijin", 1.2, (8, 0, 0))
    for y in (-3.2, -4.9, -6.6):
        block(0, y, 11 + 0.12 * (y + 5), 6, 0.8, 0.6, "purple", 0, (8, 0, 0))
    for s in (-1, 1):
        block(s * 9.6, -3.4, 1.4, 2.6, 8, 9, "black", 1)
        block(s * 11, -3, 1.4, 0.6, 4.6, 5, "purple", 0.3)
    block(0, 8.7, 1.4, 2.8, 1.4, 9, "purple", 0.4)


def key(col, dk, tag=None, sq=False):
    if sq:
        ring(-7, 0, 0, 4.1, 1.15, col, n=8)
        disc(-7, 4.9, 0, 1.3, 1.6, dk)
    else:
        ring(-7, 0, 0, 3.9, 1.1, col)
    disc(4, 0, 0, 1.15, 14, col, (0, 0, 90), c=0.3, n=14)
    disc(-1.8, 0, 0, 1.75, 1.4, dk, (0, 0, 90), n=14)
    disc(-0.2, 0, 0, 1.5, 0.7, dk, (0, 0, 90), n=14)
    disc(11, 0, 0, 1.4, 0.8, dk, (0, 0, 90), n=14)
    for x, h in ((9.4, 4.4), (7.2, 3), (5.2, 3.8)):
        block(x, -h / 2 - 0.4, 0, 1.5, h, 1.3, col, 0.2)
    block(8.4, -3.9, 0, 0.1, 0.1, 0.1, col, 0)
    if tag:
        ring(-9.6, -4.2, 0.4, 1.5, 0.25, "steel_lt", (90, 40, 0), n=14)
        block(-9.4, -8.4, 0.6, 5.6, 6.4, 0.9, tag, 0.7, (0, 0, 8))
        block(-9.3, -8.8, 1.15, 3.6, 0.7, 0.2, "paper", 0, (0, 0, 8))
        block(-9.2, -7.6, 1.15, 3.6, 0.7, 0.2, "paper", 0, (0, 0, 8))


def bunker_key():
    key("grey_dk", "iron", "olive")


def impound_key():
    key("steel_lt", "steel_dk", "orange")


def count_room_key():
    key("gold", "gold_dk", "red")


def armory_key():
    key("steel_lt", "iron", "blue")


def bank_vault_key():
    key("gold", "gold_dk", None, True)


def duct_tape():
    for r, c, z in ((8, "steel_lt", 0), (4.6, "tan", 0.1), (3.9, "inside", 0.2)):
        disc(0, 0, 0, r, 7 + z * 2, c, (90, 0, 0), c=0.35 if r == 8 else 0, n=28)
    for r in (7, 6.1, 5.3):
        ring(0, 0, 3.42, r, 0.1, "steel_dk", (90, 0, 0), n=28, m=4)
    block(5.4, -7.7, 0, 9, 0.5, 7, "steel", 0.1, (0, 0, -4))
    pixels(["#", ".", "#", ".", "#", ".", "#"], {"#": "steel_dk"}, 9.7, -7.9, 0, 1, 0.5, (90, 0, 0))


def battery():
    block(0, -2, 0, 25, 14, 13, "black", 0.7)
    block(0, 5.6, 0, 26, 2.8, 14, "iron", 0.6)
    block(0, 7.2, 0, 16, 0.8, 8, "grey_dk", 0.2)
    for i in range(9):
        block(-11 + i * 2.75, -7.6, 6.6, 0.8, 2.4, 0.4, "iron", 0)
    for x, c in ((-8.6, "red"), (8.6, "steel_dk")):
        disc(x, 7.6, 1, 2.6, 1.4, c)
        disc(x, 9.2, 1, 1.4, 2.6, "steel_lt", c=0.3)
    block(0, -1, 6.6, 15, 8.4, 0.4, "yellow", 0.2)
    block(0, -4.2, 6.75, 15, 1.4, 0.4, "black", 0)
    pixels(["..##", ".##.", "####", ".##.", "##.."], {"#": "black"}, 0, 0.4, 6.9, 1.05, 0.3)
    pixels([".#.", "###", ".#."], {"#": "red"}, -5, 0.4, 6.9, 0.9, 0.3)
    pixels(["###"], {"#": "black"}, 5, 0.4, 6.9, 0.9, 0.3)
    rod([(-6, 7, -3), (-5, 10.4, -3), (5, 10.4, -3), (6, 7, -3)], 0.6, "grey_dk")


def fuel_can():
    block(0, -1, 0, 21, 22, 9, "red", 1.4)
    block(0, -1, 4.4, 16.4, 16.4, 0.7, "red_dk", 0.3)
    for a in (45, -45):
        block(0, -1, 4.9, 20, 1.8, 0.8, "red", 0.2, (0, 0, a))
    block(0, -1, 5.1, 4, 4, 0.9, "red", 0.3)
    lathe(0, -12, 0, [(0, 0), (0.1, 0)], "red_dk")
    for s in (-1, 1):
        block(s * 10.4, -1, 0, 0.5, 20, 1, "red_dk", 0.1)
    for z in (-2.6, 0, 2.6):
        rod([(-8, 9.8, z), (-7.4, 12.6, z), (1.6, 12.6, z), (2.4, 9.8, z)], 0.62, "red_dk")
    disc(7, 11, 0, 2.1, 3.6, "red_dk", (0, 0, -18))
    disc(7.8, 13.2, 0, 2.7, 1.7, "black", (0, 0, -18))
    block(5.4, 14.2, 0, 3.4, 0.7, 1.2, "steel", 0.1, (0, 0, -18))
    block(0, -8.6, 5, 5.6, 2, 0.4, "paper", 0)


def holy_grail():
    lathe(
        0,
        0,
        0,
        [
            (7.6, -13),
            (8, -12.6),
            (8, -11.8),
            (6.4, -11),
            (3, -9.8),
            (1.7, -8),
            (1.5, -6.4),
            (2.6, -5.6),
            (3.1, -4.6),
            (2.6, -3.6),
            (1.5, -2.8),
            (1.6, -1.6),
            (3.6, -0.2),
            (7.4, 2),
            (9.6, 5.4),
            (10.4, 9.4),
            (10.6, 12.4),
            (11, 12.8),
            (11, 13.8),
            (10, 14),
        ],
        "gold",
        n=32,
    )
    for r, y in ((8.15, -12.4), (3.2, -4.75), (11.1, 13.1)):
        ring(0, y, 0, r - 0.3, 0.5, "gold_lt", (0, 0, 0), n=32)
    lathe(0, 0, 0, [(9.95, 5.5), (10.75, 8.9)], "gold_dk", n=32)
    lathe(0, 0, 0, [(9, 3.7), (9.6, 4.6)], "gold_lt", n=32)
    for a, c in ((-64, "green"), (-32, "blue_lt"), (0, "red_lt"), (32, "blue_lt"), (64, "green")):
        r = math.radians(a)
        block(10.5 * math.sin(r), 7.2, 10.5 * math.cos(r), 2.5, 2.5, 1.4, c, 0.6, (-12, a, 45))
    for a in range(-75, 76, 15):
        r = math.radians(a)
        block(10.75 * math.sin(r), 10.6, 10.75 * math.cos(r), 0.8, 0.8, 0.5, "gold_lt", 0.2, (0, a, 0))
    lathe(0, 0, 0, [(9.4, 13.6), (9.4, 13.9)], "inside", n=32)


def tag(col, lt, mark):
    for i, (x, y, z, a) in enumerate(((3.6, -2.2, -1, 14), (-3.2, -1.6, 0.6, -8))):
        q = rotm((0, 0, a))
        o = lambda u, v, w: tuple(Vector((x, y, z)) + q @ Vector((u, v, w)))
        block(*o(0, 0, 0), 9.6, 14.4, 0.9, col, 0.3, (0, 0, a))
        block(*o(0, 0, 0.5), 8.4, 13.2, 0.3, lt, 0.1, (0, 0, a))
        disc(*o(0, 5.4, 0.6), 0.95, 0.5, "inside", tuple((90, 0, 0)), c=0, n=12)
        ring(*o(0, 5.4, 0.75), 1.15, 0.25, col, (90, 0, 0), n=14)
        for k, w in enumerate((6.2, 4.6, 6.2, 3.4)):
            block(*o(-(6.2 - w) / 2, 2.6 - k * 2.1, 0.75), w, 0.9, 0.3, mark, 0, (0, 0, a))
    n = 17
    for k in range(n):
        t = math.pi * k / (n - 1)
        lathe(
            -6.4 * math.cos(t) - 0.4 + 0.0 * k,
            4.8 + 7.6 * math.sin(t),
            0.4,
            [(0.2, -0.7), (0.6, -0.4), (0.72, 0), (0.6, 0.4), (0.2, 0.7)],
            "steel",
            n=8,
        )


def dog_tag():
    tag("steel", "steel_lt", "grey_dk")


def bloxov_tag():
    tag("gold_dk", "black", "gold")


def bon_tag():
    tag("gold_dk", "gold", "red_dk")


def gold_bar():
    block(0, 0, 0, 25, 8, 12, "gold", 0.6, t=(0.84, 0.7))
    block(0, 4.05, 0, 17, 0.3, 5.6, "gold_dk", 0)
    block(0, 0.2, 5.05, 13, 4, 0.5, "gold_dk", 0.2, (-12.5, 0, 0))
    pixels(
        ["###.###.###", "#.#.#.#.#.#", "###.###.###", "..#...#...#", "###.###.###"],
        {"#": "gold_lt"},
        0,
        0.3,
        5.35,
        0.68,
        0.3,
        (-12.5, 0, 0),
    )


def golden_toilet():
    block(0, 12, -6, 23, 17, 8.6, "gold", 1.1, t=(1.04, 1))
    block(0, 21.4, -6, 25.6, 2.6, 10.4, "gold_dk", 0.8)
    block(0, 22.9, -6, 8, 0.6, 4, "gold", 0.2)
    disc(-7.6, 17, -1.4, 1.2, 1, "gold_lt", (90, 0, 0))
    block(-5.8, 16.7, -0.6, 4.8, 1.2, 0.8, "gold_lt", 0.3, (0, 0, -10))
    block(0, 11, -1.6, 17, 9, 0.4, "gold_dk", 0.3)
    block(0, 11, -1.4, 15.4, 7.4, 0.4, "gold", 0.3)
    lathe(0, 3, 4, [(9.4, -1.4), (11, -1), (11.2, 0.4), (10.4, 1.2)], "gold_dk", n=28, sz=1.05)
    lathe(0, 3, 4, [(10.6, 1), (10.8, 1.6), (10.2, 2.2)], "gold_lt", n=28, sz=1.05)
    lathe(0, 0, 4, [(5.4, -10), (5.6, -8), (7, -5), (9.4, -1.6), (10, 1.6)], "gold", n=28, sz=1.05)
    lathe(0, -10, 3, [(8.6, -5.4), (8.8, -3.8), (7, -2.8), (5.8, -1), (5.4, 0.4)], "gold_dk", n=28, sz=1.1)
    for s in (-1, 1):
        disc(s * 7, -13.4, 6.4, 0.8, 0.8, "gold_lt")


def two(x, f):
    for s in (-1, 1):
        f(s * x, s)


def strap(x, y0, y1, z, w=2, col="black"):
    block(x, (y0 + y1) / 2, z, w, y1 - y0, 0.6, col, 0.15)


def buckle(x, y, z, w=3, col="steel"):
    block(x, y, z, w, 2.2, 0.8, col, 0.25)
    block(x, y, z + 0.3, w - 1.4, 0.9, 0.6, "black", 0.1)


def pouch(x, y, z, w, h, d, col, flap, tab=None, fh=2.4, c=0.6):
    block(x, y, z, w, h, d, col, c, t=(0.96, 0.94))
    block(x, y + h / 2 - fh / 2 + 0.3, z + 0.3, w + 0.7, fh, d + 0.7, flap, c * 0.8)
    block(x, y + h / 2 - fh + 0.35, z + d / 2 + 0.55, w * 0.9, 0.25, 0.3, "inside", 0)
    if tab:
        block(x, y + h / 2 - fh + 0.6, z + d / 2 + 0.8, 1.5, 2.6, 0.5, "black", 0.15)
        block(x, y + h / 2 - fh - 0.4, z + d / 2 + 1, 2, 1.3, 0.6, tab, 0.2)


def arch(y, z, w=6, h=2.6, r=0.75, col="black", x=0):
    rod(
        [
            (x - w / 2, y, z),
            (x - w / 2 + 0.2, y + h * 0.7, z),
            (x - w / 2 + 1.2, y + h, z),
            (x + w / 2 - 1.2, y + h, z),
            (x + w / 2 - 0.2, y + h * 0.7, z),
            (x + w / 2, y, z),
        ],
        r,
        col,
    )


def roll(y, z, w, r, col, sc="black", bc="steel"):
    disc(0, y, z, r, w, col, (0, 0, 90), c=0.7, n=22)
    for s in (-1, 1):
        for q, cc in ((r * 0.72, "inside"), (r * 0.6, col), (r * 0.34, "inside"), (r * 0.2, col)):
            disc(s * (w / 2 + 0.03 * (r - q)), y, z, q, 0.2, cc, (0, 0, 90), c=0, n=22)
        disc(s * w * 0.28, y, z, r + 0.25, 1.8, sc, (0, 0, 90), c=0.1, n=22)
        buckle(s * w * 0.28, y + 0.4, z + r + 0.3, 2.6, bc)


def stitch(x, y, z, w, col, vert=False, n=7):
    for i in range(n):
        o = (i - (n - 1) / 2) * w / n
        block(
            x + (0 if vert else o),
            y + (o if vert else 0),
            z,
            *((0.25, w / n * 0.55) if vert else (w / n * 0.55, 0.25)),
            0.2,
            col,
            0
        )


# ---- gear
def pack(main, dark, trim, rollc, wing):
    block(0, 0, 0, 15, 15.5, 8, main, 1.4, t=(0.93, 0.92))
    block(0, 7.4, 0.4, 15.6, 4.6, 9.4, dark, 1.5, t=(0.88, 0.84))
    block(0, 4.2, 4.5, 14, 3.4, 1, dark, 0.5)
    stitch(0, 3.1, 5.05, 12.6, trim, n=13)
    for x in (-4, 4):
        strap(x, 2.6, 9, 5.3, 1.8)
        block(x, 8.8, 4, 1.8, 1.6, 2.4, "black", 0.2, (-40, 0, 0))
        buckle(x, 2.9, 5.6, 2.9)
        strap(x, -1.2, 2.2, 4.6, 1.5)
    for x in (-3.7, 3.7):
        pouch(x, -4, 4.8, 6.4, 6.6, 2.8, main, dark, "steel")
    for x in (-8.6, 8.6):
        pouch(x, -2.6, 0, 3.2, 9.4, 6, main, wing, None, 2.8)
        block(x + (0.0 if 1 else 0), -1.4, 3.3, 1.1, 4.2, 0.5, "black", 0.1)
        block(x, -2.6, 3.6, 1.7, 1.2, 0.6, "steel", 0.2)
    roll(-10.6, 0.6, 17, 2.9, rollc)
    arch(9.4, -1.6)
    for s in (-1, 1):
        rod(
            [(s * 6, 7, -4.2), (s * 8, 5, -5.6), (s * 8.9, 1, -6), (s * 8.4, -3, -5.6), (s * 7, -6.6, -4.4)], 0.95, dark
        )


def backpack_large():
    pack("wood", "olive_dk", "olive_lt", "tan", "olive_dk")


def backpack_raid():
    pack("raijin", "purple_dk", "purple_lt", "purple", "purple")


def backpack_small():
    block(0, -1, 0, 14.6, 16.5, 7.6, "blue", 1.8, t=(0.9, 0.9))
    block(0, 5.4, 0.3, 14, 4.6, 8, "navy", 1.7, t=(0.84, 0.84))
    rod([(-5.6, 3, 4.2), (-5.4, 5.8, 4), (-3.6, 7.2, 3.8), (3.6, 7.2, 3.8), (5.4, 5.8, 4), (5.6, 3, 4.2)], 0.3, "steel")
    block(5.7, 2, 4.4, 0.9, 2, 0.5, "yellow", 0.2)
    block(0, -4.4, 4.4, 11, 7.4, 2.6, "blue", 0.9, t=(0.95, 0.9))
    block(0, -1.8, 5.8, 10, 0.6, 0.4, "steel", 0.1)
    block(3.9, -2.9, 6, 0.9, 1.8, 0.4, "yellow", 0.2)
    block(0, -5.2, 5.75, 6, 3, 0.3, "navy", 0.2)
    stitch(0, -7.4, 5.8, 9.6, "blue_lt", n=10)
    block(0, 2.4, 4, 4.6, 2.6, 0.4, "paper", 0.3)
    block(-0.4, 2.8, 4.25, 3, 0.4, 0.2, "steel_dk", 0)
    block(-0.8, 2, 4.25, 2.2, 0.4, 0.2, "steel_dk", 0)
    for x in (-7.8, 7.8):
        block(x, -5, 0, 1.8, 6.6, 5, "navy", 0.7)
    arch(7.4, -1.2)
    for s in (-1, 1):
        rod(
            [(s * 5.6, 6, -4), (s * 7.6, 4, -5.4), (s * 8.4, 0, -5.8), (s * 7.8, -4, -5.4), (s * 6.6, -7.4, -4)],
            0.9,
            "navy",
        )


def shell(main, trim, k=0):
    block(0, -4.4, 2.6, 16.6, 10.6, 3.2, main, 0.8, t=(0.96, 1))
    block(0, 2.4, 2.5, 12.6, 4.6, 3, main, 0.7, t=(0.94, 1))
    block(0, -4.4, -2.8, 16, 10.6, 2.2, trim, 0.6)
    block(0, 3.4, -2.8, 12.4, 6.6, 2.2, trim, 0.5)
    block(0, 3.2, -1.6, 8.4, 6, 0.2, "inside", 0)
    for s in (-1, 1):
        block(s * 4.7, 5.2, 2.4, 3.2, 3.6, 3, trim, 0.5)
        block(s * 4.7, 7.2, 0, 3.2, 1.8, 7.4, trim, 0.7)
        block(s * 4.7, 4.4, 4.1, 2.4, 1.5, 0.6, "steel", 0.2)
        block(s * 4.7, 4.4, 4.4, 1.2, 0.6, 0.4, "black", 0)
        for y in (-2.6, -6.4):
            block(s * 8.2, y, 0, 0.9, 2, 5.4, "black", 0.2)
            block(s * 8.6, y, 1.4, 0.6, 2.6, 1.8, "steel", 0.2)
        block(s * 7.6, -4.6, 0, 1.2, 8, 4.6, trim, 0.3)
    rod([(-3.4, 6.4, 3.4), (-3, 4.9, 3.8), (0, 4.3, 4), (3, 4.9, 3.8), (3.4, 6.4, 3.4)], 0.45, trim)
    block(0, -9.6, 2.6, 16.8, 1, 3.5, trim, 0.3)


def armor_light():
    shell("wood", "olive_dk")
    block(0, -2.4, 4.2, 1.5, 13.4, 0.4, "black", 0.1)
    for i in range(12):
        block(0, -8.4 + i * 1.1, 4.5, 1, 0.45, 0.2, "steel_dk", 0)
    block(0, 3, 4.8, 1.5, 1.6, 0.6, "steel", 0.2)
    block(0, 1.6, 4.9, 0.7, 1.8, 0.4, "steel_lt", 0.1)
    for x in (-4.5, 4.5):
        pouch(x, -6, 4.8, 6, 5.6, 2, "wood", "olive_dk", "steel", 2)
    for x in (-3.6, 3.6):
        pouch(x, 0.8, 4.4, 4.2, 3.6, 1.1, "wood", "olive_dk", None, 1.5, 0.4)
        block(x, 1.3, 5.3, 0.8, 0.8, 0.3, "steel", 0.1)


def plates(main, trim, plate, slot, flap, side, gro, sh, edge):
    shell(main, trim)
    block(0, 0.1, 4.8, 11.4, 7.4, 1.8, plate, 1.2)
    block(0, 0.1, 5.7, 9.4, 5.6, 0.4, edge, 0.9)
    block(0, 0.1, 5.85, 8.6, 4.8, 0.4, plate, 0.8)
    for y in (1.3, -0.8):
        block(0, y, 6.2, 7, 1.1, 0.4, slot, 0.15)
        [block(-2.6 + i * 1.75, y, 6.4, 0.3, 1.1, 0.2, "inside", 0) for i in range(4)]
    for x in (-4.8, 4.8):
        for y in (-2.7, 2.9):
            disc(x, y, 5.8, 0.55, 0.5, "steel_lt", (90, 0, 0), c=0.15, n=10)
    for x in (-5.4, 0, 5.4):
        block(x, -3.9, 4.8, 3, 1.8, 1.4, "black", 0.2)
        pouch(x, -6.9, 5, 4.8, 5, 2.2, main, flap, "steel", 1.8, 0.5)
    for s in (-1, 1):
        block(s * 8.9, 3.2, 0.4, 4, 4.6, 6, side, 0.6, (0, 0, s * 12))
        block(s * 8.3, 5.6, 0.6, 4.8, 4.6, 7.2, sh, 0.7, (0, 0, s * 12))
        block(s * 8.5, 3.9, 4.3, 4.6, 0.6, 0.4, edge, 0.1, (0, 0, s * 12))
        disc(s * 8.1, 6.2, 4.2, 0.6, 0.5, "steel_lt", (90, 0, 0), c=0.15, n=10)
        block(s * 9, -4.8, 0, 1.6, 7, 6, side, 0.6)
    block(0, -11.6, 3, 8, 4, 2, gro, 0.9, (0, 0, 0), (1.12, 1))
    stitch(0, -12.4, 4.05, 5.6, edge, n=6)


def armor_heavy():
    plates("urban", "grey_dk", "grey", "iron", "iron", "grey", "grey_dk", "urban", "steel")


def armor_assault():
    plates("raijin", "black", "purple_dk", "purple", "purple_dk", "raijin", "black", "purple", "purple_lt")


# ---- mags
def mag(col="black", ext=False, tab=None):
    pts = [(-2.6, 8, -4), (-2.2, 4, -2), (-1.4, 0, 3), (0, -4, 9), (2, -8, 14)] + ([(4.4, -11.6, 19)] if ext else [])
    for i, (x, y, a) in enumerate(pts):
        block(x, y, 0, 7, 4.7, 4.6, col if i < 5 else "iron", 0.3, (0, 0, a))
        q = rotm((0, 0, a))
    for i, (x, y, a) in enumerate(pts):
        for o in (-1.7, 1.7):
            v = rotm((0, 0, a)) @ Vector((o, 0, 0))
            block(x + v.x, y + v.y, 2.4, 1, 4.4, 0.5, "grey_dk" if i < 5 else "steel_dk", 0.15, (0, 0, a))
    x, y, a = pts[-1]
    v = rotm((0, 0, a)) @ Vector((0, -2.9, 0))
    block(x + v.x, y + v.y, 0, 8.4, 1.6, 5.6, "steel_dk", 0.4, (0, 0, a))
    if ext:
        v = rotm((0, 0, a)) @ Vector((0, 2.4, 0))
        block(x + v.x, y + v.y, 0, 7.6, 0.8, 5.2, "orange", 0.1, (0, 0, a))
    if tab:
        v = rotm((0, 0, a)) @ Vector((0, -5, 0))
        rod(
            [
                (x + v.x - 2.6, y + v.y + 2, 0),
                (x + v.x - 1.6, y + v.y - 1.4, 0),
                (x + v.x + 1.4, y + v.y - 2, 0),
                (x + v.x + 3.4, y + v.y + 0.8, 0),
            ],
            0.75,
            tab,
        )
    for k in (0, 1):
        lathe(-4.6, 10.4 + k * 1.3, 0, [(0.8, 0), (0.85, 4.4), (0.6, 5.2), (0.6, 5.4)], "brass", (0, 0, -94), n=12)
        lathe(0.6, 10.1 + k * 1.3, 0, [(0.58, 0), (0.4, 1.6), (0.05, 2.6)], "copper", (0, 0, -94), n=12)


def ext_mag():
    mag("iron", ext=True)


def fast_mag():
    mag("iron", tab="orange")


def drum_mag():
    disc(0, -4, 0, 9.6, 7, "black", (90, 0, 0), c=0.9, n=32)
    ring(0, -4, 3.4, 8, 0.4, "iron", (90, 0, 0), n=32)
    disc(0, -4, 3.6, 4, 0.8, "steel_dk", (90, 0, 0), n=24)
    disc(0, -4, 4.2, 1.5, 0.8, "steel_lt", (90, 0, 0), n=16)
    for a in range(0, 360, 45):
        r = math.radians(a)
        block(6 * math.cos(r), -4 + 6 * math.sin(r), 3.6, 3, 0.9, 0.6, "iron", 0.2, (0, 0, a))
    block(0, 7.4, 0, 6.4, 8, 5, "black", 0.4)
    for x in (-1.6, 1.6):
        block(x, 7.4, 2.6, 1, 7, 0.5, "iron", 0.15)
    for k in (0, 1):
        lathe(-2.8, 11.8 + k * 0.9, 0, [(0.8, 0), (0.85, 3.6), (0.6, 4.3)], "brass", (0, 0, -90), n=12)
        lathe(1.4, 11.8 + k * 0.9, 0, [(0.58, 0), (0.4, 1.5), (0.05, 2.4)], "copper", (0, 0, -90), n=12)


# ---- meds, food
def trauma_kit():
    block(0, 0, 0, 24, 18.5, 9.5, "olive", 1.7)
    block(0, 5.2, 0, 24.4, 0.8, 9.9, "black", 0.1)
    for i in range(20):
        block(-11 + i * 1.16, 5.2, 5, 0.5, 1, 0.2, "steel_dk", 0)
    block(9.4, 4, 5.3, 1, 2.4, 0.5, "steel_lt", 0.2)
    block(0, -2.2, 4.9, 12, 10.6, 0.4, "olive_dk", 0.6)
    block(0, -2.2, 5.15, 10.6, 9.2, 0.4, "white", 0.5)
    block(0, -2.2, 5.45, 2.7, 7.4, 0.4, "green", 0)
    block(0, -2.2, 5.45, 7.4, 2.7, 0.4, "green", 0)
    for x in (-9, 9):
        strap(x, -9, 4.6, 5, 1.8, "olive_dk")
        buckle(x, -1.6, 5.3, 2.8)
    for x in (-12.6, 12.6):
        block(x, -3, 0, 2.2, 9, 6.4, "olive_dk", 0.8)
    block(0, 9.4, 0, 10, 0.6, 2, "olive_dk", 0.2)
    arch(9, 0, 8, 3)


def med_supplies():
    block(0, -2.6, 0, 18, 10.6, 10, "white", 0.6)
    block(0, 2.5, 0, 18.4, 1.6, 10.4, "blue", 0.3)
    block(0, -3, 5.15, 2.3, 6.6, 0.4, "blue", 0)
    block(0, -3, 5.15, 6.6, 2.3, 0.4, "blue", 0)
    block(0, -7.2, 5.1, 18, 0.7, 0.3, "blue_lt", 0)
    lathe(
        -7.6,
        6.2,
        1.6,
        [(1.4, 0), (1.5, 0.3), (1.5, 8.6), (0.7, 9.4), (0.45, 9.8), (0.45, 11)],
        "glass_lt",
        (0, 0, -84),
        n=16,
    )
    lathe(-7.2, 6.2, 1.7, [(1.55, 0.4), (1.55, 4)], "red_lt", (0, 0, -84), n=16)
    lathe(-11, 5.8, 1.6, [(1.5, 0), (1.5, 0.6), (0.5, 0.7), (0.5, 3.4)], "steel_lt", (0, 0, -84), n=12)
    rod([(3.2, 7.4, 1.6), (7, 7.8, 1.6)], 0.16, "steel")
    lathe(5.6, 3.2, -1.6, [(1.8, 0), (1.8, 3.6), (1.2, 4.4), (1.2, 5)], "orange", n=16)
    disc(5.6, 8.6, -1.6, 1.6, 1.4, "white", n=16)
    disc(-4.6, 5, -2, 2.4, 4, "white", (0, 0, 0), n=18)
    ring(-4.6, 7, -2, 1.3, 0.2, "bone", (0, 0, 0))


def ration():
    block(0, 0, 0, 15, 19, 5.4, "coyote", 1.2, t=(0.98, 0.8))
    for s in (-1, 1):
        block(0, s * 9.4, 0, 15.8, 2, 2.2, "coyote_dk", 0.3)
        [block(-7 + i * 1.28, s * 9.4, 1.2, 0.5, 1.8, 0.3, "tan", 0) for i in range(12)]
    block(0, 0.6, 2.75, 11.6, 8.6, 0.4, "paper", 0.2)
    block(0, 3.4, 3, 10, 1.5, 0.3, "olive_dk", 0)
    block(-1.4, 1, 3, 6.8, 0.7, 0.3, "grey_dk", 0)
    block(-2.4, -0.6, 3, 4.8, 0.7, 0.3, "grey_dk", 0)
    block(-1.8, -2.2, 3, 6, 0.7, 0.3, "grey_dk", 0)
    pixels([".#.", "###", "#.#", "###"], {"#": "rust"}, 3.7, -0.8, 3.05, 0.9, 0.3)
    block(4.6, -6, 2.6, 4, 1.6, 0.3, "red", 0.1, (0, 0, 8))


# ---- papers
def lines(x, y, z, w, n, gap, rot, col="grey_dk", h=0.6):
    q = rotm(rot)
    for i in range(n):
        ww = w * (1, 0.92, 1, 0.7, 0.96, 0.5)[i % 6]
        v = q @ Vector((-(w - ww) / 2, -i * gap, 0))
        block(x + v.x, y + v.y, z, ww, h, 0.2, col, 0, rot)


def folder(k):
    block(0, 0, -0.4, 18, 22.6, 0.8, "coyote_dk", 0.2)
    block(-4.6, 12, -0.4, 7.6, 2.4, 0.8, "coyote_dk", 0.4)
    block(-4.6, 12.1, 0.1, 5.4, 1.1, 0.2, "paper", 0)
    r = (0, 0, -3)
    block(0.9, 0.7, 0.4, 15.4, 20.4, 0.4, "white", 0.1, r)
    block(0.2, 0.1, 0.8, 15.6, 20.4, 0.4, "paper", 0.1)
    block(-4.2, 6.6, 1.1, 4.8, 5.4, 0.3, "grey_dk", 0.1)
    disc(-4.2, 7.6, 1.3, 1.1, 0.2, "steel_lt", (90, 0, 0), c=0, n=12)
    block(-4.2, 5.2, 1.3, 3.2, 1.7, 0.2, "steel_lt", 0.3)
    lines(3.2, 8.6, 1.1, 6.4, 4, 1.5, (0, 0, 0))
    lines(0.2, 1.8, 1.1, 12, 4, 1.6, (0, 0, 0))
    block(3.4, -6.4, 1.1, 7, 3.6, 0.3, "red_lt", 0.2, (0, 0, 10))
    block(3.4, -6.4, 1.3, 5.8, 2.5, 0.2, "paper", 0.1, (0, 0, 10))
    lines(3.4, -6, 1.45, 4.4, 2, 0.9, (0, 0, 10), "red_lt", 0.5)
    for i in range(k):
        block(-6.2 + i * 1.7, -7.6, 1.1, 0.8, 3.2, 0.3, "black", 0)
    rod(
        [
            (4.8, 11.6, 1.4),
            (4.8, 7.6, 1.4),
            (6, 7.2, 1.4),
            (6.8, 7.8, 1.4),
            (6.8, 12.2, 1.2),
            (5.8, 12.8, 1),
            (4, 12.2, -0.8),
            (4, 9, -1),
        ],
        0.2,
        "steel",
    )


def nine_file_1():
    folder(1)


def nine_file_2():
    folder(2)


def nine_file_3():
    folder(3)


def intel_novarra():
    block(-1, -0.4, -0.5, 18, 23, 0.8, "olive", 0.3)
    r = (0, 0, -6)
    block(1.8, 0.9, 0.2, 16, 21, 0.4, "white", 0.1, r)
    r = (0, 0, -3)
    block(1, 0.6, 0.7, 16, 21, 0.4, "paper", 0.1, r)
    pixels(
        ["bbbbb", "bbwbb", "bwwwb", "bbwbb", ".bbb.", "..b.."], {"b": "blue", "w": "white"}, -3.6, 7.4, 1, 0.85, 0.3, r
    )
    lines(3.8, 9, 1, 7, 3, 1.6, r)
    lines(0.6, 2.6, 1, 12.4, 6, 1.65, r)
    block(5.4, -7.4, 1.05, 5.6, 3.2, 0.3, "red_lt", 0.2, (0, 0, 9))
    block(5.4, -7.4, 1.25, 4.2, 1.8, 0.2, "paper", 0, (0, 0, 9))
    block(-3.4, -8.4, 1, 5, 0.35, 0.2, "blue_dk", 0, (0, 0, 12))
    block(-2.4, -8.2, 1, 3, 0.35, 0.2, "blue_dk", 0, (0, 0, -16))


def intel_exion():
    block(0, 0, 0, 26, 17.4, 1.4, "black", 0.4)
    for s in (-1, 1):
        block(s * 6.2, 2.6, 0.9, 15, 0.5, 0.4, "grey_dk", 0, (0, 0, s * 34))
        block(s * 8, -4.6, 0.8, 12.4, 0.35, 0.3, "iron", 0, (0, 0, s * -38))
    disc(0, -1.4, 1.2, 4.9, 1.2, "red", (90, 0, 0), c=0.4, n=22)
    ring(0, -1.4, 1.8, 4, 0.3, "red_dk", (90, 0, 0), n=22)
    for a in (45, -45):
        block(-0.9, -1.4, 2, 4.4, 0.95, 0.4, "bone", 0, (0, 0, a))
    block(2.2, -1.4, 2, 0.95, 3.8, 0.4, "bone", 0)
    lines(-8, -6.6, 0.85, 5, 2, 1, (0, 0, 0), "grey", 0.45)


# ---- tech
def phone():
    block(0, 0, 0, 12.4, 23, 1.8, "black", 0.9)
    block(0, 0, 0, 12.8, 20, 1, "steel_dk", 0.3)
    block(0, 0.2, 0.95, 11, 19.6, 0.3, "blue_dk", 0.5)
    block(0, 8.9, 1.15, 3.4, 0.5, 0.2, "black", 0)
    block(0, -8.8, 1.15, 4, 0.5, 0.2, "steel_lt", 0)
    for i, (x, y) in enumerate(((-3, 3.6), (0, 3.6), (3, 3.6), (-3, 0.6), (0, 0.6), (3, 0.6))):
        block(x, y, 1.15, 2, 2, 0.2, ("green_lt", "orange", "blue_lt", "yellow", "red_lt", "steel_lt")[i], 0.4)
    block(0, 6.8, 1.15, 5, 1, 0.2, "white", 0)
    for p in (
        ((5.2, -1.4), (2.4, -3.4), (1.6, -5.4), (-1.8, -6.4), (-3, -9.4)),
        ((2.4, -3.4), (3.4, -6.4), (5.2, -7.4)),
        ((1.6, -5.4), (1.8, -9.4)),
    ):
        rod([(x, y, 1.35) for x, y in p], 0.17, "white")


def laptop():
    block(0, -6.6, 2.4, 31, 1.8, 17, "steel_dk", 0.5)
    block(0, -5.65, 1.4, 27, 0.2, 9, "black", 0.1)
    for j in range(4):
        for i in range(12):
            block(-12.1 + i * 2.2, -5.45, -1.8 + j * 2.1, 1.7, 0.4, 1.5, "iron", 0.1)
    block(0, -5.6, 8.4, 8, 0.2, 3.4, "grey", 0.1)
    block(0, 3.4, -7.4, 31, 19, 1.4, "steel_dk", 0.6, (-8, 0, 0))
    block(0, 3.6, -6.6, 28, 16, 0.3, "blue_dk", 0.2, (-8, 0, 0))
    r = (-8, 0, 0)
    block(-6.4, 8.6, -5.8, 12, 1.2, 0.2, "cyan", 0, r)
    lines(-6, 6.2, -6, 12, 5, 1.9, r, "blue_lt", 0.7)
    for i, h in enumerate((3, 5, 4, 7, 9)):
        block(
            4 + i * 2.2,
            -1.6 + h / 2,
            -5.6,
            1.5,
            h,
            0.3,
            ("green_lt", "green_lt", "yellow", "green_lt", "green_lt")[i],
            0,
            r,
        )


def cpu():
    block(0, 0, 0, 20, 20, 1.4, "green", 0.3)
    for i in range(8):
        for s in (-1, 1):
            block(-7.7 + i * 2.2, s * 8.7, 0.8, 1.1, 1.3, 0.3, "gold", 0.1)
            block(s * 8.7, -7.7 + i * 2.2, 0.8, 1.3, 1.1, 0.3, "gold", 0.1)
    block(0, 0, 1.2, 14, 14, 1.4, "steel", 0.6)
    block(0, 0, 1.9, 11.6, 11.6, 0.6, "steel_lt", 0.5)
    lines(-0.6, 3, 2.25, 7.4, 3, 1.8, (0, 0, 0), "grey", 0.7)
    block(3.6, -3.6, 2.25, 1.8, 1.8, 0.2, "grey", 0)
    block(-8.8, -8.8, 0.9, 1.6, 1.6, 0.4, "gold_lt", 0, (0, 0, 45))


def chip(x, y, w, h, z=1, pins=4, col="black"):
    block(x, y, z, w, h, 1.2, col, 0.2)
    for i in range(pins):
        o = (i - (pins - 1) / 2) * h / pins
        for s in (-1, 1):
            block(x + s * (w / 2 + 0.4), y + o, z - 0.3, 1, 0.5, 0.4, "steel_lt", 0)


def mil_chip():
    block(0, 0, 0, 26, 17, 1.2, "green", 0.3)
    for p in (
        ((-11, 5), (-7, 5), (-6, 3)),
        ((-11, -3), (-8, -3), (-7, -1)),
        ((3, 1), (6, 1), (8, 3)),
        ((3, -2), (5, -4), (5, -7)),
        ((-3, -5), (-3, -7)),
        ((0, 6), (0, 8)),
    ):
        rod([(x, y, 0.7) for x, y in p], 0.25, "green_lt")
    chip(-2, 1, 9.4, 9.4, 1.2, 5)
    block(-2, 1, 1.9, 5.6, 5.6, 0.4, "red_dk", 0.3)
    block(-2, 1, 2.2, 3.4, 3.4, 0.3, "red_lt", 0.3)
    chip(8.2, 4.4, 3.4, 4, 1, 3)
    chip(8.2, -1.4, 3.4, 3, 1, 2)
    for y in (6.4, 4.8):
        disc(-10, y - 1, 1, 0.8, 1, "steel_lt", (90, 0, 0), n=10)
    for i in range(11):
        block(-9.6 + i * 1.9, -7.8, 0.1, 1.2, 2.2, 1.5, "gold", 0.1)
    for x in (-11.8, 11.8):
        ring(x, 7.2, 0.6, 0.7, 0.25, "gold", (90, 0, 0), n=12)


def hard_drive():
    block(0, 0, 0, 16, 22.6, 4, "steel", 0.7)
    block(0, 0.8, 2.1, 14.4, 19.4, 0.4, "steel_lt", 0.5)
    disc(-0.6, 3.2, 2.4, 6.2, 0.5, "steel", (90, 0, 0), c=0.15, n=30)
    ring(-0.6, 3.2, 2.65, 4.6, 0.15, "grey", (90, 0, 0), n=28)
    disc(-0.6, 3.2, 2.7, 1.6, 0.6, "steel_dk", (90, 0, 0), n=16)
    block(0, -5.6, 2.45, 12, 5, 0.4, "paper", 0.2)
    lines(-1.6, -4.2, 2.7, 7, 3, 1.3, (0, 0, 0))
    block(4.2, -5.6, 2.7, 2.4, 3, 0.2, "blue", 0)
    block(0, -11.2, 0, 11, 1, 2.6, "black", 0.2)
    [block(-4 + i * 1.15, -11.7, 0.4, 0.6, 0.8, 1.6, "gold", 0) for i in range(8)]
    for x in (-6.6, 6.6):
        for y in (-9.6, 10):
            disc(x, y, 2.4, 0.7, 0.5, "steel_dk", (90, 0, 0), c=0.1, n=10)


def gpu():
    block(0, 0, -2.2, 38, 15.5, 1, "green", 0.2)
    block(0, 0.5, 0.6, 37.6, 14.6, 4.6, "black", 1)
    for x in (-9.6, 9.6):
        disc(x, 0.5, 3, 6.9, 0.6, "iron", (90, 0, 0), c=0.2, n=30)
        disc(x, 0.5, 3.2, 6.2, 0.4, "inside", (90, 0, 0), c=0, n=30)
        for a in range(0, 360, 40):
            r = math.radians(a)
            block(x + 3.7 * math.cos(r), 0.5 + 3.7 * math.sin(r), 3.5, 4.6, 1.6, 0.3, "grey_dk", 0.2, (25, 0, a + 18))
        disc(x, 0.5, 3.8, 1.8, 0.8, "steel", (90, 0, 0), n=18)
    block(0, 0.5, 3.1, 2.2, 13, 0.6, "red", 0.3)
    block(0, 8, 1, 14, 0.6, 2, "red", 0.2)
    block(-19.6, -0.2, 0, 1, 18.4, 6.6, "steel_lt", 0.2)
    [block(-20.2, y, 0, 0.4, 2.6, 4, "black", 0) for y in (-4, 0, 4)]
    block(4, -8.6, -2.2, 20, 1.8, 0.9, "gold", 0.1)
    [block(-5 + i * 1.9, -8.6, -1.7, 0.3, 1.8, 0.2, "gold_dk", 0) for i in range(10)]


# ---- crafting
def scrap():
    block(-6, -1, -1.5, 26, 1.4, 10, "rust", 0.2, (8, 0, 16))
    block(8, -1.4, 1, 24, 1.3, 9, "steel_dk", 0.2, (-10, 0, -18))
    block(8.4, -1.1, 5.4, 20, 1.8, 0.5, "steel", 0.1, (-10, 0, -18))
    for t in (-9, -3, 3):
        v = rotm((8, 0, 16)) @ Vector((t, 1, 4))
        disc(-6 + v.x, -1 + v.y, -1.5 + v.z, 0.8, 0.6, "steel_dk", (8, 0, 16), n=10)
    rod([(-13, -6.6, 5.6), (-4, -3, 6), (4, 1.6, 5), (10, 6.4, 3)], 1.15, "steel")
    disc(10, 6.4, 3, 1.5, 1.2, "rust", (0, 0, -52))
    n = 8
    disc(-1.6, -4.4, 7.4, 3.2, 1.6, "steel_dk", (80, 0, 0), n=20)
    [
        block(
            -1.6 + 3.5 * math.cos(i * math.pi / 4),
            -4.4 + 3.5 * math.sin(i * math.pi / 4),
            7.4,
            1.6,
            1.6,
            1.4,
            "steel_dk",
            0.2,
            (0, 0, i * 45),
        )
        for i in range(8)
    ]
    disc(-1.6, -4.4, 8, 1.2, 1.4, "inside", (80, 0, 0), c=0, n=14)


def bolt(x, y, z, rot, ln=11, col="steel"):
    R = rotm(rot)
    at = lambda h: tuple(Vector((x, y, z)) + R @ Vector((0, h, 0)))
    lathe(*at(0), [(2.9, 0), (3.3, 0.4), (3.3, 2.2), (2.8, 2.6)], "steel_dk" if col == "steel" else "steel", rot, n=6)
    lathe(*at(0), [(1.5, 2.4), (1.5, 2.4 + ln), (1.1, 3 + ln)], col, rot, n=14)
    for k in range(int(ln / 1.2) - 2):
        ring(*at(5 + k * 1.15), 1.45, 0.32, col, rot, n=14, m=5)


def nut(x, y, z, rot, col="steel_lt"):
    lathe(x, y, z, [(3, -1.2), (3.5, -0.8), (3.5, 0.8), (3, 1.2)], col, rot, n=6)
    R = rotm(rot)
    for s in (-1, 1):
        v = R @ Vector((0, s * 1.2, 0))
        disc(x + v.x, y + v.y, z + v.z, 1.7, 0.2, "inside", rot, c=0, n=16)


def bolts():
    bolt(-9, -2, 0, (0, 0, -58), 14)
    bolt(-1, -9, 3, (0, 0, -68), 9, "steel_lt")
    nut(-6.6, -8.4, 5, (75, 0, 8))
    nut(-5.4, 7, 0, (78, 0, -14), "steel_lt")


def wires():
    for k, (R, z, o) in enumerate(((8, 0, 0), (7.9, 1.5, 0.5), (7.8, -1.5, -0.5), (6.7, 0.8, 0.3), (6.6, -0.9, -0.3))):
        ring(o, o * 0.4, z, R, 0.85, "copper" if k % 2 == 0 else "rust", (90, 0, 0), n=32)
    for a in (20, 160, 270):
        r = math.radians(a)
        block(7.4 * math.cos(r), 7.4 * math.sin(r), 0, 4.2, 2, 5.4, "black", 0.4, (0, 0, a))
    rod([(5.8, 5.6, 1.6), (8.6, 8.6, 2), (12, 9.2, 2), (14, 7, 2)], 0.85, "red_lt")
    rod([(14, 7, 2), (15.2, 5.2, 2)], 0.4, "copper")
    rod([(6.4, -4.8, 1.6), (10, -7.4, 2), (13, -6.6, 2)], 0.85, "blue")
    rod([(13, -6.6, 2), (15, -5.8, 2)], 0.4, "copper")


def gunpowder():
    lathe(0, 0, 0, [(7.6, -7), (8.2, -6.6), (8.2, -5.8), (7.8, -5.5), (7.8, 5.6), (8.2, 5.9), (8.2, 6.6)], "iron", n=28)
    lathe(0, 0, 0, [(8.5, 5.8), (8.6, 6.2), (8.6, 8.2), (8, 8.8), (3, 9)], "steel_dk", n=28)
    disc(0, 9.3, 0, 2.6, 1, "steel", n=20)
    ring(0, -5.5, 0, 7.8, 0.35, "steel_dk", (0, 0, 0), n=28)
    wrap(0, -0.2, 0, 7.9, 8.4, "paper", -55, 55)
    wrap(0, 3.5, 0, 8.2, 1.1, "red", -55, 55, 0.2)
    wrap(0, -3.9, 0, 8.2, 0.8, "red", -55, 55, 0.2)
    pixels(
        ["..#...", "..##..", ".###.#", ".#yy##", "##yyy#", ".#yy#."],
        {"#": "orange", "y": "yellow"},
        0,
        -0.3,
        8.3,
        0.95,
        0.3,
        bend=8.3,
    )


# ---- valuables
def gold_watch():
    for s in (-1, 1):
        for k in range(4):
            block(
                0,
                s * (8 + k * 2.5),
                -0.3 - k * 0.35,
                6.6 - k * 0.5,
                2.2,
                1.6,
                "gold_dk" if k % 2 else "gold",
                0.35,
                (s * k * 4, 0, 0),
            )
            block(0, s * (8 + k * 2.5), 0.6 - k * 0.35, 2.2, 1.8, 0.4, "gold_lt", 0.2)
    disc(0, 0, 0.4, 7, 2.6, "gold", (90, 0, 0), c=0.7, n=32)
    ring(0, 0, 1.7, 6, 0.55, "gold_lt", (90, 0, 0), n=32)
    disc(0, 0, 1.8, 5.5, 0.4, "white", (90, 0, 0), c=0, n=30)
    for k in range(12):
        r = math.radians(k * 30)
        block(
            4.6 * math.cos(r),
            4.6 * math.sin(r),
            2.05,
            1.1 if k % 3 == 0 else 0.7,
            0.45,
            0.2,
            "black" if k % 3 == 0 else "grey",
            0,
            (0, 0, k * 30),
        )
    block(0.9, 1.1, 2.2, 0.7, 3.4, 0.3, "black", 0, (0, 0, -40))
    block(-0.9, 1.7, 2.25, 0.5, 4.4, 0.3, "black", 0, (0, 0, 28))
    disc(0, 0, 2.3, 0.6, 0.4, "gold_dk", (90, 0, 0), c=0.1, n=12)
    disc(7.4, 0, 0.4, 1, 1.4, "gold_dk", (0, 0, 90), n=12)


def cash():
    for k in range(9):
        block(
            ((k * 7) % 5 - 2) * 0.14,
            -4 + k * 1.05,
            ((k * 3) % 4 - 1.5) * 0.15,
            23,
            0.95,
            11.4,
            "green_lt" if k % 2 else "green",
            0.1,
            (0, ((k * 5) % 7 - 3) * 0.6, 0),
        )
    block(0, 5.1, 0, 22, 0.2, 10.4, "green", 0)
    block(0, 5.25, 0, 20, 0.15, 8.6, "green_lt", 0)
    block(0, 0.3, 0, 5, 10.4, 12.4, "paper", 0.3)
    block(0, 0.3, 6.2, 5.1, 1.2, 0.3, "red", 0)
    block(0, 1.6, 6.3, 3, 0.5, 0.2, "grey_dk", 0)
    block(0, -1.2, 6.3, 3, 0.5, 0.2, "grey_dk", 0)
    for x in (-7.4, 7.4):
        disc(x, 5.4, 0, 2.4, 0.2, "green", c=0, n=16)


def shield(sc, z, d, col):
    pts = [(0, -11.5), (5.2, -7.6), (8.2, -2.6), (8.8, 3), (8.8, 8.6), (4.4, 8), (0, 9.6)]
    pts = pts + [(-x, y) for x, y in pts[-2:0:-1]]
    bm = bmesh.new()
    a, b = [[bm.verts.new((x * sc * U, y * sc * U, q * d * U / 2)) for x, y in pts] for q in (-1, 1)]
    bm.faces.new(a[::-1])
    bm.faces.new(b)
    for i in range(len(pts)):
        j = (i + 1) % len(pts)
        bm.faces.new((a[i], a[j], b[j], b[i]))
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces[:])
    return smooth_part(bm, col, (0, 0, z), (0, 0, 0))


def novarra_badge():
    shield(1, 0, 1.8, "gold_dk")
    shield(0.95, 0.6, 1.4, "gold")
    shield(0.78, 1.2, 0.9, "blue")
    for s in (-1, 1):
        block(s * 3.4, -3.2, 1.9, 8, 1.2, 0.4, "gold_lt", 0.1, (0, 0, s * 32))
        block(s * 2.9, -5.4, 1.9, 6, 1, 0.4, "gold_lt", 0.1, (0, 0, s * 32))
    block(0, 2.4, 1.9, 5.2, 5.2, 0.6, "white", 0.2, (0, 0, 45))
    block(0, 2.4, 2.2, 3, 3, 0.5, "steel", 0.2, (0, 0, 45))
    for x in (-6, 6):
        disc(x, 6, 1.5, 0.6, 0.8, "gold_lt", (90, 0, 0), c=0.2, n=10)


def exion_medal():
    block(0, 8, -0.4, 9.4, 11, 0.8, "black", 0.1)
    block(0, 8, 0, 3, 11, 0.6, "red", 0)
    [block(s * 3.6, 8, 0, 0.5, 11, 0.6, "steel", 0) for s in (-1, 1)]
    block(0, 13.8, 0, 11, 1.6, 1.8, "steel", 0.3)
    ring(0, 1.6, 0, 1.4, 0.4, "steel_lt", (90, 0, 0), n=16)
    for a in range(0, 360, 45):
        r = math.radians(a)
        block(7 * math.cos(r), -6.4 + 7 * math.sin(r), 0, 3.4, 3.4, 1.2, "steel_dk", 0.4, (0, 0, a + 45))
    disc(0, -6.4, 0.3, 7, 1.8, "steel_dk", (90, 0, 0), c=0.5, n=28)
    ring(0, -6.4, 1.2, 5.8, 0.45, "steel_lt", (90, 0, 0), n=28)
    disc(0, -6.4, 1.1, 5.4, 0.4, "black", (90, 0, 0), c=0, n=28)
    for a in (45, -45):
        block(-1.3, -6.4, 1.6, 5.6, 1.2, 0.6, "red_lt", 0.1, (0, 0, a))
    block(2.7, -6.4, 1.6, 1.2, 4.8, 0.6, "red_lt", 0.1)


def diamond_ring():
    ring(0, -4.6, 0, 6.4, 1.1, "gold", (90, 0, 0), n=36, m=10)
    ring(0, -4.6, 0.9, 6.4, 0.4, "gold_lt", (90, 0, 0), n=36)
    lathe(0, 1.6, 0, [(1.6, 0), (2.6, 1.2), (3, 2.4)], "gold_dk", n=14)
    lathe(0, 3.2, 0, [(0.2, 0), (4.7, 4.4), (4.7, 5), (2.9, 6.8)], "cyan", (0, 22, 0), n=8)
    lathe(0, 3.2, 0, [(2.8, 6.75), (2.7, 6.95)], "white", (0, 22, 0), n=8)
    for a in (20, 110, 200, 290):
        r = math.radians(a)
        rod(
            [
                (2.4 * math.cos(r), 3, 2.4 * math.sin(r)),
                (4.5 * math.cos(r), 7, 4.5 * math.sin(r)),
                (4.4 * math.cos(r), 8.8, 4.4 * math.sin(r)),
            ],
            0.42,
            "gold_lt",
        )
    for s in (-1, 1):
        lathe(s * 5, 0.2, 0, [(0.1, 0), (1.1, 1), (0.7, 1.7)], "cyan", (0, 0, s * -40), n=8)
    block(-1.6, 7.2, 4, 1, 1.6, 0.2, "white", 0, (0, -20, 14))


def vase():
    pr = [
        (5, -14),
        (5.4, -13.6),
        (5.2, -12.6),
        (6.6, -10),
        (9, -6),
        (10, -2),
        (9.8, 1.6),
        (8, 5),
        (5, 7.6),
        (3.8, 9.2),
        (3.8, 11),
        (5.2, 13),
        (6, 13.8),
        (5.4, 14.2),
    ]
    lathe(0, 0, 0, pr, "white", n=34)

    def band(y0, y1, c, o=0.12):
        def rr(y):
            for (a, p), (b, q) in zip(pr, pr[1:]):
                if p <= y <= q:
                    return a + (b - a) * (y - p) / (q - p) + o
            return 1

        lathe(0, 0, 0, [(rr(y0 + (y1 - y0) * i / 3), y0 + (y1 - y0) * i / 3) for i in range(4)], c, n=34)

    for y0, y1 in ((-13.4, -12.7), (-8.2, -7), (3.6, 4.8), (9.4, 10.6), (12.9, 13.7)):
        band(y0, y1, "blue")
    band(-6.6, -6.2, "blue_lt")
    band(2.8, 3.2, "blue_lt")
    for a in (-60, -20, 20, 60):
        pixels(
            ["..#..", ".###.", "##o##", ".###.", "..#.."],
            {"#": "blue", "o": "yellow"},
            9.95 * math.sin(math.radians(a)),
            -1.6,
            9.95 * math.cos(math.radians(a)),
            1.05,
            0.35,
            (0, a, 0),
        )
    for s in (-1, 1):
        rod([(s * 3.8, 10.2, 0), (s * 7.4, 10.8, 0), (s * 9.6, 8.4, 0), (s * 9.4, 5, 0), (s * 8, 3.8, 0)], 0.75, "blue")


def shard(x, y, z, r, h, rot, c="gem"):
    lathe(x, y, z, [(r * 0.7, 0), (r, h * 0.25), (r * 0.95, h * 0.72), (0.12, h)], c, rot, n=6)


def crystal():
    for x, z, r in ((-6, 0, 4), (0, 1.4, 5), (6, 0, 4.2), (-2, 4, 3)):
        lathe(x, -10, z, [(r, 0), (r * 1.05, 1.4), (r * 0.6, 3)], "grey", (0, x * 9, 0), n=7)
    shard(0, -8.6, 0, 3.6, 20, (0, 10, -3))
    shard(-3.4, -8.6, 1, 2.5, 13.4, (0, 25, 24))
    shard(3.8, -8.6, 0.8, 2.7, 14.6, (0, 5, -22), "gem_dk")
    shard(-6, -8.4, 2, 1.7, 8, (0, 0, 46), "gem_dk")
    shard(6.6, -8.4, 2, 1.7, 8.6, (0, 30, -46))
    shard(1.4, -8.4, 4, 1.8, 8.4, (14, 0, -6), "gem_lt")
    block(-1.2, 1.8, 3.3, 0.7, 7, 0.2, "gem_lt", 0, (0, 0, -3))


def tube(caps="steel_dk"):
    lathe(0, 0, 0, [(6, -14), (6.2, -13), (6.2, 13), (6, 14)], "cyan", n=28)
    wrap(0, 0, 0, 6.25, 24, "white", -42, -34, 0.1)
    for s in (-1, 1):
        lathe(0, s * 15.4, 0, [(6.8, -2.4), (7.3, -1.9), (7.3, 1.9), (6.8, 2.4)], caps, n=28)
        ring(0, s * 13, 0, 6.7, 0.5, "steel_lt", (0, 0, 0), n=28)
        for k in range(-3, 4):
            a = math.radians(k * 24)
            block(7.35 * math.sin(a), s * 15.4, 7.35 * math.cos(a), 1, 2.4, 0.4, "black", 0, (0, k * 24, 0))


def storm_cell():
    tube()
    for y in (-8.4, 8.4):
        lathe(0, 0, 0, [(6.5, y - 1), (6.5, y + 1)], "yellow", n=28)
    pixels(
        ["...##", "..##.", ".##..", "#####", "..##.", ".##..", "##..."], {"#": "yellow"}, 0, 0, 6.6, 1.5, 0.7, bend=6.6
    )
    for x, c in ((-3, "red"), (3, "black")):
        disc(x, 18.6, 0, 1.6, 2, c, n=16)
        disc(x, 20, 0, 1, 1.4, "steel_lt", n=14)
    rod([(-3, 20.4, 0), (-2, 22, 0), (2, 22, 0), (3, 20.4, 0)], 0.35, "copper")


def formula():
    tube("grey_dk")
    disc(0, 18.8, 0, 3.4, 2.4, "gold", c=0.6, n=20)
    disc(0, 20.4, 0, 2.2, 1, "gold_dk", n=18)
    wrap(0, -0.6, 0, 6.25, 12, "paper", -46, 46, 0.3)
    wrap(0, 4, 0, 6.5, 1.8, "red", -46, 46, 0.2)
    for k, (y, a) in enumerate(((1.4, 30), (-0.4, 20), (-2.2, 28))):
        wrap(0, y, 0, 6.5, 0.6, "grey_dk", -32, a, 0.2)
    wrap(0, -5, 0, 6.5, 1.4, "black", -32, 32, 0.2)
    for x, y in ((-3.4, 8.6), (2, 10.4), (3.8, -9), (-2, -10), (0.6, 8)):
        lathe(x, y, 5.4, [(0.1, -0.7), (0.7, 0), (0.1, 0.7)], "white", n=8)


def player_tag():
    tag("steel", "steel_lt", "blue")


ITEMS = [
    "rifle_ammo",
    "pistol_ammo",
    "smg_ammo",
    "sniper_ammo",
    "shells",
    "painkillers",
    "beans",
    "water",
    "energy_drink",
    "grenade",
    "bandage",
    "medkit",
    "helmet_basic",
    "helmet_good",
    "helmet_assault",
    "bunker_key",
    "impound_key",
    "count_room_key",
    "armory_key",
    "bank_vault_key",
    "duct_tape",
    "battery",
    "fuel_can",
    "holy_grail",
    "dog_tag",
    "bon_tag",
    "bloxov_tag",
    "gold_bar",
    "golden_toilet",
    "backpack_large",
    "backpack_raid",
    "backpack_small",
    "armor_light",
    "armor_heavy",
    "armor_assault",
    "ext_mag",
    "fast_mag",
    "drum_mag",
    "trauma_kit",
    "med_supplies",
    "ration",
    "nine_file_1",
    "nine_file_2",
    "nine_file_3",
    "intel_novarra",
    "intel_exion",
    "phone",
    "laptop",
    "cpu",
    "mil_chip",
    "hard_drive",
    "gpu",
    "scrap",
    "bolts",
    "wires",
    "gunpowder",
    "gold_watch",
    "cash",
    "novarra_badge",
    "exion_medal",
    "diamond_ring",
    "vase",
    "crystal",
    "storm_cell",
    "formula",
    "player_tag",
]
if __name__ == "__main__":
    for item in sys.argv[1:] or ITEMS:
        reset()
        globals()[item]()
        export(item)
