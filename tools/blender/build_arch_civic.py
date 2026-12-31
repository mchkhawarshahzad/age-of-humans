"""Civilization markets (3x2 cells), storehouses (2x2), woodcutter lodges (2x2) and keeps (3x3): three tiers each.

    python3 tools/blender/build_arch_civic.py [skarhold|valmont|sahrabad]

Tier 0 = stages 0-1, 1 = stages 2-3, 2 = stage 4. Front faces Blender -Y.
"""
import math
import os
import sys

sys.path.insert(0, os.path.dirname(__file__))
from aoh_arch import *  # noqa: E402,F403

OUT = os.path.join(OUT_DIR, "arch")
STYLE = {
    "skarhold": dict(wall="wood", wall2="wood_dark", roof="shingle", trim="wood_dark", flag="red", base="stone_dark", cloth=("red", "cream")),
    "valmont": dict(wall="stone", wall2="stone_light", roof="slate", trim="stone_dark", flag="banner_blue", base="stone_dark", cloth=("banner_blue", "cream")),
    "sahrabad": dict(wall="plaster", wall2="cream", roof="roof_red", trim="wood_dark", flag="cloth_green", base="stone_light", cloth=("red", "cream")),
}


def walls(b, st, W, D, H, base_h=0.3):
    b.box((0, 0, base_h / 2), (W + 0.3, D + 0.3, base_h), st["base"])
    n = int((H - base_h) / 0.33)
    for c in range(n):
        b.box((0, 0, base_h + c * 0.33 + 0.165), (W, D, 0.32), st["wall"] if c % 2 else st["wall2"])
    b.box((0, 0, H + 0.06), (W + 0.2, D + 0.2, 0.13), st["trim"])


def gable_roof(b, st, W, D, H, rise, over=0.4):
    ridge = H + rise
    for sy in (-1, 1):
        roof_slope(b, -W / 2 - over, W / 2 + over, (sy * (D / 2 + over), H + 0.05), (0, ridge), 0.14, st["roof"], steps=6, flare=1.15)
    b.beam((-W / 2 - over - 0.05, 0, ridge + 0.05), (W / 2 + over + 0.05, 0, ridge + 0.05), 0.18, 0.14, st["trim"])
    for sx in (-1, 1):
        gable_end(b, sx * W / 2, D / 2 + 0.02, H + 0.05, ridge - 0.08, 0.3, st["wall"])
    return ridge


def door(b, st, x, y, w=1.0, h=1.6, z0=0.3):
    b.box((x, y - 0.03, z0 + h / 2), (w, 0.14, h), "black")
    b.box((x, y - 0.1, z0 + h / 2 - 0.04), (w - 0.1, 0.08, h - 0.08), "door")
    for sx in (-1, 1):
        b.box((x + sx * (w / 2 + 0.07), y - 0.08, z0 + h / 2), (0.16, 0.2, h + 0.1), st["trim"])
    b.box((x, y - 0.08, z0 + h + 0.08), (w + 0.4, 0.2, 0.16), st["trim"])


def stall(b, st, x, y, w, depth, tier, cloth_idx):
    """Market stall: counter, goods, poles and a striped awning."""
    b.box((x, y, 0.45), (w, depth * 0.55, 0.9), "wood")
    b.box((x, y, 0.93), (w + 0.1, depth * 0.6, 0.06), "plank")
    for k in range(5):
        b.ellipsoid((x - w * 0.35 + k * w * 0.18, y - depth * 0.05, 1.05), (0.1, 0.1, 0.09), ("red", "straw", "hay", "cloth_green", "gold_ore")[k], rings=3, segs=6, smooth=True)
    for sx in (-1, 1):
        for sy in (-1, 1):
            b.prism((x + sx * (w / 2), y + sy * depth / 2, 0), 0.04, 0.04, 2.0 if sy < 0 else 1.7, 6, "wood")
    stripes = 8
    c0, c1 = st["cloth"]
    for k in range(stripes):
        xa = x - w / 2 - 0.1 + k * (w + 0.2) / stripes
        xb = xa + (w + 0.2) / stripes
        b.slab((xa, y - depth / 2 - 0.15, 2.0), (xb, y - depth / 2 - 0.15, 2.0), (xb, y + depth / 2 + 0.05, 1.72), (xa, y + depth / 2 + 0.05, 1.72), 0.03, c0 if k % 2 == 0 else c1)


def market(civ, tier):
    st = STYLE[civ]
    b = Builder("market_%s_%d" % (civ, tier), seed=111 + tier)
    # 6 x 4 m: paved square with stalls, a well/fountain and a hall at the back from tier 1
    b.box((0, 0, 0.05), (5.9, 3.9, 0.1), "cobble")
    for i in range(7):
        b.box((-2.7 + i * 0.9, 0.0, 0.11), (0.82, 3.7, 0.025), "cobble" if i % 2 else "stone")
    stall(b, st, -1.9, -1.0, 1.7, 1.2, tier, 0)
    stall(b, st, 0.1, -1.1, 1.7, 1.2, tier, 1)
    if tier >= 1:
        stall(b, st, 2.0, -1.0, 1.5, 1.2, tier, 0)
        # trading hall along the back wall
        W, D, H = 5.2, 1.3, 2.0 + 0.2 * tier
        b.box((0, 1.35, 0.15 + (H) / 2), (W, D, H), st["wall"])
        for k in range(5):
            b.box((-W / 2 + 0.5 + k * 1.05, 1.35 - D / 2 - 0.02, 1.05), (0.7, 0.1, 0.9), "black")
            b.box((-W / 2 + 0.5 + k * 1.05, 1.35 - D / 2 - 0.05, 0.62), (0.8, 0.14, 0.08), st["trim"])
        ridge = H + 0.9
        for sy in (-1, 1):
            roof_slope(b, -W / 2 - 0.3, W / 2 + 0.3, (1.35 + sy * (D / 2 + 0.4), H + 0.15), (1.35, ridge), 0.12, st["roof"], steps=5, flare=1.1)
    else:
        b.box((0.0, 1.35, 0.55), (4.6, 0.9, 1.1), "wood")
        for k in range(6):
            b.box((-2.0 + k * 0.8, 1.35, 1.2), (0.6, 0.5, 0.2), ("straw", "hay", "red", "plank")[k % 4])
    # well / fountain
    b.prism((2.4, 0.1, 0.1), 0.5, 0.5, 0.55, 10, "stone")
    b.prism((2.4, 0.1, 0.62), 0.38, 0.38, 0.04, 10, "water_blue")
    for sx in (-1, 1):
        b.prism((2.4 + sx * 0.42, 0.1, 0.1), 0.05, 0.05, 1.5, 6, "wood")
    b.box((2.4, 0.1, 1.62), (1.0, 0.14, 0.1), "wood_dark")
    # banner pole
    b.prism((-2.8, 1.8, 0.1), 0.05, 0.05, 3.0, 6, "wood")
    b.box((-2.8 + 0.36, 1.8, 2.75), (0.7, 0.04, 0.55), st["flag"])
    # barrels and crates
    for k in range(3):
        b.prism((-2.5 + k * 0.38, -1.8, 0.1), 0.17, 0.17, 0.45, 8, "wood_dark")
    b.box((-1.35, -1.8, 0.3), (0.45, 0.4, 0.4), "plank")
    return finish_model(b, "market_%s_%d" % (civ, tier), bevel=0.015, wobble=0.01, seed=121 + tier)


def storage(civ, tier):
    st = STYLE[civ]
    b = Builder("storage_%s_%d" % (civ, tier), seed=131 + tier)
    W, D, H = 3.3, 3.2, 2.0 + 0.2 * tier
    walls(b, st, W, D, H)
    door(b, st, 0, -D / 2, 1.5, 1.7)           # wide cart door
    b.box((0, -D / 2 - 0.2, 0.15), (2.0, 0.5, 0.1), "plank")
    ridge = gable_roof(b, st, W, D, H, 1.3 + 0.15 * tier)
    # loading hoist under the gable and sacks / barrels outside
    b.beam((0, -D / 2 - 0.05, H + 0.2), (0, -D / 2 - 0.85, H + 0.5), 0.1, 0.1, "wood")
    b.prism((0, -D / 2 - 0.85, H + 0.38), 0.07, 0.07, 0.12, 6, "iron", rot=(0, 90, 0))
    for k in range(3):
        b.ellipsoid((1.2 + k * 0.28, -D / 2 - 0.45, 0.28 + 0.0), (0.2, 0.17, 0.26), "canvas", rings=4, segs=7, smooth=True)
    for k in range(2):
        b.prism((-1.3 - k * 0.4, -D / 2 - 0.45, 0.0), 0.17, 0.17, 0.5, 8, "wood_dark")
    if tier >= 1:
        for sx in (-1, 1):
            b.box((sx * (W / 2 + 0.05), 0.0, 1.3), (0.1, 0.4, 0.18), "black")
    if tier == 2:
        b.box((0, 0, ridge + 0.3), (0.7, 0.7, 0.4), st["wall2"])
        b.pyramid(ridge + 0.5, ridge + 1.0, (0.9, 0.9), st["roof"])
    return finish_model(b, "storage_%s_%d" % (civ, tier), bevel=0.018, wobble=0.012, seed=141 + tier)


def woodcutter(civ, tier):
    st = STYLE[civ]
    b = Builder("woodcutter_%s_%d" % (civ, tier), seed=151 + tier)
    W, D, H = 3.0, 2.6, 1.9 + 0.15 * tier
    walls(b, {**st, "wall": "wood", "wall2": "wood_dark", "base": "stone_dark"} if civ != "sahrabad" else st, W, D, H)
    door(b, st, -0.5, -D / 2, 0.95, 1.5)
    b.box((0.85, -D / 2 - 0.03, 1.2), (0.7, 0.1, 0.55), "black")
    gable_roof(b, {**st, "roof": "shingle"} if civ == "skarhold" else st, W, D, H, 1.1 + 0.1 * tier)
    # yard: chopping block with axe, log pile, sawhorse, drying racks
    b.prism((1.4, -D / 2 - 0.9, 0.0), 0.28, 0.3, 0.42, 9, "wood")
    b.box((1.4, -D / 2 - 0.9, 0.62), (0.07, 0.07, 0.5), "wood", rot=(0, 25, 0))
    b.box((1.45, -D / 2 - 0.9, 0.86), (0.28, 0.04, 0.16), "steel")
    for row, count in enumerate((5, 4, 3, 2)):
        for i in range(count):
            b.prism((-W / 2 - 0.9 + row * 0.0 + (5 - count) * 0.0, -1.0 + i * 0.36 + (5 - count) * 0.18, 0.15 + row * 0.27), 0.14, 0.14, 1.0, 8, "wood" if (i + row) % 2 else "wood_dark", rot=(0, 90, 0))
    for sx in (-1, 1):
        b.beam((0.0 + sx * 0.35, 0.8, 0.0), (0.0 + sx * 0.1, 0.8, 0.7), 0.08, 0.08, "wood")
    b.prism((0.0, -D / 2 - 1.3, 0.55), 0.13, 0.13, 1.4, 8, "wood", rot=(0, 90, 0))
    if tier >= 1:
        for k in range(3):
            b.prism((W / 2 + 0.5 + 0.0, -0.7 + k * 0.5, 0.0), 0.05, 0.05, 1.6, 6, "wood")
        b.box((W / 2 + 0.5, 0.0, 1.5), (0.1, 1.6, 0.06), "wood")
    if tier == 2:
        b.box((0, D / 2 + 0.2, 1.0), (1.6, 0.4, 0.15), "plank")
    return finish_model(b, "woodcutter_%s_%d" % (civ, tier), bevel=0.016, wobble=0.012, seed=161 + tier)


def keep(civ, tier):
    st = STYLE[civ]
    b = Builder("keep_%s_%d" % (civ, tier), seed=171 + tier)
    W = D = 4.6
    H = 4.6 + 0.8 * tier
    # battered plinth and the main block in courses
    b.frustum(0, 0.8, (W + 1.0, D + 1.0), (W + 0.2, D + 0.2), st["base"])
    n = int((H - 0.8) / 0.38)
    for c in range(n):
        b.box((0, 0, 0.8 + c * 0.38 + 0.19), (W, D, 0.37), st["wall"] if c % 2 else st["wall2"])
    # corner towers
    for sx in (-1, 1):
        for sy in (-1, 1):
            tx, ty = sx * (W / 2), sy * (D / 2)
            sides = 8 if civ == "skarhold" else 12
            b.prism((tx, ty, 0), 0.85, 0.75, H + 0.8, sides, st["wall2"])
            b.prism((tx, ty, H + 0.8), 1.0, 1.0, 0.22, sides, st["trim"])
            if civ == "sahrabad":
                b.ellipsoid((tx, ty, H + 1.0), (0.85, 0.85, 0.9), st["roof"], rings=5, segs=12, smooth=True)
            else:
                b.prism((tx, ty, H + 1.02), 1.1, 0.0, 1.9, sides, st["roof"])
            b.box((tx + sx * 0.05, ty + sy * 0.05, H - 0.2), (0.1, 0.1, 0.5), "black")
    # central keep tower and battlements
    b.box((0, 0, H + 0.6), (W - 1.0, D - 1.0, 1.2), st["wall"])
    b.box((0, 0, H + 1.28), (W - 0.6, D - 0.6, 0.18), st["trim"])
    for k in range(8):
        for s in (-1, 1):
            b.box((-1.7 + k * 0.5, s * (D - 0.6) / 2, H + 1.55), (0.34, 0.2, 0.42), st["wall2"])
            b.box((s * (W - 0.6) / 2, -1.7 + k * 0.5, H + 1.55), (0.2, 0.34, 0.42), st["wall2"])
    b.prism((0, 0, H + 1.4), 0.06, 0.06, 2.4, 6, "wood")
    b.box((0.55, 0, H + 3.4), (1.0, 0.05, 0.7), st["flag"])
    # gatehouse: tall arched door with portcullis, flanking slits and windows in rows
    b.box((0, -D / 2 - 0.02, 1.7), (1.5, 0.2, 2.8), "black")
    b.box((0, -D / 2 - 0.12, 1.65), (1.3, 0.08, 2.5), "door")
    for k in range(7):
        b.box((-0.55 + k * 0.18, -D / 2 - 0.2, 1.75), (0.04, 0.05, 2.5), "iron")
    voussoir_arch(b, 0, -D / 2 - 0.02, 2.65, 0.78, 0.2, 0.3, pointed=(civ == "valmont"), segments=9)
    for row in range(2 + tier):
        for sx in (-1, 1):
            b.box((sx * 1.4, -D / 2 - 0.04, 2.0 + row * 1.0), (0.3, 0.1, 0.6), "glass" if row == 0 else "black")
            b.box((sx * 1.4, -D / 2 - 0.08, 2.0 + row * 1.0 - 0.36), (0.45, 0.16, 0.06), st["trim"])
    # steps
    for k in range(3):
        b.box((0, -D / 2 - 0.4 - k * 0.2, 0.1 + (2 - k) * 0.12), (2.0 + 0.2 * k, 0.4, 0.12), "stone_light")
    return finish_model(b, "keep_%s_%d" % (civ, tier), bevel=0.02, wobble=0.012, seed=181 + tier)


KINDS = (("market", market), ("storage", storage), ("woodcutter", woodcutter), ("keep", keep))


def main():
    wanted = sys.argv[1:] or list(STYLE.keys())
    os.makedirs(OUT, exist_ok=True)
    for civ in wanted:
        for tier in range(3):
            for kind, fn in KINDS:
                reset_scene()
                obj = fn(civ, tier)
                tris, verts = mesh_stats(obj)
                print("STATS %s %s tier %d tris=%d" % (kind, civ, tier, tris))
                export_glb([obj], os.path.join(OUT, "%s_%s_%d.glb" % (kind, civ, tier)))


main()
