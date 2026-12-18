extends SceneTree

## Draw calls, objects and primitives for every authored building, character and environment asset, one at a time under the same light and camera (shadows on).
##   xvfb-run -a godot4 --rendering-method gl_compatibility --path . --script tools/asset_benchmark.gd
## Draw calls, objects and primitives do not depend on the (software) renderer.

var _frame: int = 0
var _cases: Array = []
var _index: int = -1
var _current: Node3D = null
var _results: Array = []


func _init() -> void:
	var world := WorldEnvironment.new()
	world.environment = Environment.new()
	root.add_child(world)
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-52, -38, 0)
	sun.shadow_enabled = true
	root.add_child(sun)
	var camera := Camera3D.new()
	camera.position = Vector3(0, 6, 14)
	camera.rotation_degrees = Vector3(-20, 0, 0)
	root.add_child(camera)
	var ground := MeshInstance3D.new()
	ground.mesh = PlaneMesh.new()
	root.add_child(ground)
	_cases = [["(empty scene: ground + light)", func() -> Node3D: return Node3D.new()],
		["villager (Quaternius, before)", func() -> Node3D: return Models3D.build_skinned("Male_Casual", Color.WHITE, 0.0)["model"]]]
	for id: String in ["house", "house_stone", "tower", "bakery", "smithy", "tavern", "chapel", "storage", "woodcutter", "granary", "market", "keep", "farm", "quarry", "iron_mine", "gold_mine", "barracks"]:
		var cells: Vector2i = {"market": Vector2i(3, 2), "keep": Vector2i(3, 3), "farm": Vector2i(3, 3), "barracks": Vector2i(3, 3)}.get(id, Vector2i(2, 2))
		_cases.append(["building " + id, func() -> Node3D: return Models3D.build_building(id, cells)["root"]])
	for id: String in ["villager", "villager_female", "villager_farmer", "villager_woodcutter", "villager_miner", "villager_builder", "soldier", "archer", "spearman", "knight"]:
		_cases.append(["character " + id, func() -> Node3D: return Models3D.authored(id)])
	for id: String in ["deposit_stone_1", "deposit_iron_1", "deposit_gold_1", "stump"]:
		_cases.append(["env " + id, func() -> Node3D:
			var holder := MeshInstance3D.new()
			holder.mesh = Models3D.authored_baked(id, 1.7 if id != "stump" else 0.42, id != "stump")
			return holder])
	for id: String in ["Rock_Medium_1"]:
		_cases.append(["nature " + id + " (Quaternius)", func() -> Node3D:
			var holder := MeshInstance3D.new()
			holder.mesh = Models3D.nature_mesh(id, 1.7, true)
			return holder])


func _glb(name: String) -> Node3D:
	return (load("res://assets/models_pilot/%s.gltf" % name) as PackedScene).instantiate() as Node3D


func _process(_delta: float) -> bool:
	_frame += 1
	if _frame % 6 != 0:
		return false
	if _index >= 0:
		var rs := RenderingServer
		_results.append("%-32s draw calls %3d | objects %3d | primitives %6d" % [
			_cases[_index][0],
			rs.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME),
			rs.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_OBJECTS_IN_FRAME),
			rs.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_PRIMITIVES_IN_FRAME)])
		_current.queue_free()
	_index += 1
	if _index >= _cases.size():
		print("\n".join(_results))
		quit()
		return false
	_current = (_cases[_index][1] as Callable).call()
	root.add_child(_current)
	return false
