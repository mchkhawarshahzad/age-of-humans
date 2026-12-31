class_name TestLocalization
extends RefCounted

const PreferencesStore = preload("res://scripts/core/PreferencesRepository.gd")


func run(a: TestAssertions, session: GameSession) -> void:
	a.section("Localization scaffolding")
	var repository := LocalizationRepository.new()
	a.check(repository.setup("en", "en"), "English string catalog loads")
	a.equal(repository.get_locale(), "en", "repository reports active locale")
	a.equal(repository.translate("hud.top.population"), "Population", "known key translates")
	a.equal(
		repository.translate("missing.key", "Fallback"),
		"Fallback",
		"unknown key uses explicit fallback"
	)
	a.equal(
		repository.translate("missing.key"),
		"missing.key",
		"unknown key without fallback returns key"
	)
	a.equal(
		repository.translate_count("hud.selection.group", 0),
		"0 villagers selected",
		"zero uses other form"
	)
	a.equal(
		repository.translate_count("hud.selection.group", 1),
		"1 villager selected",
		"one uses singular form"
	)
	a.equal(
		repository.translate_count("hud.selection.group", 2),
		"2 villagers selected",
		"plural form interpolates count"
	)
	a.equal(
		repository.translate_count("missing.count", 3, "{count} things"),
		"3 things",
		"plural explicit fallback interpolates count"
	)
	a.check(repository.has_key("hud.tool.select"), "tool strings are present")
	a.check(not repository.has_key("missing.key"), "missing keys are reported as absent")
	a.check(repository.set_locale("es"), "Spanish catalog can be loaded transactionally")
	a.equal(
		repository.translate("hud.top.wood"),
		"Madera",
		"Spanish catalog provides translated strings"
	)
	repository.strings.erase("hud.top.wood")
	a.equal(
		repository.translate("hud.top.wood"), "Wood", "missing Spanish key falls back to English"
	)
	a.check(not repository.set_locale("missing-locale"), "missing catalog is rejected")
	a.equal(repository.get_locale(), "es", "failed catalog switch preserves active locale")

	var missing_locale := LocalizationRepository.new()
	a.check(missing_locale.setup("zz", "en"), "unknown locale falls back to English")
	a.equal(missing_locale.translate("hud.top.wood"), "Wood", "fallback catalog supplies strings")
	a.equal(
		missing_locale.translate_count("hud.selection.group", 1),
		"1 villager selected",
		"plural form uses fallback locale"
	)

	a.check(session.hud.localization != null, "HUD owns a localization repository")
	a.equal(
		session.hud.localization.translate("hud.top.population"),
		"Population",
		"HUD repository is initialized"
	)
	session.hud._update_top_bar()
	a.check(
		session.hud.top_labels["population"].tooltip_text.begins_with("Population"),
		"HUD uses localized population label"
	)
	a.check(
		session.hud.command_buttons["stop"].tooltip_text.begins_with("Stop"),
		"HUD uses localized tool label"
	)

	var original_strings: Dictionary = session.hud.localization.strings.duplicate(true)
	var original_simulation: Dictionary = SimulationManager.serialize()
	for key: String in ["wood", "stone", "food", "iron", "gold"]:
		session.hud.localization.strings["hud.top." + key] = "Localized " + key
	session.hud.localization.strings["hud.speed.label_paused"] = "Stopped"
	session.hud.localization.strings["hud.speed.label_normal"] = "One"
	session.hud.localization.strings["hud.speed.label_fast"] = "Two"
	session.hud.localization.strings["hud.speed.label_very_fast"] = "Four"
	session.hud.localization.strings["hud.speed.label_custom"] = "rate {speed}"
	session.hud._update_top_bar()
	for key: String in ["wood", "stone", "food", "iron", "gold"]:
		a.check(
			session.hud.top_labels[key].tooltip_text.begins_with("Localized " + key),
			"%s counter uses active catalog on refresh" % key
		)
	SimulationManager.set_paused(true)
	a.check(
		session.hud.top_labels["speed"].text.ends_with("Stopped"), "paused speed label is localized"
	)
	for item: Array in [[1.0, "One"], [2.0, "Two"], [4.0, "Four"], [1.5, "rate 1.5"]]:
		SimulationManager.set_speed(float(item[0]))
		a.check(
			session.hud.top_labels["speed"].text.ends_with(String(item[1])),
			"speed label uses catalog for %s" % str(item[0])
		)
	SimulationManager.restore(original_simulation)
	session.hud.localization.strings["hud.selection.group.other"] = "Group={count}"
	session.hud.localization.strings["hud.selection.activity"] = "Idle={idle}; busy={active}"
	session.hud.localization.strings["hud.selection.group_health"] = "H={health}; M={morale}"
	var ids: Array = session.population_manager.villagers.keys()
	if ids.size() >= 2:
		session.hud._on_selection_changed([ids[0], ids[1]], -1)
		a.equal(session.hud.left_labels["name"].text, "Group=2", "group count uses active catalog")
		a.check(
			session.hud.left_labels["profession"].text.begins_with("Idle="),
			"activity uses catalog placeholders"
		)
		a.check(
			session.hud.left_labels["health"].text.begins_with("H="),
			"group health uses catalog placeholders"
		)
	session.hud.localization.strings = original_strings
	session.hud._update_top_bar()
	session.hud._on_selection_changed([], -1)

	a.section("In-session language switching")
	var hud: HUD = session.hud
	a.check(hud.locale_selector != null, "language selector exists")
	if hud.locale_selector == null:
		return
	a.equal(hud.locale_selector.item_count, 2, "English and Spanish are available")
	var state_before: Dictionary = SaveSerializer.pack(session.serialize())
	state_before.erase("saved_at")
	var connection_count: int = EventBus.selection_changed.get_connections().size()
	var member_ids: Array = session.population_manager.villagers.keys()
	hud._on_selection_changed([member_ids[0], member_ids[1]], -1)
	var old_history_visibility: bool = hud.notification_history_visible
	if not old_history_visibility:
		hud._on_toggle_notification_history()
	hud.locale_selector.select(1)
	hud.locale_selector.item_selected.emit(1)
	a.equal(hud.localization.get_locale(), "es", "selector switches active language")
	var reloaded_preferences = PreferencesStore.new()
	reloaded_preferences.setup(GameSettings.preferences.path)
	a.equal(
		reloaded_preferences.get_locale("en"), "es", "selector persists language outside the save"
	)
	# Re-read from disk and construct a new HUD to exercise startup, not just the live selector.
	GameSettings.preferences.setup(GameSettings.preferences.path)
	var fresh_hud := HUD.new()
	fresh_hud.setup(
		session.resource_manager,
		session.population_manager,
		session.building_manager,
		session.calendar_manager,
		session.world_manager,
		session.grid,
		session.camera_controller,
		session.placement_manager
	)
	session.add_child(fresh_hud)
	a.equal(fresh_hud.localization.get_locale(), "es", "fresh HUD restores saved language")
	a.equal(fresh_hud.locale_selector.selected, 1, "fresh HUD selector reflects saved language")
	a.check(
		fresh_hud.build_buttons["house"].tooltip_text.contains("Casa pequeña"),
		"fresh HUD starts translated"
	)
	fresh_hud.free()
	a.check(session.placement_manager.begin("house"), "house placement starts")
	hud._update_placement_status()
	a.check(
		hud.placement_status_label.text.contains("Casa pequeña"),
		"placement localizes building name"
	)
	a.check(
		hud.placement_status_label.text.contains("Mueve el cursor"),
		"placement localizes pending status"
	)
	session.placement_manager.cancel()
	hud._update_placement_status()
	a.check(
		hud.placement_status_label.text.begins_with("Elige"),
		"inactive placement instructions are localized"
	)
	a.check(
		hud.command_buttons["stop"].tooltip_text.begins_with("Detener"),
		"tool button updates without rebuilding"
	)
	a.check(hud.top_labels["wood"].tooltip_text.begins_with("Madera"), "live resource counter updates")
	a.check(
		hud.build_buttons["house"].tooltip_text.contains("Casa pequeña"),
		"build menu localizes building name"
	)
	a.check(
		hud.build_buttons["house"].tooltip_text.contains("Madera"), "build menu localizes resource costs"
	)
	a.check(hud.top_labels["calendar"].text.contains("Año"), "calendar date updates")
	a.check(
		hud.left_labels["name"].text.contains("aldeanos seleccionados"), "selected group updates"
	)
	a.equal(hud._selected_villagers.size(), 2, "switching preserves current selection")
	a.check(hud.notification_history_visible, "language switch preserves open notification history")
	a.check(
		hud.notification_toggle_button.text.begins_with("Registro de avisos"),
		"open notification toggle is localized"
	)
	a.check(hud.workplace_info_label.text.begins_with("Sin lugar"), "empty workplace panel updates")
	var selected_node: Button = hud.command_buttons["stop"] as Button
	a.check(not hud.set_locale("unsupported"), "unsupported locale is rejected")
	a.equal(hud.localization.get_locale(), "es", "rejected switch leaves active locale intact")
	a.check(
		hud.command_buttons["stop"] == selected_node,
		"switching retains the same controls"
	)
	a.equal(
		EventBus.selection_changed.get_connections().size(),
		connection_count,
		"switching does not duplicate event connections"
	)
	var state_after: Dictionary = SaveSerializer.pack(session.serialize())
	state_after.erase("saved_at")
	a.equal(
		state_after,
		state_before,
		"language changes do not alter saved simulation state"
	)
	var keep_id: int = -1
	for building: BuildingInstance in session.building_manager.get_all():
		if building.definition_id == "keep":
			keep_id = building.id
			break
	hud._on_selection_changed([], keep_id)
	a.check(
		hud.building_card_title.text.contains("Torre del homenaje"),
		"building panel localizes building name"
	)
	a.check(hud.building_info_label.text.contains("Completado"), "building panel localizes state")
	hud._on_selection_changed([member_ids[0]], -1)
	a.check(
		hud.left_labels["profession"].text.contains("Aldeano"), "villager profession is localized"
	)
	a.check(hud.left_labels["task"].text.contains("Inactivo"), "villager task is localized")
	a.check(hud.left_labels["movement"].text.contains("Inactivo"), "villager movement is localized")
	a.check(
		hud.left_labels["health"].text.begins_with("Salud:"),
		"single-villager panel uses selected language"
	)
	hud.locale_selector.select(0)
	hud.locale_selector.item_selected.emit(0)
	a.equal(hud.localization.get_locale(), "en", "switching back to English succeeds")
	reloaded_preferences.setup(GameSettings.preferences.path)
	a.equal(reloaded_preferences.get_locale("es"), "en", "switching back persists English")
	a.check(
		hud.command_buttons["stop"].tooltip_text.begins_with("Stop"),
		"static tool text switches back"
	)
	a.check(
		hud.left_labels["health"].text.begins_with("Health:"), "single-villager panel switches back"
	)
	if not old_history_visibility:
		hud._on_toggle_notification_history()
	hud._on_selection_changed([], -1)
