"""Bloxov loot containers (World art, 0.17): one small model per container look, so a container fits its place
(owner: lockers in the school, safes where they make sense, the rest remodelled to suit the building).

The map generator picks the look for each container (tools/gen_old_bloxov.py, LOOT_LOOKS) and the game swaps the model
in (scripts/loot_container.gd, LOOKS: its name and collision size). What's inside doesn't change: that still comes from
the container's loot table (crate / locker / safe).

Run: python3 art_source/scripts/make_loot.py [look ...]   (all looks if none given)
Writes assets/models/loot/<look>.glb. Every model stands on the floor at the origin with its front facing -z, and is
no bigger than its size in loot_container.gd's LOOKS (that's its collision box). Uses the building kit textures
(art_source/textures/kit) plus art_source/textures/loot/ (flat colours and the decal atlas, 32 px per meter).
"""
import math
import os
import random
import sys

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import make_building as mb  # noqa: E402
from make_building import Atlas, Builder, Canvas, Texture, side_of, uv_world  # noqa: E402

FLAT = {"olive": "olive", "olive_dark": "olive_dark", "gold": "hazard_yellow", "blue": "sky_blue",
        "steel": "steel", "wood_dark": "wood_dark", "green": "green_dark", "orange": "safety_orange",
        "lab_white": "lab_white", "teal": "teal", "liner": "iron_dark",
        "iron": "iron", "tape": "sand"}
mb.PALETTE.update({"safety_orange": "d8662c", "safety_orange_dk": "a94a1d", "lab_white": "dfe5e6"})   # (Riptide looks)


def paint_canvas(rng):
    """Army canvas (the duffel, 0.40.26): olive with a fine weave and a few creases."""
    c = Canvas(32, 32, "olive")
    for y in range(32):
        for x in range(32):
            if (x + y) % 2 == 0 and rng.random() < 0.18:
                c.put(x, y, "olive_dark")
    for _ in range(3):
        x, y = rng.randrange(32), rng.randrange(32)
        for k in range(rng.randrange(4, 9)):
            c.put((x + k) % 32, (y + k // 2) % 32, "olive_dark")
    return c


# ------------------------------------------------------------------------------------------------ decals
def loot_decals(rng):
    a = Atlas(256)

    def safe(c):            # 0.8 x 0.82 m
        c.rect(0, 0, c.w, c.h, "olive_dark")
        c.frame(0, 0, c.w, c.h, "black")
        c.frame(2, 2, c.w - 2, c.h - 11, "yellow_dark")             # gold pinstripe
        c.rect(1, c.h - 10, c.w - 1, c.h - 2, "iron_dark")          # name plate above it
        c.rect(1, 6, 2, 10, "iron"); c.rect(1, c.h - 16, 2, c.h - 12, "iron")   # hinges
        w = Canvas.text_width("BLOXOV")
        c.ctext(0, c.w, c.h - 8, "BLOXOV", "hazard_yellow")
        c.blotch(["olive", "iron_dark"], 4, rng, area=(3, 3, c.w - 3, c.h - 10))

    def locker(c):          # 0.75 x 1.9 m
        c.rect(0, 0, c.w, c.h, "sky_blue")
        c.frame(0, 0, c.w, c.h, "iron_dark")
        c.rect(c.w // 2, 0, c.w // 2 + 1, c.h, "iron_dark")
        for x0 in (3, c.w // 2 + 3):
            for k in range(4):
                c.rect(x0, c.h - 6 - k * 2, x0 + 7, c.h - 5 - k * 2, "iron_dark")     # vents
            c.rect(x0 + 4, c.h - 22, x0 + 7, c.h - 19, "bone")                       # name tag
        c.rect(c.w // 2 - 2, 28, c.w // 2, 34, "steel_light")                        # handles
        c.rect(c.w // 2 + 1, 28, c.w // 2 + 3, 34, "steel_light")
        c.rect(4, 22, 9, 26, "hazard_yellow")                                        # sticker
        c.blotch(["steel", "iron"], 6, rng, size=(2, 4))                             # dents, scratches
        c.rect(0, 0, c.w, 3, "iron_dark")

    def wardrobe(c):        # 1.0 x 2.0 m
        c.rect(0, 0, c.w, c.h, "wood")
        c.frame(0, 0, c.w, c.h, "wood_dark")
        c.rect(c.w // 2, 0, c.w // 2 + 1, c.h, "wood_dark")
        for x0, x1 in ((3, c.w // 2 - 2), (c.w // 2 + 3, c.w - 3)):
            c.frame(x0, 34, x1, c.h - 4, "wood_mid")
            c.frame(x0, 6, x1, 30, "wood_mid")
        c.rect(c.w // 2 - 2, 32, c.w // 2, 34, "bone")
        c.rect(c.w // 2 + 2, 32, c.w // 2 + 4, 34, "bone")
        c.blotch(["wood_light", "wood_mid"], 6, rng)
        c.rect(0, 0, c.w, 3, "wood_dark")

    def gun_cabinet(c):     # 0.9 x 1.9 m
        c.rect(0, 0, c.w, c.h, "wood_mid")
        c.frame(0, 0, c.w, c.h, "wood_dark")
        c.rect(3, 20, c.w - 3, c.h - 3, "black")                                    # glass, dark inside
        for x in (6, 13, 20):                                                       # rifles standing up
            c.rect(x, 22, x + 3, 30, "wood")                                         # stock
            c.rect(x + 1, 30, x + 2, c.h - 8, "iron")                                # barrel
            c.rect(x, 34, x + 3, 38, "iron_dark")                                    # receiver
        c.rect(c.w // 2, 20, c.w // 2 + 1, c.h - 3, "wood_dark")                     # door bars
        c.noise(3, 20, c.w - 3, c.h - 3, ["steel_light"], 0.03, rng)                 # glass glints
        c.frame(3, 4, c.w - 3, 17, "wood_dark")                                      # drawer
        c.rect(c.w // 2 - 1, 10, c.w // 2 + 2, 12, "hazard_yellow")                  # lock

    def filing(c):          # 0.5 x 1.3 m
        c.rect(0, 0, c.w, c.h, "steel")
        for k in range(4):
            y0 = 1 + k * 10
            c.frame(1, y0, c.w - 1, y0 + 9, "iron")
            c.rect(5, y0 + 3, c.w - 5, y0 + 4, "iron_dark")                          # handle
            c.rect(6, y0 + 6, c.w - 6, y0 + 8, "bone")                               # label
        c.blotch(["steel_light", "iron"], 3, rng)

    def toolbox(c):         # 0.8 x 0.8 m (cabinet)
        c.rect(0, 0, c.w, c.h, "red")
        c.frame(0, 0, c.w, c.h, "rust")
        for y0 in (3, 9, 14, 18, 22):
            c.rect(1, y0, c.w - 1, y0 + 1, "black")
            c.rect(c.w // 2 - 4, y0 + 2, c.w // 2 + 4, y0 + 3, "steel_light")
        c.blotch(["rust", "black"], 5, rng, size=(2, 3))

    def toolbox_top(c):     # 0.76 x 0.3 m
        c.rect(0, 0, c.w, c.h, "red")
        c.rect(0, 5, c.w, 6, "black")
        c.rect(c.w // 2 - 2, 3, c.w // 2 + 2, 7, "steel_light")

    def dresser(c):         # 1.0 x 0.9 m
        c.rect(0, 0, c.w, c.h, "wood")
        c.frame(0, 0, c.w, c.h, "wood_dark")
        for k, y0 in enumerate((2, 11, 20)):
            c.frame(2, y0, c.w - 2, y0 + 8, "wood_dark")
            if k == 1:
                c.rect(3, y0 + 6, c.w - 3, y0 + 7, "black")                          # left open a crack
            c.rect(8, y0 + 3, 10, y0 + 5, "bone")
            c.rect(c.w - 10, y0 + 3, c.w - 8, y0 + 5, "bone")
        c.blotch(["wood_light"], 4, rng)

    def kitchen(c):         # 1.0 x 0.9 m
        c.rect(0, 0, c.w, c.h, "steel_light")
        c.rect(0, 0, c.w, 3, "black")                                                # toe kick
        c.frame(1, 3, c.w // 2, c.h - 6, "steel")
        c.frame(c.w // 2, 3, c.w - 1, c.h - 6, "steel")
        c.frame(1, c.h - 6, c.w - 1, c.h - 1, "steel")                               # drawer
        c.rect(c.w // 2 - 3, 14, c.w // 2 - 2, 22, "black")
        c.rect(c.w // 2 + 2, 14, c.w // 2 + 3, 22, "black")
        c.rect(c.w // 2 - 4, c.h - 4, c.w // 2 + 4, c.h - 3, "black")
        c.blotch(["concrete", "sand"], 5, rng, size=(2, 4))                          # grease

    def chest(c):           # 0.9 x 0.5 m
        c.rect(0, 0, c.w, c.h, "wood_mid")
        for y in range(0, c.h, 4):
            c.rect(0, y, c.w, y + 1, "wood_dark")
        for x in (3, c.w - 6):
            c.rect(x, 0, x + 3, c.h, "iron_dark")                                    # iron bands
        c.rect(c.w // 2 - 2, c.h - 7, c.w // 2 + 2, c.h - 2, "hazard_yellow")        # lock
        c.put(c.w // 2, c.h - 5, "black")

    def hard_case(c):       # 1.0 x 0.5 m
        c.rect(0, 0, c.w, c.h, "olive")
        c.frame(0, 0, c.w, c.h, "olive_dark")
        c.rect(0, c.h - 4, c.w, c.h - 3, "olive_dark")                               # lid seam
        for x in (4, c.w - 8):
            c.rect(x, c.h - 6, x + 4, c.h - 1, "iron")                               # latches
        w = Canvas.text_width("SUPPLY")
        c.ctext(0, c.w, 3, "SUPPLY", "black")
        c.blotch(["sand", "olive_light"], 4, rng, size=(2, 3))

    def weapon_case(c):     # 1.15 x 0.36 m
        c.rect(0, 0, c.w, c.h, "iron_dark")
        c.rect(0, c.h - 4, c.w, c.h - 3, "black")
        for x in (4, c.w // 2 - 2, c.w - 8):
            c.rect(x, c.h - 6, x + 4, c.h - 1, "steel")
        w = Canvas.text_width("ARMS")
        c.ctext(0, c.w, 1, "ARMS", "bone")

    def med(c):             # 0.8 x 1.6 m
        c.rect(0, 0, c.w, c.h, "bone")
        c.frame(0, 0, c.w, c.h, "steel")
        c.rect(c.w // 2, 0, c.w // 2 + 1, c.h, "steel")
        cx, cy = c.w // 2, c.h - 12                                                 # green cross (not red: that's the
        c.rect(cx - 6, cy - 2, cx + 7, cy + 3, "green_dark")                          # Red Cross's protected emblem)
        c.rect(cx - 2, cy - 6, cx + 3, cy + 7, "green_dark")
        c.rect(c.w // 2 - 3, 18, c.w // 2 - 1, 24, "steel")
        c.rect(c.w // 2 + 2, 18, c.w // 2 + 4, 24, "steel")
        w = Canvas.text_width("MED")
        c.ctext(0, c.w, 28, "MED", "steel")
        c.blotch(["concrete", "sand"], 5, rng, size=(2, 4))

    def box_label(text, colour, ink):
        def paint(c):       # 0.5 x 0.4 m cardboard box side
            c.rect(0, 0, c.w, c.h, "wood_pale")
            c.noise(0, 0, c.w, c.h, ["wood_light", "sand"], 0.15, rng)
            c.rect(0, c.h - 2, c.w, c.h, "sand")                                     # tape
            c.rect(1, 2, c.w - 1, 9, colour)
            w = Canvas.text_width(text)
            c.ctext(0, c.w, 3, text, ink)
        return paint

    a.add("safe", 27, 26, safe)   # odd width: BLOXOV (23 px) gets a 1 px gap each side
    a.add("locker", 24, 61, locker)

    def locker_door(c):     # 0.33 x 1.74 m: one staff-locker door (the vents and handle are 3D)
        c.rect(0, 0, c.w, c.h, "sky_blue")
        c.rect(3, c.h - 24, c.w - 3, c.h - 21, "bone")                                # name tag
        c.blotch(["steel", "iron"], 3, rng, size=(1, 3))
    a.add("locker_door", 11, 56, locker_door)
    a.add("wardrobe", 32, 64, wardrobe)
    a.add("gun_cabinet", 29, 61, gun_cabinet)
    a.add("filing", 16, 42, filing)
    a.add("med", 26, 51, med)
    a.add("toolbox", 26, 26, toolbox)
    a.add("toolbox_top", 24, 10, toolbox_top)
    a.add("dresser", 32, 29, dresser)
    a.add("kitchen", 32, 29, kitchen)
    a.add("chest", 29, 16, chest)
    a.add("hard_case", 32, 16, hard_case)
    a.add("weapon_case", 37, 12, weapon_case)
    a.add("box_soda", 19, 13, box_label("SODA", "red", "bone"))
    a.add("box_food", 19, 13, box_label("FOOD", "hazard_yellow", "red"))
    a.add("box_meds", 19, 13, box_label("MEDS", "bone", "green_dark"))

    def box_tv(c):          # 0.9 x 0.6 m: a flat-screen box, the set drawn on it
        c.rect(0, 0, c.w, c.h, "wood_pale")
        c.noise(0, 0, c.w, c.h, ["wood_light", "sand"], 0.15, rng)
        c.rect(5, 5, c.w - 5, c.h - 3, "iron_dark")
        c.rect(7, 7, c.w - 7, c.h - 5, "sky_blue")
        c.rect(c.w // 2 - 2, 2, c.w // 2 + 2, 5, "iron_dark")
        c.rect(0, 0, c.w, 2, "red")

    def box_shoes(c):       # 0.35 x 0.13 m shoebox end
        c.rect(0, 0, c.w, c.h, "bone")
        c.rect(0, c.h - 1, c.w, c.h, "iron_dark")                                   # the lid's edge
        c.rect(2, 1, 5, 3, "red")

    a.add("box_tv", 29, 19, box_tv)
    a.add("box_shoes", 11, 4, box_shoes)

    # Riptide (map 2: the port, the Leviathan and Site Zero), 0.40.x: containers that suit a ship and a lab
    def cargo_crate(c):     # 1.1 x 0.8 m: a slatted sea-freight crate, stencilled
        c.rect(0, 0, c.w, c.h, "wood_light")
        for y in range(0, c.h, 6):
            c.rect(0, y, c.w, y + 1, "wood_mid")                                     # plank seams
        c.noise(0, 0, c.w, c.h, ["wood", "wood_pale"], 0.12, rng)
        c.ctext(0, c.w, c.h - 10, "CARGO", "iron_dark")
        c.ctext(0, c.w, 4, "HOLD 2", "iron_dark")
        for x in (5, c.w - 7):                                                        # this-way-up arrows
            c.rect(x, 9, x + 1, 15, "iron_dark")
            c.rect(x - 2, 15, x + 3, 16, "iron_dark")
            c.rect(x - 1, 16, x + 2, 17, "iron_dark")
            c.rect(x, 17, x + 1, 18, "iron_dark")
        c.blotch(["wood_mid", "sand"], 4, rng, size=(2, 3))

    def deck_box(c):        # 1.2 x 0.55 m: an orange deck store
        c.rect(0, 0, c.w, c.h, "safety_orange")
        c.rect(0, 3, c.w, 6, "bone")                                                 # reflective band
        c.ctext(0, c.w, 8, "DECK BOX", "iron_dark")
        c.blotch(["rust", "safety_orange_dk"], 6, rng, size=(1, 3))

    def arms_door(c):       # 0.43 x 1.74 m: one arms-locker door, a mesh window with rifles behind it
        c.rect(0, 0, c.w, c.h, "steel")
        c.rect(2, 20, c.w - 2, c.h - 4, "black")
        for x in (3, 8):
            c.rect(x, 22, x + 2, 28, "iron")                                         # stock
            c.rect(x + 1, 28, x + 2, c.h - 8, "iron_dark")                           # barrel
        for y in range(21, c.h - 4, 3):
            c.rect(2, y, c.w - 2, y + 1, "iron")                                     # mesh
        for x in range(0, c.w, 4):                                                    # hazard band
            c.rect(x, 6, x + 2, 9, "hazard_yellow")
        c.blotch(["iron", "steel_light"], 3, rng, size=(1, 3))

    def lab_door(c):        # 0.43 x 1.86 m: a white lab-cabinet door, glass over sample shelves at the top
        c.rect(0, 0, c.w, c.h, "lab_white")
        c.rect(2, 30, c.w - 2, c.h - 3, "teal_dark")                                  # glass
        for y in (38, 48):
            c.rect(2, y, c.w - 2, y + 1, "steel")                                    # shelves
            for x in range(3, c.w - 3, 3):
                c.rect(x, y + 1, x + 2, y + 4, ("bone", "extract_green", "sky_blue")[(x + y) % 3])   # bottles
        c.noise(2, 30, c.w - 2, c.h - 3, ["clinic_light"], 0.04, rng)
        c.rect(0, 24, c.w, 26, "teal")                                               # Exion stripe
        c.frame(2, 4, c.w - 2, 21, "clinic_seam")                                    # the lower door panel

    def sample_case(c):     # 1.0 x 0.4 m: a white Exion cold-storage case
        c.rect(0, 0, c.w, c.h, "lab_white")
        c.rect(0, c.h - 4, c.w, c.h - 3, "clinic_seam")                              # lid seam
        c.rect(0, 1, c.w, 3, "teal")
        c.ctext(0, c.w, 5, "EXION", "teal_dark")
        for x in (0, c.w - 3):
            c.rect(x, c.h - 6, x + 3, c.h - 1, "steel")                              # latches

    a.add("cargo_crate", 35, 26, cargo_crate)
    a.add("deck_box", 38, 17, deck_box)
    a.add("arms_door", 14, 56, arms_door)
    a.add("lab_door", 14, 60, lab_door)
    a.add("sample_case", 27, 13, sample_case)

    def arms_sign(c):       # 0.66 x 0.22 m plate over the arms locker's doors
        c.rect(0, 0, c.w, c.h, "hazard_yellow")
        c.ctext(0, c.w, 1, "ARMS", "black")
    a.add("arms_sign", 21, 7, arms_sign)
    return a


# ------------------------------------------------------------------------------------------------ styles
def solid(mat, tile=1.0):
    """One material all round (no bottom)."""
    return lambda n, m, q: None if side_of(n) == "-y" else (mat, uv_world(tile))


def solid_all(mat, tile=1.0):
    """One material all round, underside too (a lid seen from below when it's open)."""
    return lambda n, m, q: (mat, uv_world(tile))


def front(atlas, region, mat, tile=1.0, side="-z"):
    """The front (-z) shows a decal, the rest `mat`."""
    fit = mb.uv_fit(atlas.regions[region])
    return lambda n, m, q: None if side_of(n) == "-y" else (("decals", fit) if side_of(n) == side else (mat, uv_world(tile)))


def front_rect(rect, mat, tile=1.0, side="-z"):
    """The front (-z) shows part of a decal (`rect` in atlas space), the rest `mat`."""
    fit = mb.uv_fit(rect)
    return lambda n, m, q: None if side_of(n) == "-y" else (("decals", fit) if side_of(n) == side else (mat, uv_world(tile)))


def region_part(d, name, u0=0.0, v0=0.0, u1=1.0, v1=1.0):
    """Part of a decal's atlas region (fractions of it): one door of a pair shows its half."""
    r = d.regions[name]
    return (r[0] + u0 * (r[2] - r[0]), r[1] + v0 * (r[3] - r[1]),
            r[0] + u1 * (r[2] - r[0]), r[1] + v1 * (r[3] - r[1]))


def part(name, origin):
    """A moving piece of a look (a lid, a door, a drawer): its own mesh round `origin`, a child node of the model.
    "Lid" turns round x, "LidY" round y, "LidY2" the other way round y; "Drawer" slides out."""
    return {"name": name, "builder": Builder(), "origin": origin}


def dark_front(inner, outer):
    """A body whose front (-z) is the dark inside (a door or drawer covers it)."""
    return lambda n, m, q: None if side_of(n) == "-y" else (
        (inner, uv_world(1.0)) if side_of(n) == "-z" else (outer, uv_world(1.0)))


# ------------------------------------------------------------------------------------------------ insides (0.40.26)
# Owner (2026-12-18): look at every container and make opening and shutting it look right. A lid seen from below and
# a cabinet with its door open used to show nothing (one-sided faces) or a flat dark panel: now bodies are hollow,
# with an inside colour, shelves and what's kept there, and every lid draws its underside.
def lid_style(top, under="liner", tile=1.0):
    """A lid or flap: `top` all round, `under` underneath (what you see once it's swung open)."""
    return lambda n, m, q: (under if side_of(n) == "-y" else top, uv_world(tile))


def hollow(b, c, s, outer, inner, opening="-z", t=0.025):
    """A box open on one side (`opening`: "-z" a cabinet's front, "+y" a chest's top), its walls `t` thick: faces
    outward use `outer` (a style, as box() takes), faces inward the material `inner`."""
    cx, cy, cz = c
    sx, sy, sz = s
    x0, x1, y0, y1, z0, z1 = cx - sx / 2, cx + sx / 2, cy - sy / 2, cy + sy / 2, cz - sz / 2, cz + sz / 2
    walls = []
    if opening == "-z":
        walls.append(((cx, y0 + t / 2, cz), (sx, t, sz)))                                       # floor
        walls.append(((cx, y1 - t / 2, cz), (sx, t, sz)))                                       # top
        for x in (x0 + t / 2, x1 - t / 2):
            walls.append(((x, cy, cz), (t, sy - 2 * t, sz)))                                    # sides
        walls.append(((cx, cy, z1 - t / 2), (sx - 2 * t, sy - 2 * t, t)))                       # back
    else:
        walls.append(((cx, y0 + t / 2, cz), (sx, t, sz)))                                       # floor
        for z in (z0 + t / 2, z1 - t / 2):
            walls.append(((cx, cy + t / 2, z), (sx, sy - t, t)))                                # front and back
        for x in (x0 + t / 2, x1 - t / 2):
            walls.append(((x, cy + t / 2, cz), (t, sy - t, sz - 2 * t)))                        # ends

    def style(n, m, q):
        if side_of(n) == "-y" and m[1] < y0 + t * 0.5:
            return None                                                                       # (the floor's underside)
        inward = sum(n[k] * ((cx, cy, cz)[k] - m[k]) for k in range(3)) > 0 and all(
            (x0, y0, z0)[k] + t * 0.5 < m[k] < (x1, y1, z1)[k] - t * 0.5 or abs(n[k]) > 0.5 for k in range(3))
        return (inner, uv_world(1.0)) if inward else outer(n, m, q)
    for wc, ws in walls:
        b.box(wc, ws, style=style)


GOODS = ("cardboard", "bone", "red", "blue", "green", "gold", "olive", "steel", "trim_dark", "wood")


def goods(b, rng, x0, x1, y, z0, z1, kinds=("box", "bottle", "pack"), mats=GOODS, top=None):
    """A row of things kept on a shelf (or a floor) from x0 to x1 at height y: boxes, bottles, packs, folded clothes,
    ammo cans, tins. `top`: the most height there is (a shelf above)."""
    x = x0 + 0.01
    while x < x1 - 0.05:
        kind = rng.choice(kinds)
        w, h, dz = {"box": (rng.uniform(0.08, 0.16), rng.uniform(0.06, 0.14), rng.uniform(0.08, 0.14)),
                    "bottle": (0.045, rng.uniform(0.1, 0.17), 0.045),
                    "pack": (rng.uniform(0.1, 0.2), rng.uniform(0.04, 0.07), rng.uniform(0.08, 0.14)),
                    "clothes": (rng.uniform(0.2, 0.28), 0.0, rng.uniform(0.18, 0.24)),
                    "can": (0.07, 0.09, 0.07),
                    "ammo": (0.16, 0.1, 0.08)}[kind]
        if kind == "clothes":
            h = 0.04 * rng.randint(2, 4)
        if top is not None:
            h = min(h, top - y - 0.01)
        w = min(w, x1 - x - 0.01)
        if h > 0.02 and w > 0.03:
            dz = min(dz, z1 - z0 - 0.02)
            z = rng.uniform(z0 + dz / 2 + 0.01, max(z0 + dz / 2 + 0.01, z1 - dz / 2 - 0.01))
            mat = {"ammo": "olive", "can": "steel"}.get(kind) or rng.choice(mats)
            if kind == "clothes":                                                       # a folded pile, each one its own
                for k in range(int(round(h / 0.04))):
                    b.box((x + w / 2 + rng.uniform(-0.01, 0.01), y + 0.02 + k * 0.04, z), (w, 0.04, dz),
                          yaw=rng.uniform(-4, 4), style=solid(rng.choice(mats)))
            else:
                b.box((x + w / 2, y + h / 2, z), (w, h, dz), yaw=rng.uniform(-8, 8), style=solid(mat))
                if kind == "ammo":
                    b.box((x + w / 2, y + h + 0.008, z), (0.06, 0.016, 0.02), style=solid("black"))   # handle
                elif kind == "bottle":
                    b.box((x + w / 2, y + h + 0.015, z), (0.02, 0.03, 0.02), style=solid("bone"))    # cap
        x += w + rng.uniform(0.01, 0.04)


def loft_x(b, profile, rings, style):
    """A long round thing lying along x (a duffel bag): `profile` is its outline (z, y) round its axis, `rings` the
    (x, scale, y) stations it passes through; the ends are capped. Segments in `gap` (x0, x1, k) leave out face k."""
    for (xa, sa, ya), (xb, sb, yb) in zip(rings, rings[1:]):
        for k in range(len(profile)):
            (za0, ya0), (za1, ya1) = profile[k], profile[(k + 1) % len(profile)]
            pts = [(xa, ya + ya0 * sa, za0 * sa), (xa, ya + ya1 * sa, za1 * sa),
                   (xb, yb + ya1 * sb, za1 * sb), (xb, yb + ya0 * sb, za0 * sb)]
            got = style(k, xa, xb)
            if not got:
                continue
            nz, ny = ya1 - ya0, -(za1 - za0)                                            # outward in (z, y)
            if nz * (za0 + za1) + ny * (ya0 + ya1) < 0:
                nz, ny = -nz, -ny
            nx = (sa - sb) * (abs(za0) + abs(ya0)) / max(abs(xb - xa), 1e-6) * 0.5
            n = mb.norm((nx, ny, nz))
            b.poly(pts, n, got, uv_world(1.0))
    for x, sc, yc in (rings[0], rings[-1]):
        pts = [(x, yc + y * sc, z * sc) for z, y in profile]
        if style(-1, x, x):
            b.poly(pts, (1.0 if x > 0 else -1.0, 0.0, 0.0), style(-1, x, x), uv_world(1.0))


# ------------------------------------------------------------------------------------------------ models
def look_safe(b, d):
    for x in (-0.33, 0.33):
        for z in (-0.28, 0.28):
            b.box((x, 0.04, z), (0.08, 0.08, 0.08), style=solid("black"))
    hollow(b, (0, 0.49, 0.01), (0.8, 0.82, 0.68), solid("olive_dark"), "iron", t=0.07)   # thick steel walls
    rng = random.Random("safe")
    b.box((0, 0.5, 0.03), (0.66, 0.02, 0.56), style=solid("steel"))                   # shelf
    goods(b, rng, -0.3, 0.3, 0.51, -0.2, 0.25, kinds=("box", "pack"), mats=("gold", "bone", "green", "trim_dark"), top=0.8)
    goods(b, rng, -0.3, 0.3, 0.15, -0.2, 0.25, kinds=("box", "ammo", "pack"), mats=("trim_dark", "gold", "bone"), top=0.48)
    door = part("LidY", (-0.4, 0.08, -0.35))                                       # hinged on its left edge
    db = door["builder"]
    db.box((0, 0.49, -0.36), (0.8, 0.82, 0.04), style=front(d, "safe", "olive_dark"))
    db.box((0, 0.49, -0.33), (0.6, 0.62, 0.03), style=solid("iron"))               # the door's back plate
    for y in (0.3, 0.68):
        db.box((0.28, y, -0.33), (0.08, 0.04, 0.06), style=solid("steel"))          # bolts
    db.box((-0.12, 0.52, -0.385), (0.17, 0.17, 0.04), style=solid("gold"))          # dial
    db.box((-0.12, 0.52, -0.41), (0.03, 0.08, 0.01), style=solid("black"))
    db.box((0.2, 0.46, -0.395), (0.05, 0.24, 0.05), style=solid("gold"))            # handle
    return [door]


def look_locker(b, d):
    """Staff locker (round 4, owner: more 3D): two doors set in a frame on a plinth, raised vent slats, handles and
    hinges that stick out, one door dented, a box and a hard hat left on top."""
    b.box((0, 0.05, 0.02), (0.72, 0.1, 0.44), style=solid("trim_dark"))                # plinth
    hollow(b, (0, 1.0, 0.06), (0.75, 1.8, 0.4), solid("blue"), "steel", t=0.02)
    b.box((0, 1.0, 0.06), (0.015, 1.76, 0.36), style=solid("steel"))                  # the middle wall
    rng = random.Random("locker")
    for x0, x1 in ((-0.35, -0.01), (0.01, 0.35)):
        b.box(((x0 + x1) / 2, 1.55, 0.06), (x1 - x0, 0.015, 0.36), style=solid("steel"))   # hat shelf
        goods(b, rng, x0, x1, 1.56, -0.08, 0.22, kinds=("box", "pack", "bottle"), top=1.86)
        b.box(((x0 + x1) / 2, 1.42, 0.12), (x1 - x0 - 0.02, 0.012, 0.012), style=solid("steel"))   # rail
        b.box(((x0 + x1) / 2 + rng.uniform(-0.04, 0.04), 1.05, 0.12), (0.26, 0.7, 0.06), yaw=rng.uniform(-5, 5),
              style=solid(rng.choice(("olive", "blue", "trim_dark", "gold"))))       # a jacket on its hook
        goods(b, rng, x0, x1, 0.12, -0.08, 0.22, kinds=("box", "ammo", "clothes"), top=0.5)   # boots, a box
    for x in (-0.36, 0.36):                                                           # frame round the doors
        b.box((x, 1.0, -0.15), (0.03, 1.8, 0.04), style=solid("trim_dark"))
    for y in (0.115, 1.885):
        b.box((0, y, -0.15), (0.75, 0.03, 0.04), style=solid("trim_dark"))
    b.box((0, 1.0, -0.15), (0.02, 1.76, 0.04), style=solid("trim_dark"))
    doors = []
    for k, x in enumerate((-0.18, 0.18)):
        door = part("LidY" if k == 0 else "LidY2", (-0.345 if k == 0 else 0.345, 0.13, -0.17))
        lb = door["builder"]
        lb.box((x, 1.0, -0.17), (0.33, 1.74, 0.02), yaw=(3 if k else 0), style=front(d, "locker_door", "blue"))
        for j in range(5):                                                            # vent slats
            lb.box((x, 1.72 - j * 0.045, -0.185), (0.2, 0.018, 0.012), style=solid("trim_dark"))
        hx = x + (0.12 if k == 0 else -0.12)
        lb.box((hx, 1.05, -0.2), (0.03, 0.14, 0.03), style=solid("steel"))           # handle
        lb.box((hx, 1.05, -0.215), (0.05, 0.05, 0.01), style=solid("trim_dark"))     # lock
        for y in (0.4, 1.6):                                                          # hinges
            lb.box((x - (0.16 if k == 0 else -0.16), y, -0.19), (0.02, 0.08, 0.03), style=solid("steel"))
        doors.append(door)
    b.box((0.1, 1.98, 0.05), (0.42, 0.16, 0.32), yaw=8, style=solid("cardboard"))   # a box left on top
    b.box((-0.2, 1.955, 0.0), (0.24, 0.11, 0.26), style=solid("gold"))               # a hard hat
    b.box((-0.2, 1.905, -0.06), (0.26, 0.01, 0.3), style=solid("gold"))
    return doors


def look_wardrobe(b, d):
    hollow(b, (0, 1.0, 0.01), (1.0, 1.96, 0.53), solid("wood"), "wood_dark", t=0.03)
    b.box((0, 1.99, 0.0), (1.04, 0.05, 0.57), style=solid("wood_dark"))
    rng = random.Random("wardrobe")
    b.box((0, 1.62, 0.03), (0.94, 0.02, 0.45), style=solid("wood"))                   # hat shelf
    goods(b, rng, -0.44, 0.44, 1.63, -0.15, 0.2, kinds=("box", "clothes"), top=1.95)
    b.box((0, 1.5, 0.04), (0.92, 0.02, 0.02), style=solid("steel"))                   # the rail
    x = -0.4
    while x < 0.38:                                                                   # coats and shirts on hangers
        w = rng.uniform(0.05, 0.09)
        h = rng.uniform(0.6, 1.0)
        b.box((x + w / 2, 1.47 - h / 2, 0.04), (w, h, 0.4), yaw=rng.uniform(-6, 6),
              style=solid(rng.choice(("olive", "blue", "trim_dark", "bone", "red", "wood_dark", "green"))))
        x += w + rng.uniform(0.0, 0.03)
    goods(b, rng, -0.44, 0.44, 0.03, -0.18, 0.2, kinds=("box", "clothes", "pack"), top=0.4)   # shoes, a box
    left = part("LidY", (-0.5, 0.02, -0.275))       # (x < 0: its outer edge)
    left["builder"].box((-0.26, 0.98, -0.27), (0.48, 1.92, 0.03),
                        style=front_rect(region_part(d, "wardrobe", 0.5, 0.0, 1.0, 1.0), "wood"))
    right = part("LidY2", (0.5, 0.02, -0.275))
    right["builder"].box((0.26, 0.98, -0.27), (0.48, 1.92, 0.03),
                         style=front_rect(region_part(d, "wardrobe", 0.0, 0.0, 0.5, 1.0), "wood"))
    return [left, right]


def look_gun_cabinet(b, d):
    hollow(b, (0, 0.95, 0.01), (0.9, 1.9, 0.43), solid("wood"), "wood_dark", t=0.03)
    b.box((0, 1.92, 0.0), (0.94, 0.05, 0.47), style=solid("wood_dark"))
    b.box((0, 0.42, 0.0), (0.84, 0.03, 0.37), style=solid("wood_dark"))               # the rack's floor
    b.box((0, 1.3, 0.12), (0.84, 0.05, 0.08), style=solid("wood_dark"))               # the rack's notched bar
    for k, x in enumerate((-0.27, -0.09, 0.09, 0.27)):                                # rifles standing up
        lean = 4 if k % 2 else -3
        b.box((x, 0.55, 0.05), (0.05, 0.24, 0.1), pitch=lean, style=solid("wood"))   # stock
        b.box((x, 0.8, 0.07), (0.04, 0.26, 0.06), pitch=lean, style=solid("trim_dark"))   # receiver
        b.box((x, 1.2, 0.09), (0.018, 0.6, 0.018), pitch=lean, style=solid("black"))  # barrel
        if k != 2:
            b.box((x, 0.83, 0.02), (0.03, 0.12, 0.04), pitch=lean, style=solid("black"))   # magazine
    rng = random.Random("gun_cabinet")
    goods(b, rng, -0.4, 0.4, 0.03, -0.15, 0.18, kinds=("ammo", "box"), mats=("olive", "trim_dark", "gold"), top=0.4)
    door = part("LidY", (-0.45, 0.0, -0.225))
    door["builder"].box((0, 0.95, -0.225), (0.9, 1.9, 0.04), style=front(d, "gun_cabinet", "wood"))
    return [door]


def look_filing(b, d):
    """Four-drawer filing cabinet (round 6, owner: the pulled-out drawer read as a grey block): a steel carcass, drawer
    fronts standing proud with label holders and pulls; the second drawer (0.40.26) slides out when it's opened, an
    open tray of hanging folders."""
    b.box((0, 0.66, 0.03), (0.5, 1.32, 0.54), style=solid("steel"))                   # carcass
    b.box((0, 0.025, -0.24), (0.46, 0.05, 0.02), style=solid("trim_dark"))           # kick
    rng = random.Random("filing")
    open_k = 1
    parts = []
    for k in range(4):
        y = 0.2 + k * 0.31
        db = b
        if k == open_k:
            b.box((0, y, -0.235), (0.42, 0.27, 0.01), style=solid("black"))          # the dark slot it comes out of
            drawer = part("Drawer", (0.0, 0.0, 0.0))
            parts.append(drawer)
            db = drawer["builder"]
            z = -0.23                                                                 # the tray, inside the carcass
            db.box((0, y - 0.11, z + 0.13), (0.4, 0.02, 0.27), style=solid("steel"))   # bottom
            for x in (-0.2, 0.2):
                db.box((x, y - 0.03, z + 0.13), (0.015, 0.18, 0.27), style=solid("steel"))   # sides
            db.box((0, y - 0.03, z + 0.26), (0.4, 0.18, 0.015), style=solid("steel"))     # back
            for t in range(6):                                                        # hanging folders
                db.box((rng.uniform(-0.03, 0.03), y - 0.02, z + 0.04 + t * 0.04), (0.36, 0.17 + rng.uniform(0, 0.03), 0.012),
                       pitch=rng.uniform(-8, 8), style=solid(rng.choice(("olive", "bone", "gold", "bone"))))
        fz = -0.255
        db.box((0, y, fz), (0.46, 0.28, 0.03), style=solid("steel"))                   # drawer front
        db.box((0, y + 0.07, fz - 0.02), (0.12, 0.05, 0.01), style=solid("bone"))      # label
        db.box((0, y - 0.03, fz - 0.03), (0.16, 0.03, 0.03), style=solid("trim_dark"))  # pull
    b.box((0.03, 1.33, 0.02), (0.3, 0.02, 0.4), yaw=-10, style=solid("bone"))       # papers on top
    b.box((-0.05, 1.35, 0.0), (0.26, 0.02, 0.34), yaw=15, style=solid("bone"))
    return parts


def look_med(b, d):
    hollow(b, (0, 0.8, 0.01), (0.8, 1.6, 0.38), solid("bone"), "bone", t=0.025)
    rng = random.Random("med")
    for y in (0.42, 0.82, 1.2):
        b.box((0, y, 0.02), (0.75, 0.015, 0.33), style=solid("steel"))                # glass shelves
    meds = ("bone", "green", "blue", "red", "gold", "cardboard")
    for y0, y1 in ((0.025, 0.41), (0.43, 0.81), (0.83, 1.19), (1.21, 1.57)):
        goods(b, rng, -0.37, 0.37, y0 + 0.005, -0.12, 0.15, kinds=("bottle", "box", "bottle", "pack"), mats=meds, top=y1)
    door = part("LidY", (-0.4, 0.0, -0.2))
    door["builder"].box((0, 0.8, -0.2), (0.8, 1.6, 0.04), style=front(d, "med", "bone"))
    return [door]


def look_toolbox(b, d):
    for x in (-0.34, 0.34):
        for z in (-0.18, 0.18):
            b.box((x, 0.05, z), (0.08, 0.1, 0.08), style=solid("black"))             # wheels
    b.box((0, 0.5, 0.0), (0.8, 0.8, 0.5), style=front(d, "toolbox", "red"))
    b.box((0.43, 0.75, 0.0), (0.04, 0.04, 0.4), style=solid("steel"))               # push bar
    # The top box (0.40.26: its lid lifts, the box stays; it used to swing off whole): open at the top, a tool tray
    tb = (0, 1.03, 0.0)
    hollow(b, tb, (0.76, 0.26, 0.46), front(d, "toolbox_top", "red"), "trim_dark", opening="+y", t=0.02)
    rng = random.Random("toolbox")
    b.box((0, 0.93, 0.0), (0.72, 0.02, 0.42), style=solid("trim_dark"))
    for k in range(7):                                                                # spanners, screwdrivers, a hammer
        x = -0.3 + k * 0.1
        b.box((x, 0.95 + rng.uniform(0, 0.04), rng.uniform(-0.08, 0.08)), (0.03, 0.02, rng.uniform(0.18, 0.32)),
              yaw=rng.uniform(-15, 15), style=solid(rng.choice(("steel", "steel", "gold", "red", "black"))))
    b.box((0.05, 1.04, 0.05), (0.5, 0.03, 0.04), yaw=10, style=solid("wood"))         # hammer handle
    b.box((0.29, 1.04, 0.09), (0.06, 0.05, 0.12), yaw=10, style=solid("trim_dark"))
    lid = part("Lid", (0, 1.16, 0.23))                                               # hinged at its back
    lb = lid["builder"]
    lb.box((0, 1.175, 0.0), (0.78, 0.03, 0.48), style=lid_style("red"))
    lb.box((0, 1.2, 0.0), (0.2, 0.02, 0.04), style=solid("steel"))                   # handle
    return [lid]


def look_dresser(b, d):
    b.box((0, 0.3, 0.0), (1.0, 0.6, 0.5),
          style=front_rect(region_part(d, "dresser", 0.0, 0.0, 1.0, 2.0 / 3.0), "wood"))
    hollow(b, (0, 0.75, 0.0), (1.0, 0.3, 0.5), solid("wood"), "wood_dark", t=0.02)  # the top drawer's slot
    b.box((0, 0.915, 0.0), (1.04, 0.03, 0.52), style=solid("wood_dark"))
    b.box((0.3, 1.02, 0.12), (0.16, 0.2, 0.03), yaw=-12, style=solid("trim_dark"))   # photo frame
    b.box((-0.28, 0.98, 0.05), (0.14, 0.1, 0.14), style=solid("bone"))              # jewellery box
    drawer = part("Drawer", (0.0, 0.0, 0.0))
    db = drawer["builder"]
    db.box((0, 0.75, -0.26), (0.96, 0.28, 0.03),
           style=front_rect(region_part(d, "dresser", 0.0, 2.0 / 3.0, 1.0, 1.0), "wood"))
    db.box((0, 0.62, -0.06), (0.92, 0.02, 0.38), style=solid("wood"))                # tray bottom
    for x in (-0.46, 0.46):
        db.box((x, 0.71, -0.06), (0.02, 0.18, 0.38), style=solid("wood"))            # tray sides
    db.box((0, 0.71, 0.12), (0.9, 0.18, 0.02), style=solid("wood"))                  # tray back
    goods(db, random.Random("dresser"), -0.44, 0.44, 0.63, -0.22, 0.1, kinds=("clothes", "box"),
          mats=("bone", "blue", "red", "olive", "gold", "trim_dark"), top=0.84)
    return [drawer]


def look_kitchen(b, d):
    hollow(b, (0, 0.45, 0.01), (1.0, 0.9, 0.58), solid("steel"), "bone", t=0.025)
    b.box((0, 0.92, 0.0), (1.02, 0.04, 0.6), style=solid("metal"))
    b.box((0.22, 1.02, 0.05), (0.26, 0.16, 0.26), style=solid("trim_dark"))          # pot
    b.box((0, 0.45, 0.02), (0.95, 0.015, 0.52), style=solid("bone"))                  # shelf
    rng = random.Random("kitchen")
    food = ("red", "gold", "green", "cardboard", "bone", "blue")
    goods(b, rng, -0.47, 0.47, 0.46, -0.2, 0.25, kinds=("can", "box", "bottle", "can"), mats=food, top=0.86)
    goods(b, rng, -0.47, 0.47, 0.03, -0.2, 0.25, kinds=("box", "can", "pack"), mats=food, top=0.44)
    door = part("LidY", (-0.5, 0.0, -0.29))
    door["builder"].box((0, 0.45, -0.29), (1.0, 0.9, 0.04), style=front(d, "kitchen", "steel"))
    return [door]


def look_chest(b, d):
    hollow(b, (0, 0.25, 0.0), (0.9, 0.5, 0.55), front(d, "chest", "wood"), "wood_dark", opening="+y", t=0.04)
    rng = random.Random("chest")
    goods(b, rng, -0.4, 0.4, 0.04, -0.2, 0.2, kinds=("clothes", "box", "pack"),
          mats=("bone", "red", "olive", "gold", "wood", "blue"), top=0.46)
    lid = part("Lid", (0, 0.5, 0.275))                                              # hinged at its back edge
    lb = lid["builder"]
    lb.box((0, 0.55, 0.0), (0.92, 0.1, 0.55), style=lid_style("wood_dark", "wood"))
    for x in (-0.3, 0.3):
        lb.box((x, 0.555, 0.0), (0.06, 0.11, 0.57), style=lid_style("black", "black"))
    return [lid]


def look_hard_case(b, d):
    for x in (-0.4, 0.4):
        b.box((x, 0.025, 0.0), (0.1, 0.05, 0.58), style=solid("black"))
    hollow(b, (0, 0.3, 0.0), (1.0, 0.5, 0.6), front(d, "hard_case", "olive"), "liner", opening="+y", t=0.04)
    rng = random.Random("hard_case")
    for z0, z1 in ((-0.25, -0.01), (0.01, 0.25)):
        goods(b, rng, -0.45, 0.45, 0.09, z0, z1, kinds=("ammo", "box", "pack", "ammo"),
              mats=("cardboard", "bone", "gold", "steel", "green"), top=0.52)
    for x in (-0.51, 0.51):
        b.box((x, 0.38, 0.0), (0.03, 0.05, 0.22), style=solid("black"))              # end handles
    lid = part("Lid", (0, 0.55, 0.3))
    lb = lid["builder"]
    lb.box((0, 0.565, 0.0), (1.0, 0.03, 0.6), style=lid_style("olive", "liner"))
    for x in (-0.25, 0.25):
        lb.box((x, 0.585, 0.0), (0.3, 0.012, 0.5), style=solid("olive_dark"))       # ribs
    return [lid]


def look_weapon_case(b, d):
    b.box((0, 0.06, 0.0), (1.2, 0.12, 0.55), style=solid("wood"))                    # pallet
    hollow(b, (0, 0.3, 0.0), (1.15, 0.36, 0.45), front(d, "weapon_case", "trim_dark"), "liner", opening="+y", t=0.03)
    b.box((0, 0.36, 0.0), (1.09, 0.08, 0.39), style=solid("liner"))                   # foam
    b.box((-0.05, 0.405, -0.04), (0.82, 0.02, 0.05), style=solid("trim_dark"))       # a rifle in its cut-out
    b.box((-0.36, 0.41, -0.04), (0.2, 0.03, 0.09), style=solid("wood"))
    b.box((0.05, 0.415, -0.04), (0.2, 0.04, 0.07), style=solid("trim_dark"))
    for k in range(3):                                                                # its magazines
        b.box((-0.1 + k * 0.12, 0.405, 0.12), (0.08, 0.025, 0.14), style=solid("black"))
    lid = part("Lid", (0, 0.52, 0.225))
    lb = lid["builder"]
    lb.box((0, 0.5, 0.0), (1.15, 0.04, 0.45), style=lid_style("trim_dark"))
    lb.box((0, 0.54, 0.0), (0.3, 0.04, 0.05), style=solid("black"))
    return [lid]


# The duffel's outline round its axis (z, y), a little flat on top where it zips and flatter underneath where it lies.
DUFFEL_PROFILE = [(-0.11, 0.17), (0.11, 0.17), (0.185, 0.12), (0.215, 0.02), (0.195, -0.1), (0.13, -0.17),
                  (-0.13, -0.17), (-0.195, -0.1), (-0.215, 0.02), (-0.185, 0.12)]


def look_duffel(b, d):
    """An army duffel bag (0.40.26, owner: the old one was a green block): a rounded canvas roll lying on its side,
    darker reinforced ends, webbing bands, a grab handle and a shoulder strap lying loose. The zip along the top opens: its flap
    folds back over a dark lining with kit inside."""
    cy = 0.172
    zip_x = 0.29
    rings = [(-0.44, 0.78, cy - 0.03), (-0.41, 0.95, cy - 0.006), (-0.36, 1.0, cy), (0.36, 1.0, cy),
             (0.41, 0.95, cy - 0.006), (0.44, 0.78, cy - 0.03)]
    rings_mid = [(-zip_x, 1.0, cy), (zip_x, 1.0, cy)]

    def skin(k, xa, xb):
        if k < 0:
            return "olive_dark"                                                       # end caps
        if k == 0 and xa >= -zip_x - 0.001 and xb <= zip_x + 0.001:
            return None                                                               # the zipped opening
        return "olive_dark" if abs(xa) > 0.4 or abs(xb) > 0.4 else "canvas"
    rr = [rings[0], rings[1], rings[2], rings_mid[0], rings_mid[1], rings[3], rings[4], rings[5]]
    loft_x(b, DUFFEL_PROFILE, rr, skin)
    top = cy + 0.17
    # the inside, seen through the open zip: a lining well with kit packed in it
    b.box((0, top - 0.1, 0.0), (2 * zip_x, 0.012, 0.22), style=solid("liner"))
    for z in (-0.11, 0.11):
        b.box((0, top - 0.05, z), (2 * zip_x, 0.1, 0.008), style=solid_all("liner"))
    for x in (-zip_x, zip_x):
        b.box((x, top - 0.05, 0), (0.008, 0.1, 0.22), style=solid_all("liner"))
    rng = random.Random("duffel")
    goods(b, rng, -zip_x + 0.02, zip_x - 0.02, top - 0.094, -0.09, 0.09, kinds=("clothes", "ammo", "pack", "box"),
          mats=("olive", "bone", "green", "blue", "red", "trim_dark"), top=top - 0.005)
    for z in (-0.112, 0.112):                                                         # the zip's two edges
        b.box((0, top + 0.004, z), (2 * zip_x, 0.01, 0.018), style=solid("trim_dark"))
    for x in (-0.33, 0.33):                                                            # webbing bands round it
        loft_x(b, DUFFEL_PROFILE, [(x - 0.025, 1.035, cy), (x + 0.025, 1.035, cy)], lambda k, xa, xb: "black" if k >= 0 else None)
    # grab handle over the end of the zip: a loop of webbing stitched down at both ends
    for x in (-0.39, -0.335):
        b.box((x, top + 0.02, 0.0), (0.012, 0.04, 0.045), style=solid("black"))
    b.box((-0.3625, top + 0.04, 0.0), (0.067, 0.01, 0.045), style=solid("black"))
    # the shoulder strap, clipped to the ends and lying slack on the floor in front
    for (xa, za), (xb, zb) in zip(((-0.44, -0.12), (-0.3, -0.3), (0.05, -0.33), (0.3, -0.27)),
                                  ((-0.3, -0.3), (0.05, -0.33), (0.3, -0.27), (0.44, -0.12))):
        ln = ((xb - xa) ** 2 + (zb - za) ** 2) ** 0.5
        b.box(((xa + xb) / 2, 0.006, (za + zb) / 2), (ln + 0.02, 0.01, 0.045),
              yaw=-math.degrees(math.atan2(zb - za, xb - xa)), style=solid("black"))
    b.box((0.1, 0.014, -0.33), (0.1, 0.012, 0.06), style=solid("olive_dark"))       # its shoulder pad
    b.box((-0.12, cy + 0.02, -0.214), (0.1, 0.06, 0.012), pitch=-8, style=solid("bone"))   # a name tag on the near side
    # the zip's flap: hinged along the back edge, it folds back to open the bag
    lid = part("Lid", (0.0, top, 0.11))
    lid["builder"].box((0, top - 0.004, 0.0), (2 * zip_x + 0.02, 0.012, 0.236), style=lid_style("canvas", "liner", 0.5))
    lid["builder"].box((zip_x - 0.02, top + 0.007, -0.11), (0.03, 0.01, 0.04), style=solid("steel"))   # zip pull
    return [lid]


def look_stock_boxes(b, d):
    fit = {k: mb.uv_fit(d.regions[k]) for k in ("box_soda", "box_food")}

    def box_style(label):
        return lambda n, m, q: None if side_of(n) == "-y" else (
            ("decals", fit[label]) if side_of(n) == "-z" else ("cardboard", uv_world(1.0)))
    b.box((-0.24, 0.2, 0.0), (0.5, 0.4, 0.55), style=box_style("box_soda"))
    b.box((0.26, 0.2, 0.02), (0.46, 0.4, 0.5), yaw=4, style=box_style("box_food"))
    return _carton(b, d, (-0.08, 0.6, 0.0), (0.5, 0.4, 0.5), "box_soda", ("can", "can", "bottle"),
                   ("red", "red", "gold", "bone"))


def _box(b, d, c, size, yaw, label, side_mat="cardboard"):
    fit = mb.uv_fit(d.regions[label])
    b.box(c, size, yaw=yaw, style=lambda n, m, q: None if n[1] < -0.7 else (
        ("decals", fit) if abs(n[2]) > 0.7 else (side_mat, uv_world(1.0))))


def _carton(b, d, c, size, label, kinds, mats):
    """The top carton of a pile (0.40.26, owner: things open): its label front and back, stock packed inside and two
    top flaps that fold out, the front one forward ("LidF") and the back one back."""
    fit = mb.uv_fit(d.regions[label])
    hollow(b, c, size, lambda n, m, q: (("decals", fit) if abs(n[2]) > 0.7 and abs(m[2] - c[2]) > size[2] / 2 - 0.02
                                        else ("cardboard", uv_world(1.0))), "cardboard", opening="+y", t=0.012)
    x0, y0, z0 = c[0] - size[0] / 2, c[1] - size[1] / 2, c[2] - size[2] / 2
    y1, z1 = y0 + size[1], z0 + size[2]
    rng = random.Random(label)
    for k in range(3):                                                                # packed in rows
        goods(b, rng, x0 + 0.015, x0 + size[0] - 0.015, y0 + 0.013, z0 + 0.02 + k * (size[2] - 0.04) / 3,
              z0 + 0.02 + (k + 1) * (size[2] - 0.04) / 3, kinds=kinds, mats=mats, top=y1 - 0.02)
    flaps = []
    for name, hz, mz in (("LidF", z0, z0 + size[2] / 4), ("Lid", z1, z1 - size[2] / 4)):
        flap = part(name, (c[0], y1, hz))
        flap["builder"].box((c[0], y1 + 0.005, mz), (size[0], 0.01, size[2] / 2 - 0.004), style=lid_style("cardboard", "cardboard"))
        flaps.append(flap)
    flaps[0]["builder"].box((c[0], y1 + 0.011, z0 + size[2] / 2 - 0.03), (size[0] + 0.004, 0.003, 0.06), style=solid("tape"))
    return flaps


def look_stock_meds(b, d):
    """Pharmacy stock: cartons with a MEDS label, one opened with pill boxes spilling."""
    _box(b, d, (-0.24, 0.2, 0.0), (0.5, 0.4, 0.55), 0, "box_meds")
    _box(b, d, (0.27, 0.15, 0.02), (0.44, 0.3, 0.5), 5, "box_meds")
    for k in range(4):
        b.box((0.15 + k * 0.08, 0.34, -0.05 + (k % 2) * 0.1), (0.07, 0.08, 0.05), yaw=k * 20, style=solid("bone"))
    return _carton(b, d, (-0.1, 0.58, 0.02), (0.46, 0.36, 0.48), "box_meds", ("box", "bottle", "pack"),
                   ("bone", "green", "blue", "bone"))


def look_stock_tv(b, d):
    """TV shop stock: big flat TV boxes standing and leaning, a small one in front (round 4: not soda and food)."""
    _box(b, d, (-0.05, 0.31, 0.2), (0.92, 0.6, 0.16), 0, "box_tv")
    _box(b, d, (0.05, 0.3, 0.0), (0.9, 0.58, 0.15), -4, "box_tv")
    b.box((0.0, 0.25, -0.2), (0.85, 0.52, 0.14), yaw=3, pitch=-12, style=lambda n, m, q: None if n[1] < -0.7 else (
        ("decals", mb.uv_fit(d.regions["box_tv"])) if n[2] < -0.5 else ("cardboard", uv_world(1.0))))


def look_stock_shoes(b, d):
    """Shoe store stock: stacks of shoeboxes (white, a few coloured), some knocked off."""
    rng = random.Random("shoes")
    cols = ("cardboard", "cardboard", "red", "blue", "trim_dark")
    for sx, rows in ((-0.3, 5), (0.1, 4), (0.42, 2)):
        for k in range(rows):
            c = rng.choice(cols)
            b.box((sx + rng.uniform(-0.02, 0.02), 0.065 + k * 0.13, rng.uniform(-0.05, 0.05)), (0.35, 0.13, 0.22),
                  yaw=rng.uniform(-6, 6) + 90 * 0, style=lambda n, m, q, c=c: None if n[1] < -0.7 else (
                      ("decals", mb.uv_fit(d.regions["box_shoes"])) if n[2] < -0.7 else (c, uv_world(1.0))))
    b.box((0.2, 0.065, -0.3), (0.35, 0.13, 0.22), yaw=35, style=solid("red"))      # one on the floor, lid off
    b.box((0.2, 0.16, -0.28), (0.28, 0.08, 0.1), yaw=35, style=solid("trim_dark"))  # the shoe in it


def look_laundry_cart(b, d):
    """Laundromat: a canvas laundry cart on castors, heaped with clothes (round 4, owner: loot in the laundromat)."""
    for x in (-0.4, 0.4):
        for z in (-0.22, 0.22):
            b.box((x, 0.05, z), (0.06, 0.1, 0.06), style=solid("black"))              # castors
            b.box((x, 0.5, z), (0.03, 0.8, 0.03), style=solid("steel"))               # frame posts
    b.box((0, 0.13, 0), (0.86, 0.03, 0.5), style=solid("steel"))
    for y in (0.88,):
        for z in (-0.23, 0.23):
            b.box((0, y, z), (0.86, 0.03, 0.03), style=solid("steel"))
        for x in (-0.42, 0.42):
            b.box((x, y, 0), (0.03, 0.03, 0.5), style=solid("steel"))
    b.box((0, 0.55, 0), (0.8, 0.62, 0.44), style=lambda n, m, q: ("bone", uv_world(1.0)) if n[1] > 0.7 else ("blue", uv_world(1.0)))  # canvas
    for x in (-0.41, 0.41):                                                           # the bag's rolled rim
        b.box((x, 0.86, 0), (0.04, 0.04, 0.46), style=solid("blue"))
    for z in (-0.23, 0.23):
        b.box((0, 0.86, z), (0.86, 0.04, 0.04), style=solid("blue"))
    rng = random.Random("laundry")
    for k in range(11):                                                               # the clothes heap
        b.box((rng.uniform(-0.28, 0.28), 0.87 + rng.uniform(0, 0.1), rng.uniform(-0.14, 0.14)),
              (rng.uniform(0.2, 0.34), 0.08, rng.uniform(0.14, 0.26)), yaw=rng.uniform(0, 180), pitch=rng.uniform(-15, 15),
              style=solid(rng.choice(("red", "bone", "green", "olive", "gold", "steel"))))
    b.box((-0.47, 0.75, 0), (0.04, 0.35, 0.2), pitch=10, style=solid("bone"))        # a towel over the side


# Riptide (map 2) looks, 0.40.x (owner: "loot containers matching riptides vibes")
def look_cargo_crate(b, d):
    """A slatted sea-freight crate from the Leviathan's holds, on skids, battens round its edges, a plank lid."""
    for x in (-0.42, 0.42):
        b.box((x, 0.04, 0.0), (0.1, 0.08, 0.72), style=solid("wood_dark"))           # skids
    hollow(b, (0, 0.44, 0.0), (1.1, 0.72, 0.72), front(d, "cargo_crate", "wood"), "wood", opening="+y", t=0.04)
    rng = random.Random("cargo_crate")
    b.box((0, 0.5, 0.0), (1.02, 0.02, 0.64), style=solid("tape"))                     # packing straw, filled up
    for z0, z1 in ((-0.3, -0.02), (0.02, 0.3)):
        goods(b, rng, -0.5, 0.5, 0.51, z0, z1, kinds=("box", "ammo", "box", "pack"),
              mats=("cardboard", "olive", "steel", "bone", "trim_dark"), top=0.76)
    for x in (-0.54, 0.54):                                                           # corner battens
        for z in (-0.35, 0.35):
            b.box((x, 0.44, z), (0.05, 0.74, 0.05), style=solid("wood_dark"))
    for z in (-0.35, 0.35):
        b.box((0, 0.1, z), (1.1, 0.05, 0.05), style=solid("wood_dark"))
    lid = part("Lid", (0, 0.8, 0.36))
    lb = lid["builder"]
    lb.box((0, 0.82, 0.0), (1.12, 0.05, 0.74), style=solid_all("wood_dark"))
    for x in (-0.3, 0.3):
        lb.box((x, 0.855, 0.0), (0.08, 0.02, 0.74), style=solid("wood"))
    return [lid]


def look_deck_box(b, d):
    """An orange deck store (life jackets, lines, gear), bolted to a pair of rails, a lid that overhangs."""
    for x in (-0.48, 0.48):
        b.box((x, 0.03, 0.0), (0.06, 0.06, 0.56), style=solid("black"))
    hollow(b, (0, 0.33, 0.0), (1.2, 0.54, 0.58), front(d, "deck_box", "orange"), "steel", opening="+y", t=0.03)
    rng = random.Random("deck_box")
    b.box((0, 0.3, 0.0), (1.14, 0.02, 0.52), style=solid("trim_dark"))               # a heap of gear underneath
    goods(b, rng, -0.56, 0.56, 0.31, -0.24, 0.24, kinds=("clothes", "pack", "box"),
          mats=("orange", "orange", "bone", "gold", "trim_dark"), top=0.57)              # life jackets, lines, gear
    for x in (-0.61, 0.61):
        b.box((x, 0.4, 0.0), (0.03, 0.06, 0.22), style=solid("black"))               # end handles
    lid = part("Lid", (0, 0.62, 0.3))
    lb = lid["builder"]
    lb.box((0, 0.635, 0.0), (1.24, 0.07, 0.62), style=solid_all("orange"))
    lb.box((0, 0.6, -0.315), (0.18, 0.06, 0.03), style=solid("black"))              # hasp
    return [lid]


def look_arms_locker(b, d):
    """The ship's arms locker: a grey steel cabinet, two doors with mesh windows and rifles racked behind."""
    hollow(b, (0, 0.95, 0.03), (0.9, 1.9, 0.44), solid("steel"), "trim_dark", t=0.025)
    b.box((0, 0.42, 0.03), (0.84, 0.03, 0.38), style=solid("steel"))                  # the rack's floor
    b.box((0, 1.3, 0.16), (0.84, 0.05, 0.08), style=solid("steel"))                   # the rack's bar
    for k, x in enumerate((-0.3, -0.15, 0.0, 0.15, 0.3)):                             # rifles standing up
        lean = 4 if k % 2 else -3
        b.box((x, 0.55, 0.08), (0.05, 0.24, 0.1), pitch=lean, style=solid("trim_dark"))
        b.box((x, 0.8, 0.1), (0.04, 0.26, 0.06), pitch=lean, style=solid("black"))
        b.box((x, 1.2, 0.12), (0.018, 0.6, 0.018), pitch=lean, style=solid("black"))
    goods(b, random.Random("arms_locker"), -0.42, 0.42, 0.03, -0.14, 0.2, kinds=("ammo",), top=0.4)
    goods(b, random.Random("arms_shelf"), -0.42, 0.42, 1.66, -0.14, 0.2, kinds=("ammo", "box"),
          mats=("olive", "trim_dark", "cardboard"), top=1.76)
    b.box((0, 1.65, 0.03), (0.84, 0.02, 0.38), style=solid("steel"))                  # top shelf
    b.box((0, 1.92, 0.02), (0.94, 0.04, 0.48), style=solid("trim_dark"))
    b.box((0, 1.8, -0.21), (0.66, 0.22, 0.02), style=front(d, "arms_sign", "trim_dark"))   # sign over the doors
    doors = []
    for k, x in enumerate((-0.22, 0.22)):
        door = part("LidY" if k == 0 else "LidY2", (-0.44 if k == 0 else 0.44, 0.05, -0.2))
        lb = door["builder"]
        lb.box((x, 0.88, -0.2), (0.43, 1.66, 0.03), style=front(d, "arms_door", "steel"))
        hx = x + (0.17 if k == 0 else -0.17)
        lb.box((hx, 0.95, -0.225), (0.03, 0.16, 0.03), style=solid("trim_dark"))
        doors.append(door)
    return doors


def look_lab_cabinet(b, d):
    """A Site Zero lab cabinet: white steel, glass doors over sample shelves, a teal Exion stripe."""
    b.box((0, 0.05, 0.02), (0.86, 0.1, 0.4), style=solid("trim_dark"))               # plinth
    hollow(b, (0, 1.0, 0.03), (0.9, 1.86, 0.42), solid("lab_white"), "lab_white", t=0.025)
    rng = random.Random("lab_cabinet")
    for y0, y1 in ((0.095, 0.5), (0.52, 0.95), (0.97, 1.4), (1.42, 1.9)):
        if y0 > 0.1:
            b.box((0, y0 - 0.01, 0.03), (0.85, 0.015, 0.37), style=solid("steel"))    # shelves
        goods(b, rng, -0.42, 0.42, y0, -0.12, 0.2, kinds=("bottle", "bottle", "box"),
              mats=("teal", "bone", "blue", "green", "lab_white"), top=y1)
    doors = []
    for k, x in enumerate((-0.22, 0.22)):
        door = part("LidY" if k == 0 else "LidY2", (-0.44 if k == 0 else 0.44, 0.07, -0.19))
        lb = door["builder"]
        lb.box((x, 1.0, -0.19), (0.43, 1.86, 0.03), style=front(d, "lab_door", "lab_white"))
        hx = x + (0.17 if k == 0 else -0.17)
        lb.box((hx, 0.75, -0.215), (0.03, 0.14, 0.03), style=solid("steel"))
        doors.append(door)
    return doors


def look_sample_case(b, d):
    """An Exion cold-storage case: white shell on a dolly, teal band, latches, a cooling unit on one end."""
    for x in (-0.38, 0.38):
        for z in (-0.2, 0.2):
            b.box((x, 0.04, z), (0.07, 0.08, 0.07), style=solid("black"))             # castors
    b.box((0, 0.1, 0.0), (0.96, 0.04, 0.56), style=solid("steel"))                   # dolly
    hollow(b, (-0.06, 0.32, 0.0), (0.84, 0.4, 0.56), front(d, "sample_case", "lab_white"), "steel", opening="+y", t=0.03)
    b.box((-0.06, 0.38, 0.0), (0.78, 0.04, 0.5), style=solid("trim_dark"))           # the sample rack
    for i in range(7):                                                                 # vials standing in it
        for j in range(4):
            b.box((-0.39 + i * 0.11, 0.44, -0.18 + j * 0.12), (0.035, 0.08, 0.035),
                  style=solid(("teal", "bone", "blue", "teal")[(i + j) % 4]))
    b.box((0.42, 0.3, 0.0), (0.14, 0.36, 0.5), style=solid("trim_dark"))             # cooling unit
    for y in (0.22, 0.3, 0.38):
        b.box((0.495, y, 0.0), (0.01, 0.03, 0.4), style=solid("teal"))               # vents
    lid = part("Lid", (-0.06, 0.53, 0.28))
    lid["builder"].box((-0.06, 0.54, 0.0), (0.86, 0.04, 0.58), style=solid_all("lab_white"))
    return [lid]


LOOKS = {
    "safe": look_safe, "locker": look_locker, "wardrobe": look_wardrobe, "gun_cabinet": look_gun_cabinet,
    "filing": look_filing, "med_cabinet": look_med, "toolbox": look_toolbox, "dresser": look_dresser,
    "kitchen": look_kitchen, "chest": look_chest, "hard_case": look_hard_case, "weapon_case": look_weapon_case,
    "duffel": look_duffel, "stock_boxes": look_stock_boxes, "stock_meds": look_stock_meds, "stock_tv": look_stock_tv,
    "stock_shoes": look_stock_shoes, "laundry_cart": look_laundry_cart,
    "cargo_crate": look_cargo_crate, "deck_box": look_deck_box, "arms_locker": look_arms_locker,
    "lab_cabinet": look_lab_cabinet, "sample_case": look_sample_case,
}


def main():
    names = sys.argv[1:] or list(LOOKS)
    rng = random.Random("loot")
    textures, mat_info = {}, {}
    for kit in ("metal", "wood", "cardboard", "trim", "trim_dark", "red", "bone", "black"):
        textures["kit_" + kit] = Texture("kit_" + kit, os.path.join("art_source", "textures", "kit", kit + ".png"),
                                         mb.KIT[kit], random.Random(kit))
        mat_info[kit] = ("kit_" + kit, False, False)
    for name, colour in FLAT.items():
        textures["loot_" + name] = Texture("loot_" + name, os.path.join("art_source", "textures", "loot", name + ".png"),
                                           mb.paint_flat(colour), rng)
        mat_info[name] = ("loot_" + name, False, False)
    textures["loot_canvas"] = Texture("loot_canvas", os.path.join("art_source", "textures", "loot", "canvas.png"),
                                      paint_canvas, random.Random("canvas"))
    mat_info["canvas"] = ("loot_canvas", False, False)
    atlas = loot_decals(rng)
    textures["loot_decals"] = Texture("loot_decals", os.path.join("art_source", "textures", "loot", "decals.png"),
                                      lambda r: atlas.c, rng)
    mat_info["decals"] = ("loot_decals", False, False)
    for name in names:
        b = Builder()
        parts = LOOKS[name](b, atlas)
        mb.BUILDING_NAME[0] = name
        out = os.path.join(mb.ROOT, "assets", "models", "loot", name + ".glb")
        mb.write_glb(out, b, textures, mat_info, parts=parts)
        print(f"{name}: {sum(len(f) - 2 for f in b.faces)} triangles, {len(b.mat_names)} materials -> {out}")


if __name__ == "__main__":
    main()
