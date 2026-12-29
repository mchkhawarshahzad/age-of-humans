class_name WildlifeSystem
extends RefCounted
## Huntable game. Animals graze around a home spot, breed slowly when a few are left, and are
## taken one at a time by hunting lodges, so over-hunting thins out the woods until they recover.
## Positions are in grid cells. The 3D view only draws what this system holds.

signal animal_killed(animal_id: int, species: String, at: Vector2)

const SPECIES: Dictionary = {
	"deer": {"models": ["Deer"], "meat": 10, "count": 16, "length": 2.2, "speed": 1.1, "radius": 6.0, "herd": 3},
	"stag": {"models": ["Stag"], "meat": 14, "count": 5, "length": 2.5, "speed": 1.0, "radius": 6.0, "herd": 1},
	"fox": {"models": ["Fox"], "meat": 3, "count": 7, "length": 1.2, "speed": 1.4, "radius": 7.0, "herd": 1},
}
## How welcoming each biome is to game (BiomeMap order: temperate, steppe, boreal, lush).
const BIOME_GAME: Array[float] = [1.0, 0.45, 0.8, 1.4, 0.2, 0.35, 0.15]
const KEEP_CLEAR_CELLS: float = 14.0
const BREED_INTERVAL: float = 75.0
const RECOVERY_CAP: float = 1.25
const CORPSE_SECONDS: float = 12.0

var grid: GridManager = null
var terrain: PackedByteArray = PackedByteArray()
var biomes: PackedByteArray = PackedByteArray()
## Live animals: {id, species, model, home, pos, target, wait, yaw, moving}
var animals: Array[Dictionary] = []
## Animals that just died, kept for the view to play a death animation: {id, model, pos, yaw, left}
var carcasses: Array[Dictionary] = []
var _next_id: int = 1
var _rng := RandomNumberGenerator.new()
var _breed_timer: float = 0.0
var _initial: Dictionary = {}
var version: int = 0


func populate(grid_manager: GridManager, terrain_values: PackedByteArray, biome_values: PackedByteArray, seed_value: int, keep_origin: Vector2i) -> void:
	grid = grid_manager
	terrain = terrain_values
	biomes = biome_values
	animals.clear()
	carcasses.clear()
	hunt_marks.clear()
	_breed_timer = 0.0
	_initial.clear()
	_rng.seed = seed_value ^ 0x6A3E
	for species: String in SPECIES.keys():
		var data: Dictionary = SPECIES[species]
		var wanted: int = int(data["count"])
		var placed: int = 0
		var attempts: int = 0
		while placed < wanted and attempts < 800:
			attempts += 1
			var cell := Vector2i(_rng.randi_range(3, grid.size.x - 4), _rng.randi_range(3, grid.size.y - 4))
			if not _suitable(cell, species):
				continue
			if Vector2(cell).distance_to(Vector2(keep_origin)) < KEEP_CLEAR_CELLS:
				continue
			# Poorer biomes hold fewer animals: reject in proportion.
			if _rng.randf() > _biome_welcome(cell):
				continue
			var herd: int = mini(int(data["herd"]), wanted - placed)
			for _m: int in range(herd):
				var spot: Vector2 = Vector2(cell) + Vector2(_rng.randf_range(-2.0, 2.0), _rng.randf_range(-2.0, 2.0))
				if _suitable(Vector2i(int(spot.x), int(spot.y)), species):
					_add(species, spot)
					placed += 1
		_initial[species] = placed
	version += 1


func _biome_welcome(cell: Vector2i) -> float:
	if biomes.size() <= grid.index(cell):
		return 1.0
	return clampf(BIOME_GAME[clampi(int(biomes[grid.index(cell)]), 0, BIOME_GAME.size() - 1)], 0.0, 1.0)


## Game lives on open ground and woodland, never in water, on mountains or on stone.
func _suitable(cell: Vector2i, _species: String) -> bool:
	if not grid.is_inside(cell) or grid.is_occupied(cell):
		return false
	var kind: int = int(terrain[grid.index(cell)])
	return kind == GameEnums.Terrain.GRASS or kind == GameEnums.Terrain.FOREST or kind == GameEnums.Terrain.FERTILE or kind == GameEnums.Terrain.HILLS


func _add(species: String, at: Vector2) -> Dictionary:
	var data: Dictionary = SPECIES[species]
	var models: Array = data["models"]
	var animal: Dictionary = {
		"id": _next_id, "species": species, "model": String(models[_rng.randi() % models.size()]),
		"home": at, "pos": at, "target": at, "wait": _rng.randf_range(0.0, 5.0), "yaw": _rng.randf() * TAU, "moving": false,
	}
	_next_id += 1
	animals.append(animal)
	return animal


func count(species: String = "") -> int:
	if species.is_empty():
		return animals.size()
	var n: int = 0
	for animal: Dictionary in animals:
		if String(animal["species"]) == species:
			n += 1
	return n


func meat_of(species: String) -> int:
	return int((SPECIES.get(species, {}) as Dictionary).get("meat", 0))


## Game within `radius` cells of a point.
func game_near(from: Vector2, radius: float) -> int:
	var n: int = 0
	for animal: Dictionary in animals:
		if from.distance_to(animal["pos"] as Vector2) <= radius:
			n += 1
	return n


## Animals a lodge's hunter has picked out: building id -> animal id. They stand still (alert)
## until the shot, so the hunter can walk up to them.
var hunt_marks: Dictionary = {}


func _index_of(animal_id: int) -> int:
	for i: int in range(animals.size()):
		if int(animals[i]["id"]) == animal_id:
			return i
	return -1


## The animal a lodge is hunting now (picking and marking the nearest unmarked one when it has
## none), or {} when nothing is in reach. The animal is not hurt yet.
func hunt_target(building_id: int, from: Vector2, radius: float) -> Dictionary:
	var held: int = _index_of(int(hunt_marks.get(building_id, -1)))
	if held >= 0:
		return animals[held]
	hunt_marks.erase(building_id)
	var taken: Array = hunt_marks.values()
	var best: int = -1
	var best_distance: float = radius
	for i: int in range(animals.size()):
		if taken.has(int(animals[i]["id"])):
			continue
		var distance: float = from.distance_to(animals[i]["pos"] as Vector2)
		if distance <= best_distance:
			best_distance = distance
			best = i
	if best < 0:
		return {}
	hunt_marks[building_id] = int(animals[best]["id"])
	animals[best]["moving"] = false
	return animals[best]


## The player points a hunting lodge at one animal (it must be standing and not already taken).
func mark_for_hunt(building_id: int, animal_id: int) -> bool:
	var index: int = _index_of(animal_id)
	if index < 0 or hunt_marks.values().has(animal_id):
		return false
	hunt_marks[building_id] = animal_id
	animals[index]["moving"] = false
	return true


func clear_hunt(building_id: int) -> void:
	hunt_marks.erase(building_id)


## The shot lands: the animal this lodge marked dies. Returns species/meat like take_nearest.
func kill_marked(building_id: int) -> Dictionary:
	var index: int = _index_of(int(hunt_marks.get(building_id, -1)))
	hunt_marks.erase(building_id)
	if index < 0:
		return {}
	return _kill(index)


## The hunter's kill: the nearest animal in reach dies. Returns its species and meat, or {}.
func take_nearest(from: Vector2, radius: float) -> Dictionary:
	var best: int = -1
	var best_distance: float = radius
	for i: int in range(animals.size()):
		var distance: float = from.distance_to(animals[i]["pos"] as Vector2)
		if distance <= best_distance:
			best_distance = distance
			best = i
	if best < 0:
		return {}
	return _kill(best)


func _kill(best: int) -> Dictionary:
	var victim: Dictionary = animals[best]
	animals.remove_at(best)
	carcasses.append({"id": victim["id"], "model": victim["model"], "pos": victim["pos"], "yaw": victim["yaw"], "left": CORPSE_SECONDS, "fresh": true})
	version += 1
	var species: String = String(victim["species"])
	animal_killed.emit(int(victim["id"]), species, victim["pos"] as Vector2)
	return {"species": species, "meat": meat_of(species), "id": victim["id"]}


func on_simulation_tick(step: float) -> void:
	if grid == null:
		return
	for animal: Dictionary in animals:
		_wander(animal, step)
	for i: int in range(carcasses.size() - 1, -1, -1):
		carcasses[i]["left"] = float(carcasses[i]["left"]) - step
		if float(carcasses[i]["left"]) <= 0.0:
			carcasses.remove_at(i)
	_breed_timer += step
	if _breed_timer >= BREED_INTERVAL:
		_breed_timer = 0.0
		_breed()


func _wander(animal: Dictionary, step: float) -> void:
	if hunt_marks.values().has(int(animal["id"])):
		animal["moving"] = false
		return  # watching the hunter approach
	var species: Dictionary = SPECIES[String(animal["species"])]
	if float(animal["wait"]) > 0.0:
		animal["wait"] = float(animal["wait"]) - step
		animal["moving"] = false
		return
	var pos: Vector2 = animal["pos"]
	if not _suitable(Vector2i(int(pos.x), int(pos.y)), String(animal["species"])):
		# A wall or building went up under the animal: step out to the nearest free ground.
		pos = _nearest_free(pos, String(animal["species"]))
		animal["pos"] = pos
		animal["target"] = pos
		animal["home"] = pos
		animal["moving"] = false
		return
	var to_target: Vector2 = (animal["target"] as Vector2) - pos
	if to_target.length() < 0.15:
		animal["wait"] = _rng.randf_range(3.0, 9.0)
		animal["moving"] = false
		var radius: float = float(species["radius"])
		var home: Vector2 = animal["home"]
		var candidate: Vector2 = home + Vector2(_rng.randf_range(-radius, radius), _rng.randf_range(-radius, radius))
		if _suitable(Vector2i(int(candidate.x), int(candidate.y)), String(animal["species"])) and _clear_line(pos, candidate, String(animal["species"])):
			animal["target"] = candidate
		return
	var next: Vector2 = pos + to_target.normalized() * float(species["speed"]) * step
	if not _suitable(Vector2i(int(next.x), int(next.y)), String(animal["species"])):
		animal["target"] = pos
		return
	animal["pos"] = next
	animal["moving"] = true
	animal["yaw"] = lerp_angle(float(animal["yaw"]), atan2(to_target.x, to_target.y), clampf(step * 4.0, 0.0, 1.0))


## True when every half-cell of the straight line is open ground (no walls or water between).
func _clear_line(from: Vector2, to: Vector2, species: String) -> bool:
	var steps: int = maxi(1, int(ceil(from.distance_to(to) * 2.0)))
	for i: int in range(1, steps + 1):
		var point: Vector2 = from.lerp(to, float(i) / float(steps))
		if not _suitable(Vector2i(int(point.x), int(point.y)), species):
			return false
	return true


func _nearest_free(from: Vector2, species: String) -> Vector2:
	var cell := Vector2i(int(from.x), int(from.y))
	for radius: int in range(1, 8):
		for dy: int in range(-radius, radius + 1):
			for dx: int in range(-radius, radius + 1):
				if maxi(absi(dx), absi(dy)) != radius:
					continue
				var candidate: Vector2i = cell + Vector2i(dx, dy)
				if _suitable(candidate, species):
					return Vector2(candidate) + Vector2(0.5, 0.5)
	return from


## Each species recovers while at least two remain, up to a little above its starting number.
func _breed() -> void:
	for species: String in SPECIES.keys():
		var alive: int = count(species)
		var cap: int = int(ceil(float(int(_initial.get(species, 0))) * RECOVERY_CAP))
		if alive < 2 or alive >= cap:
			continue
		var parents: Array[Dictionary] = []
		for animal: Dictionary in animals:
			if String(animal["species"]) == species:
				parents.append(animal)
		var parent: Dictionary = parents[_rng.randi() % parents.size()]
		var spot: Vector2 = (parent["pos"] as Vector2) + Vector2(_rng.randf_range(-1.5, 1.5), _rng.randf_range(-1.5, 1.5))
		if _suitable(Vector2i(int(spot.x), int(spot.y)), species):
			var calf: Dictionary = _add(species, spot)
			calf["home"] = parent["home"]
			version += 1


func serialize() -> Dictionary:
	var list: Array = []
	for animal: Dictionary in animals:
		var pos: Vector2 = animal["pos"]
		var home: Vector2 = animal["home"]
		list.append({"s": animal["species"], "m": animal["model"], "x": snappedf(pos.x, 0.01), "y": snappedf(pos.y, 0.01), "hx": snappedf(home.x, 0.01), "hy": snappedf(home.y, 0.01)})
	return {"animals": list, "initial": _initial.duplicate(), "breed": _breed_timer}


## Replaces the seeded herd with a saved one.
func restore(state: Dictionary) -> void:
	var list: Variant = state.get("animals", null)
	if typeof(list) != TYPE_ARRAY:
		return
	animals.clear()
	carcasses.clear()
	hunt_marks.clear()
	for entry: Variant in list:
		if typeof(entry) != TYPE_DICTIONARY or not SPECIES.has(String((entry as Dictionary).get("s", ""))):
			continue
		var data: Dictionary = entry
		var animal: Dictionary = _add(String(data["s"]), Vector2(float(data.get("x", 0.0)), float(data.get("y", 0.0))))
		animal["model"] = String(data.get("m", animal["model"]))
		animal["home"] = Vector2(float(data.get("hx", data.get("x", 0.0))), float(data.get("hy", data.get("y", 0.0))))
	var initial: Variant = state.get("initial", {})
	if typeof(initial) == TYPE_DICTIONARY:
		for species: Variant in (initial as Dictionary).keys():
			_initial[String(species)] = int((initial as Dictionary)[species])
	_breed_timer = float(state.get("breed", 0.0))
	version += 1
