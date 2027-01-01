"""All rigged characters: villager (male/female), farmer, woodcutter, miner, builder,
soldier, spearman, archer, knight. One shared 16-bone rig and clip set (aoh_rig.py).

Output: assets/models_pilot/<name>.glb. Weapons and armour are part of the mesh and
bound to the bones, so they follow the animation without any game-side attachment.
"""
import math
import os
import sys

sys.path.insert(0, os.path.dirname(__file__))
from aoh_common import *  # noqa: E402,F403
from aoh_rig import add_clips, create_rig  # noqa: E402

N = 14
H = math.pi / N
ELL = (1.0, 0.7)

# name -> look. Colour names come from the palette in aoh_common.py.
SPECS = {
    "villager_male": dict(skin="skin", hair="hair", style="short", tunic="tunic", sleeve="sleeve", trousers="trousers", boots="boots"),
    "villager_female": dict(skin="skin_light", hair="hair_blond", style="long", female=True, tunic="dress_blue", sleeve="cream",
                            trousers="dress_blue", boots="leather_dark", extras=["apron"], head="kerchief"),
    "farmer": dict(skin="skin_dark", hair="hair_black", style="short", tunic="cream", sleeve="cream", trousers="cloth_brown",
                   boots="leather", head="straw_hat", extras=["vest"]),
    "woodcutter": dict(skin="skin", hair="hair_red", style="short", tunic="cloth_green", sleeve="cloth_brown", trousers="cloth_brown",
                       boots="leather_dark", head="cap", extras=["vest_leather", "tool_belt"]),
    "miner": dict(skin="skin_light", hair="hair_grey", style="short", tunic="cloth_grey", sleeve="cloth_grey", trousers="coal",
                  boots="leather_dark", head="miner_helmet", extras=["tool_belt"]),
    "builder": dict(skin="skin", hair="hair_blond", style="short", tunic="dress_ochre", sleeve="cloth_brown", trousers="cloth_brown",
                    boots="leather", head="cap", extras=["apron_leather", "tool_belt"]),
    # Women of the same trades: the female body with each trade's clothes, gear and headwear.
    "farmer_f": dict(skin="skin", hair="hair_black", style="long", female=True, tunic="cream", sleeve="cream", trousers="cloth_brown",
                     boots="leather", head="straw_hat", extras=["apron"]),
    "woodcutter_f": dict(skin="skin_light", hair="hair_red", style="long", female=True, tunic="cloth_green", sleeve="cloth_brown",
                         trousers="cloth_brown", boots="leather_dark", head="cap", extras=["vest_leather", "tool_belt"]),
    "miner_f": dict(skin="skin", hair="hair_grey", style="long", female=True, tunic="cloth_grey", sleeve="cloth_grey", trousers="coal",
                    boots="leather_dark", head="miner_helmet", extras=["tool_belt"]),
    "builder_f": dict(skin="skin_dark", hair="hair_blond", style="long", female=True, tunic="dress_ochre", sleeve="cloth_brown",
                      trousers="cloth_brown", boots="leather", head="cap", extras=["apron_leather", "tool_belt"]),
    "soldier": dict(skin="skin", hair="hair", style="none", tunic="cloth_red", sleeve="cloth_red", trousers="cloth_brown",
                    boots="leather_dark", head="helmet", extras=["mail", "tabard", "spear", "shield"]),
    "spearman": dict(skin="skin_dark", hair="hair", style="none", tunic="cloth_blue", sleeve="cloth_blue", trousers="cloth_grey",
                     boots="leather_dark", head="helmet_open", extras=["spear", "shield", "mail_light"]),
    "archer": dict(skin="skin", hair="hair", style="none", tunic="cloth_green", sleeve="cloth_green",
                   trousers="cloth_brown", boots="leather_dark", head="hood", extras=["bow", "quiver"]),
    "knight": dict(skin="skin", hair="hair", style="none", tunic="banner_blue", sleeve="steel", trousers="steel_dark",
                   boots="steel_dark", head="great_helm", extras=["plate", "tabard_blue", "sword", "shield_kite", "cape"]),
}


def torso_radius(z, female=False):
    """Approximate half-width of the torso at height z (x radius), for cloth panels that hug the body."""
    pts = ([(0.5, 0.27), (1.06, 0.185), (1.26, 0.17), (1.52, 0.195)] if female
           else [(0.78, 0.215), (1.08, 0.175), (1.26, 0.18), (1.52, 0.205)])
    if z <= pts[0][0]:
        return pts[0][1]
    for (z0, r0), (z1, r1) in zip(pts[:-1], pts[1:]):
        if z <= z1:
            return r0 + (r1 - r0) * (z - z0) / (z1 - z0)
    return pts[-1][1]


def wrap_panel(b, z0, z1, color, group, half_angle=1.0, lift=0.018, thick=0.014, back=False, female=False,
               flare=0.0, steps=6, segs=7, offset=0.0):
    """Cloth strip that follows the torso ellipse (front, or back with back=True), with an optional hem flare."""
    sign = 1.0 if back else -1.0
    outer, inner = [], []
    for i in range(steps + 1):
        z = z0 + (z1 - z0) * i / steps
        t = 1.0 - i / steps                      # 1 at the hem
        r = torso_radius(z, female) + lift + flare * t * t
        ring_o, ring_i = [], []
        for k in range(segs + 1):
            a = offset - half_angle + 2 * half_angle * k / segs
            x = math.sin(a)
            y = sign * math.cos(a) * 0.7
            ring_o.append((x * (r + thick), y * (r + thick), z))
            ring_i.append((x * r, y * r, z))
        outer.append(ring_o)
        inner.append(ring_i)
    verts = [v for rows in (outer, inner) for row in rows for v in row]
    def idx(layer, i, k):
        return layer * (steps + 1) * (segs + 1) + i * (segs + 1) + k
    faces = []
    for i in range(steps):
        for k in range(segs):
            faces.append((idx(0, i, k), idx(0, i + 1, k), idx(0, i + 1, k + 1), idx(0, i, k + 1)))
            faces.append((idx(1, i, k + 1), idx(1, i + 1, k + 1), idx(1, i + 1, k), idx(1, i, k)))
    for i in range(steps):
        faces.append((idx(0, i, 0), idx(1, i, 0), idx(1, i + 1, 0), idx(0, i + 1, 0)))
        faces.append((idx(0, i + 1, segs), idx(1, i + 1, segs), idx(1, i, segs), idx(0, i, segs)))
    for k in range(segs):
        faces.append((idx(0, 0, k), idx(0, 0, k + 1), idx(1, 0, k + 1), idx(1, 0, k)))
        faces.append((idx(0, steps, k + 1), idx(0, steps, k), idx(1, steps, k), idx(1, steps, k + 1)))
    b.smooth_next = True
    b.solid(verts, faces, color, group)
    b.smooth_next = False


def build_body(name, spec):
    b = Builder(name, profile="character")
    female = spec.get("female", False)
    extras = spec.get("extras", [])
    head = spec.get("head")
    skin, hair = spec["skin"], spec["hair"]
    tunic, sleeve, trousers, boots = spec["tunic"], spec["sleeve"], spec["trousers"], spec["boots"]
    sw = 0.9 if female else 1.0           # shoulder / chest width factor

    def ring(base, r0, r1, h, color, group, scale=ELL, sides=N, smooth=True):
        b.prism(base, r0, r1, h, sides, color, scale=scale, group=group, start=H, smooth=smooth)

    # ---- torso
    if female:
        ring((0, 0, 0.5), 0.27, 0.185, 0.56, tunic, "hips")                     # long dress skirt
        ring((0, 0, 0.49), 0.272, 0.268, 0.045, "cream", "hips")
        ring((0, 0, 1.06), 0.165, 0.17, 0.2, tunic, "spine")
        ring((0, 0, 1.26), 0.17, 0.195, 0.26, tunic, "chest")
        b.ellipsoid((0, -0.06, 1.38), (0.17, 0.12, 0.1), tunic, 3, N, group="chest", smooth=True)   # bust line
        ring((0, 0, 1.04), 0.178, 0.178, 0.04, "leather", "spine", smooth=False)
    else:
        ring((0, 0, 0.78), 0.215, 0.175, 0.3, tunic, "hips")
        ring((0, 0, 0.775), 0.22, 0.216, 0.045, sleeve, "hips")
        ring((0, 0, 1.06), 0.17, 0.175, 0.2, tunic, "spine")
        ring((0, 0, 1.26), 0.175, 0.205, 0.26, tunic, "chest")
        ring((0, 0, 1.04), 0.185, 0.185, 0.05, "belt", "spine", smooth=False)
        b.box((0, -0.13, 1.065), (0.07, 0.025, 0.06), "gold", group="spine")
    b.ellipsoid((0, 0, 1.485), (0.235 * sw, 0.14, 0.065), tunic if "plate" not in extras else "steel", 3, N, group="chest", smooth=True)
    ring((0, 0, 1.5), 0.085, 0.07, 0.05, "cream", "head", scale=(1.0, 1.0), smooth=False)
    ring((0, 0, 1.5), 0.05, 0.048, 0.1, skin, "head", scale=(1.0, 1.0))

    # ---- outfit extras on the torso
    if "apron" in extras or "apron_leather" in extras:
        col = "leather" if "apron_leather" in extras else "apron"
        if female:
            wrap_panel(b, 0.62, 1.04, col, "hips", 0.85, flare=0.025, female=True)
            wrap_panel(b, 1.04, 1.46, col, "spine", 0.5, female=True)          # bib
        else:
            wrap_panel(b, 0.62, 1.04, col, "hips", 0.9, flare=0.02)
            wrap_panel(b, 1.04, 1.46, col, "spine", 0.5)                      # bib
        for sx in (-1, 1):
            b.beam((sx * 0.07, -0.13, 1.46), (sx * 0.13, 0.0, 1.5), 0.02, 0.012, col, group="chest")   # strap over the shoulder
    if "vest" in extras or "vest_leather" in extras:
        col = "leather" if "vest_leather" in extras else "cloth_brown"
        for sx in (-1, 1):
            b.smooth_next = False
            wrap_panel(b, 1.05, 1.5, col, "chest", 0.0001 + 0.0001, lift=0.02) if False else None
        for off in (-0.72, 0.72):
            wrap_panel(b, 1.06, 1.48, col, "chest", 0.45, lift=0.02, offset=off, flare=0.012)
        wrap_panel(b, 1.06, 1.48, col, "chest", 1.1, lift=0.02, back=True)
    if "tool_belt" in extras:
        ring((0, 0, 1.0), 0.19, 0.19, 0.06, "leather_dark", "spine", smooth=False)
        b.box((0.19, -0.04, 0.95), (0.1, 0.12, 0.16), "leather", group="spine")
        b.box((-0.19, 0, 0.9), (0.04, 0.05, 0.22), "wood", group="spine")
    if "mail" in extras or "mail_light" in extras:
        ring((0, 0, 1.24), 0.185, 0.215, 0.27, "mail", "chest")
        ring((0, 0, 0.8), 0.225, 0.19, 0.26, "mail" if "mail" in extras else tunic, "hips")
    if "tabard" in extras or "tabard_blue" in extras:
        col = "banner_blue" if "tabard_blue" in extras else "cloth_red"
        wrap_panel(b, 0.6, 1.5, col, "spine", 0.62, lift=0.03, flare=0.04)
        wrap_panel(b, 0.6, 1.5, col, "spine", 0.62, lift=0.03, flare=0.04, back=True)
        b.ellipsoid((0, -0.185, 1.22), (0.045, 0.01, 0.05), "gold", 3, 6, group="spine")
    if "plate" in extras:
        ring((0, 0, 1.24), 0.19, 0.22, 0.27, "steel", "chest")
        ring((0, 0, 1.04), 0.19, 0.19, 0.07, "steel_dark", "spine", smooth=False)
        ring((0, 0, 0.78), 0.225, 0.19, 0.28, "steel_dark", "hips")
        for sx in (-1, 1):
            b.ellipsoid((sx * 0.235, 0, 1.47), (0.09, 0.11, 0.07), "steel", 3, 8, group="chest", smooth=True)
    if "cape" in extras:
        b.box((0, 0.16, 1.1), (0.4, 0.03, 0.8), "cloth_red", group="chest")
    if "quiver" in extras:
        b.box((0.09, 0.17, 1.34), (0.1, 0.1, 0.42), "leather", group="chest", rot=(0, 18, 0))
        for k in range(3):
            b.box((0.09 + k * 0.025, 0.17, 1.58), (0.012, 0.012, 0.14), "cream", group="chest", rot=(0, 18, 0))
        b.box((-0.05, 0.14, 1.28), (0.03, 0.02, 0.5), "leather_dark", group="chest", rot=(0, 0, 30))   # strap

    # ---- head
    face = skin
    b.ellipsoid((0, 0, 1.675), (0.112, 0.122, 0.128), face, 8, N, group="head", smooth=True)
    b.ellipsoid((0, -0.03, 1.605), (0.085, 0.085, 0.07), face, 4, N, group="head", smooth=True)
    if head != "great_helm":
        b.ellipsoid((0, -0.118, 1.655), (0.026, 0.03, 0.04), face, 3, 6, group="head", smooth=True)
        for sx in (-1, 1):
            b.ellipsoid((sx * 0.045, -0.105, 1.682), (0.017, 0.01, 0.011), "white", 3, 8, group="head", smooth=True)
            b.ellipsoid((sx * 0.045, -0.113, 1.682), (0.0085, 0.006, 0.009), "eye", 3, 6, group="head", smooth=True)
            b.ellipsoid((sx * 0.045, -0.106, 1.697), (0.022, 0.011, 0.007), skin, 3, 8, group="head", smooth=True)   # lid
            b.beam((sx * 0.025, -0.108, 1.714), (sx * 0.07, -0.106, 1.722 - sx * 0.0), 0.04, 0.012, hair)           # brow
            b.ellipsoid((sx * 0.118, 0.0, 1.665), (0.014, 0.028, 0.038), face, 3, 6, group="head", smooth=True)    # ear
        b.box((0, -0.108, 1.607), (0.05 if not female else 0.04, 0.012, 0.012), "dress_red" if female else "roof_red_dark", group="head")
    style = spec.get("style", "short")
    if style in ("short", "long"):
        b.ellipsoid((0, 0.016, 1.71), (0.125, 0.134, 0.115), hair, 5, N, group="head", smooth=True)
        b.ellipsoid((0, 0.07, 1.645), (0.108, 0.075, 0.115), hair, 4, N, group="head", smooth=True)
        for sx in (-1, 1):
            b.box((sx * 0.112, -0.03, 1.69), (0.024, 0.06, 0.07), hair, group="head")
    if style == "long":
        b.ellipsoid((0, 0.085, 1.48), (0.105, 0.065, 0.24), hair, 4, N, group="head", smooth=True)    # hair down the back
        for sx in (-1, 1):
            b.ellipsoid((sx * 0.105, 0.02, 1.58), (0.03, 0.05, 0.12), hair, 3, 6, group="head", smooth=True)
    # headgear
    if head == "straw_hat":
        b.prism((0, 0, 1.76), 0.29, 0.27, 0.025, 12, "straw_hat", group="head", smooth=False)
        b.ellipsoid((0, 0.0, 1.79), (0.14, 0.15, 0.09), "straw_hat", 4, N, group="head", smooth=True)
        b.prism((0, 0, 1.775), 0.145, 0.145, 0.025, N, "leather", group="head", smooth=False)
    elif head == "cap":
        b.ellipsoid((0, 0.01, 1.735), (0.13, 0.14, 0.085), "cloth_brown", 4, N, group="head", smooth=True)
        b.box((0, -0.125, 1.71), (0.17, 0.07, 0.02), "cloth_brown", group="head")
    elif head == "kerchief":
        b.ellipsoid((0, 0.015, 1.725), (0.128, 0.14, 0.095), "cream", 4, N, group="head", smooth=True)
        b.box((0, 0.1, 1.64), (0.1, 0.05, 0.1), "cream", group="head", rot=(20, 0, 0))
    elif head == "miner_helmet":
        b.ellipsoid((0, 0.0, 1.735), (0.13, 0.14, 0.095), "leather_dark", 4, N, group="head", smooth=True)
        b.prism((0, 0, 1.715), 0.145, 0.145, 0.022, N, "leather_dark", group="head", smooth=False)
        b.box((0, -0.135, 1.75), (0.05, 0.03, 0.04), "gold", group="head")
        b.box((0, -0.14, 1.75), (0.02, 0.01, 0.02), "white", group="head")
    elif head in ("helmet", "helmet_open"):
        b.ellipsoid((0, 0.0, 1.7), (0.13, 0.14, 0.118), "steel", 5, N, group="head", smooth=True)
        b.prism((0, 0, 1.675), 0.142, 0.142, 0.03, N, "steel_dark", group="head", smooth=False)
        if head == "helmet":
            b.box((0, -0.13, 1.66), (0.03, 0.02, 0.11), "steel_dark", group="head")        # nasal guard
        b.box((0, 0.0, 1.8), (0.02, 0.1, 0.04), "cloth_red", group="head")                  # crest
    elif head == "hood":
        b.ellipsoid((0, 0.04, 1.68), (0.14, 0.14, 0.15), "cloth_green", 5, N, group="head", smooth=True)
        b.ellipsoid((0, 0.03, 1.5), (0.21, 0.15, 0.075), "cloth_green", 3, N, group="chest", smooth=True)   # cowl
        b.box((0, -0.08, 1.795), (0.14, 0.1, 0.03), "cloth_green", group="head", rot=(-20, 0, 0))
    elif head == "great_helm":
        b.prism((0, 0, 1.54), 0.128, 0.122, 0.27, N, "steel", scale=(1.0, 1.05), group="head", start=H, smooth=True)
        b.ellipsoid((0, 0, 1.81), (0.122, 0.128, 0.06), "steel", 3, N, group="head", smooth=True)
        b.box((0, -0.13, 1.68), (0.17, 0.02, 0.03), "black", group="head")                  # eye slit
        b.box((0, -0.13, 1.62), (0.02, 0.02, 0.1), "steel_dark", group="head")
        for k in range(3):
            b.box((0, -0.135, 1.6 - k * 0.025), (0.06, 0.01, 0.012), "black", group="head")  # breathing holes
        b.box((0, 0.0, 1.88), (0.03, 0.2, 0.07), "cloth_red", group="head")                 # plume

    # ---- arms and legs (mirror)
    for side, sx in (("L", 1), ("R", -1)):
        ax = sx * 0.245
        ua, fa, ha = "upper_arm." + side, "forearm." + side, "hand." + side
        b.ellipsoid((ax, 0, 1.44), (0.072, 0.072, 0.075), "steel" if "plate" in extras else tunic, 3, 8, group=ua, smooth=True)
        ring((ax, 0, 1.17), 0.052, 0.066, 0.29, sleeve if sleeve != tunic or "plate" not in extras else tunic, ua, scale=(1.0, 1.0), sides=12)
        ring((ax, 0, 1.15), 0.062, 0.058, 0.05, "steel_dark" if "plate" in extras else (sleeve if female else "sleeve"), ua, scale=(1.0, 1.0), sides=12)
        b.ellipsoid((ax, 0, 1.17), (0.052, 0.052, 0.048), skin if "plate" not in extras else "steel_dark", 3, 8, group=fa, smooth=True)
        arm_col = "steel" if "plate" in extras else (skin if not ("mail" in extras) else "mail")
        ring((ax, 0, 0.92), 0.038, 0.05, 0.25, arm_col if "plate" in extras else skin, fa, scale=(1.0, 1.0), sides=12)
        if "plate" in extras or "mail" in extras:
            ring((ax, 0, 0.94), 0.046, 0.054, 0.15, "steel" if "plate" in extras else "mail", fa, scale=(1.0, 1.0), sides=12)  # vambrace / sleeve
        ring((ax, 0, 0.935), 0.048, 0.048, 0.035, "leather_dark" if "plate" not in extras else "steel_dark", fa, scale=(1.0, 1.0), sides=12)
        glove = "leather" if ("plate" in extras or "soldier" == name) else skin
        b.ellipsoid((ax, 0, 0.855), (0.036, 0.024, 0.06), glove, 3, 8, group=ha, smooth=True)             # palm
        b.ellipsoid((ax, -0.004, 0.79), (0.032, 0.02, 0.05), glove, 3, 8, group=ha, smooth=True)          # fingers
        b.ellipsoid((ax - sx * 0.032, -0.016, 0.85), (0.012, 0.016, 0.034), glove, 3, 6, group=ha, smooth=True)  # thumb
        lx = sx * 0.1
        th, sh, ft = "thigh." + side, "shin." + side, "foot." + side
        if female:
            ring((lx, 0, 0.53), 0.06, 0.07, 0.3, trousers, th, scale=(1.0, 1.0), sides=12)
        else:
            ring((lx, 0, 0.53), 0.062, 0.088, 0.43, trousers if "plate" not in extras else "steel_dark", th, scale=(1.0, 1.0), sides=12)
        b.ellipsoid((lx, 0, 0.53), (0.064, 0.064, 0.056), trousers if "plate" not in extras else "steel", 3, 8, group=sh, smooth=True)
        leg = trousers if not female else skin
        ring((lx, 0, 0.1), 0.046, 0.062, 0.43, "steel_dark" if "plate" in extras else leg, sh, scale=(1.0, 1.0), sides=12)
        ring((lx, 0, 0.1), 0.068, 0.058, 0.17, boots, sh, scale=(1.0, 1.0), sides=12)
        ring((lx, 0, 0.255), 0.072, 0.072, 0.03, "belt" if "plate" not in extras else "steel", sh, scale=(1.0, 1.0), sides=8, smooth=False)
        b.box((lx, -0.06, 0.07), (0.12, 0.27, 0.1), boots, group=ft)
        b.ellipsoid((lx, -0.175, 0.062), (0.062, 0.07, 0.055), boots, 3, 8, group=ft, smooth=True)
        b.box((lx, -0.06, 0.012), (0.125, 0.3, 0.024), "wood_dark", group=ft)

    # ---- weapons and shields, bound to the hand / forearm bones
    if "spear" in extras:
        b.box((-0.245, -0.02, 1.3), (0.03, 0.03, 2.0), "wood", group="hand.R")                           # shaft
        b.prism((-0.245, -0.02, 2.3), 0.04, 0.0, 0.26, 6, "steel", group="hand.R")                       # head
        b.prism((-0.245, -0.02, 2.28), 0.05, 0.05, 0.03, 6, "leather", group="hand.R", smooth=False)
    if "sword" in extras:
        b.box((-0.245, -0.02, 1.2), (0.05, 0.012, 0.75), "steel", group="hand.R")                        # blade
        b.prism((-0.245, -0.02, 1.575), 0.025, 0.0, 0.1, 4, "steel", group="hand.R")
        b.box((-0.245, -0.02, 0.9), (0.2, 0.035, 0.035), "gold", group="hand.R")                          # guard
        b.box((-0.245, -0.02, 0.85), (0.035, 0.035, 0.12), "leather_dark", group="hand.R")               # grip
        b.ellipsoid((-0.245, -0.02, 0.78), (0.03, 0.03, 0.03), "gold", 2, 6, group="hand.R")
    if "bow" in extras:
        # Modelled for the draw pose (arm raised ~86 degrees, bow upright, limbs curving
        # towards the archer), then turned back by that angle into the rest pose, so it
        # stands upright while shooting and is carried forward-pointing when idle.
        theta = math.radians(86.0)
        grip = (0.245, -0.01, 0.86)
        pts = []
        for k in range(-3, 4):
            dz = 0.55 * k / 3.0
            dy = 0.2 * (dz / 0.55) ** 2
            pts.append((grip[0], grip[1] + dy * math.cos(theta) - dz * math.sin(theta), grip[2] + dy * math.sin(theta) + dz * math.cos(theta)))
        for p0, p1 in zip(pts[:-1], pts[1:]):
            b.beam(p0, p1, 0.035, 0.035, "wood", group="hand.L")
        b.beam(pts[0], pts[-1], 0.008, 0.008, "cream", group="hand.L")                                   # string
    if "shield" in extras or "shield_kite" in extras:
        if "shield_kite" in extras:
            b.box((0.31, -0.1, 1.0), (0.04, 0.34, 0.5), "banner_blue", group="forearm.L")
            b.box((0.31, -0.1, 0.72), (0.04, 0.22, 0.14), "banner_blue", group="forearm.L")
            b.box((0.31, -0.1, 0.62), (0.04, 0.08, 0.1), "banner_blue", group="forearm.L")
            b.box((0.335, -0.1, 1.0), (0.015, 0.06, 0.55), "gold", group="forearm.L")
            b.box((0.335, -0.1, 1.05), (0.015, 0.3, 0.06), "gold", group="forearm.L")
        else:
            b.prism((0.3, -0.1, 1.0), 0.27, 0.27, 0.05, 12, "cloth_red" if name == "soldier" else "cloth_blue", rot=(0, 90, 0), group="forearm.L", smooth=False)
            b.prism((0.325, -0.1, 1.0), 0.07, 0.04, 0.04, 8, "steel", rot=(0, 90, 0), group="forearm.L", smooth=False)
            b.prism((0.3, -0.1, 1.0), 0.275, 0.275, 0.03, 12, "leather_dark", rot=(0, 90, 0), group="forearm.L", smooth=False)
    return b


def build(name, spec):
    reset_scene()
    png = os.path.join(OUT_DIR, "aoh_palette.png")

    mat = make_material()
    body = build_body(name, spec).finish(mat)
    body.name = name + "_body"
    arm = create_rig(body, name + "_rig")
    bpy.context.view_layer.objects.active = arm
    bpy.ops.object.mode_set(mode="POSE")
    for pb in arm.pose.bones:
        pb.rotation_mode = "XYZ"
    add_clips(arm)
    tris, verts = mesh_stats(body)
    print("STATS %s tris=%d verts=%d" % (name, tris, verts))
    export_glb([arm, body], os.path.join(OUT_DIR, name + ".glb"), animations=True)


if __name__ == "__main__":
    only = [a for a in sys.argv[1:] if a in SPECS] or list(SPECS)
    os.makedirs(OUT_DIR, exist_ok=True)
    for key in only:
        build(key, SPECS[key])
