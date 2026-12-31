"""Civilization houses (2x2 cells, about 3.6 m square): one authored model per civilization and tier.

    python3 tools/blender/build_arch_houses.py            # all
    python3 tools/blender/build_arch_houses.py skarhold   # one civilization

Tiers: 0 early (stages 0-1), 1 middle (stages 2-3), 2 late (stage 4). Output: assets/models_pilot/arch/ (see
install_arch.py). Front faces Blender -Y (Godot +Z).
"""
import math
import os
import sys

sys.path.insert(0, os.path.dirname(__file__))
from aoh_arch import *  # noqa: E402,F403

OUT = os.path.join(OUT_DIR, "arch")


# ---------------------------------------------------------------- Skarhold: log longhouse, turf roof, carved gables
def skarhold(tier):
    b = Builder("house_skarhold_%d" % tier, seed=11 + tier)
    W = (3.2, 3.5, 3.6)[tier]
    D = (2.5, 2.7, 2.9)[tier]
    r = 0.13
    rows = (8, 9, 10)[tier]
    z0 = 0.34 if tier else 0.2
    # footing: rubble stones (a dry-stone plinth from tier 1)
    if tier >= 1:
        b.box((0, 0, 0.17), (W + 0.3, D + 0.3, 0.34), "stone_dark")
        for i in range(9):
            a = i / 9.0
            b.box((-W / 2 + a * W, -D / 2 - 0.16, 0.14), (0.5, 0.12, 0.24), "stone" if i % 2 else "stone_light")
            b.box((-W / 2 + (1 - a) * W, D / 2 + 0.16, 0.14), (0.5, 0.12, 0.24), "stone_dark")
    else:
        for i in range(8):
            ang = 2 * math.pi * i / 8
            b.box((math.cos(ang) * W * 0.58, math.sin(ang) * D * 0.58, 0.09), (0.45, 0.35, 0.2), "stone_dark")
        b.box((0, 0, 0.07), (W + 0.1, D + 0.1, 0.14), "soil")
    # log walls: front/back runs along x with a doorway gap and a window on the back; sides along y
    door_w = 0.95
    for row in range(rows):
        z = z0 + r + row * (r * 1.8)
        col = "wood" if row % 3 else "wood_dark"
        ext = 0.16  # notched corners: logs overshoot
        # front (y = -D/2): split around the door in low rows
        if z < z0 + 2.0:
            log(b, (-W / 2 - ext, -D / 2, z), (-door_w / 2, -D / 2, z), r, col)
            log(b, (door_w / 2, -D / 2, z), (W / 2 + ext, -D / 2, z), r, col)
        else:
            log(b, (-W / 2 - ext, -D / 2, z), (W / 2 + ext, -D / 2, z), r, col)
        # back
        log(b, (-W / 2 - ext, D / 2, z), (W / 2 + ext, D / 2, z), r, col)
        # sides sit half a log higher so the corners interlock
        zs = z + r * 0.9
        if 2 <= row <= 4:
            log(b, (-W / 2, -D / 2 - ext, zs), (-W / 2, -0.35, zs), r, col)
            log(b, (-W / 2, 0.35, zs), (-W / 2, D / 2 + ext, zs), r, col)
            log(b, (W / 2, -D / 2 - ext, zs), (W / 2, -0.35, zs), r, col)
            log(b, (W / 2, 0.35, zs), (W / 2, D / 2 + ext, zs), r, col)
        else:
            log(b, (-W / 2, -D / 2 - ext, zs), (-W / 2, D / 2 + ext, zs), r, col)
            log(b, (W / 2, -D / 2 - ext, zs), (W / 2, D / 2 + ext, zs), r, col)
    top = z0 + 2 * r + (rows - 1) * r * 1.8 + 0.1
    # inside darkness behind the openings
    b.box((0, -D / 2 + 0.2, z0 + 0.85), (door_w - 0.05, 0.1, 1.7), "black")
    for sx in (-1, 1):
        b.box((sx * W / 2 + sx * -0.06, 0, z0 + 1.35), (0.1, 0.62, 0.34), "black")
    # carved door frame and plank door
    b.box((0, -D / 2 - 0.08, z0 + 0.82), (door_w - 0.1, 0.07, 1.62), "door")
    for sx in (-1, 1):
        b.box((sx * (door_w / 2 + 0.07), -D / 2 - 0.1, z0 + 0.95), (0.16, 0.18, 1.95), "wood_dark")
        b.prism((sx * (door_w / 2 + 0.07), -D / 2 - 0.1, z0 + 1.9), 0.09, 0.05, 0.28, 6, "gold" if tier == 2 else "wood")
    b.box((0, -D / 2 - 0.1, z0 + 1.82), (door_w + 0.38, 0.18, 0.15), "wood_dark")
    b.box((0, -D / 2 - 0.3, z0 + 0.03), (door_w + 0.5, 0.45, 0.08), "stone_light")
    for sx in (-1, 1):
        b.box((sx * (W / 2 + 0.02), 0, z0 + 1.36), (0.07, 0.8, 0.07), "wood_dark")   # window frame sills
    # roof: steep, flared, with a turf (or, later, board) covering and overhanging bargeboards
    ridge = top + (1.35, 1.6, 1.75)[tier]
    over = 0.55
    eave_z = top - 0.05
    cover = "field_green" if tier < 2 else "shingle"
    under = "wood_dark"
    for sy in (-1, 1):
        eave = (sy * (D / 2 + over), eave_z - 0.18)
        rdg = (sy * 0.06, ridge)
        roof_slope(b, -W / 2 - 0.45, W / 2 + 0.45, eave, rdg, 0.16, under, steps=6, flare=1.25)
        # the covering lies on top as a thinner, slightly narrower layer
        roof_slope(b, -W / 2 - 0.42, W / 2 + 0.42, (eave[0] * 0.995, eave[1] + 0.13), (rdg[0], rdg[1] + 0.13), 0.14, cover, steps=6, flare=1.25, sag=0.03 if tier < 2 else 0.0)
    log(b, (-W / 2 - 0.62, 0, ridge + 0.2), (W / 2 + 0.62, 0, ridge + 0.2), 0.11, "wood_dark")
    # gable ends in boards with crossed, carved barge poles ending in dragon heads
    for sx in (-1, 1):
        gable_end(b, sx * W / 2, D / 2 + 0.05, top, ridge - 0.12, 0.16, "wood")
        for k in range(-3, 4):
            h = (ridge - 0.25 - top) * (1 - abs(k) / 3.6)
            if h > 0.18:
                b.box((sx * (W / 2 + 0.09), k * 0.32, top + h / 2), (0.04, 0.05, h), "plank_dark")
        for sy in (-1, 1):
            b.beam((sx * (W / 2 + 0.3), sy * (D / 2 + over + 0.05), eave_z - 0.1), (sx * (W / 2 + 0.3), sy * -0.05, ridge + 0.55), 0.1, 0.11, "wood", up=(1, 0, 0))
        for sy in (-1, 1):
            b.ellipsoid((sx * (W / 2 + 0.3), sy * (-0.05) + 0.0, ridge + 0.55), (0.1, 0.12, 0.1), "wood_dark", rings=4, segs=6, smooth=True)
            b.prism((sx * (W / 2 + 0.3), 0.0, ridge + 0.62), 0.05, 0.0, 0.2, 5, "gold", rot=(sy * 28, 0, 0))
    # smoke louver on the ridge and a chimney-less roof hole from tier 1
    if tier >= 1:
        b.box((0.45, 0, ridge + 0.32), (0.5, 0.4, 0.14), "wood_dark")
        b.pyramid(ridge + 0.38, ridge + 0.62, (0.64, 0.5), "plank_dark", centre=(0.45, 0))
    # porch roof over the door for the later tiers; shields hung on the front log wall
    if tier >= 1:
        for sx in (-1, 1):
            b.prism((sx * 0.9, -D / 2 - 0.6, 0.05), 0.08, 0.08, 2.0, 6, "wood")
        for sy in (-1, 1):
            roof_slope(b, -1.15, 1.15, (-D / 2 - 0.74, 2.0), (-D / 2 - 0.04, 2.42), 0.1, "wood_dark", steps=3, flare=1.0)
    if tier == 2:
        for i, sx in enumerate((-1.25, 1.25)):
            b.prism((sx, -D / 2 - 0.18, 1.45), 0.34, 0.34, 0.06, 12, "red" if i == 0 else "banner_blue", rot=(90, 0, 0))
            b.prism((sx, -D / 2 - 0.22, 1.45), 0.08, 0.08, 0.05, 8, "gold", rot=(90, 0, 0))
    # woodpile and a barrel by the wall
    for rowc, count in enumerate((4, 3, 2)):
        for i in range(count):
            b.prism((W / 2 + 0.36, -0.7 + i * 0.2 + rowc * 0.1, 0.1 + rowc * 0.17), 0.085, 0.085, 0.55, 7, "plank_dark", rot=(0, 90, 0))
    return finish_model(b, "house_skarhold_%d" % tier, bevel=0.018, wobble=0.014, seed=21 + tier)


# ---------------------------------------------------------------- Valmont: ashlar, quoins, arches, slate
def valmont(tier):
    b = Builder("house_valmont_%d" % tier, seed=31 + tier)
    W = (3.2, 3.4, 3.5)[tier]
    D = (3.0, 3.2, 3.3)[tier]
    H = (2.2, 2.45, 2.75)[tier]
    # battered plinth
    b.frustum(0, 0.42, (W + 0.5, D + 0.5), (W + 0.12, D + 0.12), "stone_dark")
    # walls: a core block plus individually laid courses on the front and quoins on every corner
    b.box((0, 0, 0.42 + (H - 0.42) / 2), (W, D, H - 0.42), "stone")
    courses = int((H - 0.42) / 0.3)
    rng = random.Random(4 + tier)
    for c in range(courses):
        z = 0.42 + 0.15 + c * 0.3
        x = -W / 2 + 0.08
        while x < W / 2 - 0.35:
            w = rng.choice((0.45, 0.6, 0.75))
            w = min(w, W / 2 - 0.15 - x)
            if w > 0.2:
                b.box((x + w / 2, -D / 2 - 0.015, z), (w - 0.03, 0.05, 0.26), rng.choice(("stone", "stone_light", "stone_dark")))
            x += w
        x = -W / 2 + 0.1 + (0.25 if c % 2 else 0.0)
        while x < W / 2 - 0.35:
            w = min(rng.choice((0.5, 0.7)), W / 2 - 0.15 - x)
            if w > 0.2:
                b.box((x + w / 2, D / 2 + 0.015, z), (w - 0.03, 0.05, 0.26), rng.choice(("stone", "stone_light", "stone_dark")))
            x += w
    for sx in (-1, 1):
        for sy in (-1, 1):
            for c in range(courses):
                z = 0.42 + 0.15 + c * 0.3
                long = 0.48 if c % 2 else 0.3
                b.box((sx * (W / 2 - 0.02), sy * (D / 2 - 0.02), z), (long if c % 2 else 0.3, 0.3 if c % 2 else long, 0.27), "stone_light")
    # string course and eaves cornice
    b.box((0, 0, H + 0.04), (W + 0.18, D + 0.18, 0.12), "stone_light")
    b.box((0, 0, H + 0.13), (W + 0.3, D + 0.3, 0.07), "stone_dark")
    # arched doorway with voussoirs, studded door, step
    dz = 0.42
    b.box((0, -D / 2 - 0.02, dz + 0.78), (0.95, 0.12, 1.5), "black")
    b.box((-0.02, -D / 2 - 0.1, dz + 0.72), (0.84, 0.07, 1.4), "door")
    for i in range(3):
        b.box((0, -D / 2 - 0.15, dz + 0.3 + i * 0.5), (0.84, 0.03, 0.06), "iron")
    voussoir_arch(b, 0, -D / 2 - 0.02, dz + 1.45, 0.48, 0.2, 0.2, pointed=(tier >= 1))
    b.box((0, -D / 2 - 0.34, 0.06 + dz - 0.06), (1.5, 0.55, 0.12), "stone_light")
    # windows: lancet with stone surround and, from tier 1, a pair of them with a hood mould
    def lancet(cx, cy, z, face):
        fy = face[1]
        if fy != 0:
            b.box((cx, cy + fy * 0.04, z), (0.46, 0.1, 0.78), "stone_light")
            b.box((cx, cy + fy * 0.07, z), (0.3, 0.06, 0.62), "glass")
            b.box((cx, cy + fy * 0.1, z), (0.04, 0.04, 0.62), "iron")
            b.prism((cx, cy + fy * 0.04, z + 0.39), 0.23, 0.0, 0.22, 6, "stone_light", scale=(1.0, 0.25))
            b.box((cx, cy + fy * 0.11, z - 0.43), (0.62, 0.2, 0.07), "stone_light")
        else:
            b.box((cx + face[0] * 0.04, cy, z), (0.1, 0.46, 0.78), "stone_light")
            b.box((cx + face[0] * 0.07, cy, z), (0.06, 0.3, 0.62), "glass")
            b.box((cx + face[0] * 0.11, cy, z - 0.43), (0.2, 0.62, 0.07), "stone_light")
    for sx in (-1, 1):
        lancet(sx * 1.05, -D / 2, 1.65, (0, -1))
        lancet(sx * 1.05, D / 2, 1.65, (0, 1))
    lancet(-W / 2, 0, 1.65, (-1, 0))
    lancet(W / 2, 0, 1.65, (1, 0))
    if tier >= 1:
        # corner buttresses
        for sx in (-1, 1):
            b.frustum(0, 1.7, (0.5, 0.5), (0.26, 0.26), "stone_light", centre=(sx * (W / 2 + 0.2), -D / 2 - 0.2))
            b.frustum(0, 1.7, (0.5, 0.5), (0.26, 0.26), "stone_light", centre=(sx * (W / 2 + 0.2), D / 2 + 0.2))
    # slate roof: gabled; stepped (crow-step) gables from tier 1
    ridge = H + (1.35, 1.6, 1.85)[tier]
    over = 0.34
    for sy in (-1, 1):
        roof_slope(b, -W / 2 - over, W / 2 + over, (sy * (D / 2 + over), H + 0.1), (0, ridge), 0.13, "slate", steps=6, flare=1.15)
        for i in range(1, 5):
            t = i / 5.0
            b.box((0, sy * (D / 2 + over) * (1 - t) * 0.995, H + 0.1 + (ridge - H - 0.1) * (t ** 1.15) + 0.07), (W + 2 * over - 0.04, 0.06, 0.05), "shingle_dark")
    b.beam((-W / 2 - over - 0.05, 0, ridge + 0.04), (W / 2 + over + 0.05, 0, ridge + 0.04), 0.2, 0.14, "stone_dark")
    for sx in (-1, 1):
        # gable walls up to the ridge in stone
        gable_end(b, sx * W / 2, D / 2 + 0.02, H + 0.1, ridge - 0.1, 0.34, "stone")
        if tier >= 1:
            for i in range(4):
                half = (D / 2) * (1 - (i + 0.5) / 4.0)
                b.box((sx * (W / 2 + 0.2), 0, H + 0.1 + (ridge - H - 0.1) * ((i + 0.5) / 4.0)), (0.12, half * 2 * 0.92, 0.2), "stone_light")
        b.prism((sx * (W / 2 + over - 0.05), 0, ridge + 0.04), 0.1, 0.0, 0.35, 5, "stone_light")
    # chimney
    b.box((-W / 4, D / 4, ridge - 0.25), (0.62, 0.62, 1.2), "stone")
    b.box((-W / 4, D / 4, ridge + 0.4), (0.76, 0.76, 0.12), "stone_dark")
    b.box((-W / 4, D / 4, ridge + 0.5), (0.4, 0.4, 0.1), "black")
    if tier == 2:
        # turret with a conical slate roof, a small oriel window and a banner
        tx, ty = W / 2 - 0.02, -D / 2 + 0.02
        b.prism((tx, ty, 0.0), 0.62, 0.55, H + 0.7, 10, "stone")
        for c in range(int((H + 0.7) / 0.3)):
            b.prism((tx, ty, c * 0.3 + 0.02), 0.635, 0.635, 0.05, 10, "stone_dark")
        b.prism((tx, ty, H + 0.7), 0.72, 0.0, 1.35, 10, "slate")
        b.prism((tx, ty, H + 2.0), 0.03, 0.0, 0.4, 4, "gold")
        b.box((tx + 0.1, ty - 0.55, 1.7), (0.3, 0.1, 0.55), "glass")
        b.box((tx, ty, H + 2.2), (0.04, 0.5, 0.3), "banner_blue", rot=(0, 0, 0))
    return finish_model(b, "house_valmont_%d" % tier, bevel=0.02, wobble=0.01, seed=41 + tier)


# ---------------------------------------------------------------- Sahrabad: sandstone block, flat roof, domes, vigas
def sahrabad(tier):
    b = Builder("house_sahrabad_%d" % tier, seed=51 + tier)
    W = (3.2, 3.4, 3.5)[tier]
    D = (3.0, 3.2, 3.3)[tier]
    H = (2.0, 2.3, 2.45)[tier]
    # low plinth and rendered walls with softly rounded corner columns
    b.box((0, 0, 0.12), (W + 0.3, D + 0.3, 0.24), "stone_light")
    b.box((0, 0, 0.24 + (H - 0.24) / 2), (W, D, H - 0.24), "plaster")
    for sx in (-1, 1):
        for sy in (-1, 1):
            b.prism((sx * W / 2, sy * D / 2, 0.1), 0.2, 0.17, H + 0.1, 10, "plaster", smooth=True)
    # sandstone banding course and flat roof with a thick parapet
    b.box((0, 0, H * 0.62), (W + 0.06, D + 0.06, 0.1), "cream")
    b.box((0, 0, H + 0.09), (W + 0.34, D + 0.34, 0.18), "cream")
    for sx, sy, lx, ly in ((0, -1, W + 0.34, 0.2), (0, 1, W + 0.34, 0.2), (-1, 0, 0.2, D + 0.34), (1, 0, 0.2, D + 0.34)):
        b.box((sx * (W + 0.14) / 2, sy * (D + 0.14) / 2, H + 0.33), (lx, ly, 0.3), "plaster")
    for i in range(7):
        # crenel-like merlons
        x = -W / 2 + 0.08 + i * (W - 0.16) / 6
        b.box((x, -D / 2 - 0.07, H + 0.56), (0.24, 0.22, 0.17), "cream")
        b.box((x, D / 2 + 0.07, H + 0.56), (0.24, 0.22, 0.17), "cream")
    # palm-beam ends (vigas) poking through the walls under the roof
    for i in range(6):
        x = -W / 2 + 0.3 + i * (W - 0.6) / 5
        b.prism((x, -D / 2 - 0.02, H - 0.1), 0.065, 0.065, 0.22, 6, "wood", rot=(90, 0, 0))
        b.prism((x, D / 2 + 0.02, H - 0.1), 0.065, 0.065, 0.22, 6, "wood", rot=(-90, 0, 0))
    # arched doorway with a contrasting arch ring and carved lintel
    b.box((0, -D / 2 - 0.02, 0.24 + 0.72), (0.98, 0.12, 1.42), "black")
    b.box((-0.01, -D / 2 - 0.09, 0.24 + 0.7), (0.86, 0.07, 1.36), "door")
    voussoir_arch(b, 0, -D / 2 - 0.02, 0.24 + 1.4, 0.49, 0.2, 0.2, colours=("cream", "gold"), segments=8, ring=0.16)
    for i in range(4):
        b.box((0, -D / 2 - 0.13, 0.5 + i * 0.32), (0.86, 0.03, 0.05), "wood_dark")
    b.box((0, -D / 2 - 0.34, 0.27), (1.4, 0.5, 0.06), "stone_light")
    # lattice (mashrabiya) windows: a frame filled with slats
    def lattice(cx, cy, z, face):
        fx, fy = face
        w, h = 0.56, 0.7
        if fy:
            b.box((cx, cy + fy * 0.04, z), (w + 0.16, 0.1, h + 0.16), "wood_dark")
            b.box((cx, cy + fy * 0.06, z), (w, 0.06, h), "black")
            for i in range(-2, 3):
                b.box((cx + i * 0.11, cy + fy * 0.1, z), (0.035, 0.03, h), "wood")
            for j in range(-3, 4):
                b.box((cx, cy + fy * 0.1, z + j * 0.1), (w, 0.03, 0.035), "wood")
            b.prism((cx, cy + fy * 0.04, z + h / 2 + 0.05), w / 2 + 0.08, 0.0, 0.2, 8, "wood_dark", scale=(1.0, 0.25))
        else:
            b.box((cx + fx * 0.04, cy, z), (0.1, w + 0.16, h + 0.16), "wood_dark")
            b.box((cx + fx * 0.06, cy, z), (0.06, w, h), "black")
            for i in range(-2, 3):
                b.box((cx + fx * 0.1, cy + i * 0.11, z), (0.03, 0.035, h), "wood")
    for sx in (-1, 1):
        lattice(sx * 1.1, -D / 2, 1.5, (0, -1))
        lattice(sx * 1.1, D / 2, 1.5, (0, 1))
    lattice(W / 2, 0, 1.5, (1, 0))
    lattice(-W / 2, 0, 1.5, (-1, 0))
    if tier >= 1:
        # striped cloth awning over the door on poles
        for sx in (-1, 1):
            b.prism((sx * 0.9, -D / 2 - 0.72, 0.0), 0.05, 0.05, 1.85, 6, "wood")
        for k in range(8):
            b.slab((-0.95 + k * 0.2375, -D / 2 - 0.78, 1.8), (-0.95 + (k + 1) * 0.2375, -D / 2 - 0.78, 1.8), (-0.95 + (k + 1) * 0.2375, -D / 2 - 0.05, 2.15), (-0.95 + k * 0.2375, -D / 2 - 0.05, 2.15), 0.03, "red" if k % 2 == 0 else "cream")
    # roof furniture: stair hut / dome by tier
    if tier == 0:
        b.box((W / 4, D / 4, H + 0.45), (0.9, 0.9, 0.4), "plaster")
        b.prism((W / 4, D / 4, H + 0.65), 0.55, 0.45, 0.14, 8, "cream")
    if tier >= 1:
        b.prism((0.0, 0.2, H + 0.2), 0.95, 0.95, 0.12, 14, "cream")
        b.prism((0.0, 0.2, H + 0.3), 0.85, 0.85, 0.42, 14, "plaster", smooth=True)
        b.ellipsoid((0.0, 0.2, H + 0.7), (0.85, 0.85, 0.82), "stone_light" if tier == 1 else "roof_red", rings=6, segs=14, smooth=True)
        b.prism((0.0, 0.2, H + 1.45), 0.05, 0.0, 0.5, 6, "gold")
        b.ellipsoid((0.0, 0.2, H + 1.45), (0.1, 0.1, 0.1), "gold", rings=3, segs=6, smooth=True)
    if tier == 2:
        # wind-catcher tower with open slots
        b.box((-W / 2 + 0.55, D / 2 - 0.5, H + 0.7), (0.7, 0.7, 1.3), "plaster")
        for k in range(3):
            b.box((-W / 2 + 0.55, D / 2 - 0.5 - 0.36, H + 0.55 + k * 0.4), (0.4, 0.04, 0.2), "black")
        b.pyramid(H + 1.35, H + 1.8, (0.9, 0.9), "cream", centre=(-W / 2 + 0.55, D / 2 - 0.5))
    return finish_model(b, "house_sahrabad_%d" % tier, bevel=0.022, wobble=0.012, seed=61 + tier)


MAKERS = {"skarhold": skarhold, "valmont": valmont, "sahrabad": sahrabad}


def main():
    wanted = sys.argv[1:] or list(MAKERS.keys())
    os.makedirs(OUT, exist_ok=True)
    for civ in wanted:
        for tier in range(3):
            reset_scene()
            obj = MAKERS[civ](tier)
            tris, verts = mesh_stats(obj)
            print("STATS %s tier %d tris=%d verts=%d" % (civ, tier, tris, verts))
            export_glb([obj], os.path.join(OUT, "house_%s_%d.glb" % (civ, tier)))


main()
