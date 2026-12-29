class_name SaveValidator
extends RefCounted

## Defensive validation of versioned save dictionaries.
## Invalid files are rejected before any live game state is modified.

const SCHEMA_VERSION: int = 1


static func validate(state: Variant) -> Dictionary:
	if typeof(state) != TYPE_DICTIONARY:
		return _fail("Save root must be a dictionary.")
	var data: Dictionary = state
	if not data.has("schema_version") or not _is_number(data["schema_version"]):
		return _fail("Missing schema_version.")
	if int(data["schema_version"]) != SCHEMA_VERSION:
		return _fail("Unsupported save schema version: %s" % str(data["schema_version"]))
	var game_version: Variant = data.get("game_version", "")
	if typeof(game_version) != TYPE_STRING or String(game_version).is_empty():
		return _fail("Missing game_version.")
	if not _is_number(data.get("map_seed", null)):
		return _fail("Missing map_seed.")
	if not _is_number(data.get("next_id", null)) or int(data["next_id"]) < 1:
		return _fail("Invalid next_id.")
	for key: String in ["simulation", "calendar", "world", "resources", "camera", "settings"]:
		if typeof(data.get(key, null)) != TYPE_DICTIONARY:
			return _fail("Missing or invalid section: " + key)
	for key: String in ["villagers", "buildings"]:
		if typeof(data.get(key, null)) != TYPE_ARRAY:
			return _fail("Missing or invalid array: " + key)
	var workplaces: Variant = data.get("workplaces", null)
	if workplaces != null:
		if typeof(workplaces) != TYPE_DICTIONARY:
			return _fail("Workplaces section invalid.")
		var workplace_data: Dictionary = workplaces
		if typeof(workplace_data.get("workplaces", [])) != TYPE_ARRAY:
			return _fail("Workplace list invalid.")
		for entry: Variant in workplace_data.get("workplaces", []):
			if typeof(entry) != TYPE_DICTIONARY:
				return _fail("Workplace entry invalid.")
			var workplace: Dictionary = entry
			if not _is_number(workplace.get("building_id", null)):
				return _fail("Workplace building ID invalid.")
			if typeof(workplace.get("workers", null)) != TYPE_ARRAY:
				return _fail("Workplace workers invalid.")
			for worker: Variant in workplace["workers"]:
				if not _is_number(worker) or int(worker) < 0:
					return _fail("Workplace worker ID invalid.")
		for key: String in ["progress", "cycle_counts", "produced"]:
			if typeof(workplace_data.get(key, {})) != TYPE_DICTIONARY:
				return _fail("Workplace " + key + " invalid.")
			for value: Variant in (workplace_data.get(key, {}) as Dictionary).values():
				if not _is_number(value) or not is_finite(float(value)) or float(value) < 0:
					return _fail("Workplace " + key + " value invalid.")

	var calendar: Dictionary = data["calendar"]
	for key: String in ["total_days", "day_progress", "year", "day"]:
		if not _is_number(calendar.get(key, null)):
			return _fail("Calendar field missing: " + key)
	if float(calendar["day_progress"]) < 0.0 or float(calendar["day_progress"]) >= 1.0:
		return _fail("day_progress is outside [0, 1).")
	if typeof(calendar.get("season", "")) != TYPE_STRING:
		return _fail("Calendar season missing.")

	var world: Dictionary = data["world"]
	if not _is_number(world.get("seed", null)):
		return _fail("World seed missing.")
	if typeof(world.get("depleted_trees", null)) != TYPE_ARRAY:
		return _fail("World depleted_trees missing.")

	var resources: Dictionary = data["resources"]
	if typeof(resources.get("inventory", null)) != TYPE_DICTIONARY:
		return _fail("Resource inventory missing.")
	var inventory: Dictionary = resources["inventory"]
	for resource_id: Variant in inventory.keys():
		var amount: Variant = inventory[resource_id]
		if not _is_number(amount) or float(amount) < 0.0:
			return _fail("Negative or invalid resource amount for " + String(resource_id))

	var camera: Dictionary = data["camera"]
	if not _is_vector2(camera.get("position", null)):
		return _fail("Camera position missing.")
	if not _is_number(camera.get("orientation", null)):
		return _fail("Camera orientation missing.")
	var orientation: int = int(camera["orientation"])
	if orientation < 0 or orientation > 3:
		return _fail("Camera orientation must be 0..3.")

	var villagers: Array = data["villagers"]
	var seen_ids: Dictionary = {}
	for entry: Variant in villagers:
		if typeof(entry) != TYPE_DICTIONARY:
			return _fail("Villager entry is not a dictionary.")
		var villager: Dictionary = entry
		if not _is_number(villager.get("id", null)) or int(villager["id"]) < 0:
			return _fail("Villager id invalid.")
		var villager_id: int = int(villager["id"])
		if seen_ids.has(villager_id):
			return _fail("Duplicate villager id: " + str(villager_id))
		seen_ids[villager_id] = true
		if not _is_vector2(villager.get("position", null)):
			return _fail("Villager position invalid.")
		if typeof(villager.get("profession", "")) != TYPE_STRING:
			return _fail("Villager profession invalid.")
		if typeof(villager.get("task", null)) != TYPE_DICTIONARY:
			return _fail("Villager task invalid.")

	var buildings: Array = data["buildings"]
	seen_ids.clear()
	for entry: Variant in buildings:
		if typeof(entry) != TYPE_DICTIONARY:
			return _fail("Building entry is not a dictionary.")
		var building: Dictionary = entry
		if not _is_number(building.get("id", null)):
			return _fail("Building id invalid.")
		var building_id: int = int(building["id"])
		if seen_ids.has(building_id):
			return _fail("Duplicate building id: " + str(building_id))
		seen_ids[building_id] = true
		if typeof(building.get("definition_id", "")) != TYPE_STRING:
			return _fail("Building definition_id invalid.")
		if not _is_vector2(building.get("origin", null)):
			return _fail("Building origin invalid.")
		if not _is_number(building.get("progress", null)):
			return _fail("Building progress invalid.")
		if not _is_number(building.get("state", null)):
			return _fail("Building state invalid.")
		if typeof(building.get("costs_deducted", false)) != TYPE_BOOL:
			return _fail("Building costs_deducted flag invalid.")

	return {"ok": true, "error": ""}


static func _is_number(value: Variant) -> bool:
	return typeof(value) == TYPE_INT or typeof(value) == TYPE_FLOAT


static func _is_vector2(value: Variant) -> bool:
	if typeof(value) != TYPE_ARRAY:
		return false
	var items: Array = value
	if items.size() != 2:
		return false
	return _is_number(items[0]) and _is_number(items[1])


static func _fail(reason: String) -> Dictionary:
	return {"ok": false, "error": reason}
