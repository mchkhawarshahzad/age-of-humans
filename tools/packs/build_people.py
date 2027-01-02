"""Builds the game's people from the Quaternius Universal Base Characters + Modular Character Outfits - Fantasy (CC0).
* joins outfit meshes and the base head / hands onto one 65-bone skeleton,
* renames leg / hand bones to the conventions the game's foot IK and tool code use (thigh.L, shin.L, foot.L, hand.R ...),
* retargets the animation clips of the Quaternius 'Animated Men' rig (already used for people in the game) onto it by
  copying every limb's global rotation change, and bakes them as idle / walk / run / swordslash / punch / death.
Run: /tmp/blend_venv/bin/python tools/packs/build_people.py <unzipped dir with ubc/ and outfits/>"""
import bpy, bmesh, math, os, sys
from mathutils import Matrix, Vector, Quaternion
ROOT = os.path.abspath(os.path.join(os.path.dirname(__file__), "..", ".."))
_a = sys.argv[sys.argv.index("--") + 1:] if "--" in sys.argv else []
SRC = next((a for a in _a if a.startswith("/")), os.path.join(ROOT, "_scratch/ubc"))
OUT = os.path.join(ROOT, "assets/models")
QFILE = os.path.join(ROOT, "assets/models/chars/Male_Casual.fbx")
MAP = {  # Quaternius -> UBC
    "Hips": "pelvis", "Abdomen": "spine_01", "Torso": "spine_02", "Neck": "neck_01", "Head": "Head",
    "Shoulder.L": "clavicle_l", "UpperArm.L": "upperarm_l", "LowerArm.L": "lowerarm_l", "Palm.L": "hand_l",
    "Shoulder.R": "clavicle_r", "UpperArm.R": "upperarm_r", "LowerArm.R": "lowerarm_r", "Palm.R": "hand_r",
    "UpperLeg.L": "thigh_l", "LowerLeg.L": "calf_l", "Foot.L": "foot_l",
    "UpperLeg.R": "thigh_r", "LowerLeg.R": "calf_r", "Foot.R": "foot_r",
}
ORDER = ["Hips", "Abdomen", "Torso", "Neck", "Head", "Shoulder.L", "UpperArm.L", "LowerArm.L", "Palm.L",
         "Shoulder.R", "UpperArm.R", "LowerArm.R", "Palm.R", "UpperLeg.L", "LowerLeg.L", "Foot.L", "UpperLeg.R", "LowerLeg.R", "Foot.R"]
CLIPS = {"Man_Idle": "idle", "Man_Walk": "walk", "Man_Run": "run", "Man_SwordSlash": "swordslash", "Man_Punch": "punch", "Man_Death": "death"}
# the game looks clips up by these names; work motions reuse the nearest authored motion
ALIASES = {"swordslash": ["attack", "chop", "mine", "defend"], "punch": ["build", "gather", "shoot"]}
RENAME = {"hand_l": "hand.L", "hand_r": "hand.R", "foot_l": "foot.L", "foot_r": "foot.R", "thigh_l": "thigh.L", "thigh_r": "thigh.R",
          "calf_l": "shin.L", "calf_r": "shin.R", "pelvis": "hips", "spine_03": "chest",
          "upperarm_l": "upper_arm.L", "upperarm_r": "upper_arm.R", "lowerarm_l": "forearm.L", "lowerarm_r": "forearm.R"}

def clear():
    bpy.ops.wm.read_factory_settings(use_empty=True)

def armature():
    return [o for o in bpy.context.scene.objects if o.type == "ARMATURE"]

def record_source():
    """Quaternius clips: per frame armature-space matrices of the mapped bones."""
    clear()
    bpy.ops.import_scene.fbx(filepath=QFILE)
    s = armature()[0]
    bpy.context.view_layer.objects.active = s
    s.animation_data_create()
    rest = {n: s.data.bones[n].matrix_local.copy() for n in MAP}
    data = {}
    for act in bpy.data.actions:
        short = act.name.split("|")[-1]
        if short not in CLIPS: continue
        s.animation_data.action = act
        if act.slots: s.animation_data.action_slot = act.slots[0]
        lo, hi = 1e9, -1e9
        for l in act.layers:
            for st in l.strips:
                for cb in st.channelbags:
                    for fc in cb.fcurves:
                        for kp in fc.keyframe_points: lo = min(lo, kp.co.x); hi = max(hi, kp.co.x)
        frames = []
        for f in range(int(lo), int(hi) + 1):
            bpy.context.scene.frame_set(f); bpy.context.view_layer.update()
            frames.append({n: s.pose.bones[n].matrix.copy() for n in MAP})
        data[CLIPS[short]] = frames
        print("SRC", short, len(frames))
    return rest, data

def build(variant, base, outfit, keep_base_body, rest_src, clips, extras=None):
    clear()
    bpy.ops.import_scene.gltf(filepath=os.path.join(SRC, base + ".glb"))
    arm = armature()[0]
    for o in list(bpy.context.scene.objects):
        if o.name.startswith("Icosphere"): bpy.data.objects.remove(o, do_unlink=True)
    body = [o for o in bpy.context.scene.objects if o.type == "MESH" and "Body" in o.name][0]
    if keep_base_body:
        keep = ("Head", "neck", "lowerarm", "hand", "thumb", "index", "middle", "ring", "pinky")
        gi = {g.index: g.name for g in body.vertex_groups}
        bm = bmesh.new(); bm.from_mesh(body.data)
        dl = bm.verts.layers.deform.verify()
        drop = []
        for v in bm.verts:
            w = {}
            for g, wt in v[dl].items(): w[gi[g]] = wt
            tot = sum(wt for n, wt in w.items() if n.startswith(keep))
            if tot < 0.5: drop.append(v)
        bmesh.ops.delete(bm, geom=drop, context="VERTS")
        bm.to_mesh(body.data); bm.free()
    else:
        bpy.data.objects.remove(body, do_unlink=True)
        for o in list(bpy.context.scene.objects):   # hair, eyes etc. belong to the bare head: the outfit has its own
            if o.type == "MESH": bpy.data.objects.remove(o, do_unlink=True)
    pre = set(bpy.context.scene.objects)
    for part in ([outfit] if isinstance(outfit, str) else outfit):
        bpy.ops.import_scene.gltf(filepath=os.path.join(SRC, part + ".gltf"))
    new = [o for o in bpy.context.scene.objects if o not in pre]
    for o in new:
        if o.type == "MESH":
            o.parent = arm
            for m in o.modifiers:
                if m.type == "ARMATURE": m.object = arm
        elif o.type == "ARMATURE":
            pass
    for o in new:
        if o.type in ("ARMATURE", "EMPTY"): bpy.data.objects.remove(o, do_unlink=True)
    if extras:
        extras(arm)
    meshes = [o for o in bpy.context.scene.objects if o.type == "MESH"]
    for o in meshes:
        o.parent = arm
        if not any(m.type == "ARMATURE" for m in o.modifiers):
            m = o.modifiers.new("Armature", "ARMATURE"); m.object = arm
    for b in arm.data.bones:
        if b.name in RENAME: b.name = RENAME[b.name]
    for o in meshes:
        for vg in o.vertex_groups:
            if vg.name in RENAME: vg.name = RENAME[vg.name]
    B = lambda n: RENAME.get(n, n)
    # --- retarget
    bpy.context.view_layer.objects.active = arm
    tr = {n: arm.data.bones[B(MAP[n])].matrix_local.copy() for n in MAP}
    k = arm.data.bones["hips"].head_local.z / rest_src["Hips"].translation.z
    bpy.ops.object.mode_set(mode="POSE")
    for pb in arm.pose.bones: pb.rotation_mode = "QUATERNION"
    baked = {}
    for name, frames in clips.items():
        out = []
        for fr in frames:
            for pb in arm.pose.bones:
                pb.location = (0, 0, 0); pb.rotation_quaternion = (1, 0, 0, 0); pb.scale = (1, 1, 1)
            bpy.context.view_layer.update()
            for q in ORDER:
                t = arm.pose.bones[B(MAP[q])]
                delta = fr[q].to_3x3() @ rest_src[q].to_3x3().inverted()
                rot = (delta @ tr[q].to_3x3())
                if q == "Hips":
                    head = tr[q].translation + (fr[q].translation - rest_src[q].translation) * k
                else:
                    head = t.matrix.translation.copy()
                t.matrix = Matrix.LocRotScale(head, rot.to_quaternion(), None)
                bpy.context.view_layer.update()
            out.append({pb.name: (pb.location.copy(), pb.rotation_quaternion.copy()) for pb in arm.pose.bones})
        baked[name] = out
        for alias in ALIASES.get(name, []):
            baked[alias] = out
        print("RETARGET", variant, name, len(out))
    for pb in arm.pose.bones: pb.location = (0, 0, 0); pb.rotation_quaternion = (1, 0, 0, 0)
    arm.animation_data_create()
    for name, frames in baked.items():
        act = bpy.data.actions.new(name); act.use_fake_user = True
        arm.animation_data.action = act
        for i, rec in enumerate(frames):
            for pb in arm.pose.bones:
                loc, rot = rec[pb.name]; pb.location = loc; pb.rotation_quaternion = rot
                pb.keyframe_insert("location", frame=i + 1); pb.keyframe_insert("rotation_quaternion", frame=i + 1)
    arm.animation_data.action = None
    bpy.ops.object.mode_set(mode="OBJECT")
    # --- materials: opaque, rough
    for m in bpy.data.materials:
        if not m.node_tree: continue
        b = m.node_tree.nodes.get("Principled BSDF")
        if b:
            b.inputs["Metallic"].default_value = 0.0
            if "hair" not in m.name.lower() and "eyelash" not in m.name.lower():
                for l in list(m.node_tree.links):
                    if l.to_socket.name == "Alpha": m.node_tree.links.remove(l)
                b.inputs["Alpha"].default_value = 1.0
    bpy.ops.object.select_all(action="SELECT")
    path = os.path.join(OUT, variant + ".glb")
    bpy.ops.export_scene.gltf(filepath=path, export_format="GLB", export_animations=True, export_animation_mode="ACTIONS",
                              export_image_format="JPEG", export_jpeg_quality=88, export_yup=True, export_force_sampling=True,
                              export_frame_range=False)
    print("EXPORTED", variant, os.path.getsize(path))

def steel_material():
    m = bpy.data.materials.new("Steel"); m.use_nodes = True
    b = m.node_tree.nodes["Principled BSDF"]; b.inputs["Base Color"].default_value = (0.20, 0.215, 0.235, 1)
    b.inputs["Metallic"].default_value = 0.0; b.inputs["Roughness"].default_value = 0.45
    return m

def helmet(arm, shape="kettle"):
    """A nasal kettle helm: a revolved dome with a flared brim, a comb ridge and a nasal bar, bound to the head."""
    mat = steel_material()
    bm = bmesh.new()
    LIFT = 0.034
    prof = [(0.121, 1.675 + LIFT), (0.124, 1.70 + LIFT), (0.118, 1.74 + LIFT), (0.104, 1.785 + LIFT), (0.08, 1.818 + LIFT), (0.045, 1.838 + LIFT), (0.0, 1.846 + LIFT)]
    seg = 28; cy = 0.012
    rings = [[bm.verts.new((r * math.cos(2 * math.pi * i / seg), cy + r * math.sin(2 * math.pi * i / seg) * 1.08, z)) for i in range(seg)] for r, z in prof]
    for k in range(len(prof) - 1):
        for i in range(seg):
            j = (i + 1) % seg
            bm.faces.new((rings[k][i], rings[k][j], rings[k + 1][j], rings[k + 1][i]))
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    # brim: a flat ring flaring out around the base
    inner, outer = 0.122, 0.165
    br = [[bm.verts.new((r * math.cos(2 * math.pi * i / seg), cy + r * math.sin(2 * math.pi * i / seg) * 1.08, z)) for i in range(seg)]
          for r, z in ((inner, 1.678 + LIFT), (outer, 1.688 + LIFT), (outer + 0.004, 1.684 + LIFT), (inner, 1.672 + LIFT))]
    for k in range(3):
        for i in range(seg):
            j = (i + 1) % seg
            bm.faces.new((br[k][i], br[k][j], br[k + 1][j], br[k + 1][i]))
    for i in range(seg):
        j = (i + 1) % seg
        bm.faces.new((br[3][i], br[3][j], br[0][j], br[0][i]))
    # comb ridge over the crown
    for i in range(16):
        a0 = math.pi * i / 16; a1 = math.pi * (i + 1) / 16
        def pt(a, w):
            return (w, cy + 0.118 * math.cos(a) * 1.08 * (0.95 + 0.0), 1.675 + LIFT + 0.185 * math.sin(a) ** 0.9 + 0.012)
        for (w0, w1) in ((-0.008, 0.008),):
            v = [bm.verts.new(pt(a0, w0)), bm.verts.new(pt(a0, w1)), bm.verts.new(pt(a1, w1)), bm.verts.new(pt(a1, w0))]
            bm.faces.new(v)
    # nasal bar
    bmesh.ops.create_cube(bm, size=1.0, matrix=Matrix.Translation((0, cy - 0.128, 1.685 + LIFT)) @ Matrix.Diagonal((0.014, 0.012, 0.085, 1)))
    me = bpy.data.meshes.new("Helmet"); bm.to_mesh(me); bm.free()
    o = bpy.data.objects.new("Helmet", me); bpy.context.collection.objects.link(o)
    o.data.materials.append(mat)
    for p in o.data.polygons: p.use_smooth = True
    vg = o.vertex_groups.new(name="Head"); vg.add(list(range(len(me.vertices))), 1.0, "REPLACE")
    return o

def prop(arm, name, bone, scale, yaw_deg=0.0, offset=(0, 0, 0), flip=False, side=1):
    """A Quaternius prop (CC0 fbx) rigidly bound to one bone, lying along the arm toward the body so that it stands up
    when the arm hangs down. side = +1 for the left hand (+x), -1 for the right hand."""
    pre = set(bpy.context.scene.objects)
    bpy.ops.import_scene.fbx(filepath=os.path.join(ROOT, "assets/models/props", name + ".fbx"))
    objs = [o for o in bpy.context.scene.objects if o not in pre and o.type == "MESH"]
    for o in objs:
        for m in o.data.materials:
            if m and m.node_tree:
                b = m.node_tree.nodes.get("Principled BSDF")
                if b and "Steel" in m.name:
                    c = b.inputs["Base Color"].default_value
                    b.inputs["Base Color"].default_value = (c[0] * 0.5, c[1] * 0.5, c[2] * 0.52, 1)
    for o in [o for o in bpy.context.scene.objects if o not in pre and o.type != "MESH"]:
        bpy.data.objects.remove(o, do_unlink=True)
    bpy.ops.object.select_all(action="DESELECT")
    for o in objs: o.parent = None; o.select_set(True)
    bpy.context.view_layer.objects.active = objs[0]
    if len(objs) > 1: bpy.ops.object.join()
    o = bpy.context.view_layer.objects.active
    head = arm.data.bones[bone].head_local
    # long axis +z -> toward the body along x
    rot = Matrix.Rotation(math.radians(-90 * side), 4, "Y") @ Matrix.Rotation(math.radians(yaw_deg), 4, "Z")
    if flip: rot = Matrix.Rotation(math.pi, 4, "X") @ rot
    o.matrix_world = Matrix.Translation(head + Vector(offset)) @ rot @ Matrix.Scale(scale, 4)
    bpy.ops.object.transform_apply(location=True, rotation=True, scale=True)
    vg = o.vertex_groups.new(name=bone); vg.add(list(range(len(o.data.vertices))), 1.0, "REPLACE")
    return o

def soldier_extras(arm):
    helmet(arm); prop(arm, "Sword", "hand_r", 0.18, side=-1); prop(arm, "Shield_Round", "lowerarm_l", 0.24, offset=(0.02, -0.07, 0))
def spearman_extras(arm):
    helmet(arm); prop(arm, "Spear", "hand_r", 0.215, side=-1)
def knight_extras(arm):
    helmet(arm); prop(arm, "Sword_Big", "hand_r", 0.18, side=-1); prop(arm, "Shield_Round", "lowerarm_l", 0.24, offset=(0.02, -0.07, 0))

if __name__ == "__main__":
    only = [a for a in sys.argv[sys.argv.index("--") + 1:] if not a.startswith("/")] if "--" in sys.argv else []
    rest, clips = record_source()
    P = "../Modular Parts/"
    jobs = [("villager_peasant", "Male", "Male_Peasant", True, None), ("villager_peasant_f", "Female", "Female_Peasant", True, None),
            ("archer", "Male", "Male_Ranger", False, None), ("archer_f", "Female", "Female_Ranger", False, None),
            ("soldier", "Male", [P + "Male_Peasant_Body", P + "Male_Peasant_Arms", P + "Male_Peasant_Legs", P + "Male_Ranger_Feet_Boots",
                                  P + "Male_Ranger_Acc_Pauldron", P + "Male_Ranger_Body_Belts", P + "Male_Ranger_Arms_Bracer"], True, soldier_extras),
            ("spearman", "Male", [P + "Male_Peasant_Body", P + "Male_Peasant_Arms", P + "Male_Peasant_Legs", P + "Male_Ranger_Feet_Boots",
                                   P + "Male_Ranger_Body_Belts", P + "Male_Ranger_Arms_Bracer"], True, spearman_extras),
            ("knight", "Male", [P + "Male_Ranger_Body", P + "Male_Ranger_Arms", P + "Male_Ranger_Legs", P + "Male_Ranger_Feet_Boots",
                                 P + "Male_Ranger_Feet_KneePads", P + "Male_Ranger_Acc_Pauldron", P + "Male_Ranger_Body_Belts",
                                 P + "Male_Ranger_Arms_Bracer"], True, knight_extras)]
    for v, base, outfit, keep, extras in jobs:
        if only and v not in only: continue
        build(v, base, outfit, keep, rest, clips, extras)
