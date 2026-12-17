"""Rigged villager: 16-bone humanoid, 10 animation clips, ~1.8 m tall, feet at the origin.

Blender faces -Y (Godot +Z). Clips: idle, walk, run, gather, chop, mine, build, attack, defend, death.
Walk/run/idle/gather/chop/mine/build/defend loop; attack and death play once.
"""
import math
import os
import sys

sys.path.insert(0, os.path.dirname(__file__))
from aoh_common import *  # noqa: E402,F403

reset_scene()
os.makedirs(OUT_DIR, exist_ok=True)
png = os.path.join(OUT_DIR, "aoh_palette.png")
write_palette_png(png)
mat = make_material(png)

# ---------------------------------------------------------------- skeleton
BONES = {
    # name: (parent, head, tail)
    "hips": (None, (0, 0, 0.95), (0, 0, 1.05)),
    "spine": ("hips", (0, 0, 1.05), (0, 0, 1.25)),
    "chest": ("spine", (0, 0, 1.25), (0, 0, 1.5)),
    "head": ("chest", (0, 0, 1.5), (0, 0, 1.8)),
}
for side, sx in (("L", 1), ("R", -1)):
    BONES["upper_arm." + side] = ("chest", (sx * 0.25, 0, 1.46), (sx * 0.26, 0, 1.17))
    BONES["forearm." + side] = ("upper_arm." + side, (sx * 0.26, 0, 1.17), (sx * 0.26, 0, 0.92))
    BONES["hand." + side] = ("forearm." + side, (sx * 0.26, 0, 0.92), (sx * 0.26, 0, 0.8))
    BONES["thigh." + side] = ("hips", (sx * 0.1, 0, 0.96), (sx * 0.1, 0, 0.53))
    BONES["shin." + side] = ("thigh." + side, (sx * 0.1, 0, 0.53), (sx * 0.1, 0, 0.1))
    BONES["foot." + side] = ("shin." + side, (sx * 0.1, 0, 0.1), (sx * 0.1, -0.16, 0.03))

# ---------------------------------------------------------------- mesh
b = Builder("villager_body")
E8 = 8
# torso: tunic over the hips, waist belt, chest and shoulders (elliptical sections)
b.prism((0, 0, 0.84), 0.215, 0.185, 0.26, E8, "tunic", scale=(1.0, 0.68), group="hips", start=math.pi / 8)      # tunic skirt
b.prism((0, 0, 1.06), 0.19, 0.2, 0.2, E8, "tunic", scale=(1.0, 0.66), group="spine", start=math.pi / 8)
b.prism((0, 0, 1.04), 0.205, 0.205, 0.045, E8, "belt", scale=(1.0, 0.7), group="spine", start=math.pi / 8)
b.box((0, -0.15, 1.065), (0.07, 0.02, 0.055), "gold", group="spine")
b.prism((0, 0, 1.24), 0.2, 0.235, 0.26, E8, "tunic", scale=(1.0, 0.66), group="chest", start=math.pi / 8)
b.ellipsoid((0, 0, 1.49), (0.25, 0.15, 0.06), "sleeve", 3, E8, group="chest")                                 # shoulders
b.prism((0, 0, 1.5), 0.055, 0.05, 0.1, 6, "skin", group="head")                                                # neck
# head
b.ellipsoid((0, 0, 1.66), (0.115, 0.125, 0.13), "skin", 5, E8, group="head")
b.ellipsoid((0, -0.12, 1.645), (0.03, 0.03, 0.04), "skin", 3, 6, group="head")                                 # nose
b.ellipsoid((0, 0.018, 1.7), (0.125, 0.138, 0.125), "hair", 4, E8, group="head")                               # hair cap
b.ellipsoid((0, 0.075, 1.635), (0.11, 0.07, 0.12), "hair", 3, E8, group="head")                                # back hair
for sx in (-1, 1):
    b.box((sx * 0.048, -0.112, 1.675), (0.03, 0.012, 0.03), "eye", group="head")
    b.ellipsoid((sx * 0.118, 0.0, 1.655), (0.015, 0.03, 0.04), "skin", 3, 6, group="head")                     # ears
b.box((0, -0.118, 1.715), (0.2, 0.02, 0.04), "hair", group="head")                                             # fringe
for side, sx in (("L", 1), ("R", -1)):
    ax = sx * 0.265
    b.ellipsoid((ax, 0, 1.45), (0.07, 0.07, 0.07), "sleeve", 3, 6, group="upper_arm." + side)                  # shoulder joint
    b.prism((ax, 0, 1.17), 0.055, 0.068, 0.3, 6, "sleeve", group="upper_arm." + side)
    b.ellipsoid((ax, 0, 1.17), (0.055, 0.055, 0.05), "skin", 3, 6, group="forearm." + side)                    # elbow
    b.prism((ax, 0, 0.92), 0.04, 0.052, 0.25, 6, "skin", group="forearm." + side)
    b.ellipsoid((ax, 0, 0.865), (0.05, 0.055, 0.065), "skin", 3, 6, group="hand." + side)
    lx = sx * 0.1
    b.prism((lx, 0, 0.53), 0.062, 0.085, 0.43, 6, "trousers", group="thigh." + side)
    b.ellipsoid((lx, 0, 0.53), (0.062, 0.062, 0.055), "trousers", 3, 6, group="shin." + side)                  # knee
    b.prism((lx, 0, 0.1), 0.045, 0.062, 0.43, 6, "trousers", group="shin." + side)
    b.prism((lx, 0, 0.1), 0.065, 0.055, 0.2, 6, "boots", group="shin." + side)                                 # boot shaft
    b.box((lx, -0.055, 0.065), (0.12, 0.26, 0.11), "boots", group="foot." + side)
    b.ellipsoid((lx, -0.17, 0.06), (0.06, 0.06, 0.055), "boots", 3, 6, group="foot." + side)                   # toe cap
body = b.finish(mat)

arm = bpy.data.objects.new("villager_rig", bpy.data.armatures.new("villager_rig"))
bpy.context.scene.collection.objects.link(arm)
bpy.context.view_layer.objects.active = arm
bpy.ops.object.mode_set(mode="EDIT")
for name, (parent, head, tail) in BONES.items():
    eb = arm.data.edit_bones.new(name)
    eb.head, eb.tail = head, tail
    eb.roll = 0
for name, (parent, _, _) in BONES.items():
    if parent:
        arm.data.edit_bones[name].parent = arm.data.edit_bones[parent]
        arm.data.edit_bones[name].use_connect = False
bpy.ops.object.mode_set(mode="OBJECT")
body.parent = arm
mod = body.modifiers.new("Armature", "ARMATURE")
mod.object = arm

# ---------------------------------------------------------------- animation
FPS = 24
bpy.context.scene.render.fps = FPS
bpy.context.view_layer.objects.active = arm
bpy.ops.object.mode_set(mode="POSE")
for pb in arm.pose.bones:
    pb.rotation_mode = "XYZ"

ALL = list(BONES.keys())


def clip(name, last_frame, keys, loop=True):
    """keys: {frame: {bone: (rx, ry, rz) degrees, 'hips_loc': (x, up, forward)}}"""
    act = bpy.data.actions.new(name)
    act.use_fake_user = True
    if arm.animation_data is None:
        arm.animation_data_create()
    arm.animation_data.action = act
    frames = sorted(keys)
    for f in frames:
        pose = keys[f]
        for bone in ALL:
            pb = arm.pose.bones[bone]
            r = pose.get(bone, (0, 0, 0))
            pb.rotation_euler = tuple(math.radians(a) for a in r)
            pb.keyframe_insert("rotation_euler", frame=f, group=bone)
        loc = pose.get("hips_loc", (0, 0, 0))
        arm.pose.bones["hips"].location = loc
        arm.pose.bones["hips"].keyframe_insert("location", frame=f, group="hips")
    act.frame_range = (frames[0], frames[-1]) if hasattr(act, "frame_range") else None
    return act


def cycle(n, last, fn):
    """Sample fn(theta) at n+1 evenly spaced frames over one loop."""
    out = {}
    for i in range(n + 1):
        out[round(last * i / n)] = fn(2 * math.pi * i / n)
    return out


def walk_pose(theta, A, B, C, bob, lean, elbow):
    p = {}
    for side, ph in (("L", 0.0), ("R", math.pi)):
        t = theta + ph
        p["thigh." + side] = (-A * math.cos(t), 0, 0)
        p["shin." + side] = (6 + B * max(0.0, -math.sin(t)), 0, 0)
        p["foot." + side] = (-0.4 * (6 + B * max(0.0, -math.sin(t))) + A * 0.3 * math.cos(t), 0, 0)
        p["upper_arm." + side] = (C * math.cos(t), 0, 0)
        p["forearm." + side] = (-elbow - 0.25 * C * (1 - math.cos(t)), 0, 0)
    p["spine"] = (lean, 0, 0)
    p["chest"] = (lean * 0.5, 0, 3 * math.sin(theta))
    p["head"] = (-lean * 0.8, 0, -3 * math.sin(theta))
    p["hips"] = (0, 0, -3 * math.sin(theta))
    p["hips_loc"] = (0, -bob * abs(math.cos(theta)) + bob * 0.5, 0)
    return p


clip("walk", 24, cycle(8, 24, lambda t: walk_pose(t, 26, 40, 22, 0.035, 3, 14)))
clip("run", 16, cycle(8, 16, lambda t: walk_pose(t, 48, 95, 52, 0.07, 14, 70)))


def idle_pose(t):
    s = math.sin(t)
    return {
        "chest": (1.2 * s, 0, 0), "spine": (0.6 * s, 0, 0), "head": (-0.8 * s + 1.0 * math.sin(2 * t), 0, 2.0 * math.sin(t)),
        "upper_arm.L": (1.0 * s, 0, 4), "upper_arm.R": (1.0 * s, 0, -4),
        "forearm.L": (-8 + 1.0 * s, 0, 0), "forearm.R": (-8 + 1.0 * s, 0, 0),
        "hips_loc": (0, 0.004 * s, 0),
    }


clip("idle", 72, cycle(6, 72, idle_pose))


def stoop(spine, chest, knee):
    return {"spine": (spine, 0, 0), "chest": (chest, 0, 0), "head": (-(spine + chest) * 0.5, 0, 0),
            "thigh.L": (-knee, 0, 0), "thigh.R": (-knee, 0, 0), "shin.L": (knee * 1.6, 0, 0), "shin.R": (knee * 1.6, 0, 0),
            "foot.L": (-knee * 0.6, 0, 0), "foot.R": (-knee * 0.6, 0, 0), "hips_loc": (0, -knee * 0.004, 0)}


# gather: bend, pick up, straighten holding the load, bend again
g0 = {"upper_arm.L": (-5, 0, 3), "upper_arm.R": (-5, 0, -3), "forearm.L": (-10, 0, 0), "forearm.R": (-10, 0, 0)}
g1 = {**stoop(38, 12, 18), "upper_arm.L": (-45, 0, 6), "upper_arm.R": (-45, 0, -6), "forearm.L": (-25, 0, 0), "forearm.R": (-25, 0, 0), "head": (-30, 0, 0)}
g2 = {**stoop(38, 12, 18), "upper_arm.L": (-60, 0, 6), "upper_arm.R": (-60, 0, -6), "forearm.L": (-38, 0, 0), "forearm.R": (-38, 0, 0), "head": (-30, 0, 0)}
g3 = {**stoop(8, 2, 4), "upper_arm.L": (-50, 0, 5), "upper_arm.R": (-50, 0, -5), "forearm.L": (-65, 0, 0), "forearm.R": (-65, 0, 0)}
clip("gather", 48, {0: g0, 12: g1, 22: g2, 34: g3, 48: g0})


# chop: right arm leads overhead, left helps; wood-axe rhythm with a pause after impact
chop_up = {"spine": (-6, 0, 0), "chest": (-10, 0, -6), "upper_arm.R": (-165, 0, -6), "forearm.R": (-35, 0, 0),
           "upper_arm.L": (-120, 0, 8), "forearm.L": (-55, 0, 0), "head": (6, 0, 0),
           "thigh.L": (-8, 0, 0), "thigh.R": (10, 0, 0)}
chop_hit = {"spine": (24, 0, 0), "chest": (18, 0, 6), "upper_arm.R": (-52, 0, -4), "forearm.R": (-8, 0, 0),
            "upper_arm.L": (-60, 0, 8), "forearm.L": (-30, 0, 0), "head": (-18, 0, 0),
            "thigh.L": (-14, 0, 0), "thigh.R": (12, 0, 0), "shin.L": (14, 0, 0), "hips_loc": (0, -0.03, 0)}
chop_mid = {"spine": (8, 0, 0), "chest": (4, 0, 2), "upper_arm.R": (-110, 0, -6), "forearm.R": (-60, 0, 0),
            "upper_arm.L": (-95, 0, 8), "forearm.L": (-70, 0, 0), "thigh.L": (-10, 0, 0), "thigh.R": (11, 0, 0)}
clip("chop", 30, {0: chop_up, 8: chop_mid, 12: chop_hit, 18: chop_hit, 24: chop_mid, 30: chop_up})

# mine: lower, heavier pick swing from the shoulder with a wider stance
mine_up = {"spine": (-4, 0, 0), "chest": (-8, 0, -8), "upper_arm.R": (-140, 0, -8), "forearm.R": (-50, 0, 0),
           "upper_arm.L": (-105, 0, 10), "forearm.L": (-70, 0, 0), "thigh.L": (-14, 0, 6), "thigh.R": (12, 0, -6),
           "shin.L": (14, 0, 0), "shin.R": (10, 0, 0), "hips_loc": (0, -0.05, 0)}
mine_hit = {"spine": (32, 0, 0), "chest": (22, 0, 8), "upper_arm.R": (-40, 0, -4), "forearm.R": (-10, 0, 0),
            "upper_arm.L": (-50, 0, 8), "forearm.L": (-25, 0, 0), "head": (-22, 0, 0), "thigh.L": (-22, 0, 6),
            "thigh.R": (14, 0, -6), "shin.L": (28, 0, 0), "shin.R": (14, 0, 0), "hips_loc": (0, -0.1, 0)}
clip("mine", 36, {0: mine_up, 12: mine_hit, 20: mine_hit, 36: mine_up})

# build: hammer taps with the right hand while the left steadies the work
bh_up = {"spine": (12, 0, 0), "chest": (4, 0, 0), "head": (-12, 0, 0), "upper_arm.R": (-80, 0, -6), "forearm.R": (-85, 0, 0),
         "hand.R": (-20, 0, 0), "upper_arm.L": (-55, 0, 6), "forearm.L": (-50, 0, 0), "thigh.L": (-6, 0, 0), "thigh.R": (6, 0, 0)}
bh_dn = {"spine": (16, 0, 0), "chest": (6, 0, 0), "head": (-14, 0, 0), "upper_arm.R": (-62, 0, -6), "forearm.R": (-28, 0, 0),
         "hand.R": (10, 0, 0), "upper_arm.L": (-55, 0, 6), "forearm.L": (-50, 0, 0), "thigh.L": (-6, 0, 0), "thigh.R": (6, 0, 0)}
clip("build", 24, {0: bh_up, 6: bh_dn, 8: bh_dn, 14: bh_up, 16: bh_up, 20: bh_dn, 22: bh_dn, 24: bh_up})

# attack (one shot): wind up, slash across, recover
a0 = {"upper_arm.L": (-20, 0, 5), "forearm.L": (-30, 0, 0), "forearm.R": (-15, 0, 0)}
a1 = {"spine": (-8, 0, 0), "chest": (-6, 0, -22), "upper_arm.R": (-150, 0, -25), "forearm.R": (-45, 0, 0),
      "upper_arm.L": (-60, 0, 25), "forearm.L": (-40, 0, 0), "thigh.L": (-22, 0, 0), "thigh.R": (18, 0, 0), "shin.R": (18, 0, 0),
      "hips": (0, 0, -12)}
a2 = {"spine": (22, 0, 0), "chest": (14, 0, 26), "upper_arm.R": (-65, 0, 20), "forearm.R": (-8, 0, 0),
      "upper_arm.L": (-35, 0, 10), "forearm.L": (-30, 0, 0), "thigh.L": (-36, 0, 0), "thigh.R": (22, 0, 0), "shin.L": (14, 0, 0),
      "shin.R": (22, 0, 0), "hips": (0, 0, 16), "head": (-14, 0, 0), "hips_loc": (0, -0.05, 0)}
clip("attack", 22, {0: a0, 7: a1, 11: a2, 15: a2, 22: a0}, loop=False)

# defend: guard stance, shield arm raised, knees soft, slight sway
def defend(t):
    s = math.sin(t)
    return {"spine": (4, 0, 0), "chest": (2, 0, 14), "head": (-4, 0, -10), "upper_arm.L": (-75, 0, -12 + 2 * s), "forearm.L": (-100, 0, 0),
            "upper_arm.R": (-35, 0, -18), "forearm.R": (-95, 0, 0), "thigh.L": (-18, 0, 4), "thigh.R": (14, 0, -4),
            "shin.L": (20, 0, 0), "shin.R": (22, 0, 0), "hips": (0, 0, 10), "hips_loc": (0, -0.05 + 0.006 * s, 0)}


clip("defend", 48, cycle(6, 48, defend))

# death (one shot): stagger, drop to the knees, fall onto the back
d0 = {}
d1 = {"spine": (14, 0, 0), "chest": (8, 0, 0), "head": (24, 0, 0), "upper_arm.L": (-30, 0, 14), "upper_arm.R": (-25, 0, -14),
      "thigh.L": (-10, 0, 0), "thigh.R": (6, 0, 0), "shin.L": (14, 0, 0), "shin.R": (10, 0, 0), "hips_loc": (0, -0.04, 0)}
d2 = {"spine": (6, 0, 0), "chest": (4, 0, 0), "head": (14, 0, 0), "upper_arm.L": (10, 0, 25), "upper_arm.R": (10, 0, -25),
      "thigh.L": (-60, 0, 0), "thigh.R": (-50, 0, 0), "shin.L": (110, 0, 0), "shin.R": (100, 0, 0), "foot.L": (-40, 0, 0), "foot.R": (-40, 0, 0),
      "hips_loc": (0, -0.4, 0)}
d3 = {"hips": (-88, 0, 0), "spine": (-4, 0, 0), "chest": (-4, 0, 0), "head": (-10, 0, 0), "upper_arm.L": (20, 0, 55), "upper_arm.R": (14, 0, -50),
      "forearm.L": (-12, 0, 0), "forearm.R": (-20, 0, 0), "thigh.L": (-6, 0, 5), "thigh.R": (4, 0, -8), "shin.L": (6, 0, 0),
      "shin.R": (14, 0, 0), "foot.L": (14, 0, 0), "foot.R": (14, 0, 0), "hips_loc": (0, -0.86, 0)}
clip("death", 40, {0: d0, 9: d1, 20: d2, 32: d3, 40: d3}, loop=False)

# -------- finish: smooth in-between interpolation, reset pose, stats, export
for act in bpy.data.actions:
    if hasattr(act, "fcurves"):
        for fc in act.fcurves:
            for kp in fc.keyframe_points:
                kp.interpolation = "BEZIER"
arm.animation_data.action = bpy.data.actions["idle"]
for pb in arm.pose.bones:
    pb.rotation_euler = (0, 0, 0)
    pb.location = (0, 0, 0)
bpy.ops.object.mode_set(mode="OBJECT")

tris, verts = mesh_stats(body)
print("STATS villager tris=%d verts=%d bones=%d actions=%s" % (tris, verts, len(BONES), [a.name for a in bpy.data.actions]))
export_glb([arm, body], os.path.join(OUT_DIR, "villager_pilot.glb"), animations=True)
