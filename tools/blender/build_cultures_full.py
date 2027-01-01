"""One distinct model per building type and culture (three tiers each): granary, warehouse, bakery, smithy, armory,
fishing hut, hunting lodge, quarry, iron mine, gold mine, tavern, trading post, merchant house, archery range, stable,
siege workshop, guard post, shipyard and dock. Each building has its own silhouette and working props (stilted bin,
domed oven, open forge, target butts, stalls with horse heads, trebuchet, slipway with a hull under construction...),
dressed in its culture's architecture (Chinese terraced halls and curved tile roofs, Mongol felt and timber, Turkish
whitewash, domes and terracotta, Indian red sandstone, chhatris and merlons).

    python3 tools/blender/build_cultures_full.py [chinese|mongol|turkish|indian] [kind ...]

Footprints: 2 x 2 cells = 4 m, 3 x 2 = 6 x 4 m, 3 x 3 = 6 m, 2 x 3 = 4 x 6 m. Front faces Blender -Y.
"""
import math
import os
import sys

sys.path.insert(0, os.path.dirname(__file__))
from build_cultures import *  # noqa: E402,F403
from build_cultures import OUT, ger, jali, multifoil_arch, arcade  # noqa: E402

CIVS = ("chinese", "mongol", "turkish", "indian")
WALL = dict(chinese="whitewash", mongol="plank", turkish="whitewash", indian="sandstone_red")
FRAME = dict(chinese="vermilion", mongol="wood_dark", turkish="stone_light", indian="sandstone_cream")
ACCENT = dict(chinese="vermilion", mongol="turquoise", turkish="turquoise", indian="saffron")


# ============================================================================================ small props
def sack(b, x, y, colour="canvas", s=1.0, z=0.0):
    b.ellipsoid((x, y, z + 0.22 * s), (0.2 * s, 0.17 * s, 0.24 * s), colour, rings=4, segs=7, smooth=True)


def crate(b, x, y, z=0.0, s=0.42):
    b.box((x, y, z + s / 2), (s, s, s), "plank")
    b.box((x, y, z + s / 2), (s + 0.02, s * 0.15, s + 0.02), "wood_dark")


def barrel(b, x, y, z=0.0, s=1.0):
    b.prism((x, y, z), 0.17 * s, 0.17 * s, 0.5 * s, 8, "wood_dark")
    b.prism((x, y, z + 0.17 * s), 0.18 * s, 0.18 * s, 0.05, 8, "iron")


def hay_bale(b, x, y, z=0.0, yaw=0.0):
    b.box((x, y, z + 0.2), (0.62, 0.42, 0.4), "hay", rot=(0, 0, yaw))


def fence(b, x0, x1, y, h=0.85, colour="wood"):
    n = max(2, int(abs(x1 - x0) / 0.55))
    for i in range(n + 1):
        b.prism((x0 + (x1 - x0) * i / n, y, 0), 0.04, 0.035, h, 5, colour)
    for z in (0.3, 0.62):
        b.box(((x0 + x1) / 2, y, z), (abs(x1 - x0), 0.05, 0.05), colour)


def ladder(b, x, y, h, lean=0.25):
    for sx in (-1, 1):
        b.beam((x + sx * 0.22, y - lean, 0.0), (x + sx * 0.22, y, h), 0.035, 0.035, "wood")
    for k in range(int(h / 0.3)):
        t = (k + 1) * 0.3 / h
        b.box((x, y - lean * (1 - t), t * h), (0.44, 0.04, 0.04), "wood")


def lantern(b, x, y, z, colour="red", r=0.13):
    b.ellipsoid((x, y, z), (r, r, r * 1.3), colour, rings=3, segs=6, smooth=True)
    b.box((x, y, z + r * 1.4), (r * 1.2, r * 1.2, 0.03), "black")


def sign_board(b, x, y, z, w, h, colour, face_col="cream"):
    b.beam((x - w * 0.9, y, z + h / 2 + 0.2), (x + 0.02, y, z + h / 2 + 0.2), 0.04, 0.04, "iron")
    b.box((x - w / 2 - 0.3, y, z), (w, 0.05, h), colour)
    b.box((x - w / 2 - 0.3, y - 0.03, z), (w * 0.6, 0.03, h * 0.35), face_col)


def chimney(b, x, y, z, h, colour="stone", cap="stone_dark", w=0.55):
    b.box((x, y, z + h / 2), (w, w, h), colour)
    b.box((x, y, z + h + 0.06), (w + 0.15, w + 0.15, 0.12), cap)
    b.box((x, y, z + h + 0.14), (w * 0.55, w * 0.55, 0.05), "black")


def boat(b, x, y, z=0.0, L=2.4, Wd=0.8, colour="wood_dark", sail=False, yaw=0.0):
    b.ellipsoid((x, y, z + 0.28), (L / 2, Wd / 2, 0.3), colour, rings=4, segs=10, smooth=True)
    b.ellipsoid((x, y, z + 0.42), (L / 2 * 0.82, Wd / 2 * 0.78, 0.16), "wood", rings=3, segs=8, smooth=True)
    for k in (-1, 0, 1):
        b.box((x + k * L * 0.22, y, z + 0.5), (0.06, Wd * 0.8, 0.05), "plank")
    b.beam((x - L / 2 - 0.05, y, z + 0.42), (x - L / 2 - 0.3, y, z + 0.7), 0.04, 0.03, colour)
    if sail:
        b.prism((x, y, z + 0.4), 0.04, 0.03, 2.0, 6, "wood")
        b.slab((x + 0.05, y, z + 0.8), (x + 0.05, y, z + 2.2), (x + 0.85, y, z + 0.9), (x + 0.85, y, z + 0.8), 0.02, "canvas")


def net_frame(b, x, y, w=1.6, h=1.3):
    for sx in (-1, 1):
        b.prism((x + sx * w / 2, y, 0), 0.04, 0.04, h + 0.2, 5, "wood")
    b.box((x, y, h + 0.15), (w, 0.05, 0.05), "wood")
    for i in range(7):
        b.box((x - w / 2 + (i + 0.5) * w / 7, y, h * 0.55), (0.02, 0.02, h * 0.9), "rope")
    for j in range(5):
        b.box((x, y, 0.15 + j * h / 5), (w, 0.02, 0.02), "rope")
    for i in range(3):
        b.ellipsoid((x - 0.4 + i * 0.4, y - 0.04, 0.12), (0.07, 0.04, 0.05), "steel", rings=3, segs=5)


def fish_rack(b, x, y, w=1.3):
    for sx in (-1, 1):
        b.prism((x + sx * w / 2, y, 0), 0.04, 0.04, 1.2, 5, "wood")
    b.box((x, y, 1.15), (w, 0.05, 0.05), "wood")
    b.box((x, y, 0.7), (w, 0.05, 0.05), "wood")
    for i in range(5):
        b.ellipsoid((x - w * 0.4 + i * w * 0.2, y, 0.95 if i % 2 else 0.5), (0.05, 0.02, 0.17), "steel", rings=3, segs=5)


def antlers(b, x, y, z, s=1.0, yaw=0.0):
    b.ellipsoid((x, y, z), (0.16 * s, 0.1 * s, 0.13 * s), "skin_light", rings=3, segs=6, smooth=True)
    for sx in (-1, 1):
        b.beam((x + sx * 0.08 * s, y, z + 0.08 * s), (x + sx * 0.5 * s, y, z + 0.5 * s), 0.03, 0.02, "hay")
        b.beam((x + sx * 0.3 * s, y, z + 0.3 * s), (x + sx * 0.6 * s, y, z + 0.28 * s), 0.02, 0.015, "hay")
        b.beam((x + sx * 0.4 * s, y, z + 0.4 * s), (x + sx * 0.45 * s, y, z + 0.7 * s), 0.02, 0.015, "hay")


def hide_frame(b, x, y, w=1.1, h=1.2, colour="leather"):
    for sx in (-1, 1):
        b.prism((x + sx * w / 2, y, 0), 0.035, 0.035, h + 0.2, 5, "wood")
    b.box((x, y, h + 0.15), (w, 0.05, 0.05), "wood")
    b.box((x, y, 0.15), (w, 0.05, 0.05), "wood")
    b.box((x, y, h / 2 + 0.15), (w * 0.85, 0.03, h * 0.8), colour)
    for sx in (-1, 1):
        b.box((x + sx * w * 0.44, y - 0.02, h / 2 + 0.15), (0.03, 0.02, h * 0.82), "rope")


def target(b, x, y, z=0.0, r=0.5):
    b.prism((x, y, z + 0.0), 0.05, 0.05, r * 2 + 0.3, 5, "wood") if False else None
    for sx in (-1, 1):
        b.beam((x + sx * r * 0.7, y + 0.25, z), (x + sx * r * 0.25, y + 0.05, z + r * 1.5), 0.04, 0.035, "wood")
    for k, (rr, col) in enumerate(((r, "straw"), (r * 0.78, "white"), (r * 0.56, "red"), (r * 0.34, "white"), (r * 0.16, "red"))):
        b.prism((x, y - 0.04 * k, z + r * 1.5), rr, rr, 0.06 + 0.02 * (4 - k), 12, col, rot=(90, 0, 0))


def horse_head(b, x, y, z, colour="wood_dark"):
    b.ellipsoid((x, y, z), (0.17, 0.3, 0.2), colour, rings=4, segs=7, smooth=True)
    b.ellipsoid((x, y - 0.3, z - 0.07), (0.11, 0.2, 0.12), colour, rings=3, segs=6, smooth=True)
    for sx in (-1, 1):
        b.prism((x + sx * 0.09, y + 0.1, z + 0.14), 0.04, 0.0, 0.17, 4, colour)
    b.beam((x, y + 0.2, z - 0.05), (x, y + 0.55, z - 0.6), 0.16, 0.22, colour)


def horse(b, x, y, z=0.0, colour="wood_dark", yaw=0.0):
    b.ellipsoid((x, y, z + 0.95), (0.7, 0.26, 0.34), colour, rings=4, segs=9, smooth=True)
    for sx in (-1, 1):
        for sy in (-1, 1):
            b.prism((x + sx * 0.48, y + sy * 0.14, z), 0.05, 0.04, 0.78, 5, colour)
    b.beam((x + 0.55, y, z + 1.05), (x + 0.85, y, z + 1.45), 0.14, 0.1, colour)
    b.ellipsoid((x + 0.95, y, z + 1.5), (0.22, 0.1, 0.12), colour, rings=3, segs=6, smooth=True)
    b.beam((x - 0.65, y, z + 1.0), (x - 0.85, y, z + 0.55), 0.06, 0.03, "black")


def trebuchet(b, x, y, s=1.0):
    for sx in (-1, 1):
        b.beam((x + sx * 0.6 * s, y - 0.7 * s, 0), (x + sx * 0.08 * s, y, 2.6 * s), 0.09, 0.07, "wood")
        b.beam((x + sx * 0.6 * s, y + 0.7 * s, 0), (x + sx * 0.08 * s, y, 2.6 * s), 0.09, 0.07, "wood")
        b.box((x + sx * 0.6 * s, y, 0.08), (0.12, 1.6 * s, 0.12), "wood_dark")
    b.box((x, y, 0.06), (1.2 * s, 0.14, 0.1), "wood_dark")
    b.beam((x - 0.5 * s, y, 2.6 * s), (x + 0.5 * s, y, 2.6 * s), 0.06, 0.06, "iron")
    b.beam((x, y - 2.0 * s, 1.0 * s), (x, y + 0.7 * s, 2.7 * s), 0.08, 0.06, "wood")          # throwing arm
    b.box((x, y + 0.75 * s, 2.25 * s), (0.6 * s, 0.5 * s, 0.6 * s), "stone_dark")                # counterweight
    b.beam((x, y - 2.0 * s, 1.0 * s), (x, y - 2.4 * s, 0.5 * s), 0.02, 0.02, "rope")
    b.ellipsoid((x, y - 2.45 * s, 0.4 * s), (0.22, 0.22, 0.2), "stone", rings=3, segs=6)
    for sx in (-1, 1):
        b.prism((x + sx * 0.66 * s, y + 0.9 * s, 0.32), 0.3, 0.3, 0.07, 10, "wood_dark", rot=(0, 90, 0))


def crane(b, x, y, h=3.0, reach=1.6, face=-1):
    b.beam((x, y, 0), (x, y, h), 0.11, 0.09, "wood")
    b.beam((x, y, h), (x + reach, y, h - 0.25), 0.09, 0.07, "wood")
    b.beam((x, y, h * 0.5), (x + reach * 0.6, y, h - 0.15), 0.05, 0.04, "wood_dark")
    b.beam((x + reach, y, h - 0.28), (x + reach, y, h - 1.4), 0.015, 0.015, "rope")
    b.box((x + reach, y, h - 1.5), (0.3, 0.3, 0.3), "stone_light")


def cart(b, x, y, z=0.0, colour="wood"):
    b.box((x, y, z + 0.5), (1.3, 0.8, 0.18), colour)
    for sy in (-1, 1):
        b.prism((x - 0.35, y + sy * 0.5, z + 0.36), 0.36, 0.36, 0.06, 10, "wood_dark", rot=(90, 0, 0))
        b.prism((x + 0.35, y + sy * 0.5, z + 0.36), 0.36, 0.36, 0.06, 10, "wood_dark", rot=(90, 0, 0))


def ore_cart(b, x, y, ore="iron_ore"):
    b.box((x, y, 0.42), (0.9, 0.6, 0.35), "iron")
    for k in range(5):
        b.ellipsoid((x - 0.3 + k * 0.15, y + (k % 2) * 0.1 - 0.05, 0.68), (0.1, 0.1, 0.09), ore, rings=3, segs=5)
    for sy in (-1, 1):
        b.prism((x - 0.3, y + sy * 0.32, 0.18), 0.17, 0.17, 0.05, 8, "wood_dark", rot=(90, 0, 0))
        b.prism((x + 0.3, y + sy * 0.32, 0.18), 0.17, 0.17, 0.05, 8, "wood_dark", rot=(90, 0, 0))


def rails(b, y0, y1, x=0.0, gap=0.6):
    for sx in (-1, 1):
        b.box((x + sx * gap / 2, (y0 + y1) / 2, 0.04), (0.05, abs(y1 - y0), 0.05), "iron")
    n = int(abs(y1 - y0) / 0.4)
    for k in range(n):
        b.box((x, y1 + (y0 - y1) * k / n, 0.02), (gap + 0.3, 0.08, 0.04), "wood_dark")


def anvil(b, x, y):
    b.box((x, y, 0.2), (0.3, 0.3, 0.4), "wood_dark")
    b.box((x, y, 0.46), (0.55, 0.22, 0.14), "iron")
    b.prism((x + 0.32, y, 0.44), 0.05, 0.02, 0.2, 5, "iron", rot=(0, 90, 0))


# ============================================================================================ culture shell
def base(b, civ, W, D):
    """Footing per culture; returns the z of the floor."""
    if civ == "chinese":
        plinth(b, W + 0.3, D + 0.3, 0.3, "stone_light", steps=1)
        return 0.3
    if civ == "mongol":
        b.box((0, 0, 0.06), (W + 0.16, D + 0.16, 0.12), "stone_dark")
        return 0.12
    if civ == "turkish":
        b.box((0, 0, 0.12), (W + 0.2, D + 0.2, 0.24), "stone")
        return 0.24
    plinth(b, W + 0.2, D + 0.2, 0.36, "sandstone_cream", steps=1)
    return 0.36


def door(b, civ, x, y, z0, w=0.9, h=1.35):
    fr = FRAME[civ]
    door_panel(b, x, y, w, h, z0, frame=fr, studs=civ in ("turkish", "indian"))
    if civ == "turkish":
        voussoir_arch(b, x, y, z0 + h + 0.02, w / 2 + 0.08, 0.2, 0.2, colours=("turquoise", "stone_light"), segments=7, ring=0.1)
    elif civ == "indian":
        multifoil_arch(b, x, y, z0 + h + 0.02, w / 2 + 0.1)


def shell(b, civ, W, D, H, tier, z0=None, open_front=False, door_x=-0.0, door_w=0.9, door_h=None, windows=True, wall=None):
    """Walls, trim, door and windows for one culture. Returns z of the wall top."""
    z0 = base(b, civ, W, D) if z0 is None else z0
    col = wall or WALL[civ]
    if open_front:
        b.box((0, D / 2 - 0.1, z0 + H / 2), (W, 0.2, H), col)
        for sx in (-1, 1):
            b.box((sx * (W / 2 - 0.1), 0, z0 + H / 2), (0.2, D, H), col)
    else:
        b.box((0, 0, z0 + H / 2), (W, D, H), col)
    top = z0 + H
    fr = FRAME[civ]
    if civ == "chinese":
        for sx in (-1, 1):
            for sy in (-1, 1):
                b.prism((sx * W / 2, sy * D / 2, z0), 0.09, 0.08, H, 8, "vermilion")
        b.box((0, -D / 2 - 0.04, top - 0.07), (W + 0.16, 0.12, 0.14), "vermilion")
        b.box((0, 0, top + 0.04), (W + 0.22, D + 0.22, 0.1), "vermilion")
    elif civ == "mongol":
        for k in range(4):
            b.box((-W / 2 + (k + 0.5) * W / 4, -D / 2 - 0.02, z0 + H / 2), (0.08, 0.05, H), "wood")
        b.box((0, -D / 2 - 0.03, z0 + H * 0.62), (W, 0.06, 0.08), ACCENT["mongol"])
        b.box((0, -D / 2 - 0.03, top - 0.05), (W + 0.1, 0.08, 0.1), "wood_dark")
    elif civ == "turkish":
        b.box((0, 0, top + 0.07), (W + 0.25, D + 0.25, 0.14), "stone_light")
        b.box((0, -D / 2 - 0.02, top - 0.12), (W, 0.05, 0.1), "turquoise")
    else:
        b.box((0, 0, top + 0.08), (W + 0.3, D + 0.3, 0.16), "sandstone_cream")
        top += 0.16
    if not open_front:
        dh = door_h or min(1.4, H - 0.4)
        door(b, civ, door_x, -D / 2 - 0.02, z0, door_w, dh)
        if windows and W > 2.6:
            wx = W * 0.3 if door_x <= 0 else -W * 0.3
            if civ == "chinese":
                lattice(b, wx, -D / 2, z0 + H * 0.55, 0.5, 0.55, frame="vermilion")
            elif civ == "indian":
                jali(b, wx, -D / 2, z0 + H * 0.58, 0.45, 0.5)
            elif civ == "turkish":
                b.box((wx, -D / 2 - 0.03, z0 + H * 0.58), (0.4, 0.08, 0.6), "turquoise")
                b.box((wx, -D / 2 - 0.05, z0 + H * 0.58), (0.28, 0.06, 0.48), "black")
            else:
                lattice(b, wx, -D / 2, z0 + H * 0.58, 0.45, 0.45, frame="wood_dark")
    return top


def roof(b, civ, W, D, z, tier, rise=1.0, over=0.5, cx=0.0, cy=0.0, gable_axis="x"):
    """Culture roof on a wall top at z; returns the z of the roof top."""
    if civ == "chinese":
        return curved_hip(b, cx, cy, z + 0.08, W, D, rise, over + 0.1, "tile_jade" if tier == 2 else "tile_grey", ridge_len=W * 0.5, upturn=0.15, sag=0.05, steps=5)
    if civ == "turkish":
        return curved_hip(b, cx, cy, z + 0.14, W, D, rise * 0.9, over, "tile_terracotta", ridge_len=W * 0.45, upturn=0.0, sag=0.0, steps=3, ridge_colour="wood_dark")
    if civ == "mongol":
        zr = z + rise
        col = "felt"
        roof_slope(b, cx - W / 2 - over, cx + W / 2 + over, (cy - D / 2 - over, z), (cy, zr), 0.08, col, steps=4, flare=1.0)
        roof_slope(b, cx - W / 2 - over, cx + W / 2 + over, (cy + D / 2 + over, z), (cy, zr), 0.08, col, steps=4, flare=1.0)
        for sx in (-1, 1):
            gable_end(b, cx + sx * W / 2, D / 2 + over * 0.2, z, zr, 0.12, "plank")
        b.beam((cx - W / 2 - over, cy, zr + 0.03), (cx + W / 2 + over, cy, zr + 0.03), 0.1, 0.1, "wood_dark")
        # rope-bound ribs down each felt slope and a painted eave board, so the roof reads as felt over poles
        nrib = max(4, int((W + 2 * over) / 0.7))
        for k in range(nrib + 1):
            x = cx - W / 2 - over + k * (W + 2 * over) / nrib
            for sy in (-1, 1):
                b.beam((x, cy + sy * (D / 2 + over), z + 0.02), (x, cy, zr + 0.05), 0.035, 0.03, "wood_dark")
        for sy in (-1, 1):
            b.box((cx, cy + sy * (D / 2 + over), z - 0.02), (W + 2 * over, 0.07, 0.14), ACCENT["mongol"])
        for sx in (-1, 1):
            b.prism((cx + sx * (W / 2 + over), cy, zr - 0.05), 0.05, 0.0, 0.3, 4, "iron")
        return zr
    for k in range(int(W / 0.6) + 1):
        b.box((cx - W / 2 + k * 0.6, cy - D / 2 - 0.1, z + 0.3), (0.2, 0.14, 0.26), "sandstone_cream")
    return z


def dome_or_roof(b, civ, W, D, z, tier, rise=1.0, r=None):
    """Turkish/Indian buildings carry a dome; Chinese and Mongol a roof."""
    if civ in ("turkish", "indian"):
        rr = r or min(W, D) * 0.4
        col = "dome_lead" if civ == "turkish" and tier < 2 else ("turquoise" if civ == "turkish" else "sandstone_cream")
        dome(b, 0, 0, z + (0.14 if civ == "turkish" else 0.16), rr, col, profile="hemi" if civ == "turkish" else "onion", height=rise, n=12, finial="gold", finial_h=0.25)
        return z + rise
    return roof(b, civ, W, D, z, tier, rise)


def finish(b, kind, civ, tier, seed):
    return finish_model(b, "%s_%s_%d" % (kind, civ, tier), bevel=0.014, wobble=0.01, seed=seed + tier)


def dress(b, civ, tier, x, y, h=2.6):
    """Tier dressing: a banner from the second age, a brazier/lantern pair from the third."""
    if tier >= 1:
        banner(b, x, y, 0, h, ACCENT[civ] if civ != "chinese" else "imperial")
    if tier >= 2:
        lantern(b, x + 0.0, y - 0.5, 1.6, "red" if civ in ("chinese", "turkish") else "saffron")


# ============================================================================================ buildings
def granary(civ, tier):
    b = Builder("granary_%s_%d" % (civ, tier), seed=1201 + tier)
    H = 1.4 + 0.1 * tier
    if civ == "chinese":       # square bin on stone-footed posts, wide curved roof, ladder
        for sx in (-1, 1):
            for sy in (-1, 0, 1):
                b.box((sx * 1.2, sy * 1.0, 0.1), (0.3, 0.3, 0.2), "stone")
                b.prism((sx * 1.2, sy * 1.0, 0.2), 0.1, 0.09, 1.0, 8, "vermilion")
        b.box((0, 0, 1.25), (2.9, 2.5, 0.12), "wood_dark")
        b.box((0, 0, 1.31 + H / 2), (2.5, 2.2, H), "plank")
        for k in range(6):
            b.box((-1.0 + k * 0.4, -1.12, 1.31 + H / 2), (0.05, 0.04, H), "wood_dark")
        door_panel(b, 0, -1.12, 0.8, 0.9, 1.31, frame="vermilion")
        roof(b, civ, 2.5, 2.2, 1.31 + H, tier, rise=1.1, over=0.5)
        ladder(b, 1.0, -1.35, 1.3)
        sack(b, -1.2, -1.6); sack(b, -0.85, -1.7, s=0.9)
    elif civ == "mongol":     # round felt-and-wood bin on a timber platform, cone roof
        for k in range(8):
            a = k * math.pi / 4
            b.prism((math.cos(a) * 1.15, math.sin(a) * 1.15, 0), 0.08, 0.07, 1.0, 6, "wood")
        b.prism((0, 0, 1.0), 1.4, 1.4, 0.12, 14, "plank")
        b.prism((0, 0, 1.12), 1.15, 1.15, H, 14, "felt")
        for k in range(3):
            b.prism((0, 0, 1.3 + k * 0.4), 1.18, 1.18, 0.05, 14, "wood_dark")
        b.prism((0, 0, 1.12 + H), 1.4, 0.04, 1.0, 14, "felt")
        b.box((0, -1.17, 1.6), (0.6, 0.06, 0.9), "wood_dark")
        ladder(b, 0.0, -1.7, 1.15, lean=0.5)
        sack(b, 1.5, -1.3); sack(b, 1.85, -1.1, s=0.9)
    elif civ == "turkish":    # tall round stone silo with buttress bands, ramp door, small conical cap
        b.prism((0, 0, 0.24), 1.35, 1.3, 2.6 + 0.2 * tier, 16, "stone_light")
        for k in range(3):
            b.prism((0, 0, 0.7 + k * 0.8), 1.4, 1.4, 0.1, 16, "stone")
        for k in range(8):
            a = k * math.pi / 4
            b.box((math.cos(a) * 1.3, math.sin(a) * 1.3, 1.4), (0.18, 0.18, 2.4), "stone", rot=(0, 0, math.degrees(a)))
        b.prism((0, 0, 0.24 + 2.6 + 0.2 * tier), 1.5, 1.5, 0.12, 16, "stone_light")
        b.prism((0, 0, 0.36 + 2.6 + 0.2 * tier), 1.45, 0.04, 0.9, 16, "tile_terracotta")
        b.box((0, -1.32, 0.9), (0.7, 0.1, 1.2), "black")
        door_panel(b, 0, -1.4, 0.8, 1.1, 0.3, frame="stone_dark", studs=True)
        for k in range(5):
            b.box((0, -1.6 - k * 0.2, 0.05 + (4 - k) * 0.05), (0.6, 0.3, 0.1 + (4 - k) * 0.1), "stone")
        sack(b, 1.7, -1.0); sack(b, 1.5, -1.4, s=0.9)
    else:                     # two clay kothi bins under straw caps on a sandstone plinth
        plinth(b, 3.4, 2.4, 0.4, "sandstone_cream", steps=1)
        for sx, r in ((-0.85, 0.9), (0.95, 0.75)):
            b.ellipsoid((sx, 0.1, 0.4 + r * 1.0), (r, r, r * 1.15), "sandstone_red", rings=5, segs=10, smooth=True)
            b.prism((sx, 0.1, 0.4 + r * 2.0), r * 0.5, r * 0.2, 0.16, 10, "sandstone_cream")
            b.prism((sx, 0.1, 0.4 + r * 2.0 + 0.1), r * 0.75, 0.04, r * 0.9, 10, "straw")
            b.box((sx, 0.1 - r * 0.95, 0.4 + r * 0.9), (0.45, 0.08, 0.5), "black")
        b.box((0, 0.2, 0.4 + 0.3), (0.25, 1.5, 0.6), "sandstone_red")
        sack(b, 0.2, -1.5); sack(b, 0.55, -1.6, s=0.9)
    dress(b, civ, tier, -1.8, -1.5)
    return finish(b, "granary", civ, tier, 1211)


def warehouse(civ, tier):
    b = Builder("warehouse_%s_%d" % (civ, tier), seed=1221 + tier)
    W, D, H = 5.4, 3.3, 1.7 + 0.1 * tier
    if civ == "chinese":       # long hall with a double roof and two bay doors
        top = shell(b, civ, W, D, H, tier, door_x=-1.4, door_w=1.0, windows=False)
        door(b, civ, 1.4, -D / 2 - 0.02, 0.3, 1.0, 1.3)
        roof(b, civ, W, D, top, tier, rise=1.2, over=0.5)
    elif civ == "mongol":      # open-sided felt pavilion on posts, stacked bales and cart
        z0 = base(b, civ, W, D)
        for sx in (-1, 0, 1):
            for sy in (-1, 1):
                b.prism((sx * W / 2.05, sy * D / 2.1, z0), 0.09, 0.08, H, 6, "wood")
        b.box((0, D / 2 - 0.1, z0 + H / 2), (W, 0.16, H), "plank")
        roof(b, civ, W, D, z0 + H, tier, rise=1.3, over=0.5)
        for k in range(5):
            b.ellipsoid((-2.0 + (k % 3) * 0.55, 0.9 - (k // 3) * 0.5, z0 + 0.3), (0.3, 0.22, 0.28), "felt", rings=4, segs=8, smooth=True)
        b.box((1.3, 0.5, z0 + 0.35), (0.9, 0.9, 0.7), "plank")
        cart(b, 1.6, -2.0)
    elif civ == "turkish":     # stone han: row of three small domes over barrel bays
        top = shell(b, civ, W, D, H, tier, door_x=0.0, door_w=1.3, door_h=1.5, windows=False)
        for i, x in enumerate((-1.8, 0.0, 1.8)):
            b.prism((x, 0, top + 0.14), 0.85, 0.85, 0.22, 12, "whitewash")
            dome(b, x, 0, top + 0.36, 0.85, "dome_lead" if (i != 1 or tier < 2) else "turquoise", profile="hemi", height=0.7, n=12, finial="gold", finial_h=0.2)
        for sx in (-1, 1):
            b.box((sx * 1.95, -D / 2 - 0.03, 1.2), (0.5, 0.08, 0.5), "turquoise")
            b.box((sx * 1.95, -D / 2 - 0.05, 1.2), (0.36, 0.06, 0.36), "black")
    else:                      # sandstone warehouse with an arcaded front and corner chhatris
        top = shell(b, civ, W, D, H, tier, door_x=0.0, door_w=1.3, door_h=1.5, windows=False)
        for x in (-W / 2 + 0.5, W / 2 - 0.5):
            chhatri(b, x, 0, top, 0.85)
        for x in (-1.9, 1.9):
            multifoil_arch(b, x, -D / 2 - 0.02, 0.36 + 1.2, 0.5)
            b.box((x, -D / 2 - 0.03, 0.36 + 0.7), (0.9, 0.06, 1.4), "black")
    for k in range(3):
        crate(b, -W / 2 - 0.5, -0.6 + k * 0.5, 0.0) if k < 2 else crate(b, -W / 2 - 0.5, -0.35, 0.44)
    for k in range(4):
        sack(b, W / 2 + 0.5, -1.2 + k * 0.4)
    barrel(b, 0.2, -D / 2 - 0.6); barrel(b, 0.6, -D / 2 - 0.55)
    dress(b, civ, tier, W / 2 + 0.3, -D / 2 - 0.5)
    return finish(b, "warehouse", civ, tier, 1231)


def bakery(civ, tier):
    b = Builder("bakery_%s_%d" % (civ, tier), seed=1241 + tier)
    W, D, H = 2.6, 2.4, 1.6 + 0.1 * tier
    if civ == "mongol":
        ger(b, -0.4, 0.4, 1.2, 1.05, 0.8, tier, accent="saffron")
        b.prism((0.3, 0.9, 1.5), 0.08, 0.07, 1.0, 8, "iron")
    else:
        top = shell(b, civ, W, D, H, tier, door_x=-0.5)
        dome_or_roof(b, civ, W, D, top, tier, rise=0.9)
    # the oven: a big clay dome at the side with a mouth, and a tall chimney
    ox = 1.85
    col = {"chinese": "stone", "mongol": "stone_light", "turkish": "whitewash", "indian": "sandstone_red"}[civ]
    b.prism((ox, 0.1, 0.0), 0.85, 0.8, 0.3, 10, "stone_dark")
    b.ellipsoid((ox, 0.1, 0.3), (0.82, 0.78, 0.82), col, rings=5, segs=10, smooth=True)
    b.box((ox - 0.0, 0.1 - 0.72, 0.55), (0.5, 0.2, 0.42), "black")
    b.box((ox, 0.1 - 0.82, 0.55), (0.3, 0.06, 0.22), "coal")
    chimney(b, ox + 0.1, 0.55, 1.0, 1.6, colour=col if civ != "chinese" else "stone_light")
    # bread racks, peel and flour
    for k in range(3):
        b.box((-0.2, -D / 2 - 0.9 + (k % 2) * 0.0, 0.5 + k * 0.28), (1.0, 0.3, 0.05), "wood")
        for m in range(4):
            b.ellipsoid((-0.55 + m * 0.24, -D / 2 - 0.9, 0.6 + k * 0.28), (0.1, 0.08, 0.06), "straw", rings=3, segs=6, smooth=True)
    for sx in (-1, 1):
        b.prism((-0.2 + sx * 0.52, -D / 2 - 0.9, 0), 0.03, 0.03, 1.3, 5, "wood")
    for k in range(3):
        sack(b, -1.7, -D / 2 - 0.4 + k * 0.32, "white")
    b.beam((1.3, -1.5, 0.1), (1.1, -1.0, 1.5), 0.03, 0.03, "wood")
    b.box((1.33, -1.55, 0.12), (0.34, 0.3, 0.03), "wood")
    dress(b, civ, tier, -W / 2 - 0.5, -D / 2 - 0.3)
    return finish(b, "bakery", civ, tier, 1251)


def smithy(civ, tier):
    b = Builder("smithy_%s_%d" % (civ, tier), seed=1261 + tier)
    W, D, H = 3.0, 2.6, 1.75
    z0 = base(b, civ, W, D)
    # three walls, open to the front so the forge shows
    top = shell(b, civ, W, D, H, tier, z0=z0, open_front=True)
    for sx in (-1, 1):
        b.prism((sx * (W / 2 - 0.05), -D / 2 - 0.05, z0), 0.09, 0.08, H, 7, FRAME[civ] if civ != "indian" else "sandstone_cream")
    b.box((0, -D / 2 - 0.05, top - 0.08), (W + 0.1, 0.16, 0.16), FRAME[civ] if civ != "turkish" else "stone_light")
    roof(b, civ, W, D, top, tier, rise=0.95 if civ != "indian" else 1.0, over=0.45)
    # forge hearth against the back wall with a great chimney, bellows, anvil, quench trough
    hx = 0.7
    b.box((hx, D / 2 - 0.55, z0 + 0.45), (1.2, 0.8, 0.9), "stone")
    b.box((hx, D / 2 - 0.55, z0 + 0.92), (1.0, 0.65, 0.08), "coal")
    for k in range(4):
        b.ellipsoid((hx - 0.3 + k * 0.2, D / 2 - 0.55, z0 + 1.0), (0.09, 0.09, 0.07), "red" if k % 2 else "gold", rings=3, segs=5)
    b.box((hx, D / 2 - 0.5, z0 + 1.7), (0.9, 0.6, 1.4), "stone")
    chimney(b, hx, D / 2 - 0.5, top - 0.2, 1.3 if civ != "chinese" else 1.1, w=0.5)
    b.box((hx - 0.85, D / 2 - 0.45, z0 + 0.55), (0.5, 0.4, 0.25), "leather")              # bellows
    b.beam((hx - 0.6, D / 2 - 0.45, z0 + 0.55), (hx - 0.1, D / 2 - 0.5, z0 + 0.8), 0.07, 0.05, "wood_dark")
    anvil(b, -0.4, -0.2)
    b.prism((-1.1, -0.3, z0), 0.3, 0.3, 0.35, 8, "wood_dark")
    b.prism((-1.1, -0.3, z0 + 0.3), 0.27, 0.27, 0.05, 8, "water_blue")
    weapon_rack(b, -0.9, D / 2 - 0.25, n=3)
    for k in range(3):                                              # tools hung on the back wall
        b.box((-0.8 + k * 0.45, D / 2 - 0.2, z0 + 1.2), (0.05, 0.04, 0.5), "iron")
    dress(b, civ, tier, W / 2 + 0.4, -D / 2 - 0.3)
    return finish(b, "smithy", civ, tier, 1271)


def armory(civ, tier):
    b = Builder("armory_%s_%d" % (civ, tier), seed=1281 + tier)
    W, D, H = 2.9, 2.6, 1.9 + 0.1 * tier
    if civ == "mongol":
        top = shell(b, civ, W, D, H, tier, door_x=0.0, door_w=1.0, windows=False, wall="wood_dark")
        roof(b, civ, W, D, top, tier, rise=1.0, over=0.4)
    else:
        top = shell(b, civ, W, D, H, tier, door_x=0.0, door_w=1.0, windows=False)
        if civ in ("turkish", "indian"):
            for k in range(int(W / 0.55)):
                b.box((-W / 2 + 0.3 + k * 0.55, -D / 2 - 0.05, top + 0.42), (0.3, 0.16, 0.34), "stone_light" if civ == "turkish" else "sandstone_cream")
            if civ == "turkish":
                dome(b, 0, 0, top + 0.14, 0.95, "dome_lead", profile="cone", height=0.7, n=10, finial="gold", finial_h=0.2)
        else:
            roof(b, civ, W, D, top, tier, rise=1.0, over=0.45)
    # shields and crossed spears on the facade, racks and a practice post in the yard
    for sx in (-1, 1):
        for k in range(2):
            b.prism((sx * (0.95 + k * 0.5) if k == 0 else sx * 1.2, -D / 2 - 0.08, 1.25 + k * 0.4 - 0.2), 0.27, 0.27, 0.07, 10, ("red", "banner_blue")[k] if civ != "chinese" else ("vermilion", "imperial")[k], rot=(90, 0, 0))
            b.prism((sx * (0.95 + k * 0.5) if k == 0 else sx * 1.2, -D / 2 - 0.13, 1.25 + k * 0.4 - 0.2), 0.05, 0.05, 0.05, 6, "gold", rot=(90, 0, 0))
        b.beam((sx * 1.2 - 0.3, -D / 2 - 0.06, 0.9), (sx * 1.2 + 0.3, -D / 2 - 0.06, 1.9), 0.02, 0.02, "steel")
    weapon_rack(b, -W / 2 - 0.5, -0.5, n=4)
    dummy(b, W / 2 + 0.6, -0.9)
    b.box((W / 2 + 0.5, 0.3, 0.3), (0.5, 0.35, 0.6), "plank")
    for k in range(3):
        b.prism((W / 2 + 0.5 - 0.1 + k * 0.1, 0.3, 0.6), 0.02, 0.02, 0.7, 4, "steel", rot=(0, 10 * (k - 1), 0))
    dress(b, civ, tier, 0.0, -D / 2 - 1.0, 3.0)
    return finish(b, "armory", civ, tier, 1291)


def fishing_hut(civ, tier):
    b = Builder("fishing_hut_%s_%d" % (civ, tier), seed=1301 + tier)
    # a small raised hut on posts: nets, drying racks, a boat and a jetty
    W, D, H = 2.3, 2.0, 1.4 + 0.1 * tier
    for sx in (-1, 1):
        for sy in (-1, 1):
            b.prism((sx * W / 2.2, sy * D / 2.2 + 0.4, 0), 0.08, 0.07, 0.7, 6, "wood_dark")
    b.box((0, 0.4, 0.75), (W + 0.3, D + 0.3, 0.1), "plank")
    if civ == "mongol":
        ger(b, 0, 0.4, 1.0, 0.95, 0.7, tier, accent="turquoise", z0=0.8, door=True)
    else:
        b.box((0, 0.4, 0.8 + H / 2), (W, D, H), "plank" if civ != "indian" else "sandstone_red")
        if civ == "chinese":
            for sx in (-1, 1):
                for sy in (-1, 1):
                    b.prism((sx * W / 2, 0.4 + sy * D / 2, 0.8), 0.07, 0.06, H, 6, "vermilion")
            curved_hip(b, 0, 0.4, 0.8 + H + 0.05, W, D, 0.85, 0.55, "tile_grey" if tier < 2 else "tile_jade", ridge_len=W * 0.45, upturn=0.14, sag=0.04, steps=4)
        elif civ == "turkish":
            b.box((0, 0.4, 0.8 + H - 0.05), (W + 0.05, D + 0.05, 0.1), "turquoise")
            curved_hip(b, 0, 0.4, 0.8 + H + 0.05, W, D, 0.8, 0.5, "tile_terracotta", ridge_len=W * 0.45, upturn=0.0, sag=0.0, steps=3, ridge_colour="wood_dark")
        else:
            b.box((0, 0.4, 0.8 + H + 0.06), (W + 0.3, D + 0.3, 0.12), "sandstone_cream")
            for k in range(9):
                b.prism((0, 0.4, 0.8 + H + 0.12), (D + 0.6) / 2 - k * 0.0, 0.05, 0.0001, 4, "straw") if False else None
            b.pyramid(0.8 + H + 0.12, 0.8 + H + 1.0, (W + 0.7, D + 0.7), "straw", centre=(0, 0.4))
        b.box((-W * 0.2, 0.4 - D / 2 - 0.02, 0.8 + 0.7), (0.7, 0.08, 1.2), "black")
        b.box((W * 0.25, 0.4 - D / 2 - 0.03, 0.8 + 0.85), (0.5, 0.06, 0.4), "wood_dark")
    for k in range(4):                                              # steps and a small jetty
        b.box((-W * 0.2, -0.75 - k * 0.18, 0.7 - k * 0.17), (0.9, 0.2, 0.08), "plank")
    b.box((0, -2.7, 0.1), (1.3, 1.6, 0.08), "plank")
    for sx in (-1, 1):
        b.prism((sx * 0.6, -3.4, 0), 0.05, 0.05, 0.4, 5, "wood")
    net_frame(b, 1.8, -1.1, 1.5, 1.4)
    fish_rack(b, -1.8, -1.0, 1.1)
    boat(b, 1.4, -2.4, 0.0, 2.2, 0.75, colour="wood_dark" if civ != "turkish" else "turquoise", sail=(civ == "turkish" and tier > 0))
    barrel(b, -1.7, 0.2, 0.0); barrel(b, -1.95, 0.5, 0.0)
    dress(b, civ, tier, -2.0, -2.2)
    return finish(b, "fishing_hut", civ, tier, 1311)


def hunting_lodge(civ, tier):
    b = Builder("hunting_lodge_%s_%d" % (civ, tier), seed=1321 + tier)
    W, D, H = 2.6, 2.3, 1.5 + 0.1 * tier
    z0 = 0.15
    b.box((0, 0, 0.075), (W + 0.1, D + 0.1, 0.15), "stone_dark")
    # log walls: stacked round logs
    for k in range(int(H / 0.26)):
        zz = z0 + 0.13 + k * 0.26
        log(b, (-W / 2 - 0.1, -D / 2, zz), (W / 2 + 0.1, -D / 2, zz), 0.13, "wood" if k % 2 else "wood_dark")
        log(b, (-W / 2 - 0.1, D / 2, zz), (W / 2 + 0.1, D / 2, zz), 0.13, "wood" if k % 2 else "wood_dark")
        log(b, (-W / 2, -D / 2 - 0.1, zz + 0.13), (-W / 2, D / 2 + 0.1, zz + 0.13), 0.13, "wood_dark" if k % 2 else "wood")
        log(b, (W / 2, -D / 2 - 0.1, zz + 0.13), (W / 2, D / 2 + 0.1, zz + 0.13), 0.13, "wood_dark" if k % 2 else "wood")
    b.box((0, 0, z0 + H / 2), (W - 0.1, D - 0.1, H), "wood_dark")
    top = z0 + H + 0.26
    if civ == "chinese":
        curved_hip(b, 0, 0, top, W, D, 0.95, 0.6, "tile_grey" if tier < 2 else "tile_jade", ridge_len=W * 0.5, upturn=0.14, sag=0.04, steps=4)
    elif civ == "mongol":
        roof(b, civ, W, D, top, tier, rise=1.0, over=0.5)
    elif civ == "turkish":
        curved_hip(b, 0, 0, top, W, D, 0.9, 0.5, "tile_terracotta", ridge_len=W * 0.45, upturn=0.0, sag=0.0, steps=3, ridge_colour="wood_dark")
    else:
        b.box((0, 0, top + 0.06), (W + 0.3, D + 0.3, 0.12), "sandstone_cream")
        b.pyramid(top + 0.12, top + 1.0, (W + 0.6, D + 0.6), "straw")
    door_panel(b, -0.4, -D / 2 - 0.12, 0.85, 1.3, z0, frame="wood")
    b.box((0.7, -D / 2 - 0.15, z0 + 0.9), (0.5, 0.05, 0.5), "black")
    antlers(b, 0.0, -D / 2 - 0.2, z0 + H + 0.05, 1.3)                   # trophy over the door
    hide_frame(b, 1.95, -0.5)
    hide_frame(b, -2.0, -0.7, 0.9, 1.0, "cloth_brown")
    # smoking rack with strips of meat, a skinning post, spears and a bit of palisade
    for sx in (-1, 1):
        b.prism((0.9 + sx * 0.5, -D / 2 - 1.0, 0), 0.035, 0.035, 1.3, 5, "wood")
    b.box((0.9, -D / 2 - 1.0, 1.25), (1.1, 0.05, 0.05), "wood")
    for k in range(5):
        b.box((0.55 + k * 0.17, -D / 2 - 1.0, 0.95), (0.05, 0.03, 0.5), "red")
    for k in range(3):
        b.prism((-1.2 + k * 0.12, -D / 2 - 0.6, 0), 0.02, 0.02, 1.6, 4, "wood", rot=(0, 8 * (k - 1), 0))
        b.prism((-1.2 + k * 0.12, -D / 2 - 0.6, 1.55), 0.04, 0.0, 0.16, 4, "steel", rot=(0, 8 * (k - 1), 0))
    fence(b, -W / 2 - 1.0, -W / 2 - 1.0, 0.0) if False else None
    for k in range(5):
        b.prism((-W / 2 - 0.8, -0.8 + k * 0.45, 0), 0.05, 0.02, 1.0 + (k % 2) * 0.2, 5, "wood")
    dress(b, civ, tier, W / 2 + 0.5, -D / 2 - 0.6)
    return finish(b, "hunting_lodge", civ, tier, 1331)


def _shed(b, civ, tier, W, D, H, x, y):
    """A tiny culture-coloured tool shed at (x, y) used by the mines and the quarry."""
    if civ == "chinese":
        b.box((x, y, H / 2), (W, D, H), "whitewash")
        curved_hip(b, x, y, H + 0.04, W, D, 0.55, 0.3, "tile_grey", ridge_len=W * 0.4, upturn=0.1, sag=0.03, steps=4)
    elif civ == "mongol":
        ger(b, x, y, min(W, D) * 0.52, 0.85, 0.55, tier, accent="wood")
    elif civ == "turkish":
        b.box((x, y, H / 2), (W, D, H), "whitewash")
        dome(b, x, y, H, min(W, D) * 0.5, "dome_lead", profile="hemi", height=0.5, n=10, finial="gold", finial_h=0.18)
    else:
        b.box((x, y, H / 2), (W, D, H), "sandstone_red")
        b.box((x, y, H + 0.06), (W + 0.2, D + 0.2, 0.12), "sandstone_cream")
        chhatri(b, x, y, H + 0.12, 0.5)


def _adit(b, x, y, w=1.2, h=1.35):
    for sx in (-1, 1):
        b.beam((x + sx * w / 2, y, 0.0), (x + sx * w / 2, y, h), 0.16, 0.16, "wood")
    b.beam((x - w / 2 - 0.1, y, h), (x + w / 2 + 0.1, y, h), 0.18, 0.18, "wood_dark")
    b.box((x, y + 0.05, h / 2), (w, 0.3, h), "black")


def quarry(civ, tier):
    b = Builder("quarry_%s_%d" % (civ, tier), seed=1341 + tier)
    # terraced open pit: stepped cut faces with drill grooves, blocks, a crane, a sledge and a tool shed
    for k in range(4):
        w, d = 3.6 - k * 0.55, 2.6 - k * 0.3
        b.box((0.0, 0.9 - k * 0.0, 0.16 + k * 0.34), (w, d, 0.32 + 0.0), "stone" if k % 2 == 0 else "stone_light")
        b.box((0.0, 0.9 - d / 2 - 0.03, 0.2 + k * 0.34), (w, 0.05, 0.12), "stone_dark")
    for k in range(5):
        b.box((-1.5 + k * 0.5, 0.0, 0.42), (0.05, 0.05, 0.7 + 0.2 * (k % 2)), "iron")
    for i in range(3):
        b.box((1.3 + (i % 2) * 0.1, -1.3 - i * 0.5, 0.2), (0.7, 0.42, 0.4), "stone_light")
    b.box((1.3, -1.55, 0.6), (0.6, 0.4, 0.35), "stone")
    for k in range(5):
        b.ellipsoid((-1.6 + k * 0.22, -1.6 + (k % 2) * 0.2, 0.14), (0.16, 0.14, 0.12), "stone_dark", rings=3, segs=5)
    crane(b, -1.2, -0.9, 3.0, 1.7)
    b.box((0.4, -1.9, 0.18), (1.0, 0.5, 0.06), "wood")
    for sy in (-1, 1):
        b.beam((-0.05, -1.9 + sy * 0.22, 0.0), (0.95, -1.9 + sy * 0.22, 0.08), 0.03, 0.03, "wood")
    b.box((0.4, -1.9, 0.4), (0.7, 0.4, 0.3), "stone_light")
    _shed(b, civ, tier, 1.2, 1.2, 1.2, -1.7, 1.5)
    chop = (1.7, 0.0)
    b.box((chop[0], chop[1], 0.32), (0.4, 0.4, 0.64), "stone_light")
    b.box((chop[0] + 0.2, chop[1] - 0.2, 0.7), (0.05, 0.05, 0.4), "wood", rot=(0, 20, 0))
    b.box((chop[0] + 0.32, chop[1] - 0.2, 0.9), (0.24, 0.06, 0.1), "steel")
    dress(b, civ, tier, 2.0, -2.0)
    return finish(b, "quarry", civ, tier, 1351)


def iron_mine(civ, tier):
    b = Builder("iron_mine_%s_%d" % (civ, tier), seed=1361 + tier)
    b.ellipsoid((0, 1.0, 0.3), (2.1, 1.5, 1.5), "stone_dark", rings=5, segs=10)
    b.ellipsoid((-1.1, 1.0, 0.2), (1.0, 0.9, 0.9), "stone", rings=4, segs=8)
    for k in range(6):
        b.ellipsoid((-0.9 + k * 0.4, 0.2, 0.3 + (k % 3) * 0.4), (0.18, 0.1, 0.14), "iron_ore", rings=3, segs=5)
    _adit(b, 0, -0.2)
    rails(b, -0.2, -2.6)
    ore_cart(b, 0, -1.5, "iron_ore")
    # smelter: a furnace with a tall chimney, slag heap and ingot stack
    sx, sy = 1.9, -0.8
    b.box((sx, sy, 0.6), (1.0, 1.0, 1.2), "stone")
    b.box((sx, sy - 0.5, 0.45), (0.5, 0.06, 0.4), "black")
    b.ellipsoid((sx, sy - 0.55, 0.45), (0.2, 0.05, 0.15), "red", rings=3, segs=5)
    chimney(b, sx, sy + 0.1, 1.2, 1.8, w=0.6)
    for k in range(3):
        b.box((sx - 1.2, sy - 0.2 + k * 0.01, 0.07 + k * 0.13), (0.5 - k * 0.04, 0.22, 0.13), "steel_dark")
    for k in range(4):
        b.ellipsoid((sx + 0.3 + k * 0.22, sy - 1.2, 0.12), (0.18, 0.15, 0.1), "coal", rings=3, segs=5)
    _shed(b, civ, tier, 1.1, 1.1, 1.1, -1.9, -1.2)
    dress(b, civ, tier, -2.0, -2.2)
    return finish(b, "iron_mine", civ, tier, 1371)


def gold_mine(civ, tier):
    b = Builder("gold_mine_%s_%d" % (civ, tier), seed=1381 + tier)
    b.ellipsoid((0, 1.0, 0.3), (2.0, 1.4, 1.4), "stone_light", rings=5, segs=10)
    b.ellipsoid((1.2, 0.7, 0.1), (0.9, 0.8, 0.8), "sandstone_cream", rings=4, segs=8)
    for k in range(7):
        b.ellipsoid((-1.0 + k * 0.33, 0.1, 0.35 + (k % 3) * 0.35), (0.12, 0.08, 0.1), "gold_ore", rings=3, segs=5)
    _adit(b, 0, -0.2)
    # wooden headframe with a winch and bucket, a sluice trough with riffles, washing pans
    for sx in (-1, 1):
        b.beam((sx * 0.9 - 1.9, -1.4, 0), (sx * 0.2 - 1.9, -1.4, 2.5), 0.08, 0.06, "wood")
        b.beam((sx * 0.9 - 1.9, -0.6, 0), (sx * 0.2 - 1.9, -1.0, 2.5), 0.06, 0.05, "wood_dark")
    b.beam((-2.1, -1.4, 2.5), (-1.7, -1.4, 2.5), 0.06, 0.06, "iron")
    b.prism((-1.9, -1.4, 2.35), 0.2, 0.2, 0.3, 8, "wood_dark", rot=(0, 90, 0))
    b.beam((-1.9, -1.4, 2.3), (-1.9, -1.4, 1.1), 0.015, 0.015, "rope")
    b.box((-1.9, -1.4, 0.95), (0.4, 0.4, 0.3), "iron")
    b.box((1.2, -1.6, 0.45), (0.5, 2.4, 0.08), "wood", rot=(12, 0, 0))
    for k in range(6):
        b.box((1.2, -0.8 - k * 0.35, 0.5 - k * 0.02), (0.5, 0.04, 0.08), "wood_dark")
    for sx in (-1, 1):
        b.box((1.2 + sx * 0.27, -1.6, 0.58), (0.05, 2.4, 0.22), "wood", rot=(12, 0, 0))
    for k in range(3):
        b.prism((2.1, -1.0 + k * 0.45, 0.0), 0.22, 0.18, 0.1, 10, "iron")
        b.ellipsoid((2.1, -1.0 + k * 0.45, 0.14), (0.14, 0.14, 0.04), "gold_ore", rings=3, segs=6)
    ore_cart(b, 0, -1.5, "gold_ore")
    rails(b, -0.2, -2.6)
    _shed(b, civ, tier, 1.1, 1.1, 1.1, 1.9, 1.6)
    lantern(b, -0.7, -0.35, 1.2, "gold")
    dress(b, civ, tier, 2.3, -2.3)
    return finish(b, "gold_mine", civ, tier, 1391)


def tavern(civ, tier):
    b = Builder("tavern_%s_%d" % (civ, tier), seed=1401 + tier)
    W, D, H = 3.0, 2.6, 1.7
    if civ == "chinese":       # two-storey pavilion inn, lanterns under both eaves
        top = shell(b, civ, W, D, H, tier, door_x=0.0)
        curved_hip(b, 0, 0, top + 0.08, W, D, 0.7, 0.7, "tile_jade" if tier == 2 else "tile_grey", ridge_len=W * 0.7, upturn=0.18, sag=0.04, steps=4)
        zt = top + 0.7
        b.box((0, 0, zt + 0.8), (W * 0.72, D * 0.72, 1.3), "whitewash")
        for sx in (-1, 1):
            for sy in (-1, 1):
                b.prism((sx * W * 0.36, sy * D * 0.36, zt + 0.15), 0.07, 0.06, 1.3, 6, "vermilion")
        lattice(b, 0, -D * 0.36, zt + 0.9, 0.7, 0.55, frame="vermilion")
        curved_hip(b, 0, 0, zt + 1.5, W * 0.72, D * 0.72, 0.8, 0.6, "tile_jade" if tier == 2 else "tile_grey", ridge_len=W * 0.4, upturn=0.2, sag=0.05, steps=4)
        for sx in (-1, 1):
            lantern(b, sx * 1.4, -D / 2 - 0.3, 1.5, "red", 0.17)
    elif civ == "mongol":      # big ger with an awning and long tables for drinkers
        ger(b, 0, 0.5, 1.55, 1.25, 0.95, tier, accent="red")
        for sx in (-1, 1):
            b.prism((sx * 1.9, -1.7, 0), 0.05, 0.05, 1.9, 6, "wood")
        b.slab((-2.0, -1.2, 1.9), (2.0, -1.2, 1.9), (2.0, -2.5, 1.6), (-2.0, -2.5, 1.6), 0.05, "felt")
        for sx in (-1, 1):
            b.box((sx * 0.9, -1.9, 0.38), (1.2, 0.38, 0.06), "plank")
            b.box((sx * 0.9, -1.9, 0.2), (1.1, 0.06, 0.3), "wood_dark") if False else None
            for k in (-1, 1):
                b.prism((sx * 0.9 + k * 0.5, -1.9, 0), 0.04, 0.04, 0.36, 5, "wood")
            b.box((sx * 0.9, -2.3, 0.22), (1.2, 0.2, 0.05), "wood")
        b.prism((1.9, -0.6, 0), 0.3, 0.26, 0.4, 8, "iron")
    elif civ == "turkish":     # courtyard coffee house: arcaded front, awning, cushions and a brazier
        top = shell(b, civ, W, D, H, tier, door_x=0.0, door_w=1.0, windows=False)
        b.box((0, 0, top + 0.14 + 0.55), (W * 0.62, D * 0.7, 1.1), "whitewash")
        b.box((0, 0, top + 0.14 + 1.15), (W * 0.62 + 0.25, D * 0.7 + 0.25, 0.12), "stone_light")
        dome(b, 0, 0, top + 1.41, 0.8, "turquoise" if tier == 2 else "dome_lead", profile="hemi", height=0.6, n=12, finial="gold", finial_h=0.2)
        b.slab((-W / 2 - 0.2, -D / 2 - 0.15, 1.9), (W / 2 + 0.2, -D / 2 - 0.15, 1.9), (W / 2 + 0.2, -D / 2 - 1.3, 1.6), (-W / 2 - 0.2, -D / 2 - 1.3, 1.6), 0.04, "red")
        for k in range(7):
            b.box((-W / 2 - 0.05 + k * (W + 0.3) / 7, -D / 2 - 0.7, 1.75), (0.18, 1.1, 0.02), "cream")
        for sx in (-1, 1):
            b.prism((sx * (W / 2 + 0.15), -D / 2 - 1.2, 0), 0.05, 0.05, 1.7, 6, "wood")
        for k in range(3):
            b.box((-1.0 + k * 1.0, -D / 2 - 0.85, 0.16), (0.6, 0.6, 0.18), ("red", "turquoise", "saffron")[k])
        b.prism((1.2, -D / 2 - 0.4, 0), 0.22, 0.16, 0.45, 8, "iron")
        b.ellipsoid((1.2, -D / 2 - 0.4, 0.5), (0.24, 0.24, 0.07), "coal", rings=3, segs=7)
    else:                      # sandstone inn with a deep veranda, charpoys, a chai stove and a hanging sign
        top = shell(b, civ, W, D, H, tier, door_x=0.0, door_w=1.0, windows=False)
        chhatri(b, -W / 2 + 0.5, 0, top, 0.8)
        chhatri(b, W / 2 - 0.5, 0, top, 0.8)
        for sx in (-1, 1):
            for k in range(2):
                b.prism((sx * (W / 2 + 0.1), -D / 2 - 0.3 - k * 0.9, 0.36), 0.09, 0.08, 1.6, 8, "sandstone_cream")
        b.slab((-W / 2 - 0.2, -D / 2 - 0.05, 2.0), (W / 2 + 0.2, -D / 2 - 0.05, 2.0), (W / 2 + 0.2, -D / 2 - 1.5, 1.7), (-W / 2 - 0.2, -D / 2 - 1.5, 1.7), 0.08, "saffron")
        for k in range(2):
            b.box((-1.0 + k * 2.0, -D / 2 - 1.0, 0.36), (1.0, 0.55, 0.05), "wood")
            for sx in (-1, 1):
                for sy in (-1, 1):
                    b.prism((-1.0 + k * 2.0 + sx * 0.44, -D / 2 - 1.0 + sy * 0.22, 0.0), 0.035, 0.03, 0.36, 5, "wood_dark")
    sign_board(b, 0.0, -D / 2 - 0.18, 2.35 if civ != "chinese" else 2.0, 0.7, 0.42, "wood", "gold")
    barrel(b, W / 2 + 0.45, -0.3); barrel(b, W / 2 + 0.45, 0.1); barrel(b, W / 2 + 0.7, -0.1)
    for k in range(2):
        b.box((-W / 2 - 0.5, -0.9 + k * 0.9, 0.2), (0.35, 0.8, 0.05), "wood")
        b.box((-W / 2 - 0.5, -0.9 + k * 0.9, 0.0), (0.3, 0.05, 0.2), "wood_dark") if False else None
    dress(b, civ, tier, -W / 2 - 0.8, -D / 2 - 0.3)
    return finish(b, "tavern", civ, tier, 1411)


def trading_post(civ, tier):
    b = Builder("trading_post_%s_%d" % (civ, tier), seed=1421 + tier)
    # an open pavilion over a counter, with a signpost, pack bales and a weighing scale
    W, D = 3.2, 2.6
    z0 = base(b, civ, W, D) if civ != "mongol" else 0.05
    H = 2.0
    for sx in (-1, 1):
        for sy in (-1, 1):
            b.prism((sx * W / 2.1, sy * D / 2.1, z0), 0.09, 0.08, H, 8, FRAME[civ] if civ != "turkish" else "stone_light")
    b.box((0, D / 2 - 0.05, z0 + H / 2), (W, 0.1, H), WALL[civ] if civ != "mongol" else "plank")
    if civ == "chinese":
        curved_hip(b, 0, 0, z0 + H + 0.08, W, D, 0.85, 0.7, "tile_jade" if tier == 2 else "tile_grey", ridge_len=W * 0.55, upturn=0.2, sag=0.05, steps=4)
    elif civ == "mongol":
        roof(b, civ, W, D, z0 + H, tier, rise=0.9, over=0.5)
    elif civ == "turkish":
        b.box((0, 0, z0 + H + 0.07), (W + 0.3, D + 0.3, 0.14), "stone_light")
        b.slab((-W / 2 - 0.15, -D / 2 - 0.2, z0 + H + 0.16), (W / 2 + 0.15, -D / 2 - 0.2, z0 + H + 0.16), (W / 2 + 0.15, D / 2, z0 + H + 0.5), (-W / 2 - 0.15, D / 2, z0 + H + 0.5), 0.06, "tile_terracotta")
        dome(b, 0, 0, z0 + H + 0.2, 0.65, "turquoise", profile="hemi", height=0.5, n=10, finial="gold", finial_h=0.2)
    else:
        b.box((0, 0, z0 + H + 0.08), (W + 0.3, D + 0.3, 0.16), "sandstone_cream")
        chhatri(b, 0, 0, z0 + H + 0.16, 0.85)
    # counter, goods, scale
    b.box((0, -0.3, z0 + 0.45), (2.2, 0.6, 0.9), "wood")
    b.box((0, -0.3, z0 + 0.93), (2.3, 0.7, 0.06), "plank")
    for k in range(6):
        b.ellipsoid((-0.9 + k * 0.36, -0.35, z0 + 1.05), (0.12, 0.12, 0.1), ("red", "straw", "cloth_green", "gold_ore", "cream", "saffron")[k], rings=3, segs=6, smooth=True)
    b.prism((0.7, 0.0, z0 + 0.96), 0.03, 0.03, 0.6, 5, "iron")
    b.box((0.7, 0.0, z0 + 1.55), (0.6, 0.03, 0.03), "iron")
    for sx in (-1, 1):
        b.prism((0.7 + sx * 0.3, 0.0, z0 + 1.3), 0.12, 0.1, 0.03, 8, "gold")
    for k in range(3):
        sack(b, -W / 2 - 0.5, -1.0 + k * 0.4, ("canvas", "cloth_red", "saffron")[k])
    b.box((W / 2 + 0.6, -0.9, 0.3), (0.5, 0.4, 0.6), "plank"); b.box((W / 2 + 0.6, -0.9, 0.78), (0.4, 0.4, 0.36), "plank")
    sign_board(b, W / 2 + 0.9, -D / 2 - 0.6, 1.6, 0.8, 0.45, ACCENT[civ] if civ != "chinese" else "vermilion", "gold")
    b.prism((W / 2 + 0.9, -D / 2 - 0.6, 0), 0.05, 0.05, 2.0, 6, "wood")
    dress(b, civ, tier, -W / 2 - 0.5, -D / 2 - 0.5)
    return finish(b, "trading_post", civ, tier, 1431)


def merchant_house(civ, tier):
    b = Builder("merchant_house_%s_%d" % (civ, tier), seed=1441 + tier)
    W, D, H = 5.2, 3.3, 2.0 + 0.1 * tier
    if civ == "chinese":       # two-storey shophouse: balcony gallery and a stacked roof
        top = shell(b, civ, W, D, H, tier, door_x=-1.4, door_w=1.1, windows=False)
        b.box((0, -D / 2 - 0.35, top + 0.14), (W, 0.7, 0.1), "wood_dark")
        for i in range(7):
            b.prism((-W / 2 + i * W / 6, -D / 2 - 0.62, top + 0.14), 0.04, 0.04, 0.8, 5, "vermilion")
        b.box((0, -D / 2 - 0.62, top + 0.95), (W, 0.08, 0.08), "vermilion")
        b.box((0, 0.1, top + 0.14 + 0.85), (W * 0.8, D * 0.78, 1.5), "whitewash")
        for k in range(3):
            lattice(b, -1.4 + k * 1.4, -D * 0.39 + 0.1, top + 0.14 + 0.95, 0.6, 0.7, frame="vermilion")
        curved_hip(b, 0, 0.1, top + 0.14 + 1.6, W * 0.8, D * 0.78, 1.0, 0.8, "tile_jade" if tier == 2 else "tile_grey", ridge_len=W * 0.55, upturn=0.2, sag=0.05, steps=5)
        for k in range(4):
            lantern(b, -1.9 + k * 1.3, -D / 2 - 0.65, top + 0.1, "red", 0.14)
    elif civ == "mongol":      # timber hall with a felt roof, a goods wagon, and a ger office beside it
        top = shell(b, civ, W, D, H, tier, door_x=-1.3, door_w=1.1, windows=False, wall="wood_dark")
        roof(b, civ, W, D, top, tier, rise=1.4, over=0.5)
        ger(b, 3.5, -0.2, 1.0, 0.95, 0.75, tier, accent="saffron")
        cart(b, -1.5, -D / 2 - 1.1)
        for k in range(3):
            b.ellipsoid((-1.5 - 0.25 + k * 0.3, -D / 2 - 1.1, 1.0), (0.24, 0.22, 0.2), "felt", rings=3, segs=6, smooth=True)
    elif civ == "turkish":     # stone merchant's hall (han) with a domed upper pavilion and an arcaded front
        top = shell(b, civ, W, D, H, tier, door_x=0.0, door_w=1.3, door_h=1.6, windows=False)
        for i in range(5):
            b.box((-2.0 + i, -D / 2 - 0.03, 1.3), (0.5, 0.06, 0.55), "turquoise")
            b.box((-2.0 + i, -D / 2 - 0.05, 1.3), (0.38, 0.05, 0.43), "black") if i != 2 else None
        b.box((0, 0, top + 0.14 + 0.6), (W * 0.55, D * 0.6, 1.2), "whitewash")
        b.box((0, 0, top + 0.14 + 1.25), (W * 0.55 + 0.25, D * 0.6 + 0.25, 0.14), "stone_light")
        dome(b, 0, 0, top + 0.14 + 1.32, 1.0, "turquoise" if tier == 2 else "dome_lead", profile="hemi", height=0.9, n=14, finial="gold", finial_h=0.3)
        minaret(b, W / 2 - 0.2, -D / 2 + 0.2, 0.0, 3.6, r=0.14, cap="tile_terracotta", balconies=1)
    else:                      # sandstone haveli with a courtyard door, jharokha balcony and chhatris
        top = shell(b, civ, W, D, H, tier, door_x=0.0, door_w=1.2, door_h=1.6, windows=False)
        b.box((1.7, -D / 2 - 0.25, 1.7), (1.3, 0.55, 0.14), "sandstone_cream")
        b.box((1.7, -D / 2 - 0.25, 2.2), (1.3, 0.55, 0.9), "sandstone_red")
        jali(b, 1.7, -D / 2 - 0.54, 2.2, 0.8, 0.6)
        b.box((1.7, -D / 2 - 0.25, 2.7), (1.5, 0.7, 0.12), "sandstone_cream")
        dome(b, 1.7, -D / 2 - 0.25, 2.76, 0.55, "sandstone_cream", profile="onion", height=0.6, n=10, finial="gold", finial_h=0.2)
        for k in range(4):
            b.box((-1.9 + k * 0.5, -D / 2 - 0.1, top + 0.38), (0.2, 0.14, 0.26), "sandstone_cream") if False else None
        for x in (-2.2, 0.0, 2.2):
            chhatri(b, x, 0, top, 0.8)
    for k in range(3):
        crate(b, W / 2 + 0.5, -1.0 + k * 0.5)
    crate(b, W / 2 + 0.5, -0.75, 0.43)
    for k in range(3):
        sack(b, -W / 2 - 0.5, -1.0 + k * 0.4)
    sign_board(b, 0.6 if civ != "chinese" else 1.5, -D / 2 - 0.3, 2.6, 0.9, 0.5, "wood", "gold")
    dress(b, civ, tier, -W / 2 - 0.4, -D / 2 - 0.4)
    return finish(b, "merchant_house", civ, tier, 1451)


def archery_range(civ, tier):
    b = Builder("archery_range_%s_%d" % (civ, tier), seed=1461 + tier)
    # a small open shooting pavilion at the back and a line of butts at the front, with a bow rack
    for k in range(4):
        target(b, -2.25 + k * 1.5, -1.6, 0.0, 0.5)
    for k in range(4):
        b.box((-2.25 + k * 1.5, -1.3, 0.05), (0.9, 0.5, 0.1), "hay")
    W, D = 5.0, 1.5
    y = 1.4
    for sx in (-2, -1, 0, 1, 2):
        b.prism((sx * W / 4.2, y - D / 2, 0), 0.08, 0.07, 1.9, 6, FRAME[civ] if civ != "turkish" else "stone_light")
    b.box((0, y + D / 2 - 0.05, 0.95), (W, 0.1, 1.9), WALL[civ] if civ != "mongol" else "plank")
    b.box((0, y, 0.2), (W + 0.3, D + 0.3, 0.1), "wood_dark")
    z = 1.9
    if civ == "chinese":
        curved_hip(b, 0, y, z + 0.05, W, D, 0.8, 0.6, "tile_jade" if tier == 2 else "tile_grey", ridge_len=W * 0.6, upturn=0.18, sag=0.05, steps=4)
    elif civ == "mongol":
        roof(b, civ, W, D, z, tier, rise=0.8, over=0.4, cy=y)
    elif civ == "turkish":
        b.box((0, y, z + 0.07), (W + 0.3, D + 0.3, 0.14), "stone_light")
        for i, x in enumerate((-1.7, 0.0, 1.7)):
            dome(b, x, y, z + 0.14, 0.7, "dome_lead", profile="hemi", height=0.5, n=10, finial="gold", finial_h=0.15)
    else:
        b.box((0, y, z + 0.08), (W + 0.3, D + 0.3, 0.16), "sandstone_cream")
        for x in (-2.1, 2.1):
            chhatri(b, x, y, z + 0.16, 0.7)
    for k in range(5):
        b.beam((-1.2 + k * 0.12, y + D / 2 - 0.2, 0.2), (-1.2 + k * 0.12 + 0.05, y + D / 2 - 0.2, 1.3), 0.02, 0.02, "wood_dark")
    b.box((1.4, y + D / 2 - 0.22, 0.95), (1.3, 0.06, 0.06), "wood")
    for k in range(4):
        b.ellipsoid((1.0 + k * 0.28, y + D / 2 - 0.25, 0.5), (0.05, 0.03, 0.18), "skin_light", rings=3, segs=5)     # quivers
    weapon_rack(b, -2.9, 0.2, n=3)
    fence(b, -2.9, 2.9, -2.4, 0.6)
    dress(b, civ, tier, 3.0, -1.0)
    return finish(b, "archery_range", civ, tier, 1471)


def stable(civ, tier):
    b = Builder("stable_%s_%d" % (civ, tier), seed=1481 + tier)
    W, D, H = 5.4, 3.3, 1.8
    if civ == "mongol":        # open felt awning over a horse line: posts, saddles, a water trough and hay
        z0 = 0.05
        for sx in (-1, 0, 1):
            for sy in (-1, 1):
                b.prism((sx * W / 2.05, sy * D / 2.1, z0), 0.09, 0.08, H, 6, "wood")
        b.box((0, D / 2 - 0.1, H / 2), (W, 0.14, H), "plank")
        roof(b, civ, W, D, H, tier, rise=1.0, over=0.5)
        b.beam((-W / 2, -D / 2 + 0.4, 1.1), (W / 2, -D / 2 + 0.4, 1.1), 0.05, 0.05, "wood")
        for k in range(3):
            horse(b, -1.7 + k * 1.7, -0.4, 0.0, ("wood_dark", "stone_dark", "leather")[k])
        b.box((0, 0.9, 0.55), (W * 0.8, 0.4, 0.06), "plank")
    else:
        top = shell(b, civ, W, D, H, tier, door_x=0.0, door_w=1.0, windows=False, open_front=False)
        roof(b, civ, W, D, top, tier, rise=1.15 if civ != "indian" else 0.0, over=0.5)
        if civ == "indian":
            for x in (-2.1, 2.1):
                chhatri(b, x, 0, top, 0.85)
        z0 = 0.3 if civ == "chinese" else 0.3
        for k, x in enumerate((-1.9, 1.9)):         # half-doors with horse heads looking out
            b.box((x, -D / 2 - 0.03, z0 + 0.95), (1.0, 0.08, 1.3), "black")
            b.box((x, -D / 2 - 0.06, z0 + 0.55), (1.0, 0.08, 0.7), "wood_dark")
            horse_head(b, x, -D / 2 - 0.3, z0 + 1.3, ("wood_dark", "leather")[k])
    for k in range(3):
        hay_bale(b, W / 2 + 0.55, -0.9 + k * 0.5, 0.0, yaw=(k * 17) % 30)
    hay_bale(b, W / 2 + 0.55, -0.65, 0.4)
    b.box((-W / 2 - 0.2, -D / 2 - 0.9, 0.5), (1.8, 0.4, 0.4), "wood_dark")                 # trough
    b.box((-W / 2 - 0.2, -D / 2 - 0.9, 0.7), (1.6, 0.3, 0.04), "water_blue")
    b.beam((0.3, -D / 2 - 0.9, 0.0), (0.3, -D / 2 - 0.9, 1.0), 0.05, 0.05, "wood")       # hitching rail
    b.beam((1.6, -D / 2 - 0.9, 0.0), (1.6, -D / 2 - 0.9, 1.0), 0.05, 0.05, "wood")
    b.beam((0.3, -D / 2 - 0.9, 0.95), (1.6, -D / 2 - 0.9, 0.95), 0.04, 0.04, "wood")
    b.ellipsoid((-W / 2 - 0.2, -D / 2 - 0.3, 0.2), (0.3, 0.2, 0.2), "leather", rings=3, segs=6, smooth=True)
    dress(b, civ, tier, W / 2 + 0.3, -D / 2 - 0.5)
    return finish(b, "stable", civ, tier, 1491)


def siege_workshop(civ, tier):
    b = Builder("siege_workshop_%s_%d" % (civ, tier), seed=1501 + tier)
    # a big open timber hangar at the back with the frame of a siege engine under construction, and a trebuchet in the yard
    W, D, H = 5.4, 2.6, 2.3
    y = 1.6
    z0 = 0.1
    b.box((0, y, 0.05), (W + 0.4, D + 0.3, 0.1), "stone_dark")
    for sx in (-1, 0, 1):
        for sy in (-1, 1):
            b.prism((sx * W / 2.1, y + sy * D / 2.05, z0), 0.1, 0.09, H, 6, FRAME[civ] if civ in ("chinese", "indian") else "wood")
    b.box((0, y + D / 2 - 0.05, z0 + H / 2), (W, 0.12, H), WALL[civ] if civ != "mongol" else "plank")
    if civ == "chinese":
        curved_hip(b, 0, y, z0 + H + 0.05, W, D, 1.05, 0.7, "tile_jade" if tier == 2 else "tile_grey", ridge_len=W * 0.6, upturn=0.18, sag=0.05, steps=4)
    elif civ == "mongol":
        roof(b, civ, W, D, z0 + H, tier, rise=1.0, over=0.5, cy=y)
    elif civ == "turkish":
        b.box((0, y, z0 + H + 0.07), (W + 0.3, D + 0.3, 0.14), "stone_light")
        curved_hip(b, 0, y, z0 + H + 0.14, W, D, 0.85, 0.5, "tile_terracotta", ridge_len=W * 0.5, upturn=0.0, sag=0.0, steps=3, ridge_colour="wood_dark")
    else:
        b.box((0, y, z0 + H + 0.08), (W + 0.3, D + 0.3, 0.16), "sandstone_cream")
        for x in (-2.2, 2.2):
            chhatri(b, x, y, z0 + H + 0.16, 0.7)
    # the engine being built: a ram frame with a roof and a wheeled bed
    b.box((-1.3, y, 0.5), (2.2, 1.0, 0.12), "wood")
    for sy in (-1, 1):
        for sx in (-1, 1):
            b.prism((-1.3 + sx * 0.7, y + sy * 0.58, 0.32), 0.32, 0.32, 0.08, 10, "wood_dark", rot=(90, 0, 0))
    for sx in (-1, 1):
        b.beam((-1.3 + sx * 0.95, y, 0.55), (-1.3 + sx * 0.5, y, 1.5), 0.07, 0.05, "wood")
    b.box((-1.3, y, 1.55), (2.0, 1.1, 0.1), "plank")
    b.beam((-1.3, y - 0.5, 1.0), (-1.3, y - 1.4, 0.8), 0.14, 0.12, "iron") if False else None
    b.prism((-1.3 + 1.05, y, 0.95), 0.1, 0.1, 1.6, 6, "wood_dark", rot=(0, 90, 0))
    b.ellipsoid((-1.3 + 2.0, y, 0.95), (0.18, 0.18, 0.18), "iron", rings=3, segs=6)
    wood_pile(b, 2.0, y - 0.1, rows=3, length=1.4)
    trebuchet(b, 1.2, -1.5, 0.95)
    for k in range(3):
        b.ellipsoid((-2.6 + k * 0.32, -1.3, 0.14), (0.16, 0.15, 0.13), "stone_dark", rings=3, segs=6)
    b.prism((-2.6, -2.0, 0), 0.3, 0.3, 0.3, 8, "iron")
    dress(b, civ, tier, -2.8, -2.4)
    return finish(b, "siege_workshop", civ, tier, 1511)


def guard_post(civ, tier):
    b = Builder("guard_post_%s_%d" % (civ, tier), seed=1521 + tier)
    # a four-legged timber lookout with a roofed cabin, ladder and beacon, inside a palisade ring
    h = 2.4 + 0.2 * tier
    for sx in (-1, 1):
        for sy in (-1, 1):
            b.beam((sx * 1.05, sy * 1.05, 0.0), (sx * 0.78, sy * 0.78, h), 0.11, 0.09, "wood")
    for z in (0.7, 1.5):
        for sx in (-1, 1):
            b.beam((sx * (1.05 - z * 0.11), -1.0 + z * 0.1, z), (sx * (1.05 - z * 0.11), 1.0 - z * 0.1, z), 0.05, 0.05, "wood_dark")
        b.beam((-1.0 + z * 0.1, -1.0 + z * 0.12, z), (1.0 - z * 0.1, -1.0 + z * 0.12, z), 0.05, 0.05, "wood_dark")
    b.beam((-0.95, -0.95, 0.7), (0.95, 0.95, 1.5), 0.04, 0.04, "wood_dark")
    b.beam((0.95, -0.95, 0.7), (-0.95, 0.95, 1.5), 0.04, 0.04, "wood_dark")
    b.box((0, 0, h + 0.05), (2.0, 2.0, 0.1), "plank")
    for sx in (-1, 1):
        for sy in (-1, 1):
            b.prism((sx * 0.88, sy * 0.88, h + 0.1), 0.05, 0.05, 1.05, 5, "wood")
    for i in range(3):
        b.box((0, -0.9, h + 0.4 + i * 0.22), (1.8, 0.04, 0.08), "wood_dark")
    for sx in (-1, 1):
        b.box((sx * 0.9, 0, h + 0.5), (0.04, 1.8, 0.4), "plank")
    b.box((0, 0.9, h + 0.55), (1.8, 0.04, 0.5), "plank")
    zt = h + 1.15
    if civ == "chinese":
        curved_hip(b, 0, 0, zt, 2.0, 2.0, 0.8, 0.55, "tile_jade" if tier == 2 else "tile_grey", ridge_len=0.4, upturn=0.2, sag=0.05, steps=4)
    elif civ == "mongol":
        b.prism((0, 0, zt), 1.5, 0.05, 0.9, 10, "felt")
    elif civ == "turkish":
        b.prism((0, 0, zt), 1.5, 0.05, 0.85, 4, "tile_terracotta", rot=(0, 0, 45))
    else:
        b.box((0, 0, zt + 0.06), (2.3, 2.3, 0.12), "sandstone_cream")
        dome(b, 0, 0, zt + 0.12, 0.85, "sandstone_cream", profile="onion", height=0.9, n=10, finial="gold", finial_h=0.25)
    ladder(b, 0.0, -1.35, h, lean=0.55)
    b.prism((1.4, -1.2, 0), 0.05, 0.05, 1.4, 5, "wood")
    b.prism((1.4, -1.2, 1.4), 0.22, 0.17, 0.2, 8, "iron")
    b.ellipsoid((1.4, -1.2, 1.65), (0.12, 0.12, 0.2), "gold", rings=3, segs=6)
    for k in range(7):
        b.prism((-1.9 + k * 0.63, 1.5, 0), 0.06, 0.02, 1.1 + (k % 2) * 0.15, 5, "wood")
    banner(b, -1.7, -1.4, 0, 2.2, ACCENT[civ] if civ != "chinese" else "vermilion")
    if tier >= 1:
        b.box((-1.5, 1.1, 0.3), (0.6, 0.4, 0.6), "plank"); sack(b, -0.9, 1.2)
    return finish(b, "guard_post", civ, tier, 1531)


def shipyard(civ, tier):
    b = Builder("shipyard_%s_%d" % (civ, tier), seed=1541 + tier)
    # a slipway with a hull on stocks, ribs and planking half done, scaffolding, a crane, timber stacks and a shed
    b.box((0, -0.2, 0.06), (2.4, 5.0, 0.12), "plank")
    for k in range(9):
        b.box((0, -2.5 + k * 0.58, 0.14), (2.0, 0.08, 0.06), "wood_dark")
    for sx in (-1, 1):
        b.box((sx * 1.3, -0.2, 0.1), (0.15, 5.0, 0.2), "wood")
    keel = 0.55
    b.beam((0, -2.3, keel), (0, 2.3, keel + 0.3), 0.14, 0.14, "wood_dark")
    for k in range(9):
        y = -2.0 + k * 0.5
        w = 0.95 * math.sin((k + 0.6) / 9.6 * math.pi) ** 0.6
        for sx in (-1, 1):
            b.beam((sx * 0.05, y, keel + 0.05), (sx * w, y, keel + 0.45 + 0.35 * w), 0.06, 0.05, "wood")
        if k < 5:
            for sx in (-1, 1):
                for j in range(3):
                    b.box((sx * (w * (0.35 + j * 0.25)), y + 0.25, keel + 0.2 + j * 0.3 * w + 0.1), (w * 0.3, 0.46, 0.04), "plank", rot=(0, sx * 25, 0))
    b.beam((0, 2.3, keel + 0.3), (0, 2.6, keel + 1.3), 0.1, 0.08, "wood_dark")
    b.prism((0, 0.2, keel + 0.1), 0.05, 0.04, 2.6, 6, "wood") if tier >= 2 else None
    for sx in (-1, 1):                                              # scaffolding
        for k in range(3):
            b.prism((sx * 1.6, -1.6 + k * 1.6, 0), 0.045, 0.04, 2.0, 5, "wood")
        b.box((sx * 1.6, 0, 1.0), (0.1, 3.4, 0.05), "wood_dark")
        b.box((sx * 1.6, 0, 1.9), (0.25, 3.4, 0.05), "plank")
    crane(b, 2.3, 1.5, 3.2, -1.7)
    # culture shed for the shipwrights
    _shed(b, civ, tier, 1.5, 1.4, 1.5, -2.8, 1.3)
    wood_pile(b, 2.4, -1.7, rows=4, length=1.4)
    for k in range(3):
        b.prism((-2.6, -2.2 + k * 0.4, 0.2), 0.16, 0.16, 1.4, 8, "wood", rot=(0, 90, 0))
    barrel(b, -2.7, -0.4)
    b.box((-2.3, -0.6, 0.2), (0.5, 0.4, 0.4), "plank")
    dress(b, civ, tier, 2.6, -2.6)
    return finish(b, "shipyard", civ, tier, 1551)


def dock(civ, tier):
    b = Builder("dock_%s_%d" % (civ, tier), seed=1561 + tier)
    # a plank pier on piles running out to the water (toward -Y), with bollards, crates, a crane and a moored boat
    L = 4.6
    b.box((0, -0.6, 0.62), (1.7, L, 0.12), "plank")
    for k in range(int(L / 0.32)):
        b.box((0, 1.6 - k * 0.32, 0.69), (1.7, 0.03, 0.02), "wood_dark")
    for k in range(5):
        for sx in (-1, 1):
            b.prism((sx * 0.8, 1.5 - k * 1.0, 0), 0.08, 0.07, 0.78, 6, "wood_dark")
    for sx in (-1, 1):
        b.box((sx * 0.85, -0.6, 0.55), (0.1, L, 0.14), "wood")
    for k in range(3):
        b.prism((-0.72, 0.6 - k * 1.4, 0.74), 0.09, 0.08, 0.3, 6, "iron")
    b.prism((0.72, -2.3, 0.74), 0.09, 0.08, 0.3, 6, "iron")
    boat(b, 1.9, -1.4, 0.0, 2.6, 0.9, colour="wood_dark" if civ != "turkish" else "turquoise", sail=tier >= 1)
    b.box((0.15, -2.4, 0.48), (0.5, 0.4, 0.05), "plank") if False else None
    for k in range(3):
        crate(b, -0.4, 1.0 - k * 0.6, 0.74)
    barrel(b, 0.3, 1.2, 0.74); barrel(b, 0.55, 0.9, 0.74)
    crane(b, -0.6, -1.8, 3.0, 1.5)
    b.beam((-0.6, -1.8, 0.7), (-0.6, -1.8, 0.75), 0.02, 0.02, "wood")
    for k in range(2):
        b.prism((0.3 + k * 0.25, -0.8, 0.74), 0.16, 0.16, 0.06, 8, "rope")
    # the culture warehouse/gate at the land end, with a lamp post
    sx0, sy0 = 0.0, 2.6
    W, D, H = 3.0, 1.3, 1.3
    if civ == "chinese":
        b.box((sx0, sy0, 0.65), (W, D, H), "whitewash")
        for sx in (-1, 1):
            b.prism((sx * W / 2, sy0 - D / 2, 0), 0.08, 0.07, H, 6, "vermilion")
        curved_hip(b, sx0, sy0, H + 0.05, W, D, 0.7, 0.45, "tile_jade" if tier == 2 else "tile_grey", ridge_len=W * 0.5, upturn=0.15, sag=0.04, steps=4)
    elif civ == "mongol":
        ger(b, sx0 - 0.6, sy0, 0.9, 0.8, 0.6, tier, accent="turquoise")
        b.box((sx0 + 1.0, sy0, 0.35), (0.8, 0.7, 0.7), "plank")
    elif civ == "turkish":
        b.box((sx0, sy0, 0.65), (W, D, H), "whitewash")
        b.box((sx0, sy0, H + 0.07), (W + 0.2, D + 0.2, 0.14), "stone_light")
        dome(b, sx0, sy0, H + 0.14, 0.62, "dome_lead", profile="hemi", height=0.5, n=10, finial="gold", finial_h=0.18)
        dome(b, sx0 + 1.0, sy0, H + 0.14, 0.4, "turquoise", profile="hemi", height=0.36, n=8, finial="gold", finial_h=0.14)
    else:
        b.box((sx0, sy0, 0.65), (W, D, H), "sandstone_red")
        b.box((sx0, sy0, H + 0.08), (W + 0.3, D + 0.3, 0.16), "sandstone_cream")
        chhatri(b, sx0 - 0.9, sy0, H + 0.16, 0.6)
        chhatri(b, sx0 + 0.9, sy0, H + 0.16, 0.6)
    b.box((sx0 - 0.4, sy0 - D / 2 - 0.02, 0.55), (0.9, 0.08, 1.0), "black") if civ != "mongol" else None
    b.prism((1.9, 1.6, 0), 0.05, 0.05, 2.0, 6, "wood")
    lantern(b, 1.9, 1.6, 2.05, "gold" if civ != "chinese" else "red")
    dress(b, civ, tier, -1.6, 0.8)
    return finish(b, "dock", civ, tier, 1571)


def mill(civ, tier):
    """A grain mill. The four sails are added by the game (they turn), on a hub 3.0 m up at the front (-Y) face."""
    b = Builder("mill_%s_%d" % (civ, tier), seed=1601 + tier)
    H = 2.6 + 0.2 * tier
    if civ == "chinese":       # stone base, whitewashed upper storey between red posts, curved double roof
        plinth(b, 2.9, 2.9, 0.5, "stone_light", steps=2)
        b.box((0, 0, 0.5 + H / 2), (2.3, 2.3, H), "whitewash")
        for sx in (-1, 1):
            for sy in (-1, 1):
                b.prism((sx * 1.15, sy * 1.15, 0.5), 0.09, 0.08, H, 8, "vermilion")
        b.box((0, 0, 0.5 + H - 0.05), (2.5, 2.5, 0.12), "vermilion")
        curved_hip(b, 0, 0, 0.5 + H + 0.06, 2.3, 2.3, 1.0, 0.6, "tile_jade" if tier == 2 else "tile_grey", ridge_len=0.6, upturn=0.18, sag=0.05, steps=5)
        door_panel(b, 0.7, -1.17, 0.85, 1.3, 0.5, frame="vermilion")
    elif civ == "mongol":      # round timber tower on a stone ring under a felt cone
        b.prism((0, 0, 0), 1.45, 1.4, 0.3, 14, "stone_dark")
        b.prism((0, 0, 0.3), 1.25, 1.0, H, 14, "plank")
        for k in range(4):
            b.prism((0, 0, 0.6 + k * 0.6), 1.26 - k * 0.07, 1.26 - k * 0.07, 0.07, 14, "wood_dark")
        b.prism((0, 0, 0.3 + H), 1.45, 0.05, 1.15, 14, "felt")
        b.prism((0, 0, 0.3 + H - 0.05), 1.42, 1.42, 0.1, 14, ACCENT["mongol"])
        door_panel(b, 0.0, -1.27, 0.9, 1.3, 0.3, frame="wood_dark")
    elif civ == "turkish":     # the classic whitewashed stone windmill tower under a terracotta cone
        b.prism((0, 0, 0), 1.45, 1.4, 0.3, 16, "stone")
        b.prism((0, 0, 0.3), 1.3, 1.0, H + 0.2, 16, "whitewash")
        b.prism((0, 0, 0.3 + H + 0.2), 1.4, 1.4, 0.14, 16, "stone_light")
        b.prism((0, 0, 0.44 + H + 0.2), 1.42, 0.05, 1.1, 16, "tile_terracotta")
        door_panel(b, 0.0, -1.27, 0.9, 1.3, 0.3, frame="stone_light", studs=True)
        b.box((0.0, -1.2, 0.3 + H * 0.7), (0.4, 0.2, 0.5), "turquoise")
    else:                      # red sandstone tower with a cream band, merlons and a chhatri on top
        plinth(b, 2.7, 2.7, 0.4, "sandstone_cream", steps=1)
        b.frustum(0.4, 0.4 + H, (2.3, 2.3), (1.9, 1.9), "sandstone_red")
        b.box((0, 0, 0.4 + H + 0.08), (2.3, 2.3, 0.16), "sandstone_cream")
        for k in range(6):
            b.box((-1.0 + k * 0.4, -1.1, 0.4 + H + 0.36), (0.22, 0.16, 0.3), "sandstone_cream")
        chhatri(b, 0, 0.2, 0.4 + H + 0.16, 0.9)
        door_panel(b, 0.0, -1.17, 0.9, 1.3, 0.4, frame="sandstone_cream")
    # the miller's yard: a stone wheel, sacks of grain and flour, a barrow
    b.prism((1.9, -1.2, 0.0), 0.5, 0.5, 0.18, 12, "stone_light")
    b.prism((1.9, -1.2, 0.18), 0.12, 0.12, 0.16, 8, "stone")
    for k in range(4):
        sack(b, -1.9, -1.0 + k * 0.32, "white" if k % 2 else "canvas")
    sack(b, -1.55, -0.9, "white", 0.9, 0.44)
    b.box((1.7, 0.3, 0.3), (0.7, 0.5, 0.25), "wood")
    b.prism((1.4, 0.3, 0.2), 0.14, 0.14, 0.05, 8, "wood_dark", rot=(0, 90, 0))
    dress(b, civ, tier, -2.0, -1.7)
    return finish(b, "mill", civ, tier, 1611)


KINDS = dict(granary=granary, warehouse=warehouse, bakery=bakery, smithy=smithy, armory=armory, fishing_hut=fishing_hut,
             hunting_lodge=hunting_lodge, quarry=quarry, iron_mine=iron_mine, gold_mine=gold_mine, tavern=tavern,
             trading_post=trading_post, merchant_house=merchant_house, archery_range=archery_range, stable=stable,
             siege_workshop=siege_workshop, guard_post=guard_post, shipyard=shipyard, dock=dock, mill=mill)


def main():
    args = sys.argv[1:]
    civs = [a for a in args if a in CIVS] or list(CIVS)
    kinds = [a for a in args if a in KINDS] or list(KINDS)
    os.makedirs(OUT, exist_ok=True)
    for civ in civs:
        for kind in kinds:
            for tier in range(3):
                reset_scene()
                obj = KINDS[kind](civ, tier)
                tris, verts = mesh_stats(obj)
                print("STATS %s %s tier %d tris=%d" % (kind, civ, tier, tris), flush=True)
                export_glb([obj], os.path.join(OUT, "%s_%s_%d.glb" % (kind, civ, tier)))


if __name__ == "__main__":
    main()
