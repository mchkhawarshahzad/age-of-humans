"""Reusable building parts for the Age of Humans generators (halls, roofs, windows, props).

All functions draw into an `aoh_common.Builder`. Coordinates are Blender metres, the footprint is
centred on the origin and the front faces -Y (Godot +Z).
"""
import math

from aoh_common import Vector


def window(b, cx, cy, z, facing, trim="wood_dark", shutter="shutter", w=0.62, boxed=True):
    """Window on a wall face. facing = (0,-1) front, (0,1) back, (1,0) right, (-1,0) left."""
    fx, fy = facing
    if fy != 0:
        b.box((cx, cy + fy * 0.02, z), (w, 0.1, w), trim)
        b.box((cx, cy + fy * 0.05, z), (w - 0.16, 0.08, w - 0.16), "glass")
        b.box((cx, cy + fy * 0.08, z), (0.04, 0.04, w - 0.16), trim)
        b.box((cx, cy + fy * 0.08, z), (w - 0.16, 0.04, 0.04), trim)
        if shutter:
            for s in (-1, 1):
                b.box((cx + s * (w / 2 + 0.1), cy + fy * 0.1, z), (0.2, 0.05, w - 0.04), shutter)
        if boxed:
            b.box((cx, cy + fy * 0.14, z - w / 2 - 0.08), (w + 0.1, 0.18, 0.06), "wood")
    else:
        b.box((cx + fx * 0.02, cy, z), (0.1, w, w), trim)
        b.box((cx + fx * 0.05, cy, z), (0.08, w - 0.16, w - 0.16), "glass")
        b.box((cx + fx * 0.08, cy, z), (0.04, 0.04, w - 0.16), trim)
        b.box((cx + fx * 0.08, cy, z), (0.04, w - 0.16, 0.04), trim)
        if shutter:
            for s in (-1, 1):
                b.box((cx + fx * 0.1, cy + s * (w / 2 + 0.1), z), (0.05, 0.2, w - 0.04), shutter)


def door(b, cx, fy, z0, w=0.95, h=1.7, colour="door", frame="wood_dark", step=True, ring=True):
    b.box((cx, fy - 0.03, z0 + h / 2), (w, 0.08, h), colour)
    for s in (-1, 1):
        b.box((cx + s * (w / 2 + 0.08), fy - 0.05, z0 + h / 2 + 0.05), (0.13, 0.14, h + 0.1), frame)
    b.box((cx, fy - 0.05, z0 + h + 0.08), (w + 0.35, 0.14, 0.14), frame)
    for i in range(3):
        b.box((cx, fy - 0.04, z0 + 0.35 + i * (h / 3.4)), (w - 0.15, 0.02, 0.05), "wood")
    if ring:
        b.box((cx + w * 0.32, fy - 0.09, z0 + h / 2), (0.07, 0.05, 0.07), "gold")
    if step:
        b.box((cx, fy - 0.32, z0 + 0.03), (w + 0.4, 0.5, 0.1), "stone_light")


def gable_roof(b, w, d, eave_z, ridge_z, over=0.35, roof="shingle", dark="shingle_dark", courses=5, along_x=True, rafters=True):
    """Two-slope roof over a w x d plan, ridge along X (or Y when along_x is False)."""
    if not along_x:
        # build along X then swap by building with w/d exchanged and rotating the coordinates
        return _gable_roof_y(b, w, d, eave_z, ridge_z, over, roof, dark, courses, rafters)
    ox, oy = w / 2 + over, d / 2 + over
    for sy in (-1, 1):
        b.slab((-ox, sy * oy, eave_z), (ox, sy * oy, eave_z), (ox, 0, ridge_z), (-ox, 0, ridge_z), 0.12, roof)
        for k in range(1, courses + 1):
            t = k / (courses + 1.0)
            y = sy * oy * (1 - t)
            z = eave_z + (ridge_z - eave_z) * t
            b.beam((-ox + 0.02, y, z + 0.075), (ox - 0.02, y, z + 0.075), 0.05, 0.04, dark)
        if rafters:
            n = max(3, int(w / 0.8))
            for i in range(n + 1):
                x = -w / 2 + w * i / n
                b.beam((x, sy * (oy - 0.02), eave_z - 0.05), (x, sy * (oy + 0.1), eave_z - 0.16), 0.1, 0.1, "wood")
    b.beam((-ox - 0.08, 0, ridge_z + 0.04), (ox + 0.08, 0, ridge_z + 0.04), 0.2, 0.14, "wood_dark")
    for sx in (-1, 1):
        for sy in (-1, 1):
            b.beam((sx * (ox - 0.02), sy * oy, eave_z - 0.02), (sx * (ox - 0.02), 0, ridge_z + 0.02), 0.1, 0.1, "wood", up=(1, 0, 0))


def _gable_roof_y(b, w, d, eave_z, ridge_z, over, roof, dark, courses, rafters):
    ox, oy = w / 2 + over, d / 2 + over
    for sx in (-1, 1):
        b.slab((sx * ox, -oy, eave_z), (sx * ox, oy, eave_z), (0, oy, ridge_z), (0, -oy, ridge_z), 0.12, roof)
        for k in range(1, courses + 1):
            t = k / (courses + 1.0)
            x = sx * ox * (1 - t)
            z = eave_z + (ridge_z - eave_z) * t
            b.beam((x, -oy + 0.02, z + 0.075), (x, oy - 0.02, z + 0.075), 0.04, 0.05, dark)
    b.beam((0, -oy - 0.08, ridge_z + 0.04), (0, oy + 0.08, ridge_z + 0.04), 0.14, 0.2, "wood_dark")


def gable_fill(b, w, d, z1, ridge_z, colour="plank", seams="plank_dark"):
    """Triangular gable walls at both X ends (ridge along X)."""
    for sx in (-1, 1):
        x = sx * (w / 2)
        verts = [(x - 0.1, -d / 2, z1 + 0.14), (x + 0.1, -d / 2, z1 + 0.14), (x - 0.1, d / 2, z1 + 0.14), (x + 0.1, d / 2, z1 + 0.14),
                 (x - 0.1, 0, ridge_z - 0.1), (x + 0.1, 0, ridge_z - 0.1)]
        faces = [(0, 2, 3, 1), (0, 1, 5, 4), (2, 4, 5, 3), (0, 4, 2), (1, 3, 5)]
        b.solid(verts, faces, colour)
        if seams:
            for k in (-0.9, -0.45, 0.0, 0.45, 0.9):
                h = (ridge_z - 0.2 - (z1 + 0.14)) * (1 - abs(k) / (d / 2))
                if h > 0.15:
                    b.box((x + sx * 0.11, k, z1 + 0.14 + h / 2), (0.03, 0.03, h), seams)


def hall(b, w, d, wall_h=2.0, ridge=1.15, over=0.35, wall="plank", seam="plank_dark", roof="shingle", roof_dark="shingle_dark",
         frame="wood", door_x=0.0, door_w=0.95, door_h=1.7, windows=(), side_windows=(0.0,), back_windows=(), found=0.3,
         found_colour="stone", chimney=None, shutter="shutter", with_door=True, seam_step=0.46, gable="plank", hollow=False):
    """A gabled hall: foundation, walls, timber frame, door, windows, roof. Returns key heights."""
    z0, z1 = found, found + wall_h
    front = -d / 2
    b.box((0, 0, found / 2), (w + 0.4, d + 0.4, found), found_colour)
    if hollow:
        t = 0.16
        zc = (z0 + z1) / 2
        b.box((0, -d / 2 + t / 2, zc), (w, t, wall_h), wall)
        b.box((0, d / 2 - t / 2, zc), (w, t, wall_h), wall)
        b.box((-w / 2 + t / 2, 0, zc), (t, d - 2 * t, wall_h), wall)
        b.box((w / 2 - t / 2, 0, zc), (t, d - 2 * t, wall_h), wall)
        b.box((0, 0, z0 + 0.02), (w - 2 * t, d - 2 * t, 0.05), "plank")
    else:
        b.box((0, 0, (z0 + z1) / 2), (w, d, wall_h), wall)
    if seam and seam_step:
        n = int(w / seam_step / 2)
        for i in range(-n, n + 1):
            for y in (front - 0.012, -front + 0.012):
                b.box((i * seam_step, y, (z0 + z1) / 2), (0.03, 0.03, wall_h - 0.05), seam)
    for sx in (-1, 1):
        for sy in (-1, 1):
            b.box((sx * w / 2, sy * d / 2, (z0 + z1) / 2 + 0.05), (0.24, 0.24, wall_h + 0.1), frame)
    b.box((0, front, z1 + 0.04), (w + 0.2, 0.22, 0.2), frame)
    b.box((0, -front, z1 + 0.04), (w + 0.2, 0.22, 0.2), frame)
    b.box((-w / 2, 0, z1 + 0.04), (0.22, d + 0.2, 0.2), frame)
    b.box((w / 2, 0, z1 + 0.04), (0.22, d + 0.2, 0.2), frame)
    b.box((0, front - 0.01, z0 + 0.08), (w, 0.2, 0.14), frame)
    b.box((0, -front + 0.01, z0 + 0.08), (w, 0.2, 0.14), frame)
    if with_door:
        door(b, door_x, front, z0, door_w, door_h)
    for x in windows:
        window(b, x, front, z0 + wall_h * 0.62, (0, -1), shutter=shutter)
    for y in side_windows:
        window(b, w / 2, y, z0 + wall_h * 0.62, (1, 0), shutter=shutter)
        window(b, -w / 2, y, z0 + wall_h * 0.62, (-1, 0), shutter=shutter)
    for x in back_windows:
        window(b, x, -front, z0 + wall_h * 0.62, (0, 1), shutter=shutter)
    eave, ridge_z = z1 - 0.05, z1 + ridge
    gable_fill(b, w, d, z1, ridge_z, gable, seam)
    gable_roof(b, w, d, eave, ridge_z, over, roof, roof_dark)
    if chimney is not None:
        cx, cy = chimney
        height = ridge_z - z1 + 0.9
        b.box((cx, cy, z1 + height / 2 - 0.05), (0.55, 0.55, height), "stone")
        b.box((cx, cy, z1 + height - 0.05), (0.7, 0.7, 0.1), "stone_dark")
        b.box((cx, cy, z1 + height + 0.03), (0.34, 0.34, 0.06), "black")
    return {"z1": z1, "ridge": ridge_z, "front": front, "eave": eave}


# ------------------------------------------------------------------ props
def crate(b, x, y, z, s=0.5, colour="plank", rot=0.0):
    b.box((x, y, z + s / 2), (s, s, s), colour, rot=(0, 0, rot))
    b.box((x, y, z + s / 2), (s + 0.02, s * 0.12, s + 0.02), "wood_dark", rot=(0, 0, rot))
    b.box((x, y, z + s / 2), (s * 0.12, s + 0.02, s + 0.02), "wood_dark", rot=(0, 0, rot))


def barrel(b, x, y, z, r=0.26, h=0.7, colour="plank_dark"):
    b.prism((x, y, z), r * 0.9, r, h * 0.5, 10, colour, smooth=True)
    b.prism((x, y, z + h * 0.5), r, r * 0.9, h * 0.5, 10, colour, smooth=True)
    for k in (0.15, 0.5, 0.85):
        b.prism((x, y, z + h * k - 0.02), r * 1.02, r * 1.02, 0.04, 10, "iron", smooth=False)


def sack(b, x, y, z, colour="canvas", s=1.0):
    b.ellipsoid((x, y, z + 0.17 * s), (0.2 * s, 0.15 * s, 0.17 * s), colour, 3, 8, smooth=True)
    b.ellipsoid((x, y, z + 0.34 * s), (0.08 * s, 0.07 * s, 0.05 * s), colour, 2, 6, smooth=True)


def log_pile(b, x, y, z, rows=(5, 4, 3), length=1.4, along="x", r=0.11):
    for row, count in enumerate(rows):
        for i in range(count):
            off = (i - (count - 1) / 2) * r * 2.05
            zz = z + r + row * r * 1.8
            if along == "x":
                b.prism((x - length / 2, y + off, zz), r, r, length, 8, "plank_dark", rot=(0, 90, 0))
                b.prism((x - length / 2 - 0.001, y + off, zz), r * 0.55, r * 0.55, length + 0.01, 6, "plank", rot=(0, 90, 0))
            else:
                b.prism((x + off, y - length / 2, zz), r, r, length, 8, "plank_dark", rot=(-90, 0, 0))
                b.prism((x + off, y - length / 2 - 0.001, zz), r * 0.55, r * 0.55, length + 0.01, 6, "plank", rot=(-90, 0, 0))


def fence(b, p0, p1, h=0.9, post_every=1.0, colour="wood"):
    p0, p1 = Vector(p0), Vector(p1)
    length = (p1 - p0).length
    n = max(1, int(length / post_every))
    for i in range(n + 1):
        p = p0 + (p1 - p0) * (i / n)
        b.box((p.x, p.y, h / 2), (0.1, 0.1, h), colour)
    for z in (h * 0.4, h * 0.8):
        b.beam((p0.x, p0.y, z), (p1.x, p1.y, z), 0.06, 0.08, "plank_dark")


def banner(b, x, y, z, h=1.6, colour="cloth_red" if False else "red", w=0.5, facing="front"):
    b.beam((x, y, z), (x, y, z + h), 0.07, 0.07, "wood_dark")
    if facing == "front":
        b.box((x + w / 2 + 0.04, y, z + h - 0.45), (w, 0.03, 0.8), colour)
        b.box((x + w / 2 + 0.04, y - 0.02, z + h - 0.45), (w * 0.4, 0.02, 0.3), "gold")
    else:
        b.box((x, y + w / 2 + 0.04, z + h - 0.45), (0.03, w, 0.8), colour)


def cone_roof(b, cx, cy, z, r, h, colour="roof_red", sides=10):
    b.prism((cx, cy, z), r, 0.0, h, sides, colour)


def crenellations(b, w, d, z, h=0.45, colour="stone", step=0.9):
    """Merlons around a rectangular parapet of size w x d centred on the origin."""
    n = int(w / step)
    for i in range(n):
        x = -w / 2 + step * (i + 0.5) + (w - n * step) / 2
        if i % 2 == 0:
            for y in (-d / 2, d / 2):
                b.box((x, y, z + h / 2), (step * 0.7, 0.35, h), colour)
    m = int(d / step)
    for i in range(m):
        y = -d / 2 + step * (i + 0.5) + (d - m * step) / 2
        if i % 2 == 0:
            for x in (-w / 2, w / 2):
                b.box((x, y, z + h / 2), (0.35, step * 0.7, h), colour)
