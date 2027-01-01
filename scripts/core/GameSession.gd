class_name GameSession
extends Node2D

## Composition root for one playable session. It wires independent systems,
## routes UI commands, and coordinates save/load. It does not own subsystem state.

var config: ConfigRepository = null
var id_generator: IdGenerator = null
var grid: GridManager = null
var navigation: AStarNavigationService = null
var world_view: WorldView = null
var fog: FogOfWar = FogOfWar.new()
var world_manager: WorldManager = null
var resource_manager: ResourceManager = null
var season_manager: SeasonManager = null
var calendar_manager: CalendarManager = null
var building_manager: BuildingManager = null
var population_manager: PopulationManager = null
var construction_manager: ConstructionManager = null
var placement_manager: PlacementManager = null
var woodcutting_system: WoodcuttingSystem = null
var hauling_system: HaulingSystem = null
var workplace_system: WorkplaceSystem = null
var work_area_system: WorkAreaSystem = null
var banner_system: BannerSystem = null
var banner_design: Dictionary = BannerSystem.default_design()
var banner_rotation: float = 0.0
var rally_all_of_type: bool = false  ## Shift held: a rally point applies to every building of the same type
var subsistence_system: SubsistenceSystem = null
var military_system: MilitarySystem = null
var daily_life: DailyLifeSystem = null
## Debug recorder of villager states and abnormal-behaviour warnings (off unless enabled).
var behavior_recorder: BehaviorRecorder = null
var area_kind: String = ""  ## kind placed by the next area-tool click
var area_move_id: int = -1
var growth_system: GrowthSystem = null
var raid_system: RaidSystem = null
var random_events: RandomEventSystem = null
var festival_system: FestivalSystem = null
var achievements: AchievementSystem = null
var rival_lord: RivalLord = null  # the first lord of the council
var rival_council: RivalCouncil = null
var training_queue: TrainingQueue = null
var territory: TerritorySystem = null
## Map preset (MapTypes) for the next new game; consumed by start_new_game.
var next_map_type: String = "classic"
## Player map choices for the next new game (see MapTypes.scaled): forest, water, resources, roughness.
var next_map_options: Dictionary = {}
## Optional start conditions for the next new game: season id, time of day (0..1) and weather id.
var next_start_season: String = ""
var next_start_time: float = -1.0
var next_start_weather: String = ""
## How far rival lords build from you in the next rival game: 0 near, 1 normal, 2 far.
var next_rival_distance: int = 1
## F3 performance read-out.
var perf_overlay: PerfOverlay = null
## StartLayout: 0 corners, 1 mirrored round the map centre, 2 random. Resets after each game.
var next_start_layout: int = 0
## When on, each lord's site is shifted (within a few cells) to match the player's resources.
var next_fair_start: bool = false
## After a rival game: {"scores": [player, lord...], "balance": 0..1, "layout": int, "fair": bool}.
var last_start_report: Dictionary = {}
const RIVAL_EDGE: Array[float] = [0.3, 0.14, 0.06]
## Peaceful skirmish: no raid waves and no wolves.
var peaceful: bool = false
var campaign := CampaignSystem.new()
var healing_system: HealingSystem = null
var stats_history := StatsHistory.new()
var settlement_rank := SettlementRank.new()
var age_system: AgeSystem = null
## Three camera bookmarks (Shift+F6/F7/F8 saves, F6/F7/F8 jumps); Vector2.INF = empty.
var camera_bookmarks: Array[Vector2] = [Vector2.INF, Vector2.INF, Vector2.INF]
## Lifetime tallies for reports and milestones.
var enemies_defeated: int = 0
var villagers_lost: int = 0
## The player's civilization: its architecture, bonus and (for rivals) which ones they are not.
var player_civ: String = Civilizations.DEFAULT_ID
## False until a civilization is picked (or loaded from a save that has one): its bonus then stays off.
var player_civ_chosen: bool = false
var _stock_yesterday: Dictionary = {}
## When on, damaged buildings are repaired each dawn while 20 stone stays in reserve (toggle: U).
var auto_repair: bool = false
## Barracks keep training idle villagers until this many soldiers exist ([ and ] change it by 5).
var soldier_target: int = 0
## When on, the bell rings by itself as soon as enemies come close (toggle: L).
var auto_bell: bool = false
## Index into Models3D.PLAYER_COLORS: the clothing colour of the player's people.
var player_color: int = 0:
	set(value):
		player_color = clampi(value, 0, Models3D.PLAYER_COLORS.size() - 1)
		if view3d != null:
			view3d.player_color = player_color
		if hud != null:
			hud.player_color_index = player_color
const AUTO_REPAIR_RESERVE: int = 20
var ending_system: EndingSystem = null
var sfx: SfxPlayer = null
var research_system: ResearchSystem = null
var trade_system: TradeSystem = null
var defense_system: DefenseSystem = null
var autosave_suspended: bool = false
var projectile_system: ProjectileSystem = null
var popularity_system: PopularitySystem = null
var advisor_system: AdvisorSystem = null
var post_system: PostSystem = null
var family_system: FamilySystem = null
var ship_system: ShipSystem = null
var mode_system := ModeSystem.new()
var diplomacy := DiplomacySystem.new()
var decisions := DecisionEvents.new()
var _demolish_refund: Dictionary = {}
var garrison_system: GarrisonSystem = null
## When on, the game pauses the moment villagers spot enemies (toggle: Y).
var alert_pause: bool = false
var _regrow_rng: RandomNumberGenerator = RandomNumberGenerator.new()
var weather_system: WeatherSystem = null
var weather_view: WeatherView = null
var view3d: World3DView = null
var _idle_cursor: int = 0
var housing_system: HousingSystem = null
var camera_controller: CameraController = null
var selection_controller: SelectionController = null
var input_router: InputRouter = null
var hud: HUD = null
var main_menu: MainMenu = null
var resource_definitions: Array[ResourceDefinition] = []
var profession_definitions: Array[ProfessionDefinition] = []
var building_definitions: Array[BuildingDefinition] = []
var season_definitions: Array[SeasonDefinition] = []
var workplace_definitions: Array[WorkplaceDefinition] = []
var terrain_definitions: Array[TerrainDefinition] = []
var starting_inventory: Dictionary = {}


func _ready() -> void:
	_build_systems()
	_connect_signals()
	GameManager.register_session(self)
	if start_new_game(GameSettings.get_default_seed()):
		if DisplayServer.get_name() != "headless":
			activate_3d()
		_offer_granary()
	_create_main_menu()


## The home screen sits on top of the (paused) settlement. Skipped headless so
## tests start straight in the game.
func _create_main_menu() -> void:
	main_menu = MainMenu.new()
	main_menu.setup(self)
	add_child(main_menu)
	if DisplayServer.get_name() != "headless":
		main_menu.open()
		add_child(SplashScreen.new())


## A fresh settlement asks for a granary first, so workers have somewhere to
## carry the food they make. Skipped when running headless (tests).
## Test helper: back to the headless state (no 3D takeover of picking).
func deactivate_3d() -> void:
	if view3d == null:
		return
	view3d.activate(false)
	world_view.visible = true
	camera_controller.view3d = null


## The game is rendered in 3D only. The flat world node stays hidden; it just hosts the
## unit and obstacle layers the simulation uses. Skipped when running headless (tests).
func activate_3d() -> void:
	if view3d == null:
		return
	view3d.activate(true)
	view3d.smooth_camera = true
	view3d.apply_quality(GraphicsQuality.saved_level())
	world_view.visible = false
	camera_controller.view3d = view3d
	view3d.set_view(camera_controller.position, camera_controller.zoom.x, camera_controller.rotation)
	_refresh_world_tint()


func _offer_granary() -> void:
	if DisplayServer.get_name() == "headless":
		return
	EventBus.notify(
		Tx.t("Place a Granary near the keep. Workers carry food, wood and stone to storage."),
		GameEnums.NotificationKind.INFO
	)


func _build_systems() -> void:
	config = GameSettings.config.with_overrides(MapSizes.overrides(MapSizes.CELLS[MapSizes.saved_index()]))
	resource_definitions = DefinitionRepository.load_resources()
	profession_definitions = DefinitionRepository.load_professions()
	building_definitions = DefinitionRepository.load_buildings()
	season_definitions = DefinitionRepository.load_seasons()
	terrain_definitions = DefinitionRepository.load_terrains()
	workplace_definitions = DefinitionRepository.load_workplaces()
	starting_inventory = config.get_dictionary(
		"economy.starting_inventory", {"wood": 100, "stone": 50, "food": 100}
	)

	grid = GridManager.new()
	grid.setup(
		Vector2i(config.get_int("world.width", 128), config.get_int("world.height", 128)),
		config.get_float("world.cell_size", 32.0)
	)
	navigation = AStarNavigationService.new()
	navigation.setup(grid)

	var building_definition_map: Dictionary = {}
	for definition: BuildingDefinition in building_definitions:
		building_definition_map[definition.id] = definition

	world_view = WorldView.new()
	world_view.name = "WorldView"
	add_child(world_view)
	world_view.setup(grid)
	fog.setup(grid.size, grid.cell_size)
	world_view.fog = fog
	view3d = World3DView.new()
	view3d.fog = fog
	view3d.player_color = player_color
	add_child(view3d)
	view3d.setup(grid, building_definition_map, terrain_definitions)
	world_view.view3d = view3d

	world_manager = WorldManager.new()
	world_manager.name = "WorldManager"
	add_child(world_manager)
	world_manager.setup(grid, config, world_view, navigation)

	resource_manager = ResourceManager.new()
	resource_manager.name = "ResourceManager"
	add_child(resource_manager)
	resource_manager.setup(resource_definitions, starting_inventory)

	season_manager = SeasonManager.new()
	season_manager.name = "SeasonManager"
	add_child(season_manager)
	season_manager.setup(season_definitions, config)

	calendar_manager = CalendarManager.new()
	calendar_manager.name = "CalendarManager"
	add_child(calendar_manager)
	calendar_manager.setup(GameClock.new(), season_manager, config)

	id_generator = IdGenerator.new()
	building_manager = BuildingManager.new()
	building_manager.name = "BuildingManager"
	add_child(building_manager)
	building_manager.setup(
		building_definitions, grid, navigation, world_manager, world_view, id_generator
	)

	resource_manager.capacity_provider = Callable(building_manager, "get_storage_capacity")

	population_manager = PopulationManager.new()
	population_manager.name = "PopulationManager"
	add_child(population_manager)
	population_manager.setup(
		config,
		profession_definitions,
		id_generator,
		navigation,
		world_manager,
		world_view.units_layer,
		season_manager
	)

	construction_manager = ConstructionManager.new()
	construction_manager.name = "ConstructionManager"
	add_child(construction_manager)
	construction_manager.setup(
		building_manager, resource_manager, population_manager, season_manager, id_generator, config
	)

	placement_manager = PlacementManager.new()
	placement_manager.name = "PlacementManager"
	add_child(placement_manager)
	placement_manager.setup(
		building_manager, resource_manager, construction_manager, grid, world_view.placement_preview
	)

	woodcutting_system = WoodcuttingSystem.new()
	woodcutting_system.name = "WoodcuttingSystem"
	add_child(woodcutting_system)
	woodcutting_system.setup(
		world_manager,
		population_manager,
		resource_manager,
		season_manager,
		config,
		_get_profession("woodcutter")
	)

	hauling_system = HaulingSystem.new()
	hauling_system.name = "HaulingSystem"
	add_child(hauling_system)
	hauling_system.setup(
		population_manager, building_manager, resource_manager, world_manager, navigation
	)
	hauling_system.woodcutting_system = woodcutting_system
	population_manager.hauling = hauling_system
	woodcutting_system.hauling = hauling_system

	subsistence_system = SubsistenceSystem.new()
	subsistence_system.name = "SubsistenceSystem"
	add_child(subsistence_system)
	subsistence_system.setup(
		resource_manager, population_manager, season_manager, calendar_manager, config
	)

	housing_system = HousingSystem.new()
	housing_system.setup(config, population_manager, building_manager)

	workplace_system = WorkplaceSystem.new()
	population_manager.workplace_system = workplace_system
	woodcutting_system.limits = workplace_system.limits
	population_manager.building_manager = building_manager
	workplace_system.name = "WorkplaceSystem"
	add_child(workplace_system)
	workplace_system.setup(
		workplace_definitions,
		world_manager,
		population_manager,
		building_manager,
		resource_manager,
		season_manager,
		calendar_manager
	)

	work_area_system = WorkAreaSystem.new()
	work_area_system.name = "WorkAreaSystem"
	add_child(work_area_system)
	work_area_system.setup(world_manager, population_manager, workplace_system)
	work_area_system.resource_manager = resource_manager
	EventBus.command_area_click.connect(_on_area_click)
	EventBus.command_area_place.connect(func(kind: Variant) -> void:
		area_kind = String(kind)
		work_area_system.pending_kind = area_kind
		work_area_system.moving_id = -1
		selection_controller.set_tool(GameEnums.Tool.AREA)
		EventBus.notify(Tx.t("Click the map to mark a %s area. Mouse wheel changes its size; right-click cancels.") % Tx.t(String(WorkAreaSystem.KINDS[area_kind]["name"])).to_lower(), GameEnums.NotificationKind.INFO))
	EventBus.command_area_move.connect(func(area_id: Variant) -> void:
		work_area_system.moving_id = int(area_id)
		work_area_system.pending_kind = ""
		selection_controller.set_tool(GameEnums.Tool.AREA)
		EventBus.notify(Tx.t("Click the map to move the area."), GameEnums.NotificationKind.INFO))
	banner_system = BannerSystem.new()
	banner_system.name = "BannerSystem"
	add_child(banner_system)
	banner_system.setup(building_manager, grid)
	EventBus.command_banner_click.connect(func(at: Variant) -> void:
		banner_system.place(at as Vector2, banner_design, banner_rotation)
		hud.refresh_banners())
	EventBus.command_banner_place.connect(func(design: Variant) -> void:
		banner_design = BannerSystem.sanitize(design as Dictionary)
		view3d.banner_design_preview = banner_design
		selection_controller.set_tool(GameEnums.Tool.BANNER)
		EventBus.notify(Tx.t("Click to plant the banner; click beside a building to fix it to that building. R turns it, right-click stops."), GameEnums.NotificationKind.INFO))
	workplace_system.hauling = hauling_system
	hauling_system.workplace_system = workplace_system
	construction_manager.workplace_system = workplace_system

	growth_system = GrowthSystem.new()
	growth_system.setup(config, population_manager, building_manager, resource_manager, grid)

	weather_system = WeatherSystem.new()
	weather_system.changed.connect(_refresh_world_tint)
	weather_view = WeatherView.new()
	weather_view.name = "WeatherView"
	add_child(weather_view)
	weather_view.setup(weather_system)
	workplace_system.weather_system = weather_system
	Villager.speed_provider = Callable(self, "_movement_factor")

	popularity_system = PopularitySystem.new()
	popularity_system.setup(population_manager, building_manager, resource_manager, subsistence_system)
	growth_system.popularity = popularity_system
	popularity_system.weather_system = weather_system

	military_system = MilitarySystem.new()
	military_system.name = "MilitarySystem"
	add_child(military_system)
	military_system.setup(
		population_manager,
		building_manager,
		resource_manager,
		workplace_system,
		id_generator,
		world_view.units_layer,
		grid
	)
	military_system.navigation = navigation
	military_system.fog = fog
	military_system.soldier_trained.connect(_on_soldier_trained)
	military_system.target_out_of_range.connect(_on_target_out_of_range)
	daily_life = DailyLifeSystem.new()
	daily_life.name = "DailyLifeSystem"
	add_child(daily_life)
	daily_life.setup(population_manager, building_manager, world_manager, resource_manager, military_system, subsistence_system, calendar_manager)
	daily_life.auto_home_visits = bool(GameSettings.preferences.get_value(DailyLifeSystem.HOME_VISITS_PREFERENCE, false))
	daily_life.sleep_enabled = bool(GameSettings.preferences.get_value(DailyLifeSystem.SLEEP_PREFERENCE, false))
	building_manager.building_removed.connect(func(building_id: Variant) -> void: daily_life.on_building_removed(int(building_id)))
	behavior_recorder = BehaviorRecorder.new()
	behavior_recorder.name = "BehaviorRecorder"
	add_child(behavior_recorder)
	behavior_recorder.setup(population_manager, building_manager, calendar_manager, daily_life)
	population_manager.bedtime_check = Callable(daily_life, "is_bed_bound")
	if OS.is_debug_build() and DisplayServer.get_name() != "headless":
		behavior_recorder.enabled = true
		behavior_recorder.live_log = true
	projectile_system = ProjectileSystem.new()
	projectile_system.setup(military_system, population_manager)
	defense_system = DefenseSystem.new()
	defense_system.projectiles = projectile_system
	if view3d != null:
		view3d.defense_system = defense_system
	defense_system.setup(building_manager, military_system, resource_manager, grid, config)
	population_manager.rank_provider = Callable(military_system, "rank_of")
	healing_system = HealingSystem.new()
	healing_system.setup(population_manager, building_manager)
	achievements = AchievementSystem.new()
	achievements.setup(resource_manager)
	festival_system = FestivalSystem.new()
	random_events = RandomEventSystem.new()
	random_events.setup(resource_manager, population_manager, building_manager)
	festival_system.setup(resource_manager, population_manager, popularity_system)
	raid_system = RaidSystem.new()
	raid_system.setup(config, military_system, population_manager, resource_manager)
	trade_system = TradeSystem.new()
	trade_system.setup(config, resource_manager, building_manager)
	research_system = ResearchSystem.new()
	research_system.setup(resource_manager)
	workplace_system.research = research_system
	woodcutting_system.research = research_system
	work_area_system.research = research_system
	construction_manager.research = research_system
	trade_system.research = research_system
	popularity_system.research = research_system
	research_system.fear_work_source = Callable(popularity_system, "fear_work_bonus")
	healing_system.research = research_system
	research_system.center_check = Callable(self, "has_technology_center")
	age_system = AgeSystem.new()
	age_system.setup(building_manager, population_manager, research_system, resource_manager)
	age_system.age_advanced.connect(_on_age_advanced)
	military_system.research = research_system
	defense_system.research = research_system
	ending_system = EndingSystem.new()
	ending_system.setup(config, raid_system, population_manager, military_system)
	ending_system.extra_provider = Callable(self, "ending_extras")
	territory = TerritorySystem.new()
	territory.setup(building_manager, grid.size)
	view3d.territory = territory
	training_queue = TrainingQueue.new()
	training_queue.finish = Callable(self, "_finish_training")
	training_queue.job_completed.connect(_on_training_done)
	training_queue.job_blocked.connect(func(_job: Dictionary, reason: String) -> void:
		if not reason.is_empty():
			EventBus.notify(Tx.t("Production waiting: %s") % reason, GameEnums.NotificationKind.WARNING)
		hud.refresh())
	rival_council = RivalCouncil.new()
	rival_council.setup(military_system, ending_system)
	rival_lord = rival_council.lords[0]
	rival_council.set_naval_callback(func(lord: int, level: int, personality: Dictionary, points: float) -> float: return ship_system.naval.launch(lord, level, personality, points))
	rival_council.set_block_callback(func(cell: Vector2i, solid: bool) -> void: navigation.set_solid(cell, solid))
	rival_council.set_site_check(func(point: Vector2) -> bool:
		var cell: Vector2i = grid.world_to_cell(point)
		return grid.is_inside(cell) and navigation.is_walkable_cell(cell) and building_manager.is_blocking_at(cell) == null)
	military_system.enemy_killed.connect(_on_enemy_killed)
	military_system.villager_killed.connect(_on_villager_killed)

	camera_controller = CameraController.new()
	camera_controller.name = "CameraController"
	add_child(camera_controller)
	camera_controller.setup(grid, config)

	hud = HUD.new()
	hud.goal_provider = Callable(self, "goal_lines")
	hud.training_provider = Callable(self, "training_text")
	hud.queue_provider = Callable(training_queue, "jobs_at")
	research_system.civ_source = func() -> String: return player_civ if player_civ_chosen else ""
	view3d.rival_style_probe = Callable(rival_council, "style_of")
	view3d.rival_unit_civ_probe = Callable(rival_council, "civ_of_unit")
	view3d.player_civ = player_civ
	view3d.stage_probe = func() -> int: return age_system.current() if age_system != null else 0
	hud.selection_summary_provider = func() -> String: return SelectionController.summary_text(selection_controller.selection_summary())
	view3d.training_probe = func(building_id: int) -> bool:
		return training_queue.queued_at(building_id) > 0 and not training_queue.is_paused(building_id)
	hud.queue_status_provider = func(building_id: int) -> Array:
		return [training_queue.is_paused(building_id), training_queue.is_repeating(building_id), training_queue.status_reason(building_id, Tx.t("Paused"))]
	hud.name = "HUD"
	hud.setup(
		resource_manager,
		population_manager,
		building_manager,
		calendar_manager,
		world_manager,
		grid,
		camera_controller,
		placement_manager
	)

	selection_controller = SelectionController.new()
	selection_controller.name = "SelectionController"
	add_child(selection_controller)
	selection_controller.setup(
		camera_controller,
		grid,
		population_manager,
		building_manager,
		placement_manager,
		world_view,
		hud
	)
	add_child(hud)
	perf_overlay = PerfOverlay.new()
	perf_overlay.session = self
	add_child(perf_overlay)
	hud.minimap.fog = fog
	hud.minimap.territory = territory
	hud.icon_civ_source = func() -> String: return player_civ
	hud.set_workplace_system(workplace_system)
	hud.set_military_system(military_system)
	hud.set_growth_system(growth_system)
	hud.set_defense_system(defense_system)
	hud.set_ending_system(ending_system)
	hud.set_subsistence_system(subsistence_system)
	hud.set_popularity_system(popularity_system)
	hud.set_weather_system(weather_system)
	hud.set_settlement_rank(settlement_rank)
	view3d.bind(building_manager, population_manager, military_system, placement_manager, hauling_system, workplace_system)
	view3d.world_manager = world_manager
	EventBus.command_inspect_interior.connect(func(building_id: Variant) -> void: view3d.inspect_interior(int(building_id)))
	EventBus.tree_selected.connect(func(cell: Variant) -> void: view3d.inspect_object("tree", cell))
	EventBus.animal_selected.connect(func(animal_id: Variant) -> void: view3d.inspect_object("animal", animal_id))
	EventBus.command_hunt_animal.connect(_on_hunt_animal)
	EventBus.deposit_selected.connect(func(cell: Vector2i) -> void:
		view3d.inspect_deposit(cell)
		var node: ResourceNode = world_manager.get_stone_node(cell) if cell.x >= 0 else null
		if node != null:
			var label: String = Tx.t({"stone": "Stone", "iron": "Iron ore", "gold": "Gold"}.get(node.resource_id, "Deposit"))
			EventBus.notify(Tx.t("%s deposit: %d / %d left.") % [label, node.amount, node.initial_amount], GameEnums.NotificationKind.INFO))
	world_manager.deposit_worked_out.connect(func(ore: String) -> void:
		var ore_name: String = Tx.k("resource." + ore, ore).to_lower()
		EventBus.notify(Tx.t("A %s deposit has been worked out.") % ore_name, GameEnums.NotificationKind.WARNING))
	view3d.projectile_system = projectile_system
	sfx = SfxPlayer.new()
	sfx.name = "Sfx"
	add_child(sfx)
	sfx.connect_game(military_system, projectile_system)
	sfx.water_probe = Callable(view3d, "water_nearby")
	sfx.forest_probe = Callable(view3d, "forest_nearby")
	sfx.weather_probe = Callable(view3d, "wetness")
	sfx.rain_gate = func() -> bool: return main_menu == null or not main_menu.visible
	sfx.night_probe = Callable(view3d, "night_amount")
	sfx.danger_probe = func() -> float: return clampf(float(military_system.enemies.size()) / 8.0, 0.0, 1.0)
	view3d.lightning_struck.connect(sfx.on_lightning)
	sfx.listener_probe = func() -> Vector3: return Vector3(camera_controller.position.x, camera_controller.position.y, camera_controller.zoom.x)
	hud.set_sfx_player(sfx)
	view3d.sfx = sfx
	EventBus.destination_marked.connect(view3d.show_destination)
	sfx.workshop_probe = Callable(view3d, "workshops_nearby")
	EventBus.research_completed.connect(view3d.on_research_completed)
	hud.set_research_system(research_system)
	age_system.localization = hud.localization
	hud.set_age_system(age_system)
	hud.set_trade_system(trade_system)

	input_router = InputRouter.new()
	input_router.name = "InputRouter"
	add_child(input_router)
	input_router.setup(camera_controller, placement_manager)
	input_router.wheel_hook = Callable(self, "_on_wheel_area")


func _get_profession(profession_id: String) -> ProfessionDefinition:
	for definition: ProfessionDefinition in profession_definitions:
		if definition.id == profession_id:
			return definition
	return null


func _connect_signals() -> void:
	SimulationManager.simulation_tick.connect(_on_simulation_tick)
	calendar_manager.day_passed.connect(subsistence_system.on_day_passed)
	calendar_manager.day_passed.connect(population_manager.on_day_passed)
	calendar_manager.day_passed.connect(housing_system.on_day_passed)
	season_manager.season_changed.connect(_on_season_modifiers_changed)
	EventBus.camera_orientation_changed.connect(_on_camera_orientation_changed)
	EventBus.command_tool_selected.connect(_on_tool_selected)
	EventBus.command_build_selected.connect(_on_build_selected)
	EventBus.command_build_cancelled.connect(_on_cancel)
	EventBus.command_assign_builders.connect(_on_assign_builders)
	EventBus.command_speed_selected.connect(_on_speed_selected)
	EventBus.command_new_game.connect(_on_new_game)
	EventBus.command_save_game.connect(_on_save_game)
	EventBus.command_set_player_color.connect(func(index: Variant) -> void: player_color = int(index))
	EventBus.command_set_sleep.connect(func(enabled: Variant) -> void:
		GameSettings.preferences.set_value(DailyLifeSystem.SLEEP_PREFERENCE, bool(enabled))
		if daily_life != null:
			daily_life.sleep_enabled = bool(enabled))
	EventBus.command_set_home_visits.connect(func(enabled: Variant) -> void:
		GameSettings.preferences.set_value(DailyLifeSystem.HOME_VISITS_PREFERENCE, bool(enabled))
		if daily_life != null:
			daily_life.auto_home_visits = bool(enabled))
	EventBus.day_passed.connect(_on_day_passed_autosave)
	EventBus.command_load_game.connect(_on_load_game)
	EventBus.command_center_selection.connect(_on_center_selection)
	EventBus.command_toggle_bottom_panel.connect(func() -> void:
		if hud != null:
			hud.toggle_bottom_panel())
	EventBus.command_center_keep.connect(_on_center_keep)
	EventBus.command_select_soldiers.connect(_on_select_soldiers)
	EventBus.command_center_world.connect(_on_center_world)
	EventBus.command_assign_workers.connect(_on_assign_workers)
	EventBus.command_unassign_workers.connect(_on_unassign_workers)
	EventBus.command_wall_toggled.connect(_on_wall_toggled)
	EventBus.command_rotate_building.connect(_on_rotate_building)
	EventBus.command_rotate_camera.connect(_on_rotate_camera)
	EventBus.command_cancel.connect(_on_cancel)
	EventBus.command_stop.connect(_on_stop)
	EventBus.command_set_stance.connect(_on_set_stance)
	EventBus.command_set_formation.connect(_on_set_formation)
	EventBus.command_patrol.connect(func(ids: Array, points: Array) -> void:
		var route: Array[Vector2] = []
		for point: Variant in points:
			route.append(point as Vector2)
		if military_system.order_patrol(ids, route) > 0:
			EventBus.notify(Tx.t("Patrol started (%d waypoints). Soldiers engage per their stance.") % route.size(), GameEnums.NotificationKind.INFO))
	EventBus.command_attack_move.connect(func(ids: Array, destination: Vector2) -> void:
		military_system.order_attack_move(ids, destination))
	EventBus.command_garrison_selected.connect(_on_garrison_selected)
	EventBus.command_ungarrison_selected.connect(_on_ungarrison_selected)
	EventBus.command_smart.connect(_on_smart_command)
	EventBus.command_spawn_raiders.connect(_on_spawn_raiders)
	military_system.enemies_spotted.connect(_on_enemies_spotted)
	military_system.enemies_close.connect(func() -> void:
		if auto_bell and not garrison_system.bell_active:
			garrison_system.ring_bell()
			EventBus.notify("The lookouts ring the bell! Villagers take shelter.", GameEnums.NotificationKind.WARNING)
			return
		EventBus.notify("Enemies are close to the settlement! Ring the bell (K) now." if not garrison_system.bell_active else "Enemies are close to the settlement!", GameEnums.NotificationKind.ERROR))
	military_system.enemy_killed.connect(func(_id: int) -> void:
		if garrison_system.bell_active and military_system.get_enemy_count() == 0:
			EventBus.notify("All clear: no enemies remain. Press K to let the villagers out.", GameEnums.NotificationKind.SUCCESS))
	EventBus.command_demolish.connect(_on_demolish)
	EventBus.command_demolish_many.connect(_on_demolish_many)
	EventBus.command_remove_units.connect(remove_units)
	EventBus.command_repair.connect(_on_repair)
	EventBus.command_upgrade_defense.connect(_on_upgrade_defense)
	EventBus.command_convert_gate.connect(_on_convert_gate)
	EventBus.command_train_villager.connect(_on_train_villager)
	EventBus.command_train_villagers.connect(_on_train_villagers)
	EventBus.command_train_soldier.connect(_on_train_soldier)
	EventBus.command_train_unit.connect(_on_train_unit)
	EventBus.command_cancel_training.connect(_on_cancel_training)
	EventBus.command_queue_pause.connect(func(building_id: int, value: bool) -> void:
		training_queue.set_paused(building_id, value)
		hud.refresh())
	EventBus.command_queue_repeat.connect(func(building_id: int, value: bool) -> void:
		var jobs_here: Array[Dictionary] = training_queue.jobs_at(building_id)
		var here: BuildingInstance = building_manager.get_instance(building_id)
		var kind: String = ""
		if not jobs_here.is_empty():
			kind = String(jobs_here[-1]["kind"])
		elif here != null and here.definition_id == "keep":
			kind = "villager"
		elif here != null and MilitarySystem.TRAINERS.has(here.definition_id):
			kind = MilitarySystem.TRAINERS[here.definition_id]
		training_queue.set_repeating(building_id, kind if value else "")
		hud.refresh())
	EventBus.command_rally_set.connect(_on_rally_set)
	EventBus.command_gate_mode.connect(func(building_id: int, mode: int) -> void:
		if defense_system.set_gate_mode(building_id, mode):
			EventBus.notify([Tx.t("Gate set to automatic."), Tx.t("Gate held open (it still shuts when raiders come)."), Tx.t("Gate held closed.")][clampi(mode, 0, 2)], GameEnums.NotificationKind.INFO)
		hud.refresh())
	EventBus.command_select_idle.connect(_on_select_idle)
	EventBus.command_cycle_formation.connect(func() -> void:
		population_manager.formation = Formation.next(population_manager.formation)
		EventBus.notify(Tx.t("Formation: %s.") % Tx.t(Formation.NAMES[population_manager.formation]), GameEnums.NotificationKind.INFO))
	EventBus.command_toggle_auto_bell.connect(func() -> void:
		auto_bell = not auto_bell
		EventBus.notify("Lookouts: ON. The bell rings itself when enemies come close." if auto_bell else "Lookouts: OFF.", GameEnums.NotificationKind.INFO))
	EventBus.command_soldier_target.connect(func(delta: int) -> void:
		soldier_target = clampi(soldier_target + delta, 0, 60)
		EventBus.notify(Tx.t("Soldier target: %d.") % soldier_target if soldier_target > 0 else "Soldier target: off.", GameEnums.NotificationKind.INFO))
	EventBus.command_open_main_menu.connect(func() -> void:
		if main_menu != null:
			hud.menu_button.button_pressed = false
			main_menu.open())
	EventBus.command_recall_soldiers.connect(func() -> void: recall_soldiers())
	EventBus.command_assault_rival.connect(func() -> void: assault_rival())
	EventBus.command_show_status.connect(func() -> void:
		EventBus.notify(status_text(), GameEnums.NotificationKind.INFO)
		if rival_council.any_active():
			for line: String in rival_status_lines():
				EventBus.notify(line, GameEnums.NotificationKind.WARNING)
			for line: String in rival_economy_lines():
				EventBus.notify(line, GameEnums.NotificationKind.INFO)
		if campaign.is_running():
			EventBus.notify(campaign_status_text(), GameEnums.NotificationKind.INFO))
	EventBus.command_camera_bookmark.connect(_on_camera_bookmark)
	EventBus.command_cycle_difficulty.connect(func() -> void:
		raid_system.set_difficulty((raid_system.difficulty + 1) % RaidSystem.DIFFICULTY_NAMES.size())
		EventBus.notify(Tx.t("Raid difficulty: %s.") % Tx.t(RaidSystem.DIFFICULTY_NAMES[raid_system.difficulty]), GameEnums.NotificationKind.INFO))
	season_manager.season_changed.connect(_on_season_notice)
	population_manager.population_changed.connect(func(_count: int) -> void: _check_campaign_goal())
	military_system.enemy_killed.connect(func(_id: int) -> void:
		if military_system.last_death_structure:
			return
		enemies_defeated += 1
		_check_campaign_goal()
		if rival_council.any_active() and not rival_council.is_fort(_id):
			resource_manager.credit("gold", 3, "rival_kill:%d" % _id, "Rival soldier slain"))
	military_system.villager_killed.connect(func(_id: int) -> void:
		if not military_system.last_kill_by_order:
			villagers_lost += 1)
	calendar_manager.day_passed.connect(healing_system.on_day_passed)
	calendar_manager.day_passed.connect(rival_council.on_day_passed)
	EventBus.command_toggle_auto_repair.connect(func() -> void:
		auto_repair = not auto_repair
		EventBus.notify("Auto-repair: ON." if auto_repair else "Auto-repair: OFF.", GameEnums.NotificationKind.INFO))
	EventBus.command_hold_festival.connect(func() -> void:
		var result: Dictionary = festival_system.hold(calendar_manager.clock.total_days)
		if bool(result["ok"]):
			EventBus.notify("The villagers celebrate! Popularity and morale rise.", GameEnums.NotificationKind.SUCCESS)
		else:
			EventBus.notify(String(result["reason"]), GameEnums.NotificationKind.WARNING))
	EventBus.command_repair_all.connect(func() -> void:
		var result: Dictionary = defense_system.repair_all()
		if int(result["repaired"]) > 0:
			EventBus.notify(Tx.t("Repaired %d building(s) for %d stone.") % [int(result["repaired"]), int(result["stone"])], GameEnums.NotificationKind.SUCCESS)
		elif int(result["skipped"]) > 0:
			EventBus.notify("Not enough stone to repair.", GameEnums.NotificationKind.WARNING)
		else:
			EventBus.notify("Nothing needs repair.", GameEnums.NotificationKind.INFO))
	EventBus.command_toggle_alert_pause.connect(func() -> void:
		alert_pause = not alert_pause
		EventBus.notify("Auto-pause on enemy sighting: ON." if alert_pause else "Auto-pause on enemy sighting: OFF.", GameEnums.NotificationKind.INFO))
	EventBus.command_auto_staff.connect(func() -> void:
		var placed: int = workplace_system.auto_staff()
		EventBus.notify(Tx.t("%d idle villager(s) sent to empty workplaces.") % placed if placed > 0 else Tx.t("No idle villagers or no workplace needs staff."), GameEnums.NotificationKind.SUCCESS if placed > 0 else GameEnums.NotificationKind.INFO))
	EventBus.day_passed.connect(growth_system.on_day_passed)
	family_system = FamilySystem.new()
	family_system.setup(config, population_manager, growth_system, building_manager, resource_manager)
	family_system.workplaces = workplace_system
	family_system.military = military_system
	family_system.popularity = popularity_system
	EventBus.day_passed.connect(family_system.on_day_passed)
	EventBus.day_passed.connect(func(_d: Variant = null, _s: Variant = null, _y: Variant = null) -> void:
		world_manager.regrow_trees(0.02, _regrow_rng))
	EventBus.day_passed.connect(raid_system.on_day_passed)
	EventBus.day_passed.connect(ending_system.on_day_passed)
	EventBus.day_passed.connect(mode_system.on_day_passed)
	EventBus.day_passed.connect(diplomacy.on_day_passed)
	EventBus.day_passed.connect(decisions.on_day_passed)
	EventBus.day_passed.connect(research_system.on_day_passed)
	EventBus.command_research.connect(_on_research_command)
	EventBus.command_advance_age.connect(_on_advance_age_command)
	military_system.keep_fallen.connect(func() -> void: ending_system.declare_defeat())
	EventBus.command_trade.connect(_on_trade_command)
	EventBus.research_completed.connect(_on_research_completed)
	EventBus.day_passed.connect(weather_system.on_day_passed)
	EventBus.day_passed.connect(popularity_system.on_day_passed)
	garrison_system = GarrisonSystem.new()
	garrison_system.name = "GarrisonSystem"
	add_child(garrison_system)
	garrison_system.setup(building_manager, population_manager, hauling_system, grid)
	hud.set_garrison_system(garrison_system)
	defense_system.garrison_system = garrison_system
	garrison_system.rally_hook = Callable(military_system, "rally_destination")
	building_manager.building_added.connect(func(placed: BuildingInstance) -> void:
		var placed_definition: BuildingDefinition = building_manager.get_definition(placed.definition_id)
		if placed_definition != null:
			population_manager.unblock_area(placed.origin, placed.get_footprint(placed_definition)))
	ship_system = ShipSystem.new()
	ship_system.setup(building_manager, resource_manager, world_manager)
	ship_system.research = research_system
	ship_system.military = military_system
	ship_system.population_manager = population_manager
	ship_system.rival_probe = func() -> int: return rival_council.active_count() if rival_council != null else 0
	diplomacy.setup(rival_council, military_system, resource_manager, ship_system)
	rival_council.diplomacy = diplomacy
	sfx.connect_diplomacy(ship_system.naval, diplomacy, decisions)
	decisions.setup(resource_manager, population_manager, military_system, random_events)
	decisions.enabled = DisplayServer.get_name() != "headless"
	decisions.present_callback = func(request: Dictionary) -> void:
		if hud != null and hud.choice_dialog != null:
			hud.choice_dialog.present(request)
	bind_offer_callback()
	if hud != null and hud.diplomacy_dialog != null:
		hud.diplomacy_dialog.bind(diplomacy)
	mode_system.setup(raid_system, ending_system, military_system, population_manager, resource_manager, building_manager, ship_system)
	population_manager.ferry_hook = Callable(ship_system, "try_ferry")
	ship_system.projectiles = projectile_system
	selection_controller.ship_system = ship_system
	view3d.selection_controller = selection_controller
	selection_controller.work_area_system = work_area_system
	view3d.work_area_system = work_area_system
	view3d.daily_life = daily_life
	view3d.garrison_system = garrison_system
	military_system.terrain_at = func(cell: Vector2i) -> int: return world_manager.get_terrain_value(cell)
	view3d.area_localization = hud.localization if hud != null else null
	view3d.banner_system = banner_system
	hud.banner_system = banner_system
	hud.work_area_system = work_area_system
	hud.daily_life = daily_life
	hud.world_manager = world_manager
	selection_controller.military_system = military_system
	EventBus.command_ship_move.connect(func(world_position: Vector2) -> void:
		var result: Dictionary = ship_system.order_move_selected(world_position)
		if not bool(result["ok"]):
			EventBus.notify(String(result["reason"]), GameEnums.NotificationKind.WARNING)
		hud.refresh())
	EventBus.command_ship_recall.connect(func() -> void:
		if ship_system.recall(ship_system.selected.x, ship_system.selected.y):
			EventBus.notify(Tx.t("The ship sails back to its berth."), GameEnums.NotificationKind.INFO)
		hud.refresh())
	workplace_system.ships = ship_system
	view3d.ship_system = ship_system
	view3d.mode_system = mode_system
	hud.set_ship_system(ship_system)
	EventBus.day_passed.connect(ship_system.on_day_passed)
	EventBus.command_build_ship.connect(func(building_id: int, kind: String) -> void:
		var result: Dictionary = ship_system.order(building_id, kind)
		if not bool(result["ok"]):
			EventBus.notify(String(result["reason"]), GameEnums.NotificationKind.WARNING)
		hud.refresh())
	post_system = PostSystem.new()
	post_system.name = "PostSystem"
	add_child(post_system)
	post_system.setup(building_manager, population_manager, military_system, hauling_system, grid)
	post_system.garrison_system = garrison_system
	post_system.projectiles = projectile_system
	post_system.research = research_system
	view3d.post_system = post_system
	hud.set_post_system(post_system)
	EventBus.command_post_man.connect(func(building_id: int) -> void:
		post_system.man(building_id, 1)
		hud.refresh())
	view3d.color_grade = ColorGrade.saved_index()
	EventBus.command_set_color_grade.connect(func(index: int) -> void: view3d.color_grade = index)
	EventBus.command_set_graphics.connect(func(level: int) -> void:
		GameSettings.preferences.set_value(GraphicsQuality.PREFERENCE_KEY, float(level))
		view3d.apply_quality(level)
		EventBus.notify(Tx.t("Graphics: %s.") % Tx.t(GraphicsQuality.name_of(level)), GameEnums.NotificationKind.INFO))
	EventBus.command_post_man_all.connect(func(definition_id: String) -> void:
		var sent: int = post_system.man_all(definition_id)
		EventBus.notify(Tx.t("%d soldier(s) sent to their posts.") % sent if sent > 0 else Tx.t("No free soldiers or free posts."), GameEnums.NotificationKind.INFO)
		hud.refresh())
	EventBus.command_select_garrison.connect(func(ids: Array) -> void:
		if not ids.is_empty():
			selection_controller.select_villagers(ids))
	EventBus.command_post_release.connect(func(building_id: int) -> void:
		post_system.stand_down(building_id, -1)
		hud.refresh())
	sfx.connect_garrison(garrison_system)
	EventBus.command_ring_bell.connect(garrison_system.ring_bell)
	EventBus.command_garrison_release.connect(func(building_id: int, count: int) -> void:
		garrison_system.release(building_id, count)
		hud.refresh())
	advisor_system = AdvisorSystem.new()
	advisor_system.name = "AdvisorSystem"
	add_child(advisor_system)
	advisor_system.setup(building_manager, resource_manager, popularity_system, raid_system, population_manager)
	EventBus.day_passed.connect(func(day: int, season: Variant, year: Variant) -> void: advisor_system.on_day_passed(day, season, year))


## Set while a loading screen is up: called with (fraction, text) at the main stages of a new game.
var load_progress: Callable = Callable()


## Wall-clock cost of each reported stage of the latest new game or load: [[text, milliseconds], ...].
## Measured, never estimated: the loading screen's bar follows the same calls.
var load_timings: Array = []
var _stage_text: String = ""
var _stage_started: int = 0


func _report_progress(amount: float, text: String) -> void:
	var now: int = Time.get_ticks_usec()
	if _stage_text != "":
		load_timings.append([_stage_text, float(now - _stage_started) / 1000.0])
	_stage_text = text
	_stage_started = now
	if load_progress.is_valid():
		load_progress.call(amount, text)


## Closes the last stage so its time is recorded too.
func finish_load_timings() -> void:
	if _stage_text != "":
		load_timings.append([_stage_text, float(Time.get_ticks_usec() - _stage_started) / 1000.0])
	_stage_text = ""


## Chooses the player's civilization (an unknown id falls back to the first) and restyles the buildings.
func set_player_civ(id: String, chosen: bool = true) -> void:
	id = Civilizations.canonical(id)
	player_civ_chosen = chosen and Civilizations.has(id)
	player_civ = id if Civilizations.has(id) else Civilizations.DEFAULT_ID
	if rival_council != null and world_manager != null:
		rival_council.assign_civilizations(player_civ, world_manager.seed_value)
	if view3d != null:
		view3d.player_civ = player_civ
	if hud != null:
		hud.refresh_building_icons()


func start_new_game(seed_value: int) -> bool:
	if world_manager == null:
		return false
	if rival_council != null:
		rival_council.assign_civilizations(player_civ, seed_value)
	_report_progress(0.1, "Clearing the old settlement…")
	placement_manager.cancel()
	selection_controller.clear_selection()
	population_manager.clear()
	military_system.clear()
	garrison_system.reset()
	projectile_system.reset()
	defense_system.reset()
	hauling_system.clear()
	building_manager.clear()
	construction_manager.reset()
	fog.reset()
	id_generator.restore(1)
	_report_progress(0.2, "Shaping the land…")
	world_manager.map_type = next_map_type if MapTypes.is_valid(next_map_type) else "classic"
	world_manager.map_options = next_map_options.duplicate()
	next_map_type = "classic"
	next_map_options = {}
	# A new map is checked (landmass, timber, ore, farmland, building ground) and rebuilt from a derived
	# seed until the start is fair; loading a save replays the saved attempt instead.
	world_manager.validate_new_maps = true
	var generated: bool = world_manager.generate(seed_value)
	world_manager.validate_new_maps = false
	if not generated:
		return false
	resource_manager.restore({"inventory": starting_inventory, "applied_sources": []})
	SimulationManager.set_speed(config.get_float("simulation.default_speed", 1.0))
	SimulationManager.set_paused(false)
	calendar_manager.reset()

	_report_progress(0.55, "Raising the keep…")
	var keep_origin: Vector2i = config.get_vector2i("world.keep_origin", Vector2i(62, 62))
	var keep: BuildingInstance = building_manager.add_building(
		"keep", keep_origin, 0, GameEnums.BuildingState.COMPLETE, false, 1.0, -1, true
	)
	if keep == null:
		push_error("GameSession: could not place the starting keep.")
		return false
	var spawn_origin: Vector2i = config.get_vector2i("world.spawn_origin", Vector2i(59, 65))
	var villager_count: int = config.get_int("game.starting_villagers", 5)
	_report_progress(0.7, "Gathering your villagers…")
	if not population_manager.spawn_starting_population(
		villager_count, spawn_origin, seed_value, keep.id
	):
		return false
	_report_progress(0.82, "Preparing the economy…")
	workplace_system.reset_state()
	work_area_system.reset()
	daily_life.reset()
	daily_life.place_fire_pit()
	banner_system.reset()
	growth_system.reset()
	family_system.reset()
	ship_system.reset()
	mode_system.reset()
	raid_system.reset()
	peaceful = false
	raid_system.enabled = config.get_bool("raids.enabled", true)
	rival_council.reset()
	diplomacy.reset()
	decisions.reset()
	training_queue.reset()
	campaign.active = -1
	research_system.reset()
	age_system.reset()
	_age_hint_shown = -1
	building_manager.health_bonus = 0.0
	ending_system.reset()
	ending_system.rival_mode = false
	weather_system.reset(seed_value)
	calendar_manager.start_at(next_start_season, next_start_time)
	if next_start_weather != "":
		weather_system.set_state(next_start_weather)
	next_start_season = ""
	next_start_time = -1.0
	next_start_weather = ""
	popularity_system.reset()
	advisor_system.reset()
	var initial_camera: Dictionary = {
		"position": [grid.cell_to_world(spawn_origin).x, grid.cell_to_world(spawn_origin).y],
		"orientation": 0,
		"zoom": config.get_float("camera.initial_zoom", 1.0),
	}
	camera_controller.restore(initial_camera)
	population_manager.set_camera_rotation(camera_controller.rotation)
	_report_progress(0.92, "Lifting the fog…")
	fog.update(_fog_sources())
	_refresh_world_tint()
	hud.set_active_building("")
	hud.refresh()
	return true


func _on_simulation_tick(step: float) -> void:
	# Capture the interval start before advancing the shared calendar. Shifts
	# count only the portion of this tick that overlaps working hours.
	var start_progress: float = calendar_manager.clock.get_day_progress()
	var seconds_per_day: float = calendar_manager.clock.seconds_per_day
	calendar_manager.on_simulation_tick(step)
	research_system.advance(step)
	population_manager.on_simulation_tick(step)
	woodcutting_system.on_simulation_tick(step)
	world_manager.decay_stumps(step, _regrow_rng)
	world_manager.wildlife.on_simulation_tick(step)
	hauling_system.on_simulation_tick(step)
	workplace_system.on_simulation_tick(step, start_progress, seconds_per_day)
	work_area_system.on_simulation_tick(step)
	daily_life.on_simulation_tick(step)
	military_system.on_simulation_tick(step)
	garrison_system.on_simulation_tick(step)
	post_system.on_simulation_tick(step)
	ship_system.on_simulation_tick(step)
	defense_system.on_simulation_tick(step)
	projectile_system.on_simulation_tick(step)
	construction_manager.on_simulation_tick(step)
	training_queue.speed = 1.0 + research_system.bonus("train_speed")
	training_queue.on_simulation_tick(step)
	rival_council.on_tick(step)
	raid_system.on_tick(step)
	if fog.tick(step, _fog_sources):
		military_system.apply_fog()
	hud.refresh()


## Everything of the player's that sees: [position, radius in cells].
func _fog_sources() -> Array:
	var sources: Array = []
	for instance: BuildingInstance in building_manager.get_all():
		var definition: BuildingDefinition = building_manager.get_definition(instance.definition_id)
		var centre: Vector2 = grid.cell_to_world(instance.origin)
		if definition != null:
			centre += Vector2(instance.get_footprint(definition)) * grid.cell_size * 0.5
		var radius: int = FogOfWar.SIGHT_BUILDING
		if instance.definition_id == "keep":
			radius = FogOfWar.SIGHT_KEEP
		elif instance.definition_id == "tower":
			radius = FogOfWar.SIGHT_TOWER
		sources.append([centre, radius])
	var soldiers: Dictionary = {}
	for id: int in military_system.get_soldier_ids():
		soldiers[id] = true
	for node: Villager in population_manager.get_all_nodes():
		sources.append([node.global_position, FogOfWar.SIGHT_SOLDIER if soldiers.has(node.data.id) else FogOfWar.SIGHT_VILLAGER])
	return sources


func _movement_factor(world_position: Vector2) -> float:
	var pack_horses: float = 1.0 + 0.1 * float(mini(building_manager.complete_count("stable"), 2))
	world_manager.tread(world_position)
	return world_manager.get_move_factor_at(world_position) * weather_system.get_move_factor() * pack_horses


func _refresh_world_tint() -> void:
	if world_view == null or season_manager == null:
		return
	world_view.set_season_tint(season_manager.get_tint() * weather_system.get_tint())
	if view3d != null:
		view3d.set_snow_target(0.9 if season_manager.get_season_id() == "winter" else 0.0)
		view3d.set_climate(season_manager.get_season_id(), weather_system.state_id)


func _on_season_modifiers_changed(_season_id: String, _year: int, _day: int) -> void:
	_refresh_world_tint()
	hud.minimap.set_season_tint(season_manager.get_tint())


func _on_camera_orientation_changed(_orientation: int, radians: float) -> void:
	population_manager.set_camera_rotation(radians)
	military_system.set_camera_rotation(radians)


func _on_tool_selected(tool_id: int) -> void:
	if tool_id == GameEnums.Tool.BUILD and not placement_manager.is_active():
		var definitions: Array[BuildingDefinition] = building_manager.get_buildable_definitions()
		if not definitions.is_empty():
			_on_build_selected(definitions[0].id)
			return
	selection_controller.set_tool(tool_id)


func _on_build_selected(definition_id: String) -> void:
	if placement_manager.begin(definition_id):
		selection_controller.set_tool(GameEnums.Tool.BUILD)
		hud.set_active_building(definition_id)


func _on_cancel() -> void:
	placement_manager.cancel()
	hud.set_active_building("")
	selection_controller.set_tool(GameEnums.Tool.SELECT)
	population_manager.cancel_tasks(selection_controller.get_selected_villager_ids())


## Area tool: a click places a new area of the chosen kind, or moves the area being repositioned.
func _on_area_click(world_position: Vector2) -> void:
	if work_area_system.moving_id >= 0:
		work_area_system.move_area(work_area_system.moving_id, world_position)
		work_area_system.moving_id = -1
	elif work_area_system.pending_kind != "":
		work_area_system.add_area(work_area_system.pending_kind, world_position, work_area_system.pending_radius)
	work_area_system.pending_kind = ""
	selection_controller.set_tool(GameEnums.Tool.SELECT)
	hud.refresh_work_areas()


## Mouse wheel resizes work areas: the one being aimed with the area tool, or the one under the
## cursor while the work-area window is open. Returns true when it used the wheel.
func _on_wheel_area(direction: int, screen_position: Vector2) -> bool:
	if selection_controller.tool == GameEnums.Tool.AREA and work_area_system.moving_id < 0:
		work_area_system.pending_radius = clampf(work_area_system.pending_radius + float(direction), WorkAreaSystem.MIN_RADIUS_CELLS, WorkAreaSystem.MAX_RADIUS_CELLS)
		return true
	var radius_target: int = work_area_system.moving_id if selection_controller.tool == GameEnums.Tool.AREA else -1
	if radius_target >= 0:
		var moving: Dictionary = work_area_system.get_area(radius_target)
		work_area_system.resize_area(radius_target, float(moving["radius"]) + float(direction))
		return true
	if work_area_system.show_overlay and selection_controller.tool == GameEnums.Tool.SELECT:
		if work_area_system.scroll_resize(camera_controller.pick_world(screen_position), direction):
			hud.refresh_work_areas()
			return true
	return false


func _on_set_stance(stance: int) -> void:
	military_system.set_stance(selection_controller.get_selected_villager_ids(), stance)
	EventBus.notify(Tx.t("Stance: %s.") % Tx.t(SoldierOrders.NAMES[clampi(stance, 0, SoldierOrders.NAMES.size() - 1)]), GameEnums.NotificationKind.INFO)
	hud.refresh()


func _on_set_formation(kind: int) -> void:
	population_manager.formation = clampi(kind, 0, Formation.NAMES.size() - 1)
	EventBus.notify(Tx.t("Formation: %s.") % Tx.t(Formation.NAMES[population_manager.formation]), GameEnums.NotificationKind.INFO)
	hud.refresh()


func _on_garrison_selected() -> void:
	var ids: Array[int] = selection_controller.get_selected_villager_ids()
	if ids.is_empty():
		return
	var centre: Vector2 = military_system.centre_of_ids(ids)
	var building_id: int = garrison_system.nearest_shelter(centre)
	if building_id < 0 or garrison_system.send_to(ids, building_id) <= 0:
		EventBus.notify(Tx.t("No building with room to garrison in."), GameEnums.NotificationKind.WARNING)


func _on_ungarrison_selected() -> void:
	var released: int = 0
	var building_id: int = selection_controller.get_selected_building_id()
	if building_id >= 0:
		released = garrison_system.release(building_id)
	else:
		for id: int in selection_controller.get_selected_villager_ids():
			var inside: int = garrison_system.building_of(id)
			if inside >= 0:
				released += garrison_system.release(inside)
				break
	if released == 0:
		EventBus.notify(Tx.t("Nobody to ungarrison."), GameEnums.NotificationKind.INFO)


func _on_stop() -> void:
	# Halts the selected villagers where they stand without changing the tool.
	var ids: Array[int] = selection_controller.get_selected_villager_ids()
	military_system.clear_orders(ids)
	population_manager.cancel_tasks(ids)


func _on_assign_builders() -> void:
	var building_id: int = selection_controller.get_selected_building_id()
	if building_id < 0:
		for instance: BuildingInstance in building_manager.get_all():
			if instance.state == GameEnums.BuildingState.UNDER_CONSTRUCTION:
				building_id = instance.id
				break
	if building_id < 0:
		EventBus.notify("No construction site available.", GameEnums.NotificationKind.WARNING)
		return
	var assigned: int = construction_manager.assign_builders_to_building(
		building_id, selection_controller.get_selected_villager_ids()
	)
	if assigned > 0:
		EventBus.notify(Tx.t("%d builder(s) assigned.") % assigned, GameEnums.NotificationKind.SUCCESS)
	else:
		EventBus.notify("No builders could be assigned.", GameEnums.NotificationKind.WARNING)


func _on_speed_selected(speed: float) -> void:
	SimulationManager.set_speed(speed)


## A skirmish with no enemies at all: build and grow in peace.
func start_peaceful_game(seed_value: int) -> bool:
	if not GameManager.start_new_game(seed_value):
		return false
	peaceful = true
	raid_system.enabled = false
	EventBus.notify("Peaceful mode: no raiders will come. Build at your leisure.", GameEnums.NotificationKind.INFO)
	return true


## Skirmish start: 0 = poor (half the wood and stone), 1 = normal, 2 = rich
## (more wood, stone and gold, as far as storage allows).
func apply_start_resources(level: int) -> void:
	match level:
		0:
			for resource_id: String in ["wood", "stone"]:
				var half: int = resource_manager.get_quantity(resource_id) / 2
				if half > 0:
					resource_manager.debit(resource_id, half, "start_poor:" + resource_id)
		2:
			for entry: Array in [["wood", 120], ["stone", 60], ["gold", 100]]:
				var resource_id: String = String(entry[0])
				var amount: int = mini(int(entry[1]), resource_manager.get_space(resource_id))
				if amount > 0:
					resource_manager.credit(resource_id, amount, "start_rich:" + resource_id)


## A rival's fortress site near `target`: walkable, and on the land the keep can walk to, so an island
## map never strands a lord on a separate island or in the sea (a lone corner on the keep's landmass
## is used instead, the closest one to the target).
func _land_site_near(target: Vector2, keep: Vector2) -> Vector2:
	var reach: PackedByteArray = MapValidator.land_reach(grid.size, world_manager.terrain, grid.world_to_cell(keep))
	var best: Vector2 = navigation.get_nearest_walkable_world(target)
	var best_cell: Vector2i = grid.world_to_cell(best)
	if grid.is_inside(best_cell) and reach[grid.index(best_cell)] == 1:
		return best
	var closest: float = INF
	for y: int in range(grid.size.y):
		for x: int in range(grid.size.x):
			if reach[y * grid.size.x + x] != 1:
				continue
			var point: Vector2 = grid.cell_to_world(Vector2i(x, y))
			var distance: float = point.distance_to(target)
			if distance < closest and navigation.is_walkable_cell(Vector2i(x, y)):
				closest = distance
				best = point
	return navigation.get_nearest_walkable_world(best)


## Moves a lord's site (within 14 cells, on land the keep can reach) to the spot whose resources
## are closest to the player's, preferring spots near the original.
func _fair_site(site: Vector2, keep: Vector2, reference: float, others: Array[Vector2]) -> Vector2:
	var reach: PackedByteArray = MapValidator.land_reach(grid.size, world_manager.terrain, grid.world_to_cell(keep))
	var origin: Vector2i = grid.world_to_cell(site)
	var best: Vector2 = site
	var best_cost: float = INF
	for dy: int in range(-14, 15, 2):
		for dx: int in range(-14, 15, 2):
			var cell: Vector2i = origin + Vector2i(dx, dy)
			if not grid.is_inside(cell) or reach[grid.index(cell)] != 1:
				continue
			if (dx != 0 or dy != 0) and not navigation.is_walkable_cell(cell):
				continue
			var point: Vector2 = grid.cell_to_world(cell)
			if (dx != 0 or dy != 0) and point.distance_to(keep) < 20.0 * float(grid.cell_size):
				continue
			var crowded: bool = false
			for other: Vector2 in others:
				if other != site and other.distance_to(point) < 12.0 * float(grid.cell_size):
					crowded = true
			if crowded:
				continue
			var value: float = StartLayout.score(grid.size, world_manager.terrain, world_manager.trees, world_manager.stones, cell)
			var cost: float = absf(value - reference) + 0.15 * Vector2(dx, dy).length()
			if cost < best_cost:
				best_cost = cost
				best = point
	return best


## Skirmish against a computer-controlled rival lord: its fortress stands in the
## far corner of the map, raid waves are off, and destroying the fortress wins.
func start_rival_game(seed_value: int, level: int, lord_count: int = 1, skill_level: int = -1, personality: String = "") -> bool:
	var edge: float = RIVAL_EDGE[clampi(next_rival_distance, 0, RIVAL_EDGE.size() - 1)]
	next_rival_distance = 1
	if not GameManager.start_new_game(seed_value):
		return false
	raid_system.set_difficulty(level)
	raid_system.set_ai_level(skill_level if skill_level >= 0 else AiProfile.level_for_legacy(level))
	var keep: Vector2 = military_system.get_keep_position()
	var bounds: Rect2 = grid.world_bounds()
	var layout: int = clampi(next_start_layout, 0, StartLayout.NAMES.size() - 1)
	var fair: bool = next_fair_start
	next_start_layout = 0
	next_fair_start = false
	var wanted: int = clampi(lord_count, 1, RivalCouncil.MAX_LORDS)
	var corners: Array[Vector2] = []
	for target: Vector2 in StartLayout.targets(bounds, keep, wanted, layout, edge, seed_value):
		corners.append(_land_site_near(target, keep))
	if layout == StartLayout.CORNERS:
		# The farthest corner from the keep first: each lord takes one.
		corners.sort_custom(func(a: Vector2, b: Vector2) -> bool: return a.distance_to(keep) > b.distance_to(keep))
	var sites: Array[Vector2] = []
	# Lords stand apart: on a small landmass two corners can land on the same spot, so skip those.
	for corner: Vector2 in corners:
		var crowded: bool = false
		for taken: Vector2 in sites:
			if taken.distance_to(corner) < 12.0 * float(grid.cell_size):
				crowded = true
		if not crowded and sites.size() < wanted:
			sites.append(corner)
	for corner: Vector2 in corners:
		if sites.size() < wanted and not sites.has(corner):
			sites.append(corner)
	var keep_cell: Vector2i = grid.world_to_cell(keep)
	var reference: float = StartLayout.score(grid.size, world_manager.terrain, world_manager.trees, world_manager.stones, keep_cell)
	if fair:
		for i: int in range(sites.size()):
			sites[i] = _fair_site(sites[i], keep, reference, sites)
	var scores: Array[float] = [reference]
	for site: Vector2 in sites:
		scores.append(StartLayout.score(grid.size, world_manager.terrain, world_manager.trees, world_manager.stones, grid.world_to_cell(site)))
	last_start_report = {"scores": scores, "balance": StartLayout.balance(scores), "gap": StartLayout.worst_gap(scores), "layout": layout, "fair": fair, "sites": sites.duplicate()}
	if not rival_council.start(sites, level, skill_level, personality, seed_value):
		return false
	diplomacy.begin()
	raid_system.enabled = false
	if sites.size() == 1:
		EventBus.notify(_loc("msg.rival_start", "A rival lord has built a stronghold to the {direction}. Destroy it to win, and hold off his armies.", {"direction": _compass_name(sites[0] - keep)}), GameEnums.NotificationKind.WARNING)
	else:
		EventBus.notify(Tx.t("%d rival lords have built strongholds across the map. Destroy them all to win.") % sites.size(), GameEnums.NotificationKind.WARNING)
	return true


## Lords' offers and demands are put to you in the choice dialog.
func bind_offer_callback() -> void:
	diplomacy.offer_callback = func(offer: Dictionary) -> void:
		if hud == null or hud.choice_dialog == null:
			return
		var accept_label: String = Tx.t("Accept")
		var decline_label: String = Tx.t("Decline")
		if String(offer["kind"]) == "tribute":
			accept_label = Tx.t("Pay the tribute")
			decline_label = Tx.t("Refuse")
		hud.choice_dialog.present({"title": offer["title"], "body": offer["body"], "default": 1,
			"options": [{"label": accept_label, "tip": ""}, {"label": decline_label, "tip": ""}],
			"on_choice": func(choice: int) -> void: diplomacy.answer(int(offer["id"]), choice == 0)})


## Starts a game in one of the `ModeSystem` modes. Returns false if the map could not be made.
func start_mode(id: String, seed_value: int, level: int, lord_count: int, skill_level: int, personality: String, wealth: int) -> bool:
	var ok: bool = false
	match id:
		ModeSystem.SURVIVAL, ModeSystem.FORTRESS:
			ok = GameManager.start_new_game(seed_value)
			if ok:
				raid_system.set_difficulty(level)
				raid_system.set_ai_level(skill_level if skill_level >= 0 else AiProfile.level_for_legacy(level))
				mode_system.begin(id)
		ModeSystem.CONQUEST:
			ok = start_rival_game(seed_value, level, maxi(2, lord_count), skill_level, personality)
			if ok:
				mode_system.begin(id)
		ModeSystem.KOTH:
			ok = start_rival_game(seed_value, level, maxi(2, lord_count), skill_level, personality)
			if ok:
				var site: Vector2 = _hill_site()
				mode_system.begin(id, site)
				_garrison_hill(site, skill_level if skill_level >= 0 else AiProfile.level_for_legacy(level))
		ModeSystem.NAVAL:
			next_map_type = "lakes"
			ok = start_rival_game(seed_value, level, maxi(2, lord_count), skill_level, "naval" if personality == "" else personality)
			if ok:
				mode_system.begin(id)
				EventBus.notify(Tx.t("Rival fleets will raid your shore. Build a dock, a shipyard and war galleys."), GameEnums.NotificationKind.WARNING)
		ModeSystem.ECONOMIC, ModeSystem.FREE:
			ok = start_peaceful_game(seed_value)
			if ok:
				mode_system.begin(id)
		_:
			return false
	if ok:
		if id == ModeSystem.FORTRESS or id == ModeSystem.FREE:
			wealth = 2
		apply_start_resources(wealth)
		EventBus.notify("%s: %s" % [Tx.k("mode." + id, ModeSystem.label_of(id)), Tx.k("mode.desc." + id, ModeSystem.description_of(id))], GameEnums.NotificationKind.INFO)
	return ok


## A hill 700-1100 pixels from the keep toward the middle of the map.
func _hill_site() -> Vector2:
	var keep: Vector2 = military_system.get_keep_position()
	var bounds: Rect2 = grid.world_bounds()
	var centre: Vector2 = bounds.position + bounds.size * 0.5
	var direction: Vector2 = (centre - keep).normalized() if centre.distance_to(keep) > 1.0 else Vector2.RIGHT
	var distance: float = clampf(centre.distance_to(keep), 700.0, 1100.0)
	return navigation.get_nearest_walkable_world(keep + direction * distance)


## A warband already stands on the hill; later raids reinforce it.
func _garrison_hill(site: Vector2, skill_level: int) -> void:
	var roles: Array[String] = [UnitRoles.MILITIA, UnitRoles.ARCHER, UnitRoles.SPEARMAN, UnitRoles.MILITIA, UnitRoles.ARCHER, UnitRoles.SPEARMAN, UnitRoles.SWORDSMAN, UnitRoles.SHIELD]
	var count: int = 4 + skill_level
	for i: int in range(count):
		military_system.spawn_role(site + Vector2.from_angle(float(i) * 0.9) * (40.0 + 10.0 * float(i % 3)), roles[i % roles.size()])


## Starts campaign scenario `index` (must be unlocked).
func start_campaign(index: int) -> bool:
	campaign.load_progress()
	if not campaign.is_unlocked(index):
		return false
	var goal: Dictionary = campaign.scenario(index)
	if bool(goal["rival"]):
		if not start_rival_game(int(goal["seed"]), int(goal["difficulty"])):
			return false
	else:
		if not GameManager.start_new_game(int(goal["seed"])):
			return false
		raid_system.set_difficulty(int(goal["difficulty"]))
		raid_system.first_raid_day = int(goal["first_raid_day"])
		raid_system.next_raid_day = int(goal["first_raid_day"])
		ending_system.rival_mode = true  # the scenario goal decides victory
	campaign.active = index
	var localization_repo: LocalizationRepository = hud.localization if hud != null else null
	var title_text: String = String(goal["title"])
	var brief_text: String = String(goal["brief"])
	if localization_repo != null:
		title_text = localization_repo.translate("campaign.%s.title" % goal["id"], title_text)
		brief_text = localization_repo.translate("campaign.%s.brief" % goal["id"], brief_text)
	EventBus.notify("%s: %s" % [title_text, brief_text], GameEnums.NotificationKind.INFO)
	var tip_text: String = String(goal.get("tip", ""))
	if not tip_text.is_empty():
		EventBus.notify(localization_repo.translate("campaign.%s.tip" % goal["id"], tip_text) if localization_repo != null else tip_text, GameEnums.NotificationKind.INFO)
	return true


func _campaign_snapshot() -> Dictionary:
	return {
		"days": calendar_manager.clock.total_days,
		"population": population_manager.get_population_count(),
		"waves": raid_system.wave,
		"raiders": military_system.get_enemy_count(),
		"rival_fallen": rival_council.all_fallen(),
	}


## Goal lines for the objectives panel: the campaign scenario, or the rival skirmish.
func goal_lines() -> Array[Dictionary]:
	if campaign.is_running():
		return campaign.progress_lines(_campaign_snapshot())
	var lines: Array[Dictionary] = []
	lines.append_array(mode_system.goal_lines())
	if peaceful and not mode_system.is_special():
		var rank_now: int = SettlementRank.rank_for_population(population_manager.get_population_count())
		lines.append({"text": "Grow into a City (%d villagers)" % SettlementRank.POPULATION_FOR_RANK[SettlementRank.TITLES.size() - 1], "done": settlement_rank.best_rank >= SettlementRank.TITLES.size() - 1 or rank_now >= SettlementRank.TITLES.size() - 1})
	if rival_council.active_count() > 1:
		lines.append({"text": "Destroy all rival strongholds (%d left)" % rival_council.active_count(), "done": false})
	elif rival_council.any_active():
		lines.append({"text": "Destroy the rival fortress", "done": false})
	return lines


## Daily check of the running scenario's goal.
func _check_campaign_goal() -> void:
	if not campaign.is_running():
		return
	var snapshot: Dictionary = _campaign_snapshot()
	if campaign.goal_met(snapshot):
		var title: String = String(campaign.scenario(campaign.active)["title"])
		var next_index: int = campaign.complete_active()
		EventBus.notify(Tx.t("Scenario complete: %s!%s") % [title, Tx.t(" The next scenario is unlocked.") if next_index >= 0 else Tx.t(" You finished the campaign!")], GameEnums.NotificationKind.SUCCESS)
		ending_system.declare_victory()


func _compass_word(offset: Vector2) -> String:
	var angle: float = fposmod(rad_to_deg(offset.angle()) + 360.0, 360.0)
	var names: Array[String] = ["east", "south-east", "south", "south-west", "west", "north-west", "north", "north-east"]
	return names[int(round(angle / 45.0)) % 8]


func _on_new_game() -> void:
	GameManager.start_new_game(int(Time.get_unix_time_from_system()))
	_offer_granary()


## Short seasonal advice, a harvest-time popularity lift, and a yearly summary.
func _on_season_notice(season_id: String, year: int, _day: int) -> void:
	if popularity_system == null or resource_manager == null:
		return
	match season_id:
		"spring":
			if year > 1:
				EventBus.notify(Tx.t("Year %d begins. The village now holds %d villagers (%d raiders defeated, %d villagers lost).") % [year, population_manager.get_population_count(), enemies_defeated, villagers_lost], GameEnums.NotificationKind.INFO)
			else:
				EventBus.notify("Spring has come. Plant crops and gather wood.", GameEnums.NotificationKind.INFO)
		"summer":
			EventBus.notify("Summer: long days. Store food before autumn ends.", GameEnums.NotificationKind.INFO)
		"autumn":
			popularity_system.popularity = clampf(popularity_system.popularity + 5.0, 0.0, 100.0)
			popularity_system.changed.emit()
			EventBus.notify("Harvest season! Villagers are cheerful (+5 popularity).", GameEnums.NotificationKind.SUCCESS)
		"winter":
			EventBus.notify(Tx.t("Winter is here: %d food and %d wood in store. Keep the fires burning.") % [resource_manager.get_ration_total(), resource_manager.get_quantity("wood")], GameEnums.NotificationKind.WARNING)


## A well-loved, well-fed village with spare beds attracts a settler every
## sixth day (popularity 70+, five rations per villager).
func welcomes_settlers(total_days: int) -> bool:
	if total_days <= 0 or total_days % 6 != 0:
		return false
	var pop: int = population_manager.get_population_count()
	return (
		popularity_system.popularity >= 70.0
		and pop < building_manager.get_total_housing_capacity()
		and resource_manager.get_ration_total() >= pop * 5
	)


## Logs the day's numbers and raises early warnings: food falling for three
## days, or defences worn down below 40% health.
func _record_and_warn() -> void:
	var rations: int = resource_manager.get_ration_total()
	var pop: int = population_manager.get_population_count()
	stats_history.record({"food": rations, "population": pop, "gold": resource_manager.get_quantity("gold")})
	if pop > 0 and stats_history.falling("food", 3) and rations < pop * 6:
		var left: int = stats_history.days_until_empty("food", 3)
		if left >= 0 and left <= 10:
			EventBus.notify(Tx.t("Food will run out in about %d days at this rate!") % left, GameEnums.NotificationKind.ERROR)
		else:
			EventBus.notify("Food has fallen for three days in a row. Build farms or bakeries!", GameEnums.NotificationKind.WARNING)
	var worn: int = worn_defences()
	if worn > 0 and not auto_repair:
		EventBus.notify(Tx.t("%d defence(s) are badly damaged. Press Z to repair.") % worn, GameEnums.NotificationKind.WARNING)


## Finished walls, gates and towers below 40% health.
func worn_defences() -> int:
	var worn: int = 0
	for instance: BuildingInstance in building_manager.get_all():
		if not instance.is_complete() or not ["wall", "gate", "tower"].has(instance.definition_id):
			continue
		if instance.health < building_manager.max_health_of(instance.definition_id) * 0.4:
			worn += 1
	return worn


## Extra status line while a rival lord exists.
## Cancels all attack orders and sends every soldier back to the keep.
func recall_soldiers() -> int:
	var soldiers: Array[int] = military_system.get_soldier_ids()
	if soldiers.is_empty():
		EventBus.notify("Train soldiers first: you have none to send.", GameEnums.NotificationKind.WARNING)
		return 0
	military_system.clear_orders(soldiers)
	population_manager.command_move(soldiers, military_system.get_keep_position() + Vector2(0, 90))
	EventBus.notify(Tx.t("%d soldiers fall back to the keep.") % soldiers.size(), GameEnums.NotificationKind.INFO)
	return soldiers.size()


## Orders every soldier to attack the rival fortress. Returns how many obey.
func assault_rival() -> int:
	var target: RivalLord = rival_council.nearest(military_system.get_keep_position())
	if target == null:
		EventBus.notify("There is no rival fortress to attack.", GameEnums.NotificationKind.INFO)
		return 0
	var soldiers: Array[int] = military_system.get_soldier_ids()
	if soldiers.is_empty():
		EventBus.notify("Train soldiers first: you have none to send.", GameEnums.NotificationKind.WARNING)
		return 0
	diplomacy.on_player_aggression(target.index)
	var ordered: int = military_system.order_attack(soldiers, target.fort_id)
	if target.lone:
		EventBus.notify(Tx.t("%d soldiers march on the rival fortress!") % ordered, GameEnums.NotificationKind.SUCCESS)
	else:
		EventBus.notify(Tx.t("%d soldiers march on %s's stronghold!") % [ordered, target.lord_name()], GameEnums.NotificationKind.SUCCESS)
	return ordered


## Extra lines for the victory and defeat screen.
func ending_extras() -> Dictionary:
	return {
		"kills": enemies_defeated,
		"lost": villagers_lost,
		"milestones": achievements.unlocked_count(),
		"milestones_total": AchievementSystem.MILESTONES.size(),
		"title": settlement_rank.title(),
	}


## Trains idle villagers at finished barracks until the soldier target is met
## (at most five a day). Returns how many were trained.
func auto_recruit() -> int:
	if soldier_target <= 0:
		return 0
	var barracks: Array[int] = []
	for instance: BuildingInstance in building_manager.get_all():
		if instance.definition_id == "barracks" and instance.is_complete():
			barracks.append(instance.id)
	if barracks.is_empty():
		return 0
	var trained: int = 0
	while trained < 5 and military_system.get_soldier_ids().size() < soldier_target:
		var result: Dictionary = military_system.train_from_idle(barracks[trained % barracks.size()], false)
		if not bool(result.get("ok", false)):
			break
		trained += 1
	return trained


func campaign_status_text() -> String:
	if not campaign.is_running():
		return ""
	var goal: Dictionary = campaign.scenario(campaign.active)
	return _loc("status.campaign", "Campaign goal: {brief} (day {day}).", {
		"brief": _loc("campaign.%s.brief" % goal["id"], String(goal["brief"]), {}),
		"day": calendar_manager.clock.total_days})


func rival_status_lines() -> Array[String]:
	var lines: Array[String] = []
	var keep: Vector2 = military_system.get_keep_position()
	for lord: RivalLord in rival_council.lords:
		if not lord.active:
			continue
		if lord.lone:
			lines.append(_loc("status.rival", "Rival lord: next attack in {days} days with about {army} fighters. Stronghold ({health}% health): {direction}.", {
				"days": lord.days_until_attack(), "army": lord.planned_army(),
				"health": int(lord.fort_health_ratio() * 100.0),
				"direction": _compass_name(lord.fort_position - keep)}))
		else:
			lines.append("%s (%s, %s, tier %d): next attack in %d days with about %d fighters. Stronghold (%d%% health): %s." % [
				lord.lord_name(), lord.profile()["label"], AiProfile.level_name(lord.ai_level), lord.tier(), lord.days_until_attack(), lord.planned_army(),
				int(lord.fort_health_ratio() * 100.0), _compass_name(lord.fort_position - keep)])
	return lines


## One line per living lord about its economy and base.
func rival_economy_lines() -> Array[String]:
	var lines: Array[String] = []
	for lord: RivalLord in rival_council.lords:
		if lord.active:
			lines.append("%s: %s. Explored %d%%%s." % [lord.lord_name() if not lord.lone else "Rival", lord.base.summary(), int(lord.intel.explored_fraction() * 100.0), ", knows your keep" if lord.knows_keep else ""])
	return lines


func rival_status_text() -> String:
	return "\n".join(rival_status_lines())


## Translated text with {placeholders}; falls back to the English default.
func _loc(key: String, fallback: String, values: Dictionary) -> String:
	var text: String = fallback
	if hud != null and hud.localization != null:
		text = hud.localization.translate(key, fallback)
	return text.format(values)


## Compass direction as translated text.
func _compass_name(offset: Vector2) -> String:
	var word: String = _compass_word(offset)
	return _loc("compass." + word, word, {})


## One-line overview for the V key.
func status_text() -> String:
	var soldiers: Array[int] = military_system.get_soldier_ids()
	var veterans: int = 0
	for id: int in soldiers:
		if military_system.rank_of(id) > 0:
			veterans += 1
	return "Status (" + settlement_rank.title() + "): %d villagers, %d soldiers (%d veterans), next raid in %d days, %d raiders defeated." % [
		population_manager.get_population_count(), soldiers.size(), veterans,
		raid_system.days_until_raid(), enemies_defeated]


## Numbers the milestone checks look at.
func milestone_snapshot() -> Dictionary:
	var finished: int = 0
	for instance: BuildingInstance in building_manager.get_all():
		if instance.is_complete():
			finished += 1
	return {
		"population": population_manager.get_population_count(),
		"soldiers": military_system.get_soldier_ids().size(),
		"buildings": finished,
		"wave": raid_system.wave,
		"gold": resource_manager.get_quantity("gold"),
		"days": calendar_manager.clock.total_days,
		"kills": enemies_defeated,
	}


## One-line status at dawn: population, idle villagers and key stocks.
func daily_report_text() -> String:
	var rations: int = resource_manager.get_ration_total()
	var idle: int = population_manager.get_idle_ids().size()
	var pop: int = population_manager.get_population_count()
	var text: String = "Daily report: %d villagers (%d idle), %d food, %d wood, %d stone." % [
		pop, idle, rations, resource_manager.get_quantity("wood"), resource_manager.get_quantity("stone")]
	if pop > 0 and rations < pop * 2:
		text += " Food is running low!"
	return text


func _on_day_passed_autosave(day: int, _season: Variant, _year: Variant) -> void:
	_hint_next_age()
	_record_and_warn()
	popularity_system.tax_multiplier = 1.0 + 0.1 * float(settlement_rank.best_rank)
	var promoted: Dictionary = settlement_rank.update(population_manager.get_population_count())
	if not promoted.is_empty():
		resource_manager.credit("gold", int(promoted["gold"]), "rank:%s" % promoted["title"], "Settlement rank")
		popularity_system.tax_multiplier = 1.0 + 0.1 * float(settlement_rank.best_rank)
		if peaceful and not mode_system.is_special() and int(promoted["rank"]) >= SettlementRank.TITLES.size() - 1:
			EventBus.notify("Your peaceful city is complete. You win!", GameEnums.NotificationKind.SUCCESS)
			ending_system.declare_victory()
		EventBus.notify(Tx.t("Your settlement is now a %s! The crown grants %d gold.") % [Tx.t(String(promoted["title"])).to_lower(), int(promoted["gold"])], GameEnums.NotificationKind.SUCCESS)
	if not _stock_yesterday.is_empty():
		var delta_text: String = "Since yesterday: wood %+d, stone %+d, gold %+d." % [
			resource_manager.get_quantity("wood") - int(_stock_yesterday["wood"]),
			resource_manager.get_quantity("stone") - int(_stock_yesterday["stone"]),
			resource_manager.get_quantity("gold") - int(_stock_yesterday["gold"])]
		EventBus.notify(delta_text, GameEnums.NotificationKind.INFO)
	_stock_yesterday = {
		"wood": resource_manager.get_quantity("wood"),
		"stone": resource_manager.get_quantity("stone"),
		"gold": resource_manager.get_quantity("gold")}
	var recruited: int = auto_recruit()
	if recruited > 0:
		EventBus.notify(Tx.t("Barracks trained %d soldier(s) (target %d).") % [recruited, soldier_target], GameEnums.NotificationKind.SUCCESS)
	_check_campaign_goal()
	hud.refresh_goals()
	if achievements != null:
		for line: String in achievements.evaluate(milestone_snapshot()):
			EventBus.notify(line, GameEnums.NotificationKind.SUCCESS)
	if auto_repair and defense_system != null:
		var fixed: Dictionary = defense_system.repair_all(AUTO_REPAIR_RESERVE)
		if int(fixed["repaired"]) > 0:
			EventBus.notify(Tx.t("Repaired %d building(s) for %d stone.") % [int(fixed["repaired"]), int(fixed["stone"])], GameEnums.NotificationKind.SUCCESS)
	if random_events != null and welcomes_settlers(calendar_manager.clock.total_days):
		var arrival: String = random_events.trigger("wanderer", calendar_manager.clock.total_days)
		if not arrival.is_empty():
			EventBus.notify(arrival, GameEnums.NotificationKind.SUCCESS)
	if day > 0 and random_events != null:
		var event_text: String = random_events.on_day_passed(calendar_manager.clock.total_days)
		if not event_text.is_empty():
			EventBus.notify(event_text, GameEnums.NotificationKind.INFO)
	if day > 0 and population_manager != null:
		var low: bool = daily_report_text().ends_with("low!")
		EventBus.notify(daily_report_text(), GameEnums.NotificationKind.WARNING if low else GameEnums.NotificationKind.INFO)
	var every: int = maxi(0, GameSettings.get_int("save.autosave_days", 3))
	if every > 0 and day > 0 and day % every == 0 and not autosave_suspended:
		GameManager.autosave()


func _on_trade_command(resource_id: String, selling: bool) -> void:
	var result: Dictionary = trade_system.sell(resource_id) if selling else trade_system.buy(resource_id)
	if not bool(result["ok"]):
		EventBus.notify(String(result["reason"]), GameEnums.NotificationKind.WARNING)


func _on_research_command(tech_id: String) -> void:
	var result: Dictionary = research_system.start(tech_id)
	if bool(result["ok"]):
		EventBus.notify("Research started.", GameEnums.NotificationKind.INFO)
	else:
		EventBus.notify(String(result["reason"]), GameEnums.NotificationKind.WARNING)


var _age_hint_shown: int = -1


func _on_advance_age_command() -> void:
	var result: Dictionary = age_system.advance()
	if not bool(result["ok"]):
		EventBus.notify(String(result["reason"]), GameEnums.NotificationKind.WARNING)


func _on_age_advanced(index: int) -> void:
	EventBus.notify(Tx.t("Your settlement enters the %s! New buildings and technologies are unlocked.") % age_system.name_of(index), GameEnums.NotificationKind.SUCCESS)
	_age_hint_shown = -1
	sfx.play("fanfare")
	EventBus.age_celebrated.emit(index)
	var upgraded: int = building_manager.apply_age_upgrades(index - 1)
	if upgraded > 0:
		EventBus.notify(Tx.t("%d buildings were rebuilt in better materials.") % upgraded, GameEnums.NotificationKind.SUCCESS)
		sfx.play("thud")
	hud.refresh_build_buttons()


## Once the next age is within reach, say so (one hint per age).
func _hint_next_age() -> void:
	if age_system.is_last() or _age_hint_shown == age_system.current() or not age_system.can_advance():
		return
	_age_hint_shown = age_system.current()
	EventBus.notify(Tx.t("Your settlement is ready to advance to the %s. Open the Technology window (T) to advance.") % age_system.name_of(age_system.current() + 1), GameEnums.NotificationKind.INFO)


## True while a finished Technology Center stands (research needs one).
func has_technology_center() -> bool:
	for instance: BuildingInstance in building_manager.get_all():
		if instance.definition_id == "tech_center" and instance.is_complete():
			return true
	return false


## Storage and building looks follow the finished technologies.
func _apply_research_extras() -> void:
	building_manager.storage_bonus = research_system.bonus("storage")
	if view3d != null:
		view3d.set_tech_tier(research_system.visual_tier())


func _on_research_completed(_tech_id: String) -> void:
	_apply_defense_bonus()
	_apply_research_extras()
	EventBus.notify("Research complete!", GameEnums.NotificationKind.SUCCESS)


## Fortification raises the health of existing walls, gates and towers too.
func _apply_defense_bonus() -> void:
	var new_bonus: float = research_system.bonus("defense_health")
	var old_bonus: float = building_manager.health_bonus
	if is_equal_approx(new_bonus, old_bonus):
		return
	building_manager.health_bonus = new_bonus
	for instance: BuildingInstance in building_manager.get_all():
		if BuildingManager.DEFENCE_IDS.has(instance.definition_id):
			var level_max: float = building_manager.max_health_of(instance.definition_id)
			building_manager.rescale_health(instance, level_max / (1.0 + new_bonus) * (1.0 + old_bonus), level_max)
	building_manager._refresh_view()


func _on_save_game() -> void:
	GameManager.save_game()


func _on_load_game() -> void:
	GameManager.load_game_with_screen()


func _on_center_selection() -> void:
	selection_controller.center_on_selection()


func _on_select_soldiers() -> void:
	var ids: Array[int] = military_system.get_soldier_ids()
	if ids.is_empty():
		EventBus.notify("You have no soldiers.", GameEnums.NotificationKind.INFO)
		return
	selection_controller.select_villagers(ids)


func _on_center_keep() -> void:
	for instance: BuildingInstance in building_manager.get_all():
		if instance.definition_id == "keep":
			var cells: Vector2i = building_manager.get_definition("keep").footprint
			camera_controller.center_on(grid.cell_to_world_top_left(instance.origin) + Vector2(cells) * grid.cell_size * 0.5)
			return


func _on_center_world(world_position: Vector2) -> void:
	camera_controller.center_on(world_position)


func _on_assign_workers(building_id: int) -> void:
	if building_id < 0:
		EventBus.notify("Select a completed workplace first.", GameEnums.NotificationKind.WARNING)
		return
	var ids: Array[int] = selection_controller.get_selected_villager_ids()
	if ids.is_empty():
		EventBus.notify("Select villagers to assign.", GameEnums.NotificationKind.WARNING)
		return
	_assign_workers_to(building_id, ids)


func _assign_workers_to(building_id: int, ids: Array[int]) -> int:
	var assigned: int = 0
	var first_reason: String = ""
	for villager_id: int in ids:
		# An explicit order moves a villager from their old workplace, if the new one has room.
		var previous: int = workplace_system.get_assignment(villager_id)
		if previous == building_id:
			continue
		if previous >= 0 and not military_system.is_soldier(villager_id):
			if workplace_system.free_slots(building_id) <= 0:
				first_reason = "Workplace is at capacity." if first_reason.is_empty() else first_reason
				continue
			workplace_system.unassign(villager_id)
		var result: Dictionary = workplace_system.assign(building_id, villager_id)
		if bool(result.get("ok", false)):
			assigned += 1
		elif first_reason.is_empty():
			first_reason = String(result.get("reason", ""))
	if assigned > 0:
		EventBus.notify(Tx.t("%d worker(s) assigned.") % assigned, GameEnums.NotificationKind.SUCCESS)
	else:
		EventBus.notify("No villagers could be assigned." + ("" if first_reason.is_empty() else " " + first_reason), GameEnums.NotificationKind.WARNING)
	hud.refresh()
	return assigned


## Right-click with villagers selected: build, work, gather or move, depending
## on what is under the cursor. Returns the chosen action for tests and HUD.
## The archers' reply when ordered at something beyond bow range (a subtitle and a voice grunt).
func _on_target_out_of_range(_archer_count: int) -> void:
	EventBus.notify(Tx.t("Archers: \"Target out of range, sir!\""), GameEnums.NotificationKind.WARNING)
	if sfx != null:
		sfx.play("grunt")


func _on_smart_command(world_position: Vector2) -> String:
	var ids: Array[int] = selection_controller.get_selected_villager_ids()
	if ids.is_empty():
		return ""
	# Garrisoned soldiers obey a right-click: they step out of the tower door, then move or attack.
	if post_system != null:
		for posted_id: int in ids:
			post_system.release_soldier(posted_id)
	var enemy_id: int = military_system.get_enemy_at(world_position)
	if enemy_id >= 0:
		var attackers: int = military_system.order_attack(ids, enemy_id)
		if attackers > 0:
			EventBus.notify(Tx.t("%d soldier(s) attack.") % attackers, GameEnums.NotificationKind.INFO)
			return SmartCommand.ATTACK
		EventBus.notify("Only soldiers can attack.", GameEnums.NotificationKind.WARNING)
		return ""
	var cell: Vector2i = grid.clamp_cell(grid.world_to_cell(world_position))
	var decision: Dictionary = SmartCommand.classify(
		cell, building_manager, world_manager, workplace_system
	)
	var action: String = String(decision["action"])
	var building_id: int = int(decision["building_id"])
	match action:
		SmartCommand.BUILD:
			# An explicit order releases villagers from their workplace (soldiers stay soldiers).
			var recruits: Array[int] = []
			for villager_id: int in ids:
				if military_system.is_soldier(villager_id):
					continue
				workplace_system.unassign(villager_id)
				recruits.append(villager_id)
			var builders: int = construction_manager.assign_builders_to_building(building_id, recruits)
			if builders > 0:
				EventBus.notify(
					Tx.t("%d builder(s) assigned.") % builders, GameEnums.NotificationKind.SUCCESS
				)
			else:
				EventBus.notify("No builders could be assigned.", GameEnums.NotificationKind.WARNING)
		SmartCommand.GARRISON:
			var inside: int = garrison_system.send_to(ids, building_id)
			if inside > 0:
				EventBus.notify(Tx.t("%d villager(s) take shelter.") % inside, GameEnums.NotificationKind.INFO)
			else:
				EventBus.notify("No room inside, or only soldiers selected.", GameEnums.NotificationKind.WARNING)
		SmartCommand.WORK:
			_assign_workers_to(building_id, ids)
		SmartCommand.TRAIN:
			_train_soldiers(building_id, ids)
		SmartCommand.GATHER:
			population_manager.command_gather(ids, cell)
		_:
			population_manager.command_move(ids, world_position)
	return action


func _train_soldiers(barracks_id: int, ids: Array[int]) -> int:
	var trained: int = 0
	var last_reason: String = ""
	for villager_id: int in ids:
		var result: Dictionary = military_system.train(barracks_id, villager_id)
		if bool(result.get("ok", false)):
			trained += 1
		else:
			last_reason = String(result.get("reason", ""))
	if trained > 0:
		EventBus.notify(Tx.t("%d soldier(s) trained.") % trained, GameEnums.NotificationKind.SUCCESS)
	elif not last_reason.is_empty():
		EventBus.notify(last_reason, GameEnums.NotificationKind.WARNING)
	return trained


func _on_demolish(building_id: int) -> bool:
	return _demolish(building_id, false)


## Demolishes several buildings at once (the demolish tool). The keep is
## skipped. Returns how many were removed.
func _on_demolish_many(building_ids: Array) -> int:
	var removed: int = 0
	_demolish_refund.clear()
	for building_id: Variant in building_ids:
		if _demolish(int(building_id), true):
			removed += 1
	if removed > 0:
		EventBus.notify(Tx.t("%d building(s) demolished.%s") % [removed, _refund_text(_demolish_refund)], GameEnums.NotificationKind.INFO)
		hud.refresh()
	elif not building_ids.is_empty():
		EventBus.notify(Tx.t("Nothing to demolish there (the keep cannot be removed)."), GameEnums.NotificationKind.WARNING)
	return removed


func _demolish(building_id: int, quiet: bool) -> bool:
	var instance: BuildingInstance = building_manager.get_instance(building_id)
	if instance == null:
		return false
	if instance.definition_id == "keep":
		if not quiet:
			EventBus.notify("The keep cannot be demolished.", GameEnums.NotificationKind.WARNING)
		return false
	var definition: BuildingDefinition = building_manager.get_definition(instance.definition_id)
	population_manager.cancel_tasks(population_manager.get_assigned_builder_ids(building_id))
	workplace_system.remove_building(building_id)
	# 50-80% of the build cost comes back, more for a building in good repair (resources that do
	# not fit in the stores are lost).
	var refund: Dictionary = building_manager.refund_for(instance)
	var credited: Dictionary = {}
	for resource_id: Variant in refund.keys():
		var amount: int = mini(int(refund[resource_id]), resource_manager.get_space(String(resource_id)))
		if amount > 0 and resource_manager.credit(String(resource_id), amount, "demolish:%d:%s" % [building_id, String(resource_id)]):
			credited[resource_id] = amount
			_demolish_refund[resource_id] = int(_demolish_refund.get(resource_id, 0)) + amount
	training_queue.cancel_building(building_id)
	building_manager.remove_building(building_id)
	selection_controller.deselect_building()
	construction_manager.reconcile_assignments()
	if not quiet:
		EventBus.notify(Tx.t("Building demolished.%s") % _refund_text(credited), GameEnums.NotificationKind.INFO)
		hud.refresh()
	return true


## " Refunded: 40 wood, 12 stone." (empty when nothing came back)
func _refund_text(amounts: Dictionary) -> String:
	var parts: PackedStringArray = PackedStringArray()
	for resource_id: Variant in amounts.keys():
		parts.append("%d %s" % [int(amounts[resource_id]), resource_manager.get_display_name(String(resource_id)).to_lower()])
	return "" if parts.is_empty() else " Refunded: %s." % ", ".join(parts)


## A refused command always says why: the system's own reason, or a plain default, never a silent nothing.
func _reason_or_default(result: Dictionary) -> String:
	var reason: String = String(result.get("reason", ""))
	return reason if reason != "" else Tx.t("That cannot be done right now.")


func _on_upgrade_defense(definition_id: String) -> void:
	var result: Dictionary = defense_system.upgrade(definition_id)
	if bool(result.get("ok", false)):
		var name_text: String = Tx.building(definition_id, building_manager.get_definition(definition_id).display_name)
		EventBus.notify(
			Tx.t("All %s upgraded to level %d.") % [name_text, defense_system.level_of(definition_id)],
			GameEnums.NotificationKind.SUCCESS
		)
	else:
		EventBus.notify(_reason_or_default(result), GameEnums.NotificationKind.WARNING)
	hud.refresh()


func _on_convert_gate(wall_id: int, include_neighbour: bool) -> void:
	var result: Dictionary = defense_system.convert_to_gates(wall_id, include_neighbour)
	if bool(result.get("ok", false)):
		selection_controller.deselect_building()
		EventBus.notify("Wall converted into a four-tile gate.", GameEnums.NotificationKind.SUCCESS)
	else:
		EventBus.notify(_reason_or_default(result), GameEnums.NotificationKind.WARNING)
	hud.refresh()


## "Mark for hunting": the nearest working hunting lodge is pointed at the chosen animal.
func _on_hunt_animal(animal_id: Variant) -> void:
	var wildlife: WildlifeSystem = world_manager.wildlife
	var index: int = wildlife._index_of(int(animal_id))
	if index < 0:
		return
	var target: Vector2 = wildlife.animals[index]["pos"]
	var best_id: int = -1
	var best_distance: float = INF
	for instance: BuildingInstance in building_manager.get_all():
		if instance.definition_id != "hunting_lodge" or not instance.is_complete():
			continue
		var distance: float = Vector2(instance.origin).distance_to(target)
		if distance < best_distance:
			best_distance = distance
			best_id = instance.id
	if best_id >= 0 and wildlife.mark_for_hunt(best_id, int(animal_id)):
		EventBus.notify(Tx.t("A hunting lodge will take this animal."), GameEnums.NotificationKind.INFO)
	else:
		EventBus.notify(Tx.t("No hunting lodge can take this animal now."), GameEnums.NotificationKind.WARNING)


func _on_repair(building_id: int) -> void:
	var result: Dictionary = defense_system.repair(building_id)
	if bool(result.get("ok", false)):
		EventBus.notify("Repairs finished.", GameEnums.NotificationKind.SUCCESS)
	else:
		EventBus.notify(_reason_or_default(result), GameEnums.NotificationKind.WARNING)
	hud.refresh()


## Queues a villager at the keep; the person appears when training ends.
func _on_train_villager() -> bool:
	var keep: BuildingInstance = null
	for instance: BuildingInstance in building_manager.get_all():
		if instance.definition_id == "keep":
			keep = instance
			break
	if keep == null:
		EventBus.notify(Tx.t("A keep is needed to train villagers."), GameEnums.NotificationKind.WARNING)
		return false
	var check: Dictionary = growth_system.can_train()
	if not bool(check.get("ok", false)):
		EventBus.notify(String(check.get("reason", "")), GameEnums.NotificationKind.WARNING)
		return false
	var pending: int = training_queue.queued_at(keep.id)
	if resource_manager.get_ration_total() < growth_system.train_food_cost * (pending + 1):
		EventBus.notify(Tx.t("Training a villager costs %d food.") % growth_system.train_food_cost, GameEnums.NotificationKind.WARNING)
		return false
	if growth_system.get_free_housing() <= pending:
		EventBus.notify(Tx.t("No free housing. Build more houses."), GameEnums.NotificationKind.WARNING)
		return false
	if not training_queue.enqueue("villager", keep.id):
		EventBus.notify(Tx.t("The training queue is full."), GameEnums.NotificationKind.WARNING)
		return false
	hud.refresh()
	return true


func _on_train_villagers(count: int) -> void:
	for _i: int in range(count):
		if not _on_train_villager():
			break


func _on_train_soldier(building_id: int, archer: bool) -> void:
	var home: BuildingInstance = building_manager.get_instance(building_id)
	var kind: String = "archer" if archer else "spearman"
	if home != null and (MilitarySystem.trains_horsemen(home.definition_id) or MilitarySystem.trains_siege(home.definition_id)):
		kind = String(MilitarySystem.TRAINERS[home.definition_id])
	_on_train_unit(building_id, kind)


func _on_train_unit(building_id: int, kind: String) -> void:
	var barracks: BuildingInstance = building_manager.get_instance(building_id)
	if barracks == null or not MilitarySystem.TRAINERS.has(barracks.definition_id) or not barracks.is_complete():
		EventBus.notify(Tx.t("A finished barracks, archery range or stable is needed to train soldiers."), GameEnums.NotificationKind.WARNING)
		return
	if not MilitarySystem.can_train(barracks.definition_id, kind):
		EventBus.notify(Tx.t("Archers are trained at the archery range, spearmen at the barracks, horsemen at the stable, siege engines at the workshop."), GameEnums.NotificationKind.WARNING)
		return
	var needs: String = military_system.requirement_reason(kind)
	if needs != "":
		EventBus.notify(needs, GameEnums.NotificationKind.WARNING)
		return
	var pending: int = training_queue.queued_at(building_id)
	if population_manager.get_population_count() + pending >= building_manager.get_total_housing_capacity():
		EventBus.notify(Tx.t("No free housing. Build more houses."), GameEnums.NotificationKind.WARNING)
		return
	if military_system.get_soldier_ids().size() + pending >= military_system.get_soldier_capacity():
		EventBus.notify(Tx.t("Barracks are full. Build another barracks."), GameEnums.NotificationKind.WARNING)
		return
	var unit_cost: int = MilitarySystem.cost_of(kind)
	var scaled: Dictionary = {}
	for resource_id: Variant in MilitarySystem.costs_of(kind).keys():
		scaled[resource_id] = int(MilitarySystem.costs_of(kind)[resource_id]) * (pending + 1)
	if not resource_manager.can_afford(scaled):
		EventBus.notify(Tx.t("Training costs %d wood.") % unit_cost if scaled.size() == 1 else Tx.t("Not enough resources to train this unit."), GameEnums.NotificationKind.WARNING)
		return
	if not training_queue.enqueue(kind, building_id):
		EventBus.notify(Tx.t("The training queue is full."), GameEnums.NotificationKind.WARNING)
		return
	hud.refresh()


func _on_cancel_training(building_id: int, index: int) -> void:
	if training_queue.cancel_job(building_id, index):
		EventBus.notify(Tx.t("Training cancelled."), GameEnums.NotificationKind.INFO)
		hud.refresh()


## Called when a job's timer ends: creates the person (costs are taken now).
func _finish_training(job: Dictionary) -> Dictionary:
	var building_id: int = int(job["building"])
	if String(job["kind"]) == "villager":
		var result: Dictionary = growth_system.train_villager()
		if bool(result.get("ok", false)):
			var newest: int = int(result.get("id", -1))
			if newest > 0:
				military_system.send_to_rally(building_id, newest)
		return result
	return military_system.train_unit(building_id, String(job["kind"]))


func _on_training_done(job: Dictionary, result: Dictionary) -> void:
	if bool(result.get("ok", false)):
		EventBus.notify(Tx.t("Villager trained.") if String(job["kind"]) == "villager" else "Soldier trained.", GameEnums.NotificationKind.SUCCESS)
	else:
		EventBus.notify(String(result.get("reason", Tx.t("Training failed."))), GameEnums.NotificationKind.WARNING)
	hud.refresh()


## Text for a building card: what is in training and for how long.
func training_text(building_id: int) -> String:
	var count: int = training_queue.queued_at(building_id)
	if count <= 0:
		return ""
	return "In training: %d (next in %d s)" % [count, int(ceil(training_queue.seconds_left(building_id)))]


func _on_rally_set(building_id: int, world_position: Vector2) -> void:
	if world_position.x < 0.0:
		military_system.clear_rally(building_id)
		EventBus.notify(Tx.t("Rally point removed."), GameEnums.NotificationKind.INFO)
		hud.refresh()
		return
	var source: BuildingInstance = building_manager.get_instance(building_id)
	var targets: Array[int] = [building_id]
	if (rally_all_of_type or Input.is_key_pressed(KEY_SHIFT)) and source != null:
		for other: BuildingInstance in building_manager.get_all():
			if other.id != building_id and other.definition_id == source.definition_id and military_system.can_rally(other.id):
				targets.append(other.id)
	for target: int in targets:
		military_system.set_rally(target, world_position)
	EventBus.notify(Tx.t("Rally point set%s.") % (Tx.t(" for %d buildings") % targets.size() if targets.size() > 1 else ""), GameEnums.NotificationKind.SUCCESS)
	hud.refresh()


## Jumps to the next free villager, cycling through all of them.
func _bookmarks_to_array() -> Array:
	var result: Array = []
	for point: Vector2 in camera_bookmarks:
		result.append([point.x, point.y] if point.is_finite() else [])
	return result


func _bookmarks_from_array(raw: Variant) -> void:
	camera_bookmarks = [Vector2.INF, Vector2.INF, Vector2.INF]
	if typeof(raw) != TYPE_ARRAY:
		return
	for i: int in range(mini((raw as Array).size(), camera_bookmarks.size())):
		var entry: Variant = (raw as Array)[i]
		if typeof(entry) == TYPE_ARRAY and (entry as Array).size() == 2:
			camera_bookmarks[i] = Vector2(float(entry[0]), float(entry[1]))


func _on_camera_bookmark(slot: int, save: bool) -> void:
	if slot < 0 or slot >= camera_bookmarks.size():
		return
	if save:
		camera_bookmarks[slot] = camera_controller.position
		EventBus.notify(Tx.t("View %d saved.") % (slot + 1), GameEnums.NotificationKind.INFO)
	elif camera_bookmarks[slot].is_finite():
		camera_controller.center_on(camera_bookmarks[slot])
	else:
		EventBus.notify(Tx.t("No view saved in slot %d (Shift+F%d saves one).") % [slot + 1, slot + 6], GameEnums.NotificationKind.INFO)


func _on_select_idle() -> int:
	var idle: Array[int] = population_manager.get_idle_ids()
	if idle.is_empty():
		EventBus.notify("No idle villagers.", GameEnums.NotificationKind.INFO)
		return -1
	var id: int = idle[_idle_cursor % idle.size()]
	_idle_cursor += 1
	selection_controller.select_villagers([id])
	var node: Villager = population_manager.get_villager_node(id)
	if node != null:
		camera_controller.center_on(node.global_position)
	return id


func _on_spawn_raiders() -> void:
	military_system.spawn_raid(3)


## Villagers spot enemies: announce the kind and compass direction, and remind
## the player of the bell.
func _on_enemies_spotted(kind: String, first_position: Vector2) -> void:
	var keep: Vector2i = config.get_vector2i("world.keep_origin", Vector2i(62, 62))
	var offset: Vector2 = first_position - grid.cell_to_world(keep)
	var names: Array[String] = ["east", "south-east", "south", "south-west", "west", "north-west", "north", "north-east"]
	var sector: int = int(round(offset.angle() / (PI / 4.0))) & 7
	var what: String = "Wolves" if kind == "wolves" else "Raiders"
	var text: String = "Enemy detected by villagers! %s approach from the %s." % [what, names[sector]]
	if garrison_system != null and not garrison_system.bell_active:
		text += " Press K to ring the bell."
	EventBus.notify(text, GameEnums.NotificationKind.WARNING)
	if alert_pause:
		SimulationManager.set_paused(true)
		EventBus.notify("Game paused. Press P to resume.", GameEnums.NotificationKind.INFO)


func _on_soldier_trained(_villager_id: int) -> void:
	hud.refresh()


func _on_enemy_killed(_enemy_id: int) -> void:
	if military_system.last_death_structure:
		return
	EventBus.notify("A raider has been defeated.", GameEnums.NotificationKind.SUCCESS)


func _on_villager_killed(villager_id: int) -> void:
	selection_controller.deselect_villager(villager_id)
	construction_manager.reconcile_assignments()
	if not military_system.last_kill_by_order:
		EventBus.notify("A villager has fallen.", GameEnums.NotificationKind.ERROR)
	hud.refresh()


## The player dismisses units (the Kill button): each dies at once, with the usual death and clean-up.
## Returns how many were removed; the player's own units only (ids that are not villagers are ignored).
func remove_units(ids: Array) -> int:
	var removed: int = 0
	for value: Variant in ids.duplicate():
		if military_system.remove_by_order(int(value)):
			removed += 1
	if removed > 0:
		EventBus.notify(Tx.t("%d unit(s) removed.") % removed, GameEnums.NotificationKind.INFO)
		hud.refresh()
	return removed


func _on_unassign_workers(building_id: int) -> void:
	var ids: Array[int] = selection_controller.get_selected_villager_ids()
	var removed: int = 0
	var targets: Array[int] = []
	for villager_id: int in ids:
		if workplace_system.get_assignment(villager_id) == building_id:
			targets.append(villager_id)
	if targets.is_empty():
		# Nobody selected is working here: release every worker of the building.
		for worker_id: Variant in workplace_system.get_workplace(building_id).get("workers", []):
			targets.append(int(worker_id))
	for villager_id: int in targets:
		if workplace_system.unassign(villager_id):
			removed += 1
	EventBus.notify(Tx.t("%d worker(s) unassigned.") % removed, GameEnums.NotificationKind.INFO)
	hud.refresh()


func _on_wall_toggled(enabled: bool) -> void:
	if enabled:
		_on_build_selected("wall")
		placement_manager.set_repeat_mode(true)
	else:
		placement_manager.set_repeat_mode(false)
		_on_cancel()
		hud.set_wall_toggle_state(false)


func _on_rotate_building() -> void:
	if selection_controller.tool == GameEnums.Tool.BANNER:
		banner_rotation = fposmod(banner_rotation + PI * 0.25, TAU)
		view3d.banner_preview_rotation = banner_rotation
		return
	placement_manager.rotate()


func _on_rotate_camera(direction: int) -> void:
	camera_controller.rotate_camera(direction)


func serialize() -> Dictionary:
	var population_state: Dictionary = population_manager.serialize()
	return {
		"map_seed": world_manager.seed_value,
		"civilization": player_civ,
		"civilization_chosen": player_civ_chosen,
		"next_id": id_generator.serialize(),
		"simulation": SimulationManager.serialize(),
		"calendar": calendar_manager.serialize(),
		"world": world_manager.serialize(),
		"resources": resource_manager.serialize(),
		"population": {"needs_cursor": int(population_state.get("needs_cursor", 0))},
		"villagers": population_state["villagers"],
		"buildings": building_manager.serialize(),
		"camera": camera_controller.serialize(),
		"workplaces": workplace_system.serialize(),
		"work_areas": work_area_system.serialize(),
		"daily_life": daily_life.serialize(),
		"banners": banner_system.serialize(),
		"military": military_system.serialize(),
		"garrison": garrison_system.serialize(),
		"posts": post_system.serialize(),
		"family": family_system.serialize(),
		"ships": ship_system.serialize(),
		"raids": raid_system.serialize(),
		"defense": defense_system.serialize(),
		"research": research_system.serialize(),
		"ages": age_system.serialize(),
		"hauling": hauling_system.serialize(),
		"popularity": popularity_system.serialize(),
		"fog": fog.serialize(),
		"events": {"random": random_events.serialize(), "festival": festival_system.serialize(), "achievements": achievements.serialize(), "tally": {"enemies": enemies_defeated, "lost": villagers_lost}, "toggles": {"alert_pause": alert_pause, "auto_repair": auto_repair, "soldier_target": soldier_target, "auto_bell": auto_bell, "player_color": player_color}, "bookmarks": _bookmarks_to_array(), "history": stats_history.serialize(), "rank": settlement_rank.serialize(), "rival": rival_lord.serialize(), "rivals": rival_council.serialize(), "training": training_queue.serialize(), "training_state": training_queue.serialize_state(), "campaign_active": campaign.active, "peaceful": peaceful, "mode": mode_system.serialize(), "decisions": decisions.serialize()},
		"weather": weather_system.serialize(),
		"settings":
		{
			"edge_scroll_enabled": camera_controller.edge_scroll_enabled,
			"days_per_season": config.get_int("calendar.days_per_season", 30),
			"seconds_per_day": config.get_float("calendar.seconds_per_day", 24.0),
			"fixed_step": config.get_float("simulation.fixed_step", 0.1),
		},
	}


func restore_state(state: Dictionary) -> bool:
	load_timings.clear()
	_stage_text = ""
	_report_progress(0.08, Tx.t("Checking the saved game…"))
	var validation: Dictionary = SaveValidator.validate(state)
	if not bool(validation.get("ok", false)):
		push_warning(
			"GameSession: rejected invalid save: " + String(validation.get("error", "unknown"))
		)
		return false
	var saved_size: Variant = (state["world"] as Dictionary).get("size", null) if typeof(state.get("world", null)) == TYPE_DICTIONARY else null
	if typeof(saved_size) == TYPE_ARRAY and (saved_size as Array).size() == 2 and (int(saved_size[0]) != grid.size.x or int(saved_size[1]) != grid.size.y):
		EventBus.notify(Tx.t("This save is a %d x %d map but the game is set to %d x %d. Change the map size in the new-game menu and restart the game to open it.") % [int(saved_size[0]), int(saved_size[1]), grid.size.x, grid.size.y], GameEnums.NotificationKind.ERROR)
		return false
	# Older saves have no civilization: they were built with the first one, and keep that look.
	set_player_civ(String(state.get("civilization", Civilizations.DEFAULT_ID)), bool(state.get("civilization_chosen", false)))
	_report_progress(0.14, Tx.t("Clearing the previous settlement…"))
	placement_manager.cancel()
	selection_controller.clear_selection()
	population_manager.clear()
	military_system.clear()
	garrison_system.reset()
	post_system.reset()
	family_system.reset()
	ship_system.reset()
	hauling_system.clear()
	building_manager.clear()
	construction_manager.reset()
	id_generator.restore(maxi(1, int(state.get("next_id", 1))))
	_report_progress(0.22, Tx.t("Generating terrain…"))
	if not world_manager.restore(state["world"]):
		return false
	_report_progress(0.38, Tx.t("Restoring resources and calendar…"))
	if not resource_manager.restore(state["resources"]):
		return false
	if not SimulationManager.restore(state["simulation"]):
		return false
	if not calendar_manager.restore(state["calendar"]):
		return false
	_report_progress(0.46, Tx.t("Restoring buildings…"))
	if not building_manager.restore(state["buildings"]):
		return false
	_report_progress(0.58, Tx.t("Restoring villagers…"))
	var population_state: Dictionary = {
		"villagers": state["villagers"],
		"needs_cursor": int((state.get("population", {}) as Dictionary).get("needs_cursor", 0)),
	}
	if not population_manager.restore(population_state):
		return false
	construction_manager.reconcile_assignments()
	_report_progress(0.66, Tx.t("Restoring work, farms and daily life…"))
	var workplace_state: Variant = state.get("workplaces", {})
	if typeof(workplace_state) == TYPE_DICTIONARY:
		workplace_system.restore(workplace_state)
	else:
		workplace_system.reset_state()
	var area_state: Variant = state.get("work_areas", {})
	if typeof(area_state) == TYPE_DICTIONARY:
		work_area_system.restore(area_state)
	else:
		work_area_system.reset()
	var life_state: Variant = state.get("daily_life", {})
	if typeof(life_state) == TYPE_DICTIONARY:
		daily_life.restore(life_state)
	else:
		daily_life.restore({})
	var banner_state: Variant = state.get("banners", {})
	if typeof(banner_state) == TYPE_DICTIONARY:
		banner_system.restore(banner_state)
	else:
		banner_system.reset()
	_report_progress(0.74, Tx.t("Restoring soldiers, ships and defences…"))
	var military_state: Variant = state.get("military", {})
	if typeof(military_state) == TYPE_DICTIONARY:
		military_system.restore(military_state)
	var garrison_state: Variant = state.get("garrison", {})
	if typeof(garrison_state) == TYPE_DICTIONARY:
		garrison_system.restore(garrison_state)
	var posts_state: Variant = state.get("posts", {})
	if typeof(posts_state) == TYPE_DICTIONARY:
		post_system.restore(posts_state)
	else:
		post_system.reset()
	var ships_state: Variant = state.get("ships", {})
	if typeof(ships_state) == TYPE_DICTIONARY:
		ship_system.restore(ships_state)
	var family_state: Variant = state.get("family", {})
	if typeof(family_state) == TYPE_DICTIONARY:
		family_system.restore(family_state)
	var research_state: Variant = state.get("research", {})
	if typeof(research_state) == TYPE_DICTIONARY:
		research_system.restore(research_state)
	else:
		research_system.reset()
	var age_state: Variant = state.get("ages", {})
	if typeof(age_state) == TYPE_DICTIONARY:
		age_system.restore(age_state)
		if view3d != null:
			view3d.age_light_index = clampi(age_system.current(), 0, World3DView.AGE_LIGHT.size() - 1)
	else:
		age_system.reset()
	_age_hint_shown = -1
	building_manager.health_bonus = research_system.bonus("defense_health")
	_apply_research_extras()
	var defense_state: Variant = state.get("defense", {})
	if typeof(defense_state) == TYPE_DICTIONARY:
		defense_system.restore(defense_state)
	else:
		defense_system.reset()
	building_manager.clamp_all_health()
	ending_system.reset()
	_report_progress(0.84, Tx.t("Restoring raids and rival civilizations…"))
	var raid_state: Variant = state.get("raids", {})
	if typeof(raid_state) == TYPE_DICTIONARY:
		raid_system.restore(raid_state)
	else:
		raid_system.reset()
	var weather_state: Variant = state.get("weather", {})
	weather_system.reset(world_manager.seed_value)
	if typeof(weather_state) == TYPE_DICTIONARY:
		weather_system.restore(weather_state)
	var popularity_state: Variant = state.get("popularity", {})
	if typeof(popularity_state) == TYPE_DICTIONARY:
		popularity_system.restore(popularity_state)
	rival_council.reset()
	training_queue.reset()
	campaign.active = -1
	peaceful = false
	ending_system.rival_mode = false
	raid_system.enabled = config.get_bool("raids.enabled", true)
	var events_state: Variant = state.get("events", {})
	if typeof(events_state) == TYPE_DICTIONARY:
		random_events.restore(events_state.get("random", {}))
		festival_system.restore(events_state.get("festival", {}))
		achievements.restore(events_state.get("achievements", {}))
		var toggles: Variant = events_state.get("toggles", {})
		if typeof(toggles) == TYPE_DICTIONARY:
			alert_pause = bool((toggles as Dictionary).get("alert_pause", false))
			auto_repair = bool((toggles as Dictionary).get("auto_repair", false))
			auto_bell = bool((toggles as Dictionary).get("auto_bell", false))
			player_color = int((toggles as Dictionary).get("player_color", 0))
			soldier_target = clampi(int((toggles as Dictionary).get("soldier_target", 0)), 0, 60)
		_bookmarks_from_array(events_state.get("bookmarks", []))
		campaign.active = int(events_state.get("campaign_active", -1))
		peaceful = bool(events_state.get("peaceful", false))
		if peaceful:
			raid_system.enabled = false
		training_queue.restore(events_state.get("training", []))
		training_queue.restore_state(events_state.get("training_state", {}))
		var council_state: Variant = events_state.get("rivals", null)
		var rival_state: Variant = events_state.get("rival", {})
		if typeof(council_state) == TYPE_DICTIONARY:
			rival_council.restore(council_state)
			raid_system.enabled = not rival_council.any_active() and config.get_bool("raids.enabled", true)
		elif typeof(rival_state) == TYPE_DICTIONARY:
			rival_lord.restore(rival_state)
			raid_system.enabled = not rival_lord.active and config.get_bool("raids.enabled", true)
		if campaign.active >= 0:
			ending_system.rival_mode = true
		if typeof(events_state.get("decisions", null)) == TYPE_DICTIONARY:
			decisions.restore(events_state["decisions"] as Dictionary)
		if typeof(events_state.get("mode", null)) == TYPE_DICTIONARY:
			mode_system.restore(events_state["mode"] as Dictionary)
		else:
			mode_system.reset()
		stats_history.restore(events_state.get("history", []))
		settlement_rank.restore(events_state.get("rank", {}))
		var tally: Variant = events_state.get("tally", {})
		if typeof(tally) == TYPE_DICTIONARY:
			enemies_defeated = int((tally as Dictionary).get("enemies", 0))
			villagers_lost = int((tally as Dictionary).get("lost", 0))
	_report_progress(0.92, Tx.t("Preparing the world…"))
	var hauling_state: Variant = state.get("hauling", {})
	if typeof(hauling_state) == TYPE_DICTIONARY:
		hauling_system.restore(hauling_state)
	if not camera_controller.restore(state["camera"]):
		return false
	var fog_state: Variant = state.get("fog", null)
	if typeof(fog_state) == TYPE_DICTIONARY:
		fog.restore(fog_state)
	else:
		fog.reset()
		fog.reveal_everything()
	fog.update(_fog_sources())
	population_manager.set_camera_rotation(camera_controller.rotation)
	military_system.set_camera_rotation(camera_controller.rotation)
	_refresh_world_tint()
	hud.minimap.set_season_tint(season_manager.get_tint())
	var settings: Dictionary = state["settings"]
	camera_controller.edge_scroll_enabled = bool(settings.get("edge_scroll_enabled", true))
	selection_controller.clear_selection()
	hud.set_active_building("")
	hud.refresh()
	finish_load_timings()
	return true


func get_debug_snapshot() -> Dictionary:
	return {
		"housing": housing_system.get_snapshot(),
		"world": world_manager.get_snapshot(),
		"inventory": resource_manager.get_snapshot(),
		"villagers": population_manager.serialize()["villagers"],
		"buildings": building_manager.serialize(),
		"calendar": calendar_manager.serialize(),
		"camera": camera_controller.get_state(),
		"workplaces": workplace_system.serialize(),
		"selection":
		{
			"villagers": selection_controller.get_selected_villager_ids(),
			"building": selection_controller.get_selected_building_id(),
		},
	}
