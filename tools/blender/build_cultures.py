"""Culture buildings: Chinese, Mongol, Turkish, Indian. House, tower, barracks, market, storage, woodcutter, keep;
three tiers each (0 = stages 0-1, 1 = stages 2-3, 2 = stage 4).

    python3 tools/blender/build_cultures.py [chinese|mongol|turkish|indian] [kind ...]

Footprints (metres): house 3.6 square, tower 4 square, barracks 6 square, market 6 x 4, storage 4 square,
woodcutter 4 square, keep 6 square. Front faces Blender -Y.
"""
import math
import os
import sys

sys.path.insert(0, os.path.dirname(__file__))
from aoh_arch import *  # noqa: E402,F403

OUT = os.path.join(OUT_DIR, "arch")


# ============================================================================================ shared pieces
def plinth(b, W, D, h, colour="stone_light", steps=1):
    for k in range(steps):
        g = 0.18 * (steps - k)
        b.box((0, 0, h * (k + 0.5) / steps), (W + g * 2, D + g * 2, h / steps), colour if k % 2 == 0 else "stone")


def stair(b, x, y, width, h, colour="stone_light", steps=4, depth=0.26):
    for k in range(steps):
        b.box((x, y - depth * k - depth / 2, h * (steps - k) / steps / 2), (width - 0.1 * k, depth, h * (steps - k) / steps), colour)


def door_panel(b, x, y, w, h, z0, frame="wood_dark", leaf="door", dark=True, studs=False):
    if dark:
        b.box((x, y - 0.02, z0 + h / 2), (w, 0.12, h), "black")
    b.box((x, y - 0.08, z0 + h / 2 - 0.03), (w - 0.1, 0.07, h - 0.08), leaf)
    for sx in (-1, 1):
        b.box((x + sx * (w / 2 + 0.06), y - 0.07, z0 + h / 2), (0.14, 0.18, h + 0.06), frame)
    b.box((x, y - 0.07, z0 + h + 0.05), (w + 0.34, 0.18, 0.13), frame)
    if studs:
        for i in range(3):
            b.box((x, y - 0.13, z0 + 0.3 + i * (h - 0.5) / 2), (w - 0.1, 0.03, 0.05), "iron")


def lattice(b, x, y, z, w, h, face=-1, frame="wood_dark", bar="wood"):
    """Window with a lattice of slats on a -Y (face=-1) or +Y wall."""
    b.box((x, y + face * 0.04, z), (w + 0.16, 0.1, h + 0.16), frame)
    b.box((x, y + face * 0.06, z), (w, 0.06, h), "black")
    n = max(3, int(w / 0.14))
    for i in range(n + 1):
        b.box((x - w / 2 + i * w / n, y + face * 0.1, z), (0.03, 0.03, h), bar)
    m = max(3, int(h / 0.14))
    for j in range(m + 1):
        b.box((x, y + face * 0.1, z - h / 2 + j * h / m), (w, 0.03, 0.03), bar)


def banner(b, x, y, z, h, colour, flag_w=0.7, flag_h=0.45):
    b.prism((x, y, z), 0.04, 0.04, h, 6, "wood")
    b.box((x + flag_w / 2, y, z + h - flag_h / 2 - 0.05), (flag_w, 0.04, flag_h), colour)


def barrels_crates(b, x, y, n=2):
    for k in range(n):
        b.prism((x + k * 0.38, y, 0), 0.17, 0.17, 0.48, 8, "wood_dark")
    b.box((x - 0.4, y, 0.2), (0.42, 0.38, 0.4), "plank")


def stall(b, x, y, w, depth, awning=("red", "cream"), roof_h=2.0, posts="wood", goods=True):
    b.box((x, y, 0.45), (w, depth * 0.55, 0.9), "wood")
    b.box((x, y, 0.93), (w + 0.1, depth * 0.6, 0.06), "plank")
    if goods:
        for k in range(5):
            b.ellipsoid((x - w * 0.35 + k * w * 0.18, y - depth * 0.05, 1.05), (0.1, 0.1, 0.09), ("red", "straw", "hay", "cloth_green", "gold_ore")[k], rings=3, segs=6, smooth=True)
    for sx in (-1, 1):
        for sy in (-1, 1):
            b.prism((x + sx * w / 2, y + sy * depth / 2, 0), 0.04, 0.04, roof_h if sy < 0 else roof_h - 0.3, 6, posts)
    st = 8
    for k in range(st):
        xa = x - w / 2 - 0.1 + k * (w + 0.2) / st
        xb = xa + (w + 0.2) / st
        b.slab((xa, y - depth / 2 - 0.15, roof_h), (xb, y - depth / 2 - 0.15, roof_h), (xb, y + depth / 2 + 0.05, roof_h - 0.28), (xa, y + depth / 2 + 0.05, roof_h - 0.28), 0.03, awning[k % 2])


def weapon_rack(b, x, y, n=5, steel="steel"):
    b.box((x, y, 0.65), (n * 0.28, 0.1, 0.1), "wood")
    for k in range(n):
        xx = x - n * 0.14 + 0.14 + k * 0.28
        b.prism((xx, y - 0.03, 0.0), 0.025, 0.025, 1.7, 5, "wood", rot=(8, 0, 0))
        b.prism((xx, y - 0.07, 1.55), 0.045, 0.0, 0.2, 4, steel)


def dummy(b, x, y):
    b.prism((x, y, 0.0), 0.07, 0.07, 1.4, 6, "wood")
    b.box((x, y, 1.2), (0.7, 0.07, 0.07), "wood")
    b.ellipsoid((x, y, 1.55), (0.17, 0.17, 0.2), "canvas", rings=4, segs=6, smooth=True)


def wood_pile(b, x, y, rows=4, length=1.0, r=0.13):
    for row in range(rows):
        for i in range(rows - row):
            b.prism((x, y + (i - (rows - row - 1) / 2) * r * 2.1, r + row * r * 1.8), r, r, length, 8, "wood" if (i + row) % 2 else "wood_dark", rot=(0, 90, 0))


def chop_block(b, x, y):
    b.prism((x, y, 0), 0.28, 0.3, 0.42, 9, "wood")
    b.box((x, y, 0.62), (0.07, 0.07, 0.5), "wood", rot=(0, 25, 0))
    b.box((x + 0.05, y, 0.86), (0.28, 0.04, 0.16), "steel")


# ============================================================================================ CHINESE
def chinese_hall(b, W, D, H, tier, roof_col, over=0.9, upturn=0.28, rise=1.5, door=True, cols=4, bracket=True, terrace=0.4, windows=True):
    """Terraced hall: stone platform, white walls between vermilion columns, brackets and a curved hip roof."""
    plinth(b, W + 0.4, D + 0.4, terrace, "stone_light", steps=2)
    b.box((0, 0, terrace + H / 2), (W, D, H), "whitewash")
    for i in range(cols + 1):
        x = -W / 2 + i * W / cols
        for y in (-D / 2 - 0.06, D / 2 + 0.06):
            b.prism((x, y, terrace), 0.1, 0.09, H, 10, "vermilion")
            b.box((x, y, terrace + 0.05), (0.26, 0.26, 0.1), "stone")
            if bracket:
                column_bracket(b, x, y, terrace + H, colour="vermilion")
    for y in (-D / 2 - 0.06, D / 2 + 0.06):
        b.box((0, y, terrace + H - 0.05), (W + 0.2, 0.14, 0.16), "vermilion")
        b.box((0, y, terrace + 0.35), (W + 0.1, 0.1, 0.08), "vermilion")
    for sx in (-1, 1):
        b.prism((sx * (W / 2 + 0.02), 0, terrace), 0.1, 0.09, H, 10, "vermilion")
        b.prism((sx * (W / 2 + 0.02), -D / 2 - 0.06, terrace), 0.1, 0.09, H, 10, "vermilion")
    b.box((0, 0, terrace + H + 0.06), (W + 0.3, D + 0.3, 0.14), "vermilion")
    if door:
        door_panel(b, 0, -D / 2 - 0.02, 0.9, H - 0.55, terrace, frame="vermilion", leaf="door")
    if windows:
        for sx in (-1, 1):
            lattice(b, sx * W * 0.32, -D / 2, terrace + H * 0.55, 0.55, 0.62, frame="vermilion")
    z = terrace + H + 0.2
    top = curved_hip(b, 0, 0, z, W, D, rise, over, roof_col, ridge_len=W * 0.5, upturn=upturn, sag=0.1)
    return terrace, z, top


def chinese_house(tier):
    b = Builder("house_chinese_%d" % tier, seed=201 + tier)
    W, D, H = 2.6 + 0.2 * tier, 2.3 + 0.1 * tier, 1.7 + 0.2 * tier
    col = ("tile_grey", "tile_grey", "tile_jade")[tier]
    terrace, z, top = chinese_hall(b, W, D, H, tier, col, over=0.75, upturn=0.22 + 0.04 * tier, rise=1.3 + 0.2 * tier, cols=3 + (tier > 0))
    stair(b, 0, -D / 2 - 0.4, 1.4, terrace)
    if tier >= 1:
        # small wing court wall with a moon gate
        for sx in (-1, 1):
            b.box((sx * (W / 2 + 0.55), 0.2, terrace + 0.5), (0.18, D * 0.8, 1.0), "whitewash")
            b.box((sx * (W / 2 + 0.55), 0.2, terrace + 1.05), (0.28, D * 0.8 + 0.1, 0.1), "tile_grey")
    if tier == 2:
        banner(b, W / 2 + 0.3, -D / 2 - 0.3, terrace, 2.4, "imperial")
    barrels_crates(b, -W / 2 - 0.4, -D / 2 + 0.3, 2 if tier else 1)
    return finish_model(b, "house_chinese_%d" % tier, bevel=0.015, wobble=0.008, seed=211 + tier)


def chinese_tower(tier):
    """Pagoda watchtower: stacked square storeys with an upswept eave each."""
    b = Builder("tower_chinese_%d" % tier, seed=221 + tier)
    storeys = 2 + tier
    plinth(b, 2.9, 2.9, 0.55, "stone_light", steps=2)
    z = 0.55
    W = 2.0
    for s in range(storeys):
        H = 1.05
        w = W - 0.22 * s
        b.box((0, 0, z + H / 2), (w, w, H), "whitewash")
        for sx in (-1, 1):
            for sy in (-1, 1):
                b.prism((sx * w / 2, sy * w / 2, z), 0.09, 0.08, H, 8, "vermilion")
        # arrow slits / lattice windows on the front
        lattice(b, 0, -w / 2, z + H * 0.55, 0.45, 0.42, frame="vermilion")
        if s == 0:
            door_panel(b, 0, -w / 2 - 0.02, 0.6, 0.8, z, frame="vermilion")
            b.box((0, -w / 2 - 0.1, z + 0.7), (0.0001, 0.0001, 0.0001), "black") if False else None
        col = ("tile_grey", "tile_grey", "tile_jade")[tier]
        z_roof = z + H
        curved_hip(b, 0, 0, z_roof, w, w, 0.5, 0.55, col, ridge_len=w * 0.25 if s == storeys - 1 else w * 0.1, upturn=0.2, sag=0.06, steps=4)
        z = z_roof + 0.42
    # finial spire
    b.prism((0, 0, z - 0.1), 0.06, 0.0, 0.9 + 0.2 * tier, 6, "imperial")
    b.ellipsoid((0, 0, z + 0.3), (0.12, 0.12, 0.12), "imperial", rings=3, segs=6, smooth=True)
    banner(b, 0.0, 0.0, z + 0.5, 1.0, "red")
    return finish_model(b, "tower_chinese_%d" % tier, bevel=0.015, wobble=0.008, seed=231 + tier)


def chinese_barracks(tier):
    b = Builder("barracks_chinese_%d" % tier, seed=241 + tier)
    W, D, H = 5.0 + 0.3 * tier, 3.2, 1.9 + 0.1 * tier
    col = ("tile_grey", "tile_grey", "tile_jade")[tier]
    terrace, z, top = chinese_hall(b, W, D, H, tier, col, over=0.9, upturn=0.3, rise=1.5 + 0.2 * tier, cols=5, windows=False)
    stair(b, 0, -D / 2 - 0.4, 1.8, terrace)
    for sx in (-1, 1):
        for sy in (1,):
            lattice(b, sx * W * 0.3, -D / 2, terrace + H * 0.55, 0.5, 0.55, frame="vermilion")
    weapon_rack(b, -W / 2 - 0.2, -D / 2 - 0.9, 5)
    dummy(b, W / 2 + 0.4, -D / 2 - 0.9)
    banner(b, -W / 2 + 0.2, -D / 2 - 0.5, terrace, 3.0, "red")
    if tier == 2:
        for sx in (-1, 1):
            b.prism((sx * (W / 2 + 0.55), -D / 2 - 1.2, 0), 0.2, 0.2, 0.6, 8, "stone_light")
            b.ellipsoid((sx * (W / 2 + 0.55), -D / 2 - 1.2, 0.85), (0.22, 0.28, 0.25), "stone_light", rings=4, segs=7, smooth=True)
    return finish_model(b, "barracks_chinese_%d" % tier, bevel=0.015, wobble=0.008, seed=251 + tier)


def chinese_market(tier):
    b = Builder("market_chinese_%d" % tier, seed=261 + tier)
    b.box((0, 0, 0.05), (5.9, 3.9, 0.1), "cobble")
    # paifang gate arch at the front
    for sx in (-1, 1):
        b.prism((sx * 1.5, -1.8, 0.1), 0.13, 0.12, 2.6, 10, "vermilion")
    b.box((0, -1.8, 2.55), (3.4, 0.2, 0.22), "vermilion")
    b.box((0, -1.8, 2.8), (3.6, 0.26, 0.2), "imperial")
    curved_hip(b, 0, -1.8, 2.9, 3.0, 0.3, 0.45, 0.4, "tile_jade" if tier == 2 else "tile_grey", ridge_len=2.8, upturn=0.18, sag=0.05, steps=3)
    stall(b, -1.7, 0.2, 1.8, 1.2, awning=("vermilion", "cream"), roof_h=2.0)
    stall(b, 0.3, 0.3, 1.7, 1.2, awning=("tile_jade", "cream"), roof_h=2.0)
    stall(b, 2.1, 0.2, 1.4, 1.2, awning=("saffron", "cream"), roof_h=2.0)
    if tier >= 1:
        b.prism((0.2, 1.5, 0.1), 0.4, 0.4, 0.5, 10, "stone")
        b.prism((0.2, 1.5, 0.6), 0.32, 0.32, 0.05, 10, "water_blue")
    barrels_crates(b, -2.6, 1.6, 3)
    banner(b, 2.7, 1.6, 0.1, 3.0, "imperial")
    return finish_model(b, "market_chinese_%d" % tier, bevel=0.015, wobble=0.008, seed=271 + tier)


def chinese_storage(tier):
    b = Builder("storage_chinese_%d" % tier, seed=281 + tier)
    W, D, H = 3.0, 2.8, 1.5 + 0.15 * tier
    plinth(b, W + 0.5, D + 0.5, 0.9, "stone", steps=2)            # raised granary floor
    b.box((0, 0, 0.9 + H / 2), (W, D, H), "plaster")
    for sx in (-1, 1):
        for sy in (-1, 1):
            b.prism((sx * W / 2, sy * D / 2, 0.9), 0.09, 0.08, H, 8, "vermilion")
    door_panel(b, 0, -D / 2 - 0.02, 0.9, 1.2, 0.9, frame="vermilion")
    stair(b, 0, -D / 2 - 0.3, 1.2, 0.9, steps=3)
    curved_hip(b, 0, 0, 0.9 + H + 0.1, W, D, 1.2, 0.7, "tile_jade" if tier == 2 else "tile_grey", ridge_len=W * 0.55, upturn=0.2, steps=5)
    for k in range(3):
        b.ellipsoid((1.2 + k * 0.3, -D / 2 - 0.55, 0.28), (0.2, 0.17, 0.26), "canvas", rings=4, segs=7, smooth=True)
    return finish_model(b, "storage_chinese_%d" % tier, bevel=0.015, wobble=0.008, seed=291 + tier)


def chinese_woodcutter(tier):
    b = Builder("woodcutter_chinese_%d" % tier, seed=301 + tier)
    W, D, H = 3.0, 2.5, 1.6 + 0.1 * tier
    plinth(b, W + 0.3, D + 0.3, 0.3, "stone", steps=1)
    b.box((0, 0, 0.3 + H / 2), (W, D, H), "plank")
    for i in range(5):
        b.box((-W / 2 + 0.3 + i * 0.6, -D / 2 - 0.03, 0.3 + H / 2), (0.05, 0.06, H), "wood_dark")
    door_panel(b, -0.5, -D / 2 - 0.04, 0.9, 1.3, 0.3, frame="vermilion")
    curved_hip(b, 0, 0, 0.3 + H + 0.05, W, D, 1.1 + 0.1 * tier, 0.6, "tile_grey", ridge_len=W * 0.6, upturn=0.16, steps=5)
    chop_block(b, 1.3, -D / 2 - 0.8)
    wood_pile(b, -W / 2 - 0.8, -0.3, rows=4)
    b.prism((0, -D / 2 - 1.3, 0.55), 0.13, 0.13, 1.4, 8, "wood", rot=(0, 90, 0))
    return finish_model(b, "woodcutter_chinese_%d" % tier, bevel=0.015, wobble=0.01, seed=311 + tier)


def chinese_keep(tier):
    b = Builder("keep_chinese_%d" % tier, seed=321 + tier)
    plinth(b, 5.4, 5.4, 0.9, "stone_light", steps=3)
    W, D, H = 4.0, 3.6, 1.9 + 0.2 * tier
    base = 0.9
    b.box((0, 0, base + H / 2), (W, D, H), "whitewash")
    for i in range(6):
        x = -W / 2 + i * W / 5
        for y in (-D / 2 - 0.07, D / 2 + 0.07):
            b.prism((x, y, base), 0.12, 0.1, H, 10, "vermilion")
            column_bracket(b, x, y, base + H, 0.5, "vermilion")
    door_panel(b, 0, -D / 2 - 0.03, 1.1, 1.5, base, frame="vermilion", studs=True)
    for sx in (-1.4, 1.4):
        lattice(b, sx, -D / 2, base + H * 0.55, 0.6, 0.7, frame="vermilion")
    b.box((0, 0, base + H + 0.08), (W + 0.3, D + 0.3, 0.16), "vermilion")
    roof1 = "imperial" if tier == 2 else ("tile_jade" if tier == 1 else "tile_grey")
    top1 = curved_hip(b, 0, 0, base + H + 0.2, W, D, 1.0, 0.95, roof1, ridge_len=W * 0.8, upturn=0.35, steps=5)
    # upper storey
    H2 = 1.2
    z2 = top1 - 0.05
    b.box((0, 0, z2 + H2 / 2), (W * 0.62, D * 0.55, H2), "whitewash")
    for sx in (-1, 1):
        for sy in (-1, 1):
            b.prism((sx * W * 0.31, sy * D * 0.275, z2), 0.09, 0.08, H2, 8, "vermilion")
    lattice(b, 0, -D * 0.275, z2 + H2 * 0.55, 0.6, 0.5, frame="vermilion")
    top2 = curved_hip(b, 0, 0, z2 + H2 + 0.05, W * 0.62, D * 0.55, 0.9, 0.8, roof1, ridge_len=W * 0.3, upturn=0.32, steps=5)
    b.prism((0, 0, top2), 0.06, 0.0, 1.0, 6, "imperial")
    b.ellipsoid((0, 0, top2 + 0.3), (0.13, 0.13, 0.13), "imperial", rings=3, segs=6, smooth=True)
    stair(b, 0, -D / 2 - 0.45, 2.4, 0.9, steps=5)
    banner(b, -2.4, -2.2, 0.9, 3.0, "red")
    banner(b, 2.4, -2.2, 0.9, 3.0, "red", flag_w=-0.7)
    for sx in (-1, 1):
        b.ellipsoid((sx * 1.6, -D / 2 - 1.5, 0.45), (0.3, 0.35, 0.4), "stone_light", rings=4, segs=7, smooth=True)
        b.prism((sx * 1.6, -D / 2 - 1.5, 0), 0.34, 0.3, 0.1, 8, "stone")
    return finish_model(b, "keep_chinese_%d" % tier, bevel=0.018, wobble=0.01, seed=331 + tier)


# ============================================================================================ MONGOL
def ger(b, cx, cy, r, wall_h, roof_h, tier=0, door=True, trim="felt", accent="vermilion", z0=0.0, rope=True, crown=True):
    """Round felt tent: low lattice wall, a convex cone roof with a crown ring, rope bands and a painted door."""
    b.prism((cx, cy, z0), r + 0.12, r + 0.1, 0.1, 14, "stone_dark")                 # stone ring footing
    b.prism((cx, cy, z0 + 0.1), r, r, wall_h, 14, "felt", smooth=False)
    if rope:
        for k in range(3):
            b.prism((cx, cy, z0 + 0.25 + k * wall_h * 0.28), r + 0.025, r + 0.025, 0.055, 14, "wood_dark")
    # lattice hint: darker diamond slats on the lower wall (ger khana)
    for k in range(14):
        a = 2 * math.pi * k / 14 + 0.2
        if door and abs(math.sin(a - math.pi * 1.5)) > 0.99:
            pass
        b.box((cx + math.cos(a) * (r + 0.02), cy + math.sin(a) * (r + 0.02), z0 + 0.1 + wall_h * 0.18), (0.05, 0.05, wall_h * 0.3), "wood", rot=(0, 0, math.degrees(a)))
    dome(b, cx, cy, z0 + 0.1 + wall_h, r * 1.12, "felt", profile="cone", height=roof_h, n=14, finial=None)
    zc = z0 + 0.1 + wall_h + roof_h
    if crown:
        b.prism((cx, cy, zc - 0.12), 0.34, 0.3, 0.16, 12, "wood_dark")
        b.prism((cx, cy, zc + 0.02), 0.26, 0.2, 0.1, 12, "felt")
        for sx in (-1, 1):
            b.box((cx, cy, zc + 0.0), (0.68, 0.05, 0.05), "wood", rot=(0, 0, 0)) if sx == 1 else None
    # roof rope ties
    for k in range(6):
        a = 2 * math.pi * k / 6
        b.beam((cx + math.cos(a) * r * 1.1, cy + math.sin(a) * r * 1.1, z0 + 0.1 + wall_h + 0.03), (cx + math.cos(a) * 0.3, cy + math.sin(a) * 0.3, zc - 0.05), 0.035, 0.03, "wood_dark")
    if door:
        yd = cy - r - 0.02
        b.box((cx, yd, z0 + 0.1 + wall_h * 0.42), (0.9, 0.1, wall_h * 0.86), "black")
        b.box((cx, yd - 0.05, z0 + 0.1 + wall_h * 0.42 - 0.03), (0.78, 0.07, wall_h * 0.8), accent)
        for sx in (-1, 1):
            b.box((cx + sx * 0.5, yd - 0.04, z0 + 0.1 + wall_h * 0.45), (0.12, 0.14, wall_h * 0.92), "wood")
        b.box((cx, yd - 0.04, z0 + 0.1 + wall_h * 0.9), (1.1, 0.14, 0.12), "wood")
        for k in range(3):
            b.box((cx, yd - 0.09, z0 + 0.1 + 0.25 + k * 0.22), (0.62, 0.02, 0.05), "gold")
    return zc


def mongol_house(tier):
    b = Builder("house_mongol_%d" % tier, seed=401 + tier)
    r = 1.45 + 0.1 * tier
    zc = ger(b, 0, 0.1, r, 1.25 + 0.1 * tier, 0.95 + 0.1 * tier, tier, accent="vermilion" if tier < 2 else "saffron")
    if tier >= 1:
        # felt awning on poles over the door, a cart and a saddle rack
        for sx in (-1, 1):
            b.prism((sx * 0.9, -r - 0.9, 0), 0.05, 0.05, 1.5, 6, "wood")
        b.slab((-1.0, -r - 0.95, 1.55), (1.0, -r - 0.95, 1.55), (1.0, -r - 0.05, 1.8), (-1.0, -r - 0.05, 1.8), 0.04, "felt")
    if tier >= 0:
        b.box((r + 0.55, -0.3, 0.5), (0.95, 0.65, 0.1), "plank")
        for sy in (-1, 1):
            b.prism((r + 0.55, -0.3 + sy * 0.38, 0.32), 0.32, 0.32, 0.06, 10, "wood_dark", rot=(90, 0, 0))
    if tier == 2:
        banner(b, -r - 0.4, -r, 0, 3.0, "turquoise")
        b.prism((-r - 0.4, -r, 3.0), 0.12, 0.0, 0.3, 6, "gold")
    barrels_crates(b, -r - 0.7, 0.6, 1)
    return finish_model(b, "house_mongol_%d" % tier, bevel=0.012, wobble=0.01, seed=411 + tier)


def mongol_tower(tier):
    """Timber watch tower on stilts with a felt-roofed platform, ladder and horsehair standard."""
    b = Builder("tower_mongol_%d" % tier, seed=421 + tier)
    H = 4.0 + 0.8 * tier
    for sx in (-1, 1):
        for sy in (-1, 1):
            b.beam((sx * 1.3, sy * 1.3, 0.0), (sx * 0.8, sy * 0.8, H), 0.2, 0.2, "wood", up=(0, 1, 0))
    for z in (1.3, 2.6, H - 0.4):
        s = 1.3 - 0.5 * z / H
        for (x0, y0, x1, y1) in ((-s, -s, s, -s), (-s, s, s, s), (-s, -s, -s, s), (s, -s, s, s)):
            b.beam((x0, y0, z), (x1, y1, z), 0.11, 0.11, "wood_dark")
    for z0, z1, s in ((0.0, H - 0.4, 1.3), (1.3, 2.6, 1.0)):
        for sx in (-1, 1):
            b.beam((sx * 1.3 * (1 - z0 / H * 0.4), -1.3 * (1 - z0 / H * 0.4), z0), (-sx * 0.9, -0.9, z1), 0.07, 0.07, "wood")
    b.box((0, 0, H), (2.1, 2.1, 0.18), "plank")
    for sx in (-1, 1):
        b.box((sx * 1.0, 0, H + 0.45), (0.1, 2.1, 0.9), "plank_dark")
        b.box((0, sx * 1.0, H + 0.45), (2.1, 0.1, 0.9), "plank_dark")
    ger(b, 0, 0, 0.8, 0.8, 0.6, door=False, z0=H + 0.05, rope=True)
    # ladder
    b.box((0.0, -1.35, H / 2), (0.55, 0.06, H), "wood_dark")
    for k in range(int(H / 0.35)):
        b.box((0.0, -1.38, 0.3 + k * 0.35), (0.5, 0.05, 0.05), "wood")
    b.prism((1.0, -1.0, H), 0.04, 0.04, 2.0, 6, "wood")
    for k in range(6):
        b.box((1.0 + 0.06 * (k % 2), -1.0, H + 1.75 - k * 0.12), (0.16, 0.04, 0.1), "black")
    b.ellipsoid((1.0, -1.0, H + 2.05), (0.12, 0.12, 0.1), "gold", rings=3, segs=6, smooth=True)
    return finish_model(b, "tower_mongol_%d" % tier, bevel=0.012, wobble=0.012, seed=431 + tier)


def mongol_barracks(tier):
    b = Builder("barracks_mongol_%d" % tier, seed=441 + tier)
    zc = ger(b, 0, 0.2, 2.2 + 0.1 * tier, 1.5 + 0.1 * tier, 1.3 + 0.15 * tier, tier, accent="vermilion")
    for sx in (-1, 1):
        ger(b, sx * 3.1, 1.4, 1.1, 1.0, 0.7, door=True, accent="turquoise")
    # horse hitching rail, weapon rack, target, banners
    b.beam((-2.6, -3.0, 1.0), (2.6, -3.0, 1.0), 0.1, 0.1, "wood")
    for k in range(6):
        b.prism((-2.6 + k * 1.04, -3.0, 0), 0.06, 0.06, 1.15, 6, "wood")
    weapon_rack(b, -2.0, -2.2, 5, steel="steel")
    for k in range(3):
        b.prism((1.5 + k * 0.3, -2.3, 0.0), 0.03, 0.03, 1.1, 5, "wood", rot=(0, 0, 0))
        b.box((1.5 + k * 0.3, -2.3, 1.05), (0.14, 0.04, 0.3), ("turquoise", "red", "turquoise")[k])
    banner(b, 3.3, -1.6, 0, 3.4 + 0.3 * tier, "turquoise")
    return finish_model(b, "barracks_mongol_%d" % tier, bevel=0.012, wobble=0.01, seed=451 + tier)


def mongol_market(tier):
    b = Builder("market_mongol_%d" % tier, seed=461 + tier)
    b.box((0, 0, 0.04), (5.9, 3.9, 0.08), "soil")
    for k, x in enumerate((-1.9, 0.1, 2.0)):
        # open-fronted trade tents: felt canopy on poles over a counter
        b.box((x, 0.3, 0.45), (1.6, 0.7, 0.9), "wood")
        b.box((x, 0.3, 0.93), (1.7, 0.8, 0.06), "plank")
        for sx in (-1, 1):
            b.prism((x + sx * 0.85, -0.2, 0), 0.05, 0.05, 2.1, 6, "wood")
            b.prism((x + sx * 0.85, 0.9, 0), 0.05, 0.05, 1.6, 6, "wood")
        b.slab((x - 1.0, -0.35, 2.15), (x + 1.0, -0.35, 2.15), (x + 1.0, 1.0, 1.65), (x - 1.0, 1.0, 1.65), 0.05, "felt" if k != 1 else "turquoise")
        for g in range(4):
            b.ellipsoid((x - 0.5 + g * 0.33, 0.25, 1.05), (0.11, 0.11, 0.1), ("red", "straw", "hay", "cloth_blue")[g], rings=3, segs=6, smooth=True)
    ger(b, 0, 1.6, 0.9, 0.9, 0.65, door=False) if tier >= 1 else None
    # wagon and animals' pen
    b.box((-2.4, -1.4, 0.55), (1.5, 0.9, 0.12), "plank")
    for sy in (-1, 1):
        for sx in (-1, 1):
            b.prism((-2.4 + sx * 0.5, -1.4 + sy * 0.5, 0.42), 0.4, 0.4, 0.07, 10, "wood_dark", rot=(90, 0, 0))
    b.box((-2.4, -1.4, 0.95), (1.2, 0.8, 0.5), "felt")
    for k in range(8):
        b.prism((1.8 + k * 0.2, -1.6, 0), 0.03, 0.03, 0.9, 5, "wood")
    b.beam((1.8, -1.6, 0.8), (3.2, -1.6, 0.8), 0.05, 0.05, "wood")
    banner(b, 2.8, 1.4, 0, 3.0, "turquoise")
    barrels_crates(b, -2.6, 1.5, 2)
    return finish_model(b, "market_mongol_%d" % tier, bevel=0.012, wobble=0.01, seed=471 + tier)


def mongol_storage(tier):
    b = Builder("storage_mongol_%d" % tier, seed=481 + tier)
    ger(b, 0, 0.3, 1.5, 1.2 + 0.1 * tier, 0.9, tier, accent="wood_dark")
    # stacked felt bales, sacks, a wagon with a felt box
    for k in range(3):
        b.ellipsoid((1.8 + (k % 2) * 0.1, -0.8 + k * 0.42, 0.3), (0.32, 0.22, 0.28), "felt", rings=4, segs=8, smooth=True)
    for k in range(3):
        b.ellipsoid((-1.9, -1.0 + k * 0.4, 0.28), (0.22, 0.18, 0.26), "canvas", rings=4, segs=7, smooth=True)
    b.box((-1.4, -2.0, 0.5), (1.4, 0.8, 0.12), "plank")
    for sy in (-1, 1):
        b.prism((-1.4 + sy * 0.5, -2.0 - 0.45, 0.4), 0.38, 0.38, 0.06, 10, "wood_dark", rot=(90, 0, 0))
        b.prism((-1.4 + sy * 0.5, -2.0 + 0.45, 0.4), 0.38, 0.38, 0.06, 10, "wood_dark", rot=(90, 0, 0))
    b.box((-1.4, -2.0, 0.95), (1.2, 0.7, 0.8), "felt")
    return finish_model(b, "storage_mongol_%d" % tier, bevel=0.012, wobble=0.01, seed=491 + tier)


def mongol_woodcutter(tier):
    b = Builder("woodcutter_mongol_%d" % tier, seed=501 + tier)
    ger(b, 0.2, 0.5, 1.3, 1.1, 0.8, tier, accent="wood")
    chop_block(b, 1.5, -1.5)
    wood_pile(b, -1.9, -0.6, rows=4, length=1.3)
    # drying frame with a hide and a sawing trestle
    for sx in (-1, 1):
        b.beam((sx * 0.7 - 0.3, -2.0, 0), (sx * 0.5 - 0.3, -2.0, 1.4), 0.07, 0.07, "wood")
    b.box((-0.3, -2.0, 1.35), (1.5, 0.06, 0.06), "wood")
    b.box((-0.3, -2.0, 0.95), (1.0, 0.03, 0.75), "leather")
    return finish_model(b, "woodcutter_mongol_%d" % tier, bevel=0.012, wobble=0.012, seed=511 + tier)


def mongol_keep(tier):
    """The khan's great tent: a very large gold-crowned ger on a platform, ringed by a timber palisade and standards."""
    b = Builder("keep_mongol_%d" % tier, seed=521 + tier)
    plinth(b, 5.2, 5.2, 0.5, "stone_dark", steps=2)
    zc = ger(b, 0, 0, 2.5, 2.1 + 0.2 * tier, 1.8 + 0.2 * tier, tier, z0=0.5, accent="vermilion")
    # gold band, crown finial
    b.prism((0, 0, zc - 0.05), 0.09, 0.0, 0.7, 8, "gold")
    b.ellipsoid((0, 0, zc + 0.55), (0.16, 0.16, 0.16), "gold", rings=4, segs=8, smooth=True)
    b.prism((0, 0, 0.5 + 0.1 + 1.6), 2.55, 2.55, 0.18, 14, "vermilion")
    for sx in (-1, 1):
        ger(b, sx * 3.5, -1.6, 1.0, 0.9, 0.65, door=False, z0=0.0)
    # palisade ring behind, timber posts with pointed tips
    for k in range(18):
        a = math.pi * (0.1 + 0.8 * k / 17)
        x, y = math.cos(a) * 3.0, math.sin(a) * 2.9
        b.prism((x, y, 0), 0.1, 0.1, 1.9, 6, "wood_dark")
        b.prism((x, y, 1.9), 0.1, 0.0, 0.25, 6, "wood_dark")
    # horsetail standards (tugh): nine black tassels on a pole, either side of the door
    for sx in (-1, 1):
        b.prism((sx * 2.0, -3.0, 0), 0.05, 0.05, 3.4, 6, "wood")
        b.ellipsoid((sx * 2.0, -3.0, 3.45), (0.14, 0.14, 0.14), "gold", rings=3, segs=6, smooth=True)
        for k in range(5):
            b.prism((sx * 2.0 + math.cos(k * 1.26) * 0.18, -3.0 + math.sin(k * 1.26) * 0.18, 2.7), 0.025, 0.012, 0.75, 4, "black")
    stair(b, 0, -2.5, 1.6, 0.5, steps=3)
    return finish_model(b, "keep_mongol_%d" % tier, bevel=0.015, wobble=0.012, seed=531 + tier)


# ============================================================================================ TURKISH
def arcade(b, x0, x1, y, z0, h, n, col="whitewash", arch="stone_light", segs=7, face=-1):
    """A row of pillars with arches between them (front at y)."""
    w = (x1 - x0) / n
    for i in range(n + 1):
        b.prism((x0 + i * w, y, z0), 0.12, 0.11, h, 8, col)
    for i in range(n):
        cx = x0 + (i + 0.5) * w
        voussoir_arch(b, cx, y, z0 + h - w * 0.25, w * 0.5 - 0.1, 0.1, 0.22, colours=(arch, col), segments=segs, ring=0.1)
    b.box(((x0 + x1) / 2, y, z0 + h + 0.1), (x1 - x0 + 0.3, 0.3, 0.16), arch)


def turkish_house(tier):
    b = Builder("house_turkish_%d" % tier, seed=601 + tier)
    W, D, H = 3.1 + 0.1 * tier, 2.9, 2.0 + 0.2 * tier
    plinth(b, W + 0.2, D + 0.2, 0.25, "stone", steps=1)
    b.box((0, 0, 0.25 + H / 2), (W, D, H), "whitewash")
    # corner pilasters, string course and a projecting eaves cornice
    for sx in (-1, 1):
        for sy in (-1, 1):
            b.box((sx * W / 2, sy * D / 2, 0.25 + H / 2), (0.22, 0.22, H), "stone_light")
    b.box((0, 0, 0.25 + H * 0.58), (W + 0.08, D + 0.08, 0.08), "stone_light")
    b.box((0, 0, 0.25 + H + 0.08), (W + 0.3, D + 0.3, 0.16), "stone_light")
    # arched door, tile-framed windows
    door_panel(b, 0, -D / 2 - 0.02, 0.85, 1.35, 0.25, frame="stone_light")
    voussoir_arch(b, 0, -D / 2 - 0.02, 0.25 + 1.4, 0.58, 0.2, 0.2, colours=("turquoise", "stone_light"), segments=8, ring=0.14)
    for sx in (-1, 1):
        b.box((sx * 1.0, -D / 2 - 0.04, 1.45), (0.5, 0.1, 0.78), "turquoise")
        b.box((sx * 1.0, -D / 2 - 0.07, 1.45), (0.36, 0.06, 0.64), "black")
        for k in (-1, 0, 1):
            b.box((sx * 1.0 + k * 0.12, -D / 2 - 0.1, 1.45), (0.03, 0.03, 0.64), "iron")
    # roof: a shallow hipped terracotta roof (the ordinary house) with a dome from tier 1
    top = 0.25 + H + 0.16
    if tier == 0:
        curved_hip(b, 0, 0, top, W, D, 0.85, 0.35, "tile_terracotta", ridge_len=W * 0.35, upturn=0.0, sag=0.0, steps=3, ridge_colour="stone_light")
    else:
        b.box((0, 0, top + 0.12), (W - 0.3, D - 0.3, 0.1), "stone_light")
        dome(b, 0, 0, top + 0.17, 1.0, "dome_lead" if tier == 1 else "turquoise", profile="hemi", height=0.95, n=14, finial="gold")
        for sx in (-1, 1):
            for sy in (-1, 1):
                b.prism((sx * (W / 2 - 0.1), sy * (D / 2 - 0.1), top), 0.08, 0.08, 0.35, 6, "stone_light")
                b.ellipsoid((sx * (W / 2 - 0.1), sy * (D / 2 - 0.1), top + 0.45), (0.12, 0.12, 0.14), "stone_light", rings=3, segs=6, smooth=True)
    if tier == 2:
        minaret(b, W / 2 + 0.25, D / 2 - 0.1, 0, 3.4, r=0.16, cap="turquoise", balconies=1)
    # striped awning over the door
    if tier >= 1:
        for k in range(8):
            xa = -0.9 + k * 0.225
            b.slab((xa, -D / 2 - 0.65, 2.0), (xa + 0.225, -D / 2 - 0.65, 2.0), (xa + 0.225, -D / 2 - 0.04, 2.35), (xa, -D / 2 - 0.04, 2.35), 0.03, "red" if k % 2 == 0 else "cream")
        for sx in (-1, 1):
            b.prism((sx * 0.9, -D / 2 - 0.62, 0), 0.04, 0.04, 2.0, 6, "wood")
    barrels_crates(b, -W / 2 - 0.4, -D / 2 + 0.2, 1)
    return finish_model(b, "house_turkish_%d" % tier, bevel=0.015, wobble=0.008, seed=611 + tier)


def turkish_tower(tier):
    b = Builder("tower_turkish_%d" % tier, seed=621 + tier)
    R = 1.4
    H = 5.0 + 0.8 * tier
    sides = 12
    b.prism((0, 0, 0), R + 0.4, R + 0.1, 0.7, sides, "stone_light")
    for c in range(int((H - 0.7) / 0.35)):
        b.prism((0, 0, 0.7 + c * 0.35), R - 0.03 * c / 10, R - 0.04 * (c + 1) / 10, 0.35, sides, "whitewash" if c % 3 else "stone_light", start=0.13 * (c % 2))
    door_panel(b, 0, -R + 0.02, 0.9, 1.4, 0.7, frame="stone_light")
    voussoir_arch(b, 0, -R + 0.0, 0.7 + 1.45, 0.55, 0.2, 0.2, colours=("turquoise", "stone_light"), segments=8, ring=0.12)
    for lv in range(2 + tier):
        for k in range(4):
            a = math.pi * 0.5 * k + lv * 0.5 + 0.25
            if lv == 0 and k == 3:
                continue
            b.box((math.cos(a) * (R - 0.03), math.sin(a) * (R - 0.03), 2.2 + lv * 1.2), (0.12, 0.12, 0.62), "black", rot=(0, 0, math.degrees(a)))
            b.box((math.cos(a) * (R - 0.01), math.sin(a) * (R - 0.01), 2.2 + lv * 1.2 + 0.4), (0.3, 0.2, 0.08), "stone_light", rot=(0, 0, math.degrees(a)))
    top = H
    b.prism((0, 0, top), R + 0.45, R + 0.45, 0.25, sides, "stone_light")
    # arcaded lantern gallery crowned by a pointed lead cap
    for k in range(8):
        a = 2 * math.pi * k / 8
        b.prism((math.cos(a) * (R + 0.2), math.sin(a) * (R + 0.2), top + 0.25), 0.07, 0.07, 1.1, 6, "stone_light")
    b.prism((0, 0, top + 0.25), R - 0.3, R - 0.3, 1.1, sides, "whitewash")
    b.prism((0, 0, top + 1.35), R + 0.4, R + 0.4, 0.14, sides, "stone_light")
    b.prism((0, 0, top + 1.49), R + 0.3, 0.0, 1.8, sides, "dome_lead" if tier < 2 else "turquoise")
    b.prism((0, 0, top + 3.2), 0.03, 0.0, 0.5, 5, "gold")
    banner(b, 0.0, 0.0, top + 3.4, 1.0, "red")
    return finish_model(b, "tower_turkish_%d" % tier, bevel=0.015, wobble=0.008, seed=631 + tier)


def turkish_barracks(tier):
    b = Builder("barracks_turkish_%d" % tier, seed=641 + tier)
    W, D, H = 5.2 + 0.3 * tier, 3.2, 2.2
    plinth(b, W + 0.2, D + 0.2, 0.3, "stone", steps=1)
    b.box((0, 0, 0.3 + H / 2), (W, D, H), "whitewash")
    b.box((0, 0, 0.3 + H + 0.08), (W + 0.3, D + 0.3, 0.16), "stone_light")
    # front arcade (a covered training gallery) with a central doorway
    arcade(b, -W / 2 + 0.2, W / 2 - 0.2, -D / 2 - 0.55, 0.3, 1.7, 5)
    b.box((0, -D / 2 - 0.25, 0.3 + 1.0), (W - 0.3, 0.12, 2.0), "black")
    door_panel(b, 0, -D / 2 - 0.05, 1.1, 1.5, 0.3, frame="stone_light", studs=True)
    # three domes over the hall, central one larger
    top = 0.3 + H + 0.16
    for i, (x, r) in enumerate(((-W * 0.3, 0.8), (0.0, 1.05), (W * 0.3, 0.8))):
        b.prism((x, 0.0, top), r + 0.05, r + 0.05, 0.3, 14, "whitewash")
        dome(b, x, 0.0, top + 0.3, r, "dome_lead" if (i != 1 or tier < 2) else "turquoise", profile="hemi", height=r * 0.95, n=14, finial="gold", finial_h=0.35)
    if tier >= 1:
        minaret(b, W / 2 + 0.3, D / 2 - 0.1, 0, 3.6, r=0.17, cap="tile_terracotta")
    weapon_rack(b, -W / 2 - 0.3, -D / 2 - 1.2, 5)
    dummy(b, W / 2 + 0.2, -D / 2 - 1.2)
    banner(b, -W / 2 + 0.1, D / 2 + 0.2, 0.3, 3.2, "red")
    return finish_model(b, "barracks_turkish_%d" % tier, bevel=0.015, wobble=0.008, seed=651 + tier)


def turkish_market(tier):
    """A bedesten: a domed covered bazaar hall at the back with open stalls in front and a fountain."""
    b = Builder("market_turkish_%d" % tier, seed=661 + tier)
    b.box((0, 0, 0.05), (5.9, 3.9, 0.1), "cobble")
    b.box((0, 1.0, 0.1 + 0.9), (5.0, 1.5, 1.8), "whitewash")
    b.box((0, 1.0, 1.98), (5.2, 1.7, 0.16), "stone_light")
    for x, r in ((-1.6, 0.8), (0.0, 1.0), (1.6, 0.8)):
        b.prism((x, 1.0, 2.0), r + 0.05, r + 0.05, 0.25, 12, "whitewash")
        dome(b, x, 1.0, 2.25, r, "dome_lead" if x != 0 else ("turquoise" if tier else "dome_lead"), profile="hemi", height=r * 0.95, n=12, finial="gold", finial_h=0.3)
    arcade(b, -2.3, 2.3, 0.2, 0.1, 1.6, 6)
    b.box((0, 0.4, 0.1 + 0.9), (4.6, 0.1, 1.7), "black")
    stall(b, -2.0, -1.2, 1.6, 1.0, awning=("red", "cream"), roof_h=1.9)
    stall(b, 0.1, -1.2, 1.6, 1.0, awning=("turquoise", "cream"), roof_h=1.9)
    stall(b, 2.1, -1.2, 1.4, 1.0, awning=("saffron", "cream"), roof_h=1.9)
    b.prism((0.0, -0.1, 0.1), 0.0001, 0.0001, 0.001, 4, "stone") if False else None
    b.prism((2.5, 0.0, 0.1), 0.0, 0.0, 0.0, 3, "stone") if False else None
    if tier >= 1:
        minaret(b, -2.8, 1.6, 0.1, 3.6, r=0.15, cap="tile_terracotta")
    banner(b, 2.8, 1.7, 0.1, 3.0, "red")
    barrels_crates(b, -2.6, -1.8, 2)
    return finish_model(b, "market_turkish_%d" % tier, bevel=0.015, wobble=0.008, seed=671 + tier)


def turkish_storage(tier):
    b = Builder("storage_turkish_%d" % tier, seed=681 + tier)
    W, D, H = 3.1, 3.0, 2.0 + 0.1 * tier
    b.box((0, 0, 0.15), (W + 0.2, D + 0.2, 0.3), "stone")
    b.box((0, 0, 0.3 + H / 2), (W, D, H), "stone_light" if tier == 0 else "whitewash")
    door_panel(b, 0, -D / 2 - 0.02, 1.2, 1.55, 0.3, frame="stone_dark", studs=True)
    for sx in (-1, 1):
        b.box((sx * 1.1, D / 2, 1.6), (0.25, 0.05, 0.12), "black")
    top = 0.3 + H
    b.box((0, 0, top + 0.07), (W + 0.2, D + 0.2, 0.14), "stone_light")
    dome(b, 0, 0, top + 0.14, 1.15, "dome_lead", profile="hemi", height=1.0, n=14, finial="gold", finial_h=0.3)
    for k in range(3):
        b.ellipsoid((1.3 + k * 0.3, -D / 2 - 0.5, 0.28), (0.2, 0.17, 0.26), "canvas", rings=4, segs=7, smooth=True)
    for k in range(2):
        b.prism((-1.2 - k * 0.4, -D / 2 - 0.5, 0), 0.19, 0.19, 0.55, 8, "wood_dark")
    return finish_model(b, "storage_turkish_%d" % tier, bevel=0.015, wobble=0.008, seed=691 + tier)


def turkish_woodcutter(tier):
    b = Builder("woodcutter_turkish_%d" % tier, seed=701 + tier)
    W, D, H = 3.0, 2.5, 1.8
    b.box((0, 0, 0.12), (W + 0.2, D + 0.2, 0.24), "stone")
    b.box((0, 0, 0.24 + H / 2), (W, D, H), "plaster")
    b.box((0, 0, 0.24 + H * 0.6), (W + 0.05, D + 0.05, 0.1), "wood")
    door_panel(b, -0.5, -D / 2 - 0.02, 0.9, 1.35, 0.24, frame="wood_dark")
    lattice(b, 0.8, -D / 2, 1.3, 0.5, 0.5, frame="wood_dark")
    curved_hip(b, 0, 0, 0.24 + H + 0.05, W, D, 0.9, 0.5, "tile_terracotta", ridge_len=W * 0.45, upturn=0.0, sag=0.0, steps=3, ridge_colour="wood_dark")
    chop_block(b, 1.4, -D / 2 - 0.8)
    wood_pile(b, -W / 2 - 0.8, -0.3, rows=4)
    return finish_model(b, "woodcutter_turkish_%d" % tier, bevel=0.015, wobble=0.01, seed=711 + tier)


def turkish_keep(tier):
    """A palace-mosque style fortress: central great dome on a drum, half domes, four minarets, arcaded entry."""
    b = Builder("keep_turkish_%d" % tier, seed=721 + tier)
    plinth(b, 5.6, 5.6, 0.6, "stone_light", steps=3)
    W = D = 4.4
    H = 3.0 + 0.3 * tier
    b.box((0, 0, 0.6 + H / 2), (W, D, H), "whitewash")
    for sx in (-1, 1):
        for sy in (-1, 1):
            b.box((sx * W / 2, sy * D / 2, 0.6 + H / 2), (0.3, 0.3, H), "stone_light")
    b.box((0, 0, 0.6 + H + 0.1), (W + 0.4, D + 0.4, 0.2), "stone_light")
    top = 0.6 + H + 0.2
    # drum and great dome
    b.prism((0, 0, top), 1.75, 1.75, 0.9, 16, "whitewash")
    for k in range(8):
        a = 2 * math.pi * k / 8
        b.box((math.cos(a) * 1.74, math.sin(a) * 1.74, top + 0.5), (0.2, 0.12, 0.45), "black", rot=(0, 0, math.degrees(a)))
    dome(b, 0, 0, top + 0.9, 1.85, "dome_lead" if tier < 2 else "turquoise", profile="hemi", height=1.7, n=16, finial="gold", finial_h=0.6)
    # half domes over the entrance side and corner cupolas
    b.prism((0, -D / 2 + 0.4, top), 1.0, 1.0, 0.3, 12, "whitewash")
    dome(b, 0, -D / 2 + 0.4, top + 0.3, 1.0, "dome_lead", profile="hemi", height=0.8, n=12, finial="gold", finial_h=0.3)
    for sx in (-1, 1):
        for sy in (-1, 1):
            b.prism((sx * (W / 2 - 0.1), sy * (D / 2 - 0.1), top), 0.45, 0.45, 0.4, 10, "whitewash")
            dome(b, sx * (W / 2 - 0.1), sy * (D / 2 - 0.1), top + 0.4, 0.45, "dome_lead", profile="hemi", height=0.5, n=10, finial="gold", finial_h=0.25)
    # entry: tall arched portal and arcade
    b.box((0, -D / 2 - 0.02, 0.6 + 1.2), (1.6, 0.18, 2.4), "black")
    door_panel(b, 0, -D / 2 - 0.1, 1.3, 2.0, 0.6, frame="stone_light", studs=True)
    voussoir_arch(b, 0, -D / 2 - 0.05, 0.6 + 2.2, 0.8, 0.2, 0.28, colours=("turquoise", "stone_light", "whitewash"), segments=10, ring=0.2)
    for sx in (-1.4, 1.4):
        for row in range(2 + (tier > 0)):
            b.box((sx, -D / 2 - 0.04, 1.6 + row * 1.0), (0.4, 0.1, 0.7), "turquoise")
            b.box((sx, -D / 2 - 0.07, 1.6 + row * 1.0), (0.28, 0.06, 0.58), "black")
    for sx in (-1, 1):
        for sy in (-1, 1):
            if tier == 0 and sy > 0:
                continue
            minaret(b, sx * (W / 2 + 0.5), sy * (D / 2 + 0.5), 0.0, 5.0 + 0.5 * tier, r=0.19, cap="turquoise" if tier == 2 else "tile_terracotta", balconies=2 if tier else 1)
    stair(b, 0, -D / 2 - 0.5, 2.4, 0.6, steps=3)
    banner(b, -1.2, -D / 2 - 1.2, 0.0, 3.0, "red")
    return finish_model(b, "keep_turkish_%d" % tier, bevel=0.015, wobble=0.008, seed=731 + tier)


# ============================================================================================ INDIAN
def jali(b, x, y, z, w, h, face=-1, frame="sandstone_cream"):
    b.box((x, y + face * 0.04, z), (w + 0.2, 0.12, h + 0.2), frame)
    b.box((x, y + face * 0.07, z), (w, 0.05, h), "black")
    n = int(w / 0.12)
    for i in range(n + 1):
        b.box((x - w / 2 + i * w / n, y + face * 0.1, z), (0.04, 0.04, h), frame)
    m = int(h / 0.12)
    for j in range(m + 1):
        b.box((x, y + face * 0.1, z - h / 2 + j * h / m), (w, 0.04, 0.04), frame)
    b.box((x, y + face * 0.12, z + h / 2 + 0.12), (w + 0.5, 0.18, 0.08), frame)  # chhajja (stone eave)
    b.box((x, y + face * 0.17, z + h / 2 + 0.17), (w + 0.55, 0.3, 0.05), frame)


def multifoil_arch(b, cx, y, z, half_w, colour="sandstone_cream"):
    voussoir_arch(b, cx, y, z, half_w, 0.2, 0.22, colours=(colour, "sandstone_red"), segments=9, ring=0.14)


def indian_house(tier):
    b = Builder("house_indian_%d" % tier, seed=801 + tier)
    W, D, H = 3.0 + 0.1 * tier, 2.8, 2.0 + 0.25 * tier
    plinth(b, W + 0.2, D + 0.2, 0.42, "sandstone_cream", steps=2)
    base = 0.42
    b.box((0, 0, base + H / 2), (W, D, H), "sandstone_red")
    # cream string courses and corner pilasters
    for z in (base + 0.1, base + H * 0.5, base + H - 0.08):
        b.box((0, 0, z), (W + 0.1, D + 0.1, 0.1), "sandstone_cream")
    for sx in (-1, 1):
        for sy in (-1, 1):
            b.prism((sx * W / 2, sy * D / 2, base), 0.16, 0.14, H, 8, "sandstone_cream")
    door_panel(b, 0, -D / 2 - 0.02, 0.9, 1.35, base, frame="sandstone_cream")
    multifoil_arch(b, 0, -D / 2 - 0.02, base + 1.4, 0.58)
    for sx in (-1, 1):
        jali(b, sx * 1.05, -D / 2, base + H * 0.58, 0.5, 0.7)
    top = base + H
    b.box((0, 0, top + 0.1), (W + 0.3, D + 0.3, 0.2), "sandstone_cream")
    for k in range(7):
        b.box((-W / 2 + k * W / 6, -D / 2 - 0.1, top + 0.38), (0.22, 0.14, 0.3), "sandstone_cream")
        b.box((-W / 2 + k * W / 6, D / 2 + 0.1, top + 0.38), (0.22, 0.14, 0.3), "sandstone_cream")
    chhatri(b, -W / 2 + 0.35, D / 2 - 0.35, top + 0.2, 0.75)
    if tier >= 1:
        chhatri(b, W / 2 - 0.35, D / 2 - 0.35, top + 0.2, 0.75)
        dome(b, 0, 0, top + 0.2, 0.95, "sandstone_cream", profile="onion", height=1.3, n=14, finial="gold", finial_h=0.4)
    if tier == 2:
        b.box((0, 0, top + 0.28), (1.9, 1.9, 0.16), "sandstone_cream")
        chhatri(b, -W / 2 + 0.35, -D / 2 + 0.35, top + 0.2, 0.75)
        chhatri(b, W / 2 - 0.35, -D / 2 + 0.35, top + 0.2, 0.75)
    stair(b, 0, -D / 2 - 0.35, 1.3, 0.42, colour="sandstone_cream", steps=3)
    for sx in (-1, 1):
        b.prism((sx * 1.3, -D / 2 - 0.5, 0.42), 0.35, 0.3, 0.45, 10, "terracotta") if False else None
    barrels_crates(b, W / 2 + 0.3, -D / 2 + 0.1, 1)
    return finish_model(b, "house_indian_%d" % tier, bevel=0.015, wobble=0.008, seed=811 + tier)


def indian_tower(tier):
    """Stepped sandstone tower with jharokha balconies and a chhatri crown."""
    b = Builder("tower_indian_%d" % tier, seed=821 + tier)
    plinth(b, 2.9, 2.9, 0.7, "sandstone_cream", steps=2)
    z = 0.7
    tiers = 2 + tier
    for s in range(tiers):
        w = 2.2 - 0.32 * s
        H = 1.25
        b.box((0, 0, z + H / 2), (w, w, H), "sandstone_red")
        b.box((0, 0, z + 0.06), (w + 0.12, w + 0.12, 0.12), "sandstone_cream")
        b.box((0, 0, z + H + 0.06), (w + 0.25, w + 0.25, 0.14), "sandstone_cream")
        for sx in (-1, 1):
            for sy in (-1, 1):
                b.prism((sx * w / 2, sy * w / 2, z), 0.12, 0.1, H, 8, "sandstone_cream")
        if s == 0:
            door_panel(b, 0, -w / 2 - 0.02, 0.8, 1.0, z, frame="sandstone_cream")
            multifoil_arch(b, 0, -w / 2 - 0.02, z + 1.05, 0.5)
        else:
            jali(b, 0, -w / 2, z + 0.65, 0.4, 0.5)
        z += H + 0.14
    b.box((0, 0, z + 0.08), (1.1, 1.1, 0.16), "sandstone_cream")
    chhatri(b, 0, 0, z + 0.16, 1.15)
    for sx in (-1, 1):
        for sy in (-1, 1):
            chhatri(b, sx * 0.55, sy * 0.55, z + 0.16 + 0.0, 0.0001) if False else None
    banner(b, 0.0, 0.0, z + 1.4, 1.2, "saffron")
    return finish_model(b, "tower_indian_%d" % tier, bevel=0.015, wobble=0.008, seed=831 + tier)


def indian_barracks(tier):
    b = Builder("barracks_indian_%d" % tier, seed=841 + tier)
    W, D, H = 5.2 + 0.3 * tier, 3.2, 2.2
    plinth(b, W + 0.2, D + 0.2, 0.45, "sandstone_cream", steps=2)
    base = 0.45
    b.box((0, 0, base + H / 2), (W, D, H), "sandstone_red")
    b.box((0, 0, base + H + 0.1), (W + 0.3, D + 0.3, 0.2), "sandstone_cream")
    # pillared arcade across the front
    for i in range(6):
        x = -W / 2 + 0.3 + i * (W - 0.6) / 5
        b.prism((x, -D / 2 - 0.5, base), 0.13, 0.11, 1.9, 8, "sandstone_cream")
    for i in range(5):
        cx = -W / 2 + 0.3 + (i + 0.5) * (W - 0.6) / 5
        multifoil_arch(b, cx, -D / 2 - 0.5, base + 1.55, (W - 0.6) / 10 - 0.05)
    b.box((0, -D / 2 - 0.5, base + 1.95), (W, 0.34, 0.2), "sandstone_cream")
    b.box((0, -D / 2 - 0.02, base + 1.0), (W - 0.4, 0.1, 1.8), "black")
    door_panel(b, 0, -D / 2 - 0.06, 1.1, 1.6, base, frame="sandstone_cream", studs=True)
    top = base + H + 0.2
    for k in range(9):
        b.box((-W / 2 + k * W / 8, -D / 2 - 0.12, top + 0.2), (0.24, 0.14, 0.3), "sandstone_cream")
    chhatri(b, -W / 2 + 0.4, 0.0, top, 0.8)
    chhatri(b, W / 2 - 0.4, 0.0, top, 0.8)
    dome(b, 0, 0, top, 1.0, "sandstone_cream", profile="onion", height=1.4, n=14, finial="gold", finial_h=0.4)
    weapon_rack(b, -W / 2 - 0.3, -D / 2 - 1.2, 5)
    dummy(b, W / 2 + 0.3, -D / 2 - 1.2)
    banner(b, -W / 2 + 0.1, D / 2 + 0.2, base, 3.2, "saffron")
    if tier == 2:
        for sx in (-1, 1):
            b.ellipsoid((sx * 1.6, -D / 2 - 1.5, 0.5), (0.5, 0.35, 0.45), "stone", rings=4, segs=8, smooth=True)
    return finish_model(b, "barracks_indian_%d" % tier, bevel=0.015, wobble=0.008, seed=851 + tier)


def indian_market(tier):
    """A pillared bazaar: a row of arched shop bays under a deep chhajja with a central chhatri, fountain in front."""
    b = Builder("market_indian_%d" % tier, seed=861 + tier)
    b.box((0, 0, 0.05), (5.9, 3.9, 0.1), "sandstone_cream")
    b.box((0, 1.1, 0.1 + 1.0), (5.2, 1.4, 2.0), "sandstone_red")
    b.box((0, 1.1, 2.2), (5.4, 1.6, 0.2), "sandstone_cream")
    for i in range(6):
        x = -2.5 + i * 1.0
        b.prism((x, 0.2, 0.1), 0.12, 0.1, 1.9, 8, "sandstone_cream")
        if i < 5:
            multifoil_arch(b, x + 0.5, 0.2, 1.55, 0.42)
            b.box((x + 0.5, 0.35, 0.1 + 0.8), (0.8, 0.1, 1.5), "black")
    b.box((0, 0.2, 2.05), (5.2, 0.28, 0.16), "sandstone_cream")
    for k in range(9):
        b.box((-2.6 + k * 0.65, 0.3, 2.5), (0.22, 0.16, 0.3), "sandstone_cream")
    dome(b, 0, 1.1, 2.35, 0.9, "sandstone_cream", profile="onion", height=1.2, n=14, finial="gold", finial_h=0.4)
    chhatri(b, -2.2, 1.1, 2.35, 0.7)
    chhatri(b, 2.2, 1.1, 2.35, 0.7)
    stall(b, -1.8, -1.3, 1.6, 1.0, awning=("saffron", "cream"), roof_h=1.9)
    stall(b, 0.0, -1.3, 1.6, 1.0, awning=("vermilion", "cream"), roof_h=1.9)
    stall(b, 1.9, -1.3, 1.5, 1.0, awning=("turquoise", "cream"), roof_h=1.9)
    if tier >= 1:
        b.prism((2.6, -0.3, 0.1), 0.45, 0.45, 0.5, 10, "sandstone_cream")
        b.prism((2.6, -0.3, 0.6), 0.36, 0.36, 0.04, 10, "water_blue")
    banner(b, -2.8, -0.4, 0.1, 3.0, "saffron")
    barrels_crates(b, -2.6, -1.8, 2)
    return finish_model(b, "market_indian_%d" % tier, bevel=0.015, wobble=0.008, seed=871 + tier)


def indian_storage(tier):
    b = Builder("storage_indian_%d" % tier, seed=881 + tier)
    W, D, H = 3.0, 2.9, 1.9 + 0.1 * tier
    plinth(b, W + 0.2, D + 0.2, 0.4, "sandstone_cream", steps=1)
    b.box((0, 0, 0.4 + H / 2), (W, D, H), "sandstone_red")
    door_panel(b, 0, -D / 2 - 0.02, 1.1, 1.5, 0.4, frame="sandstone_cream", studs=True)
    multifoil_arch(b, 0, -D / 2 - 0.02, 0.4 + 1.55, 0.7)
    for sx in (-1, 1):
        b.box((sx * 1.0, D / 2, 1.8), (0.3, 0.05, 0.12), "black")
    top = 0.4 + H
    b.box((0, 0, top + 0.1), (W + 0.3, D + 0.3, 0.2), "sandstone_cream")
    for k in range(7):
        b.box((-W / 2 + k * W / 6, -D / 2 - 0.1, top + 0.38), (0.2, 0.14, 0.28), "sandstone_cream")
    chhatri(b, 0, 0, top + 0.2, 0.9)
    for k in range(3):
        b.ellipsoid((1.3 + k * 0.3, -D / 2 - 0.5, 0.28), (0.2, 0.17, 0.26), "canvas", rings=4, segs=7, smooth=True)
    return finish_model(b, "storage_indian_%d" % tier, bevel=0.015, wobble=0.008, seed=891 + tier)


def indian_woodcutter(tier):
    b = Builder("woodcutter_indian_%d" % tier, seed=901 + tier)
    W, D, H = 3.0, 2.5, 1.8
    b.box((0, 0, 0.18), (W + 0.2, D + 0.2, 0.36), "sandstone_cream")
    b.box((0, 0, 0.36 + H / 2), (W, D, H), "sandstone_red")
    door_panel(b, -0.5, -D / 2 - 0.02, 0.9, 1.35, 0.36, frame="sandstone_cream")
    jali(b, 0.8, -D / 2, 1.5, 0.45, 0.5)
    top = 0.36 + H
    b.box((0, 0, top + 0.08), (W + 0.3, D + 0.3, 0.16), "sandstone_cream")
    # thatched veranda roof over the yard side
    for sx in (-1, 1):
        b.prism((sx * 1.2, -D / 2 - 1.2, 0), 0.07, 0.07, 1.9, 6, "wood")
    b.slab((-1.4, -D / 2 - 1.3, 1.9), (1.4, -D / 2 - 1.3, 1.9), (1.4, -D / 2 - 0.1, 2.25), (-1.4, -D / 2 - 0.1, 2.25), 0.1, "straw")
    chop_block(b, 1.3, -D / 2 - 0.8)
    wood_pile(b, -W / 2 - 0.8, -0.3, rows=4)
    return finish_model(b, "woodcutter_indian_%d" % tier, bevel=0.015, wobble=0.01, seed=911 + tier)


def indian_keep(tier):
    """A fort-palace: battered sandstone walls, corner bastions with chhatris, a great arched gate and a central onion dome."""
    b = Builder("keep_indian_%d" % tier, seed=921 + tier)
    plinth(b, 5.6, 5.6, 0.7, "sandstone_cream", steps=3)
    W = D = 4.4
    H = 3.1 + 0.3 * tier
    base = 0.7
    b.box((0, 0, base + H / 2), (W, D, H), "sandstone_red")
    for z in (base + 0.9, base + 1.9, base + H - 0.1):
        b.box((0, 0, z), (W + 0.12, D + 0.12, 0.12), "sandstone_cream")
    for sx in (-1, 1):
        for sy in (-1, 1):
            tx, ty = sx * (W / 2), sy * (D / 2)
            b.prism((tx, ty, 0.2), 0.8, 0.7, H + 0.7, 12, "sandstone_red")
            b.prism((tx, ty, base + H), 0.9, 0.9, 0.2, 12, "sandstone_cream")
            chhatri(b, tx, ty, base + H + 0.2, 0.9, dome_colour="sandstone_cream")
    # great gate
    b.box((0, -D / 2 - 0.04, base + 1.3), (1.8, 0.2, 2.6), "black")
    door_panel(b, 0, -D / 2 - 0.12, 1.5, 2.1, base, frame="sandstone_cream", studs=True)
    multifoil_arch(b, 0, -D / 2 - 0.06, base + 2.3, 0.9)
    for sx in (-1.5, 1.5):
        jali(b, sx, -D / 2 - 0.15, base + 2.0, 0.5, 0.8)
    top = base + H
    b.box((0, 0, top + 0.1), (W + 0.3, D + 0.3, 0.2), "sandstone_cream")
    for k in range(10):
        for sgn in (-1, 1):
            b.box((-2.0 + k * 0.45, sgn * (D / 2 + 0.1), top + 0.38), (0.26, 0.14, 0.32), "sandstone_cream")
    b.prism((0, 0, top + 0.2), 1.35, 1.35, 0.9, 16, "sandstone_cream")
    for k in range(8):
        a = 2 * math.pi * k / 8
        b.box((math.cos(a) * 1.34, math.sin(a) * 1.34, top + 0.7), (0.2, 0.12, 0.4), "black", rot=(0, 0, math.degrees(a)))
    dome(b, 0, 0, top + 1.1, 1.45, "sandstone_cream" if tier < 2 else "imperial", profile="onion", height=2.3, n=16, finial="gold", finial_h=0.7)
    stair(b, 0, -D / 2 - 0.6, 2.6, 0.7, colour="sandstone_cream", steps=4)
    banner(b, -1.4, -D / 2 - 1.4, 0, 3.2, "saffron")
    banner(b, 1.4, -D / 2 - 1.4, 0, 3.2, "saffron", flag_w=-0.7)
    for sx in (-1, 1):
        b.ellipsoid((sx * 2.0, -D / 2 - 1.2, 0.5), (0.45, 0.6, 0.5), "stone", rings=4, segs=8, smooth=True)
    return finish_model(b, "keep_indian_%d" % tier, bevel=0.018, wobble=0.01, seed=931 + tier)


MAKERS = {
    "chinese": dict(house=chinese_house, tower=chinese_tower, barracks=chinese_barracks, market=chinese_market, storage=chinese_storage, woodcutter=chinese_woodcutter, keep=chinese_keep),
    "mongol": dict(house=mongol_house, tower=mongol_tower, barracks=mongol_barracks, market=mongol_market, storage=mongol_storage, woodcutter=mongol_woodcutter, keep=mongol_keep),
    "turkish": dict(house=turkish_house, tower=turkish_tower, barracks=turkish_barracks, market=turkish_market, storage=turkish_storage, woodcutter=turkish_woodcutter, keep=turkish_keep),
    "indian": dict(house=indian_house, tower=indian_tower, barracks=indian_barracks, market=indian_market, storage=indian_storage, woodcutter=indian_woodcutter, keep=indian_keep),
}


def main():
    args = sys.argv[1:]
    civs = [a for a in args if a in MAKERS] or list(MAKERS)
    kinds = [a for a in args if a not in MAKERS] or ["house", "tower", "barracks", "market", "storage", "woodcutter", "keep"]
    os.makedirs(OUT, exist_ok=True)
    for civ in civs:
        for kind in kinds:
            for tier in range(3):
                reset_scene()
                obj = MAKERS[civ][kind](tier)
                tris, verts = mesh_stats(obj)
                print("STATS %s %s tier %d tris=%d" % (kind, civ, tier, tris), flush=True)
                export_glb([obj], os.path.join(OUT, "%s_%s_%d.glb" % (kind, civ, tier)))


if __name__ == "__main__":
    main()
