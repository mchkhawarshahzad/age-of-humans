class_name TestObjectives
extends RefCounted


func run(a: TestAssertions, session: GameSession) -> void:
	a.section("Objectives")
	var hud: HUD = session.hud
	a.check(hud.objectives_panel != null, "HUD has an objectives panel")
	var manager: ObjectiveManager = hud.objective_manager
	var snapshot: Array[Dictionary] = manager.get_snapshot()
	a.equal(snapshot.size(), ObjectiveManager.default_objectives().size(), "all objectives listed")

	var keep_entry: Dictionary = {}
	for entry: Dictionary in snapshot:
		if String(entry["id"]) == "build_keep":
			keep_entry = entry
	a.check(bool(keep_entry.get("complete", false)), "completed starting keep satisfies its objective")

	var houses: Dictionary = {}
	for objective: Dictionary in manager.objectives:
		if String(objective["id"]) == "build_houses":
			houses = objective
	var completed_houses: int = 0
	for instance: BuildingInstance in session.building_manager.get_all():
		if instance.definition_id == "house" and instance.is_complete():
			completed_houses += 1
	a.equal(manager.get_progress(houses), completed_houses, "house progress counts completed houses")

	var food_objective: Dictionary = {
		"id": "t", "kind": ObjectiveManager.Kind.RESOURCE_AMOUNT, "target_id": "food", "target": 1
	}
	a.check(manager.is_complete(food_objective) == (session.resource_manager.get_quantity("food") >= 1), "resource objective tracks inventory")

	hud._update_objectives()
	a.check(hud.objectives_panel.rows.has("build_keep"), "panel renders a row per objective")
	a.check(
		String(hud.objectives_panel.rows["build_keep"].text).begins_with("[x]"),
		"completed objective is checked"
	)
	a.check(
		not hud.objectives_panel.get_global_rect().intersects(hud.right_panel.get_global_rect()),
		"objectives panel does not overlap the construction panel"
	)
