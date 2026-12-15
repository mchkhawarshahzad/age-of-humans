extends RefCounted

const PreferencesStore = preload("res://scripts/core/PreferencesRepository.gd")


func run(a: TestAssertions) -> void:
	a.section("Isolated language preferences")
	var path: String = (
		"user://test_preferences/prefs-%d-%d.json" % [OS.get_process_id(), Time.get_ticks_usec()]
	)
	var prefs = PreferencesStore.new()
	prefs.setup(path)
	a.equal(prefs.get_locale("en"), "en", "missing preferences use configured default")
	a.check(prefs.set_locale("es"), "supported locale can be saved")
	var restored = PreferencesStore.new()
	restored.setup(path)
	a.equal(restored.get_locale("en"), "es", "locale survives a fresh repository")
	a.check(not restored.set_locale("zz"), "unsupported locale is rejected")
	a.equal(restored.get_locale("en"), "es", "rejected locale does not modify preference")
	var file: FileAccess = FileAccess.open(path, FileAccess.WRITE)
	file.store_string("{broken json")
	file.close()
	restored.setup(path)
	a.equal(restored.get_locale("en"), "en", "malformed file falls back without crashing")
	file = FileAccess.open(path, FileAccess.WRITE)
	file.store_string('{"locale":"zz", "other":123}')
	file.close()
	restored.setup(path)
	a.equal(restored.get_locale("en"), "en", "unsupported stored locale falls back")
	a.check(restored.set_locale("en"), "valid choice replaces unsupported locale")
	var parsed: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(path))
	a.equal(int(parsed.get("other", -1)), 123, "unknown preference fields are preserved")
	var bad = PreferencesStore.new()
	bad.setup(path + "/impossible.json")
	a.check(not bad.set_locale("es"), "unwritable preference path fails safely")
	a.equal(bad.get_locale("en"), "en", "failed write leaves in-memory preference unchanged")
	DirAccess.remove_absolute(path)
