class_name DefinitionRepository
extends RefCounted

## Loads versioned JSON definition files and turns them into typed Resources.
## Static definitions are kept separate from runtime entity state.

const RESOURCES_PATH: String = "res://data/resources/resources.json"
const PROFESSIONS_PATH: String = "res://data/professions/professions.json"
const BUILDINGS_PATH: String = "res://data/buildings/buildings.json"
const SEASONS_PATH: String = "res://data/seasons/seasons.json"
const NAMES_PATH: String = "res://data/units/villager_names.json"
const TERRAINS_PATH: String = "res://data/world/terrains.json"
const WORKPLACES_PATH: String = "res://data/production/workplaces.json"


static func load_json(path: String) -> Variant:
	if not FileAccess.file_exists(path):
		push_error("DefinitionRepository: missing file: " + path)
		return null
	var file: FileAccess = FileAccess.open(path, FileAccess.READ)
	if file == null:
		push_error("DefinitionRepository: cannot open file: " + path)
		return null
	var text: String = file.get_as_text()
	file.close()
	var parsed: Variant = JSON.parse_string(text)
	if parsed == null:
		push_error("DefinitionRepository: invalid JSON: " + path)
	return parsed


static func load_resources() -> Array[ResourceDefinition]:
	var result: Array[ResourceDefinition] = []
	var parsed: Variant = load_json(RESOURCES_PATH)
	if typeof(parsed) != TYPE_ARRAY:
		return result
	for entry: Variant in parsed:
		if typeof(entry) == TYPE_DICTIONARY:
			var definition: ResourceDefinition = ResourceDefinition.from_dictionary(entry)
			if definition.is_valid():
				result.append(definition)
	return result


static func load_professions() -> Array[ProfessionDefinition]:
	var result: Array[ProfessionDefinition] = []
	var parsed: Variant = load_json(PROFESSIONS_PATH)
	if typeof(parsed) != TYPE_ARRAY:
		return result
	for entry: Variant in parsed:
		if typeof(entry) == TYPE_DICTIONARY:
			var definition: ProfessionDefinition = ProfessionDefinition.from_dictionary(entry)
			if definition.is_valid():
				result.append(definition)
	return result


static func load_buildings() -> Array[BuildingDefinition]:
	var result: Array[BuildingDefinition] = []
	var parsed: Variant = load_json(BUILDINGS_PATH)
	if typeof(parsed) != TYPE_ARRAY:
		return result
	for entry: Variant in parsed:
		if typeof(entry) == TYPE_DICTIONARY:
			var definition: BuildingDefinition = BuildingDefinition.from_dictionary(entry)
			if definition.is_valid():
				result.append(definition)
	return result


static func load_seasons() -> Array[SeasonDefinition]:
	var result: Array[SeasonDefinition] = []
	var parsed: Variant = load_json(SEASONS_PATH)
	if typeof(parsed) != TYPE_ARRAY:
		return result
	for entry: Variant in parsed:
		if typeof(entry) == TYPE_DICTIONARY:
			var definition: SeasonDefinition = SeasonDefinition.from_dictionary(entry)
			if definition.is_valid():
				result.append(definition)
	return result


static func load_terrains() -> Array[TerrainDefinition]:
	var result: Array[TerrainDefinition] = []
	var parsed: Variant = load_json(TERRAINS_PATH)
	if typeof(parsed) != TYPE_ARRAY:
		return result
	for entry: Variant in parsed:
		if typeof(entry) == TYPE_DICTIONARY:
			var definition: TerrainDefinition = TerrainDefinition.from_dictionary(entry)
			if definition.is_valid():
				result.append(definition)
	return result


static func load_workplaces() -> Array[WorkplaceDefinition]:
	var result: Array[WorkplaceDefinition] = []
	var parsed: Variant = load_json(WORKPLACES_PATH)
	var entries: Variant = []
	if typeof(parsed) == TYPE_DICTIONARY:
		var document: Dictionary = parsed
		entries = document.get("workplaces", [])
	elif typeof(parsed) == TYPE_ARRAY:
		entries = parsed
	if typeof(entries) != TYPE_ARRAY:
		return result
	for entry: Variant in entries:
		if typeof(entry) == TYPE_DICTIONARY:
			var definition: WorkplaceDefinition = WorkplaceDefinition.from_dictionary(entry)
			if definition.is_valid():
				result.append(definition)
	return result


static func load_names() -> Dictionary:
	var parsed: Variant = load_json(NAMES_PATH)
	if typeof(parsed) == TYPE_DICTIONARY:
		var result: Dictionary = parsed
		return result.duplicate(true)
	return {}
