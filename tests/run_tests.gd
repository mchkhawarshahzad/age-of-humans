extends Node

## Headless automated test entry point.
## Run with: godot --headless --rendering-method dummy --path . res://tests/Tests.tscn

const TestDefinitionsScript = preload("res://tests/unit/test_definitions.gd")
const TestWorldScript = preload("res://tests/unit/test_world.gd")
const TestCameraScript = preload("res://tests/unit/test_camera.gd")
const TestHudLayoutScript = preload("res://tests/unit/test_hud_layout.gd")
const TestMenusScript = preload("res://tests/unit/test_menus.gd")
const TestMinimapScript = preload("res://tests/unit/test_minimap.gd")
const TestTerritoryScript = preload("res://tests/unit/test_territory.gd")
const TestBiomesScript = preload("res://tests/unit/test_biomes.gd")
const TestWildlifeScript = preload("res://tests/unit/test_wildlife.gd")
const TestPostsScript = preload("res://tests/unit/test_posts.gd")
const TestShipsScript = preload("res://tests/unit/test_ships.gd")
const TestLimitsScript = preload("res://tests/unit/test_limits.gd")
const TestGraphicsScript = preload("res://tests/unit/test_graphics.gd")
const TestFormationScript = preload("res://tests/unit/test_formation.gd")
const TestAgesAndBuildingsScript = preload("res://tests/unit/test_ages_and_buildings.gd")
const TestReportedBugsScript = preload("res://tests/unit/test_reported_bugs.gd")
const TestFamilyScript = preload("res://tests/unit/test_family.gd")
const TestScheduleScript = preload("res://tests/unit/test_schedule.gd")
const TestAiScript = preload("res://tests/unit/test_ai.gd")
const TestModesScript = preload("res://tests/unit/test_modes.gd")
const TestDiplomacyScript = preload("res://tests/unit/test_diplomacy.gd")
const TestDecisionsScript = preload("res://tests/unit/test_decisions.gd")
const TestBattleScript = preload("res://tests/unit/test_battle.gd")
const TestFieldAndPlacementScript = preload("res://tests/unit/test_field_and_placement.gd")
const TestReliefScript = preload("res://tests/unit/test_relief.gd")
const TestNotificationsScript = preload("res://tests/unit/test_notifications.gd")
const TestLocalizationScript = preload("res://tests/unit/test_localization.gd")
const TestPreferencesScript = preload("res://tests/unit/test_preferences.gd")
const TestPopulationScript = preload("res://tests/unit/test_population.gd")
const TestMovementSpeedScript = preload("res://tests/unit/test_movement_speed.gd")
const TestNavigationPathsScript = preload("res://tests/unit/test_navigation_paths.gd")
const TestEconomyScript = preload("res://tests/unit/test_economy.gd")
const TestPlacementFeedbackScript = preload("res://tests/unit/test_placement_feedback.gd")
const TestConstructionScript = preload("res://tests/unit/test_construction.gd")
const TestHousingScript = preload("res://tests/unit/test_housing.gd")
const TestObjectivesScript = preload("res://tests/unit/test_objectives.gd")
const TestFoodChainScript = preload("res://tests/unit/test_food_chain.gd")
const TestStorageScript = preload("res://tests/unit/test_storage.gd")
const TestThemeScript = preload("res://tests/unit/test_theme.gd")
const TestBuildingLifeScript = preload("res://tests/unit/test_building_life.gd")
const TestHaulingScript = preload("res://tests/unit/test_hauling.gd")
const TestDefenseScript = preload("res://tests/unit/test_defense.gd")
const TestRaidsScript = preload("res://tests/unit/test_raids.gd")
const TestPopularityScript = preload("res://tests/unit/test_popularity.gd")
const TestAdvisorScript = preload("res://tests/unit/test_advisor.gd")
const TestGarrisonScript = preload("res://tests/unit/test_garrison.gd")
const TestDepositsScript = preload("res://tests/unit/test_deposits.gd")
const TestTerrainWeatherScript = preload("res://tests/unit/test_terrain_weather.gd")
const TestView3DScript = preload("res://tests/unit/test_view3d.gd")
const TestGrowthScript = preload("res://tests/unit/test_growth.gd")
const TestLivestockScript = preload("res://tests/unit/test_livestock.gd")
const TestEndingScript = preload("res://tests/unit/test_ending.gd")
const TestAudioScript = preload("res://tests/unit/test_audio.gd")
const TestResearchScript = preload("res://tests/unit/test_research.gd")
const TestTradeScript = preload("res://tests/unit/test_trade.gd")
const TestSaveSlotsScript = preload("res://tests/unit/test_saveslots.gd")
const TestMilitaryScript = preload("res://tests/unit/test_military.gd")
const TestSmartCommandScript = preload("res://tests/unit/test_smart_command.gd")
const TestProductionScript = preload("res://tests/unit/test_production.gd")
const TestWorkSchedulesScript = preload("res://tests/unit/test_work_schedules.gd")
const TestWallsScript = preload("res://tests/unit/test_walls.gd")
const TestCalendarScript = preload("res://tests/unit/test_calendar.gd")
const TestPersistenceScript = preload("res://tests/integration/test_persistence.gd")
const TestPlaythroughScript = preload("res://tests/integration/test_playthrough.gd")

var assertions: TestAssertions = null
var session: GameSession = null


func _ready() -> void:
	call_deferred("_run")


func _run() -> void:
	await get_tree().process_frame
	assertions = TestAssertions.new()
	# Persistence tests intentionally write malformed data. Never point them at
	# a player's real save, even when the suite is launched from the editor.
	var settings: Node = get_tree().root.get_node("GameSettings")
	var config: ConfigRepository = settings.get("config") as ConfigRepository
	var original_save_path: String = config.get_string("save.path", "")
	var test_save_path: String = (
		"user://test_saves/session-%d-%d.json" % [OS.get_process_id(), Time.get_ticks_usec()]
	)
	var test_config: Dictionary = config.to_dictionary()
	var save_config: Dictionary = test_config.get("save", {})
	save_config["path"] = test_save_path
	test_config["save"] = save_config
	config.load_from_dictionary(test_config)
	assertions.check(
		test_save_path != original_save_path, "test saves are isolated from the player's save"
	)
	# Switching the selector must never write the player's actual preferences.
	var test_preferences_path: String = (
		"user://test_preferences/session-%d-%d.json" % [OS.get_process_id(), Time.get_ticks_usec()]
	)
	GameSettings.preferences.setup(test_preferences_path)
	var scene: PackedScene = load("res://scenes/main/Main.tscn")
	session = scene.instantiate() as GameSession
	get_tree().root.add_child(session)
	await get_tree().process_frame
	var simulation: Node = get_tree().root.get_node("SimulationManager")
	simulation.call("set_paused", true)
	# Older tests expect goods to appear instantly; hauling has its own test.
	session.hauling_system.instant = true
	# Scheduled raids would disturb older scenario tests; test_raids switches them on.
	session.raid_system.enabled = false
	await TestDefinitionsScript.new().run(assertions, config)
	await TestWorldScript.new().run(assertions, session)
	await TestCameraScript.new().run(assertions, session)
	await TestHudLayoutScript.new().run(assertions, session)
	await TestMenusScript.new().run(assertions, session)
	await TestMinimapScript.new().run(assertions, session)
	await TestTerritoryScript.new().run(assertions, session)
	await TestReliefScript.new().run(assertions, session)
	await TestBiomesScript.new().run(assertions, session)
	await TestWildlifeScript.new().run(assertions, session)
	await TestPostsScript.new().run(assertions, session)
	await TestFamilyScript.new().run(assertions, session)
	await TestFormationScript.new().run(assertions, session)
	await TestAgesAndBuildingsScript.new().run(assertions, session)
	await TestReportedBugsScript.new().run(assertions, session)
	await TestScheduleScript.new().run(assertions, session)
	await TestAiScript.new().run(assertions, session)
	await TestModesScript.new().run(assertions, session)
	await TestDiplomacyScript.new().run(assertions, session)
	await TestDecisionsScript.new().run(assertions, session)
	await TestBattleScript.new().run(assertions, session)
	await TestShipsScript.new().run(assertions, session)
	await TestGraphicsScript.new().run(assertions, session)
	await TestLimitsScript.new().run(assertions, session)
	await TestFieldAndPlacementScript.new().run(assertions, session)
	await TestNotificationsScript.new().run(assertions, session)
	await TestPreferencesScript.new().run(assertions)
	await TestLocalizationScript.new().run(assertions, session)
	await TestNavigationPathsScript.new().run(assertions)
	await TestMovementSpeedScript.new().run(assertions, session)
	await TestPopulationScript.new().run(assertions, session)
	await TestEconomyScript.new().run(assertions, session)
	await TestPlacementFeedbackScript.new().run(assertions, session)
	await TestConstructionScript.new().run(assertions, session)
	await TestHousingScript.new().run(assertions, session)
	await TestObjectivesScript.new().run(assertions, session)
	TestObjectivesScript.new().run_build_tabs(assertions, session)
	TestObjectivesScript.new().run_health_bar(assertions, session)
	TestObjectivesScript.new().run_command_panel(assertions, session)
	TestObjectivesScript.new().run_icons_and_portrait(assertions, session)
	TestObjectivesScript.new().run_layout_polish(assertions, session)
	await TestObjectivesScript.new().run_minimap_corner(assertions, session)
	TestObjectivesScript.new().run_top_and_bottom(assertions, session)
	await TestProductionScript.new().run(assertions, session)
	await TestWorkSchedulesScript.new().run(assertions, session)
	await TestWallsScript.new().run(assertions, session)
	await TestCalendarScript.new().run(assertions, session)
	await TestPersistenceScript.new().run(assertions, session)
	await TestPlaythroughScript.new().run(assertions, session)
	TestSmartCommandScript.new().run(assertions, session)
	TestFoodChainScript.new().run(assertions, session)
	TestStorageScript.new().run(assertions, session)
	TestMilitaryScript.new().run(assertions, session)
	TestGrowthScript.new().run(assertions, session)
	TestHaulingScript.new().run(assertions, session)
	TestPopularityScript.new().run(assertions, session)
	TestAdvisorScript.new().run(assertions, session)
	TestGarrisonScript.new().run(assertions, session)
	TestDepositsScript.new().run(assertions, session)
	TestRaidsScript.new().run(assertions, session)
	TestDefenseScript.new().run(assertions, session)
	TestTerrainWeatherScript.new().run(assertions, session)
	TestView3DScript.new().run(assertions, session)
	TestLivestockScript.new().run(assertions, session)
	TestSaveSlotsScript.new().run(assertions, session)
	TestTradeScript.new().run(assertions, session)
	TestResearchScript.new().run(assertions, session)
	TestAudioScript.new().run(assertions, session)
	TestEndingScript.new().run(assertions, session)
	TestBuildingLifeScript.new().run(assertions, session)
	TestThemeScript.new().run(assertions)

	var result: Dictionary = assertions.summary()
	print("\n=== TEST SUMMARY ===")
	print("checks: ", int(result["checks"]))
	print("failures: ", (result["failures"] as Array).size())
	for failure: String in result["failures"]:
		print("  FAILED: ", failure)
	for suffix: String in ["", ".tmp", ".bak"]:
		var test_file: String = test_save_path + suffix
		if FileAccess.file_exists(test_file):
			DirAccess.remove_absolute(test_file)
	if FileAccess.file_exists(test_preferences_path):
		DirAccess.remove_absolute(test_preferences_path)
	get_tree().quit(0 if bool(result["passed"]) else 1)
