class_name NightLights
extends Node3D

## Torches, lanterns and forge fires. Flames are cheap emissive meshes parented to their
## building. A small pool of real OmniLight3D nodes is handed, every few frames, to the
## lamps nearest the camera, so a big town costs the same as a small one.
## Presentation only: it reads the building list and the working state, nothing else.

const CELL: float = 2.0
## Lamp spots per building type: [x share of width, height, z share of depth, kind].
## +z is the door side. Kinds: "torch" (night), "lantern" (night, warm), "forge" (while working).
const SPOTS: Dictionary = {
	"keep": [[-0.34, 1.5, 0.5, "torch"], [0.34, 1.5, 0.5, "torch"]],
	"tower": [[0.0, 3.0, 0.52, "torch"]],
	"gate": [[-0.42, 2.2, 0.0, "torch"], [0.42, 2.2, 0.0, "torch"]],
	"house": [[0.28, 1.2, 0.52, "lantern"]],
	"tavern": [[-0.3, 1.4, 0.52, "lantern"], [0.3, 1.4, 0.52, "lantern"]],
	"chapel": [[0.0, 1.3, 0.52, "lantern"]],
	"market": [[-0.4, 1.3, 0.5, "torch"], [0.4, 1.3, 0.5, "torch"]],
	"barracks": [[-0.3, 1.5, 0.52, "torch"], [0.3, 1.5, 0.52, "torch"]],
	"tech_center": [[-0.3, 1.5, 0.52, "torch"], [0.3, 1.5, 0.52, "torch"]],
	"storage": [[0.3, 1.2, 0.52, "lantern"]],
	"granary": [[0.3, 1.2, 0.52, "lantern"]],
	"fishing_hut": [[0.0, 1.1, 0.0, "lantern"]],
	"dock": [[0.35, 0.9, 0.45, "lantern"]],
	"hunting_lodge": [[0.3, 1.2, 0.52, "lantern"]],
	"smithy": [[0.2, 1.2, 0.52, "forge"], [-0.25, 1.3, 0.52, "torch"]],
}
const NIGHT_ON: float = 0.12
const REASSIGN_SECONDS: float = 0.35

var max_lights: int = 12
var _lamps: Dictionary = {}  # building id -> Array of {"node": Node3D, "kind": String, "phase": float}
var _pool: Array[OmniLight3D] = []
var _flame_mesh: Mesh = null
var _flame_material: StandardMaterial3D = null
var _post_mesh: Mesh = null
var _post_material: StandardMaterial3D = null
var _timer: float = 0.0
var _night: float = 0.0


func _ready() -> void:
	var sphere := SphereMesh.new()
	sphere.radius = 0.11
	sphere.height = 0.3
	sphere.radial_segments = 6
	sphere.rings = 3
	_flame_mesh = sphere
	_flame_material = StandardMaterial3D.new()
	_flame_material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_flame_material.albedo_color = Color(1.0, 0.62, 0.2)
	_flame_material.emission_enabled = true
	_flame_material.emission = Color(1.0, 0.5, 0.12)
	_flame_material.emission_energy_multiplier = 2.6
	var post := CylinderMesh.new()
	post.top_radius = 0.035
	post.bottom_radius = 0.045
	post.height = 0.5
	post.radial_segments = 5
	_post_mesh = post
	_post_material = StandardMaterial3D.new()
	_post_material.albedo_color = Color("#4a3321")


## Adds the lamps of one building under `holder` (the building's node). Safe to call again
## after the model is rebuilt: the old lamps are dropped first.
func register(building_id: int, holder: Node3D, definition_id: String, cells: Vector2i, complete: bool) -> void:
	unregister(building_id)
	if not complete or not SPOTS.has(definition_id):
		return
	var width: float = float(cells.x) * CELL
	var depth: float = float(cells.y) * CELL
	var lamps: Array = []
	var index: int = 0
	for spot: Array in SPOTS[definition_id]:
		var anchor := Node3D.new()
		anchor.name = "Lamp"
		anchor.position = Vector3(float(spot[0]) * width, float(spot[1]), float(spot[2]) * depth)
		var post_node := MeshInstance3D.new()
		post_node.mesh = _post_mesh
		post_node.material_override = _post_material
		post_node.position = Vector3(0, -0.28, 0)
		post_node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		anchor.add_child(post_node)
		var flame := MeshInstance3D.new()
		flame.mesh = _flame_mesh
		flame.material_override = _flame_material
		flame.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		flame.visible = false
		anchor.add_child(flame)
		holder.add_child(anchor)
		lamps.append({"node": anchor, "flame": flame, "kind": String(spot[3]), "phase": float(building_id * 7 + index) * 1.7})
		index += 1
	_lamps[building_id] = lamps


func unregister(building_id: int) -> void:
	if _lamps.has(building_id):
		for lamp: Dictionary in _lamps[building_id]:
			var node: Node3D = lamp["node"] as Node3D
			if is_instance_valid(node):
				node.queue_free()
		_lamps.erase(building_id)


func clear() -> void:
	for id: Variant in _lamps.keys().duplicate():
		unregister(int(id))


## True while this lamp should burn.
func _lit(lamp: Dictionary, working: bool) -> bool:
	if String(lamp["kind"]) == "forge":
		return working
	return _night > NIGHT_ON


## Call every frame. `is_working` takes a building id and returns whether it is at work.
func update(delta: float, night: float, view_centre: Vector3, time: float, is_working: Callable) -> void:
	_night = night
	var candidates: Array = []
	for id: Variant in _lamps.keys():
		var working: bool = is_working.is_valid() and bool(is_working.call(int(id)))
		for lamp: Dictionary in _lamps[id]:
			var node: Node3D = lamp["node"] as Node3D
			if not is_instance_valid(node):
				continue
			var lit: bool = _lit(lamp, working)
			var flame: Node3D = lamp["flame"] as Node3D
			if flame.visible != lit:
				flame.visible = lit
			if lit:
				var flicker: float = 1.0 + 0.18 * sin(time * 11.0 + float(lamp["phase"])) + 0.1 * sin(time * 23.0 + float(lamp["phase"]) * 2.0)
				flame.scale = Vector3(flicker * 0.9, flicker * 1.15, flicker * 0.9)
				candidates.append({"lamp": lamp, "node": node})
	_timer -= delta
	if _timer > 0.0:
		_flicker_lights(time)
		return
	_timer = REASSIGN_SECONDS
	_ensure_pool()
	candidates.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
		return (a["node"] as Node3D).global_position.distance_squared_to(view_centre) < (b["node"] as Node3D).global_position.distance_squared_to(view_centre))
	for i: int in range(_pool.size()):
		var light: OmniLight3D = _pool[i]
		if i < candidates.size():
			var node: Node3D = candidates[i]["node"] as Node3D
			light.global_position = node.global_position + Vector3(0, 0.2, 0)
			light.set_meta("phase", float((candidates[i]["lamp"] as Dictionary)["phase"]))
			light.visible = true
		else:
			light.visible = false
	_flicker_lights(time)


func _flicker_lights(time: float) -> void:
	for light: OmniLight3D in _pool:
		if light.visible:
			var phase: float = float(light.get_meta("phase", 0.0))
			light.light_energy = 1.7 + 0.35 * sin(time * 10.0 + phase) + 0.2 * sin(time * 19.0 + phase * 3.0)


func _ensure_pool() -> void:
	while _pool.size() < max_lights:
		var light := OmniLight3D.new()
		light.light_color = Color(1.0, 0.68, 0.34)
		light.omni_range = 7.5
		light.omni_attenuation = 1.4
		light.shadow_enabled = false
		light.visible = false
		add_child(light)
		_pool.append(light)
	while _pool.size() > max_lights:
		var extra: OmniLight3D = _pool.pop_back()
		extra.queue_free()


func lamp_count() -> int:
	var total: int = 0
	for id: Variant in _lamps.keys():
		total += (_lamps[id] as Array).size()
	return total
