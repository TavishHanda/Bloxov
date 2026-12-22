"""What the raid's own versions of the inventory items share (make_gear_pile.py, make_ground_items.py): the shapes of
item_kit.py with far fewer sides, colours light enough for the ground, and every colour in the vertex colours over one
white speckled texture, so a thing is one draw call. Call use(module) on make_items.py / make_item_guns.py first.
"""

import bpy
import item_kit as k


def lighter(colour, by=1.55, grey=0.15):
    """The pictures' colours are too dark, and once lighter too strong, on the ground in a raid."""
    c = [int(colour[i:i + 2], 16) * by + 8 for i in (0, 2, 4)]
    return "".join("%02x" % min(235, round(v + (sum(c) / 3 - v) * grey)) for v in c)


def lighten():
    """Every colour lighter, for a gear pile's jumble."""
    k.C.update({name: lighter(c, 1.0 if name == "inside" else 1.15 if "purple" in name else 1.55) for name, c in k.C.items()}, speckle="ffffff")
    k.CAMO.update({name: [lighter(c, 1.2 if name == "raijin" else 1.55) for c in shades] for name, shades in k.CAMO.items()})


# --- Fewer triangles than the pictures need --------------------------------------------------------------------------

def light_block(x, y, z, w, h, d, col, c=0.5, rot=(0, 0, 0), t=(1, 1), seg=1, cut=3.2):
    return k.block(x, y, z, w, h, d, col, c if min(w, h, d) >= 1.8 else 0, rot, t, 1, 99)


def light_lathe(x, y, z, prof, col, rot=(0, 0, 0), n=20, sz=1):
    if len(prof) > 6:   # a helmet's dome
        prof = [prof[0]] + prof[2::2]
    return k.lathe(x, y, z, prof, col, rot, min(n, 12 if prof[0][0] > 3 else 6), sz)


def light_disc(x, y, z, r, h, col, rot=(0, 0, 0), c=0.4, n=20, r2=None):
    r2 = r if r2 is None else r2
    return light_lathe(x, y, z, [(r, -h / 2), (r2, h / 2)], col, rot, n)


def light_ring(x, y, z, R, r, col, rot=(90, 0, 0), n=24, m=8, sy=1):
    return k.ring(x, y, z, R, r, col, rot, 8, 4, sy)


def light_stitch(x, y, z, w, col, vert=False, n=7):
    return light_block(x, y, z, w, 0.35, 0.3, col, 0)


def use(module):
    """Swaps the shapes `module` builds with for the light ones."""
    module.block, module.lathe, module.disc, module.ring = light_block, light_lathe, light_disc, light_ring
    if hasattr(module, "stitch"):
        module.stitch = light_stitch


def colour_in():
    """Every plain part's colour goes into its vertex colours over one white speckled texture; only the camouflage keeps a
    texture of its own: a pile is a few draw calls, not twenty."""
    for o in k.parts:
        own = o.get("colours")
        names = [m.name for m in o.data.materials]
        if own is None and names[0] in k.CAMO:
            o.data.materials[0].use_backface_culling = True
            continue
        layer = o.data.color_attributes["Col"].data
        for p in o.data.polygons:
            i = p.material_index
            col = own[i * 3:i * 3 + 3] if own is not None else k.rgb(k.C[names[0]])
            for li in p.loop_indices:
                shade = layer[li].color_srgb[0]
                layer[li].color_srgb = (*(q * shade for q in col), 1)
            p.material_index = 0
        o.data.materials.clear()
        o.data.materials.append(k.mat("speckle"))
        o.data.materials[0].use_backface_culling = True


def join(obs, name):
    bpy.ops.object.select_all(action="DESELECT")
    for o in obs:
        while len(o.data.uv_layers) > 1:
            o.data.uv_layers.remove(o.data.uv_layers[-1])
        if o.data.uv_layers:
            o.data.uv_layers[0].name = "UVMap"
        o.select_set(True)
    bpy.context.view_layer.objects.active = obs[0]
    bpy.ops.object.join()
    obs[0].name = obs[0].data.name = name
    return obs[0]
