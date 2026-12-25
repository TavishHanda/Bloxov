"""What each of Riptide's shore buildings is painted (0.41.43, owner: "the walls and the floors on the outside of
Riptide, they're just like all the same texture ... It's also gray and dull"). Until then two dozen buildings shared five
wall textures and one roof. After northern fishing harbours: iron-oxide red and ochre boards on the working sheds,
white where there was money, rusty tin, mineral felt and gravel overhead.

New wall and roof kits, WALLS (building -> its outside) and ROOFS (building -> its roof). A name may carry a tint of
make_building.TINTS ("rr_boards@oxide"); `finish` turns the tints into vertex colours after the light bake, so they cost
no texture and no draw call. Paints stay muted: Tavish doesn't want loud walls.
"""
import os
import sys

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import make_building as mb        # noqa: E402
import make_riptide as R          # noqa: E402
from make_building import Canvas  # noqa: E402

mb.PALETTE.update({
    "rr_board": "b5ae9f", "rr_board_dark": "9d9687", "rr_board_light": "c0b9aa", "rr_board_gap": "6d675c",
    "rr_bare": "8f8677", "rr_bare_dark": "807667",
    "rr_tin": "a09d96", "rr_tin_dark": "87847e", "rr_tin_light": "aeaba4", "rr_tin_rust": "7e5b43",
    "rr_wash": "aaa595", "rr_wash_dark": "9c9787", "rr_wash_light": "b5b0a0", "rr_brick": "84604f", "rr_brick_dark": "6c4d40",
    "rr_grit": "8c877b", "rr_grit_dark": "7f7a6f", "rr_grit_light": "989387",
    "rr_moss": "66704a", "rr_moss_dark": "56603e", "rr_moss_light": "78815a",
})
mb.TINTS.update({"oxide": (0.70, 0.46, 0.39), "rusty": (0.80, 0.60, 0.50), "harbour": (0.55, 0.72, 0.80), "butter": (0.92, 0.80, 0.60),
                 "leaf": (0.62, 0.76, 0.60), "tar": (0.50, 0.51, 0.53), "teal": (0.52, 0.73, 0.68)})


def paint_boards(rng):
    """Painted boards standing on end, 25 cm wide; the paint is flaking off and the grey wood shows, most at the foot."""
    c = Canvas(64, 64, "rr_board")
    for k in range(8):
        tone = rng.choice(("rr_board", "rr_board", "rr_board_light", "rr_board_dark"))
        c.rect(k * 8, 0, k * 8 + 8, 64, tone)
        for y in range(64):
            c.put(k * 8, y, "rr_board_gap")
        for _ in range(3):                                       # the grain
            x, y = k * 8 + rng.randrange(2, 7), rng.randrange(64)
            for j in range(rng.randrange(5, 14)):
                c.put(x, (y + j) % 64, "rr_board_dark")
        for _ in range(3):                                       # flaked
            x, y, n = k * 8 + rng.randrange(1, 6), rng.randrange(64), rng.randrange(2, 7)
            for j in range(n):
                c.put(x, (y + j) % 64, "rr_bare")
                if j % 3:
                    c.put(x + 1, (y + j) % 64, "rr_bare_dark" if j % 2 else "rr_bare")
        for y in (6, 38):                                        # nail heads
            c.put(k * 8 + 4, y, "rr_board_gap")
    return c


def paint_tin(rng):
    """Corrugated roofing: ribs every 25 cm, sheets lapped every metre, rust spreading from the laps."""
    c = Canvas(64, 64, "rr_tin")
    for x in range(64):
        for y in range(64):
            c.put(x, y, ("rr_tin_dark", "rr_tin", "rr_tin_light", "rr_tin")[x % 4])
    for y in (0, 32):
        for x in range(64):
            c.put(x, y, "rr_tin_dark")
            if rng.random() < 0.35:
                for j in range(1, rng.randrange(2, 7)):
                    c.put(x, y + j, "rr_tin_rust")
    c.blotch(["rr_tin_rust", "rr_tin_dark"], 5, rng, size=(2, 6))
    return c


def paint_wash(rng):
    """Whitewashed render over brick: patches fallen off, damp streaks."""
    c = Canvas(64, 64, "rr_wash")
    c.noise(0, 0, 64, 64, ["rr_wash_dark", "rr_wash_light"], 0.14, rng)
    c.blotch(["rr_wash_dark", "rr_wash_light"], 8, rng, size=(4, 11))
    for x0, y0, w, h in ((9, 14, 13, 8), (41, 43, 10, 9)):       # the brick showing
        for y in range(h):
            for x in range(w):
                if x in (0, w - 1) and rng.random() < 0.6 or y in (0, h - 1) and rng.random() < 0.4:
                    continue
                joint = (y0 + y) % 4 == 0 or (x0 + x + (4 if (y0 + y) // 4 % 2 else 0)) % 8 == 0
                c.put(x0 + x, y0 + y, "rr_wash_dark" if joint else rng.choice(("rr_brick", "rr_brick", "rr_brick_dark")))
    R._streaks(c, ["rr_wash_dark"], 8, rng, starts=(20, 40, 63), length=(5, 14))
    return c


def paint_moss(rng):
    """The tops of the shore's rocks."""
    c = Canvas(64, 64, "rr_moss")
    c.noise(0, 0, 64, 64, ["rr_moss_dark", "rr_moss_light"], 0.34, rng)
    c.blotch(["rs_rock_light", "rs_rock"], 6, rng, size=(3, 8))
    return c


def paint_gravel(rng):
    """Flat roofs: grit on tar, a calm grey-buff, darker where the wind cleared it."""
    c = Canvas(64, 64, "rr_grit")
    c.noise(0, 0, 64, 64, ["rr_grit_dark", "rr_grit_light"], 0.3, rng)
    c.blotch(["rr_grit_dark", "rr_tin_dark"], 9, rng, size=(3, 8))
    return c


R.KIT.update({"rr_boards": paint_boards, "rr_tin": paint_tin, "rr_wash": paint_wash, "rr_moss": paint_moss,
              "rr_felt": mb.paint_roof_felt, "rr_gravel": paint_gravel})

WALLS = {
    # the north end
    "cannery": "rr_boards@oxide", "nshed1": "rr_boards@butter", "nshed2": "rr_wash", "nshed3": "rq_corr@harbour",
    "keeper": "rr_boards",
    # the plaza (Harbor Tower's block and the customs hall's sandstone stay)
    "canteen": "rr_wash@ochre", "garage": "rq_corr@harbour", "gatehouse": "rr_boards@leaf",
    # the south
    "tshed1": "rq_corr@harbour", "tshed2": "rq_corr@rusty", "tshed3": "rq_corr@sage", "weighbridge": "rr_boards@butter",
    "railshed": "rr_boards@oxide", "signalbox": "rr_boards@teal", "workshop": "rs_block_grey@rose", "laneshed": "rr_wash",
    "sgarage": "rq_corr@ochre", "sshed": "rr_boards@oxide", "signalhut": "rr_boards",
}
ROOFS = {
    "cannery": "rr_tin@rusty", "nshed1": "rr_felt", "nshed2": "rr_gravel", "nshed3": "rr_tin", "keeper": "rr_tin@oxide",
    "tower": "rr_gravel", "stairs": "rr_gravel", "customs": "rr_felt@grey", "canteen": "rr_tin@rusty", "garage": "rr_tin",
    "gatehouse": "rr_felt", "grainstore": "rr_tin@rusty", "fabshed": "rr_tin@slate", "workshop": "rr_felt",
    "tshed1": "rr_tin", "tshed2": "rr_tin@brown", "tshed3": "rr_tin@slate", "weighbridge": "rr_felt", "railshed": "rr_tin@grey",
    "signalbox": "rr_tin@rusty", "laneshed": "rr_felt@tar", "sgarage": "rr_tin@rusty", "sshed": "rr_tin", "bargeoffice": "rr_felt",
    "headhouse": "rr_gravel", "signalhut": "rr_tin@oxide",
}


def paint_buildings(table):
    """Gives a model script's BUILDINGS their outside from WALLS."""
    for kind, wall in WALLS.items():
        if kind in table:
            table[kind] = (table[kind][0], wall) + tuple(table[kind][2:])


def roof(kind, otherwise="rip_roof"):
    return ROOFS.get(kind, otherwise)


def finish(b, name):
    """After the light bake: tints and slow ageing into the vertex colours."""
    mb.tint(b, name, R.KIT)
