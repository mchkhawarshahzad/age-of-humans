class_name RiderPose
extends SkeletonModifier3D
## Sits a skinned character on a horse. A skeleton modifier, so it runs after the animation has posed the skeleton:
## the thighs go out over the barrel with the knees forward, the shins hang with the feet in the stirrups, the
## hands come forward to the reins and the back leans a little into the ride. Works from the bone lengths, so it
## fits both character rigs in the game (see `FootIk.RIGS`).

const ARMS: Array = [
	[["upper_arm.L", "forearm.L", "hand.L"], ["upper_arm.R", "forearm.R", "hand.R"]],
	[["UpperArm.L", "LowerArm.L", "Palm.L"], ["UpperArm.R", "LowerArm.R", "Palm.R"]],
]

var legs: Array = []
var arms: Array = []
## Which way the character faces in skeleton space, and the side (+1 = the model's left bone chain's x sign).
var forward: Vector3 = Vector3(0, 0, 1)


static func attach(skeleton: Skeleton3D) -> RiderPose:
	var leg_layout: Array = FootIk.legs_of(skeleton)
	if leg_layout.is_empty():
		return null
	var existing: Node = skeleton.get_node_or_null("RiderPose")
	if existing != null:
		return existing as RiderPose
	var pose := RiderPose.new()
	pose.name = "RiderPose"
	pose.legs = leg_layout
	for layout: Array in ARMS:
		var ok := true
		for arm: Array in layout:
			for bone: String in arm:
				if skeleton.find_bone(bone) < 0:
					ok = false
		if ok:
			pose.arms = layout
	skeleton.add_child(pose)
	return pose


## Where a two-bone limb's middle joint sits when the end is at `target` (same maths the foot planting uses).
func _reach(skeleton: Skeleton3D, names: Array, target: Vector3, bend: Vector3) -> void:
	var root: int = skeleton.find_bone(names[0])
	var mid: int = skeleton.find_bone(names[1])
	var end: int = skeleton.find_bone(names[2])
	var root_pos: Vector3 = skeleton.get_bone_global_pose(root).origin
	var mid_pos: Vector3 = skeleton.get_bone_global_pose(mid).origin
	var end_pos: Vector3 = skeleton.get_bone_global_pose(end).origin
	var l1: float = root_pos.distance_to(mid_pos)
	var l2: float = mid_pos.distance_to(end_pos)
	var new_mid: Vector3 = FootIk.knee_position(root_pos, target, l1, l2, bend)
	_aim(skeleton, root, mid_pos, new_mid, root_pos)
	var mid_now: Vector3 = skeleton.get_bone_global_pose(mid).origin
	var end_now: Vector3 = skeleton.get_bone_global_pose(end).origin
	_aim(skeleton, mid, end_now, target, mid_now)


func _aim(skeleton: Skeleton3D, bone: int, from: Vector3, to: Vector3, pivot: Vector3) -> void:
	var pose: Transform3D = skeleton.get_bone_global_pose(bone)
	var a: Vector3 = (from - pivot).normalized()
	var b: Vector3 = (to - pivot).normalized()
	if a.length() < 0.5 or b.length() < 0.5 or a.dot(b) > 0.99999:
		return
	var axis: Vector3 = a.cross(b)
	if axis.length() < 0.00001:
		return
	skeleton.set_bone_global_pose(bone, Transform3D(Basis(axis.normalized(), a.angle_to(b)) * pose.basis, pose.origin))


func _process_modification() -> void:
	var skeleton: Skeleton3D = get_skeleton()
	if skeleton == null:
		return
	# Lean forward a touch from the hips.
	var hips: int = skeleton.find_bone("hips") if skeleton.find_bone("hips") >= 0 else skeleton.find_bone("Hips")
	if hips >= 0:
		var hip_pose: Transform3D = skeleton.get_bone_global_pose(hips)
		skeleton.set_bone_global_pose(hips, Transform3D(Basis(Vector3.RIGHT, 0.08) * hip_pose.basis, hip_pose.origin))
	for i: int in range(legs.size()):
		var hip_bone: int = skeleton.find_bone(legs[i][0])
		var hip_at: Vector3 = skeleton.get_bone_global_pose(hip_bone).origin
		var reach: float = skeleton.get_bone_global_pose(skeleton.find_bone(legs[i][1])).origin.distance_to(hip_at) * 2.0
		var side: float = 1.0 if String(legs[i][0]).ends_with(".L") else -1.0
		# Feet rest in stirrups low on the flank, a little forward of the hip; knees lead forward.
		var target: Vector3 = hip_at + Vector3(side * 0.30 * reach, -0.8 * reach, -0.02 * reach)
		_reach(skeleton, legs[i], target, forward * 0.8 + Vector3(side * 0.5, 0.15, 0.0))
	var chest: int = skeleton.find_bone("chest") if skeleton.find_bone("chest") >= 0 else skeleton.find_bone("Chest")
	for i: int in range(arms.size()):
		var shoulder: int = skeleton.find_bone(arms[i][0])
		var shoulder_at: Vector3 = skeleton.get_bone_global_pose(shoulder).origin
		var arm_len: float = skeleton.get_bone_global_pose(skeleton.find_bone(arms[i][1])).origin.distance_to(shoulder_at) * 2.0
		var side: float = 1.0 if String(arms[i][0]).ends_with(".L") else -1.0
		var hand_target: Vector3 = shoulder_at + Vector3(-side * 0.05 * arm_len, -0.62 * arm_len, 0.7 * arm_len)
		_reach(skeleton, arms[i], hand_target, Vector3(side * 0.7, -0.5, -0.2))
	if chest < 0:
		return
