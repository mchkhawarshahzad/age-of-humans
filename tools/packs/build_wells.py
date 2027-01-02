"""Models the four civilization water wells in Blender from real geometry (individually cut stones, turned posts,
tiled roofs, lathe-turned domes). Run: /tmp/blend_venv/bin/python tools/packs/build_wells.py
Writes assets/models/arch/well_<civ>_0.glb (footprint 2x2 cells = 4 m, front on Godot +z)."""
import bpy, bmesh, math, random, os, sys
from mathutils import Vector, Matrix
sys.path.insert(0, os.path.dirname(__file__))
from build_yurt import noise_tex, mat, new_obj, lathe, box, torus, export

def masonry(bm, radius, z0, courses, ch, sides, rng, stone_w=0.42, depth=0.34):
    """Rings of cut stones; each course is offset half a stone from the one below."""
    for c in range(courses):
        n = max(sides, int(2 * math.pi * radius / stone_w))
        if sides: n = (n // sides) * sides
        off = 0.5 if c % 2 else 0.0
        for i in range(n):
            a = 2 * math.pi * (i + off) / n
            w = 2 * math.pi * radius / n * 0.96
            h = ch * rng.uniform(0.9, 0.98)
            box(bm, Vector((radius * math.cos(a), radius * math.sin(a), z0 + c * ch + h / 2)), (depth * rng.uniform(0.95, 1.05), w, h), a)

def bevel(o, width=0.015):
    bpy.context.view_layer.objects.active = o
    m = o.modifiers.new("b", "BEVEL"); m.width = width; m.segments = 1; m.limit_method = "ANGLE"
    bpy.ops.object.modifier_apply(modifier=m.name)

def pyramid_roof(bm, half, z, rise, overhang, segs=4, yaw=0.0, lift=0.0):
    """Hipped roof with upswept eaves: ring of (radius, height) profile, 4 or n sides."""
    prof = [(half + overhang, z + lift), (half + overhang * 0.6, z + lift * 0.3), (half * 0.62, z + rise * 0.30), (half * 0.30, z + rise * 0.68), (0.03, z + rise)]
    rings = []
    for r, h in prof:
        rings.append([bm.verts.new((r * math.cos(yaw + 2 * math.pi * (i + 0.5) / segs) * (1.414 if segs == 4 else 1.0),
                                     r * math.sin(yaw + 2 * math.pi * (i + 0.5) / segs) * (1.414 if segs == 4 else 1.0), h)) for i in range(segs)])
    for k in range(len(prof) - 1):
        for i in range(segs):
            j = (i + 1) % segs
            bm.faces.new((rings[k][i], rings[k][j], rings[k + 1][j], rings[k + 1][i]))
    return rings

def post(bm, x, y, z0, z1, r=0.07, sides=10):
    bmesh.ops.create_cone(bm, cap_ends=True, radius1=r, radius2=r * 0.9, depth=z1 - z0, segments=sides, matrix=Matrix.Translation((x, y, (z0 + z1) / 2)))

def base(civ):
    bpy.ops.wm.read_factory_settings(use_empty=True)
    return random.Random(hash(civ) & 0xffff)

def M(name, rgb, seed, streak=False, rough=0.85, var=0.12):
    return mat(name, rgb, noise_tex(name + civ_tag[0], rgb, var, seed=seed, streak=streak), rough)
civ_tag = [""]

def water_and_shaft(objs, inner_r, top_z, waterm, darkm):
    bm = lathe([(inner_r, top_z), (inner_r * 0.98, top_z - 0.5), (inner_r * 0.94, top_z - 0.95), (0.001, top_z - 0.95)], 28)
    objs.append(new_obj("Shaft", bm, darkm))
    bm = lathe([(inner_r * 0.95, top_z - 0.55), (0.001, top_z - 0.55)], 28)
    objs.append(new_obj("Water", bm, waterm))

def chinese():
    rng = base("chinese"); civ_tag[0] = "c"; objs = []
    stone = M("Stone", (0.74, 0.72, 0.66), 21); stone2 = M("StoneD", (0.52, 0.50, 0.46), 22); red = M("Lacquer", (0.62, 0.10, 0.08), 23, True, 0.45, 0.06)
    tile = M("Tile", (0.27, 0.30, 0.32), 24, True, 0.5, 0.08); gold = mat("Gold", (0.85, 0.65, 0.2), None, 0.35)
    wood = M("Wood", (0.33, 0.21, 0.12), 25, True, 0.7, 0.2); water = mat("Water", (0.10, 0.30, 0.40), None, 0.15); dark = mat("Dark", (0.03, 0.04, 0.04), None, 1)
    bm = bmesh.new(); masonry(bm, 0.78, 0.18, 3, 0.2, 0, rng, 0.34, 0.3); objs.append(new_obj("Ring", bm, stone))
    bm = lathe([(1.18, 0.0), (1.2, 0.12), (1.0, 0.14), (0.0, 0.14)], 32); objs.append(new_obj("Step", bm, stone2))
    bm = lathe([(0.92, 0.78), (0.95, 0.83), (0.95, 0.9), (0.60, 0.9), (0.60, 0.78)], 32); objs.append(new_obj("Coping", bm, stone))
    water_and_shaft(objs, 0.60, 0.78, water, dark)
    bm = bmesh.new()
    for sx in (-1, 1):
        for sy in (-1, 1):
            post(bm, sx * 1.02, sy * 1.02, 0.14, 2.35, 0.075)
            bmesh.ops.create_cube(bm, size=1.0, matrix=Matrix.Translation((sx * 1.02, sy * 1.02, 0.2)) @ Matrix.Diagonal((0.2, 0.2, 0.12, 1)))
    for sx in (-1, 1):
        box(bm, Vector((sx * 1.02, 0, 2.3)), (0.1, 2.16, 0.12)); box(bm, Vector((0, sx * 1.02, 2.3)), (2.16, 0.1, 0.12))
        box(bm, Vector((sx * 1.02, 0, 1.6)), (0.05, 2.0, 0.06)); box(bm, Vector((0, sx * 1.02, 1.6)), (2.0, 0.05, 0.06))
    objs.append(new_obj("Posts", bm, red))
    bm = bmesh.new()
    # windlass between two posts, crank handle
    bmesh.ops.create_cone(bm, cap_ends=True, radius1=0.07, radius2=0.07, depth=2.1, segments=10, matrix=Matrix.Translation((0, 0, 1.75)) @ Matrix.Rotation(math.pi / 2, 4, "X"))
    box(bm, Vector((0.0, 1.12, 1.75)), (0.5, 0.05, 0.05)); box(bm, Vector((0.24, 1.14, 1.75)), (0.05, 0.05, 0.3))
    objs.append(new_obj("Windlass", bm, wood))
    bm = bmesh.new(); rings = pyramid_roof(bm, 1.18, 2.36, 0.95, 0.42, 4, math.pi / 4, 0.16); objs.append(new_obj("Roof", bm, tile))
    bm = bmesh.new()
    for i in range(4):  # ridge ribs
        a = math.pi / 4 + i * math.pi / 2 + math.pi / 4
        for s in range(8):
            t0, t1 = s / 8, (s + 1) / 8
            r = lambda t: 1.6 * (1 - t) + 0.05
            box(bm, Vector((r((t0 + t1) / 2) * math.cos(a) * 0.72, r((t0 + t1) / 2) * math.sin(a) * 0.72, 2.36 + 0.16 + 0.8 * ((t0 + t1) / 2) ** 1.4 * 0.95 + (0.0))), (0.22, 0.05, 0.05), a)
    bmesh.ops.create_uvsphere(bm, u_segments=10, v_segments=6, radius=0.1, matrix=Matrix.Translation((0, 0, 3.4)))
    bmesh.ops.create_cone(bm, cap_ends=True, radius1=0.05, radius2=0.0, depth=0.25, segments=8, matrix=Matrix.Translation((0, 0, 3.55)))
    objs.append(new_obj("Ridge", bm, gold))
    return objs

def mongol():
    rng = base("mongol"); civ_tag[0] = "m"; objs = []
    stone = M("Stone", (0.55, 0.52, 0.47), 31, var=0.2); wood = M("Wood", (0.36, 0.24, 0.14), 32, True, 0.75, 0.22)
    hide = M("Hide", (0.50, 0.38, 0.26), 33, False, 0.9, 0.18); felt = M("Felt", (0.80, 0.76, 0.66), 34, False, 0.95, 0.12)
    rope = M("Rope", (0.30, 0.22, 0.14), 35, True, 0.9, 0.3); water = mat("Water", (0.10, 0.30, 0.40), None, 0.15); dark = mat("Dark", (0.03, 0.04, 0.04), None, 1)
    bm = bmesh.new(); masonry(bm, 0.62, 0.0, 3, 0.2, 0, rng, 0.42, 0.34); objs.append(new_obj("Ring", bm, stone))
    bm = bmesh.new()
    for i in range(22):  # loose stones around the collar
        a = rng.uniform(0, 2 * math.pi); r = rng.uniform(0.95, 1.2); s = rng.uniform(0.14, 0.26)
        bmesh.ops.create_icosphere(bm, subdivisions=1, radius=s, matrix=Matrix.Translation((r * math.cos(a), r * math.sin(a), s * 0.4)) @ Matrix.Diagonal((1, rng.uniform(0.8, 1.2), 0.6, 1)))
    objs.append(new_obj("Rubble", bm, stone))
    water_and_shaft(objs, 0.46, 0.6, water, dark)
    bm = bmesh.new()  # sweep (shadoof): forked post, long pole, counterweight
    post(bm, 1.25, -0.25, 0.0, 2.3, 0.09, 7); post(bm, 1.25, 0.25, 0.0, 2.3, 0.09, 7); box(bm, Vector((1.25, 0, 1.9)), (0.1, 0.6, 0.08))
    bmesh.ops.create_cone(bm, cap_ends=True, radius1=0.055, radius2=0.04, depth=4.6, segments=8,
                          matrix=Matrix.Translation((0.55, 0, 2.15)) @ Matrix.Rotation(math.pi / 2, 4, "Y") @ Matrix.Rotation(0, 4, "X"))
    box(bm, Vector((0.0, 0, 1.78)), (0.08, 0.08, 0.08))
    objs.append(new_obj("Sweep", bm, wood))
    bm = bmesh.new()
    bmesh.ops.create_icosphere(bm, subdivisions=2, radius=0.28, matrix=Matrix.Translation((2.75, 0, 2.0)) @ Matrix.Diagonal((1, 1, 1.05, 1)))
    objs.append(new_obj("Counterweight", bm, stone))
    bm = bmesh.new()  # lashing and bucket rope
    post(bm, -1.05, 0, 0.85, 2.15, 0.012, 5); torus(bm, 0.07, 0.016, 2.1, 16, 5)
    bmesh.ops.create_cone(bm, cap_ends=True, radius1=0.02, radius2=0.02, depth=0.25, segments=5, matrix=Matrix.Translation((1.25, 0, 2.05)) @ Matrix.Rotation(math.pi / 2, 4, "X"))
    objs.append(new_obj("Rope", bm, rope))
    bm = lathe([(0.17, 0.65), (0.20, 0.95), (0.21, 1.02), (0.185, 1.02), (0.16, 0.95), (0.13, 0.66), (0.001, 0.65)], 14)
    bm.transform(Matrix.Translation((-1.05, 0, 0.0))); objs.append(new_obj("Bucket", bm, hide))
    bm = bmesh.new()  # hollowed-log trough on two legs with a felt blanket over one end
    box(bm, Vector((-0.6, 1.3, 0.22)), (1.5, 0.42, 0.34)); box(bm, Vector((-0.6, 1.3, 0.05)), (0.2, 0.36, 0.1)); box(bm, Vector((-1.1, 1.3, 0.1)), (0.14, 0.4, 0.2)); box(bm, Vector((-0.1, 1.3, 0.1)), (0.14, 0.4, 0.2))
    objs.append(new_obj("Trough", bm, wood))
    bm = bmesh.new(); box(bm, Vector((-0.6, 1.3, 0.405)), (1.3, 0.3, 0.02)); objs.append(new_obj("TroughWater", bm, water))
    bm = bmesh.new(); box(bm, Vector((-1.5, -0.95, 0.09)), (0.9, 0.6, 0.18)); objs.append(new_obj("FeltMat", bm, felt))
    for o in objs: bevel(o, 0.01)
    return objs

def turkish():
    rng = base("turkish"); civ_tag[0] = "t"; objs = []
    stone = M("Stone", (0.82, 0.78, 0.68), 41, var=0.1); stone2 = M("StoneD", (0.66, 0.62, 0.54), 42)
    lead = M("Lead", (0.42, 0.46, 0.48), 43, True, 0.5, 0.08); turq = mat("Turq", (0.10, 0.52, 0.55), None, 0.5); gold = mat("Gold", (0.85, 0.65, 0.2), None, 0.35)
    water = mat("Water", (0.10, 0.30, 0.40), None, 0.15); dark = mat("Dark", (0.03, 0.04, 0.04), None, 1); iron = mat("Iron", (0.12, 0.12, 0.13), None, 0.5)
    bm = lathe([(1.3, 0.0), (1.3, 0.12), (1.18, 0.14), (1.18, 0.3), (0.0, 0.3)], 8); bm.transform(Matrix.Rotation(math.pi / 8, 4, "Z")); objs.append(new_obj("Plinth", bm, stone2))
    bm = bmesh.new()
    for c in range(4):
        n = 8 * 3; off = 0.5 if c % 2 else 0
        for i in range(n):
            a = 2 * math.pi * (i + off) / n; r = 0.9
            box(bm, Vector((r * math.cos(a), r * math.sin(a), 0.3 + c * 0.17 + 0.085)), (0.3, 2 * math.pi * r / n * 0.97, 0.16), a)
    objs.append(new_obj("Ring", bm, stone))
    bm = lathe([(0.78, 0.98), (1.05, 0.98), (1.05, 1.02), (1.02, 1.05), (0.78, 1.05)], 8); objs.append(new_obj("Coping", bm, stone)); objs[-1].rotation_euler.z = math.pi / 8
    water_and_shaft(objs, 0.78, 0.98, water, dark)
    bm = bmesh.new()
    for i in range(8):
        a = 2 * math.pi * i / 8 + math.pi / 8
        x, y = 1.05 * math.cos(a), 1.05 * math.sin(a)
        post(bm, x, y, 1.05, 2.5, 0.065, 12)
        bmesh.ops.create_cone(bm, cap_ends=True, radius1=0.11, radius2=0.09, depth=0.12, segments=12, matrix=Matrix.Translation((x, y, 1.11)))
        bmesh.ops.create_cone(bm, cap_ends=True, radius1=0.09, radius2=0.14, depth=0.16, segments=12, matrix=Matrix.Translation((x, y, 2.52)))
    objs.append(new_obj("Columns", bm, stone))
    bm = bmesh.new()  # pointed arches between columns: torus segments as arc rings
    for i in range(8):
        a0 = 2 * math.pi * i / 8 + math.pi / 8; a1 = a0 + math.pi / 4
        p0 = Vector((1.05 * math.cos(a0), 1.05 * math.sin(a0), 0)); p1 = Vector((1.05 * math.cos(a1), 1.05 * math.sin(a1), 0))
        mid = (p0 + p1) / 2; span = (p1 - p0).length; d = (p1 - p0).normalized()
        pts = []
        for s in range(11):
            t = s / 10; ang = math.pi * t
            x = -math.cos(ang) * span / 2; h = math.sin(ang) ** 0.85 * span * 0.42
            pts.append(mid + d * x + Vector((0, 0, 2.58 + h)))
        for s in range(10):
            a, b = pts[s], pts[s + 1]; c = (a + b) / 2; l = (b - a).length
            ang = math.atan2((b - a).y, (b - a).x)
            tilt = math.asin((b - a).z / l)
            bmesh.ops.create_cube(bm, size=1.0, matrix=Matrix.Translation(c) @ Matrix.Rotation(ang, 4, "Z") @ Matrix.Rotation(-tilt, 4, "Y") @ Matrix.Diagonal((l * 1.05, 0.14, 0.1, 1)))
    objs.append(new_obj("Arches", bm, stone))
    bm = lathe([(1.2, 2.5), (1.22, 2.95), (1.15, 3.0), (1.1, 2.98), (1.1, 2.5)], 8); objs.append(new_obj("Drum", bm, turq)); objs[-1].rotation_euler.z = math.pi / 8
    prof = [(1.12, 3.0), (1.16, 3.08), (1.12, 3.32), (0.98, 3.58), (0.74, 3.82), (0.44, 4.02), (0.2, 4.13), (0.06, 4.18), (0.001, 4.2)]
    bm = lathe(prof, 32); objs.append(new_obj("Dome", bm, lead))
    bm = bmesh.new()
    bmesh.ops.create_cone(bm, cap_ends=True, radius1=0.03, radius2=0.018, depth=0.5, segments=8, matrix=Matrix.Translation((0, 0, 4.4)))
    bmesh.ops.create_uvsphere(bm, u_segments=10, v_segments=6, radius=0.075, matrix=Matrix.Translation((0, 0, 4.3)))
    bmesh.ops.create_uvsphere(bm, u_segments=10, v_segments=6, radius=0.04, matrix=Matrix.Translation((0, 0, 4.58)))
    objs.append(new_obj("Finial", bm, gold))
    bm = bmesh.new(); box(bm, Vector((0, 0.0, 2.0)), (1.9, 0.03, 0.03)); post(bm, 0, 0.9, 1.4, 2.0, 0.01, 4)
    objs.append(new_obj("Chain", bm, iron))
    return objs

def indian():
    rng = base("indian"); civ_tag[0] = "i"; objs = []
    sand = M("Sand", (0.78, 0.55, 0.36), 51, var=0.12); sand2 = M("SandD", (0.62, 0.42, 0.27), 52); cream = M("Cream", (0.90, 0.80, 0.62), 53, var=0.08)
    red = mat("Red", (0.60, 0.16, 0.10), None, 0.7); gold = mat("Gold", (0.85, 0.65, 0.2), None, 0.35); wood = M("Wood", (0.33, 0.21, 0.12), 54, True, 0.7, 0.2)
    water = mat("Water", (0.10, 0.30, 0.40), None, 0.15); dark = mat("Dark", (0.03, 0.04, 0.04), None, 1); rope = M("Rope", (0.36, 0.28, 0.18), 55, True, 0.9, 0.3)
    bm = bmesh.new()  # stepped plinth (3 tiers) of cut sandstone slabs
    for k, (s, z) in enumerate(((3.5, 0.0), (3.1, 0.14), (2.7, 0.28))):
        box(bm, Vector((0, 0, z + 0.07)), (s, s, 0.14))
    objs.append(new_obj("Steps", bm, sand2))
    bm = bmesh.new()  # square well wall: 4 courses of cut blocks
    for c in range(4):
        n = 6; off = 0.5 if c % 2 else 0
        for side in range(4):
            for i in range(n):
                t = ((i + 0.5 + off) / n - 0.5) * 1.6
                if c % 2 and i == n - 1: continue
                cx, cy = (t, -0.8) if side == 0 else ((0.8, t) if side == 1 else ((-t, 0.8) if side == 2 else (-0.8, -t)))
                ang = side * math.pi / 2
                bmesh.ops.create_cube(bm, size=1.0, matrix=Matrix.Translation((cx, cy, 0.42 + c * 0.19 + 0.095)) @ Matrix.Rotation(ang, 4, "Z") @ Matrix.Diagonal((1.6 / n * 0.97, 0.3, 0.18, 1)))
    objs.append(new_obj("Walls", bm, sand))
    bm = bmesh.new()
    for sx, sy, w, d in ((0, -0.86, 2.0, 0.34), (0, 0.86, 2.0, 0.34), (-0.86, 0, 0.34, 1.4), (0.86, 0, 0.34, 1.4)):
        box(bm, Vector((sx, sy, 1.22)), (w, d, 0.07))
    objs.append(new_obj("Coping", bm, cream))
    water_and_shaft(objs, 0.62, 1.2, water, dark)
    bm = bmesh.new()  # four pillars with bracket capitals
    for sx in (-1, 1):
        for sy in (-1, 1):
            x, y = sx * 0.86, sy * 0.86
            bmesh.ops.create_cube(bm, size=1.0, matrix=Matrix.Translation((x, y, 1.33)) @ Matrix.Diagonal((0.3, 0.3, 0.18, 1)))
            post(bm, x, y, 1.42, 2.55, 0.09, 8)
            bmesh.ops.create_cone(bm, cap_ends=True, radius1=0.09, radius2=0.2, depth=0.18, segments=8, matrix=Matrix.Translation((x, y, 2.6)))
            bmesh.ops.create_cube(bm, size=1.0, matrix=Matrix.Translation((x, y, 2.74)) @ Matrix.Diagonal((0.44, 0.44, 0.1, 1)))
    objs.append(new_obj("Pillars", bm, cream))
    bm = bmesh.new()  # eave slab and a chhatri dome
    box(bm, Vector((0, 0, 2.86)), (2.5, 2.5, 0.14)); box(bm, Vector((0, 0, 2.95)), (2.3, 2.3, 0.05))
    for i in range(16):
        a = 2 * math.pi * i / 16; box(bm, Vector((1.2 * math.cos(a) * 0.93, 1.2 * math.sin(a) * 0.93, 3.0)), (0.1, 0.16, 0.08), a)
    objs.append(new_obj("Eave", bm, sand))
    bm = lathe([(0.0, 2.93), (0.78, 2.93), (0.8, 3.02), (0.74, 3.08), (0.78, 3.2), (0.7, 3.5), (0.52, 3.78), (0.3, 3.98), (0.12, 4.1), (0.06, 4.18), (0.001, 4.2)], 24)
    objs.append(new_obj("Dome", bm, cream))
    bm = bmesh.new()
    bmesh.ops.create_cone(bm, cap_ends=True, radius1=0.05, radius2=0.01, depth=0.4, segments=8, matrix=Matrix.Translation((0, 0, 4.4)))
    bmesh.ops.create_uvsphere(bm, u_segments=10, v_segments=6, radius=0.08, matrix=Matrix.Translation((0, 0, 4.22)))
    objs.append(new_obj("Kalash", bm, gold))
    bm = bmesh.new()  # lotus band around the dome base: rounded petals
    for i in range(16):
        a = 2 * math.pi * i / 16
        bmesh.ops.create_uvsphere(bm, u_segments=6, v_segments=4, radius=0.09, matrix=Matrix.Translation((0.66 * math.cos(a), 0.66 * math.sin(a), 3.14)) @ Matrix.Diagonal((1, 1, 1.5, 1)))
    objs.append(new_obj("Lotus", bm, red))
    bm = bmesh.new()  # windlass crossbar + rope
    bmesh.ops.create_cone(bm, cap_ends=True, radius1=0.06, radius2=0.06, depth=1.7, segments=8, matrix=Matrix.Translation((0, 0, 2.3)) @ Matrix.Rotation(math.pi / 2, 4, "X"))
    box(bm, Vector((0, 0.95, 2.3)), (0.04, 0.3, 0.04)); torus(bm, 0.09, 0.02, 2.3, 16, 5)
    objs.append(new_obj("Windlass", bm, wood))
    return objs

if __name__ == "__main__":
    for civ, fn in (("chinese", chinese), ("mongol", mongol), ("turkish", turkish), ("indian", indian)):
        objs = fn()
        for o in objs:
            for p in o.data.polygons: p.use_smooth = p.use_smooth
        export(objs, f"well_{civ}_0")
