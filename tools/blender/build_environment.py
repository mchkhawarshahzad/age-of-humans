"""Environment assets: ore deposits (stone, iron, gold) and a tree stump, as textured glTF in assets/models_pilot/.
    python tools/blender/build_environment.py [name ...]
Each deposit model is a cluster of faceted rock chunks about 1.7 m wide, standing on the origin; the game
places several of them per deposit cell, scaled and rotated (World3DView._build_deposits)."""
import math
import os
import random
import sys

sys.path.insert(0, os.path.dirname(__file__))
from aoh_common import *  # noqa: E402,F403


def chunk(b, centre, radii, colour, rng, rings=4, segs=7, rough=0.22, squash=1.0, group=None):
    """Faceted rock: an ellipsoid whose vertices are pushed in and out, flat shaded, flattened on the bottom."""
    cx, cy, cz = centre
    rx, ry, rz = radii
    pts = [(cx, cy, cz + rz * (1 + rng.uniform(-rough, rough) * 0.5))]
    for r in range(1, rings):
        phi = math.pi * r / rings
        for s in range(segs):
            th = 2 * math.pi * s / segs + rng.uniform(-0.18, 0.18)
            k = 1 + rng.uniform(-rough, rough)
            z = cz + rz * math.cos(phi) * k * squash
            pts.append((cx + rx * math.sin(phi) * math.cos(th) * k, cy + ry * math.sin(phi) * math.sin(th) * k, z))
    pts.append((cx, cy, cz - rz * 0.6))
    faces = []
    for s in range(segs):
        faces.append((0, 1 + s, 1 + (s + 1) % segs))
    for r in range(rings - 2):
        a = 1 + r * segs
        for s in range(segs):
            j = (s + 1) % segs
            faces.append((a + s, a + segs + s, a + segs + j, a + j))
    last = len(pts) - 1
    a = 1 + (rings - 2) * segs
    for s in range(segs):
        faces.append((last, a + (s + 1) % segs, a + s))
    return b.solid(pts, faces, colour, group)


def shard(b, base, height, width, lean, colour, rng):
    """Angular crystal / ore shard leaning away from the vertical."""
    bx, by, bz = base
    lx, ly = lean
    w = width / 2
    ring = [(bx + w * math.cos(a), by + w * math.sin(a), bz) for a in (0.3, 1.9, 3.6, 5.1)]
    top = (bx + lx, by + ly, bz + height)
    pts = ring + [top]
    faces = [(0, 3, 2, 1), (0, 1, 4), (1, 2, 4), (2, 3, 4), (3, 0, 4)]
    return b.solid(pts, faces, colour)


def deposit(b, kind, seed):
    rng = random.Random(seed * 31 + len(kind))
    host = {"stone": ("stone", "stone_dark", "stone_light"), "iron": ("iron_ore", "stone_dark", "iron_ore"), "gold": ("stone_dark", "gold_ore", "stone")}[kind]
    # base cluster of three to four chunks
    spots = [(0.0, 0.0, 0.0, 0.62, 0.55, 0.48)]
    for i in range(3):
        a = rng.uniform(0, 2 * math.pi) + i * 2.1
        d = rng.uniform(0.45, 0.62)
        spots.append((math.cos(a) * d, math.sin(a) * d, 0.0, rng.uniform(0.33, 0.42), rng.uniform(0.3, 0.4), rng.uniform(0.26, 0.38)))
    for i, (x, y, z, rx, ry, rz) in enumerate(spots):
        chunk(b, (x, y, rz * 0.55), (rx, ry, rz), host[i % 3], rng, rough=0.25)
        if i % 2 == 0:   # layered strata slabs on the larger chunks
            b.box((x, y, rz * 1.35), (rx * 1.1, ry * 1.0, 0.05), host[(i + 1) % 3], rot=(0, 0, rng.uniform(0, 90)))
    ore = {"stone": None, "iron": "iron_ore", "gold": "gold_ore"}[kind]
    if kind == "stone":
        for i in range(3):
            a = rng.uniform(0, 6.28)
            chunk(b, (math.cos(a) * 0.7, math.sin(a) * 0.7, 0.12), (0.18, 0.16, 0.12), "cobble", rng, 3, 6)
        return
    # ore: veins across the big chunk and protruding nuggets / shards
    for i in range(10 if kind == "gold" else 7):
        a = rng.uniform(0, 2 * math.pi)
        r = rng.uniform(0.15, 0.62)
        x, y = math.cos(a) * r, math.sin(a) * r
        if kind == "iron":
            chunk(b, (x, y, 0.45 + rng.uniform(0, 0.25)), (rng.uniform(0.14, 0.22), rng.uniform(0.12, 0.2), rng.uniform(0.1, 0.16)), ore, rng, 3, 6, 0.3)
        else:
            chunk(b, (x, y, 0.45 + rng.uniform(0, 0.3)), (rng.uniform(0.13, 0.2), rng.uniform(0.12, 0.18), rng.uniform(0.11, 0.16)), "gold", rng, 3, 6, 0.3)
    for i in range(3):
        a = rng.uniform(0, 2 * math.pi)
        p0 = (math.cos(a) * 0.15, math.sin(a) * 0.15, 0.62)
        p1 = (math.cos(a) * 0.62, math.sin(a) * 0.62, 0.2 + rng.uniform(0, 0.15))
        b.beam(p0, p1, 0.11, 0.07, ore if kind == "iron" else "gold")
    if kind == "iron":
        for i in range(3):
            a = rng.uniform(0, 2 * math.pi)
            shard(b, (math.cos(a) * 0.5, math.sin(a) * 0.5, 0.18), rng.uniform(0.35, 0.55), 0.18, (rng.uniform(-0.08, 0.08), rng.uniform(-0.08, 0.08)), "iron_ore", rng)
    else:
        for i in range(4):
            a = rng.uniform(0, 2 * math.pi)
            shard(b, (math.cos(a) * 0.45, math.sin(a) * 0.45, 0.2), rng.uniform(0.2, 0.34), 0.1, (rng.uniform(-0.05, 0.05), rng.uniform(-0.05, 0.05)), "gold", rng)


def stump(b):
    rng = random.Random(5)
    b.prism((0, 0, 0), 0.3, 0.25, 0.36, 12, "wood", smooth=True)
    b.prism((0, 0, 0.36), 0.25, 0.25, 0.02, 12, "plank")                  # cut top with a lighter face
    for k in range(5):                                                      # root flare
        a = k * 1.25 + 0.3
        b.beam((math.cos(a) * 0.18, math.sin(a) * 0.18, 0.12), (math.cos(a) * 0.46, math.sin(a) * 0.46, 0.0), 0.12, 0.1, "wood_dark")
    for k in range(3):                                                      # growth rings
        b.prism((0, 0, 0.375), 0.2 - k * 0.06, 0.2 - k * 0.06, 0.006, 12, "plank_dark" if k % 2 == 0 else "plank")
    chunk(b, (0.28, 0.1, 0.04), (0.14, 0.1, 0.05), "grass", rng, 3, 6, 0.25)   # moss


BUILD = {}
for _kind in ("stone", "iron", "gold"):
    for _n in (1, 2, 3):
        BUILD["deposit_%s_%d" % (_kind, _n)] = (lambda k, n: lambda b: deposit(b, k, n))(_kind, _n)
BUILD["stump"] = stump


def main(names):
    os.makedirs(OUT_DIR, exist_ok=True)
    for name in names or BUILD:
        reset_scene()
        mat = make_material()
        b = Builder(name, ao_distance=0.5)
        BUILD[name](b)
        obj = b.finish(mat)
        tris, verts = mesh_stats(obj)
        print("STATS %s tris=%d verts=%d" % (name, tris, verts))
        export_glb([obj], os.path.join(OUT_DIR, name + ".glb"))


if __name__ == "__main__":
    main([a for a in sys.argv[1:] if a in BUILD])
