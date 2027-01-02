"""Models the civilization gatehouses (4 m opening between two piers, 8 m x 2 m, tiers 0-2) and bridge pieces (4 m x 4 m,
deck along Godot z) in Blender. The gate leaves stay code-built so they can swing.
Run: /tmp/blend_venv/bin/python tools/packs/build_gates_bridges.py
Writes assets/models/arch/gate_<civ>_<tier>.glb and bridge_<civ>_<tier>.glb."""
import bpy, bmesh, math, os, sys, random
from mathutils import Vector, Matrix
sys.path.insert(0, os.path.dirname(__file__))
from build_yurt import noise_tex, mat, new_obj, lathe, box, torus, export

def uvproject(bm, scale=0.5):
    uv = bm.loops.layers.uv.verify()
    for f in bm.faces:
        n = f.normal; ax = max(range(3), key=lambda i: abs(n[i]))
        for l in f.loops:
            p = l.vert.co
            l[uv].uv = ((p.y, p.z) if ax == 0 else ((p.x, p.z) if ax == 1 else (p.x, p.y)))
            l[uv].uv = (l[uv].uv[0] * scale, l[uv].uv[1] * scale)

def cyl(bm, x, y, z0, z1, r0, r1=None, seg=10):
    bmesh.ops.create_cone(bm, cap_ends=True, radius1=r0, radius2=r0 if r1 is None else r1, depth=z1 - z0, segments=seg, matrix=Matrix.Translation((x, y, (z0 + z1) / 2)))

def rbox(bm, cx, cy, cz, sx, sy, sz, rz=0.0):
    bmesh.ops.create_cube(bm, size=1.0, matrix=Matrix.Translation((cx, cy, cz)) @ Matrix.Rotation(rz, 4, "Z") @ Matrix.Diagonal((sx, sy, sz, 1)))

def blocks(bm, x0, x1, y, z0, z1, ch, rng, thick=0.12, face=1, bw=0.5):
    """Staggered cut blocks on a wall face (proud of the wall by `thick`)."""
    courses = int((z1 - z0) / ch)
    n = max(2, int(round((x1 - x0) / bw))); w = (x1 - x0) / n
    for c in range(courses):
        off = 0.5 * w if c % 2 else 0
        for i in range(n + (1 if c % 2 else 0)):
            a = max(x0, x0 + i * w - off); b = min(x1, x0 + (i + 1) * w - off)
            if b - a < 0.08: continue
            rbox(bm, (a + b) / 2, y + face * thick / 2, z0 + (c + 0.5) * ch, (b - a) * 0.95, thick, ch * 0.9)

def hip_roof(bm, hx, hy, z0, rise, ov, lift):
    prof = [(hx + ov, hy + ov, z0 + lift), (hx + ov * 0.55, hy + ov * 0.55, z0 + lift * 0.15), (hx * 0.82, hy * 0.82, z0 + rise * 0.30),
            (hx * 0.5, hy * 0.5, z0 + rise * 0.66), (max(hx - hy, 0.1) * 0.85, 0.03, z0 + rise)]
    rings = []
    for a, b, z in prof:
        rings.append([bm.verts.new(v) for v in ((-a, -b, z), (a, -b, z), (a, b, z), (-a, b, z))])
    for k in range(len(prof) - 1):
        for i in range(4):
            j = (i + 1) % 4
            bm.faces.new((rings[k][i], rings[k][j], rings[k + 1][j], rings[k + 1][i]))
    bm.faces.new(rings[0][::-1])
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)

def cone_roof(bm, r, z0, h, seg=16, ov=0.12):
    prof = [(r + ov, z0), (r + ov * 0.4, z0 + 0.05), (r * 0.7, z0 + h * 0.4), (r * 0.36, z0 + h * 0.75), (0.02, z0 + h)]
    lb = lathe(prof, seg)
    return lb

def finish(objs, name, bm, m, proj=True):
    if proj: uvproject(bm)
    objs.append(new_obj(name, bm, m))

# ---------------------------------------------------------------- gates
def gate(civ, tier):
    bpy.ops.wm.read_factory_settings(use_empty=True)
    rng = random.Random(tier + len(civ) * 7)
    objs = []
    H = 3.4 + 0.3 * tier
    tag = civ[0]
    def M(n, rgb, seed, streak=False, rough=0.85, var=0.12): return mat(n, rgb, noise_tex(n + tag, rgb, var, seed=seed, streak=streak), rough)
    gold = mat("Gold", (0.85, 0.65, 0.2), None, 0.35)
    if civ == "chinese":
        stone = M("Stone", (0.66, 0.65, 0.62), 61); plaster = M("Plaster", (0.90, 0.88, 0.82), 62, var=0.05); red = M("Lacquer", (0.62, 0.10, 0.08), 63, True, 0.45, 0.06)
        tile = M("Tile", (0.16, 0.19, 0.20), 64, True, 0.5, 0.08); wood = M("Wood", (0.30, 0.20, 0.12), 65, True, 0.7, 0.2)
        bm = bmesh.new()
        for s in (-1, 1):
            rbox(bm, s * 3.0, 0, 0.3, 1.7, 2.0, 0.6)
            blocks(bm, s * 3.0 - 0.85, s * 3.0 + 0.85, -1.0, 0.0, 0.6, 0.2, rng, 0.05, -1)
            rbox(bm, s * 3.6, 0, 0.3, 1.0, 1.8, 0.6)
        finish(objs, "Base", bm, stone)
        bm = bmesh.new()
        for s in (-1, 1):
            rbox(bm, s * 3.0, 0, 0.6 + (H - 0.6) / 2, 1.3, 1.5, H - 0.6)
            rbox(bm, s * 3.0, 0, H + 0.05, 1.5, 1.7, 0.16)
        rbox(bm, 0, 0, H + 0.55, 6.6, 1.5, 0.9)
        finish(objs, "Plaster", bm, plaster)
        bm = bmesh.new()
        for s in (-1, 1):
            for y in (-0.82, 0.82): cyl(bm, s * 3.0 + s * 0.0, y, 0.6, H, 0.11, 0.1, 10); rbox(bm, s * 3.0, y, 0.7, 0.32, 0.32, 0.2)
        rbox(bm, 0, 0, H + 0.12, 6.9, 1.6, 0.22); rbox(bm, 0, -0.82, H + 0.55, 6.6, 0.12, 0.12); rbox(bm, 0, 0.82, H + 0.55, 6.6, 0.12, 0.12)
        for x in range(-3, 4): cyl(bm, x * 1.0, -0.82, H + 0.2, H + 0.95, 0.06, 0.06, 8); cyl(bm, x * 1.0, 0.82, H + 0.2, H + 0.95, 0.06, 0.06, 8)
        finish(objs, "Posts", bm, red)
        bm = bmesh.new()
        for x in range(-2, 3):
            for y in (-0.76, 0.76):
                rbox(bm, x * 1.2, y, H + 0.55, 0.62, 0.05, 0.5)
        finish(objs, "Windows", bm, wood)
        bm = bmesh.new(); hip_roof(bm, 3.5, 1.05, H + 1.0, 1.0 + 0.2 * tier, 0.55, 0.22); finish(objs, "Roof", bm, tile)
        if tier >= 1:
            bm = bmesh.new(); hip_roof(bm, 2.3, 0.75, H + 2.0 + 0.2 * tier, 0.75, 0.4, 0.16); rbox(bm, 0, 0, H + 1.95 + 0.2 * tier, 3.6, 1.0, 0.9); finish(objs, "Roof2", bm, tile)
        bm = bmesh.new()
        for s in (-1, 1):
            bmesh.ops.create_uvsphere(bm, u_segments=10, v_segments=6, radius=0.11, matrix=Matrix.Translation((s * 3.55, 0, H + 1.55 + 0.4 * tier)))
            if tier >= 2:
                bmesh.ops.create_uvsphere(bm, u_segments=10, v_segments=6, radius=0.16, matrix=Matrix.Translation((s * 1.2, -1.0, H - 0.2)) @ Matrix.Diagonal((1, 1, 1.3, 1)))
        finish(objs, "Finials", bm, gold)
    elif civ == "mongol":
        wood = M("Wood", (0.36, 0.24, 0.14), 71, True, 0.75, 0.22); dark = M("WoodD", (0.22, 0.14, 0.08), 72, True, 0.8, 0.2)
        felt = M("Felt", (0.86, 0.82, 0.72), 73, var=0.1); blue = M("Blue", (0.10, 0.28, 0.45), 74, var=0.08); rope = M("Rope", (0.30, 0.22, 0.14), 75, True, 0.9, 0.3)
        horn = M("Horn", (0.92, 0.88, 0.78), 76, var=0.05); stone = M("Stone", (0.5, 0.47, 0.42), 77, var=0.2)
        bm = bmesh.new()
        for s in (-1, 1):
            for k, (dx, dy) in enumerate(((-0.3, -0.1), (0.0, 0.18), (0.3, -0.1))):
                cyl(bm, s * 3.0 + dx, dy, 0.0, H + 0.4 + 0.22 * (k % 2) + 0.2 * tier, 0.2, 0.17, 9)
                bmesh.ops.create_cone(bm, cap_ends=True, radius1=0.17, radius2=0.0, depth=0.4, segments=9, matrix=Matrix.Translation((s * 3.0 + dx, dy, H + 0.6 + 0.22 * (k % 2) + 0.2 * tier)))
        rbox(bm, 0, 0, H + 0.15, 6.9, 0.42, 0.42); rbox(bm, 0, 0, H - 0.5, 6.4, 0.3, 0.26)
        if tier >= 1: rbox(bm, 0, 0, H + 0.75, 6.0, 0.3, 0.3)
        finish(objs, "Logs", bm, wood)
        bm = bmesh.new()
        for s in (-1, 1):
            rbox(bm, s * 3.0, 0, 0.12, 1.5, 1.6, 0.24)
            for z in (0.7, 1.4, 2.3): rbox(bm, s * 3.0, 0, z, 1.0, 1.0, 0.0) if False else None
        finish(objs, "Footing", bm, stone)
        bm = bmesh.new()
        for s in (-1, 1):
            for z in (0.7, 1.5, 2.4):
                for k in range(-2, 3): pass
                torus(bm, 0.36, 0.028, z, 20, 5); bm.verts.ensure_lookup_table()
        # lash rings drawn around each post cluster by translating the torus
        bm.clear()
        for s in (-1, 1):
            for z in (0.7, 1.5, 2.4):
                t = bmesh.new(); torus(t, 0.34, 0.03, z, 18, 5); t.transform(Matrix.Translation((s * 3.0, 0.04, 0))); mesh = bpy.data.meshes.new("t"); t.to_mesh(mesh); t.free(); bm.from_mesh(mesh)
        finish(objs, "Lashing", bm, rope, False)
        bm = bmesh.new()
        for s in (-1, 1):
            bmesh.ops.create_cone(bm, cap_ends=True, radius1=0.15, radius2=0.0, depth=1.3, segments=8,
                                  matrix=Matrix.Translation((s * 1.5, 0, H + 0.95)) @ Matrix.Rotation(-s * 0.45, 4, "Y"))
        finish(objs, "Horns", bm, horn)
        bm = bmesh.new()
        for s in (-1, 1):
            rbox(bm, s * 1.2, -0.24, H - 1.2, 0.7, 0.04, 1.4)
            if tier >= 1: rbox(bm, s * 2.2, -0.24, H - 1.0, 0.5, 0.04, 1.0)
        finish(objs, "Banners", bm, blue)
        bm = bmesh.new()
        rbox(bm, 0, -0.25, H - 0.32, 5.5, 0.04, 0.16)
        for x in (-2.0, -1.0, 0.0, 1.0, 2.0): rbox(bm, x * 1.1, -0.27, H - 0.6, 0.5, 0.03, 0.4)
        finish(objs, "FeltBand", bm, felt)
    elif civ == "turkish":
        stone = M("Stone", (0.82, 0.78, 0.68), 81, var=0.1); stoneD = M("StoneD", (0.66, 0.62, 0.54), 82)
        terra = M("Terra", (0.70, 0.30, 0.18), 83, True, 0.7, 0.1); turq = mat("Turq", (0.10, 0.52, 0.55), None, 0.5); wood = M("Wood", (0.30, 0.20, 0.12), 84, True, 0.7, 0.2)
        R = 0.78; TH = H + 0.7
        bm = bmesh.new()
        for s in (-1, 1):
            for c in range(int(TH / 0.34)):
                n = 20; off = 0.5 if c % 2 else 0
                for i in range(n):
                    a = 2 * math.pi * (i + off) / n
                    rbox(bm, s * 3.0 + R * math.cos(a), R * math.sin(a), 0.17 + c * 0.34, 0.2 * 1.55, 2 * math.pi * R / n * 0.97, 0.33, a)
            rbox(bm, s * 3.0 + s * 0.0, 0, TH + 0.08, 1.9, 1.9, 0.18) if False else None
        finish(objs, "Towers", bm, stone, False)
        bm = bmesh.new()
        for s in (-1, 1):
            bm2 = lathe([(R + 0.16, TH), (R + 0.22, TH + 0.05), (R + 0.22, TH + 0.2), (R + 0.02, TH + 0.2), (R, TH + 0.2)], 24); me = bpy.data.meshes.new("g"); bm2.transform(Matrix.Translation((s * 3.0, 0, 0))); bm2.to_mesh(me); bm2.free(); bm.from_mesh(me)
            for i in range(10):
                a = 2 * math.pi * i / 10; rbox(bm, s * 3.0 + (R + 0.1) * math.cos(a), (R + 0.1) * math.sin(a), TH + 0.4, 0.14, 0.3, 0.3, a)
        rbox(bm, 0, 0, H - 0.2, 5.2, 1.5, 1.0)   # arch block
        rbox(bm, 0, 0, H + 0.4, 5.3, 1.6, 0.2)
        for k in range(9): rbox(bm, -2.4 + k * 0.6, -0.7, H + 0.65, 0.34, 0.2, 0.36)
        for k in range(9): rbox(bm, -2.4 + k * 0.6, 0.7, H + 0.65, 0.34, 0.2, 0.36)
        finish(objs, "Gallery", bm, stone)
        bm = bmesh.new()
        for s in (-1, 1): rbox(bm, s * 3.6, 0, 0.9, 0.9, 1.7, 1.8)
        finish(objs, "Wings", bm, stoneD)
        bm = bmesh.new()
        for s in (-1, 1):
            cone = cone_roof(bm, R, TH + 0.2, 1.6 + 0.2 * tier, 20, 0.16); me = bpy.data.meshes.new("c"); cone.transform(Matrix.Translation((s * 3.0, 0, 0))); cone.to_mesh(me); cone.free(); bm.from_mesh(me)
        finish(objs, "ConeRoofs", bm, terra, False)
        bm = bmesh.new()
        rbox(bm, 0, -0.78, H + 0.2, 5.2, 0.05, 0.16); rbox(bm, 0, -0.78, H - 0.6, 0.06, 0.05, 1.2) if False else None
        for s in (-1, 1): rbox(bm, s * 3.0, 0, TH + 0.0, (R + 0.25) * 2, (R + 0.25) * 2, 0.08) if False else None
        finish(objs, "TurqBand", bm, turq)
    else:  # indian
        sand = M("Sand", (0.76, 0.42, 0.28), 91, var=0.12); cream = M("Cream", (0.91, 0.82, 0.64), 92, var=0.07); sandD = M("SandD", (0.60, 0.34, 0.22), 93)
        red = mat("Red", (0.60, 0.16, 0.10), None, 0.7); wood = M("Wood", (0.30, 0.20, 0.12), 94, True, 0.7, 0.2)
        bm = bmesh.new()
        for s in (-1, 1):
            rbox(bm, s * 3.0, 0, 0.22, 1.9, 2.0, 0.44)
            rbox(bm, s * 3.0, 0, 0.44 + (H + 0.2) / 2, 1.5, 1.6, H + 0.2)
            rbox(bm, s * 3.0, 0, H + 0.74, 1.8, 1.9, 0.2)
            blocks(bm, s * 3.0 - 0.75, s * 3.0 + 0.75, -0.8, 0.44, H + 0.6, 0.3, rng, 0.05, -1, 0.5)
            rbox(bm, s * 3.7, 0, 0.7, 0.8, 1.7, 1.4)
        rbox(bm, 0, 0, H + 0.2, 5.2, 1.5, 0.7); rbox(bm, 0, 0, H + 0.66, 5.4, 1.7, 0.16)
        finish(objs, "Bastions", bm, sand)
        bm = bmesh.new()
        for s in (-1, 1): rbox(bm, s * 3.0, -0.82, H * 0.6, 1.5, 0.06, 0.16); rbox(bm, s * 3.0, -0.82, 0.9, 1.5, 0.06, 0.12)
        for k in range(11): rbox(bm, -2.5 + k * 0.5, -0.86, H + 0.95, 0.28, 0.12, 0.42 + 0.0)
        for k in range(11):
            pass
        finish(objs, "Bands", bm, cream)
        bm = bmesh.new()
        for s in (-1, 1):
            for dx in (-0.4, 0.4):
                for dy in (-0.4, 0.4): cyl(bm, s * 3.0 + dx, dy, H + 0.84, H + 1.7, 0.07, 0.07, 8)
            rbox(bm, s * 3.0, 0, H + 1.74, 1.2, 1.2, 0.08)
            dome = lathe([(0.0, H + 1.78), (0.5, H + 1.78), (0.56, H + 1.9), (0.5, H + 2.05), (0.34, H + 2.3), (0.15, H + 2.5), (0.001, H + 2.62)], 20)
            me = bpy.data.meshes.new("d"); dome.transform(Matrix.Translation((s * 3.0, 0, 0))); dome.to_mesh(me); dome.free(); bm.from_mesh(me)
        finish(objs, "Chhatris", bm, cream, False)
        if tier >= 1:
            bm = bmesh.new()
            rbox(bm, 0, -1.05, H + 0.35, 1.5, 0.7, 0.14)
            for dx in (-0.6, -0.2, 0.2, 0.6): cyl(bm, dx, -1.33, H + 0.4, H + 1.0, 0.04, 0.04, 6)
            rbox(bm, 0, -1.33, H + 1.0, 1.5, 0.1, 0.08)
            finish(objs, "Balcony", bm, sandD)
        if tier >= 2:
            bm = bmesh.new()
            for s in (-1, 1):
                for k in range(3): bmesh.ops.create_uvsphere(bm, u_segments=8, v_segments=5, radius=0.07, matrix=Matrix.Translation((s * (1.2 + k * 0.6), -0.9, H + 0.66)))
            finish(objs, "Crests", bm, red)
    bm = None
    return objs

# ---------------------------------------------------------------- bridges (deck along y, 4 m wide x 4 m long)
def bridge(civ, tier):
    bpy.ops.wm.read_factory_settings(use_empty=True)
    rng = random.Random(tier + len(civ))
    objs = []; tag = civ[0] + "b"
    def M(n, rgb, seed, streak=False, rough=0.85, var=0.12): return mat(n, rgb, noise_tex(n + tag, rgb, var, seed=seed, streak=streak), rough)
    gold = mat("Gold", (0.85, 0.65, 0.2), None, 0.35)
    TOP = 0.46
    if civ == "chinese":
        stone = M("Stone", (0.70, 0.69, 0.65), 101); wood = M("Wood", (0.42, 0.28, 0.16), 102, True, 0.7, 0.2); red = M("Lacquer", (0.62, 0.10, 0.08), 103, True, 0.45, 0.06)
        bm = bmesh.new()
        rbox(bm, 0, 0, TOP - 0.13, 3.7, 4.0, 0.26)
        for s in (-1, 1): rbox(bm, s * 1.92, 0, TOP - 0.05, 0.2, 4.0, 0.36)
        for s in (-1, 1): [cyl(bm, s * 1.72, y, -0.75, 0.2, 0.18, 0.2, 8) for y in (-1.5, 1.5)]
        finish(objs, "Frame", bm, stone)
        bm = bmesh.new()
        for i in range(12): rbox(bm, 0, -1.83 + i * 0.333, TOP + 0.02, 3.4, 0.3, 0.05)
        finish(objs, "Planks", bm, wood)
        bm = bmesh.new()
        for s in (-1, 1):
            for y in (-1.85, -0.62, 0.62, 1.85): cyl(bm, s * 1.85, y, TOP, TOP + 0.95, 0.06, 0.055, 8)
            rbox(bm, s * 1.85, 0, TOP + 0.95, 0.1, 4.0, 0.08); rbox(bm, s * 1.85, 0, TOP + 0.55, 0.05, 4.0, 0.05); rbox(bm, s * 1.85, 0, TOP + 0.18, 0.05, 4.0, 0.05)
        finish(objs, "Rails", bm, red)
        bm = bmesh.new()
        for s in (-1, 1):
            for y in (-1.85, 1.85): bmesh.ops.create_uvsphere(bm, u_segments=8, v_segments=5, radius=0.09 + 0.02 * tier, matrix=Matrix.Translation((s * 1.85, y, TOP + 1.07)))
        finish(objs, "Finials", bm, gold)
    elif civ == "mongol":
        wood = M("Wood", (0.40, 0.27, 0.15), 111, True, 0.75, 0.22); dark = M("WoodD", (0.25, 0.16, 0.09), 112, True, 0.8, 0.2); rope = M("Rope", (0.32, 0.24, 0.15), 113, True, 0.9, 0.3)
        stone = M("Stone", (0.5, 0.47, 0.42), 114, var=0.2)
        bm = bmesh.new()
        for i in range(13):
            y = -1.85 + i * 0.308
            bmesh.ops.create_cone(bm, cap_ends=True, radius1=0.16, radius2=0.155, depth=3.9 + (i % 3) * 0.05, segments=9, matrix=Matrix.Translation((0, y, TOP - 0.1)) @ Matrix.Rotation(math.pi / 2, 4, "Y"))
        finish(objs, "Deck", bm, wood)
        bm = bmesh.new()
        for s in (-1, 1):
            bmesh.ops.create_cone(bm, cap_ends=True, radius1=0.2, radius2=0.2, depth=4.0, segments=9, matrix=Matrix.Translation((s * 1.2, 0, TOP - 0.4)) @ Matrix.Rotation(math.pi / 2, 4, "X"))
            for y in (-1.7, 0.0, 1.7): cyl(bm, s * 1.92, y, TOP - 0.2, TOP + 0.9 + 0.05 * (y > 0), 0.085, 0.07, 7)
            bmesh.ops.create_cone(bm, cap_ends=True, radius1=0.07, radius2=0.07, depth=4.0, segments=7, matrix=Matrix.Translation((s * 1.92, 0, TOP + 0.85)) @ Matrix.Rotation(math.pi / 2, 4, "X"))
            bmesh.ops.create_cone(bm, cap_ends=True, radius1=0.055, radius2=0.055, depth=4.0, segments=7, matrix=Matrix.Translation((s * 1.92, 0, TOP + 0.45)) @ Matrix.Rotation(math.pi / 2, 4, "X"))
        finish(objs, "Frame", bm, dark)
        bm = bmesh.new()
        for s in (-1, 1):
            for y in (-1.7, 0.0, 1.7):
                for z in (TOP + 0.4, TOP + 0.8):
                    t = bmesh.new(); torus(t, 0.1, 0.02, 0, 12, 5); t.transform(Matrix.Translation((s * 1.92, y, z)) @ Matrix.Rotation(math.pi / 2, 4, "X") * 1 if False else Matrix.Translation((s * 1.92, y, z)))
                    me = bpy.data.meshes.new("t"); t.to_mesh(me); t.free(); bm.from_mesh(me)
        finish(objs, "Lashing", bm, rope, False)
        bm = bmesh.new()
        for s in (-1, 1):
            for y in (-1.6, 1.6): rbox(bm, s * 1.3, y, 0.05, 1.0, 0.8, 0.4)
        finish(objs, "Abutments", bm, stone)
    elif civ == "turkish":
        stone = M("Stone", (0.82, 0.78, 0.68), 121, var=0.1); stoneD = M("StoneD", (0.66, 0.62, 0.54), 122); turq = mat("Turq", (0.10, 0.52, 0.55), None, 0.5)
        bm = bmesh.new()
        rbox(bm, 0, 0, TOP - 0.14, 3.6, 4.0, 0.28)
        for s in (-1, 1): rbox(bm, s * 1.82, 0, TOP + 0.3, 0.3, 4.0, 0.6)
        for s in (-1, 1): blocks(bm, -2.0, 2.0, s * 1.2 - 0.0, 0.0, 0.0, 0.3, rng) if False else None
        finish(objs, "Deck", bm, stone)
        bm = bmesh.new()  # arch ring beneath, both faces
        for s in (-1, 1):
            for k in range(11):
                t = math.pi * (k + 0.5) / 11
                rbox(bm, s * 1.82 * 0 + 0, 0, 0, 0, 0, 0) if False else None
        for y in (-1.3, 1.3):
            pass
        # arch under the deck along x: spans the 4 m width, visible on both long faces (x = +-1.9)
        for s in (-1, 1):
            for k in range(13):
                t = math.pi * (k + 0.5) / 13
                rbox(bm, s * 1.92, -math.cos(t) * 1.55, TOP - 0.3 - 0.0 + math.sin(t) * 0.0 - 0.15 - (1 - math.sin(t)) * 0.0 + math.sin(t) * 0.0, 0.14, 0.4, 0.3, 0)
        finish(objs, "Arch", bm, stoneD)
        bm = bmesh.new()
        for s in (-1, 1): rbox(bm, s * 1.82, 0, TOP + 0.62, 0.34, 4.0, 0.08)
        finish(objs, "Caps", bm, turq)
        bm = bmesh.new()
        for s in (-1, 1):
            for y in (-1.95, 1.95):
                cyl(bm, s * 1.82, y, TOP + 0.6, TOP + 1.15 + 0.15 * tier, 0.14, 0.12, 8); bmesh.ops.create_cone(bm, cap_ends=True, radius1=0.17, radius2=0.0, depth=0.3, segments=8, matrix=Matrix.Translation((s * 1.82, y, TOP + 1.3 + 0.15 * tier)))
        finish(objs, "Pillars", bm, stone)
    else:
        sand = M("Sand", (0.76, 0.42, 0.28), 131, var=0.12); cream = M("Cream", (0.91, 0.82, 0.64), 132, var=0.07); sandD = M("SandD", (0.60, 0.34, 0.22), 133)
        bm = bmesh.new()
        for i in range(4): rbox(bm, 0, -1.5 + i * 1.0, TOP - 0.12, 3.7, 0.97, 0.24)
        for s in (-1, 1): [rbox(bm, s * 1.3, y, -0.2, 0.7, 0.9, 0.9) for y in (-1.5, 1.5)]
        finish(objs, "Slabs", bm, sand)
        bm = bmesh.new()
        for s in (-1, 1):
            rbox(bm, s * 1.85, 0, TOP + 0.1, 0.22, 4.0, 0.2); rbox(bm, s * 1.85, 0, TOP + 0.85, 0.16, 4.0, 0.1)
            for k in range(14): cyl(bm, s * 1.85, -1.82 + k * 0.28, TOP + 0.18, TOP + 0.85, 0.035, 0.035, 6)
        finish(objs, "Balustrade", bm, cream)
        bm = bmesh.new()
        for s in (-1, 1):
            for y in (-1.9, 1.9):
                rbox(bm, s * 1.85, y, TOP + 0.2, 0.34, 0.34, 0.3); cyl(bm, s * 1.85, y, TOP + 0.35, TOP + 1.4, 0.08, 0.07, 8)
                rbox(bm, s * 1.85, y, TOP + 1.42, 0.3, 0.3, 0.07)
                dome = lathe([(0.0, TOP + 1.46), (0.24, TOP + 1.46), (0.26, TOP + 1.54), (0.2, TOP + 1.68), (0.1, TOP + 1.8 + 0.1 * tier), (0.001, TOP + 1.9 + 0.15 * tier)], 14)
                me = bpy.data.meshes.new("d"); dome.transform(Matrix.Translation((s * 1.85, y, 0))); dome.to_mesh(me); dome.free(); bm.from_mesh(me)
        finish(objs, "Chhatris", bm, cream, False)
    return objs

if __name__ == "__main__":
    only = [a for a in sys.argv[sys.argv.index("--") + 1:]] if "--" in sys.argv else []
    for civ in ("chinese", "mongol", "turkish", "indian"):
        for tier in range(3):
            if not only or "gate" in only: export(gate(civ, tier), f"gate_{civ}_{tier}")
            if not only or "bridge" in only: export(bridge(civ, tier), f"bridge_{civ}_{tier}")
