extends Node

## Autoload: read-only game configuration and session settings.
## All tunable balance values live in data/config/game_config.json.

const CONFIG_PATH: String = "res://data/config/game_config.json"
const PreferencesStore = preload("res://scripts/core/PreferencesRepository.gd")

var config: ConfigRepository = null
var preferences = PreferencesStore.new()


func _ready() -> void:
	preferences.setup()
	config = ConfigRepository.new()
	if not config.load_from_file(CONFIG_PATH):
		push_error("GameSettings: falling back to in-code defaults; config could not be loaded.")
		config = ConfigRepository.new()


func get_dictionary(path: String, default_value: Dictionary = {}) -> Dictionary:
	return config.get_dictionary(path, default_value)


func get_array(path: String, default_value: Array = []) -> Array:
	return config.get_array(path, default_value)


func get_int(path: String, default_value: int = 0) -> int:
	return config.get_int(path, default_value)


func get_float(path: String, default_value: float = 0.0) -> float:
	return config.get_float(path, default_value)


func get_bool(path: String, default_value: bool = false) -> bool:
	return config.get_bool(path, default_value)


func get_string(path: String, default_value: String = "") -> String:
	return config.get_string(path, default_value)


func get_vector2i(path: String, default_value: Vector2i = Vector2i.ZERO) -> Vector2i:
	return config.get_vector2i(path, default_value)


func get_game_version() -> String:
	return get_string("game.version", "0.1.0")


func get_schema_version() -> int:
	return get_int("game.save_schema_version", 1)


func get_default_seed() -> int:
	return get_int("game.default_seed", 20261215)
