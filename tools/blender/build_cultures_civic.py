"""More culture buildings: temple (chapel), forge (smithy, armory), workshop (bakery, fishing hut, hunting lodge),
mine (quarry, iron and gold mines) and academy (tech centre), per culture and tier.

    python3 tools/blender/build_cultures_civic.py [chinese|mongol|turkish|indian] [kind ...]

Footprints: temple/forge/workshop/mine 4 x 4 m, academy 4 x 6 m. Front faces Blender -Y.
"""
import math
import os
import sys

sys.path.insert(0, os.path.dirname(__file__))
from build_cultures import *  # noqa: E402,F403
from build_cultures import OUT  # noqa: E402


def chimney(b, x, y, z, h, colour="stone", cap="stone_dark"):
    b.box((x, y, z + h / 2), (0.55, 0.55, h), colour)
    b.box((x, y, z + h + 0.06), (0.7, 0.7, 0.12), cap)
    b.box((x, y, z + h + 0.14), (0.35, 0.35, 0.05), "black")


def anvil(b, x, y):
    b.box((x, y, 0.2), (0.3, 0.3, 0.4), "wood_dark")
    b.box((x, y, 0.46), (0.55, 0.22, 0.14), "iron")
    b.prism((x + 0.32, y, 0.44), 0.05, 0.02, 0.2, 5, "iron", rot=(0, 90, 0))


def forge_props(b, x, y):
    anvil(b, x, y)
    b.prism((x + 0.9, y + 0.2, 0.0), 0.3, 0.3, 0.3, 10, "stone_dark")          # grindstone
    b.prism((x + 0.9, y + 0.2, 0.3), 0.27, 0.27, 0.06, 10, "stone_light", rot=(90, 0, 0))
    b.prism((x - 0.8, y, 0.0), 0.2, 0.2, 0.55, 8, "wood_dark")                  # quench barrel
    b.prism((x - 0.8, y, 0.55), 0.17, 0.17, 0.02, 8, "water_blue")


def oven_props(b, x, y):
    for k in range(3):
        b.box((x, y + k * 0.16, 0.6 + k * 0.22), (1.0, 0.12, 0.05), "wood")
        for m in range(4):
            b.ellipsoid((x - 0.3 + m * 0.2, y + k * 0.16, 0.7 + k * 0.22), (0.09, 0.07, 0.05), "straw", rings=3, segs=6, smooth=True)
    b.prism((x - 0.9, y, 0.0), 0.25, 0.25, 0.4, 8, "wood_dark")
    b.ellipsoid((x - 0.9, y, 0.55), (0.25, 0.25, 0.25), "canvas", rings=4, segs=7, smooth=True)


def props(b, kind, x, y):
    forge_props(b, x, y) if kind == "forge" else oven_props(b, x, y)


# ------------------------------------------------------------------------------------------ craft buildings
def chinese_craft(kind, tier):
    b = Builder("%s_chinese_%d" % (kind, tier), seed=1001 + tier)
    W, D, H = 3.0, 2.6, 1.6 + 0.1 * tier
    plinth(b, W + 0.3, D + 0.3, 0.3, "stone", steps=1)
    b.box((0, 0, 0.3 + H / 2), (W, D, H), "whitewash")
    for i in range(4):
        x = -W / 2 + i * W / 3
        for y in (-D / 2 - 0.05, D / 2 + 0.05):
            b.prism((x, y, 0.3), 0.09, 0.08, H, 8, "vermilion")
    b.box((0, -D / 2 - 0.05, 0.3 + H - 0.05), (W + 0.2, 0.12, 0.14), "vermilion")
    door_panel(b, -0.6, -D / 2 - 0.02, 0.9, H - 0.4, 0.3, frame="vermilion")
    lattice(b, 0.8, -D / 2, 1.3, 0.5, 0.5, frame="vermilion")
    curved_hip(b, 0, 0, 0.3 + H + 0.05, W, D, 0.9 + 0.1 * tier, 0.55, "tile_jade" if tier == 2 else "tile_grey", ridge_len=W * 0.5, upturn=0.16, sag=0.05, steps=5)
    chimney(b, W / 2 - 0.4, D / 2 - 0.4, 0.3 + H - 0.2, 1.3)
    props(b, kind, 0.3, -D / 2 - 0.9)
    barrels_crates(b, -W / 2 - 0.5, -0.4, 1)
    return finish_model(b, "%s_chinese_%d" % (kind, tier), bevel=0.015, wobble=0.01, seed=1011 + tier)


def mongol_craft(kind, tier):
    b = Builder("%s_mongol_%d" % (kind, tier), seed=1021 + tier)
    ger(b, 0, 0.4, 1.4, 1.15, 0.85, tier, accent="wood")
    # a stovepipe through the roof and the work yard under a felt shade
    b.prism((0.55, 0.85, 1.6), 0.08, 0.08, 1.1, 8, "iron")
    b.prism((0.55, 0.85, 2.7), 0.11, 0.08, 0.1, 8, "iron")
    for sx in (-1, 1):
        b.prism((sx * 1.0 + 0.3, -2.3, 0), 0.05, 0.05, 1.8, 6, "wood")
    b.slab((-0.9, -2.0, 1.8), (1.5, -2.0, 1.8), (1.5, -3.0, 1.5), (-0.9, -3.0, 1.5), 0.05, "felt")
    props(b, kind, 0.3, -2.5)
    barrels_crates(b, -1.9, -0.5, 1)
    return finish_model(b, "%s_mongol_%d" % (kind, tier), bevel=0.012, wobble=0.01, seed=1031 + tier)


def turkish_craft(kind, tier):
    b = Builder("%s_turkish_%d" % (kind, tier), seed=1041 + tier)
    W, D, H = 3.0, 2.6, 1.8
    b.box((0, 0, 0.12), (W + 0.2, D + 0.2, 0.24), "stone")
    b.box((0, 0, 0.24 + H / 2), (W, D, H), "whitewash")
    b.box((0, 0, 0.24 + H + 0.07), (W + 0.25, D + 0.25, 0.14), "stone_light")
    door_panel(b, -0.6, -D / 2 - 0.02, 0.9, 1.35, 0.24, frame="stone_light")
    voussoir_arch(b, -0.6, -D / 2 - 0.02, 0.24 + 1.4, 0.55, 0.2, 0.2, colours=("turquoise", "stone_light"), segments=7, ring=0.12)
    dome(b, 0.6, 0.0, 0.24 + H + 0.14, 0.9, "dome_lead" if tier < 2 else "turquoise", profile="hemi", height=0.7, n=12, finial="gold", finial_h=0.25)
    chimney(b, -W / 2 + 0.4, D / 2 - 0.4, 0.24 + H - 0.1, 1.2, colour="whitewash")
    props(b, kind, 0.4, -D / 2 - 0.9)
    barrels_crates(b, W / 2 + 0.4, -0.4, 1)
    return finish_model(b, "%s_turkish_%d" % (kind, tier), bevel=0.015, wobble=0.01, seed=1051 + tier)


def indian_craft(kind, tier):
    b = Builder("%s_indian_%d" % (kind, tier), seed=1061 + tier)
    W, D, H = 3.0, 2.6, 1.7
    plinth(b, W + 0.2, D + 0.2, 0.36, "sandstone_cream", steps=1)
    b.box((0, 0, 0.36 + H / 2), (W, D, H), "sandstone_red")
    door_panel(b, -0.6, -D / 2 - 0.02, 0.9, 1.3, 0.36, frame="sandstone_cream")
    jali(b, 0.8, -D / 2, 1.45, 0.45, 0.5)
    top = 0.36 + H
    b.box((0, 0, top + 0.08), (W + 0.3, D + 0.3, 0.16), "sandstone_cream")
    for k in range(7):
        b.box((-W / 2 + k * W / 6, -D / 2 - 0.1, top + 0.3), (0.2, 0.14, 0.26), "sandstone_cream")
    chhatri(b, W / 2 - 0.5, D / 2 - 0.5, top + 0.16, 0.7)
    chimney(b, -W / 2 + 0.4, D / 2 - 0.4, top, 0.9, colour="sandstone_red", cap="sandstone_cream")
    props(b, kind, 0.4, -D / 2 - 0.9)
    barrels_crates(b, W / 2 + 0.4, -0.4, 1)
    return finish_model(b, "%s_indian_%d" % (kind, tier), bevel=0.015, wobble=0.01, seed=1071 + tier)


CRAFT = dict(chinese=chinese_craft, mongol=mongol_craft, turkish=turkish_craft, indian=indian_craft)


# ------------------------------------------------------------------------------------------ mine
def mine(civ, tier):
    b = Builder("mine_%s_%d" % (civ, tier), seed=1081 + tier)
    # rock face with a timber-framed adit, spoil heap, rails and a cart
    b.ellipsoid((0, 0.9, 0.3), (2.0, 1.4, 1.4), "stone", rings=5, segs=10, smooth=False)
    b.ellipsoid((-1.0, 1.0, 0.2), (1.0, 0.9, 0.9), "stone_dark", rings=4, segs=8)
    b.ellipsoid((1.2, 0.5, 0.1), (0.9, 0.8, 0.7), "stone_light", rings=4, segs=8)
    for sx in (-1, 1):
        b.beam((sx * 0.6, -0.55, 0.0), (sx * 0.6, -0.55, 1.35), 0.18, 0.18, "wood")
    b.beam((-0.7, -0.55, 1.35), (0.7, -0.55, 1.35), 0.2, 0.2, "wood_dark")
    b.box((0, -0.5, 0.65), (1.0, 0.3, 1.25), "black")
    for k in range(4):
        b.box((-0.35 + k * 0.23, -1.3 - k * 0.0, 0.03), (0.04, 2.4, 0.05), "iron") if False else None
    b.box((-0.3, -1.6, 0.04), (0.05, 2.4, 0.05), "iron")
    b.box((0.3, -1.6, 0.04), (0.05, 2.4, 0.05), "iron")
    for k in range(6):
        b.box((0, -0.5 - k * 0.4, 0.02), (0.9, 0.08, 0.04), "wood_dark")
    b.box((0, -2.0, 0.42), (0.7, 0.55, 0.3), "iron")
    for k in range(4):
        b.ellipsoid((-0.2 + k * 0.13, -2.0, 0.66), (0.09, 0.09, 0.08), "coal" if civ in ("mongol", "chinese") else "iron_ore", rings=3, segs=5)
    # culture-coloured shed with a roof to tell whose mine it is
    sx0 = 1.7
    if civ == "chinese":
        b.box((sx0, -1.3, 0.6), (1.1, 1.1, 1.2), "whitewash")
        curved_hip(b, sx0, -1.3, 1.25, 1.1, 1.1, 0.6, 0.35, "tile_grey", ridge_len=0.4, upturn=0.12, sag=0.03, steps=4)
    elif civ == "mongol":
        ger(b, sx0, -1.3, 0.6, 0.7, 0.5, door=True, accent="wood")
    elif civ == "turkish":
        b.box((sx0, -1.3, 0.6), (1.1, 1.1, 1.2), "whitewash")
        dome(b, sx0, -1.3, 1.2, 0.6, "dome_lead", profile="hemi", height=0.5, n=10, finial="gold", finial_h=0.2)
    else:
        b.box((sx0, -1.3, 0.6), (1.1, 1.1, 1.2), "sandstone_red")
        b.box((sx0, -1.3, 1.24), (1.25, 1.25, 0.1), "sandstone_cream")
        chhatri(b, sx0, -1.3, 1.3, 0.55)
    banner(b, -1.7, -1.4, 0, 2.6, {"chinese": "red", "mongol": "turquoise", "turkish": "red", "indian": "saffron"}[civ])
    barrels_crates(b, -1.4, -2.1, 2)
    return finish_model(b, "mine_%s_%d" % (civ, tier), bevel=0.01, wobble=0.02, seed=1091 + tier)


# ------------------------------------------------------------------------------------------ temple
def temple(civ, tier):
    b = Builder("temple_%s_%d" % (civ, tier), seed=1101 + tier)
    if civ == "chinese":
        plinth(b, 3.2, 3.2, 0.5, "stone_light", steps=2)
        W = 2.4
        b.box((0, 0, 0.5 + 0.9), (W, W, 1.8), "whitewash")
        for sx in (-1, 1):
            for sy in (-1, 1):
                b.prism((sx * W / 2, sy * W / 2, 0.5), 0.1, 0.09, 1.8, 10, "vermilion")
                column_bracket(b, sx * W / 2, sy * W / 2, 2.3)
        door_panel(b, 0, -W / 2 - 0.02, 0.9, 1.4, 0.5, frame="vermilion")
        t = curved_hip(b, 0, 0, 2.4, W, W, 0.9, 0.8, "tile_jade" if tier else "tile_grey", ridge_len=0.5, upturn=0.3, steps=5)
        b.box((0, 0, t + 0.0), (0.5, 0.5, 0.0001), "vermilion") if False else None
        curved_hip(b, 0, 0, t - 0.05, 1.4, 1.4, 0.7, 0.5, "tile_jade" if tier else "tile_grey", ridge_len=0.1, upturn=0.2, steps=4)
        b.prism((0, 0, t + 0.6), 0.05, 0.0, 0.8, 6, "imperial")
        b.prism((1.4, -1.9, 0.0), 0.18, 0.2, 0.7, 8, "stone")            # incense burner
        b.prism((1.4, -1.9, 0.7), 0.24, 0.2, 0.1, 8, "iron")
        for sx in (-1, 1):
            b.ellipsoid((sx * 0.9, -2.0, 0.4), (0.25, 0.3, 0.3), "stone_light", rings=4, segs=7, smooth=True)
    elif civ == "mongol":
        ger(b, 0, 0, 1.6 + 0.1 * tier, 1.3, 1.1, tier, accent="imperial")
        b.prism((0, 0, 3.1), 0.2, 0.0, 0.6, 8, "gold")
        # ovoo (stone cairn with poles) and prayer-flag strings
        b.ellipsoid((2.0, -1.5, 0.3), (0.7, 0.7, 0.5), "stone", rings=4, segs=8)
        for k in range(5):
            a = k * 1.26
            b.prism((2.0 + math.cos(a) * 0.35, -1.5 + math.sin(a) * 0.35, 0.5), 0.03, 0.02, 1.8, 5, "wood", rot=(math.sin(a) * 12, math.cos(a) * 12, 0))
        b.prism((-1.8, -1.6, 0), 0.04, 0.04, 2.6, 6, "wood")
        for k, c in enumerate(("turquoise", "white", "red", "cloth_green", "saffron")):
            b.box((-1.8 + 0.4 * (k + 1) - 0.0, -1.6 + 0.3 * (k + 1), 2.3 - 0.13 * k), (0.3, 0.02, 0.24), c)
        b.beam((-1.8, -1.6, 2.55), (1.9, -1.5, 1.9), 0.02, 0.02, "rope")
    elif civ == "turkish":
        plinth(b, 3.6, 3.6, 0.3, "stone_light", steps=1)
        b.box((0, 0, 0.3 + 1.2), (2.6, 2.6, 2.4), "whitewash")
        b.box((0, 0, 2.78), (2.8, 2.8, 0.16), "stone_light")
        b.prism((0, 0, 2.86), 1.3, 1.3, 0.5, 14, "whitewash")
        dome(b, 0, 0, 3.36, 1.35, "dome_lead" if tier < 2 else "turquoise", profile="hemi", height=1.25, n=14, finial="gold", finial_h=0.5)
        door_panel(b, 0, -1.32, 1.1, 1.6, 0.3, frame="stone_light")
        voussoir_arch(b, 0, -1.32, 0.3 + 1.65, 0.65, 0.2, 0.2, colours=("turquoise", "stone_light"), segments=8, ring=0.14)
        minaret(b, 1.7, -1.5, 0.0, 4.2 + 0.4 * tier, r=0.17, cap="turquoise" if tier == 2 else "tile_terracotta", balconies=1 + (tier > 0))
        for sx in (-1, 1):
            b.box((sx * 0.9, -1.33, 1.6), (0.4, 0.1, 0.7), "turquoise")
            b.box((sx * 0.9, -1.36, 1.6), (0.28, 0.06, 0.58), "black")
    else:
        plinth(b, 3.4, 3.4, 0.6, "sandstone_cream", steps=3)
        b.box((0, -0.9, 0.6 + 0.7), (1.8, 1.0, 1.4), "sandstone_red")         # porch (mandapa)
        for sx in (-1, 1):
            b.prism((sx * 0.75, -1.3, 0.6), 0.1, 0.09, 1.4, 8, "sandstone_cream")
        b.box((0, -1.3, 2.05), (1.9, 0.3, 0.14), "sandstone_cream")
        dome(b, 0, -0.9, 2.0, 0.75, "sandstone_cream", profile="hemi", height=0.7, n=12, finial="gold", finial_h=0.2)
        # stepped shikhara over the sanctum
        z = 0.6
        for k in range(6 + tier):
            s = 1.55 - 0.18 * k
            b.box((0, 0.7, z + 0.22), (s, s, 0.44), "sandstone_red" if k % 2 == 0 else "sandstone_cream")
            z += 0.44
        b.prism((0, 0.7, z), 0.32, 0.3, 0.16, 10, "sandstone_cream")
        b.ellipsoid((0, 0.7, z + 0.3), (0.28, 0.28, 0.2), "sandstone_cream", rings=3, segs=8, smooth=True)
        b.prism((0, 0.7, z + 0.42), 0.04, 0.0, 0.7, 5, "gold")
        door_panel(b, 0, -1.41, 0.9, 1.2, 0.6, frame="sandstone_cream")
    return finish_model(b, "temple_%s_%d" % (civ, tier), bevel=0.015, wobble=0.01, seed=1111 + tier)


# ------------------------------------------------------------------------------------------ academy (4 x 6 m)
def academy(civ, tier):
    b = Builder("academy_%s_%d" % (civ, tier), seed=1121 + tier)
    W, D = 5.0, 3.4
    if civ == "chinese":
        terrace, z, top = chinese_hall(b, W, D, 2.1, tier, "tile_jade" if tier else "tile_grey", over=0.9, upturn=0.32, rise=1.6, cols=5)
        b.box((0, 0, top + 0.3), (1.6, 1.4, 0.6), "whitewash")
        curved_hip(b, 0, 0, top + 0.6, 1.6, 1.4, 0.7, 0.55, "tile_jade" if tier else "tile_grey", ridge_len=0.3, upturn=0.25, steps=4)
        stair(b, 0, -D / 2 - 0.4, 1.8, terrace)
        b.box((0, -D / 2 - 1.2, 0.45), (0.5, 0.2, 0.9), "stone_light")       # stele
        banner(b, -W / 2, -D / 2 - 0.4, terrace, 3.0, "imperial")
    elif civ == "mongol":
        ger(b, 0, 0, 2.0 + 0.1 * tier, 1.4, 1.2, tier, accent="turquoise")
        ger(b, -2.9, 0.6, 1.2, 1.0, 0.8, door=True, accent="vermilion")
        ger(b, 2.9, 0.6, 1.2, 1.0, 0.8, door=True, accent="vermilion")
        for k in range(4):
            b.prism((-1.5 + k, -2.6, 0), 0.03, 0.03, 2.0, 5, "wood")
            b.box((-1.5 + k, -2.62, 1.6), (0.3, 0.03, 0.7), ("turquoise", "white", "red", "saffron")[k])
    elif civ == "turkish":
        plinth(b, W + 0.3, D + 0.3, 0.3, "stone_light", steps=1)
        b.box((0, 0, 0.3 + 1.1), (W, D, 2.2), "whitewash")
        b.box((0, 0, 2.58), (W + 0.3, D + 0.3, 0.16), "stone_light")
        arcade(b, -W / 2 + 0.3, W / 2 - 0.3, -D / 2 - 0.6, 0.3, 1.8, 5)
        for i in range(3):
            x = -1.5 + i * 1.5
            b.prism((x, 0, 2.66), 0.62, 0.62, 0.25, 12, "whitewash")
            dome(b, x, 0, 2.91, 0.6, "dome_lead" if i != 1 or not tier else "turquoise", profile="hemi", height=0.55, n=12, finial="gold", finial_h=0.2)
        door_panel(b, 0, -D / 2 - 0.02, 1.1, 1.5, 0.3, frame="stone_light")
        minaret(b, W / 2 + 0.3, -D / 2 - 0.1, 0.0, 3.6, r=0.15, cap="tile_terracotta")
    else:
        plinth(b, W + 0.3, D + 0.3, 0.5, "sandstone_cream", steps=2)
        b.box((0, 0, 0.5 + 1.1), (W, D, 2.2), "sandstone_red")
        for i in range(6):
            b.prism((-W / 2 + 0.3 + i * (W - 0.6) / 5, -D / 2 - 0.5, 0.5), 0.12, 0.1, 1.9, 8, "sandstone_cream")
        for i in range(5):
            multifoil_arch(b, -W / 2 + 0.3 + (i + 0.5) * (W - 0.6) / 5, -D / 2 - 0.5, 0.5 + 1.55, (W - 0.6) / 10 - 0.05)
        b.box((0, -D / 2 - 0.5, 2.45), (W, 0.34, 0.2), "sandstone_cream")
        b.box((0, 0, 2.82), (W + 0.3, D + 0.3, 0.2), "sandstone_cream")
        dome(b, 0, 0, 2.92, 1.2, "sandstone_cream", profile="onion", height=1.7, n=14, finial="gold", finial_h=0.5)
        chhatri(b, -W / 2 + 0.4, 0, 2.92, 0.8)
        chhatri(b, W / 2 - 0.4, 0, 2.92, 0.8)
        door_panel(b, 0, -D / 2 - 0.02, 1.1, 1.5, 0.5, frame="sandstone_cream")
    return finish_model(b, "academy_%s_%d" % (civ, tier), bevel=0.015, wobble=0.01, seed=1131 + tier)


def main():
    args = sys.argv[1:]
    civs = [a for a in args if a in CRAFT] or list(CRAFT)
    kinds = [a for a in args if a not in CRAFT] or ["forge", "workshop", "mine", "temple", "academy"]
    os.makedirs(OUT, exist_ok=True)
    for civ in civs:
        for kind in kinds:
            for tier in range(3):
                reset_scene()
                if kind in ("forge", "workshop"):
                    obj = CRAFT[civ]("forge" if kind == "forge" else "oven", tier)
                    obj.name = "%s_%s_%d" % (kind, civ, tier)
                elif kind == "mine":
                    obj = mine(civ, tier)
                elif kind == "temple":
                    obj = temple(civ, tier)
                else:
                    obj = academy(civ, tier)
                tris, verts = mesh_stats(obj)
                print("STATS %s %s tier %d tris=%d" % (kind, civ, tier, tris), flush=True)
                export_glb([obj], os.path.join(OUT, "%s_%s_%d.glb" % (kind, civ, tier)))


main()
