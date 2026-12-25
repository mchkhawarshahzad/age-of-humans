class_name ConfigRepository
extends RefCounted

## Immutable-by-convention access to versioned JSON configuration.
## Systems receive this object instead of reading balance values from scripts.

var _data: Dictionary = {}


func load_from_file(path: String) -> bool:
	if not FileAccess.file_exists(path):
		push_error("ConfigRepository: missing config file: " + path)
		return false
	var file: FileAccess = FileAccess.open(path, FileAccess.READ)
	if file == null:
		push_error("ConfigRepository: cannot open config file: " + path)
		return false
	var text: String = file.get_as_text()
	file.close()
	var parsed: Variant = JSON.parse_string(text)
	if typeof(parsed) != TYPE_DICTIONARY:
		push_error("ConfigRepository: config root must be a dictionary: " + path)
		return false
	_data = parsed
	return true


func load_from_dictionary(data: Dictionary) -> void:
	_data = data.duplicate(true)


func get_value(path: String, default_value: Variant = null) -> Variant:
	var current: Variant = _data
	for part: String in path.split(".", false):
		if typeof(current) != TYPE_DICTIONARY:
			return default_value
		if not current.has(part):
			return default_value
		current = current[part]
	return current


## A copy with dotted-path overrides applied ({"world.rivers": 3}); this
## repository is left unchanged.
func with_overrides(overrides: Dictionary) -> ConfigRepository:
	var copy := ConfigRepository.new()
	copy.load_from_dictionary(_data)
	for path: Variant in overrides.keys():
		var parts: PackedStringArray = String(path).split(".", false)
		var node: Dictionary = copy._data
		for i: int in range(parts.size() - 1):
			if typeof(node.get(parts[i])) != TYPE_DICTIONARY:
				node[parts[i]] = {}
			node = node[parts[i]]
		node[parts[parts.size() - 1]] = overrides[path]
	return copy


func has(path: String) -> bool:
	return get_value(path, null) != null


func get_dictionary(path: String, default_value: Dictionary = {}) -> Dictionary:
	var value: Variant = get_value(path, default_value)
	if typeof(value) != TYPE_DICTIONARY:
		return default_value.duplicate(true)
	var result: Dictionary = value
	return result.duplicate(true)


func get_array(path: String, default_value: Array = []) -> Array:
	var value: Variant = get_value(path, default_value)
	if typeof(value) != TYPE_ARRAY:
		return default_value.duplicate(true)
	var result: Array = value
	return result.duplicate(true)


func get_int(path: String, default_value: int = 0) -> int:
	var value: Variant = get_value(path, default_value)
	if typeof(value) == TYPE_INT or typeof(value) == TYPE_FLOAT:
		return int(value)
	return default_value


func get_float(path: String, default_value: float = 0.0) -> float:
	var value: Variant = get_value(path, default_value)
	if typeof(value) == TYPE_INT or typeof(value) == TYPE_FLOAT:
		return float(value)
	return default_value


func get_bool(path: String, default_value: bool = false) -> bool:
	var value: Variant = get_value(path, default_value)
	if typeof(value) == TYPE_BOOL:
		return bool(value)
	return default_value


func get_string(path: String, default_value: String = "") -> String:
	var value: Variant = get_value(path, default_value)
	if typeof(value) == TYPE_STRING:
		return String(value)
	return default_value


func get_vector2i(path: String, default_value: Vector2i = Vector2i.ZERO) -> Vector2i:
	var value: Variant = get_value(path, [default_value.x, default_value.y])
	if typeof(value) == TYPE_ARRAY:
		var items: Array = value
		if items.size() >= 2:
			return Vector2i(int(items[0]), int(items[1]))
	return default_value


func get_string_array(path: String, default_value: Array = []) -> PackedStringArray:
	var result := PackedStringArray()
	var items: Array = get_array(path, default_value)
	for item: Variant in items:
		result.append(String(item))
	return result


func get_float_array(path: String, default_value: Array = []) -> PackedFloat32Array:
	var result := PackedFloat32Array()
	var items: Array = get_array(path, default_value)
	for item: Variant in items:
		if typeof(item) == TYPE_INT or typeof(item) == TYPE_FLOAT:
			result.append(float(item))
	return result


func to_dictionary() -> Dictionary:
	return _data.duplicate(true)
