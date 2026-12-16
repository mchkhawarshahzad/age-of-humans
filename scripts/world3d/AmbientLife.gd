class_name AmbientLife
extends Node3D

## Decorative animals that graze and wander: cows and horses on meadows, deer
## and foxes at the forest edge. They have no gameplay effect. Models come from
## assets/models/props (see Models3D.prop_fit); missing files are skipped.

const CELL: float = 2.0
const HERDS: Array[Dictionary] = [
	{"terrain": [4], "species": ["Cow", "Cow", "Bull"], "size": 4, "count": 5, "length": 2.2, "speed": 0.7, "radius": 4.5},
	{"terrain": [4, 0], "species": ["Horse", "Horse_White", "Donkey", "Alpaca"], "size": 3, "count": 3, "length": 2.5, "speed": 1.0, "radius": 6.0},
	{"terrain": [1], "species": ["Deer", "Stag"], "size": 3, "count": 3, "length": 2.2, "speed": 1.1, "radius": 6.0},
	{"terrain": [3], "species": ["BoatWSail", "Viking_boat"], "size": 1, "count": 3, "length": 3.6, "speed": 0.5, "radius": 5.0, "water": true},
	{"terrain": [3], "species": ["Fish1", "Fish2", "Fish3"], "size": 4, "count": 5, "length": 0.9, "speed": 0.9, "radius": 3.5, "water": true},
	{"terrain": [3], "species": ["Dolphin"], "size": 1, "count": 1, "length": 2.2, "speed": 1.3, "radius": 5.0, "water": true},
	{"terrain": [4, 0], "species": ["Husky", "ShibaInu"], "size": 1, "count": 2, "length": 1.1, "speed": 1.5, "radius": 8.0},
	{"terrain": [1], "species": ["Fox"], "size": 1, "count": 2, "length": 1.2, "speed": 1.4, "radius": 7.0},
]
const KEEP_CLEAR_CELLS: float = 16.0

var grid: GridManager = null
var _terrain: PackedByteArray = PackedByteArray()
var _animals: Array[Dictionary] = []
var _rng := RandomNumberGenerator.new()
var _signature: String = ""
var _time: float = 0.0


func populate(terrain: PackedByteArray, grid_manager: GridManager, seed_value: int) -> void:
	var signature: String = "%d:%d" % [seed_value, terrain.size()]
	grid = grid_manager
	_terrain = terrain
	if signature == _signature and not _animals.is_empty():
		return
	_signature = signature
	for child: Node in get_children():
		child.queue_free()
	_animals.clear()
	if grid == null or terrain.is_empty():
		return
	_rng.seed = seed_value ^ 0xA11CE
	var centre := Vector2(float(grid.size.x) * 0.5, float(grid.size.y) * 0.5)
	for herd: Dictionary in HERDS:
		var wanted_terrain: Array = herd["terrain"]
		var placed: int = 0
		for _attempt: int in range(400):
			if placed >= int(herd["count"]):
				break
			var cell := Vector2i(_rng.randi_range(3, grid.size.x - 4), _rng.randi_range(3, grid.size.y - 4))
			if not wanted_terrain.has(int(_terrain[grid.index(cell)])) or not _free(cell):
				continue
			if Vector2(cell).distance_to(centre) < KEEP_CLEAR_CELLS:
				continue
			if int(herd["terrain"][0]) == 1 and not _near_open_ground(cell):
				continue
			if bool(herd.get("water", false)) and not _open_water(cell):
				continue
			var species: Array = herd["species"]
			var members: int = 0
			for _m: int in range(int(herd["size"])):
				var offset := Vector2(_rng.randf_range(-2.0, 2.0), _rng.randf_range(-2.0, 2.0))
				if _add_animal(String(species[_rng.randi() % species.size()]), Vector2(cell) + offset, herd):
					members += 1
			if members > 0:
				placed += 1


const GAME_SPECIES: Array[String] = ["Deer", "Stag", "Fox"]
const HUNT_RADIUS: float = 26.0
const RESPAWN_SECONDS: float = 90.0


## A hunter has made a kill: the nearest game animal within reach falls, lies
## there for a while, and is replaced by a new one near its home later.
func hunt(from_cell: Vector2) -> void:
	var best: int = -1
	var best_distance: float = HUNT_RADIUS
	for i: int in range(_animals.size()):
		var animal: Dictionary = _animals[i]
		if not GAME_SPECIES.has(String(animal["species"])) or String(animal["state"]) == "dead":
			continue
		var distance: float = from_cell.distance_to(animal["pos"])
		if distance < best_distance:
			best_distance = distance
			best = i
	if best < 0:
		return
	var victim: Dictionary = _animals[best]
	victim["state"] = "dead"
	victim["dead_for"] = 0.0
	var node: Node3D = victim["node"] as Node3D
	var player: AnimationPlayer = Models3D._find_animation_player(node)
	if player != null:
		for clip: String in player.get_animation_list():
			if clip.to_lower().contains("death"):
				var animation: Animation = player.get_animation(clip)
				animation.loop_mode = Animation.LOOP_NONE
				player.play(clip)
				return
	node.rotation.z = PI * 0.5


func _add_animal(species: String, at: Vector2, herd: Dictionary) -> bool:
	if not Models3D.prop_exists(species):
		return false
	var model: Node3D = Models3D.prop_fit(species, float(herd["length"]) * _rng.randf_range(0.9, 1.1))
	if model == null:
		return false
	add_child(model)
	model.position = Vector3(at.x * CELL, 0.0, at.y * CELL)
	var yaw: float = _rng.randf() * TAU
	model.rotation.y = yaw
	_animals.append({
		"water": bool(herd.get("water", false)), "node": model, "species": species, "home": at, "pos": at, "target": at, "speed": float(herd["speed"]),
		"radius": float(herd["radius"]), "wait": _rng.randf_range(0.0, 4.0), "yaw": yaw, "state": "",
	})
	if bool(herd.get("water", false)):
		model.position.y = -0.1
	else:
		Models3D.play_any(model, ["eating", "idle"])
	return true


## Deep enough for a boat: water on every side for three cells.
func _open_water(cell: Vector2i) -> bool:
	for dy: int in range(-3, 4):
		for dx: int in range(-3, 4):
			var other := Vector2i(cell.x + dx, cell.y + dy)
			if not grid.is_inside(other) or int(_terrain[grid.index(other)]) != 3:
				return false
	return true


func _free(cell: Vector2i) -> bool:
	return grid.is_inside(cell) and not grid.is_occupied(cell)


## Deer and foxes stand where forest meets open grass.
func _near_open_ground(cell: Vector2i) -> bool:
	for offset: Vector2i in [Vector2i(3, 0), Vector2i(-3, 0), Vector2i(0, 3), Vector2i(0, -3)]:
		var other: Vector2i = cell + offset
		if grid.is_inside(other) and int(_terrain[grid.index(other)]) == 0:
			return true
	return false


func _walkable(cell: Vector2i, water: bool = false) -> bool:
	if not _free(cell):
		return false
	if water:
		return int(_terrain[grid.index(cell)]) == 3
	var kind: int = int(_terrain[grid.index(cell)])
	return kind != 3 and kind != 7 and kind != 2 and kind != 6


func _process(delta: float) -> void:
	_time += delta
	for animal: Dictionary in _animals:
		var node: Node3D = animal["node"] as Node3D
		if not is_instance_valid(node):
			continue
		if bool(animal["water"]):
			node.position.y = -0.1 + sin(_time * 1.3 + float(animal["home"].x)) * 0.05
			node.rotation.z = sin(_time * 0.9 + float(animal["home"].y)) * 0.04
		if String(animal["state"]) == "dead":
			animal["dead_for"] = float(animal["dead_for"]) + delta
			var gone: float = float(animal["dead_for"])
			if gone > 20.0:
				node.position.y = -clampf((gone - 20.0) * 0.3, 0.0, 1.5)
			if gone > RESPAWN_SECONDS:
				node.rotation.z = 0.0
				node.position = Vector3(float(animal["home"].x) * CELL, 0.0, float(animal["home"].y) * CELL)
				animal["pos"] = animal["home"]
				animal["target"] = animal["home"]
				animal["state"] = ""
				animal["wait"] = 2.0
			continue
		var pos: Vector2 = animal["pos"]
		var target: Vector2 = animal["target"]
		var to_target: Vector2 = target - pos
		if float(animal["wait"]) > 0.0:
			animal["wait"] = float(animal["wait"]) - delta
			_set_state(animal, node, "rest")
			continue
		if to_target.length() < 0.15:
			animal["wait"] = _rng.randf_range(3.0, 9.0)
			var home: Vector2 = animal["home"]
			var radius: float = float(animal["radius"])
			var candidate: Vector2 = home + Vector2(_rng.randf_range(-radius, radius), _rng.randf_range(-radius, radius))
			if _walkable(Vector2i(int(candidate.x), int(candidate.y)), bool(animal["water"])):
				animal["target"] = candidate
			continue
		var next: Vector2 = pos + to_target.normalized() * float(animal["speed"]) * delta
		if not _walkable(Vector2i(int(next.x), int(next.y)), bool(animal["water"])):
			animal["target"] = pos
			continue
		animal["pos"] = next
		_set_state(animal, node, "walk")
		var want_yaw: float = atan2(to_target.x, to_target.y)
		animal["yaw"] = lerp_angle(float(animal["yaw"]), want_yaw, clampf(delta * 4.0, 0.0, 1.0))
		node.rotation.y = float(animal["yaw"])
		node.position.x = next.x * CELL
		node.position.z = next.y * CELL


func _set_state(animal: Dictionary, node: Node3D, state: String) -> void:
	if String(animal["state"]) == state:
		return
	animal["state"] = state
	Models3D.play_any(node, ["walk"] if state == "walk" else ["eating", "idle"])
