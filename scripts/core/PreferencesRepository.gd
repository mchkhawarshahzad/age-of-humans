extends RefCounted

## Player UI preferences are separate from settlement saves. Writes use a
## same-directory temporary file and atomic rename; malformed files are ignored.
const DEFAULT_PATH: String = "user://preferences.json"
const SUPPORTED_LOCALES: Array[String] = ["en", "es"]

var path: String = DEFAULT_PATH
var _values: Dictionary = {}


func setup(file_path: String = DEFAULT_PATH) -> void:
	path = file_path
	_values.clear()
	if not FileAccess.file_exists(path):
		return
	var file: FileAccess = FileAccess.open(path, FileAccess.READ)
	if file == null:
		return
	var parser := JSON.new()
	var result: Error = parser.parse(file.get_as_text())
	file.close()
	if result == OK and typeof(parser.data) == TYPE_DICTIONARY:
		_values = (parser.data as Dictionary).duplicate(true)


func get_locale(fallback: String = "en") -> String:
	var value: Variant = _values.get("locale", "")
	if typeof(value) == TYPE_STRING and SUPPORTED_LOCALES.has(String(value)):
		return String(value)
	return fallback


func set_locale(code: String) -> bool:
	if not SUPPORTED_LOCALES.has(code):
		return false
	return set_value("locale", code)


func get_value(key: String, fallback: Variant = null) -> Variant:
	return _values.get(key, fallback)


func get_float(key: String, fallback: float) -> float:
	var value: Variant = _values.get(key, fallback)
	if typeof(value) == TYPE_FLOAT or typeof(value) == TYPE_INT:
		return clampf(float(value), 0.0, 1.0)
	return fallback


## Stores any preference key (written atomically like the locale).
func set_value(key: String, value: Variant) -> bool:
	var next: Dictionary = _values.duplicate(true)
	next[key] = value
	var directory_error: Error = DirAccess.make_dir_recursive_absolute(path.get_base_dir())
	if directory_error != OK and directory_error != ERR_ALREADY_EXISTS:
		return false
	var temporary: String = path + ".tmp-%d" % OS.get_process_id()
	var file: FileAccess = FileAccess.open(temporary, FileAccess.WRITE)
	if file == null:
		return false
	file.store_string(JSON.stringify(next, "\t"))
	file.flush()
	var write_error: Error = file.get_error()
	file.close()
	if write_error != OK:
		DirAccess.remove_absolute(temporary)
		return false
	var rename_error: Error = DirAccess.rename_absolute(temporary, path)
	if rename_error != OK:
		DirAccess.remove_absolute(temporary)
		return false
	_values = next
	return true
