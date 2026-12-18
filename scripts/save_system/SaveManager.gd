extends Node

## Autoload: versioned, atomic JSON persistence.
## A valid existing save is only replaced after a temporary file has been
## written and re-validated; a backup is retained if the swap fails.

const DEFAULT_PATH: String = "user://saves/prototype_01.json"


const SLOTS: Array[String] = ["slot1", "slot2", "slot3", "autosave"]
const SLOT_LABELS: Dictionary = {"slot1": "1", "slot2": "2", "slot3": "3", "autosave": "Auto"}

## Slot used by the Save and Load buttons. Slot 1 keeps the original file name.
var current_slot: String = "slot1"


func get_save_path() -> String:
	return GameSettings.get_string("save.path", DEFAULT_PATH)


const NAMED_PREFIX: String = "named:"
const MAX_NAME_LENGTH: int = 40


## The slot key of a player-named save ("named:<safe name>").
func named_slot(save_name: String) -> String:
	return NAMED_PREFIX + safe_name(save_name)


## A file-system-safe version of a save name (spaces kept, odd characters dropped).
func safe_name(save_name: String) -> String:
	var result: String = ""
	for i: int in range(save_name.strip_edges().length()):
		var character: String = save_name.strip_edges()[i]
		if "\\/:*?\"<>|.".contains(character) or character.unicode_at(0) < 32:
			continue
		result += character
	return result.strip_edges().left(MAX_NAME_LENGTH)


func named_directory() -> String:
	return get_save_path().get_base_dir().path_join("named")


## Every readable save, newest first: named saves, the numbered slots and the autosave.
## Each entry: {slot, name, stamp, modified, summary}.
func list_saves() -> Array[Dictionary]:
	var result: Array[Dictionary] = []
	var directory: DirAccess = DirAccess.open(named_directory())
	if directory != null:
		for file_name: String in directory.get_files():
			if file_name.get_extension() != "json":
				continue
			var base: String = file_name.get_basename()
			var slot: String = NAMED_PREFIX + base
			if slot_summary(slot).is_empty():
				continue
			result.append(_entry(slot, base))
	for slot: String in SLOTS:
		if FileAccess.file_exists(path_for(slot)) and not slot_summary(slot).is_empty():
			result.append(_entry(slot, "Autosave" if slot == "autosave" else "Slot " + slot_label(slot)))
	result.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return int(a["modified"]) > int(b["modified"]))
	return result


func _entry(slot: String, display_name: String) -> Dictionary:
	return {
		"slot": slot, "name": display_name, "stamp": slot_stamp(slot),
		"modified": int(FileAccess.get_modified_time(path_for(slot))), "summary": slot_summary(slot),
	}


func path_for(slot: String = "") -> String:
	var chosen: String = current_slot if slot.is_empty() else slot
	if chosen.begins_with(NAMED_PREFIX):
		return named_directory().path_join(chosen.substr(NAMED_PREFIX.length()) + ".json")
	var base: String = get_save_path()
	if chosen == "slot1" or not SLOTS.has(chosen):
		return base
	return base.get_base_dir().path_join(chosen + ".json")


func cycle_slot() -> String:
	current_slot = SLOTS[(SLOTS.find(current_slot) + 1) % SLOTS.size()]
	return current_slot


func slot_label(slot: String = "") -> String:
	var chosen: String = current_slot if slot.is_empty() else slot
	if chosen.begins_with(NAMED_PREFIX):
		return chosen.substr(NAMED_PREFIX.length())
	return String(SLOT_LABELS.get(chosen, chosen))


## Human-readable save time for a slot, or "" when the slot is empty.
func slot_stamp(slot: String = "") -> String:
	var path: String = path_for(slot)
	if not FileAccess.file_exists(path):
		return ""
	var stamp: Dictionary = Time.get_datetime_dict_from_unix_time(FileAccess.get_modified_time(path))
	return "%04d-%02d-%02d %02d:%02d" % [stamp["year"], stamp["month"], stamp["day"], stamp["hour"], stamp["minute"]]


## "Year 1 · Day 12 · 9 villagers" for a slot, or "" when it is empty or unreadable.
func slot_summary(slot: String = "") -> String:
	var path: String = path_for(slot)
	if not FileAccess.file_exists(path):
		return ""
	var file: FileAccess = FileAccess.open(path, FileAccess.READ)
	if file == null:
		return ""
	var parsed: Variant = JSON.parse_string(file.get_as_text())
	if typeof(parsed) != TYPE_DICTIONARY:
		return ""
	var data: Dictionary = parsed
	var calendar: Dictionary = data.get("calendar", {}) if typeof(data.get("calendar", {})) == TYPE_DICTIONARY else {}
	var villagers: Variant = data.get("villagers", [])
	var count: int = (villagers as Array).size() if typeof(villagers) == TYPE_ARRAY else 0
	return "Year %d · Day %d · %d villagers" % [int(calendar.get("year", 1)), int(calendar.get("day", 1)), count]


func save_state(session_state: Dictionary, slot: String = "") -> Dictionary:
	var packed: Dictionary = SaveSerializer.pack(session_state)
	var validation: Dictionary = SaveValidator.validate(packed)
	if not bool(validation.get("ok", false)):
		return _fail(
			"Refusing to save invalid state: " + String(validation.get("error", "unknown"))
		)

	var path: String = path_for(slot)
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


func load_state(slot: String = "") -> Dictionary:
	var path: String = path_for(slot)
	var result: Dictionary = _read_and_validate(path)
	if not bool(result.get("ok", false)):
		return result
	EventBus.game_loaded.emit(path)
	return {"ok": true, "path": path, "state": result["state"], "error": ""}


func has_save(slot: String = "") -> bool:
	return FileAccess.file_exists(path_for(slot))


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
