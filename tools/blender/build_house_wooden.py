"""Wooden house, 2x2 cells (4 x 4 m footprint), front towards Blender -Y (Godot +Z)."""
import os
import sys

sys.path.insert(0, os.path.dirname(__file__))
from aoh_common import *  # noqa: E402,F403

reset_scene()
os.makedirs(OUT_DIR, exist_ok=True)
png = os.path.join(OUT_DIR, "aoh_palette.png")
write_palette_png(png)
mat = make_material(png)
b = Builder("house_wooden")

WALL_X, WALL_Y = 3.3, 3.1          # wall block
FRONT = -WALL_Y / 2                # front face y
Z0, Z1 = 0.3, 2.3                  # wall bottom / top

# stone foundation with a few darker blocks
b.box((0, 0, 0.15), (3.7, 3.5, 0.3), "stone")
for i, x in enumerate((-1.5, -0.5, 0.6, 1.5)):
    b.box((x, -1.77, 0.17), (0.5, 0.06, 0.2), "stone_dark")
    b.box((x + 0.2, 1.77, 0.15), (0.5, 0.06, 0.2), "stone_dark")

# plank walls
b.box((0, 0, (Z0 + Z1) / 2), (WALL_X, WALL_Y, Z1 - Z0), "plank")
for i in range(-3, 4):                       # vertical board seams, front and back
    x = i * 0.46
    for y in (FRONT - 0.012, -FRONT + 0.012):
        b.box((x, y, (Z0 + Z1) / 2), (0.03, 0.03, Z1 - Z0 - 0.05), "plank_dark")
for z in (0.9, 1.6):                         # side boards
    for x in (-1, 1):
        b.box((x * (WALL_X / 2 + 0.01), 0, z), (0.03, WALL_Y - 0.1, 0.04), "plank_dark")

# timber frame: corner posts, sill and wall plate
for sx in (-1, 1):
    for sy in (-1, 1):
        b.box((sx * (WALL_X / 2), sy * (WALL_Y / 2), (Z0 + Z1) / 2 + 0.05), (0.24, 0.24, Z1 - Z0 + 0.1), "wood")
b.box((0, FRONT, Z1 + 0.04), (WALL_X + 0.2, 0.22, 0.2), "wood")
b.box((0, -FRONT, Z1 + 0.04), (WALL_X + 0.2, 0.22, 0.2), "wood")
b.box((-WALL_X / 2, 0, Z1 + 0.04), (0.22, WALL_Y + 0.2, 0.2), "wood")
b.box((WALL_X / 2, 0, Z1 + 0.04), (0.22, WALL_Y + 0.2, 0.2), "wood")
b.box((0, FRONT - 0.01, Z0 + 0.08), (WALL_X, 0.2, 0.14), "wood")
b.box((0, -FRONT + 0.01, Z0 + 0.08), (WALL_X, 0.2, 0.14), "wood")

# front door, frame and step
b.box((0, FRONT - 0.03, Z0 + 0.85), (0.95, 0.08, 1.7), "door")
for x in (-0.55, 0.55):
    b.box((x, FRONT - 0.05, Z0 + 0.9), (0.13, 0.14, 1.8), "wood_dark")
b.box((0, FRONT - 0.05, Z0 + 1.82), (1.25, 0.14, 0.14), "wood_dark")
b.box((0.3, FRONT - 0.09, Z0 + 0.85), (0.07, 0.05, 0.07), "gold")
for i in range(3):
    b.box((0, FRONT - 0.04, Z0 + 0.35 + i * 0.5), (0.8, 0.02, 0.05), "wood")
b.box((0, FRONT - 0.32, 0.33), (1.3, 0.5, 0.1), "stone_light")

# windows (front x2, sides x1 each) with shutters
def window(cx, cy, z, facing):
    # facing: (-1,0)/(1,0) for sides, (0,-1) for front
    if facing[1] != 0:
        b.box((cx, cy + facing[1] * 0.02, z), (0.62, 0.1, 0.62), "wood_dark")
        b.box((cx, cy + facing[1] * 0.05, z), (0.46, 0.08, 0.46), "glass")
        b.box((cx, cy + facing[1] * 0.08, z), (0.04, 0.04, 0.46), "wood_dark")
        b.box((cx, cy + facing[1] * 0.08, z), (0.46, 0.04, 0.04), "wood_dark")
        for s in (-1, 1):
            b.box((cx + s * 0.4, cy + facing[1] * 0.1, z), (0.2, 0.05, 0.58), "shutter")
        b.box((cx, cy + facing[1] * 0.14, z - 0.4), (0.7, 0.18, 0.06), "wood")
    else:
        b.box((cx + facing[0] * 0.02, cy, z), (0.1, 0.62, 0.62), "wood_dark")
        b.box((cx + facing[0] * 0.05, cy, z), (0.08, 0.46, 0.46), "glass")
        b.box((cx + facing[0] * 0.08, cy, z), (0.04, 0.04, 0.46), "wood_dark")
        b.box((cx + facing[0] * 0.08, cy, z), (0.04, 0.46, 0.04), "wood_dark")
        for s in (-1, 1):
            b.box((cx + facing[0] * 0.1, cy + s * 0.4, z), (0.05, 0.2, 0.58), "shutter")

window(-1.05, FRONT - 0.0, 1.55, (0, -1))
window(1.05, FRONT - 0.0, 1.55, (0, -1))
window(WALL_X / 2 + 0.0, 0.0, 1.55, (1, 0))
window(-WALL_X / 2 - 0.0, 0.0, 1.55, (-1, 0))
window(0.0, -FRONT + 0.0, 1.55, (0, 1))

# gable ends (triangles of boards under the roof), ridge along X
RIDGE_Z, EAVE_Z, OVER_Y, OVER_X = 3.5, 2.25, 1.98, 2.0
for sx in (-1, 1):
    x = sx * (WALL_X / 2)
    pts = [(x - 0.1, -WALL_Y / 2 - 0.02, Z1 + 0.14), (x + 0.1, -WALL_Y / 2 - 0.02, Z1 + 0.14), (x + 0.1, 0, RIDGE_Z - 0.12),
           (x - 0.1, 0, RIDGE_Z - 0.12), (x - 0.1, WALL_Y / 2 + 0.02, Z1 + 0.14), (x + 0.1, WALL_Y / 2 + 0.02, Z1 + 0.14)]
    # triangular prism: bottom corners front/back, apex centre
    verts = [(x - 0.1, -WALL_Y / 2, Z1 + 0.14), (x + 0.1, -WALL_Y / 2, Z1 + 0.14),
             (x - 0.1, WALL_Y / 2, Z1 + 0.14), (x + 0.1, WALL_Y / 2, Z1 + 0.14),
             (x - 0.1, 0, RIDGE_Z - 0.1), (x + 0.1, 0, RIDGE_Z - 0.1)]
    faces = [(0, 2, 3, 1), (0, 1, 5, 4), (2, 4, 5, 3), (0, 4, 2), (1, 3, 5)]
    b.solid(verts, faces, "plank")
    for k in (-0.9, -0.45, 0.0, 0.45, 0.9):
        h = (RIDGE_Z - 0.2 - (Z1 + 0.14)) * (1 - abs(k) / (WALL_Y / 2))
        if h > 0.15:
            b.box((x + sx * 0.11, k, Z1 + 0.14 + h / 2), (0.03, 0.03, h), "plank_dark")

# roof: two slabs, shingle courses, ridge beam, rafter ends
for sy in (-1, 1):
    a = (-OVER_X, sy * OVER_Y, EAVE_Z)
    bb = (OVER_X, sy * OVER_Y, EAVE_Z)
    c = (OVER_X, 0, RIDGE_Z)
    d = (-OVER_X, 0, RIDGE_Z)
    b.slab(a, bb, c, d, 0.12, "shingle")
    # shingle courses: darker strips across the slope
    for k in range(1, 6):
        t = k / 6.0
        y = sy * OVER_Y * (1 - t)
        z = EAVE_Z + (RIDGE_Z - EAVE_Z) * t
        b.beam((-OVER_X + 0.02, y, z + 0.075), (OVER_X - 0.02, y, z + 0.075), 0.05, 0.04, "shingle_dark", up=(0, 0, 1))
    for x in (-1.6, -0.8, 0.0, 0.8, 1.6):      # rafter tips under the eave
        b.beam((x, sy * (OVER_Y - 0.02), EAVE_Z - 0.05), (x, sy * (OVER_Y + 0.12), EAVE_Z - 0.18), 0.1, 0.1, "wood")
b.beam((-OVER_X - 0.08, 0, RIDGE_Z + 0.04), (OVER_X + 0.08, 0, RIDGE_Z + 0.04), 0.2, 0.14, "wood_dark")
for sx in (-1, 1):                              # barge boards on the gable edges
    for sy in (-1, 1):
        b.beam((sx * (OVER_X - 0.02), sy * OVER_Y, EAVE_Z - 0.02), (sx * (OVER_X - 0.02), 0, RIDGE_Z + 0.02), 0.1, 0.1, "wood", up=(1, 0, 0))

# chimney on the back slope
b.box((-0.9, 0.75, 3.35), (0.55, 0.55, 1.2), "stone")
b.box((-0.9, 0.75, 4.0), (0.7, 0.7, 0.1), "stone_dark")
b.box((-0.9, 0.75, 4.08), (0.34, 0.34, 0.06), "black")
for i in range(3):
    b.box((-0.9, 0.75 - 0.28, 3.0 + i * 0.35), (0.45, 0.03, 0.04), "stone_dark")


# firewood stack along the right wall (logs lie along Y)
for row, count in enumerate((4, 3, 2)):
    for i in range(count):
        y = -0.55 + i * 0.22 + row * 0.11
        b.prism((1.76, y, 0.12 + row * 0.18), 0.095, 0.095, 0.3, 8, "plank_dark", rot=(0, 90, 0))
        b.prism((1.76, y, 0.12 + row * 0.18), 0.04, 0.04, 0.305, 6, "plank", rot=(0, 90, 0))

obj = b.finish(mat)
tris, verts = mesh_stats(obj)
print("STATS house_wooden tris=%d verts=%d" % (tris, verts))
export_glb([obj], os.path.join(OUT_DIR, "house_wooden.glb"))
