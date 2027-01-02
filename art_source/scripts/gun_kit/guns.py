"""Every gun but the Hound (hound.py): one picture a gun, painted by paintkit.py. Sizes, node names, places, sight lines, muzzles, grips and
magazines are the ones make_gun.py's guns had, so attachments, reloads, hands and aiming need no change.
Run: python3 art_source/scripts/gun_kit/guns.py [stinger wasp ...]   -> assets/models/guns/<name>.glb, then import, tools/gen_layered.gd
and tools/gen_shader_warm.gd (both with a real renderer). Needs gcc once (tracer.c, the corner shadows).
The gun skins are made from this too: run skins.py after a change."""
import os
import sys

from materials import GUN
from paintkit import bake, chamfer, detail, write
from shapes import Gun, details

ROOT = os.path.abspath(os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "..", ".."))
PPM = 128


def stinger():
    """The Stinger (pistol): a tan frame under a black slide."""
    m = Gun("stinger")
    m.part("Bolt", (0, 0.012, 0.0))                                                             # the slide (racked in first person)
    m.at((0, 0.012, 0)).extrude(chamfer(0.032, 0.035, 0.0065, 0.0), "z", -0.095, 0.095, "black", bevel=0.0035)
    m.at().box((0, 0.0262, -0.03), (0.019, 0.0085, 0.030), "slide")                             # the barrel in the ejection port
    m.paint("ribs", "x", 0.055, 0.088, -0.004, 0.026, "Bolt")
    m.paint("ribs", "x", -0.086, -0.064, -0.004, 0.018, "Bolt")
    m.paint("slide", "+x", -0.046, -0.016, 0.014, 0.026, "Bolt")
    m.part("Body")
    m.notch(0.085, 0.0295, 0.0355, "black", width=0.028, gap=0.008, dots=True)
    m.post(-0.085, 0.0295, 0.0355, "black", guard=None, width=0.006, base_w=0.008)
    m.tube(0, 0.012, -0.099, -0.090, 0.0085, "slide", sides=8)
    m.tube(0, 0.012, -0.0995, -0.099, 0.0048, "hole", sides=6)
    m.at((0, -0.017, 0)).extrude(chamfer(0.030, 0.025, 0.0, 0.005), "z", -0.095, 0.076, "tan", bevel=0.0035)
    m.at()
    m.side([(0.070, -0.029), (0.090, -0.013), (0.090, -0.0055), (0.070, -0.0055)], 0.0125, "tan", bevel=0)      # beavertail
    m.box((0, -0.0325, -0.066), (0.022, 0.008, 0.042), "tan")                                   # accessory rail
    m.paint("slot", "x", -0.070, -0.062, -0.038, -0.030)
    m.grip(-0.075, 0.06, 0.030, 0.045, 0.107, -16, "tan", cut=0.007)
    m.at((0, -0.077, 0.0605), pitch=-16).box((0, 0, 0), (0.0325, 0.072, 0.029), "tan_grip", b=0.0035, along=(0, 1, 0), axis="x")
    m.at()
    m.guard(-0.044, 0.036, -0.028, -0.0465, "tan", w=0.012)
    m.trigger(-0.004, -0.028, 0.016, "black")
    m.box((-0.0155, -0.0085, 0.008), (0.0035, 0.006, 0.030), "black")                           # slide stop
    m.rivet(0.032, -0.014)
    m.rivet(-0.036, -0.014)
    m.part("Mag", (0, -0.12, 0.072))
    m.at((0, -0.1255, 0.0745), pitch=-16).box((0, 0, 0), (0.033, 0.010, 0.051), "black", b=0.0035)
    m.at()
    m.mark("Muzzle", (0, 0.012, -0.1))
    m.mark("Grip", (0, -0.06, 0.055))
    m.mark("Sight", (0, 0.0355, 0))
    m.mark("Optic", (0, 0.0295, 0.03))
    return m


def viper():
    """The Viper (heavy pistol): a steel slide on a black frame, red-brown grips, a compensator out front."""
    m = Gun("viper")
    m.part("Bolt", (0, 0.014, 0.0))
    m.at((0, 0.014, 0)).extrude(chamfer(0.036, 0.040, 0.0075, 0.0), "z", -0.1075, 0.1075, "slide", bevel=0.0035)
    m.at().box((0, 0.0302, -0.035), (0.021, 0.0092, 0.034), "black")
    m.paint("ribs", "x", 0.062, 0.100, -0.003, 0.028, "Bolt")
    m.paint("black", "+x", -0.052, -0.018, 0.016, 0.030, "Bolt")
    m.paint("line", "x", -0.104, 0.054, 0.004, 0.011, "Bolt")
    m.part("Body")
    m.notch(0.095, 0.034, 0.0415, "black", width=0.03, gap=0.009, dots=True)
    m.post(-0.095, 0.034, 0.0415, "black", guard=None, width=0.006, base_w=0.009)
    m.at((0, 0.012, 0)).extrude(chamfer(0.040, 0.040, 0.008, 0.005), "z", -0.1385, -0.1085, "black", bevel=0.0035)     # compensator
    m.at().tube(0, 0.012, -0.139, -0.1385, 0.0065, "hole", sides=6)
    m.paint("slot", "+y", -0.008, 0.008, -0.133, -0.126)
    m.paint("slot", "+y", -0.008, 0.008, -0.118, -0.111)
    m.paint("slot", "x", -0.133, -0.126, 0.004, 0.020)
    m.at((0, -0.018, 0)).extrude(chamfer(0.034, 0.028, 0.0, 0.005), "z", -0.105, 0.085, "black", bevel=0.0035)
    m.at()
    m.side([(0.078, -0.031), (0.101, -0.014), (0.101, -0.0065), (0.078, -0.0065)], 0.0135, "black", bevel=0)
    m.box((0, -0.0345, -0.070), (0.024, 0.008, 0.052), "black")
    for z in (-0.086, -0.070, -0.054):
        m.paint("slot", "x", z, z + 0.007, -0.040, -0.031)
    m.grip(-0.082, 0.065, 0.028, 0.052, 0.119, -14, "black", cut=0.006)
    m.at((0, -0.084, 0.0655), pitch=-14).box((0, 0, 0), (0.037, 0.082, 0.038), "wood_red", b=0.0045, along=(0, 1, 0), axis="x")
    m.at()
    for sx in (-1, 1):                                                                          # grip screws
        m.tube(0.066, -0.084, sx * 0.0180, sx * 0.0196, 0.004, "slide", sides=6, axis="x")
    m.guard(-0.050, 0.040, -0.031, -0.0505, "black", w=0.012)
    m.trigger(-0.004, -0.031, 0.018)
    m.box((-0.0175, -0.0085, 0.010), (0.0035, 0.006, 0.034), "slide")
    m.side([(0.100, 0.006), (0.112, 0.006), (0.120, 0.031), (0.112, 0.034), (0.104, 0.022)], 0.006, "slide", bevel=0)      # hammer
    m.part("Mag", (0, -0.135, 0.08))
    m.at((0, -0.1405, 0.0825), pitch=-14).box((0, 0, 0), (0.037, 0.011, 0.056), "slide", b=0.0035)
    m.at()
    m.mark("Muzzle", (0, 0.012, -0.14))
    m.mark("Grip", (0, -0.065, 0.06))
    m.mark("Sight", (0, 0.0415, 0))
    m.mark("Optic", (0, 0.034, 0.035))
    return m


def jolt():
    """The Jolt (Volt's heavy revolver): a low barrel under a tall slotted rib, his yellow in the slots. "Bolt" is the cylinder."""
    m = Gun("jolt")
    m.part("Bolt", (0, 0.006, 0.02))
    m.tube(0, 0.006, -0.012, 0.055, 0.033, "slide", sides=8, bevel=0.004)
    for x, y in ((0.0302, 0.006), (-0.0302, 0.006), (0, 0.0362), (0.0214, -0.0154), (-0.0214, -0.0154)):   # flutes
        r = {0.0302: 0, -0.0302: 0, 0: 90, 0.0214: -45, -0.0214: 45}[x]
        m.at((x, y, 0.006), roll=r).box((0, 0, 0), (0.0025, 0.011, 0.036), "black", b=0)
    m.at()
    m.part("Body")
    m.at((0, 0.01, 0)).extrude(chamfer(0.030, 0.075, 0.006, 0.006), "z", -0.020, 0.090, "black", bevel=0.0035)
    m.at()
    m.side([(0.085, 0.047), (0.115, 0.015), (0.115, -0.030), (0.085, -0.030)], 0.015, "black")
    m.at((0, 0.042, 0)).extrude(chamfer(0.022, 0.020, 0.005, 0.0), "z", -0.180, 0.060, "black", bevel=0.0035)          # the rib
    m.at()
    m.box((0, 0.018, -0.12), (0.012, 0.032, 0.12), "grey")
    for z in (-0.075, -0.107, -0.139):
        m.box((0, 0.0255, z), (0.0145, 0.012, 0.018), "volt")
    m.tube(0, -0.012, -0.185, -0.012, 0.018, "grey", sides=8, bevel=0.0035)
    m.tube(0, -0.012, -0.1875, -0.185, 0.0085, "hole", sides=6)
    m.paint("line", "+y", -0.004, 0.004, -0.150, 0.045)
    m.paint("light", "x", -0.176, 0.052, 0.040, 0.047)
    m.notch(0.06, 0.052, 0.06, "black", width=0.028, gap=0.009, dots=True)
    m.post(-0.165, 0.05, 0.06, "black", guard=None, width=0.006, base_w=0.009)
    m.side([(0.094, 0.024), (0.110, 0.018), (0.122, 0.044), (0.114, 0.049), (0.106, 0.040)], 0.006, "slide", bevel=0)      # hammer
    m.grip(-0.082, 0.095, 0.034, 0.048, 0.115, -20, "stipple", foot="volt", cut=0.009)
    m.guard(-0.018, 0.070, -0.026, -0.0535, "black", w=0.012)
    m.trigger(0.026, -0.027, 0.020)
    m.box((-0.0165, 0.010, 0.074), (0.004, 0.014, 0.018), "slide")                              # cylinder latch
    for z, y in ((0.080, 0.032), (0.080, -0.016), (-0.012, -0.018)):
        m.rivet(z, y)
    m.mark("Muzzle", (0, -0.012, -0.19))
    m.mark("Grip", (0, -0.065, 0.089))
    m.mark("Sight", (0, 0.06, 0))
    m.mark("Optic", (0, 0.052, 0.0))
    return m


def wasp():
    """The Wasp (SMG): a slim black roller-delay gun with steel stock struts."""
    m = Gun("wasp")
    m.extrude(chamfer(0.054, 0.068, 0.013, 0.008), "z", -0.15, 0.15, "black", bevel=0.004)      # receiver
    m.at((0, 0.041, 0)).extrude(chamfer(0.030, 0.018, 0.006, 0.0), "z", -0.13, 0.13, "black", bevel=0.0035)
    m.at().tube(0, 0.033, -0.180, -0.125, 0.0125, "black", sides=8)                             # the cocking tube runs on to the front sight
    m.at((0, 0.058, 0.13)).extrude(chamfer(0.030, 0.018, 0.005, 0.0), "z", -0.015, 0.015, "black", bevel=0.0035)
    m.at()
    m.part("Irons").box((0, 0.069, 0.13), (0.012, 0.006, 0.012), "black")
    m.ring(0, 0.08, 0.13, 0.0075, 0.003, 0.01, "black")
    m.part("Body")
    m.side([(-0.182, 0.008), (-0.158, 0.008), (-0.162, 0.058), (-0.178, 0.058)], 0.008, "black")
    m.post(-0.17, 0.058, 0.08, "black", guard="hood")
    guard = [(-0.021, -0.037), (0.021, -0.037), (0.028, -0.026), (0.0285, -0.004), (0.024, 0.013), (-0.024, 0.013), (-0.0285, -0.004), (-0.028, -0.026)]
    m.extrude(guard, "z", -0.240, -0.120, "stipple", bevel=0.005)                               # slim handguard, ribbed
    for z in (-0.226, -0.210, -0.194, -0.178, -0.162, -0.146):
        m.paint("slot", "x", z, z + 0.007, -0.024, -0.006)
    m.at((0, -0.012, 0)).extrude(chamfer(0.044, 0.040, 0.008), "z", -0.251, -0.239, "black", bevel=0.0035)
    m.at()
    m.tube(0, 0.008, -0.300, -0.250, 0.009, "black", sides=8)
    m.tube(0, 0.008, -0.3055, -0.300, 0.005, "hole", sides=6)
    m.tube(0, 0.008, -0.275, -0.270, 0.0125, "grey", sides=6)
    m.tube(0, 0.008, -0.290, -0.285, 0.0125, "grey", sides=6)
    m.part("Bolt", (0.033, 0.03, -0.11))
    m.box((0.033, 0.030, -0.11), (0.014, 0.011, 0.040), "steel", b=0.0035)                      # cocking handle
    m.part("Body")
    m.grip(-0.075, 0.09, 0.034, 0.046, 0.092, -12, "stipple", foot="black")
    m.at((0, -0.040, 0.06)).extrude(chamfer(0.040, 0.030, 0.0, 0.007), "z", -0.045, 0.045, "black", bevel=0.0035)
    m.at()
    m.guard(0.012, 0.075, -0.034, -0.0615, "black", w=0.012)
    m.trigger(0.040, -0.036, 0.018)
    m.paint("slot", "+x", -0.070, -0.016, 0.006, 0.021)                                         # ejection port and the bolt in it
    m.paint("slide", "+x", -0.055, -0.024, 0.006, 0.014)
    m.paint("panel", "x", 0.030, 0.110, -0.012, 0.006)
    m.paint("light", "x", -0.140, -0.080, -0.010, -0.002)
    for z, y in ((0.125, 0.014), (0.125, -0.018), (0.012, -0.018), (-0.135, 0.014)):
        m.rivet(z, y)
    m.box((-0.0215, -0.030, 0.074), (0.004, 0.008, 0.022), "slide")                             # selector (left)
    for x in (-0.022, 0.022):
        m.box((x, 0.0, 0.235), (0.008, 0.012, 0.172), "steel")                                  # stock struts
    m.at((0, 0, 0.153)).extrude(chamfer(0.056, 0.060, 0.012), "z", -0.006, 0.006, "black", bevel=0.0035)
    m.at((0, -0.010, 0.32)).extrude(chamfer(0.056, 0.074, 0.010), "z", -0.008, 0.008, "stipple", bevel=0.0035, cap="black")
    m.at()
    m.part("Mag", (0, -0.034, -0.06))
    m.curved((-0.034, -0.06), 0.026, 0.040, 0.055, (4, 9, 14), "black", foot="grey")
    m.mark("Optic", (0, 0.05, 0.02))
    m.mark("Fore", (0, -0.048, -0.17))
    m.mark("Muzzle", (0, 0.008, -0.31))
    m.mark("Grip", (0, -0.06, 0.08))
    m.mark("Sight", (0, 0.08, 0))
    return m


def hornet():
    """The Hornet (heavier SMG): tan and square, a straight mag, a long shrouded barrel, a wire stock."""
    m = Gun("hornet")
    m.extrude(chamfer(0.058, 0.074, 0.007, 0.009), "z", -0.135, 0.135, "tan", bevel=0.004)
    m.rail(-0.150, 0.150, 0.044)
    m.part("Irons").box((0, 0.062, 0.125), (0.028, 0.026, 0.020), "black", b=0.0035)
    m.ring(0, 0.08, 0.125, 0.0065, 0.003, 0.01, "black")
    m.box((0, 0.053, -0.2), (0.014, 0.038, 0.016), "black")
    m.part("Body").post(-0.2, 0.06, 0.08, "black", guard="ears")
    m.at((0, 0.004, 0)).extrude(chamfer(0.062, 0.064, 0.010), "z", -0.270, -0.130, "black", bevel=0.004)       # square barrel shroud
    m.at()
    for z in (-0.254, -0.226, -0.198, -0.170):
        m.paint("slot", "x", z, z + 0.016, -0.006, 0.012)
    m.tube(0, 0.004, -0.285, -0.265, 0.0145, "grey", sides=6)
    m.tube(0, 0.004, -0.314, -0.285, 0.0115, "black", sides=8)
    m.tube(0, 0.004, -0.3145, -0.314, 0.006, "hole", sides=6)
    m.grip(-0.080, 0.075, 0.036, 0.046, 0.094, -14, "stipple", foot="black")
    m.side([(0.020, -0.034), (0.100, -0.034), (0.094, -0.046), (0.020, -0.046)], 0.018, "tan", bevel=0)
    m.guard(-0.012, 0.062, -0.036, -0.0565, "tan", w=0.012)
    m.trigger(0.022, -0.037, 0.016, "black")
    m.part("Bolt", (-0.034, 0.028, -0.09))
    m.box((-0.034, 0.028, -0.09), (0.014, 0.014, 0.030), "black", b=0.0035)                     # side cocking handle (left)
    m.part("Body")
    m.paint("slot", "-x", -0.110, -0.010, 0.022, 0.030)                                         # its track
    m.paint("slot", "+x", -0.060, -0.004, 0.004, 0.022)                                         # ejection port and the bolt
    m.paint("slide", "+x", -0.046, -0.010, 0.004, 0.014)
    m.paint("line", "x", -0.130, 0.130, -0.016, -0.009)
    m.paint("panel", "x", 0.038, 0.110, 0.004, 0.020)
    for z, y in ((0.120, 0.026), (0.120, -0.024), (0.020, -0.024), (-0.122, -0.024)):
        m.rivet(z, y)
    m.box((-0.0295, -0.004, 0.058), (0.004, 0.007, 0.024), "black")                             # selector
    m.at((0, 0, 0.137)).extrude(chamfer(0.056, 0.052, 0.008), "z", -0.005, 0.006, "black", bevel=0.0035)
    m.at()
    for x in (-0.024, 0.024):
        m.box((x, -0.006, 0.226), (0.007, 0.010, 0.178), "steel")                               # wire stock
    m.box((0, -0.016, 0.26), (0.050, 0.006, 0.006), "steel")
    m.at((0, -0.018, 0.318)).extrude(chamfer(0.054, 0.072, 0.009), "z", -0.007, 0.006, "black", bevel=0.0035)
    m.at()
    m.part("Mag", (0, -0.037, -0.07))
    m.curved((-0.037, -0.07), 0.030, 0.038, 0.144, (0,), "black", foot="tan")
    m.part("Body")
    m.at((0, -0.041, -0.07)).extrude(chamfer(0.042, 0.052, 0.006), "y", -0.010, 0.006, "tan", along=(0, 0, 1))      # magwell
    m.at()
    m.mark("Optic", (0, 0.05, 0.02))
    m.mark("Fore", (0, -0.028, -0.2))
    m.mark("Muzzle", (0, 0.004, -0.315))
    m.mark("Grip", (0, -0.062, 0.072))
    m.mark("Sight", (0, 0.08, 0))
    return m


def bead(m, y0, y1, z, r, mat):
    m.part("Irons")
    m.box((0, (y0 + y1) / 2, z), (r * 1.7, y1 - y0, r * 1.7), mat)
    m.part("Body")


def mauler():
    """The Mauler (pump shotgun): wood and blued steel."""
    m = Gun("mauler")
    m.at((0, 0, 0)).side([(-0.080, 0.044), (-0.080, -0.044), (-0.070, -0.048), (0.120, -0.048), (0.120, 0.040), (0.108, 0.048), (-0.076, 0.048)], 0.033,
                         "gunmetal", bevel=0.004)
    m.paint("slot", "+x", -0.038, 0.040, -0.004, 0.028)                                         # ejection port and the bolt
    m.paint("slide", "+x", -0.030, 0.032, 0.004, 0.020)
    m.paint("panel", "-x", -0.050, 0.080, -0.010, 0.014)
    for z, y in ((0.100, 0.024), (0.100, -0.026), (0.012, -0.034), (-0.066, -0.034)):
        m.rivet(z, y)
    m.tube(0, 0.028, -0.580, -0.075, 0.0225, "gunmetal", sides=8, bevel=0.0035)
    m.tube(0, 0.028, -0.5805, -0.580, 0.0145, "hole", sides=8)
    m.box((0, 0.0530, -0.33), (0.012, 0.006, 0.470), "gunmetal", cap="gunmetal")                      # vent rib
    m.paint("ribs", "+y", -0.007, 0.007, -0.560, -0.100)
    bead(m, 0.056, 0.066, -0.565, 0.004, "brass")
    bead(m, 0.056, 0.061, -0.30, 0.0025, "steel")
    m.tube(0, -0.028, -0.496, -0.075, 0.0185, "gunmetal", sides=8)                                 # magazine tube, its cap
    m.tube(0, -0.028, -0.512, -0.494, 0.0215, "slide", sides=8, bevel=0.0035)
    m.box((0, 0.001, -0.478), (0.030, 0.020, 0.014), "gunmetal")                                   # the clamp between the two
    pump = [(-0.023, -0.060), (0.023, -0.060), (0.034, -0.048), (0.035, -0.026), (0.031, -0.004), (-0.031, -0.004), (-0.035, -0.026), (-0.034, -0.048)]
    m.extrude(pump, "z", -0.360, -0.180, "wood", bevel=0.006)
    for z in (-0.336, -0.312, -0.289, -0.265, -0.242, -0.218):                                  # its grooves
        m.paint("groove", "x", z, z + 0.007, -0.060, 0.0, mat="wood")
        m.paint("groove", "-y", -0.03, 0.03, z, z + 0.007, mat="wood")
    m.box((0, -0.0535, 0.045), (0.018, 0.013, 0.096), "gunmetal")
    m.guard(-0.002, 0.084, -0.050, -0.073, "gunmetal", w=0.013, back=True)
    m.trigger(0.028, -0.057, 0.014)
    m.side([(0.118, 0.043), (0.118, -0.047), (0.198, -0.080), (0.418, -0.099), (0.418, 0.030)], 0.027, "wood", bevel=0.0085)
    m.at((0, -0.035, 0.426)).extrude(chamfer(0.056, 0.132, 0.009), "z", -0.010, 0.006, "black", bevel=0.0035)
    m.at()
    m.box((0, -0.0945, 0.34), (0.010, 0.012, 0.022), "steel")                                   # sling loop
    m.mark("Optic", (0, 0.048, 0.02))
    m.mark("Grip", (0, -0.05, 0.16))
    m.mark("Muzzle", (0, 0.028, -0.59))
    m.mark("Sight", (0, 0.066, 0))
    m.mark("Fore", (0, -0.06, -0.27))
    return m


def brawler():
    """The Brawler (semi-auto shotgun): black with olive furniture, a pistol grip, shells on its left side."""
    m = Gun("brawler")
    m.side([(-0.090, 0.043), (-0.090, -0.041), (-0.082, -0.047), (0.130, -0.047), (0.130, 0.038), (0.120, 0.047), (-0.086, 0.047)], 0.032, "black",
           bevel=0.004)
    m.paint("slot", "+x", -0.048, 0.038, -0.004, 0.028)
    m.paint("slide", "+x", -0.012, 0.034, 0.004, 0.020)
    for z, y in ((0.112, 0.022), (0.112, -0.026), (0.052, -0.034), (-0.074, -0.034)):
        m.rivet(z, y)
    m.rail(-0.080, 0.080, 0.052, hh=0.010)
    m.tube(0, 0.028, -0.580, -0.085, 0.0215, "gunmetal", sides=8, bevel=0.0035)
    m.tube(0, 0.028, -0.5805, -0.580, 0.014, "hole", sides=8)
    m.at((0, 0.032, 0)).extrude(chamfer(0.054, 0.046, 0.013, 0.004), "z", -0.300, -0.092, "black", bevel=0.0035)               # vented shroud
    m.at()
    for z in (-0.288, -0.257, -0.226, -0.195, -0.164, -0.133):
        m.paint("slot", "x", z, z + 0.016, 0.024, 0.040)
        m.paint("slot", "+y", -0.008, 0.008, z, z + 0.016)
    bead(m, 0.049, 0.062, -0.565, 0.004, "brass")
    m.part("Irons").box((0, 0.058, 0.08), (0.030, 0.008, 0.020), "black", b=0)
    m.ring(0, 0.069, 0.08, 0.005, 0.004, 0.012, "black")
    m.part("Body")
    m.tube(0, -0.028, -0.508, -0.090, 0.0185, "black", sides=8)
    m.tube(0, -0.028, -0.526, -0.505, 0.0215, "slide", sides=8, bevel=0.0035)
    m.box((0, 0.001, -0.470), (0.030, 0.020, 0.014), "black")
    fore = [(-0.024, -0.062), (0.024, -0.062), (0.035, -0.050), (0.0355, -0.024), (0.032, 0.002), (-0.032, 0.002), (-0.0355, -0.024), (-0.035, -0.050)]
    m.extrude(fore, "z", -0.330, -0.130, "olive", bevel=0.006)
    for y in (-0.047, -0.031):
        m.paint("slot", "x", -0.306, -0.154, y, y + 0.007, mat="olive")
    m.part("Bolt", (0.04, 0.012, -0.03))
    m.box((0.040, 0.012, -0.03), (0.022, 0.012, 0.014), "steel", b=0.0035)
    m.part("Body")
    m.box((0, -0.0525, 0.045), (0.018, 0.013, 0.096), "black")
    m.guard(-0.002, 0.086, -0.050, -0.074, "black", w=0.013)
    m.trigger(0.028, -0.056, 0.014)
    m.grip(-0.088, 0.110, 0.036, 0.048, 0.102, -16, "olive_grip", foot="olive")
    m.side([(0.128, 0.038), (0.128, -0.043), (0.388, -0.074), (0.388, 0.029)], 0.027, "olive", bevel=0.0085)
    m.at((0, -0.022, 0.396)).extrude(chamfer(0.058, 0.108, 0.009), "z", -0.010, 0.006, "black", bevel=0.0035)
    m.at((0, 0.044, 0.3)).extrude(chamfer(0.040, 0.022, 0.007, 0.0), "z", -0.052, 0.052, "olive", bevel=0.0035)
    m.at()
    m.box((-0.0335, 0.004, 0.026), (0.004, 0.026, 0.090), "black")                              # side saddle: three red shells
    for k in range(3):
        m.tube(-0.0400, k * 0.026, -0.010, 0.027, 0.0095, "shell", sides=6, axis="y")
        m.tube(-0.0400, k * 0.026, -0.019, -0.010, 0.0098, "brass", sides=6, axis="y")
    m.mark("Optic", (0, 0.057, 0.0))
    m.mark("Grip", (0, -0.072, 0.105))
    m.mark("Muzzle", (0, 0.028, -0.585))
    m.mark("Sight", (0, 0.069, 0))
    m.mark("Fore", (0, -0.061, -0.23))
    return m


def mutt():
    """The Mutt (starter rifle): a home-made bullpup of bare, rusty sheet metal with black parts."""
    m = Gun("mutt")
    m.side([(0.100, 0.040), (0.100, -0.050), (0.200, -0.062), (0.330, -0.105), (0.330, 0.022), (0.290, 0.040)], 0.031, "worn", bevel=0.004)
    m.side([(-0.190, 0.030), (-0.170, -0.034), (0.100, -0.050), (0.100, 0.040), (-0.140, 0.040)], 0.027, "worn", bevel=0.004)
    m.at((0, -0.006, 0.1)).extrude(chamfer(0.067, 0.099, 0.004), "z", -0.008, 0.008, "park", bevel=0.0035)                    # the weld
    m.at()
    m.side([(0.326, 0.024), (0.326, -0.110), (0.350, -0.110), (0.350, 0.024)], 0.031, "black", bevel=0.005, along=(0, 1, 0))      # tyre rubber
    for y in (-0.090, -0.066, -0.043, -0.020, 0.004):
        m.paint("line", "z", 0, 0, y, y + 0.007)
        m.paint("slot", "x", 0.330, 0.350, y, y + 0.007, mat="black")
    m.box((0.0320, 0.0, 0.215), (0.004, 0.046, 0.102), "park", axis="z")                        # patches riveted on
    m.box((-0.0320, -0.020, 0.220), (0.004, 0.050, 0.122), "grey", axis="z")
    for z in (0.172, 0.258):
        for y in (-0.018, 0.018):
            m.box((0.0340, y, z), (0.005, 0.0075, 0.0075), "steel")
    for z in (0.170, 0.270):
        for y in (-0.038, -0.002):
            m.box((-0.0340, y, z), (0.005, 0.0075, 0.0075), "steel")
    for y, z in ((0.029, 0.122), (-0.042, 0.122), (0.024, 0.306), (-0.080, 0.310)):
        m.rivet(z, y)
    for z in (-0.130, -0.080, 0.080):                                                           # welds down the front half
        m.rivet(z, 0.028)
    m.paint("slot", "+x", 0.008, 0.080, 0.008, 0.028)
    m.paint("slide", "+x", 0.026, 0.070, 0.008, 0.018)
    m.paint("line", "x", -0.160, 0.090, -0.020, -0.013)
    m.at((0, -0.002, 0)).extrude(chamfer(0.046, 0.046, 0.008), "z", -0.250, -0.185, "stipple", bevel=0.0035)                   # taped front block
    m.at((0, -0.002, 0)).extrude(chamfer(0.052, 0.052, 0.008), "z", -0.209, -0.189, "black", bevel=0.0035)
    m.at((0, -0.002, 0)).extrude(chamfer(0.050, 0.050, 0.008), "z", -0.243, -0.233, "steel")                                    # hose clamp
    m.at()
    m.box((0.0285, 0.0, -0.238), (0.011, 0.015, 0.015), "steel", b=0.0035)
    m.tube(0, 0.006, -0.305, -0.245, 0.0125, "park", sides=6)
    m.tube(0, 0.006, -0.345, -0.300, 0.0190, "worn", sides=8, bevel=0.0035)                     # a tin can on the end
    m.tube(0, 0.006, -0.3455, -0.345, 0.0085, "hole", sides=6)
    m.side([(-0.160, 0.035), (-0.120, 0.035), (-0.090, 0.082), (-0.115, 0.082)], 0.009, "black", bevel=0)                      # carry handle
    m.side([(0.060, 0.035), (0.100, 0.035), (0.075, 0.082), (0.045, 0.082)], 0.009, "black", bevel=0)
    m.at((0, 0.082, 0)).extrude(chamfer(0.024, 0.015, 0.0045), "z", -0.115, 0.075, "black", bevel=0.0035)
    m.at((0, 0.082, 0)).extrude(chamfer(0.029, 0.020, 0.006), "z", -0.062, 0.002, "stipple", bevel=0.0035)                     # wrapped
    m.at()
    m.notch(0.06, 0.089, 0.106, "park", width=0.026)
    m.post(-0.1, 0.086, 0.106, "park")
    m.grip(-0.088, -0.030, 0.034, 0.044, 0.104, -14, "stipple", foot="black")
    m.side([(-0.1225, -0.032), (-0.1155, -0.032), (-0.1155, -0.1305), (-0.030, -0.1305), (-0.030, -0.1375), (-0.1225, -0.1375)], 0.006, "steel", bevel=0)
    m.trigger(-0.075, -0.040, 0.022)
    m.part("Bolt", (0.036, 0.022, -0.06))
    m.box((0.036, 0.022, -0.06), (0.026, 0.012, 0.014), "steel", b=0.0035)
    m.part("Mag", (0, -0.05, 0.16))
    m.curved((-0.050, 0.16), 0.032, 0.062, 0.05, (6, 14, 22), "black", foot="grey")
    m.box((0, -0.100, 0.1495), (0.036, 0.014, 0.068), "stipple", pitch=12)                      # a turn of tape
    m.mark("Optic", (0, 0.089, -0.02))
    m.mark("Muzzle", (0, 0.006, -0.355))
    m.mark("Grip", (0, -0.078, -0.032))
    m.mark("Fore", (0, -0.024, -0.215))
    m.mark("Sight", (0, 0.106, 0))
    return m


def reaper():
    """The Reaper (Raijin's carbine): short and black, one flat rail, a squared slotted handguard, a skeleton brace."""
    m = Gun("reaper")
    m.at((0, 0.012, 0)).extrude(chamfer(0.058, 0.056, 0.007, 0.004), "z", -0.130, 0.130, "black", bevel=0.004)                 # upper
    m.at((0, 0.012, 0)).extrude(chamfer(0.064, 0.062, 0.012), "z", -0.126, -0.094, "grey", bevel=0.0035)                       # barrel nut collar
    m.at()
    m.paint("slot", "+x", -0.062, 0.012, 0.004, 0.024)
    m.paint("grey", "+x", -0.054, 0.006, 0.008, 0.020)                                          # the port's cover
    m.box((0.031, 0.004, 0.09), (0.008, 0.016, 0.026), "black", b=0.0035)
    m.side([(-0.070, -0.008), (-0.070, -0.050), (0.120, -0.050), (0.130, -0.040), (0.130, -0.008)], 0.027, "black", bevel=0.0035)      # lower
    m.side([(-0.105, -0.012), (-0.035, -0.012), (-0.035, -0.070), (-0.110, -0.078)], 0.029, "black", bevel=0.0035)            # magwell, swept
    m.at((0, -0.079, -0.072)).extrude(chamfer(0.066, 0.080, 0.008), "y", -0.006, 0.006, "grey", along=(0, 0, 1))              # its flared mouth
    m.at()
    m.paint("panel", "x", -0.094, -0.050, -0.058, -0.028)
    m.box((0.0285, -0.020, -0.020), (0.005, 0.014, 0.022), "grey")
    m.box((-0.0285, -0.016, -0.015), (0.005, 0.026, 0.012), "grey")
    m.box((0.0295, -0.012, 0.075), (0.005, 0.009, 0.034), "grey")                               # selector
    m.box((-0.0295, -0.012, 0.075), (0.005, 0.009, 0.034), "grey")
    for z in (-0.012, 0.050, 0.108):
        m.rivet(z, -0.034)
    m.rail(-0.300, 0.130, 0.046, w=0.028, hh=0.010)
    m.at((0, 0.004, 0)).extrude(chamfer(0.063, 0.063, 0.014), "z", -0.306, -0.124, "gunmetal", bevel=0.0035)                      # handguard
    m.at((0, 0.004, 0)).extrude(chamfer(0.068, 0.067, 0.015), "z", -0.313, -0.303, "grey", bevel=0.0035)
    m.at()
    for z in (-0.290, -0.236, -0.181):
        m.paint("slot", "x", z, z + 0.039, -0.004, 0.012, mat="gunmetal")
        m.paint("slot", "-y", -0.012, 0.012, z, z + 0.039, mat="gunmetal")
    m.box((0.0325, 0.006, -0.135), (0.010, 0.024, 0.032), "black", b=0.0035)
    m.tube(0, 0.002, -0.346, -0.312, 0.0135, "grey", sides=8)
    m.tube(0, 0.002, -0.375, -0.345, 0.0195, "black", sides=8, bevel=0.0035)
    m.tube(0, 0.002, -0.3755, -0.375, 0.009, "hole", sides=6)
    m.paint("slot", "x", -0.366, -0.358, -0.008, 0.012, mat="black")
    m.part("Irons")
    m.box((0, 0.058, -0.275), (0.030, 0.014, 0.026), "black")
    m.box((0, 0.057, 0.105), (0.032, 0.012, 0.030), "black")
    m.part("Body")
    m.post(-0.275, 0.065, 0.083, "black")
    m.notch(0.1, 0.063, 0.083, "black", width=0.03)
    m.grip(-0.094, 0.087, 0.031, 0.046, 0.106, -22, "stipple", foot="black")
    m.side([(0.094, -0.036), (0.134, -0.044), (0.134, -0.053), (0.094, -0.060)], 0.017, "black", bevel=0)                      # beavertail
    m.guard(-0.004, 0.074, -0.049, -0.0655, "black", w=0.012)
    m.trigger(0.036, -0.049, 0.014)
    m.part("Bolt", (0.034, 0.012, -0.135))
    m.box((0.041, 0.012, -0.135), (0.018, 0.012, 0.014), "steel", b=0.0035)
    m.part("Body")
    m.at((0, 0.006, 0.137)).extrude(chamfer(0.050, 0.052, 0.010), "z", -0.009, 0.007, "grey", bevel=0.0035)
    m.at()
    m.tube(0, 0.008, 0.143, 0.262, 0.017, "black", sides=8)                                     # buffer tube, its collar
    m.at((0, -0.006, 0.2)).extrude(chamfer(0.036, 0.040, 0.008), "z", -0.025, 0.025, "grey", bevel=0.0035)
    m.at()
    m.box((0, -0.030, 0.225), (0.008, 0.008, 0.150), "grey")
    m.bar((0.255, 0.012), (0.300, 0.022), 0.014, 0.012, "black")
    m.bar((0.300, 0.022), (0.255, -0.060), 0.009, 0.007, "black")
    m.bar((0.240, -0.035), (0.300, -0.068), 0.009, 0.007, "black")
    m.side([(0.292, 0.031), (0.292, -0.071), (0.309, -0.071), (0.309, 0.031)], 0.026, "stipple", bevel=0.004, along=(0, 1, 0))
    m.part("Mag", (0, -0.05, -0.065))
    m.curved((-0.050, -0.065), 0.030, 0.056, 0.05, (5, 11, 17, 23), "black", foot="grey")
    m.mark("Optic", (0, 0.051, 0.0))
    m.mark("Muzzle", (0, 0.002, -0.376))
    m.mark("Grip", (0, -0.075, 0.07))
    m.mark("Sight", (0, 0.083, 0))
    m.mark("Fore", (0, -0.034, -0.2))
    return m


def bolt(m, shroud, knob_mat, x1, knob, body="slide"):
    """A bolt-action's bolt: turns up and slides back in first person. shroud: (radius, z0, z1)."""
    m.part("Bolt", (0, 0.012, 0.09))
    m.tube(0, 0.012, shroud[1], shroud[2], shroud[0], body, sides=8, bevel=0.004)
    m.box(((0.014 + x1) / 2, 0.011, 0.09), (x1 - 0.014, 0.009, 0.009), body)
    m.box((x1 + 0.002, 0.004, 0.09), (knob, knob, knob), knob_mat, b=0.0045)
    m.part("Body")


def lancer():
    """The Lancer (bolt rifle): grey steel in an olive stock."""
    m = Gun("lancer")
    m.at((0, 0.012, 0)).extrude(chamfer(0.055, 0.050, 0.013), "z", -0.150, 0.150, "grey", bevel=0.004)
    m.at()
    m.paint("slot", "+x", -0.052, 0.036, 0.008, 0.024)                                          # the port, the bolt's body in it
    m.paint("slide", "+x", -0.044, 0.030, 0.008, 0.018)
    m.paint("slot", "+x", 0.074, 0.106, 0.008, 0.016)
    m.rivet(-0.112, 0.014)
    m.rivet(0.130, 0.014, "-x")
    bolt(m, (0.0155, 0.088, 0.153), "steel", 0.054, 0.017)
    m.tube(0, 0.012, -0.260, -0.145, 0.0150, "grey", sides=8, r1=0.0185)                        # barrel, heavier at the chamber
    m.tube(0, 0.012, -0.678, -0.255, 0.0122, "grey", sides=8)
    m.tube(0, 0.012, -0.680, -0.662, 0.0145, "grey", sides=8)
    m.tube(0, 0.012, -0.6805, -0.680, 0.0065, "hole", sides=6)
    m.box((0, -0.0445, 0.030), (0.018, 0.008, 0.110), "grey")
    m.guard(-0.008, 0.064, -0.040, -0.0605, "grey", w=0.012, back=True)
    m.trigger(0.020, -0.045, 0.012)
    m.side([(-0.226, 0.022), (-0.174, 0.022), (-0.174, 0.034), (-0.196, 0.034)], 0.011, "gunmetal", bevel=0)
    m.notch(-0.19, 0.033, 0.074, "gunmetal", width=0.03, gap=0.011, base_w=0.008, floor_drop=0.01, depth=0.006)
    m.side([(-0.668, 0.022), (-0.622, 0.022), (-0.640, 0.0345), (-0.660, 0.0345)], 0.008, "gunmetal", bevel=0)
    m.post(-0.65, 0.034, 0.074, "gunmetal", guard="hood", base_w=0.01, hood=0.0075)
    # the stock: a fore-end that narrows to a black tip, a wrist, a butt with a raised comb
    m.side([(-0.372, 0.011), (-0.372, -0.026), (-0.100, -0.045), (0.050, -0.045), (0.050, 0.018), (-0.100, 0.018)], 0.030, "olive", bevel=0.007)
    m.side([(-0.402, 0.010), (-0.402, -0.022), (-0.370, -0.025), (-0.370, 0.010)], 0.027, "black", bevel=0.005)
    m.side([(0.046, 0.017), (0.046, -0.045), (0.140, -0.089), (0.418, -0.099), (0.418, 0.011), (0.200, 0.003)], 0.028, "olive", bevel=0.008)
    m.at((0, 0.021, 0.31)).extrude(chamfer(0.046, 0.028, 0.009, 0.0), "z", -0.054, 0.054, "olive", bevel=0.004)
    m.at((0, -0.047, 0.426)).extrude(chamfer(0.056, 0.120, 0.010), "z", -0.010, 0.007, "black", bevel=0.0035)
    m.at()
    for z in (-0.330, -0.290, -0.250, -0.210):                                                  # grip cuts in the fore-end, the wrist
        m.paint("line", "x", z, z + 0.024, -0.018, -0.010, mat="olive")
    m.paint("olive_grip", "x", 0.098, 0.146, -0.064, -0.024, mat="olive")
    m.paint("grooves", "x", 0.098, 0.146, -0.064, -0.024, mat="olive")
    for y, z in ((-0.040, -0.300), (-0.099, 0.370)):
        m.box((0, y, z), (0.012, 0.014, 0.028), "black")
    m.part("Mag", (0, -0.03, -0.03))
    m.at((0, -0.047, -0.03)).extrude(chamfer(0.042, 0.062, 0.006), "y", -0.007, 0.006, "black", bevel=0.0035, along=(0, 0, 1))
    m.at()
    m.mark("Grip", (0, -0.055, 0.11))
    m.mark("Fore", (0, -0.045, -0.28))
    m.mark("Muzzle", (0, 0.012, -0.68))
    m.mark("Optic", (0, 0.03, 0.0))
    m.mark("Sight", (0, 0.074, 0))
    return m


def talon():
    """The Talon (heavy sniper rifle): a black upper on a tan lower and handguard, a long rail, a muzzle brake."""
    m = Gun("talon")
    m.extrude(chamfer(0.058, 0.072, 0.010, 0.0), "z", -0.170, 0.150, "black", bevel=0.004)
    m.side([(-0.092, -0.014), (-0.092, -0.050), (-0.084, -0.056), (0.122, -0.056), (0.130, -0.046), (0.130, -0.014)], 0.0290, "tan", bevel=0.004)
    m.rail(-0.350, 0.150, 0.042)
    m.at((0, 0.002, 0)).extrude(chamfer(0.063, 0.063, 0.012), "z", -0.470, -0.166, "tan", bevel=0.004)
    m.at((0, 0.002, 0)).extrude(chamfer(0.066, 0.066, 0.013), "z", -0.478, -0.464, "black", bevel=0.0035)
    m.at()
    for z in (-0.446, -0.391, -0.336, -0.281, -0.226):
        m.paint("slot", "x", z, z + 0.032, -0.008, 0.012, mat="tan")
        m.paint("slot", "-y", -0.012, 0.012, z, z + 0.032, mat="tan")
    m.tube(0, 0.008, -0.690, -0.475, 0.0125, "gunmetal", sides=8)
    m.box((0, 0.020, -0.500), (0.022, 0.018, 0.030), "gunmetal")
    m.at((0, 0.008, 0)).extrude(chamfer(0.036, 0.034, 0.007), "z", -0.732, -0.680, "black", bevel=0.0035)                     # muzzle brake
    m.at().tube(0, 0.008, -0.7325, -0.732, 0.0075, "hole", sides=6)
    m.paint("slot", "x", -0.722, -0.713, -0.004, 0.018, mat="black")
    m.paint("slot", "x", -0.704, -0.695, -0.004, 0.018, mat="black")
    m.part("Irons").box((0, 0.062, 0.12), (0.026, 0.024, 0.020), "black", b=0)
    m.ring(0, 0.078, 0.12, 0.006, 0.003, 0.01, "black")
    m.box((0, 0.047, -0.44), (0.022, 0.030, 0.026), "black")
    m.part("Body").post(-0.44, 0.06, 0.078, "black", guard="ears", base_w=0.012)
    m.part("Bolt", (0.034, 0.02, 0.05))
    m.box((0.034, 0.020, 0.05), (0.014, 0.014, 0.034), "steel", b=0.0035)
    m.part("Body")
    m.paint("slot", "+x", -0.076, 0.012, 0.004, 0.024, mat="black")                             # ejection port and the bolt
    m.paint("slide", "+x", -0.066, 0.002, 0.004, 0.016, mat="black")
    m.paint("slot", "+x", 0.030, 0.110, 0.016, 0.024, mat="black")
    m.paint("panel", "x", -0.082, -0.038, -0.046, -0.026, mat="tan")
    for z, y in ((0.112, -0.024), (0.052, -0.040), (0.000, -0.024), (-0.022, -0.040)):
        m.rivet(z, y)
    m.box((-0.0295, -0.026, 0.075), (0.005, 0.008, 0.030), "black")
    m.box((0.0295, -0.026, 0.075), (0.005, 0.008, 0.030), "black")
    m.guard(0.014, 0.088, -0.055, -0.0745, "black", w=0.012)
    m.trigger(0.050, -0.055, 0.014)
    m.grip(-0.106, 0.099, 0.036, 0.046, 0.108, -16, "stipple", foot="black")
    m.tube(0, -0.004, 0.146, 0.262, 0.019, "black", sides=8)                                    # buffer tube
    m.side([(0.240, 0.034), (0.240, -0.030), (0.262, -0.074), (0.418, -0.094), (0.418, 0.034)], 0.026, "tan", bevel=0.007)
    m.paint("slot", "x", 0.290, 0.392, -0.050, -0.034, mat="tan")
    m.paint("line", "x", 0.250, 0.410, 0.012, 0.020, mat="tan")
    m.at((0, 0.044, 0.33)).extrude(chamfer(0.044, 0.022, 0.008, 0.0), "z", -0.048, 0.048, "black", bevel=0.0035)
    m.at((0, -0.030, 0.426)).extrude(chamfer(0.052, 0.132, 0.009), "z", -0.010, 0.006, "stipple", bevel=0.0035, cap="black")
    m.at()
    m.part("Mag", (0, -0.055, -0.06))
    m.curved((-0.055, -0.060), 0.032, 0.060, 0.088, (6,), "black", foot="grey")
    m.mark("Optic", (0, 0.048, -0.02))
    m.mark("Grip", (0, -0.095, 0.095))
    m.mark("Fore", (0, -0.029, -0.33))
    m.mark("Muzzle", (0, 0.008, -0.735))
    m.mark("Sight", (0, 0.078, 0))
    return m


def arclight():
    """The Arclight (Volt's bolt rifle): a black chassis with electric-yellow trim, a fluted heavy barrel, a big brake."""
    m = Gun("arclight")
    m.at((0, 0.012, 0)).extrude(chamfer(0.055, 0.054, 0.010), "z", -0.150, 0.152, "black", bevel=0.004)
    m.at()
    m.paint("slot", "+x", -0.056, 0.040, 0.004, 0.024, mat="black")
    m.paint("slide", "+x", -0.048, 0.034, 0.008, 0.020, mat="black")
    m.rivet(-0.092, 0.008)
    m.rivet(0.130, 0.008)
    m.rail(-0.290, 0.170, 0.044)
    bolt(m, (0.0165, 0.088, 0.155), "volt", 0.056, 0.019)
    m.at((0, -0.012, 0)).extrude(chamfer(0.067, 0.067, 0.013), "z", -0.400, -0.044, "grey", bevel=0.004)                      # handguard
    m.at((0, -0.012, 0)).extrude(chamfer(0.070, 0.070, 0.014), "z", -0.412, -0.398, "volt", bevel=0.0035)                      # its yellow band
    m.at()
    for z in (-0.376, -0.313, -0.251, -0.188, -0.126):
        m.paint("slot", "x", z, z + 0.036, -0.024, 0.000, mat="grey")
        m.paint("slot", "-y", -0.012, 0.012, z, z + 0.036, mat="grey")
    m.tube(0, 0.012, -0.750, -0.405, 0.0165, "gunmetal", sides=8)
    m.paint("slot", "x", -0.735, -0.430, 0.008, 0.016, mat="gunmetal")                             # flutes
    m.paint("slot", "+y", -0.004, 0.004, -0.735, -0.430, mat="gunmetal")
    m.at((0, 0.012, 0)).extrude(chamfer(0.046, 0.044, 0.009), "z", -0.815, -0.745, "black", bevel=0.004)                      # muzzle brake
    m.at().tube(0, 0.012, -0.8155, -0.815, 0.0085, "hole", sides=6)
    for z in (-0.806, -0.785, -0.764):
        m.paint("volt", "x", z, z + 0.008, 0.000, 0.024, mat="black")
    m.part("Irons").box((0, 0.062, 0.12), (0.026, 0.024, 0.020), "black", b=0)
    m.ring(0, 0.078, 0.12, 0.006, 0.003, 0.01, "black")
    m.box((0, 0.047, -0.36), (0.022, 0.052, 0.026), "black")
    m.part("Body").post(-0.36, 0.062, 0.078, "black", guard="ears", base_w=0.012)
    m.side([(-0.048, -0.010), (-0.048, -0.046), (0.130, -0.046), (0.156, -0.034), (0.156, -0.010)], 0.028, "black", bevel=0.0035)
    m.guard(-0.006, 0.076, -0.045, -0.062, "black", w=0.012)
    m.trigger(0.030, -0.045, 0.013)
    m.grip(-0.085, 0.100, 0.038, 0.048, 0.104, -14, "stipple", foot="black")
    # the thumbhole stock: a top bar, a wrist behind the hole, a deep butt
    m.side([(0.148, 0.030), (0.148, -0.030), (0.262, -0.108), (0.426, -0.108), (0.426, 0.034)], 0.028, "black", bevel=0.007)
    m.paint("slot", "x", 0.208, 0.262, -0.062, -0.024, mat="black")
    m.paint("volt", "x", 0.300, 0.408, -0.092, -0.086, mat="black")
    m.at((0, 0.047, 0.34)).extrude(chamfer(0.048, 0.026, 0.009, 0.0), "z", -0.056, 0.056, "volt", bevel=0.004)
    m.at((0, -0.035, 0.435)).extrude(chamfer(0.058, 0.142, 0.010), "z", -0.012, 0.007, "stipple", bevel=0.0035, cap="black")
    m.at()
    for x in (-0.013, 0.013):
        m.box((x, -0.068, -0.300), (0.009, 0.009, 0.210), "grey")                               # folded bipod legs
        m.box((x, -0.068, -0.198), (0.012, 0.012, 0.016), "black")
    m.box((0, -0.056, -0.386), (0.040, 0.026, 0.022), "black", b=0.0035)
    m.part("Mag", (0, -0.03, -0.03))
    m.curved((-0.030, -0.030), 0.036, 0.058, 0.086, (0,), "black", foot="volt")
    m.mark("Grip", (0, -0.07, 0.1))
    m.mark("Fore", (0, -0.046, -0.28))
    m.mark("Muzzle", (0, 0.012, -0.82))
    m.mark("Optic", (0, 0.05, -0.02))
    m.mark("Sight", (0, 0.078, 0))
    return m


GUNS = [stinger, viper, jolt, wasp, hornet, mauler, brawler, mutt, reaper, lancer, talon, arclight]


def main():
    for build in GUNS:
        name = build.__name__
        if len(sys.argv) > 1 and name not in sys.argv[1:]:
            continue
        detail(chamfer=.0032, bevel=.0032, sides=8)
        m = build()
        img, fin, uvs = bake(m, GUN, PPM, reach=0.035, decals=details(m), rays=64, cull=0.05)
        print(name, write(os.path.join(ROOT, "assets", "models", "guns", name + ".glb"), m, img, fin, uvs, "gun_" + name))


if __name__ == "__main__":
    main()
