"""Converts the OpenGameArt 'Animated Defender AKA Brigand' (Danimal, CC-BY 3.0) into assets/models/brigand.glb.
Renames its skeleton bones and clips to the conventions the game's person rig uses (hand.R, foot.L, attack, walk...),
scales it to 1.8 m and adds a quiet breathing idle.
Run: /tmp/blend_venv/bin/python tools/packs/convert_defender.py <path to Defender.blend>"""
import bpy, math, os, sys
ROOT = os.path.abspath(os.path.join(os.path.dirname(__file__), "..", ".."))
src = sys.argv[sys.argv.index("--") + 1] if "--" in sys.argv else "/tmp/in5/def/Defender.blend"
bpy.ops.wm.open_mainfile(filepath=src)
arm = bpy.data.objects["Defender_Ske"]
for o in list(bpy.data.objects):
    if o.name in ("metarig",) or o.type in ("CAMERA", "LIGHT") or o.name.startswith("Plane"):
        bpy.data.objects.remove(o, do_unlink=True)
meshes = [o for o in bpy.data.objects if o.type == "MESH"]
ren = {"LeftHand": "hand.L", "RightHand": "hand.R", "LeftFoot": "foot.L", "RightFoot": "foot.R"}
for b in arm.data.bones:
    if b.name in ren: b.name = ren[b.name]
for o in meshes:
    for vg in o.vertex_groups:
        if vg.name in ren: vg.name = ren[vg.name]
src_names = {"Attack-two handed2": "attack", "Death-Backwards": "death", "Run-flee.001": "run", "Walk-normal.001": "walk"}
bpy.context.view_layer.objects.active = arm
arm.animation_data_create()
bpy.ops.object.mode_set(mode="POSE")
for pb in arm.pose.bones: pb.rotation_mode = "QUATERNION"
baked = {}
for old, new in src_names.items():
    act = bpy.data.actions[old]
    arm.animation_data.action = act
    if act.slots: arm.animation_data.action_slot = act.slots[0]
    lo, hi = 1e9, -1e9
    for l in act.layers:
        for strip in l.strips:
            for cb in strip.channelbags:
                for fc in cb.fcurves:
                    for kp in fc.keyframe_points: lo = min(lo, kp.co.x); hi = max(hi, kp.co.x)
    frames = {}
    for f in range(int(lo), int(hi) + 1):
        bpy.context.scene.frame_set(f); bpy.context.view_layer.update()
        frames[f] = {pb.name: (pb.location.copy(), pb.rotation_quaternion.copy(), pb.scale.copy()) for pb in arm.pose.bones}
    baked[new] = (int(lo), frames)
arm.animation_data.action = None
# idle: a quiet breath on the spine
from mathutils import Euler
idle = {}
for f in range(1, 62):
    k = math.sin((f - 1) / 60 * 2 * math.pi) * 0.5 + 0.5
    rec = {}
    for pb in arm.pose.bones:
        q = (1, 0, 0, 0)
        rec[pb.name] = ((0, 0, 0), q, (1, 1, 1))
    for bone, ax in (("Spine", 0.022), ("Spine1", 0.018), ("Head", -0.014)):
        e = Euler((ax * k, 0, 0)).to_quaternion(); rec[bone] = ((0, 0, 0), (e.w, e.x, e.y, e.z), (1, 1, 1))
    idle[f] = rec
baked["idle"] = (1, idle)
for a in list(bpy.data.actions): bpy.data.actions.remove(a)
for name, (lo, frames) in baked.items():
    act = bpy.data.actions.new(name); act.use_fake_user = True
    arm.animation_data.action = act
    for f, rec in frames.items():
        for pb in arm.pose.bones:
            loc, rot, sc = rec[pb.name]
            pb.location = loc; pb.rotation_quaternion = rot; pb.scale = sc
            pb.keyframe_insert("location", frame=f); pb.keyframe_insert("rotation_quaternion", frame=f); pb.keyframe_insert("scale", frame=f)
    print("BAKED", name, len(frames))
arm.animation_data.action = None
bpy.ops.object.mode_set(mode="OBJECT")
# scale to 1.8 m (Blender z is up)
h = max(o.dimensions.z for o in meshes)
s = 1.8 / (h * arm.scale.z)
arm.scale = (arm.scale.x * s, arm.scale.y * s, arm.scale.z * s)
bpy.ops.object.select_all(action="DESELECT")
arm.select_set(True)
for o in meshes: o.select_set(True)
bpy.context.view_layer.objects.active = arm
bpy.ops.object.transform_apply(location=False, rotation=True, scale=True)
# the source uses legacy texture slots: wire the diffuse maps into the node tree
def tex_mat(name, image):
    m = bpy.data.materials.get(name)
    if m is None or image not in bpy.data.images: return
    m.use_nodes = True
    nt = m.node_tree
    for n in list(nt.nodes): nt.nodes.remove(n)
    out = nt.nodes.new("ShaderNodeOutputMaterial")
    b = nt.nodes.new("ShaderNodeBsdfPrincipled")
    t = nt.nodes.new("ShaderNodeTexImage"); t.image = bpy.data.images[image]
    nt.links.new(t.outputs["Color"], b.inputs["Base Color"])
    nt.links.new(b.outputs["BSDF"], out.inputs["Surface"])
    b.inputs["Roughness"].default_value = 0.75; b.inputs["Metallic"].default_value = 0.0
tex_mat("Defender", "Done3.png"); tex_mat("Defender_Weapon", "DoneWeps.png")
# opaque materials
for m in bpy.data.materials:
    if not m.node_tree: continue
    bsdf = m.node_tree.nodes.get("Principled BSDF")
    if bsdf:
        for l in list(m.node_tree.links):
            if l.to_socket.name in ("Alpha", "Metallic"): m.node_tree.links.remove(l)
        bsdf.inputs["Alpha"].default_value = 1.0; bsdf.inputs["Metallic"].default_value = 0.0
bpy.ops.object.select_all(action="SELECT")
out = os.path.join(ROOT, "assets/models/brigand.glb")
bpy.ops.export_scene.gltf(filepath=out, export_format="GLB", export_animations=True, export_animation_mode="ACTIONS",
                          export_image_format="JPEG", export_jpeg_quality=88, export_yup=True, export_force_sampling=True, export_frame_range=False)
print("EXPORTED", out, os.path.getsize(out), [a.name for a in bpy.data.actions])
