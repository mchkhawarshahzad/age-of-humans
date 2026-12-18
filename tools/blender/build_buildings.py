"""Generates the remaining game buildings as textured glTF models in assets/models_pilot/.
    python tools/blender/build_buildings.py [name ...]
Front is Blender -Y (Godot +Z); origin at the centre of the footprint on the ground."""
import math
import os
import sys

sys.path.insert(0, os.path.dirname(__file__))
from aoh_common import *  # noqa: E402,F403
from aoh_parts import *  # noqa: E402,F403


def chimney_tall(b, x, y, z0, h, w=0.6):
    b.box((x, y, z0 + h / 2), (w, w, h), "stone")
    b.box((x, y, z0 + h - 0.05), (w + 0.16, w + 0.16, 0.12), "stone_dark")
    b.box((x, y, z0 + h + 0.03), (w - 0.26, w - 0.26, 0.06), "black")


def house_stone(b):
    hall(b, 3.4, 3.0, wall_h=2.0, ridge=1.2, wall="stone", seam=None, roof="roof_red", roof_dark="roof_red_dark",
         gable="stone", windows=(-1.05, 1.05), door_x=0.0, chimney=(-1.0, 0.6), shutter="shutter")
    for sx in (-1, 1):
        for z in (0.7, 1.2, 1.7, 2.2):
            b.box((sx * 1.7, -1.5, z), (0.3, 0.3, 0.24), "stone_light")
    crate(b, 1.2, -1.9, 0.0, 0.45)
    barrel(b, -1.35, -1.85, 0.0)


def bakery_interior(b):
    """Brick oven, prep table, dough, flour and bread racks, seen when the roof is cut away."""
    fz = 0.33
    # oven in the back right corner, mouth facing the room
    b.box((0.8, 0.88, fz + 0.4), (1.1, 0.8, 0.8), "brick")
    b.box((0.8, 0.88, fz + 0.86), (0.95, 0.7, 0.12), "brick")
    b.box((0.8, 0.47, fz + 0.38), (0.5, 0.06, 0.38), "black")
    b.box((0.8, 0.5, fz + 0.04), (0.7, 0.14, 0.08), "stone_dark")
    # stack of firewood beside the oven
    for i in range(3):
        b.prism((1.18, 0.35 + i * 0.0, fz + 0.1 + i * 0.16), 0.07, 0.07, 0.5, 6, "wood", rot=(0, 90, 0))
    # prep table with dough and a rolling pin
    for sx in (-1, 1):
        for sy in (-1, 1):
            b.box((-0.55 + sx * 0.5, 0.3 + sy * 0.25, fz + 0.4), (0.07, 0.07, 0.8), "wood")
    b.box((-0.55, 0.3, fz + 0.82), (1.2, 0.7, 0.07), "plank")
    for i, x in enumerate((-0.85, -0.55, -0.25)):
        b.ellipsoid((x, 0.28 + (i % 2) * 0.1, fz + 0.92), (0.15, 0.12, 0.08), "straw", 3, 7, smooth=True)
    b.prism((-0.55, 0.52, fz + 0.88), 0.03, 0.03, 0.4, 6, "wood", rot=(0, 90, 0))
    # flour sacks and a bread rack on the left wall
    sack(b, -1.12, -0.7, fz, "canvas")
    sack(b, -1.0, -0.35, fz, "canvas")
    sack(b, 0.3, 0.95, fz, "canvas")
    for z in (0.55, 1.05, 1.5):
        b.box((-1.15, 0.9, fz + z), (0.34, 1.0, 0.05), "plank")
    for z in (0.55, 1.05):
        for y in (0.65, 0.9, 1.15):
            b.ellipsoid((-1.15, y, fz + z + 0.1), (0.13, 0.1, 0.07), "straw", 3, 6, smooth=True)
    barrel(b, 0.2, -0.95, fz)


def bakery(b):
    hall(b, 3.0, 2.8, wall_h=2.0, ridge=1.1, wall="plaster", seam=None, roof="roof_red", roof_dark="roof_red_dark",
         gable="plaster", windows=(0.85,), door_x=-0.6, chimney=None, shutter="shutter", hollow=True)
    bakery_interior(b)
    # beams on the plaster
    for x in (-1.5, -0.1, 1.5):
        b.box((x, -1.42, 1.3), (0.16, 0.06, 2.0), "wood")
    b.box((0, -1.43, 2.2), (3.1, 0.06, 0.14), "wood")
    # brick oven annex on the back and big chimney
    b.box((0.5, 1.9, 0.6), (1.8, 1.0, 1.2), "brick")
    b.prism((0.5, 1.9, 1.2), 0.9, 0.0, 0.0001 + 0.5, 12, "brick", scale=(1.0, 0.6)) if False else None
    b.ellipsoid((0.5, 1.9, 1.15), (0.95, 0.6, 0.55), "brick", 4, 10, smooth=True)
    chimney_tall(b, 0.5, 1.9, 1.5, 2.2, 0.55)
    # outside: bread table, sacks, barrel
    b.box((1.2, -1.95, 0.8), (1.0, 0.55, 0.06), "plank")
    for sx in (-1, 1):
        for sy in (-1, 1):
            b.box((1.2 + sx * 0.42, -1.95 + sy * 0.2, 0.4), (0.07, 0.07, 0.8), "wood")
    for i in range(3):
        b.ellipsoid((0.9 + i * 0.3, -1.95, 0.9), (0.13, 0.09, 0.07), "straw", 3, 6, smooth=True)
    for i, x in enumerate((-1.3, -1.0)):
        sack(b, x, -1.9 + i * 0.1, 0.0, "canvas")
    barrel(b, -1.7, -1.8, 0.0)
    b.box((0, -1.95, 2.55), (0.05, 0.05, 0.05), "wood")
    b.beam((-0.6, -1.5, 2.1), (-0.6, -1.9, 2.1), 0.06, 0.06, "wood_dark")
    b.box((-0.6, -1.92, 1.88), (0.5, 0.05, 0.4), "straw")


def smithy(b):
    hall(b, 2.6, 2.6, wall_h=1.9, ridge=1.0, wall="stone", seam=None, roof="shingle_dark", roof_dark="shingle",
         gable="stone", windows=(-0.7,), door_x=0.45, side_windows=(), chimney=None, shutter="shutter")
    chimney_tall(b, -0.6, 0.6, 1.9, 2.6, 0.7)
    # open lean-to forge on the right
    for y in (-1.25, 1.25):
        b.box((1.95, y, 1.0), (0.14, 0.14, 2.0), "wood")
    b.slab((1.3, -1.45, 2.25), (2.2, -1.45, 1.85), (2.2, 1.45, 1.85), (1.3, 1.45, 2.25), 0.1, "shingle_dark")
    b.box((1.7, 0.7, 0.45), (0.9, 1.0, 0.9), "stone_dark")
    b.box((1.7, 0.7, 0.92), (0.8, 0.9, 0.08), "coal")
    b.ellipsoid((1.7, 0.7, 0.98), (0.3, 0.3, 0.1), "gold_ore", 3, 7)
    # anvil on a stump
    b.prism((1.7, -0.6, 0.0), 0.28, 0.24, 0.55, 8, "wood")
    b.box((1.7, -0.6, 0.62), (0.55, 0.22, 0.14), "iron")
    b.box((1.7, -0.6, 0.72), (0.3, 0.2, 0.1), "iron")
    b.prism((2.05, -0.6, 0.66), 0.05, 0.02, 0.2, 6, "iron", rot=(0, 90, 0))
    # water barrel, weapon rack
    barrel(b, 1.75, 1.4 - 0.2, 0.0, 0.27, 0.65, "plank_dark")
    for x in (-1.6, -1.2):
        b.beam((x, -1.55, 0.0), (x + 0.1, -1.55, 1.1), 0.07, 0.07, "wood")
    for x in (-1.5, -1.3):
        b.beam((x - 0.05, -1.6, 0.1), (x + 0.05, -1.6, 1.0), 0.05, 0.03, "steel")
    b.box((-1.4, -1.62, 0.6), (0.6, 0.05, 0.05), "wood")


def tavern(b):
    r = hall(b, 3.6, 3.0, wall_h=2.9, ridge=1.3, wall="plaster", seam=None, roof="shingle", roof_dark="shingle_dark",
             gable="plaster", windows=(-1.1, 1.1), door_x=0.0, side_windows=(0.0,), chimney=(1.2, 0.8), shutter="shutter")
    # half-timber bands and upper windows
    for z in (1.95,):
        b.box((0, -1.51, z), (3.7, 0.08, 0.16), "wood_dark")
    for x in (-1.65, -0.55, 0.55, 1.65):
        b.box((x, -1.51, 2.2), (0.12, 0.08, 1.9), "wood_dark")
    for x in (-1.1, 0.0, 1.1):
        window(b, x, -1.5, 2.6, (0, -1), shutter="shutter")
    # hanging sign
    b.beam((1.6, -1.55, 1.7), (1.6, -2.1, 1.7), 0.07, 0.07, "wood_dark")
    b.box((1.6, -2.1, 1.45), (0.04, 0.5, 0.5), "plank")
    b.prism((1.58, -2.1, 1.45), 0.14, 0.14, 0.04, 8, "gold", rot=(0, 90, 0))
    barrel(b, -1.5, -1.95, 0.0)
    barrel(b, -1.1, -2.0, 0.0)
    b.box((-0.9, -2.05, 0.35), (0.5, 0.5, 0.06), "plank")
    for sx in (-1, 1):
        for sy in (-1, 1):
            b.box((-0.9 + sx * 0.22, -2.05 + sy * 0.22, 0.17), (0.06, 0.06, 0.34), "wood")
    b.box((1.3, -2.0, 0.55), (0.9, 0.4, 0.06), "plank")
    for x in (0.95, 1.65):
        b.box((x, -2.0, 0.28), (0.07, 0.35, 0.56), "wood")


def chapel(b):
    hall(b, 3.4, 2.6, wall_h=2.3, ridge=1.3, wall="stone", seam=None, roof="slate", roof_dark="slate",
         gable="stone", windows=(), door_x=0.55, door_w=0.95, side_windows=(), back_windows=(), shutter=None, chimney=None)
    for x in (-0.8, 1.2):
        b.box((x, 1.31, 1.7), (0.4, 0.1, 0.9), "glass")
        b.prism((x, 1.31, 2.15), 0.2, 0.2, 0.1, 8, "glass", rot=(90, 0, 0)) if False else None
    for y in (-0.5, 0.5):
        for sx in (-1, 1):
            b.box((sx * 1.7, y, 1.7), (0.1, 0.4, 0.9), "glass")
    # buttresses
    for sx in (-1, 1):
        for y in (-0.9, 0.9):
            b.frustum(0.0, 2.2, (0.4, 0.4), (0.25, 0.3), "stone_dark", centre=(sx * 1.85, y))
    # bell tower at the front left
    b.box((-1.0, -1.45, 2.4), (1.3, 1.3, 4.8), "stone")
    b.box((-1.0, -1.45, 0.1), (1.5, 1.5, 0.2), "stone_dark")
    for z in (1.0, 2.0, 3.0):
        b.box((-1.0, -1.45, z), (1.36, 1.36, 0.06), "stone_dark")
    b.box((-1.0, -2.12, 3.6), (0.4, 0.06, 0.9), "black")
    b.box((-1.0, -2.1, 1.7), (0.1, 0.06, 0.6), "black")
    b.prism((-1.0, -1.45, 4.8), 1.0, 0.0, 1.9, 4, "slate", start=math.pi / 4)
    b.beam((-1.0, -1.45, 6.6), (-1.0, -1.45, 7.4), 0.07, 0.07, "gold")
    b.beam((-1.2, -1.45, 7.15), (-0.8, -1.45, 7.15), 0.07, 0.07, "gold")
    b.ellipsoid((-1.0, -1.45, 3.75), (0.15, 0.15, 0.2), "gold", 3, 6, smooth=True)
    # cross on the gable
    b.beam((1.6, 0, 3.55), (1.6, 0, 4.1), 0.07, 0.07, "gold")
    b.beam((1.6, -0.17, 3.9), (1.6, 0.17, 3.9), 0.07, 0.07, "gold")


def storage(b):
    b.box((0, 0, 0.12), (3.7, 3.7, 0.24), "plank_dark")
    for sx in (-1, 1):
        for sy in (-1, 1):
            b.box((sx * 1.7, sy * 1.7, 1.2), (0.22, 0.22, 2.2), "wood")
    b.box((0, 1.78, 1.2), (3.4, 0.08, 1.9), "plank")
    b.box((-1.78, 0, 1.2), (0.08, 3.4, 1.9), "plank")
    for i in range(-3, 4):
        b.box((i * 0.46, 1.83, 1.2), (0.03, 0.03, 1.9), "plank_dark")
    for z in (2.2,):
        for s in (-1, 1):
            b.box((0, s * 1.7, z + 0.05), (3.6, 0.16, 0.16), "wood_dark")
            b.box((s * 1.7, 0, z + 0.05), (0.16, 3.6, 0.16), "wood_dark")
    gable_roof(b, 3.6, 3.6, 2.25, 3.2, over=0.35, roof="shingle", dark="shingle_dark")
    b.beam((-1.7, -1.7, 2.1), (-1.1, -1.7, 2.1 - 0.0), 0.05, 0.05, "wood")
    for i, (x, y) in enumerate(((-1.2, 0.5), (-1.2, -0.2), (-0.6, 0.5))):
        crate(b, x, y, 0.24, 0.55, "plank", rot=i * 12)
    crate(b, -1.2, 0.5, 0.79, 0.45, "plank_dark", rot=20)
    barrel(b, 0.4, 1.2, 0.24)
    barrel(b, 0.95, 1.2, 0.24)
    barrel(b, 0.7, 0.55, 0.24)
    for i, x in enumerate((0.5, 0.9, 1.3)):
        sack(b, x, -0.3, 0.24, "canvas")
        sack(b, x + 0.12, 0.05, 0.24, "straw")
    log_pile(b, 0.9, -1.2, 0.24, (4, 3), 1.1, "x", 0.1)
    b.box((-0.2, -1.95, 0.05), (0.0001 + 3.4, 0.2, 0.1), "stone_light")


def lumber_camp(b):
    """Open timber lean-to with a sloped plank roof, log stores and a chopping yard (not a house)."""
    # trampled sawdust ground
    b.prism((0, -0.2, 0.0), 1.95, 1.95, 0.05, 14, "soil")
    b.prism((0.1, -0.5, 0.05), 1.25, 1.25, 0.02, 12, "hay")
    # shelter frame: four posts, rear wall, ridge beams and a sloped roof (high at the back)
    for x in (-1.6, 1.6):
        b.box((x, 0.15, 1.05), (0.2, 0.2, 2.1), "wood")
        b.box((x, 1.75, 1.4), (0.22, 0.22, 2.8), "wood")
        b.beam((x, 0.15, 2.05), (x, 1.75, 2.75), 0.14, 0.14, "wood_dark")
    b.box((0, 0.15, 2.0), (3.5, 0.16, 0.2), "wood_dark")
    b.box((0, 1.75, 2.75), (3.5, 0.16, 0.2), "wood_dark")
    for x in (-0.55, 0.55):
        b.beam((x, 0.15, 2.05), (x, 1.75, 2.75), 0.1, 0.1, "wood")
    b.slab((-1.95, -0.1, 2.12), (1.95, -0.1, 2.12), (1.95, 1.95, 2.92), (-1.95, 1.95, 2.92), 0.12, "shingle")
    b.slab((-1.95, -0.1, 2.0), (1.95, -0.1, 2.0), (1.95, 1.95, 2.8), (-1.95, 1.95, 2.8), 0.06, "shingle_dark")
    for i in range(8):
        b.box((-1.75 + i * 0.5, -0.1, 2.0), (0.06, 0.06, 0.16), "wood_dark")
    # rear wall of vertical planks (half height) and a cross brace
    b.box((0, 1.82, 0.7), (3.2, 0.1, 1.4), "plank_dark")
    for x in (-1.2, -0.4, 0.4, 1.2):
        b.box((x, 1.76, 0.7), (0.05, 0.04, 1.4), "wood")
    b.beam((-1.5, 1.7, 0.1), (1.5, 1.7, 1.9), 0.08, 0.06, "wood")
    # big log stack under the roof, and a rack of split firewood
    log_pile(b, -0.45, 1.2, 0.0, (6, 5, 4, 3), 2.2, "x", 0.15)
    for i in range(6):
        b.box((1.25, 1.35, 0.15 + i * 0.22), (0.7, 0.9, 0.2), "plank", rot=(0, 0, 8 * (i % 2)))
    for y in (0.95, 1.75):
        b.box((1.25, y, 0.5), (0.7, 0.06, 1.0), "wood_dark") if False else None
    # tools hanging on the front-left post: two axes and a saw
    b.box((-1.6, -0.02, 1.45), (0.5, 0.05, 0.08), "wood")
    for k, x in enumerate((-1.75, -1.5)):
        b.beam((x, -0.04, 1.4), (x, -0.04, 0.75), 0.05, 0.05, "wood")
        b.box((x + 0.07, -0.04, 0.8), (0.18, 0.04, 0.16), "steel")
    b.box((-1.25, -0.04, 1.05), (0.1, 0.03, 0.7), "steel_dark", rot=(0, 20, 0))
    # chopping stump with an axe stuck in it, scattered split logs and chips
    b.prism((-0.35, -1.0, 0.0), 0.42, 0.38, 0.62, 12, "plank_dark")
    b.prism((-0.35, -1.0, 0.62), 0.38, 0.38, 0.03, 12, "plank")
    b.beam((-0.35, -1.0, 0.65), (-0.05, -1.0, 1.25), 0.06, 0.06, "wood")
    b.box((-0.1, -1.0, 1.2), (0.06, 0.22, 0.2), "steel")
    for i in range(6):
        b.box((-0.9 + i * 0.28, -1.45 + 0.1 * (i % 3), 0.08), (0.13, 0.36, 0.13), "plank", rot=(0, 0, i * 27))
    for i in range(7):
        b.box((-0.7 + i * 0.2, -0.65 + 0.12 * ((i * 3) % 4), 0.035), (0.09, 0.04, 0.03), "hay", rot=(0, 0, i * 40))
    # saw bench with a log being cut (right front)
    for x in (0.7, 1.5):
        b.beam((x - 0.2, -1.25, 0.0), (x, -1.25, 0.65), 0.08, 0.08, "wood")
        b.beam((x + 0.2, -1.25, 0.0), (x, -1.25, 0.65), 0.08, 0.08, "wood")
    b.prism((0.55, -1.25, 0.82), 0.16, 0.16, 1.7, 8, "plank_dark", rot=(0, 90, 0))
    b.prism((0.55, -1.25, 0.82), 0.09, 0.09, 1.71, 6, "plank", rot=(0, 90, 0))
    b.box((1.1, -1.25, 1.02), (0.85, 0.03, 0.12), "steel")
    # crib of cross-stacked logs at the front right: the wood store
    for layer in range(4):
        for i in range(2):
            if layer % 2 == 0:
                b.prism((1.35, -0.45 + i * 0.7, 0.14 + layer * 0.26), 0.12, 0.12, 0.9, 8, "plank_dark", rot=(-90, 0, 0)) if False else None
        b.prism((1.0, -0.05 - layer * 0.0, 0.14 + layer * 0.26), 0.12, 0.12, 0.9, 8, "plank_dark", rot=(0, 90, 0)) if False else None
    for layer in range(4):
        if layer % 2 == 0:
            for j in range(2):
                b.prism((1.85 - 0.0, -0.35 - j * 0.6 + 0.0, 0.12 + layer * 0.22), 0.11, 0.11, 0.8, 8, "plank_dark", rot=(0, 90, 0))
        else:
            for j in range(2):
                b.prism((1.55 + j * 0.5, -0.1, 0.12 + layer * 0.22), 0.11, 0.11, 0.8, 8, "plank_dark", rot=(-90, 0, 0))
    # a small wheelbarrow of logs by the stump
    b.box((-1.2, -1.2, 0.35), (0.5, 0.7, 0.1), "wood")
    b.box((-1.2, -1.2, 0.5), (0.5, 0.06, 0.22), "plank_dark")
    b.prism((-1.2, -1.62, 0.17), 0.17, 0.17, 0.06, 10, "wood_dark", rot=(0, 90, 0))
    for i in range(3):
        b.prism((-1.3 + i * 0.12, -1.35, 0.42), 0.07, 0.07, 0.5, 8, "plank", rot=(-90, 0, 0))


def granary(b):
    hall(b, 3.2, 3.0, wall_h=2.0, ridge=1.3, wall="plank", seam="plank_dark", roof="straw", roof_dark="hay",
         gable="plank", windows=(), door_x=0.0, door_w=1.0, door_h=1.5, side_windows=(), found=0.75,
         found_colour="plank_dark", chimney=None, with_door=False)
    # raised floor posts
    for x in (-1.6, -0.55, 0.55, 1.6):
        for y in (-1.5, 1.5):
            b.prism((x, y, 0.0), 0.17, 0.14, 0.78, 8, "stone_dark")
    # door at the raised level
    door(b, 0.0, -1.5, 0.75, 1.0, 1.5, step=False)
    # ramp
    b.slab((-0.55, -1.55, 0.75), (0.55, -1.55, 0.75), (0.55, -2.0, 0.0), (-0.55, -2.0, 0.0), 0.1, "plank")
    b.beam((-0.55, -1.55, 0.95), (-0.55, -2.0, 0.2), 0.06, 0.05, "wood")
    b.beam((0.55, -1.55, 0.95), (0.55, -2.0, 0.2), 0.06, 0.05, "wood")
    for i, x in enumerate((-1.4, -1.1, 1.2)):
        sack(b, x, -1.75, 0.0, "canvas" if i % 2 == 0 else "straw")
    b.beam((-1.6, 1.52, 1.0), (-1.6, 1.52, 2.3), 0.04, 0.04, "wood_dark")
    for x in (-1.0, 0.0, 1.0):
        b.box((x, 1.52, 1.5), (0.5, 0.06, 0.08), "wood_dark")


def market(b):
    cols = (("red", "canvas"), ("banner_blue", "canvas"), ("roof_red", "canvas"))
    goods = (("red", "straw"), ("field_green", "hay"), ("cloth_blue", "cream"))
    for k, x in enumerate((-2.0, 0.0, 2.0)):
        a, c = cols[k]
        y = 0.4
        for sx in (-1, 1):
            b.box((x + sx * 0.8, y + 0.75, 1.1), (0.09, 0.09, 2.2), "wood")
            b.box((x + sx * 0.8, y - 0.75, 0.85), (0.09, 0.09, 1.7), "wood")
        b.box((x, y - 0.4, 0.4), (1.7, 0.7, 0.8), "plank")
        b.box((x, y - 0.4, 0.82), (1.8, 0.8, 0.07), "wood_dark")
        for i in range(8):
            xs = x - 0.9 + 0.225 + i * 0.225
            b.slab((xs - 0.1125, y + 0.85, 2.25), (xs + 0.1125, y + 0.85, 2.25), (xs + 0.1125, y - 0.9, 1.85), (xs - 0.1125, y - 0.9, 1.85),
                   0.05, a if i % 2 == 0 else c)
        b.box((x, y - 0.92, 1.8), (1.8, 0.05, 0.12), a)
        g1, g2 = goods[k]
        for i in range(4):
            for j in range(2):
                b.ellipsoid((x - 0.6 + i * 0.4, y - 0.5 + j * 0.25, 0.97), (0.11, 0.11, 0.09), g1 if (i + j) % 2 else g2, 3, 6, smooth=True)
    crate(b, -2.0, -1.5, 0.0, 0.5)
    crate(b, -1.4, -1.55, 0.0, 0.4, "plank_dark", rot=15)
    barrel(b, 0.8, -1.45, 0.0)
    sack(b, 1.2, -1.5, 0.0, "canvas")
    sack(b, 1.5, -1.45, 0.0, "straw")
    # small hand cart
    b.box((-0.3, -1.45, 0.45), (1.0, 0.6, 0.12), "plank")
    for sy in (-1, 1):
        b.prism((-0.3, -1.45 + sy * 0.34, 0.3), 0.3, 0.3, 0.06, 10, "wood_dark", rot=(90, 0, 0))
    b.beam((-0.8, -1.45, 0.5), (-1.5, -1.45, 0.35), 0.06, 0.06, "wood")


def keep(b):
    b.box((0, 0, 0.15), (5.6, 5.6, 0.3), "stone_dark")
    b.frustum(0.3, 5.8, (4.6, 4.6), (4.2, 4.2), "stone")
    for z in (1.2, 2.4, 3.6, 4.8):
        w = 4.6 - 0.4 * ((z - 0.3) / 5.5) + 0.05
        b.frustum(z - 0.03, z + 0.03, (w, w), (w, w), "stone_dark")
    b.box((0, 0, 5.9), (4.7, 4.7, 0.2), "stone_dark")
    crenellations(b, 4.5, 4.5, 6.0, 0.55, "stone", 0.75)
    # upper roof tower in the middle
    b.box((0, 0.3, 6.9), (2.0, 2.0, 1.8), "stone")
    b.pyramid(7.8, 9.4, (2.5, 2.5), "slate", centre=(0, 0.3))
    b.beam((0, 0.3, 9.4), (0, 0.3, 10.5), 0.07, 0.07, "wood_dark")
    b.box((0.4, 0.3, 10.2), (0.8, 0.03, 0.5), "flag")
    # corner turrets
    for sx in (-1, 1):
        for sy in (-1, 1):
            b.prism((sx * 2.4, sy * 2.4, 0.3), 0.72, 0.62, 6.6, 12, "stone", smooth=True)
            b.prism((sx * 2.4, sy * 2.4, 6.9), 0.7, 0.7, 0.14, 12, "stone_dark")
            b.prism((sx * 2.4, sy * 2.4, 7.04), 0.74, 0.0, 1.5, 12, "roof_red")
            b.ellipsoid((sx * 2.4, sy * 2.4, 8.6), (0.1, 0.1, 0.1), "gold", 3, 6)
            for z in (2.0, 4.2):
                b.box((sx * 2.4 * 1.12, sy * 2.4 * 1.12, z), (0.1, 0.1, 0.55), "black") if False else None
    # gate
    b.box((0, -2.35, 1.5), (1.7, 0.4, 3.0), "stone_light")
    b.box((0, -2.58, 1.1), (1.2, 0.1, 2.2), "door")
    b.prism((0, -2.58, 2.2), 0.6, 0.6, 0.1, 12, "door", rot=(90, 0, 0))
    for z in (0.5, 1.0, 1.5, 2.0):
        b.box((0, -2.64, z), (1.2, 0.03, 0.06), "iron")
    for x in (-0.5, 0.5):
        b.box((x, -2.64, 1.2), (0.05, 0.03, 2.2), "iron")
    b.box((0, -2.45, 0.2), (2.4, 0.9, 0.1), "stone_light")
    # arrow slits and windows
    for z in (2.9, 4.4):
        for x in (-1.2, 0.0, 1.2):
            b.box((x, -2.17, z), (0.14, 0.08, 0.7), "black")
        for y in (-1.2, 0.0, 1.2):
            b.box((2.17, y, z), (0.08, 0.14, 0.7), "black")
            b.box((-2.17, y, z), (0.08, 0.14, 0.7), "black")
    banner(b, -1.2, -2.3, 3.2, 1.9, "banner_blue", 0.55)
    banner(b, 1.2, -2.3, 3.2, 1.9, "banner_blue", 0.55)


def farm(b):
    b.box((0, 0, 0.05), (5.6, 5.6, 0.1), "soil")
    for i in range(7):
        y = -2.1 + i * 0.7
        crop = "field_green" if i % 3 != 1 else "field_gold"
        b.box((0, y, 0.18), (5.0, 0.36, 0.16), "soil")
        for j in range(14):
            x = -2.4 + j * 0.37
            h = 0.28 + 0.07 * ((i * 5 + j * 3) % 4)
            b.ellipsoid((x, y, 0.2 + h / 2 - 0.02), (0.14, 0.14, h / 2), crop, 3, 6, smooth=True)
    # fence with a gap at the front
    for sx in (-1, 1):
        fence(b, (sx * 2.85, -2.85, 0), (sx * 2.85, 2.85, 0), 0.8, 0.95)
    fence(b, (-2.85, 2.85, 0), (2.85, 2.85, 0), 0.8, 0.95)
    fence(b, (-2.85, -2.85, 0), (-0.7, -2.85, 0), 0.8, 0.95)
    fence(b, (0.7, -2.85, 0), (2.85, -2.85, 0), 0.8, 0.95)
    # scarecrow
    b.beam((0.0, 0.0, 0.0), (0.0, 0.0, 1.6), 0.07, 0.07, "wood")
    b.beam((-0.55, 0.0, 1.25), (0.55, 0.0, 1.25), 0.06, 0.06, "wood")
    b.box((0, 0, 1.0), (0.4, 0.2, 0.55), "cloth_brown")
    b.ellipsoid((0, 0, 1.62), (0.16, 0.16, 0.16), "straw", 3, 6)
    b.prism((0, 0, 1.75), 0.3, 0.3, 0.03, 8, "straw_hat" if False else "straw")
    b.prism((0, 0, 1.78), 0.14, 0.1, 0.16, 8, "straw")
    # hay bales and a barrel at the corner
    for i, x in enumerate((2.2, 2.65)):
        b.box((x, -2.3, 0.28), (0.5, 0.4, 0.4), "hay")
    b.box((2.4, -2.3, 0.68), (0.5, 0.4, 0.4), "hay")
    barrel(b, -2.4, 2.3, 0.0)


def quarry(b):
    b.box((0, 0, 0.04), (3.9, 3.9, 0.08), "soil")
    # terraced rock wall at the back
    for k, (z, w, y) in enumerate(((0.45, 3.8, 1.5), (1.0, 3.4, 1.65), (1.55, 3.0, 1.8), (2.1, 2.5, 1.9))):
        b.box((0, y, z), (w, 1.0 - k * 0.1, 0.62), "stone" if k % 2 == 0 else "stone_dark")
        for i in range(int(w / 0.8)):
            b.box((-w / 2 + 0.4 + i * 0.8, y - 0.5 + 0.12 * k, z + 0.05), (0.7, 0.06, 0.5), "stone_light", rot=(0, 0, 0))
    # cut blocks
    for i, (x, y, z) in enumerate(((-1.2, -0.3, 0.0), (-0.6, -0.3, 0.0), (-0.9, -0.3, 0.42), (1.1, -0.9, 0.0), (1.6, -0.9, 0.0))):
        b.box((x, y, z + 0.2), (0.55, 0.5, 0.4), "stone_light" if i % 2 else "stone", rot=(0, 0, i * 7))
    # wooden crane
    b.beam((0.8, 0.3, 0.0), (0.8, 0.3, 2.4), 0.14, 0.14, "wood")
    b.beam((0.8, 0.3, 2.3), (0.8, -1.1, 2.3), 0.12, 0.12, "wood")
    b.beam((0.8, 0.3, 1.3), (0.8, -0.7, 2.25), 0.08, 0.08, "wood_dark")
    b.beam((0.8, -0.9, 2.3), (0.8, -0.9, 1.1), 0.02, 0.02, "rope")
    b.box((0.8, -0.9, 0.95), (0.4, 0.4, 0.3), "stone")
    # cart and tools
    b.box((-1.4, -1.4, 0.4), (0.9, 0.6, 0.35), "plank")
    for sy in (-1, 1):
        b.prism((-1.4, -1.4 + sy * 0.35, 0.28), 0.27, 0.27, 0.06, 10, "wood_dark", rot=(90, 0, 0))
    b.box((-1.4, -1.4, 0.65), (0.8, 0.5, 0.2), "stone_light")
    b.beam((1.6, -1.6, 0.05), (1.9, -1.45, 0.75), 0.06, 0.06, "wood")
    b.box((1.93, -1.43, 0.78), (0.3, 0.07, 0.06), "iron", rot=(0, 0, 30))


def mine(b, ore):
    # rock mound
    b.ellipsoid((0, 0.7, 0.0), (2.0, 1.7, 2.2), "stone", 5, 10)
    b.ellipsoid((-1.1, 0.6, 0.0), (1.2, 1.2, 1.5), "stone_dark", 4, 8)
    b.ellipsoid((1.2, 0.8, 0.0), (1.1, 1.2, 1.3), "stone_dark", 4, 8)
    for i, (x, y, z) in enumerate(((-0.5, 1.5, 1.3), (0.9, 1.6, 0.9), (-1.4, 0.2, 0.6), (1.5, 0.1, 0.5), (0.1, 0.3, 1.9))):
        b.box((x, y, z), (0.5, 0.4, 0.3), ore if i % 2 == 0 else "stone_light", rot=(10 * i, 5 * i, 20 * i))
    # timber portal (opening faces -Y)
    fy = -0.5
    b.box((0, fy + 0.05, 0.9), (1.5, 0.5, 1.8), "black")
    for sx in (-1, 1):
        b.box((sx * 0.85, fy - 0.1, 1.0), (0.22, 0.3, 2.0), "wood")
    b.box((0, fy - 0.1, 2.05), (2.2, 0.32, 0.26), "wood_dark")
    b.beam((-0.85, fy - 0.12, 1.5), (-0.4, fy - 0.12, 2.0), 0.1, 0.1, "wood")
    b.beam((0.85, fy - 0.12, 1.5), (0.4, fy - 0.12, 2.0), 0.1, 0.1, "wood")
    # rails and sleepers going out
    for sx in (-1, 1):
        b.beam((sx * 0.4, -0.2, 0.08), (sx * 0.4, -2.0, 0.08), 0.06, 0.06, "iron")
    for i in range(7):
        b.box((0, -0.3 - i * 0.26, 0.04), (1.0, 0.1, 0.06), "wood_dark")
    # ore cart
    b.box((0, -1.3, 0.55), (0.9, 0.8, 0.4), "wood")
    b.box((0, -1.3, 0.78), (0.8, 0.7, 0.06), "iron")
    for i in range(6):
        b.ellipsoid((-0.25 + (i % 3) * 0.25, -1.45 + (i // 3) * 0.3, 0.92), (0.13, 0.12, 0.11), ore, 3, 6)
    for sx in (-1, 1):
        for sy in (-1, 1):
            b.prism((sx * 0.5, -1.3 + sy * 0.28, 0.2), 0.13, 0.13, 0.05, 8, "iron", rot=(0, 90, 0))
    # ore piles, pickaxe, lantern
    for i, (x, y) in enumerate(((1.4, -1.0), (1.8, -1.3), (1.6, -0.6), (-1.5, -1.1), (-1.8, -0.7))):
        b.ellipsoid((x, y, 0.15), (0.3, 0.26, 0.2), ore if i < 3 else "stone_light", 3, 7)
    b.beam((-1.2, -1.7, 0.05), (-1.0, -1.5, 0.8), 0.05, 0.05, "wood")
    b.box((-0.95, -1.47, 0.82), (0.32, 0.06, 0.05), "steel", rot=(0, 0, -25))
    b.beam((1.0, fy - 0.2, 1.9), (1.0, fy - 0.3, 1.5), 0.02, 0.02, "iron")
    b.box((1.0, fy - 0.3, 1.38), (0.14, 0.14, 0.2), "gold")


def iron_mine(b):
    mine(b, "iron_ore")


def gold_mine(b):
    mine(b, "gold_ore")


def barracks(b):
    hall(b, 5.0, 3.2, wall_h=2.3, ridge=1.4, wall="plank", seam="plank_dark", roof="shingle_dark", roof_dark="shingle",
         gable="plank", windows=(-1.7, 1.7), door_x=0.0, door_w=1.2, door_h=1.9, side_windows=(0.0,), found=0.4,
         found_colour="stone", chimney=(1.9, 0.8), shutter="shutter")
    # banners at the door
    banner(b, -1.1, -1.75, 0.4, 2.2, "banner_blue", 0.55)
    banner(b, 1.1, -1.75, 0.4, 2.2, "banner_blue", 0.55)
    # training yard: dummy, weapon rack, fence
    b.beam((-2.0, -2.5, 0.0), (-2.0, -2.5, 1.5), 0.1, 0.1, "wood")
    b.beam((-2.35, -2.5, 1.2), (-1.65, -2.5, 1.2), 0.08, 0.08, "wood")
    b.ellipsoid((-2.0, -2.5, 1.58), (0.14, 0.14, 0.14), "canvas", 3, 6)
    b.box((-2.0, -2.5, 0.95), (0.4, 0.22, 0.5), "canvas")
    for x in (1.7, 2.4):
        b.box((x, -2.6, 0.55), (0.08, 0.08, 1.1), "wood")
    b.box((2.05, -2.6, 0.95), (0.9, 0.06, 0.06), "wood")
    b.box((2.05, -2.6, 0.45), (0.9, 0.06, 0.06), "wood")
    for i in range(4):
        b.beam((1.8 + i * 0.16, -2.65, 0.45), (1.82 + i * 0.16, -2.65, 1.5), 0.04, 0.03, "steel" if i % 2 else "wood")
    for i in range(2):
        b.prism((2.25 + i * 0.1, -2.55, 0.0), 0.0001 + 0.0, 0.0001, 0.001, 3, "wood") if False else None
    b.prism((0.6, -2.5, 0.0), 0.32, 0.32, 0.06, 10, "wood_dark")
    # shields on the front wall
    for x, c in ((-0.9, "red"), (0.9, "red")):
        b.prism((x, -1.7, 1.5), 0.3, 0.3, 0.05, 10, c, rot=(90, 0, 0))
        b.prism((x, -1.75, 1.5), 0.08, 0.08, 0.04, 6, "iron", rot=(90, 0, 0))
    fence(b, (-2.8, -2.85, 0), (-0.9, -2.85, 0), 0.9, 0.95)
    fence(b, (0.9, -2.85, 0), (2.8, -2.85, 0), 0.9, 0.95)


BUILDINGS = {
    "house_stone": house_stone, "bakery": bakery, "smithy": smithy, "tavern": tavern, "chapel": chapel,
    "storage": storage, "lumber_camp": lumber_camp, "granary": granary, "market": market, "keep": keep,
    "farm": farm, "quarry": quarry, "iron_mine": iron_mine, "gold_mine": gold_mine, "barracks": barracks,
}


def main(names):
    os.makedirs(OUT_DIR, exist_ok=True)
    for name in names or BUILDINGS:
        reset_scene()
        mat = make_material()
        b = Builder(name)
        BUILDINGS[name](b)
        obj = b.finish(mat)
        tris, verts = mesh_stats(obj)
        bb = [Vector(c) for c in obj.bound_box]
        print("STATS %s tris=%d verts=%d size=%.1f x %.1f x %.1f" % (
            name, tris, verts, max(v.x for v in bb) - min(v.x for v in bb), max(v.y for v in bb) - min(v.y for v in bb),
            max(v.z for v in bb) - min(v.z for v in bb)))
        export_glb([obj], os.path.join(OUT_DIR, name + ".glb"))


if __name__ == "__main__":
    argv = sys.argv[sys.argv.index("--") + 1:] if "--" in sys.argv else sys.argv[1:]
    main(argv)
