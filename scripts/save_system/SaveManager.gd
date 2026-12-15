extends Node

## Autoload: versioned, atomic JSON persistence.
## A valid existing save is only replaced after a temporary file has been
## written and re-validated; a backup is retained if the swap fails.

const DEFAULT_PATH: String = "user://saves/prototype_01.json"


func get_save_path() -> String:
	return GameSettings.get_string("save.path", DEFAULT_PATH)


func save_state(session_state: Dictionary) -> Dictionary:
	var packed: Dictionary = SaveSerializer.pack(session_state)
	var validation: Dictionary = SaveValidator.validate(packed)
	if not bool(validation.get("ok", false)):
		return _fail(
			"Refusing to save invalid state: " + String(validation.get("error", "unknown"))
		)

	var path: String = get_save_path()
	var tmp_suffix: String = GameSettings.get_string("save.temporary_suffix", ".tmp")
	var backup_suffix: String = GameSettings.get_string("save.backup_suffix", ".bak")
	var tmp_path: String = path + tmp_suffix
	var backup_path: String = path + backup_suffix

	var make_dir_error: Error = DirAccess.make_dir_recursive_absolute(path.get_base_dir())
	if make_dir_error != OK and make_dir_error != ERR_ALREADY_EXISTS:
		return _fail("Cannot create save directory: " + str(make_dir_error))

	var json_text: String = JSON.stringify(packed, "\t")
	if json_text.is_empty():
		return _fail("Save serialization produced no data.")

	var file: FileAccess = FileAccess.open(tmp_path, FileAccess.WRITE)
	if file == null:
		return _fail("Cannot open temporary save file: " + tmp_path)
	file.store_string(json_text)
	file.flush()
	var write_error: Error = file.get_error()
	file.close()
	if write_error != OK:
		DirAccess.remove_absolute(tmp_path)
		return _fail("Failed while writing temporary save: " + str(write_error))

	# Re-read and validate the bytes on disk before touching the existing save.
	var verify: Dictionary = _read_and_validate(tmp_path)
	if not bool(verify.get("ok", false)):
		DirAccess.remove_absolute(tmp_path)
		return _fail(
			"Temporary save failed verification: " + String(verify.get("error", "unknown"))
		)

	var target_exists: bool = FileAccess.file_exists(path)
	if target_exists:
		if FileAccess.file_exists(backup_path):
			DirAccess.remove_absolute(backup_path)
		var backup_error: Error = DirAccess.rename_absolute(path, backup_path)
		if backup_error != OK:
			DirAccess.remove_absolute(tmp_path)
			return _fail("Cannot create save backup: " + str(backup_error))

	var swap_error: Error = DirAccess.rename_absolute(tmp_path, path)
	if swap_error != OK:
		if target_exists and FileAccess.file_exists(backup_path):
			DirAccess.remove_absolute(path)
			DirAccess.rename_absolute(backup_path, path)
		DirAccess.remove_absolute(tmp_path)
		return _fail("Cannot replace save file: " + str(swap_error))

	# The backup is kept on disk as a safety net, but the live save is now valid.
	EventBus.game_saved.emit(path)
	return {"ok": true, "path": path, "error": ""}


func load_state() -> Dictionary:
	var path: String = get_save_path()
	var result: Dictionary = _read_and_validate(path)
	if not bool(result.get("ok", false)):
		return result
	EventBus.game_loaded.emit(path)
	return {"ok": true, "path": path, "state": result["state"], "error": ""}


func has_save() -> bool:
	return FileAccess.file_exists(get_save_path())


func _read_and_validate(path: String) -> Dictionary:
	if not FileAccess.file_exists(path):
		return _fail("Save file does not exist: " + path)
	var file: FileAccess = FileAccess.open(path, FileAccess.READ)
	if file == null:
		return _fail("Cannot open save file: " + path)
	var text: String = file.get_as_text()
	file.close()
	var parsed: Variant = JSON.parse_string(text)
	if typeof(parsed) != TYPE_DICTIONARY:
		return _fail("Save file is not valid JSON.")
	var validation: Dictionary = SaveValidator.validate(parsed)
	if not bool(validation.get("ok", false)):
		return _fail("Invalid save: " + String(validation.get("error", "unknown")))
	var state: Dictionary = parsed
	return {"ok": true, "state": state, "error": ""}


func _fail(reason: String) -> Dictionary:
	push_warning("SaveManager: " + reason)
	EventBus.notify(reason, GameEnums.NotificationKind.ERROR)
	return {"ok": false, "path": "", "state": {}, "error": reason}
