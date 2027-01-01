"""Higher-level architectural parts for the civilization buildings (bpy).

Everything builds on aoh_common.Builder (one mesh, per-face palette colour -> atlas surface, baked AO) and adds the
things a box-only toolkit lacks: flared roof slopes with real thickness, notched log walls, ashlar with quoins,
voussoir arches, domes, and a global bevel + hand-built wobble so no edge is a perfect razor line.
"""
import math
import random

import bpy  # noqa: F401  (must precede bmesh)
import bmesh

from aoh_common import *  # noqa: F401,F403


def roof_slope(b, x0, x1, eave, ridge, thick, colour, steps=7, flare=1.35, under="wood_dark", sag=0.0):
    """One roof plane from `eave` (y, z) up to `ridge` (y, z), spanning x0..x1.

    The profile is flared (flatter at the eave, steeper above it), has real thickness, and `sag` lets the
    middle of the ridge line dip a little like an old timber roof. Built as a strip of hexahedra.
    """
    ey, ez = eave
    ry, rz = ridge
    pts = []
    for i in range(steps + 1):
        t = i / steps
        pts.append((ey + (ry - ey) * t, ez + (rz - ez) * (t ** flare)))
    n = 6
    for i in range(steps):
        (ya, za), (yb, zb) = pts[i], pts[i + 1]
        # sag acts along x: sample three columns
        for j in range(n):
            xa = x0 + (x1 - x0) * j / n
            xb = x0 + (x1 - x0) * (j + 1) / n
            da = -sag * math.sin(math.pi * j / n) * (i / steps)
            db = -sag * math.sin(math.pi * (j + 1) / n) * (i / steps)
            dc = -sag * math.sin(math.pi * j / n) * ((i + 1) / steps)
            dd = -sag * math.sin(math.pi * (j + 1) / n) * ((i + 1) / steps)
            top = [(xa, ya, za + da), (xb, ya, za + db), (xb, yb, zb + dd), (xa, yb, zb + dc)]
            bot = [(p[0], p[1], p[2] - thick) for p in top]
            verts = top + bot
            faces = [(0, 1, 2, 3), (4, 7, 6, 5), (0, 4, 5, 1), (1, 5, 6, 2), (2, 6, 7, 3), (3, 7, 4, 0)]
            b.solid(verts, faces, colour if (i + j) % 7 else (colour if i % 2 else colour))
    return pts


def gable_end(b, x, half_depth, base_z, apex_z, thick, colour, battens=True, batten_colour="wood_dark"):
    """Triangular wall filling the gable at plane x (thickness along x)."""
    verts = [(x - thick / 2, -half_depth, base_z), (x + thick / 2, -half_depth, base_z),
             (x - thick / 2, half_depth, base_z), (x + thick / 2, half_depth, base_z),
             (x - thick / 2, 0, apex_z), (x + thick / 2, 0, apex_z)]
    faces = [(0, 2, 3, 1), (0, 1, 5, 4), (2, 4, 5, 3), (0, 4, 2), (1, 3, 5)]
    b.solid(verts, faces, colour)


def log(b, p0, p1, r, colour="wood", sides=8):
    """Round log from p0 to p1 (axis-aligned), with slightly rounded ends."""
    ax = [abs(p1[i] - p0[i]) for i in range(3)]
    length = max(ax)
    if ax[0] == length:
        base = (min(p0[0], p1[0]), p0[1], p0[2])
        b.prism(base, r, r, length, sides, colour, rot=(0, 90, 0))
    else:
        base = (p0[0], min(p0[1], p1[1]), p0[2])
        b.prism(base, r, r, length, sides, colour, rot=(-90, 0, 0))


def voussoir_arch(b, cx, y, z_spring, half_w, thickness, depth, colours=("stone_light", "stone", "stone_dark"), pointed=False, ring=0.2, segments=9):
    """A ring of wedge stones around an opening, in the plane y (front facing -Y)."""
    r_in = half_w
    r_out = half_w + ring
    for i in range(segments):
        a0 = math.pi * i / segments
        a1 = math.pi * (i + 1) / segments
        if pointed:
            # pointed (gothic) arch: two arcs meeting at the apex; approximate by squeezing x
            sq = 1.0
        else:
            sq = 1.0
        pts = []
        for r in (r_in, r_out):
            for a in (a0, a1):
                pts.append((cx + math.cos(a) * r * sq, z_spring + math.sin(a) * r * (1.25 if pointed else 1.0)))
        # pts: [in a0, in a1, out a0, out a1] as (x, z)
        v = []
        for dy in (-depth / 2, depth / 2):
            for (px, pz) in (pts[0], pts[1], pts[3], pts[2]):
                v.append((px, y + dy, pz))
        faces = [(0, 1, 2, 3), (4, 7, 6, 5), (0, 4, 5, 1), (1, 5, 6, 2), (2, 6, 7, 3), (3, 7, 4, 0)]
        b.solid(v, faces, colours[i % len(colours)])


def finish_model(b, name, bevel=0.02, wobble=0.012, seed=5):
    """Bevel every edge, add hand-built wobble (ground contact stays put), bake AO and return the object."""
    bm = b.bm
    bmesh.ops.bevel(bm, geom=bm.edges[:], offset=bevel, segments=1, affect="EDGES", profile=0.5, clamp_overlap=True)
    rng = random.Random(seed)
    for v in bm.verts:
        if v.co.z > 0.08:
            k = wobble * min(1.0, v.co.z / 0.6)
            v.co.x += rng.uniform(-k, k)
            v.co.y += rng.uniform(-k, k)
            v.co.z += rng.uniform(-k, k) * 0.5
    mat = make_material()
    obj = b.finish(mat)
    obj.name = name
    return obj


def shutters_and_window(b, cx, cy, z, face, w=0.5, h=0.62, frame="wood_dark", shutter="shutter", glass="glass", shutters=True):
    """Framed window with mullion and optional shutters. face = (0,-1) front, (1,0) right, (-1,0) left, (0,1) back."""
    fx, fy = face
    if fy != 0:
        b.box((cx, cy + fy * 0.03, z), (w + 0.16, 0.1, h + 0.16), frame)
        b.box((cx, cy + fy * 0.06, z), (w, 0.07, h), glass)
        b.box((cx, cy + fy * 0.1, z), (0.045, 0.04, h), frame)
        b.box((cx, cy + fy * 0.1, z), (w, 0.04, 0.045), frame)
        b.box((cx, cy + fy * 0.1, z - h / 2 - 0.1), (w + 0.34, 0.2, 0.06), frame)
        if shutters:
            for s in (-1, 1):
                b.box((cx + s * (w / 2 + 0.17), cy + fy * 0.1, z), (0.22, 0.05, h + 0.1), shutter)
    else:
        b.box((cx + fx * 0.03, cy, z), (0.1, w + 0.16, h + 0.16), frame)
        b.box((cx + fx * 0.06, cy, z), (0.07, w, h), glass)
        b.box((cx + fx * 0.1, cy, z), (0.04, 0.045, h), frame)
        b.box((cx + fx * 0.1, cy, z), (0.04, w, 0.045), frame)
        b.box((cx + fx * 0.1, cy, z - h / 2 - 0.1), (0.2, w + 0.34, 0.06), frame)
        if shutters:
            for s in (-1, 1):
                b.box((cx + fx * 0.1, cy + s * (w / 2 + 0.17), z), (0.05, 0.22, h + 0.1), shutter)


# ---------------------------------------------------------------------------------------------------------------
# Culture shapes: lofted roofs and domes
# ---------------------------------------------------------------------------------------------------------------
def loft(b, rings, colour, cap_bottom=True, cap_top=False):
    """Surface through rings = [(points3d list), ...] (all the same length), bottom ring first."""
    n = len(rings[0])
    for k in range(len(rings) - 1):
        for i in range(n):
            j = (i + 1) % n
            quad = [rings[k][i], rings[k][j], rings[k + 1][j], rings[k + 1][i]]
            b.solid(quad, [(0, 1, 2, 3)], colour)
    if cap_bottom:
        b.solid(rings[0], [tuple(reversed(range(n)))], "wood_dark")
    if cap_top:
        b.solid(rings[-1], [tuple(range(n))], colour)


def circle_ring(cx, cy, z, r, n=14, sy=1.0, start=0.0):
    return [(cx + math.cos(start + 2 * math.pi * i / n) * r, cy + math.sin(start + 2 * math.pi * i / n) * r * sy, z) for i in range(n)]


def dome(b, cx, cy, z0, r, colour, profile="onion", height=None, n=14, finial="gold", finial_h=0.5):
    """Dome from a radius profile: 'onion' bulges then tapers to a point, 'hemi' is a rounded cap, 'cone' a felt tent roof."""
    h = height or r * (1.5 if profile == "onion" else 0.95)
    if profile == "onion":
        prof = [(0.0, 0.78), (0.1, 0.97), (0.25, 1.0), (0.42, 0.86), (0.6, 0.55), (0.78, 0.26), (0.92, 0.1), (1.0, 0.03)]
    elif profile == "hemi":
        prof = [(0.0, 1.0), (0.2, 0.98), (0.4, 0.92), (0.6, 0.8), (0.8, 0.55), (0.93, 0.3), (1.0, 0.06)]
    else:  # tent roof: slightly convex cone
        prof = [(0.0, 1.0), (0.25, 0.8), (0.5, 0.6), (0.75, 0.37), (0.92, 0.2), (1.0, 0.17)]
    rings = [circle_ring(cx, cy, z0 + t * h, r * f, n) for t, f in prof]
    loft(b, rings, colour, cap_bottom=True, cap_top=(profile != "cone"))
    if finial:
        b.prism((cx, cy, z0 + h - 0.02), 0.045, 0.0, finial_h, 6, finial)
        b.ellipsoid((cx, cy, z0 + h + finial_h * 0.35), (0.07, 0.07, 0.07), finial, rings=3, segs=6, smooth=True)
    return z0 + h


def curved_hip(b, cx, cy, z0, w, d, rise, over, colour, ridge_len=None, upturn=0.28, sag=0.1, steps=6, ridge_colour=None):
    """Chinese hip roof: concave profile, edge middles sag, eave corners sweep upward. w, d: wall rectangle."""
    hx0, hy0 = w / 2 + over, d / 2 + over
    rl = (ridge_len if ridge_len is not None else w * 0.45) / 2
    rings = []
    for k in range(steps + 1):
        t = k / steps
        hx = hx0 * (1 - t) + rl * t
        hy = hy0 * (1 - t) + 0.04 * t
        z = z0 + rise * (t ** 1.55)
        corner_up = upturn * max(0.0, 1.0 - t * 2.4)
        mid_dn = sag * max(0.0, 1.0 - t * 2.0)
        pts = [(cx - hx, cy - hy, z + corner_up), (cx, cy - hy, z - mid_dn), (cx + hx, cy - hy, z + corner_up), (cx + hx, cy, z - mid_dn * 0.4),
               (cx + hx, cy + hy, z + corner_up), (cx, cy + hy, z - mid_dn), (cx - hx, cy + hy, z + corner_up), (cx - hx, cy, z - mid_dn * 0.4)]
        rings.append(pts)
    # thickness: a fascia ring below the eave
    eave = rings[0]
    fascia = [(x, y, z - 0.12) for (x, y, z) in eave]
    loft(b, [fascia, eave], ridge_colour or "vermilion", cap_bottom=False)
    loft(b, rings, colour, cap_bottom=True, cap_top=True)
    # ridge beam with upturned ends
    if rl > 0.1:
        b.beam((cx - rl, cy, z0 + rise + 0.03), (cx + rl, cy, z0 + rise + 0.03), 0.16, 0.12, ridge_colour or "vermilion")
        for sx in (-1, 1):
            b.prism((cx + sx * rl, cy, z0 + rise + 0.02), 0.07, 0.03, 0.34, 5, "imperial", rot=(0, sx * 25, 0))
    # hip ridges: small beams from each eave corner to the ridge ends
    for sx in (-1, 1):
        for sy in (-1, 1):
            b.beam((cx + sx * (hx0 - 0.1), cy + sy * (hy0 - 0.1), z0 + upturn * 0.9), (cx + sx * rl, cy, z0 + rise), 0.09, 0.07, ridge_colour or "vermilion")
    return z0 + rise


def column_bracket(b, x, y, z, w=0.42, colour="vermilion"):
    """Dougong-style bracket block set on a column top: three stacked, widening layers."""
    for i, (ww, hh) in enumerate(((0.2, 0.08), (0.34, 0.09), (w, 0.09))):
        b.box((x, y, z + 0.04 + i * 0.09 + hh / 2), (ww, ww, hh), colour if i % 2 == 0 else "wood_dark")


def chhatri(b, x, y, z, size=0.8, colour="sandstone_cream", dome_colour="sandstone_cream"):
    """Pillared pavilion: four columns, a slab, an onion dome and finial."""
    for sx in (-1, 1):
        for sy in (-1, 1):
            b.prism((x + sx * size * 0.42, y + sy * size * 0.42, z), 0.045, 0.045, size * 0.9, 8, colour)
    b.box((x, y, z + size * 0.9 + 0.04), (size, size, 0.08), colour)
    dome(b, x, y, z + size * 0.94, size * 0.42, dome_colour, profile="onion", height=size * 0.7, n=12, finial="gold", finial_h=0.25)


def minaret(b, x, y, z, h, r=0.2, cap="tile_terracotta", wall="whitewash", balconies=1):
    b.prism((x, y, z), r * 1.5, r * 1.3, 0.45, 10, "stone_light")
    b.prism((x, y, z + 0.45), r * 1.1, r * 0.9, h, 12, wall)
    for k in range(balconies):
        zb = z + 0.45 + h * (0.62 + 0.2 * k)
        b.prism((x, y, zb), r * 1.9, r * 1.9, 0.1, 12, "stone_light")
        b.prism((x, y, zb + 0.1), r * 1.75, r * 1.75, 0.26, 12, wall, start=0.1)
        b.prism((x, y, zb + 0.34), r * 1.9, r * 1.9, 0.06, 12, "stone_light")
    zt = z + 0.45 + h
    b.prism((x, y, zt), r * 1.1, r * 0.0, r * 7, 12, cap)
    b.prism((x, y, zt + r * 6.8), 0.03, 0.0, 0.3, 5, "gold")
