class_name TestLoading
extends RefCounted

## The loading screen's progress must come from the real restore stages, never a timer.


func run(a: TestAssertions, session: GameSession) -> void:
	a.section("Loading reports real, ordered progress")
	session.hud.localization.set_locale("en")
	session.start_new_game(777)
	var state: Dictionary = SaveSerializer.pack(session.serialize())
	var seen: Array = []
	session.load_progress = func(amount: float, text: String) -> void: seen.append([amount, text])
	session.load_timings.clear()
	a.check(session.restore_state(state), "a serialized game restores")
	session.load_progress = Callable()
	a.check(seen.size() >= 8, "the restore reports at least eight stages (got %d)" % seen.size())
	var ordered: bool = true
	for i: int in range(1, seen.size()):
		if float(seen[i][0]) < float(seen[i - 1][0]):
			ordered = false
	a.check(ordered, "progress never moves backwards")
	var texts: Array = seen.map(func(row: Array) -> String: return String(row[1]))
	for stage: String in ["Generating terrain…", "Restoring buildings…", "Restoring villagers…", "Restoring raids and rival civilizations…", "Preparing the world…"]:
		a.check(texts.has(Tx.t(stage)), "stage reported: %s" % stage)
	a.check(float(seen[seen.size() - 1][0]) >= 0.9, "the last stage is near the end of the bar")
	a.check(session.load_timings.size() >= 8, "each stage's real duration is recorded")

	a.section("Loading screen widget")
	var screen := LoadingScreen.new()
	session.add_child(screen)
	screen.set_progress(0.42, "Restoring buildings…")
	a.equal(screen.percent_label.text, "42%", "the percentage follows the progress")
	a.equal(screen.status.text, "Restoring buildings…", "the current stage is shown")
	a.check(is_equal_approx(screen.bar.value, 0.42), "the bar follows the progress")
	screen.set_progress(5.0, "")
	a.check(is_equal_approx(screen.bar.value, 1.0), "progress is clamped to 100 %")
	screen.queue_free()


	a.section("Save and reload keeps every section identical")
	var before: Dictionary = session.serialize()
	a.check(session.restore_state(SaveSerializer.pack(before)), "restore succeeds")
	var after: Dictionary = session.serialize()
	var changed: Array = []
	for key: Variant in before.keys():
		if JSON.stringify(before[key]) != JSON.stringify(after.get(key)):
			changed.append(key)
	a.equal(changed, [], "no section changed over a save/reload round trip")
