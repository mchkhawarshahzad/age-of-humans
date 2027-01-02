"""Optimises third-party building packs for the game (decimate, merge by material, shrink textures) and exports GLB.
This only reduces the triangle count and draw calls of authored models; it does not model anything.
    /tmp/blend_venv/bin/python tools/packs/convert_packs.py [name ...]
"""
import bpy, sys, os, math, mathutils

OUT = os.path.join(os.path.dirname(__file__), "..", "..", "assets", "models", "packs")
IN = {
    "palace": "/tmp/in3/Tier2_Drop14_Grand_Imperial_Palace_FBX_MAX_PBR/Grand_Imperial_Palace/Grand_Imperial_Palace.fbx",
    "ancient": "/tmp/in3/ancient-houses/src/AncientHouses.fbx",

    "castle": "/tmp/in2/free-modular-castle-kit/source/SimplePolygon_CastleKit.fbx",
    "fort": "/tmp/in2/free-lowpoly-medieval-fortress-asset-pack/source/medievel_WoodenKeep_Collection.fbx",
}

def reset():
    bpy.ops.wm.read_factory_settings(use_empty=True)

def load(path):
    if path.endswith(".fbx"):
        bpy.ops.import_scene.fbx(filepath=path)
    else:
        bpy.ops.wm.obj_import(filepath=path)
    return [o for o in bpy.context.scene.objects if o.type == "MESH"]

TEXDIRS = []

def index_textures():
    idx = {}
    for d in TEXDIRS:
        for root, _dirs, files in os.walk(d):
            for f in files:
                idx.setdefault(f.lower(), os.path.join(root, f))
    return idx

def fix_images(extra=None):
    """The FBX files point at the authors' own folders; relink every image to the downloaded texture files."""
    idx = index_textures()
    extra = extra or {}
    for img in bpy.data.images:
        base = os.path.basename(img.filepath.replace("\\", "/")).lower() or img.name.lower()
        found = idx.get(base) or idx.get(img.name.lower())
        if found is None:
            stem = img.name.lower().replace(" normalmap", "_nrm").replace(" diffuse", "_color").replace(" ", "")
            for cand in (stem + ".png", stem.replace("_color", "") + ".png"):
                if cand in idx:
                    found = idx[cand]; break
        if found:
            img.filepath = found
            img.reload()
    for mat_name, image_file in extra.items():
        mat = bpy.data.materials.get(mat_name)
        if mat and image_file.lower() in idx:
            img = bpy.data.images.load(idx[image_file.lower()])
            nt = mat.node_tree
            tex = nt.nodes.new("ShaderNodeTexImage"); tex.image = img
            nt.links.new(tex.outputs["Color"], nt.nodes["Principled BSDF"].inputs["Base Color"])

def no_metal(roughness=0.85):
    for m in bpy.data.materials:
        b = m.node_tree.nodes.get("Principled BSDF") if m.use_nodes else None
        if b:
            b.inputs["Metallic"].default_value = 0.0
            b.inputs["Roughness"].default_value = roughness
            for l in list(m.node_tree.links):
                if l.to_socket.name in ("Metallic", "Roughness", "Specular IOR Level"):
                    m.node_tree.links.remove(l)

def flat_colour(mat_name, rgb):
    m = bpy.data.materials.get(mat_name)
    if m:
        b = m.node_tree.nodes["Principled BSDF"]
        for l in list(m.node_tree.links):
            if l.to_socket.name == "Base Color":
                m.node_tree.links.remove(l)
        b.inputs["Base Color"].default_value = (rgb[0], rgb[1], rgb[2], 1.0)

def bake_transforms(objs):
    for o in objs:
        o.parent = None
    bpy.context.view_layer.update()
    for o in objs:
        mw = o.matrix_world.copy()
        o.data.transform(mw)
        o.matrix_world = mathutils.Matrix.Identity(4)

def merge_by_material(objs):
    groups = {}
    for o in objs:
        key = o.material_slots[0].material.name if o.material_slots and o.material_slots[0].material else "none"
        groups.setdefault(key, []).append(o)
    merged = []
    for key, items in groups.items():
        bpy.ops.object.select_all(action="DESELECT")
        for o in items:
            o.select_set(True)
        bpy.context.view_layer.objects.active = items[0]
        if len(items) > 1:
            bpy.ops.object.join()
        merged.append(bpy.context.view_layer.objects.active)
    return merged

def decimate(objs, budget):
    total = sum(len(o.data.polygons) for o in objs)
    if total <= budget:
        return
    ratio = budget / total
    for o in objs:
        m = o.modifiers.new("dec", "DECIMATE")
        m.ratio = max(0.02, ratio)
        bpy.context.view_layer.objects.active = o
        bpy.ops.object.modifier_apply(modifier="dec")

def bounds(objs):
    mn = mathutils.Vector((1e9,) * 3); mx = mathutils.Vector((-1e9,) * 3)
    for o in objs:
        for v in o.data.vertices:
            w = o.matrix_world @ v.co
            mn = mathutils.Vector(map(min, mn, w)); mx = mathutils.Vector(map(max, mx, w))
    return mn, mx

def fit(objs, target_width, yaw_deg=0.0):
    """Scale uniformly so the larger ground dimension equals target_width (metres); origin at ground centre."""
    for o in objs:
        o.data.transform(mathutils.Matrix.Rotation(math.radians(yaw_deg), 4, "Z"))
    mn, mx = bounds(objs)
    size = mx - mn
    s = target_width / max(size.x, size.y)
    c = mathutils.Vector(((mn.x + mx.x) / 2, (mn.y + mx.y) / 2, mn.z))
    for o in objs:
        o.data.transform(mathutils.Matrix.Translation(-c))
        o.data.transform(mathutils.Matrix.Scale(s, 4))
    return s

def shrink_textures(size):
    for img in bpy.data.images:
        if img.size[0] > size or img.size[1] > size:
            img.scale(min(img.size[0], size), min(img.size[1], size))

def export(objs, name):
    bpy.ops.object.select_all(action="DESELECT")
    for o in objs:
        o.select_set(True)
    shrink_textures(1024)
    path = os.path.join(OUT, name + ".glb")
    bpy.ops.export_scene.gltf(filepath=path, use_selection=True, export_format="GLB", export_yup=True,
                              export_image_format="JPEG", export_jpeg_quality=88)
    tris = sum(len(o.data.polygons) for o in objs)
    print("EXPORTED", name, "polys", tris, "materials", len(bpy.data.materials), "bytes", os.path.getsize(path))

def opaque():
    for m in bpy.data.materials:
        if not m.node_tree: continue
        try: m.surface_render_method = "DITHERED"
        except Exception: pass
        b = m.node_tree.nodes.get("Principled BSDF")
        if b:
            for l in list(m.node_tree.links):
                if l.to_socket.name == "Alpha": m.node_tree.links.remove(l)
            b.inputs["Alpha"].default_value = 1.0

def job_palace():
    reset(); TEXDIRS[:] = ["/tmp/in3/Tier2_Drop14_Grand_Imperial_Palace_FBX_MAX_PBR/Grand_Imperial_Palace/Textures"]
    objs = load(IN["palace"]); fix_images(); no_metal(0.8); bake_transforms(objs)
    objs = merge_by_material(objs); decimate(objs, 30000); fit(objs, 9.0, 0); export(objs, "palace")

def job_ancient():
    reset(); objs = load(IN["ancient"]); bake_transforms(objs)
    sets = {"ancient_a": [], "ancient_b": [], "ancient_c": []}
    for o in objs:
        n = o.name
        key = "ancient_b" if "_01" in n else ("ancient_c" if "_02" in n else "ancient_a")
        sets[key].append(o)
    for name, items in sets.items():
        # keep each house in its own copy of the scene
        reset(); TEXDIRS[:] = ["/tmp/in3/ancient-houses/src/textures", "/tmp/in3/ancient-houses/textures"]
        all_objs = load(IN["ancient"]); fix_images(); flat_colour("Roof", (0.50, 0.40, 0.30)); flat_colour("Floor", (0.62, 0.52, 0.40)); no_metal(0.9); bake_transforms(all_objs)
        keep = [o for o in all_objs if (("_01" in o.name) if name == "ancient_b" else (("_02" in o.name) if name == "ancient_c" else ("_01" not in o.name and "_02" not in o.name)))]
        for o in all_objs:
            if o not in keep:
                bpy.data.objects.remove(o, do_unlink=True)
        keep = merge_by_material(keep); decimate(keep, 14000); fit(keep, 5.6, 0); export(keep, name)

def job_castle():
    names = {"Gate_1": "castle_gate", "Gate_1_Open": "castle_gate_open", "Gate_2": "castle_gate2", "Tower_1": "castle_tower", "Tower_2": "castle_tower2",
             "Wall_Single": "castle_wall", "Wall_Double": "castle_wall_double", "Corner_1": "castle_corner"}
    for src, dst in names.items():
        reset(); TEXDIRS[:] = ["/tmp/in2/free-modular-castle-kit/textures"]
        objs = load(IN["castle"]); fix_images(); opaque(); bake_transforms(objs)
        keep = [o for o in objs if o.name == src]
        for o in objs:
            if o not in keep:
                bpy.data.objects.remove(o, do_unlink=True)
        # scale: wall module 12.9 long -> 2 m (one game cell)
        for o in keep:
            o.data.transform(mathutils.Matrix.Scale(2.0 / 12.92, 4))
        mn, mx = bounds(keep)
        c = mathutils.Vector(((mn.x + mx.x) / 2, (mn.y + mx.y) / 2, mn.z))
        for o in keep:
            o.data.transform(mathutils.Matrix.Translation(-c))
        export(keep, dst)

def job_fort():
    reset(); TEXDIRS[:] = ["/tmp/in2/free-lowpoly-medieval-fortress-asset-pack/textures"]
    objs = load(IN["fort"]); fix_images(); bake_transforms(objs)
    objs = merge_by_material(objs); decimate(objs, 18000); fit(objs, 6.0, 0); export(objs, "fort")



# ---- characters and log buildings (added with the second batch of packs) ----
IN["warrior"] = "/tmp/in4/warrior/source/Warior_Lowpoly_Anim.fbx"
IN["log"] = "/tmp/in4/asset-medieval-log-building/source/City_Asset.fbx"

def job_warrior():
    reset(); TEXDIRS[:] = ["/tmp/in4/warrior/textures"]
    bpy.ops.import_scene.fbx(filepath=IN["warrior"]); fix_images()
    no_metal(0.8)
    for m in bpy.data.materials:
        m.surface_render_method = "DITHERED"
        try:
            m.blend_method = "OPAQUE"
        except Exception:
            pass
        b = m.node_tree.nodes.get("Principled BSDF")
        if b:
            for l in list(m.node_tree.links):
                if l.to_socket.name == "Alpha":
                    m.node_tree.links.remove(l)
            b.inputs["Alpha"].default_value = 1.0
    shrink_textures(1024)
    path = os.path.join(OUT, "warrior.glb")
    bpy.ops.export_scene.gltf(filepath=path, export_format="GLB", export_yup=True, export_animations=True,
                              export_image_format="JPEG", export_jpeg_quality=90)
    print("EXPORTED warrior", os.path.getsize(path))

def job_log():
    names = {"House_1": "log_house1", "House_2": "log_house2", "House_3": "log_house3", "House_4": "log_house4",
             "House_5": "log_house5", "well": "log_well", "Wall_tip_A": "log_wall_tip"}
    for src, dst in names.items():
        reset(); TEXDIRS[:] = ["/tmp/in4/asset-medieval-log-building/textures"]
        objs = load(IN["log"]); fix_images(); bake_transforms(objs)
        keep = [o for o in objs if o.name == src]
        for o in objs:
            if o not in keep:
                bpy.data.objects.remove(o, do_unlink=True)
        mn, mx = bounds(keep)
        c = mathutils.Vector(((mn.x + mx.x) / 2, (mn.y + mx.y) / 2, mn.z))
        for o in keep:
            o.data.transform(mathutils.Matrix.Translation(-c))
        export(keep, dst)

JOBS = {"palace": job_palace, "ancient": job_ancient, "castle": job_castle, "fort": job_fort, "warrior": job_warrior, "log": job_log}
if __name__ == "__main__":
    args = sys.argv[sys.argv.index("--") + 1:] if "--" in sys.argv else list(JOBS)
    for a in args or list(JOBS):
        JOBS[a]()
