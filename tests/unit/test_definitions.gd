class_name TestDefinitions
extends RefCounted


func run(a: TestAssertions, config: ConfigRepository) -> void:
	a.section("Definitions and configuration")
	var resources: Array[ResourceDefinition] = DefinitionRepository.load_resources()
	var professions: Array[ProfessionDefinition] = DefinitionRepository.load_professions()
	var buildings: Array[BuildingDefinition] = DefinitionRepository.load_buildings()
	var seasons: Array[SeasonDefinition] = DefinitionRepository.load_seasons()
	var terrains: Array[TerrainDefinition] = DefinitionRepository.load_terrains()
	var workplaces: Array[WorkplaceDefinition] = DefinitionRepository.load_workplaces()
	a.equal(resources.size(), 14, "14 resource definitions loaded")
	a.equal(professions.size(), 15, "15 profession definitions loaded")
	a.equal(buildings.size(), 20, "20 building definitions loaded")
	a.equal(seasons.size(), 4, "4 season definitions loaded")
	a.equal(terrains.size(), 7, "7 terrain definitions loaded")
	a.equal(config.get_int("world.width", 0), 128, "configured map width is 128")
	a.equal(config.get_int("world.height", 0), 128, "configured map height is 128")
	a.equal(config.get_int("calendar.days_per_season", 0), 30, "30 days per season")
	a.equal(config.get_int("calendar.seasons_per_year", 0), 4, "4 seasons per year")
	a.equal(config.get_int("game.starting_villagers", 0), 5, "5 starting villagers configured")
	var starting: Dictionary = config.get_dictionary("economy.starting_inventory", {})
	a.equal(int(starting.get("wood", 0)), 100, "starting wood is 100")
	a.equal(int(starting.get("stone", 0)), 50, "starting stone is 50")
	a.equal(int(starting.get("food", 0)), 100, "starting food is 100")
	var enabled: int = 0
	for profession: ProfessionDefinition in professions:
		if profession.prototype_enabled:
			enabled += 1
	a.equal(enabled, 13, "thirteen professions are prototype-enabled")
	var house: BuildingDefinition = null
	var keep: BuildingDefinition = null
	for definition: BuildingDefinition in buildings:
		if definition.id == "house":
			house = definition
		elif definition.id == "keep":
			keep = definition
	a.check(
		house != null and house.buildable and house.costs.has("wood"),
		"house blueprint has costs and is buildable"
	)
	a.check(keep != null and not keep.buildable, "starting keep is not player-buildable")
	a.equal(workplaces.size(), 10, "10 workplace chain definitions loaded")
	for workplace: WorkplaceDefinition in workplaces:
		a.check(workplace.is_valid(), "workplace definition is valid: " + workplace.id)
	a.check(
		seasons[3].modifiers.has("construction_speed"),
		"winter has centralized construction modifier"
	)
