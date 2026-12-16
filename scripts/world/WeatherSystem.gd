class_name WeatherSystem
extends RefCounted

## Daily weather. It is deterministic for a given seed and day, and it changes
## walking speed, farm yield, the look of the world and how happy villagers are.

signal changed

const STATES: Dictionary = {
	"clear": {"name": "Clear", "move": 1.0, "farm": 1.0, "mood": 0.0, "tint": Color(1, 1, 1)},
	"rain": {"name": "Rain", "move": 0.9, "farm": 1.2, "mood": 0.0, "tint": Color(0.82, 0.88, 0.96)},
	"storm": {"name": "Storm", "move": 0.75, "farm": 0.8, "mood": -2.0, "tint": Color(0.62, 0.68, 0.8)},
	"snow": {"name": "Snow", "move": 0.75, "farm": 0.5, "mood": -1.0, "tint": Color(0.95, 0.97, 1.0)},
	"drought": {"name": "Drought", "move": 1.0, "farm": 0.5, "mood": -2.0, "tint": Color(1.0, 0.94, 0.8)},
}
const SEASON_ODDS: Dictionary = {
	"spring": {"clear": 5, "rain": 4, "storm": 1},
	"summer": {"clear": 13, "rain": 3, "storm": 2, "drought": 2},
	"autumn": {"clear": 9, "rain": 8, "storm": 3},
	"winter": {"clear": 8, "snow": 10, "storm": 2},
}

var state_id: String = "clear"
var seed_value: int = 0


func reset(new_seed: int) -> void:
	seed_value = new_seed
	state_id = "clear"
	changed.emit()


func get_label() -> String:
	return String(STATES[state_id]["name"])


func get_move_factor() -> float:
	return float(STATES[state_id]["move"])


func get_farm_factor() -> float:
	return float(STATES[state_id]["farm"])


func get_mood() -> float:
	return float(STATES[state_id]["mood"])


func get_tint() -> Color:
	return STATES[state_id]["tint"] as Color


func is_precipitating() -> bool:
	return state_id == "rain" or state_id == "storm" or state_id == "snow"


func set_state(new_state: String) -> void:
	if STATES.has(new_state) and new_state != state_id:
		state_id = new_state
		changed.emit()


func on_day_passed(day: int, season_id: String, _year: int) -> void:
	var odds: Dictionary = SEASON_ODDS.get(season_id, SEASON_ODDS["spring"])
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_value * 7919 + day * 104729
	# Weather tends to linger; it only changes some days, or when the season forbids it.
	if odds.has(state_id) and rng.randf() > 0.4:
		return
	var total: int = 0
	for weight: Variant in odds.values():
		total += int(weight)
	var roll: int = rng.randi_range(1, maxi(1, total))
	for key: Variant in odds.keys():
		roll -= int(odds[key])
		if roll <= 0:
			set_state(String(key))
			return


func serialize() -> Dictionary:
	return {"state": state_id, "seed": seed_value}


func restore(saved: Dictionary) -> void:
	seed_value = int(saved.get("seed", seed_value))
	var wanted: String = String(saved.get("state", "clear"))
	state_id = wanted if STATES.has(wanted) else "clear"
	changed.emit()
