"""Stone-and-timber watchtower, 2x2 cells (4 x 4 m footprint), front towards Blender -Y (Godot +Z)."""
import os
import sys

sys.path.insert(0, os.path.dirname(__file__))
from aoh_common import *  # noqa: E402,F403

reset_scene()
os.makedirs(OUT_DIR, exist_ok=True)
png = os.path.join(OUT_DIR, "aoh_palette.png")
write_palette_png(png)
mat = make_material(png)
b = Builder("watchtower")

BASE_H = 3.0            # stone shaft height
S0, S1 = 3.2, 2.7       # shaft width at the bottom / top
PLAT_Z = BASE_H
PARAPET_TOP = PLAT_Z + 0.95
POST_TOP = PLAT_Z + 1.65
ROOF_BASE = POST_TOP
ROOF_TOP = ROOF_BASE + 1.0


def half(z):  # half width of the shaft at height z
    return (S0 + (S1 - S0) * (z / BASE_H)) / 2


# footing and shaft
b.box((0, 0, 0.1), (3.6, 3.6, 0.2), "stone_dark")
b.frustum(0.2, BASE_H, (S0, S0), (S1, S1), "stone")
# darker courses
for z in (0.7, 1.3, 1.9, 2.5):
    w = half(z) * 2 + 0.05
    b.frustum(z - 0.03, z + 0.03, (w, w), (w, w), "stone_dark")
# corner quoins
for sx in (-1, 1):
    for sy in (-1, 1):
        for z in (0.5, 1.1, 1.7, 2.3, 2.8):
            h = half(z)
            b.box((sx * h, sy * h, z), (0.3, 0.3, 0.28), "stone_light")

# arched door (front = -Y)
fy = -half(0.8) - 0.02
b.box((0, fy, 0.8), (0.95, 0.1, 1.2), "door")
b.prism((0, fy, 1.4), 0.47, 0.47, 0.1, 10, "door", rot=(90, 0, 0), scale=(1.0, 1.0))
for x in (-0.55, 0.55):
    b.box((x, fy - 0.03, 0.8), (0.14, 0.16, 1.35), "stone_light")
b.box((0, fy - 0.03, 1.95), (1.3, 0.16, 0.16), "stone_light")
b.box((0, fy - 0.35, 0.23), (1.5, 0.6, 0.06), "stone_light")
for z in (0.45, 0.85, 1.25):
    b.box((0, fy - 0.03, z), (0.9, 0.02, 0.05), "wood_dark")
b.box((0.3, fy - 0.07, 0.8), (0.07, 0.05, 0.07), "iron")

# arrow slits on all four faces
for z in (2.1,):
    h = half(z) + 0.02
    for off in (-0.6, 0.0, 0.6):
        b.box((off, -h, z), (0.12, 0.08, 0.6), "black")
        b.box((off, h, z), (0.12, 0.08, 0.6), "black")
    for off in (-0.35, 0.35):
        b.box((-h, off, z), (0.08, 0.12, 0.6), "black")
        b.box((h, off, z), (0.08, 0.12, 0.6), "black")

# overhanging timber platform with corbels
b.box((0, 0, PLAT_Z + 0.07), (3.7, 3.7, 0.14), "wood")
for sx in (-1, 1):
    b.box((sx * 1.7, 0, PLAT_Z - 0.1), (0.2, 3.6, 0.2), "wood_dark")
    b.box((0, sx * 1.7, PLAT_Z - 0.1), (3.6, 0.2, 0.2), "wood_dark")
for sx in (-1, 1):
    for sy in (-1, 1):
        b.beam((sx * half(PLAT_Z - 0.6), sy * half(PLAT_Z - 0.6), PLAT_Z - 0.7), (sx * 1.75, sy * 1.75, PLAT_Z - 0.1), 0.18, 0.18, "wood_dark")

# gallery: corner posts, parapet planks, top rail
for sx in (-1, 1):
    for sy in (-1, 1):
        b.box((sx * 1.72, sy * 1.72, (PLAT_Z + POST_TOP) / 2 + 0.07), (0.24, 0.24, POST_TOP - PLAT_Z), "wood")
for s in (-1, 1):
    b.box((0, s * 1.72, PLAT_Z + 0.5), (3.2, 0.1, 0.72), "plank")
    b.box((s * 1.72, 0, PLAT_Z + 0.5), (0.1, 3.2, 0.72), "plank")
    b.box((0, s * 1.72, PARAPET_TOP), (3.5, 0.16, 0.1), "wood_dark")
    b.box((s * 1.72, 0, PARAPET_TOP), (0.16, 3.5, 0.1), "wood_dark")
    for i in range(-3, 4):
        b.box((i * 0.44, s * 1.775, PLAT_Z + 0.5), (0.03, 0.03, 0.7), "plank_dark")
        b.box((s * 1.775, i * 0.44, PLAT_Z + 0.5), (0.03, 0.03, 0.7), "plank_dark")
# diagonal bracing on posts and shields on the front parapet
for sx in (-1, 1):
    b.beam((sx * 1.72, -1.72, PARAPET_TOP + 0.05), (sx * 1.15, -1.72, POST_TOP - 0.05), 0.1, 0.07, "wood_dark")
for i, (x, c) in enumerate(((-1.0, "red"), (0.0, "cream"), (1.0, "red"))):
    b.prism((x, -1.8, PLAT_Z + 0.5), 0.3, 0.3, 0.06, 10, c, rot=(90, 0, 0))
    b.prism((x, -1.84, PLAT_Z + 0.5), 0.08, 0.08, 0.04, 6, "iron", rot=(90, 0, 0))

# pyramid roof on a plate, rafters, cap and flag
b.box((0, 0, POST_TOP + 0.08), (3.9, 3.9, 0.16), "wood")
b.pyramid(POST_TOP + 0.16, ROOF_TOP + 0.3, (4.2, 4.2), "roof_red")
for k in range(1, 5):
    t = k / 5.0
    w = 4.2 * (1 - t) + 0.12
    z = POST_TOP + 0.16 + (ROOF_TOP + 0.3 - POST_TOP - 0.16) * t
    b.frustum(z - 0.025, z + 0.025, (w, w), (w - 0.04, w - 0.04), "roof_red_dark")
b.prism((0, 0, ROOF_TOP + 0.25), 0.09, 0.05, 0.15, 6, "gold")
b.beam((0, 0, ROOF_TOP + 0.3), (0, 0, ROOF_TOP + 1.3), 0.06, 0.06, "wood_dark")
b.solid([(0.0, 0.0, ROOF_TOP + 1.25), (0.0, 0.0, ROOF_TOP + 0.85), (0.0, 0.7, ROOF_TOP + 1.05),
         (0.03, 0.0, ROOF_TOP + 1.25), (0.03, 0.0, ROOF_TOP + 0.85), (0.03, 0.7, ROOF_TOP + 1.05)],
        [(0, 1, 2), (3, 5, 4), (0, 3, 4, 1), (1, 4, 5, 2), (2, 5, 3, 0)], "flag")

# ladder on the right side up to the platform
for y in (-0.3, 0.3):
    b.beam((half(0.3) + 0.12, y, 0.1), (half(PLAT_Z) + 0.2, y, PLAT_Z + 0.2), 0.08, 0.06, "wood", up=(0, 1, 0))
for i in range(1, 9):
    t = i / 9.0
    x = half(0.3) + 0.12 + (half(PLAT_Z) + 0.2 - half(0.3) - 0.12) * t
    b.box((x, 0, 0.1 + (PLAT_Z + 0.1) * t), (0.05, 0.64, 0.05), "wood_dark")

obj = b.finish(mat)
tris, verts = mesh_stats(obj)
print("STATS watchtower tris=%d verts=%d" % (tris, verts))
export_glb([obj], os.path.join(OUT_DIR, "watchtower.glb"))
