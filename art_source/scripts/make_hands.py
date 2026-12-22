"""Bloxov first-person hands (owner, 2026-10-24: "add like a hand model holding the gun"): the player's two hands and
forearms, posed on each of the five guns.

Each look ("a", "b", "c": option sheets for the owner) is one .glb; the game uses the one in PICKED, written to
assets/models/hands/hands.glb (other looks go to hands_<look>.glb only with `all`, for the option sheets).

Run: python3 art_source/scripts/make_hands.py          (the picked look)
     python3 art_source/scripts/make_hands.py all      (every look, as hands_<look>.glb)
No Blender needed (written directly, like make_gun.py, whose model and .glb code this uses). Textures:
art_source/textures/hands/, 64 px per meter like the guns.

Nodes in the .glb, all in the frame of the gun model (make_gun.py: barrel along -z, up +y), so the hands line up when
the .glb sits on the gun model's origin:
  <gun>_R   the right hand on the gun's grip        <gun>_L   the left hand (on the fore-end; on the pistol, round
                                                               the right hand)
  Each hand's origin is its wrist, where the forearm joins.
  climb_R, climb_L  the hands gripping a ladder rung (0.32.1, scripts/climb_hands.gd): the rung runs along x
              through (0, 0.06, -0.05) from the wrist, the ladder is toward -z.
  grab_R, grab_L    a fist round something about a can wide (0.40.15: grenades, drinks, meds, scripts/hand_item.gd)
  small_R, small_L  a fist round something thin (the knife's grip, a grenade's pin ring)
              Each fist holds a thing standing along y through the model's origin (so -origin from the wrist).
  bare_R, bare_L    a fist clenched on nothing (0.40.74: your fists with no gun, scripts/fist_hands.gd)
  palm_L      the left hand open, palm up: a thing sits on top of it at the model's origin
  item_<name> the things held (grenade, pin, can, pills, bandage, medkit, trauma_kit, syringe, gauze, knife), each
              with its origin where the hand holds it
  ArmR, ArmL  the forearms, origin at the wrist, running along -z (scripts/gun_view_models.gd puts them on the wrists
              and points them at the elbows, below the camera, every frame).
"""
import os
import random
import sys

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import make_building as mb  # noqa: E402
import make_gun as mg  # noqa: E402
from make_building import Canvas, Texture  # noqa: E402

mb.PALETTE.update({"skin": "c99a72", "skin_dark": "a87a55", "skin_light": "d9ae88", "watch": "2a2a2a",
                   "coyote": "806a45", "coyote_dark": "66533a", "coyote_light": "937c55", "mc_base": "a3946a",
                   "can_blue": "2f7fc4", "can_blue_dark": "2a6aa6", "pill_orange": "c97a2a", "pill_orange_dk": "ad6522",
                   "white_cloth": "e9e7e0"})

PICKED = "b"                               # owner, 2026-10-25
OUT = os.path.join(mb.ROOT, "assets", "models", "hands")


def _camo(base, blobs):
    def paint(rng):
        c = Canvas(32, 32, base)
        for col in blobs:
            c.blotch([col], 6, rng, size=(3, 7))
        return c
    return paint


def _cloth(base, dark, light):
    return mg._tex(base, ((dark, 0.08), (light, 0.03)))


MATS = {
    "multicam": _camo("mc_base", ("olive", "wood_mid", "olive_light")),
    "sleeve_black": _cloth("iron_dark", "black", "iron"),
    "sleeve_olive": _cloth("olive_dark", "black", "olive"),
    "glove_tan": _cloth("coyote", "coyote_dark", "coyote_light"),
    "glove_black": _cloth("black", "iron_dark", "iron"),
    "glove_olive": _cloth("olive", "olive_dark", "olive_light"),
    "knuckle": mg._tex("iron_dark", (("black", 0.2),)),
    "skin": mg._tex("skin", (("skin_dark", 0.05), ("skin_light", 0.04))),
    "watch": mg._tex("watch", (("iron", 0.1),)),
    # The things in your hands (0.40.15).
    "nade": mg._tex("olive_dark", (("olive", 0.12), ("black", 0.04))),
    "nade_metal": mg._tex("steel", (("steel_light", 0.1), ("iron", 0.06))),
    "can": mg._tex("can_blue", (("can_blue_dark", 0.06),)),
    "can_band": mg._tex("hazard_yellow", (("yellow_dark", 0.05),)),
    "alu": mg._tex("steel_light", (("steel", 0.1),)),
    "pills": mg._tex("pill_orange", (("pill_orange_dk", 0.08),)),
    "cap": mg._tex("bone", (("concrete", 0.06),)),
    "gauze": mg._tex("bone", (("concrete", 0.1), ("plaster", 0.03))),
    "kit_red": mg._tex("red", (("wine", 0.08),)),
    "kit_olive": mg._tex("olive", (("olive_dark", 0.1),)),
    "kit_cross": mg._tex("white_cloth", (("bone", 0.05),)),
    "zip": mg._tex("black", (("iron_dark", 0.1),)),
    "blade": mg._tex("steel_light", (("steel", 0.08),)),
    "edge": mg._tex("white_cloth", (("steel_light", 0.1),)),
    "grip": mg._tex("black", (("iron_dark", 0.12),)),
}

# Per look: sleeve, glove, finger ends (bare on fingerless gloves), knuckle pads, sleeve rolled up (bare forearm), watch.
LOOKS = {
    "a": {"sleeve": "multicam", "glove": "glove_tan", "tips": "glove_tan", "pads": None, "rolled": False, "watch": False},
    "b": {"sleeve": "sleeve_black", "glove": "glove_black", "tips": "glove_black", "pads": "knuckle", "rolled": False,
          "watch": False},
    "c": {"sleeve": "sleeve_olive", "glove": "glove_olive", "tips": "skin", "pads": None, "rolled": True, "watch": True},
}

# Each gun's handholds (picked looks, make_gun.py): the grip (width, depth, lean in degrees as in make_gun's pitch, and
# how far above the Grip mark its middle is; on the straight stocks the "grip" is the stock's wrist, lying almost flat)
# and the fore-end (width, height above the Fore mark).
GUNS = {
    "hound": {"grip": (0.034, 0.048, -18, 0.0), "fore": (0.07, 0.066)},
    "stinger": {"grip": (0.03, 0.045, -16, 0.0), "fore": None},
    "wasp": {"grip": (0.034, 0.046, -12, 0.0), "fore": (0.054, 0.05)},
    "mauler": {"grip": (0.056, 0.075, -75, 0.038), "fore": (0.068, 0.058)},
    "lancer": {"grip": (0.06, 0.07, -70, 0.022), "fore": (0.064, 0.04)},
    "reaper": {"grip": (0.03, 0.044, -22, 0.0), "fore": (0.062, 0.062)},
    "viper": {"grip": (0.034, 0.05, -14, 0.0), "fore": None},
    "hornet": {"grip": (0.036, 0.046, -14, 0.0), "fore": (0.062, 0.064)},
    "brawler": {"grip": (0.036, 0.048, -16, 0.0), "fore": (0.07, 0.062)},
    "talon": {"grip": (0.036, 0.046, -16, 0.0), "fore": (0.062, 0.062)},
    "arclight": {"grip": (0.038, 0.048, -14, 0.0), "fore": (0.066, 0.066)},
    "mutt": {"grip": (0.036, 0.047, -14, 0.0), "fore": (0.05, 0.05)},
    "jolt": {"grip": (0.034, 0.048, -20, 0.0), "fore": None},
}
F = 0.022   # finger thickness (0.017 until 0.32.2, owner: "the hands are too skinny")


class Hand:
    """Boxes in a handhold's own frame (grip: up along the grip, forward -z; fore-end: the gun's frame), placed on the
    gun by `at` and leaning `pitch` degrees, all into one part of the model."""

    def __init__(self, m, part, at, pitch, look):
        self.m, self.part, self.at, self.pitch, self.look = m, part, at, pitch, look

    def box(self, c, s, mat):
        p = mb.v_add(self.at, mb.rot(c, 0.0, self.pitch))
        self.m.box(p, s, mat, pitch=self.pitch, part=self.part)

    def to_gun(self, c):
        return mb.v_add(self.at, mb.rot(c, 0.0, self.pitch))

    def glove(self):
        return LOOKS[self.look]["glove"]

    def tips(self):
        return LOOKS[self.look]["tips"]


def right_hand(m, gun, look):
    """Wrapped round the grip: back of the hand on the right, three fingers round the front, the trigger finger along
    the frame, the thumb over the left side."""
    w, d, lean, up = GUNS[gun]["grip"]
    grip = mb.v_add(m.marks["Grip"], (0.0, up, 0.0))
    wrist_local = (w / 2 + 0.006, -0.03, d / 2 + 0.014)
    h = Hand(m, f"{gun}_R", grip, lean, look)
    wrist = h.to_gun(wrist_local)
    m.part(f"{gun}_R", wrist)
    g, t = h.glove(), h.tips()
    h.box((w / 2 + 0.015, 0.0, 0.004), (0.03, 0.078, d + 0.026), g)                   # back of the hand
    h.box((0.004, -0.004, d / 2 + 0.012), (w * 0.95, 0.072, 0.024), g)                 # heel of the hand behind
    h.box((w / 2 + 0.01, -0.03, d / 2 + 0.014), (0.038, 0.034, 0.038), g)              # wrist
    for k, y in enumerate((0.019, 0.0, -0.019)):                                       # middle, ring, little finger
        size = F if k < 2 else F * 0.85
        h.box((0.003, y, -(d / 2 + size / 2)), (w + 0.028, size, size), g)
        h.box((-(w / 2 + size / 2), y, -d / 2 + 0.012), (size, size, 0.026), t)
    h.box((w / 2 + 0.008, 0.042, -d / 2 - 0.01), (0.019, 0.02, 0.042), t)              # trigger finger on the frame
    h.box((-(w / 2 + 0.011), 0.034, -0.002), (0.022, 0.022, d * 0.75), t)              # thumb over the left side
    if LOOKS[look]["pads"]:
        h.box((w / 2 + 0.024, 0.0, -d / 2 + 0.004), (0.006, 0.062, 0.016), LOOKS[look]["pads"])


def left_hand(m, gun, look):
    """Under the fore-end: palm under it and up the left side, fingers up the right side, the thumb over the top of the
    left side (so it shows from behind the gun)."""
    fore = GUNS[gun]["fore"]
    if fore is None:
        return support_hand(m, gun, look)
    h = Hand(m, f"{gun}_L", m.marks["Fore"], 0.0, look)
    g, t = h.glove(), h.tips()
    wd, ht = fore
    m.part(f"{gun}_L", h.to_gun((-wd / 2 - 0.006, -0.026, 0.03)))
    h.box((0.0, -0.015, 0.0), (wd * 0.98, 0.03, 0.088), g)                             # palm
    h.box((-(wd / 2 + 0.012), ht * 0.3, 0.004), (0.024, ht * 0.6 + 0.024, 0.08), g)    # up the left side
    h.box((-wd / 2 - 0.005, -0.02, 0.03), (0.038, 0.038, 0.046), g)                    # heel and wrist
    reach = min(ht * 0.75, 0.045)
    for k in range(4):                                                                 # fingers up the right side
        z = -0.028 + k * 0.018
        size = F if k < 3 else F * 0.85
        h.box((wd / 2 + size / 2, reach / 2 - 0.012, z), (size, reach + 0.012, size), t if k == 0 else g)
        h.box((wd / 2 + size / 2, reach - 0.004, z), (size, 0.012, size), t)
    h.box((-(wd / 2 + 0.008), ht * 0.6 + 0.014, -0.008), (0.022, 0.022, 0.032), g)     # thumb base
    h.box((-(wd / 2 - 0.004), ht + 0.007, -0.03), (0.022, 0.02, 0.038), t)             # thumb over the top
    if LOOKS[look]["pads"]:
        h.box((wd / 2 + F + 0.003, reach * 0.4, -0.001), (0.006, 0.02, 0.07), LOOKS[look]["pads"])


def support_hand(m, gun, look):
    """The pistol: the left hand cupped round the right, fingers over the right hand's, thumb forward along the frame."""
    w, d, lean, _up = GUNS[gun]["grip"]
    h = Hand(m, f"{gun}_L", m.marks["Grip"], lean, look)
    m.part(f"{gun}_L", h.to_gun((-(w / 2 + 0.03), -0.03, 0.01)))
    g, t = h.glove(), h.tips()
    h.box((-(w / 2 + 0.032), -0.004, -0.002), (0.028, 0.076, d + 0.016), g)            # palm on the left
    for k, y in enumerate((0.012, -0.006, -0.024)):
        h.box((-0.006, y, -(d / 2 + F + F / 2)), (w + 0.064, F, F), g)                 # fingers over the right hand's
        h.box((w / 2 + 0.03, y, -(d / 2 + 0.006)), (F, F, 0.022), t)
    h.box((-(w / 2 + 0.022), 0.042, -0.02), (0.021, 0.021, 0.052), t)                  # thumb forward
    h.box((-(w / 2 + 0.028), -0.034, 0.008), (0.038, 0.034, 0.038), g)                 # wrist


def climb_hand(m, look, left):
    """Round a ladder rung (0.32.1): the rung along x through the model's origin, the climber on the +z side. The back
    of the hand faces you, the fingers curl over the top and down the far side, the thumb comes under from the inside."""
    name = "climb_L" if left else "climb_R"
    L = LOOKS[look]
    g, t = L["glove"], L["tips"]
    side = -1.0 if left else 1.0
    m.part(name, (0.0, -0.06, 0.05))                                                   # the wrist
    m.box((0.0, -0.005, 0.046), (0.095, 0.082, 0.032), g, part=name)                   # back of the hand
    m.box((0.0, -0.05, 0.052), (0.068, 0.044, 0.048), g, part=name)                    # wrist
    for k, x in enumerate((-0.034, -0.011, 0.012, 0.034)):
        size = F if k < 3 else F * 0.85
        x *= side
        m.box((x, 0.034, 0.004), (size, size, 0.07), g, part=name)                     # finger over the top
        m.box((x, 0.006, -0.034), (size, 0.05, size), t, part=name)                    # and down the far side
    m.box((-side * 0.05, -0.026, 0.004), (0.022, 0.022, 0.062), t, part=name)          # thumb under the rung
    if L["pads"]:
        m.box((0.0, 0.018, 0.057), (0.07, 0.02, 0.006), L["pads"], part=name)


def fist(m, name, rx, rz, look, left):
    """A fist (0.40.15) round a thing standing along y through the model's origin, `rx` by `rz` half-wide: the back of
    the hand on the outside, the fingers round the front and curled back on the far side, the thumb across the back."""
    L = LOOKS[look]
    g, t = L["glove"], L["tips"]
    s = -1.0 if left else 1.0
    m.part(name, (s * (rx + 0.01), -0.03, rz + 0.014))                                       # the wrist
    m.box((s * (rx + 0.015), 0.0, 0.004), (0.03, 0.082, 2 * rz + 0.026), g, part=name)       # back of the hand
    m.box((s * 0.004, -0.006, rz + 0.012), (2 * rx * 0.95 + 0.006, 0.07, 0.024), g, part=name)   # heel of the hand
    m.box((s * (rx + 0.01), -0.03, rz + 0.014), (0.038, 0.034, 0.038), g, part=name)          # wrist
    for k, y in enumerate((0.029, 0.009, -0.011, -0.03)):                                  # four fingers
        size = F if k < 3 else F * 0.85
        m.box((s * 0.003, y, -(rz + size / 2)), (2 * rx + 0.028, size, size), g, part=name)
        m.box((-s * (rx + size / 2), y, -rz + 0.011), (size, size, 0.024), t, part=name)
    m.box((-s * 0.004, 0.034, rz + 0.012), (2 * rx + 0.012, 0.022, 0.022), t, part=name)   # thumb across the back
    if L["pads"]:
        m.box((s * (rx + 0.031), 0.0, -rz + 0.004), (0.006, 0.07, 0.016), L["pads"], part=name)


def bare_fist(m, look, left):
    """Your own clenched fist (0.40.79, owner: the first ones looked awkward): origin at the wrist, pointing along -z so
    it carries straight on from the forearm; thumb up and to the inside, knuckle pads across the front."""
    name = "bare_L" if left else "bare_R"
    L = LOOKS[look]
    g, t = L["glove"], L["tips"]
    s = -1.0 if left else 1.0                                                              # +s: the outside
    m.part(name, (0.0, 0.0, 0.0))

    def box(c, size, mat):                                                                 # sunk onto the arm's cuff
        m.box((c[0], c[1], c[2] + 0.024), size, mat, part=name)

    box((0, 0, -0.012), (0.064, 0.07, 0.036), g)                              # wrist
    box((s * 0.004, 0, -0.054), (0.082, 0.092, 0.056), g)                     # hand
    for k, y in enumerate((0.034, 0.0115, -0.011, -0.0335)):                               # four curled fingers
        box((s * 0.004, y, -0.095), (0.082 if k < 3 else 0.074, 0.02, 0.028), t)
    box((-s * 0.04, 0.022, -0.052), (0.022, 0.046, 0.04), g)                  # thumb's ball
    box((-s * 0.024, 0.052, -0.074), (0.03, 0.022, 0.066), t)                 # thumb over the top
    if L["pads"]:                                                                          # on the back of the hand
        for y in (0.033, 0.011, -0.011, -0.033):                                           # one per knuckle
            box((s * 0.049, y, -0.086), (0.01, 0.017, 0.022), L["pads"])
        box((s * 0.047, 0.0, -0.045), (0.006, 0.07, 0.034), L["pads"])        # guard plate
        box((0, 0, -0.008), (0.068, 0.074, 0.01), L["pads"])                  # wrist strap


def palm(m, look):
    """The left hand open, palm up (0.40.15): fingers forward (-z), the thumb out to the right, the wrist behind. A thing
    put on it sits on the model's origin."""
    L = LOOKS[look]
    g, t = L["glove"], L["tips"]
    m.part("palm_L", (0.0, -0.022, 0.07))
    m.box((0.0, -0.016, 0.02), (0.088, 0.03, 0.092), g, part="palm_L")                       # palm
    m.box((0.0, -0.022, 0.07), (0.07, 0.036, 0.04), g, part="palm_L")                        # wrist
    for k, x in enumerate((-0.033, -0.011, 0.011, 0.033)):
        size = F if k > 0 else F * 0.85
        m.box((x, -0.012, -0.043), (size, size, 0.04), g, part="palm_L")                     # fingers
        m.box((x, -0.006, -0.071), (size, size, 0.018), t, part="palm_L")                    # tips, a little cupped
    m.box((0.056, -0.008, 0.026), (0.03, F, F), t, part="palm_L")                            # thumb
    if L["pads"]:
        m.box((0.0, -0.034, -0.038), (0.07, 0.006, 0.016), L["pads"], part="palm_L")


def items(m):
    """The things held (0.40.15), each standing along y with its origin where the fist holds it (palm-up things: the
    middle of their bottom)."""
    p = "item_grenade"                                         # a blocky frag: body, top, lever down the side
    m.part(p, (0, 0, 0))
    m.box((0, 0.0, 0), (0.066, 0.084, 0.066), "nade", part=p)
    m.box((0, 0.0, 0), (0.072, 0.012, 0.072), "nade", part=p)                           # the band round the middle
    m.box((0, 0.05, 0), (0.034, 0.018, 0.034), "nade_metal", part=p)                      # fuze
    m.box((0.024, 0.04, 0), (0.018, 0.012, 0.012), "nade_metal", part=p)
    m.box((0.037, 0.012, 0), (0.008, 0.06, 0.014), "nade_metal", part=p)                  # lever (spoon)
    p = "item_pin"                                             # the ring and pin, pulled out by the left hand
    m.part(p, (0, 0, 0))
    m.box((0, 0.02, 0), (0.006, 0.006, 0.03), "nade_metal", part=p)
    m.box((0, -0.006, 0), (0.006, 0.006, 0.03), "nade_metal", part=p)
    m.box((0, 0.007, 0.015), (0.006, 0.032, 0.006), "nade_metal", part=p)
    m.box((0, 0.007, -0.015), (0.006, 0.032, 0.006), "nade_metal", part=p)
    m.box((-0.018, 0.02, 0), (0.03, 0.004, 0.004), "nade_metal", part=p)                  # the pin itself
    p = "item_can"                                             # an energy drink, ring tab on top
    m.part(p, (0, 0, 0))
    m.box((0, 0.0, 0), (0.064, 0.13, 0.064), "can", part=p)
    m.box((0, 0.012, 0), (0.068, 0.04, 0.068), "can_band", part=p)
    m.box((0, 0.068, 0), (0.054, 0.008, 0.054), "alu", part=p)
    m.box((0, 0.074, 0.008), (0.012, 0.004, 0.022), "alu", part=p)                         # the tab
    p = "item_pills"                                           # a pill bottle
    m.part(p, (0, 0, 0))
    m.box((0, 0.0, 0), (0.05, 0.072, 0.05), "pills", part=p)
    m.box((0, 0.045, 0), (0.056, 0.022, 0.056), "cap", part=p)
    m.box((0, 0.0, 0), (0.052, 0.03, 0.052), "cap", part=p)                               # the label
    p = "item_bandage"                                         # a roll of gauze with a loose end
    m.part(p, (0, 0, 0))
    m.box((0, 0.0, 0), (0.066, 0.062, 0.066), "gauze", part=p)
    m.box((0.036, -0.01, 0.0), (0.006, 0.04, 0.05), "gauze", part=p)
    for name, size, body, big in (("item_medkit", (0.17, 0.06, 0.11), "kit_red", False),
                                  ("item_trauma_kit", (0.2, 0.08, 0.13), "kit_olive", True)):
        w, h, d = size                                         # a pouch lying flat on the left palm, cross on the lid
        m.part(name, (0, 0, 0))
        m.box((0, h / 2, 0), (w, h, d), body, part=name)
        m.box((0, h + 0.003, 0), (w * 0.94, 0.006, d * 0.9), body, part=name)
        m.box((0, h / 2, -d / 2), (w * 0.9, 0.008, 0.006), "zip", part=name)              # zip along the front
        cross = 0.05 if big else 0.042
        m.box((0, h + 0.007, 0), (cross, 0.004, cross * 0.32), "kit_cross", part=name)
        m.box((0, h + 0.007, 0), (cross * 0.32, 0.004, cross), "kit_cross", part=name)
        if big:
            m.box((-w / 2 - 0.004, h * 0.45, 0), (0.008, h * 0.5, d * 0.6), "zip", part=name)   # a strap
    p = "item_syringe"                                         # out of the medkit: an auto-injector
    m.part(p, (0, 0, 0))
    m.box((0, 0.0, 0), (0.026, 0.11, 0.026), "cap", part=p)
    m.box((0, -0.064, 0), (0.02, 0.018, 0.02), "kit_red", part=p)
    m.box((0, 0.064, 0), (0.016, 0.02, 0.016), "zip", part=p)
    p = "item_gauze"                                           # out of the trauma kit: a packed dressing
    m.part(p, (0, 0, 0))
    m.box((0, 0.0, 0), (0.06, 0.08, 0.03), "gauze", part=p)
    m.box((0, 0.0, 0), (0.062, 0.02, 0.032), "kit_olive", part=p)
    p = "item_knife"                                           # the knife: grip in the fist, blade up out of the top
    m.part(p, (0, 0, 0))
    m.box((0, -0.004, 0), (0.024, 0.11, 0.032), "grip", part=p)
    m.box((0, 0.055, 0), (0.03, 0.01, 0.05), "nade_metal", part=p)                         # guard
    m.box((0, 0.15, 0.002), (0.01, 0.18, 0.036), "blade", part=p)
    m.box((0, 0.15, -0.019), (0.011, 0.17, 0.007), "edge", part=p)                         # the edge, forward
    m.box((0, 0.25, -0.006), (0.01, 0.026, 0.022), "blade", part=p)                        # the point
    m.box((0, -0.064, 0), (0.028, 0.012, 0.036), "nade_metal", part=p)                     # pommel


def arm(m, name, look, left):
    """A forearm along -z from the wrist: the glove's cuff, then the sleeve (or the bare arm and a rolled sleeve)."""
    L = LOOKS[look]
    m.part(name, (0.0, 0.0, 0.0))
    m.box((0, 0, -0.02), (0.062, 0.06, 0.05), L["glove"], part=name)                  # glove cuff
    if L["rolled"]:
        m.box((0, 0, -0.14), (0.066, 0.064, 0.2), "skin", part=name)                  # bare forearm
        m.box((0, 0, -0.27), (0.084, 0.082, 0.07), L["sleeve"], part=name)             # rolled-up sleeve
        m.box((0, 0, -0.42), (0.08, 0.078, 0.24), L["sleeve"], part=name)
        if left and L["watch"]:
            m.box((0, 0, -0.06), (0.058, 0.056, 0.02), "watch", part=name)
    else:
        m.box((0, 0, -0.065), (0.078, 0.076, 0.05), L["sleeve"], part=name)           # sleeve end, a bit wider
        m.box((0, 0, -0.3), (0.074, 0.072, 0.42), L["sleeve"], part=name)


def build(look):
    m = mg.Model("hands")
    del m.parts["Body"]
    for gun, make in mg.GUNS.items():
        g = mg.Model(gun)
        make(g, mg.PICKED[gun])
        m.marks = g.marks             # this gun's Grip and Fore
        right_hand(m, gun, look)
        left_hand(m, gun, look)
    m.marks = {}
    climb_hand(m, look, False)
    climb_hand(m, look, True)
    fist(m, "grab_R", 0.034, 0.034, look, False)
    fist(m, "grab_L", 0.034, 0.034, look, True)
    fist(m, "small_R", 0.012, 0.016, look, False)
    fist(m, "small_L", 0.008, 0.008, look, True)
    bare_fist(m, look, False)
    bare_fist(m, look, True)
    palm(m, look)
    items(m)
    arm(m, "ArmR", look, False)
    arm(m, "ArmL", look, True)
    return m


# Your character's jacket and gloves on the hands (0.21.11, owner: "your hand model matches the character you're on"):
# a texture per wardrobe option (scripts/operators.gd, "Top" and "Gloves"), which the game swaps onto the sleeves and
# gloves of hands.glb. Written to assets/models/hands/outfit/<sleeve|glove>-<option>.png (a hyphen: .gitignore drops *_*.png there).
OUTFIT = {
    "sleeve_green": MATS["sleeve_olive"], "sleeve_tan": _cloth("coyote", "coyote_dark", "coyote_light"),
    "sleeve_multicam": _camo("olive", ("olive_dark", "wood_mid", "olive_light")), "sleeve_black": MATS["sleeve_black"],
    "glove_green": MATS["glove_olive"], "glove_tan": MATS["glove_tan"], "glove_black": MATS["glove_black"],
}


def outfit_textures():
    for name, painter in OUTFIT.items():
        Texture("hands_" + name, os.path.join("assets", "models", "hands", "outfit", name.replace("_", "-") + ".png"), painter,
                random.Random("hands_" + name))


def main():
    every = "all" in sys.argv[1:]
    os.makedirs(os.path.join(OUT, "outfit"), exist_ok=True)
    outfit_textures()
    mg.MATS.update(MATS)
    textures = {name: Texture("hands_" + name, os.path.join("art_source", "textures", "hands", name + ".png"),
                              painter, random.Random("hands_" + name)) for name, painter in MATS.items()}
    for look in ("a", "b", "c") if every else (PICKED,):
        m = build(look)
        names = [f"hands_{look}"] if every else []
        if look == PICKED:
            names.append("hands")
        for name in names:
            mg.write_model(os.path.join(OUT, name + ".glb"), m, textures)
        print(f"{', '.join(names)}: look {look}, {m.tris()} triangles")


if __name__ == "__main__":
    main()
