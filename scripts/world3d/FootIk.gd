class_name FootIk
extends SkeletonModifier3D
## Foot planting for skinned people. A skeleton modifier, so it runs after the animation has posed the
## skeleton: for each leg it reads where the animation put the foot, moves that point up or down by how
## much the ground under the foot differs from the ground under the body, and bends hip and knee
## (analytic two-bone IK, knee kept on the side the animation bent it) so the foot reaches it.

const MAX_OFFSET: float = 0.35
## Bone names of the two character rigs in the game (the authored villager and the skinned soldiers).
const RIGS: Array = [
	[["thigh.L", "shin.L", "foot.L"], ["thigh.R", "shin.R", "foot.R"]],
	[["UpperLeg.L", "LowerLeg.L", "Foot.L"], ["UpperLeg.R", "LowerLeg.R", "Foot.R"]],
]

## `(x, z) -> world ground height`; set by the view each frame.
var ground: Callable = Callable()
var body_ground: float = 0.0
var legs: Array = []
## Foot offset applied last frame per leg (smoothed so a step does not pop).
var _smooth: PackedFloat32Array = PackedFloat32Array([0.0, 0.0])


## How far to lift (+) or sink (-) a foot: the ground under it relative to the ground under the body,
## limited so a steep step cannot fold the leg.
static func foot_offset(foot_ground: float, body_ground_height: float) -> float:
	return clampf(foot_ground - body_ground_height, -MAX_OFFSET, MAX_OFFSET)


## The leg bones this skeleton uses, or [] when it has none of the known layouts.
static func legs_of(skeleton: Skeleton3D) -> Array:
	if skeleton == null:
		return []
	for layout: Array in RIGS:
		var ok := true
		for leg: Array in layout:
			for bone: String in leg:
				if skeleton.find_bone(bone) < 0:
					ok = false
		if ok:
			return layout
	return []


## Where the middle joint goes: `root` the hip, lengths `l1` (hip to knee) and `l2` (knee to ankle), `target`
## the wanted ankle, `bend` the direction the knee should lean (any vector not along the leg).
## The reach is clamped so the leg can neither overstretch nor fold flat. Pure maths, unit-tested.
static func knee_position(root: Vector3, target: Vector3, l1: float, l2: float, bend: Vector3) -> Vector3:
	var to_target: Vector3 = target - root
	var dist: float = clampf(to_target.length(), absf(l1 - l2) + 0.001, l1 + l2 - 0.001)
	var axis: Vector3 = to_target.normalized() if to_target.length() > 0.0001 else Vector3.DOWN
	var along: float = (l1 * l1 - l2 * l2 + dist * dist) / (2.0 * dist)
	var height: float = sqrt(maxf(l1 * l1 - along * along, 0.0))
	var side: Vector3 = bend - axis * bend.dot(axis)
	side = side.normalized() if side.length() > 0.0001 else axis.cross(Vector3.RIGHT).normalized()
	return root + axis * along + side * height


## Builds and adds the modifier under the skeleton; null when the skeleton has no known legs.
static func attach(skeleton: Skeleton3D) -> FootIk:
	var layout: Array = legs_of(skeleton)
	if layout.is_empty():
		return null
	var modifier := FootIk.new()
	modifier.name = "FootIk"
	modifier.legs = layout
	modifier.active = false
	skeleton.add_child(modifier)
	return modifier


func _process_modification() -> void:
	var skeleton: Skeleton3D = get_skeleton()
	if skeleton == null or not ground.is_valid():
		return
	var to_world: Transform3D = skeleton.global_transform
	var to_local: Transform3D = to_world.affine_inverse()
	for i: int in range(legs.size()):
		var hip: int = skeleton.find_bone(legs[i][0])
		var knee: int = skeleton.find_bone(legs[i][1])
		var ankle: int = skeleton.find_bone(legs[i][2])
		var hip_pos: Vector3 = skeleton.get_bone_global_pose(hip).origin
		var knee_pos: Vector3 = skeleton.get_bone_global_pose(knee).origin
		var ankle_pos: Vector3 = skeleton.get_bone_global_pose(ankle).origin
		var world_ankle: Vector3 = to_world * ankle_pos
		var wanted: float = foot_offset(float(ground.call(world_ankle.x, world_ankle.z)), body_ground)
		_smooth[i] = lerpf(_smooth[i], wanted, 0.35)
		if absf(_smooth[i]) < 0.005:
			continue
		var target: Vector3 = to_local * (world_ankle + Vector3(0, _smooth[i], 0))
		var l1: float = hip_pos.distance_to(knee_pos)
		var l2: float = knee_pos.distance_to(ankle_pos)
		var ankle_basis: Basis = skeleton.get_bone_global_pose(ankle).basis
		var new_knee: Vector3 = knee_position(hip_pos, target, l1, l2, knee_pos - hip_pos)
		_aim(skeleton, hip, knee_pos, new_knee)
		# The knee moved with the hip; now bend the shin to put the ankle on the target.
		var knee_now: Vector3 = skeleton.get_bone_global_pose(knee).origin
		var ankle_now: Vector3 = skeleton.get_bone_global_pose(ankle).origin
		_aim(skeleton, knee, ankle_now, target, knee_now)
		# The foot keeps the pose the animation gave it (flat on the ground), wherever the leg ends up.
		skeleton.set_bone_global_pose(ankle, Transform3D(ankle_basis, skeleton.get_bone_global_pose(ankle).origin))


## Rotates `bone` (about its own origin, or `pivot`) so the point `from` swings onto the ray towards `to`.
func _aim(skeleton: Skeleton3D, bone: int, from: Vector3, to: Vector3, pivot: Variant = null) -> void:
	var pose: Transform3D = skeleton.get_bone_global_pose(bone)
	var origin: Vector3 = pose.origin if pivot == null else (pivot as Vector3)
	var a: Vector3 = (from - origin).normalized()
	var b: Vector3 = (to - origin).normalized()
	if a.length() < 0.5 or b.length() < 0.5 or a.dot(b) > 0.99999:
		return
	var axis: Vector3 = a.cross(b)
	if axis.length() < 0.00001:
		return
	var turn := Basis(axis.normalized(), a.angle_to(b))
	skeleton.set_bone_global_pose(bone, Transform3D(turn * pose.basis, pose.origin))
