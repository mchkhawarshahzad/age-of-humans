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
	a.check(repository.has_key("hud.tool.select"), "tool strings are present")
	a.check(not repository.has_key("missing.key"), "missing keys are reported as absent")

	var missing_locale := LocalizationRepository.new()
	a.check(missing_locale.setup("zz", "en"), "unknown locale falls back to English")
	a.equal(missing_locale.translate("hud.top.wood"), "Wood", "fallback catalog supplies strings")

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
