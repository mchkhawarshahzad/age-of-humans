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
    BONES["upper_arm." + side] = ("chest", (sx * 0.235, 0, 1.46), (sx * 0.245, 0, 1.17))
    BONES["forearm." + side] = ("upper_arm." + side, (sx * 0.245, 0, 1.17), (sx * 0.245, 0, 0.92))
    BONES["hand." + side] = ("forearm." + side, (sx * 0.245, 0, 0.92), (sx * 0.245, 0, 0.8))
    BONES["thigh." + side] = ("hips", (sx * 0.1, 0, 0.96), (sx * 0.1, 0, 0.53))
    BONES["shin." + side] = ("thigh." + side, (sx * 0.1, 0, 0.53), (sx * 0.1, 0, 0.1))
    BONES["foot." + side] = ("shin." + side, (sx * 0.1, 0, 0.1), (sx * 0.1, -0.16, 0.03))

# ---------------------------------------------------------------- mesh
b = Builder("villager_body")
N = 10                      # sides of round sections
H = math.pi / N             # start angle so flats face front/back
ELL = (1.0, 0.7)            # torso cross-section: wider than deep


def ring(base, r0, r1, h, color, group, scale=ELL, sides=N, smooth=True):
    b.prism(base, r0, r1, h, sides, color, scale=scale, group=group, start=H, smooth=smooth)


# ---- torso: flared tunic, waist, chest; hem trim, collar, belt, buckle, pouch
ring((0, 0, 0.78), 0.215, 0.175, 0.3, "tunic", "hips")
ring((0, 0, 0.775), 0.22, 0.216, 0.045, "sleeve", "hips")                      # hem trim
ring((0, 0, 1.06), 0.17, 0.175, 0.2, "tunic", "spine")
ring((0, 0, 1.26), 0.175, 0.205, 0.26, "tunic", "chest")
ring((0, 0, 1.04), 0.185, 0.185, 0.05, "belt", "spine", smooth=False)
b.box((0, -0.13, 1.065), (0.07, 0.025, 0.06), "gold", group="spine")          # buckle
b.box((0, -0.133, 1.065), (0.035, 0.03, 0.03), "belt", group="spine")
b.box((0.19, -0.03, 0.97), (0.11, 0.13, 0.14), "wood", group="spine")          # belt pouch
b.box((0.19, -0.03, 1.04), (0.12, 0.14, 0.03), "belt", group="spine")
b.box((-0.18, -0.03, 0.99), (0.05, 0.05, 0.2), "rope", group="spine")           # rope coil end
b.ellipsoid((0, 0, 1.485), (0.235, 0.14, 0.065), "tunic", 3, N, group="chest", smooth=True)   # shoulders
ring((0, 0, 1.5), 0.085, 0.07, 0.05, "cream", "head", scale=(1.0, 1.0), smooth=False)          # linen collar
b.box((0, -0.095, 1.46), (0.09, 0.02, 0.1), "cream", group="chest")            # open neckline
ring((0, 0, 1.5), 0.05, 0.048, 0.1, "skin", "head", scale=(1.0, 1.0))           # neck

# ---- head: face, brows, eyes, nose, mouth, ears, hair
b.ellipsoid((0, 0, 1.675), (0.112, 0.122, 0.128), "skin", 6, N, group="head", smooth=True)
b.ellipsoid((0, -0.03, 1.605), (0.085, 0.085, 0.07), "skin", 4, N, group="head", smooth=True)    # chin and jaw
b.ellipsoid((0, -0.118, 1.655), (0.026, 0.03, 0.04), "skin", 3, 6, group="head", smooth=True)    # nose
for sx in (-1, 1):
    b.box((sx * 0.047, -0.1135, 1.68), (0.04, 0.01, 0.026), "white", group="head")             # eye white
    b.box((sx * 0.047, -0.1185, 1.68), (0.02, 0.008, 0.022), "eye", group="head")              # pupil
    b.box((sx * 0.05, -0.115, 1.717), (0.056, 0.014, 0.014), "hair", group="head", rot=(0, sx * 8, 0))  # brow
    b.ellipsoid((sx * 0.118, 0.0, 1.665), (0.014, 0.028, 0.038), "skin", 3, 6, group="head")  # ear
b.box((0, -0.108, 1.607), (0.05, 0.012, 0.012), "roof_red_dark", group="head")                  # mouth
b.ellipsoid((0, 0.016, 1.71), (0.125, 0.134, 0.115), "hair", 5, N, group="head", smooth=True)    # hair cap
b.ellipsoid((0, 0.07, 1.645), (0.108, 0.075, 0.115), "hair", 4, N, group="head", smooth=True)    # back of hair
b.box((0, -0.118, 1.73), (0.19, 0.022, 0.04), "hair", group="head")                              # fringe
for sx in (-1, 1):
    b.box((sx * 0.112, -0.03, 1.69), (0.024, 0.06, 0.07), "hair", group="head")                  # sideburns

# ---- arms and legs (mirror)
for side, sx in (("L", 1), ("R", -1)):
    ax = sx * 0.245
    ua, fa, ha = "upper_arm." + side, "forearm." + side, "hand." + side
    b.ellipsoid((ax, 0, 1.44), (0.072, 0.072, 0.075), "tunic", 3, 8, group=ua, smooth=True)       # shoulder
    ring((ax, 0, 1.17), 0.052, 0.066, 0.29, "tunic", ua, scale=(1.0, 1.0), sides=8)               # upper sleeve
    ring((ax, 0, 1.15), 0.062, 0.058, 0.05, "sleeve", ua, scale=(1.0, 1.0), sides=8)              # elbow cuff
    b.ellipsoid((ax, 0, 1.17), (0.052, 0.052, 0.048), "skin", 3, 8, group=fa, smooth=True)        # elbow
    ring((ax, 0, 0.92), 0.038, 0.05, 0.25, "skin", fa, scale=(1.0, 1.0), sides=8)                 # forearm
    ring((ax, 0, 0.935), 0.048, 0.048, 0.035, "sleeve", fa, scale=(1.0, 1.0), sides=8)            # wrist band
    b.box((ax, 0, 0.865), (0.07, 0.04, 0.1), "skin", group=ha)                                    # palm
    b.box((ax, 0.0, 0.8), (0.066, 0.036, 0.06), "skin", group=ha)                                 # fingers
    b.box((ax - sx * 0.04, -0.015, 0.87), (0.024, 0.03, 0.06), "skin", group=ha, rot=(0, 0, sx * -12))  # thumb
    lx = sx * 0.1
    th, sh, ft = "thigh." + side, "shin." + side, "foot." + side
    ring((lx, 0, 0.53), 0.062, 0.088, 0.43, "trousers", th, scale=(1.0, 1.0), sides=8)            # thigh
    b.ellipsoid((lx, 0, 0.53), (0.064, 0.064, 0.056), "trousers", 3, 8, group=sh, smooth=True)    # knee
    ring((lx, 0, 0.1), 0.046, 0.062, 0.43, "trousers", sh, scale=(1.0, 1.0), sides=8)             # shin
    for z in (0.3, 0.37, 0.44):
        ring((lx, 0, z), 0.06, 0.06, 0.02, "rope", sh, scale=(1.0, 1.0), sides=8, smooth=False)   # leg bindings
    ring((lx, 0, 0.1), 0.068, 0.058, 0.17, "boots", sh, scale=(1.0, 1.0), sides=8)                # boot shaft
    ring((lx, 0, 0.255), 0.072, 0.072, 0.03, "belt", sh, scale=(1.0, 1.0), sides=8, smooth=False) # boot cuff
    b.box((lx, -0.06, 0.07), (0.12, 0.27, 0.1), "boots", group=ft)                                # foot
    b.ellipsoid((lx, -0.175, 0.062), (0.062, 0.07, 0.055), "boots", 3, 8, group=ft, smooth=True)  # toe cap
    b.box((lx, -0.06, 0.012), (0.125, 0.3, 0.024), "wood_dark", group=ft)                         # sole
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
clip("build", 24, {0: bh_dn, 6: bh_up, 12: bh_dn, 18: bh_up, 24: bh_dn})   # blows at 0 and 12 (half-way: the game spawns sparks there)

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
