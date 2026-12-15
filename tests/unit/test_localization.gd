class_name TestLocalization
extends RefCounted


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
		session.hud.top_labels["population"].text.begins_with("Population"),
		"HUD uses localized population label"
	)
	a.check(
		session.hud.tool_buttons[GameEnums.Tool.SELECT].text.begins_with("Select"),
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
			session.hud.top_labels[key].text.begins_with("Localized " + key),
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
