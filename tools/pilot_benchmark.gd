extends SceneTree

## Draw calls, objects and primitives for each pilot asset and the game asset it
## would replace, one at a time under the same light and camera (shadows on).
##   xvfb-run -a godot4 --rendering-method gl_compatibility --path . --script tools/pilot_benchmark.gd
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
	_cases = [
		["(empty scene: ground + light)", func() -> Node3D: return Node3D.new()],
		["house (game, kit)", func() -> Node3D: return Models3D.build_building("house", Vector2i(2, 2))["root"]],
		["house_wooden.glb (pilot)", func() -> Node3D: return _glb("house_wooden")],
		["tower (game)", func() -> Node3D: return Models3D.build_rival_structure("tower")["root"]],
		["watchtower.glb (pilot)", func() -> Node3D: return _glb("watchtower")],
		["villager (game, Male_Casual)", func() -> Node3D: return Models3D.build_skinned("Male_Casual", Color.WHITE, 0.0)["model"]],
		["villager_male.glb (pilot)", func() -> Node3D: return _glb("villager_male")],
	]


func _glb(name: String) -> Node3D:
	var model: Node3D = (load("res://assets/models_pilot/%s.gltf" % name) as PackedScene).instantiate() as Node3D
	Models3D.apply_atlas(model)
	return model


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
