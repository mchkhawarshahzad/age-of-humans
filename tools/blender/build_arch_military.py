"""Civilization watchtowers (2x2 cells) and barracks (3x3 cells): authored models, three tiers each.

    python3 tools/blender/build_arch_military.py [skarhold|valmont|sahrabad]

Tier 0 = stages 0-1, 1 = stages 2-3, 2 = stage 4 (see Models3D.authored_civ_model). Front faces Blender -Y.
"""
import math
import os
import sys

sys.path.insert(0, os.path.dirname(__file__))
from aoh_arch import *  # noqa: E402,F403

OUT = os.path.join(OUT_DIR, "arch")

# per civilization: wall surface, roof surface, trim, banner
STYLE = {
    "skarhold": dict(wall="wood", wall2="wood_dark", roof="shingle", trim="wood_dark", flag="red", base="stone_dark"),
    "valmont": dict(wall="stone", wall2="stone_light", roof="slate", trim="stone_dark", flag="banner_blue", base="stone_dark"),
    "sahrabad": dict(wall="plaster", wall2="cream", roof="roof_red", trim="wood_dark", flag="cloth_green", base="stone_light"),
}


def tower(civ, tier):
    st = STYLE[civ]
    b = Builder("tower_%s_%d" % (civ, tier), seed=71 + tier)
    R = 1.35 + 0.08 * tier
    H = (4.6, 5.6, 6.6)[tier]
    sides = 12 if civ != "skarhold" else 8
    # battered base and shaft built in courses so the silhouette is not a perfect prism
    b.prism((0, 0, 0), R + 0.35, R + 0.05, 0.7, sides, st["base"])
    courses = int((H - 0.7) / 0.35)
    for c in range(courses):
        rr = R - 0.05 * (c / courses)
        b.prism((0, 0, 0.7 + c * 0.35), rr, rr - 0.01, 0.35, sides, st["wall"] if (c + (c // 3)) % 3 else st["wall2"], start=0.1 * (c % 2))
    # arrow slits, one every quarter turn per level, and a studded door
    for level in range(2 + tier):
        for k in range(4):
            a = math.pi * 0.5 * k + level * 0.4 + 0.2
            if level == 0 and k == 3:
                continue
            x, y = math.cos(a) * (R - 0.02), math.sin(a) * (R - 0.02)
            z = 1.9 + level * 1.15
            b.box((x, y, z), (0.1, 0.1, 0.5), "black", rot=(0, 0, math.degrees(a)))
    b.box((0, -R + 0.02, 0.85), (0.9, 0.18, 1.5), "door")
    for sx in (-1, 1):
        b.box((sx * 0.55, -R + 0.0, 0.85), (0.16, 0.24, 1.6), st["trim"])
    b.box((0, -R + 0.0, 1.68), (1.3, 0.24, 0.16), st["trim"])
    # hoarding / crenellated parapet
    top = H
    b.prism((0, 0, top), R + 0.4, R + 0.4, 0.22, sides, st["trim"])
    n = 10 if civ != "skarhold" else 8
    if civ == "skarhold":
        # timber gallery with a conical shingle roof
        for k in range(8):
            a = 2 * math.pi * k / 8
            b.prism((math.cos(a) * (R + 0.25), math.sin(a) * (R + 0.25), top + 0.22), 0.07, 0.07, 1.25, 6, "wood")
        b.prism((0, 0, top + 0.22), R + 0.4, R + 0.4, 0.5, 8, "wood_dark")
        b.prism((0, 0, top + 1.45), R + 0.85, 0.0, 1.5 + 0.2 * tier, 8, "shingle")
    else:
        for k in range(n):
            a = 2 * math.pi * (k + 0.5) / n
            b.box((math.cos(a) * (R + 0.3), math.sin(a) * (R + 0.3), top + 0.52), (0.42, 0.28, 0.5), st["wall2"], rot=(0, 0, math.degrees(a) + 90))
        if tier >= 1:
            b.prism((0, 0, top + 0.22), R - 0.2, R - 0.2, 0.9, sides, st["wall"])
            b.prism((0, 0, top + 1.1), R + 0.3, 0.0, 1.4 + 0.2 * tier, sides, st["roof"])
    # banner pole
    b.prism((0.0, 0.0, top + (3.0 if civ == "skarhold" else 1.9)), 0.04, 0.04, 1.2, 6, "wood")
    b.box((0.35, 0.0, top + (3.0 if civ == "skarhold" else 1.9) + 0.95), (0.7, 0.04, 0.4), st["flag"])
    return finish_model(b, "tower_%s_%d" % (civ, tier), bevel=0.018, wobble=0.012, seed=81 + tier)


def barracks(civ, tier):
    st = STYLE[civ]
    b = Builder("barracks_%s_%d" % (civ, tier), seed=91 + tier)
    W, D = 5.0 + 0.3 * tier, 3.2
    H = (2.3, 2.6, 2.9)[tier]
    b.box((0, 0, 0.18), (W + 0.4, D + 0.4, 0.36), st["base"])
    # walls in courses (alternating tone) so there are visible joints and a stepped base
    courses = int((H - 0.36) / 0.34)
    for c in range(courses):
        z = 0.36 + c * 0.34
        b.box((0, 0, z + 0.17), (W, D, 0.33), st["wall"] if c % 2 else st["wall2"])
    b.box((0, 0, H + 0.06), (W + 0.2, D + 0.2, 0.14), st["trim"])
    # a row of tall doors and arrow-slit windows on the long front
    for i in range(3):
        x = -W / 3 + i * W / 3
        if i == 1:
            b.box((x, -D / 2 - 0.03, 0.36 + 0.82), (1.1, 0.14, 1.64), "black")
            b.box((x, -D / 2 - 0.1, 0.36 + 0.78), (0.98, 0.08, 1.56), "door")
            for dz in (0.4, 0.9, 1.4):
                b.box((x, -D / 2 - 0.15, 0.36 + dz), (0.98, 0.03, 0.06), "iron")
            for sx in (-1, 1):
                b.box((x + sx * 0.62, -D / 2 - 0.08, 0.36 + 0.9), (0.18, 0.2, 1.9), st["trim"])
            b.box((x, -D / 2 - 0.08, 0.36 + 1.78), (1.5, 0.2, 0.18), st["trim"])
        else:
            b.box((x, -D / 2 - 0.03, 1.6), (0.12, 0.1, 0.7), "black")
            b.box((x, -D / 2 - 0.05, 1.6), (0.5, 0.06, 0.12), st["trim"])
    # gabled roof, long ridge
    ridge = H + (1.3, 1.5, 1.7)[tier]
    for sy in (-1, 1):
        roof_slope(b, -W / 2 - 0.35, W / 2 + 0.35, (sy * (D / 2 + 0.4), H + 0.05), (0, ridge), 0.14, st["roof"], steps=6, flare=1.15)
    b.beam((-W / 2 - 0.4, 0, ridge + 0.05), (W / 2 + 0.4, 0, ridge + 0.05), 0.18, 0.14, st["trim"])
    for sx in (-1, 1):
        gable_end(b, sx * W / 2, D / 2 + 0.02, H + 0.05, ridge - 0.08, 0.3, st["wall"])
    # weapon rack and training dummy by the front
    b.box((-W / 2 + 0.3, -D / 2 - 0.55, 0.65), (1.5, 0.1, 0.1), "wood")
    for k in range(5):
        b.prism((-W / 2 - 0.35 + k * 0.28 + 0.3, -D / 2 - 0.58, 0.0), 0.025, 0.025, 1.7, 5, "wood", rot=(8, 0, 0))
        b.prism((-W / 2 - 0.35 + k * 0.28 + 0.3, -D / 2 - 0.62, 1.55), 0.045, 0.0, 0.2, 4, "steel")
    b.prism((W / 2 - 0.2, -D / 2 - 0.8, 0.0), 0.07, 0.07, 1.4, 6, "wood")
    b.box((W / 2 - 0.2, -D / 2 - 0.8, 1.2), (0.7, 0.07, 0.07), "wood")
    b.ellipsoid((W / 2 - 0.2, -D / 2 - 0.8, 1.55), (0.17, 0.17, 0.2), "canvas", rings=4, segs=6, smooth=True)
    # banner on the gable front
    b.prism((-W / 2 + 0.3, -D / 2 - 0.1, H + 0.2), 0.03, 0.03, 1.6, 5, "wood")
    b.box((-W / 2 + 0.3 + 0.28, -D / 2 - 0.1, H + 1.5), (0.55, 0.03, 0.5), st["flag"])
    if tier == 2:
        for sx in (-1, 1):
            b.prism((sx * (W / 2 + 0.15), -D / 2 - 0.15, 0), 0.32, 0.28, H + 0.5, 8, st["wall2"])
            b.prism((sx * (W / 2 + 0.15), -D / 2 - 0.15, H + 0.5), 0.42, 0.0, 1.0, 8, st["roof"])
    return finish_model(b, "barracks_%s_%d" % (civ, tier), bevel=0.02, wobble=0.012, seed=101 + tier)


def main():
    wanted = sys.argv[1:] or list(STYLE.keys())
    os.makedirs(OUT, exist_ok=True)
    for civ in wanted:
        for tier in range(3):
            for kind, fn in (("tower", tower), ("barracks", barracks)):
                reset_scene()
                obj = fn(civ, tier)
                tris, verts = mesh_stats(obj)
                print("STATS %s %s tier %d tris=%d" % (kind, civ, tier, tris))
                export_glb([obj], os.path.join(OUT, "%s_%s_%d.glb" % (kind, civ, tier)))


main()
