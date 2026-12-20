class_name WorldObjectInfo
extends RefCounted

## What the player may learn by clicking a tree or a wild animal. Pure data: rows of
## {key, value, code}; `key` names the row (translated as hud.object.<key>), `code` (optional)
## names an enumerated value (translated as hud.object.v.<code>), otherwise `value` is shown as is.
## Everything is derived from the live simulation, nothing is stored here.

const TREE_NEAR_CELLS: float = 0.9
const ANIMAL_NEAR_CELLS: float = 1.1
const HERD_RADIUS_CELLS: float = 5.0


static func row(key: String, value: String = "", code: String = "") -> Dictionary:
	return {"key": key, "value": value, "code": code}


## The tree whose trunk is nearest to `world_position` (within a click's reach), or null.
static func tree_near(world: WorldManager, world_position: Vector2) -> ResourceNode:
	var grid: GridManager = world.grid
	var centre: Vector2i = grid.world_to_cell(world_position)
	var best: ResourceNode = null
	var best_distance: float = grid.cell_size * TREE_NEAR_CELLS
	for dy: int in range(-1, 2):
		for dx: int in range(-1, 2):
			var node: ResourceNode = world.get_tree_node(centre + Vector2i(dx, dy))
			if node == null or (node.is_depleted() and not node.sapling):
				continue  # a bare stump is not worth selecting
			var distance: float = grid.cell_to_world(node.cell).distance_to(world_position)
			if distance < best_distance:
				best_distance = distance
				best = node
	return best


## Index into `wildlife.animals` of the animal nearest to a click, or -1.
static func animal_near(wildlife: WildlifeSystem, grid: GridManager, world_position: Vector2) -> int:
	var best: int = -1
	var best_distance: float = grid.cell_size * ANIMAL_NEAR_CELLS
	for index: int in range(wildlife.animals.size()):
		var at: Vector2 = (wildlife.animals[index]["pos"] as Vector2) * grid.cell_size
		var distance: float = at.distance_to(world_position)
		if distance < best_distance:
			best_distance = distance
			best = index
	return best


static func tree_info(world: WorldManager, cell: Vector2i, areas: WorkAreaSystem, population: PopulationManager) -> Dictionary:
	var node: ResourceNode = world.get_tree_node(cell)
	if node == null:
		return {}
	var rows: Array[Dictionary] = []
	var stage: String = "sapling" if node.sapling else ("stump" if node.is_depleted() else "mature")
	var ratio: float = float(node.amount) / maxf(1.0, float(node.initial_amount))
	var condition: String = "young" if node.sapling else ("felled" if node.is_depleted() else ("healthy" if ratio > 0.99 else ("cut" if ratio > 0.4 else "nearly_spent")))
	rows.append(row("type", "", "tree"))
	rows.append(row("condition", "", condition))
	rows.append(row("wood", "%d / %d" % [node.amount, node.initial_amount]))
	rows.append(row("growth", "", stage))
	rows.append(row("health", "%d%%" % int(round(clampf(ratio, 0.0, 1.0) * 100.0))))
	var world_position: Vector2 = world.grid.cell_to_world(cell)
	var in_area: bool = false
	if areas != null:
		for area: Dictionary in areas.areas:
			if String(area["kind"]) == "forest" and bool(area["enabled"]) and areas.contains(area, world_position):
				in_area = true
	rows.append(row("in_area", "", "yes" if in_area else "no"))
	var cutters: int = 0
	if population != null:
		for villager_id: Variant in population.villagers.keys():
			var data: VillagerData = population.villagers[villager_id] as VillagerData
			if data != null and data.current_task != null and data.current_task.type == GameEnums.TaskType.GATHER and data.current_task.target_id != VillagerTask.MINING and data.current_task.target_cell == cell and not data.current_task.completed:
				cutters += 1
	rows.append(row("assigned", str(cutters)))
	rows.append(row("regenerates", "", "yes"))
	rows.append(row("available", "", "yes" if stage == "mature" and node.amount > 0 else "no"))
	return {"title_code": "tree", "rows": rows, "cell": cell}


static func animal_info(wildlife: WildlifeSystem, animal_id: int, world: WorldManager) -> Dictionary:
	var index: int = wildlife._index_of(animal_id)
	if index < 0:
		return {}
	var animal: Dictionary = wildlife.animals[index]
	var species: String = String(animal["species"])
	var position: Vector2 = animal["pos"]
	var herd: int = 0
	var herd_moving: bool = false
	for other: Dictionary in wildlife.animals:
		if int(other["id"]) != animal_id and String(other["species"]) == species and (other["pos"] as Vector2).distance_to(position) <= HERD_RADIUS_CELLS:
			herd += 1
			herd_moving = herd_moving or bool(other["moving"])
	var hunted: bool = wildlife.hunt_marks.values().has(animal_id)
	var behaviour: String = "fleeing" if hunted else ("herd_walk" if bool(animal["moving"]) and herd > 0 and herd_moving else ("walking" if bool(animal["moving"]) else ("drinking" if _near_water(world, position) else ("resting" if species == "fox" else "grazing"))))
	var rows: Array[Dictionary] = []
	rows.append(row("species", "", species))
	rows.append(row("health", "100%"))
	rows.append(row("behaviour", "", behaviour))
	rows.append(row("location", "%d, %d" % [int(position.x), int(position.y)]))
	rows.append(row("status", "", "wild"))
	rows.append(row("huntable", "", "yes"))
	rows.append(row("meat", str(wildlife.meat_of(species))))
	rows.append(row("movement", "", "moving" if bool(animal["moving"]) else "still"))
	rows.append(row("herd", str(herd + 1) if herd > 0 else "", "" if herd > 0 else "alone"))
	rows.append(row("hunting", "", "marked" if hunted else "unmarked"))
	return {"title_code": species, "rows": rows, "animal_id": animal_id}


static func _near_water(world: WorldManager, position_cells: Vector2) -> bool:
	if world == null:
		return false
	var cell := Vector2i(int(position_cells.x), int(position_cells.y))
	for dy: int in range(-2, 3):
		for dx: int in range(-2, 3):
			var probe: Vector2i = cell + Vector2i(dx, dy)
			if world.grid.is_inside(probe) and world.terrain[world.grid.index(probe)] == GameEnums.Terrain.WATER:
				return true
	return false
