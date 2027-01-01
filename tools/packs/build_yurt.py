"""Builds the Mongol ger (yurt) in Blender from real geometry: felt-covered lattice wall, door frame with carved
door, roof poles under a felt roof with panel seams, crown ring with spokes, rope belts, painted trim, platform.
Run: /tmp/blend_venv/bin/python tools/packs/build_yurt.py
Writes assets/models/arch/{house,barracks,keep}_mongol_{0,1,2}.glb (front/door on Godot +z)."""
import bpy, bmesh, math, os, random
import numpy as np
from mathutils import Vector, Matrix
ROOT = os.path.abspath(os.path.join(os.path.dirname(__file__), "..", ".."))
OUT = os.path.join(ROOT, "assets/models/arch")
TEX = "/tmp/yurt_tex"; os.makedirs(TEX, exist_ok=True)

def noise_tex(name, base, var, size=256, seed=1, streak=False):
    from PIL import Image
    rng = np.random.default_rng(seed)
    n = rng.normal(0, 1, (size, size))
    for _ in range(3):
        n = (n + np.roll(n, 1, 0) + np.roll(n, 1, 1) + np.roll(n, -1, 0) + np.roll(n, -1, 1)) / 5
    n = (n - n.min()) / (n.max() - n.min())
    img = np.zeros((size, size, 3))
    for c in range(3): img[..., c] = base[c] * (1 - var + 2 * var * n)
    if streak:
        img *= (0.9 + 0.1 * np.sin(np.arange(size) / size * 2 * math.pi * 24))[None, :, None]
    path = os.path.join(TEX, name + ".png")
    Image.fromarray((np.clip(img, 0, 1) * 255).astype("uint8")).save(path)
    return path

def mat(name, rgb, tex=None, rough=0.9):
    m = bpy.data.materials.new(name); m.use_nodes = True
    b = m.node_tree.nodes["Principled BSDF"]
    b.inputs["Roughness"].default_value = rough; b.inputs["Metallic"].default_value = 0
    if tex:
        t = m.node_tree.nodes.new("ShaderNodeTexImage"); t.image = bpy.data.images.load(tex)
        m.node_tree.links.new(t.outputs["Color"], b.inputs["Base Color"])
    else:
        b.inputs["Base Color"].default_value = (*rgb, 1)
    return m

def new_obj(name, bm, material):
    me = bpy.data.meshes.new(name); bm.to_mesh(me); bm.free()
    o = bpy.data.objects.new(name, me); bpy.context.collection.objects.link(o)
    o.data.materials.append(material)
    for p in o.data.polygons: p.use_smooth = True
    return o

def lathe(profile, seg=40, closed_top=False):
    """revolve [(r, z)...] about Z with UVs (u = angle, v = arclength)."""
    bm = bmesh.new(); uv = bm.loops.layers.uv.new()
    rings = []
    for (r, z) in profile:
        rings.append([bm.verts.new((r * math.cos(2 * math.pi * i / seg), r * math.sin(2 * math.pi * i / seg), z)) for i in range(seg)])
    v_acc = [0.0]
    for k in range(1, len(profile)):
        v_acc.append(v_acc[-1] + math.hypot(profile[k][0] - profile[k - 1][0], profile[k][1] - profile[k - 1][1]))
    for k in range(len(profile) - 1):
        for i in range(seg):
            j = (i + 1) % seg
            f = bm.faces.new((rings[k][i], rings[k][j], rings[k + 1][j], rings[k + 1][i]))
            us = [i / seg * 4, (i + 1) / seg * 4, (i + 1) / seg * 4, i / seg * 4]
            vs = [v_acc[k], v_acc[k], v_acc[k + 1], v_acc[k + 1]]
            for l, u, v in zip(f.loops, us, vs): l[uv].uv = (u, v * 0.5)
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    return bm

def box(bm, centre, size, rot_z=0.0):
    m = Matrix.Translation(centre) @ Matrix.Rotation(rot_z, 4, "Z")
    bmesh.ops.create_cube(bm, size=1.0, matrix=m @ Matrix.Diagonal((size[0], size[1], size[2], 1)))

def torus(bm, radius, tube, z, seg=48, tseg=8):
    for i in range(seg):
        a0 = 2 * math.pi * i / seg; a1 = 2 * math.pi * (i + 1) / seg
        def ring(a):
            return [bm.verts.new(((radius + tube * math.cos(t)) * math.cos(a), (radius + tube * math.cos(t)) * math.sin(a), z + tube * math.sin(t)))
                    for t in [2 * math.pi * k / tseg for k in range(tseg)]]
        if i == 0: first = ring(a0); prev = first
        cur = ring(a1) if i < seg - 1 else first
        for k in range(tseg):
            k2 = (k + 1) % tseg
            try: bm.faces.new((prev[k], cur[k], cur[k2], prev[k2]))
            except ValueError: pass
        prev = cur

def build(R, wall_h, roof_h, tier, big):
    bpy.ops.wm.read_factory_settings(use_empty=True)
    felt_tex = noise_tex("felt", (0.86, 0.82, 0.72), 0.10, seed=3)
    felt = mat("Felt", (0.86, 0.82, 0.72), felt_tex, 0.95)
    felt_dark = mat("FeltRoof", (0.78, 0.74, 0.64), noise_tex("felt2", (0.80, 0.76, 0.66), 0.14, seed=5), 0.95)
    wood = mat("Wood", (0.35, 0.22, 0.12), noise_tex("wood", (0.40, 0.25, 0.13), 0.22, seed=7, streak=True), 0.7)
    paint = mat("Paint", (0.72, 0.22, 0.10), noise_tex("paint", (0.74, 0.24, 0.10), 0.10, seed=9), 0.6)
    trim_rgb = [(0.10, 0.28, 0.45), (0.10, 0.28, 0.45), (0.55, 0.10, 0.10)][tier]
    trim = mat("Trim", trim_rgb, noise_tex("trim", trim_rgb, 0.10, seed=11), 0.8)
    gold = mat("Gold", (0.85, 0.65, 0.2), None, 0.35)
    rope = mat("Rope", (0.30, 0.22, 0.14), noise_tex("rope", (0.32, 0.24, 0.15), 0.3, seed=13, streak=True), 0.9)
    objs = []
    # --- platform (wooden boards as a ring of planks)
    bm = bmesh.new()
    for i in range(36):
        a = 2 * math.pi * (i + 0.5) / 36
        box(bm, Vector(((R + 0.22) * math.cos(a) * 0.93, (R + 0.22) * math.sin(a) * 0.93, 0.07)), (0.38 * R / 2.2 + 0.2, 0.5 * R / 2.2, 0.14), a + math.pi / 2)
    bmesh.ops.create_circle(bm, cap_ends=True, radius=R + 0.1, segments=36, matrix=Matrix.Translation((0, 0, 0.13)))
    objs.append(new_obj("Platform", bm, wood))
    # --- felt wall: slightly bulged, hem at the base, with 8 vertical seams (raised strips) and a top band
    z0 = 0.14
    prof = [(R + 0.02, z0), (R + 0.06, z0 + 0.05), (R + 0.045, z0 + wall_h * 0.5), (R + 0.04, z0 + wall_h - 0.05), (R + 0.0, z0 + wall_h)]
    objs.append(new_obj("Wall", lathe(prof, 48), felt))
    bm = bmesh.new()
    n_seam = 8 if not big else 12
    for i in range(n_seam):
        a = 2 * math.pi * (i + 0.5) / n_seam
        box(bm, Vector(((R + 0.07) * math.cos(a), (R + 0.07) * math.sin(a), z0 + wall_h / 2)), (0.035, 0.05, wall_h - 0.06), a + math.pi / 2)
    objs.append(new_obj("Seams", bm, felt_dark))
    # painted trim band under the eave + hem
    prof = [(R + 0.075, z0 + wall_h - 0.42), (R + 0.075, z0 + wall_h - 0.12)]
    objs.append(new_obj("Band", lathe(prof, 48), trim))
    # --- roof: convex felt cone from the eave to the crown, overhanging the wall
    eave_r = R + 0.22
    crown_r = R * 0.17
    steps = 8
    prof = []
    for k in range(steps + 1):
        t = k / steps
        r = eave_r + (crown_r - eave_r) * t
        z = z0 + wall_h - 0.05 + roof_h * (1 - (1 - t) ** 1.0) * 0.0 + roof_h * (t ** 0.85) + 0.05 * math.sin(math.pi * t) * 0.6
        prof.append((r, z))
    objs.append(new_obj("Roof", lathe(prof, 48), felt_dark))
    # roof panel seams / lashing straps running to the crown
    bm = bmesh.new()
    n_rib = 24 if big else 16
    for i in range(n_rib):
        a = 2 * math.pi * i / n_rib
        for k in range(steps):
            t0, t1 = k / steps, (k + 1) / steps
            (r0, za), (r1, zb) = prof[k], prof[k + 1]
            mid = Vector((0.5 * (r0 + r1) * math.cos(a), 0.5 * (r0 + r1) * math.sin(a), 0.5 * (za + zb) + 0.035))
            ln = math.hypot(r1 - r0, zb - za)
            ang = math.atan2(zb - za, r1 - r0)
            m = Matrix.Translation(mid) @ Matrix.Rotation(a, 4, "Z") @ Matrix.Rotation(-ang, 4, "Y") @ Matrix.Diagonal((ln * 1.02, 0.045, 0.035, 1))
            bmesh.ops.create_cube(bm, size=1.0, matrix=m)
    objs.append(new_obj("RoofRibs", bm, wood if tier < 1 else rope))
    # eave trim
    bm = bmesh.new(); torus(bm, eave_r, 0.05, z0 + wall_h - 0.05); objs.append(new_obj("EaveTrim", bm, trim))
    # --- rope belts around the wall (2, or 3 on higher tiers)
    bm = bmesh.new()
    for f in ([0.32, 0.62] if tier == 0 else [0.30, 0.52, 0.74]):
        torus(bm, R + 0.10, 0.035, z0 + wall_h * f)
    objs.append(new_obj("Belts", bm, rope))
    # --- crown ring (toono) with spokes and open smoke hole, plus a small felt cap
    top_z = z0 + wall_h - 0.05 + roof_h + 0.02
    bm = bmesh.new(); torus(bm, crown_r, 0.06, top_z, 32, 8)
    for i in range(10):
        a = math.pi * i / 10
        box(bm, Vector((0, 0, top_z)), (crown_r * 2, 0.05, 0.06), a)
    objs.append(new_obj("Crown", bm, wood))
    bm = bmesh.new(); torus(bm, crown_r + 0.13, 0.04, top_z - 0.05, 32, 6); objs.append(new_obj("CrownCollar", bm, trim))
    # --- door: frame, lintel, painted leaf with carved panels and a handle; faces -Y (Godot +Z)
    dw, dh = min(0.95, R * 0.42), min(1.5, wall_h * 0.9)
    dy = -(R + 0.09)
    bm = bmesh.new()
    box(bm, Vector((-dw / 2 - 0.07, dy, z0 + dh / 2)), (0.14, 0.16, dh + 0.1))
    box(bm, Vector((dw / 2 + 0.07, dy, z0 + dh / 2)), (0.14, 0.16, dh + 0.1))
    box(bm, Vector((0, dy, z0 + dh + 0.08)), (dw + 0.36, 0.17, 0.16))
    box(bm, Vector((0, dy, z0 + dh + 0.2)), (dw + 0.5, 0.15, 0.06))
    box(bm, Vector((0, dy - 0.02, z0 + 0.04)), (dw + 0.3, 0.2, 0.08))
    objs.append(new_obj("DoorFrame", bm, wood))
    bm = bmesh.new()
    box(bm, Vector((0, dy + 0.01, z0 + dh / 2)), (dw, 0.07, dh))
    objs.append(new_obj("DoorLeaf", bm, paint))
    bm = bmesh.new()
    for sx in (-1, 1):
        for sz in (0.3, 0.72):
            box(bm, Vector((sx * dw * 0.22, dy - 0.04, z0 + dh * sz)), (dw * 0.32, 0.03, dh * 0.3))
    box(bm, Vector((0, dy - 0.045, z0 + dh / 2)), (0.04, 0.04, dh * 0.96))
    objs.append(new_obj("DoorCarving", bm, gold if tier == 2 else wood))
    bm = bmesh.new(); box(bm, Vector((dw * 0.33, dy - 0.07, z0 + dh * 0.5)), (0.06, 0.05, 0.16)); objs.append(new_obj("Handle", bm, gold))
    # --- tier extras
    if tier >= 1:
        bm = bmesh.new()  # wooden porch posts and a little awning over the door
        for sx in (-1, 1):
            box(bm, Vector((sx * (dw / 2 + 0.38), dy - 0.35, z0 + dh / 2 + 0.05)), (0.09, 0.09, dh + 0.1))
        box(bm, Vector((0, dy - 0.35, z0 + dh + 0.14)), (dw + 0.95, 0.5, 0.06))
        objs.append(new_obj("Porch", bm, wood))
    if tier >= 2 or big:
        bm = bmesh.new()  # standards: pole + crossbar + horsetail tuft either side (nine-tailed banner tradition)
        for sx in (-1, 1):
            px, py = sx * (R + 0.9), -(R * 0.7)
            box(bm, Vector((px, py, 1.6)), (0.07, 0.07, 3.2))
            box(bm, Vector((px, py, 3.05)), (0.5, 0.05, 0.05))
            for k in range(9):
                box(bm, Vector((px + (k - 4) * 0.055, py, 2.78)), (0.04, 0.04, 0.55 + 0.04 * ((k * 5) % 3)))
        objs.append(new_obj("Standards", bm, rope))
        bm = bmesh.new(); bmesh.ops.create_cone(bm, cap_ends=True, radius1=0.09, radius2=0.0, depth=0.35, segments=10, matrix=Matrix.Translation((0, 0, top_z + 0.3)))
        objs.append(new_obj("Finial", bm, gold))
    for o in objs:
        for p in o.data.polygons: p.use_smooth = True
    return objs

def export(objs, name):
    bpy.ops.object.select_all(action="DESELECT")
    for o in objs: o.select_set(True)
    bpy.context.view_layer.objects.active = objs[0]
    # Blender: front is -Y, up is Z; glTF export converts to +Z front / +Y up
    bpy.ops.export_scene.gltf(filepath=os.path.join(OUT, name + ".glb"), export_format="GLB", use_selection=True,
                              export_image_format="JPEG", export_jpeg_quality=88, export_yup=True)
    tris = sum(len(o.data.polygons) for o in objs)
    print("EXPORTED", name, "polys", tris)

if __name__ == "__main__":
    for tier in range(3):
        objs = build(R=1.85, wall_h=1.45, roof_h=1.0, tier=tier, big=False)
        export(objs, f"house_mongol_{tier}")
        objs = build(R=2.8, wall_h=1.7, roof_h=1.3, tier=tier, big=True)
        export(objs, f"barracks_mongol_{tier}")
        objs = build(R=2.85, wall_h=2.0, roof_h=1.6, tier=max(tier, 1), big=True)
        export(objs, f"keep_mongol_{tier}")
