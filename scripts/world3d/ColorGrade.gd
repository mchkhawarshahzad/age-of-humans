class_name ColorGrade
extends RefCounted
## Colour-grading presets for the 3D view: saturation, contrast and exposure multipliers applied on top of
## the weather and season grade. Saved as a preference; changed in Settings.

const NAMES: Array[String] = ["Natural", "Warm", "Cool", "Vivid", "Muted", "Storybook"]
const PREFERENCE_KEY: String = "color_grade"

## saturation x, contrast x, exposure x, tint (multiplied into the sun colour)
const PRESETS: Array[Dictionary] = [
	{"sat": 1.0, "contrast": 1.0, "exposure": 1.0, "tint": Color(1.0, 1.0, 1.0)},
	{"sat": 1.05, "contrast": 1.02, "exposure": 1.03, "tint": Color(1.06, 1.0, 0.9)},
	{"sat": 0.96, "contrast": 1.02, "exposure": 1.0, "tint": Color(0.92, 0.99, 1.08)},
	{"sat": 1.28, "contrast": 1.08, "exposure": 1.02, "tint": Color(1.0, 1.0, 1.0)},
	{"sat": 0.72, "contrast": 0.96, "exposure": 1.0, "tint": Color(0.98, 0.99, 1.0)},
	{"sat": 1.15, "contrast": 0.92, "exposure": 1.1, "tint": Color(1.04, 1.0, 0.96)},
]


static func preset(index: int) -> Dictionary:
	return PRESETS[clampi(index, 0, PRESETS.size() - 1)]


static func saved_index() -> int:
	var settings: Object = (Engine.get_main_loop() as SceneTree).root.get_node("GameSettings")
	var stored: Variant = (settings.get("preferences") as Object).get_value(PREFERENCE_KEY, 0)
	if typeof(stored) != TYPE_FLOAT and typeof(stored) != TYPE_INT:
		return 0
	return clampi(int(stored), 0, PRESETS.size() - 1)


static func store(index: int) -> void:
	var settings: Object = (Engine.get_main_loop() as SceneTree).root.get_node("GameSettings")
	(settings.get("preferences") as Object).set_value(PREFERENCE_KEY, clampi(index, 0, PRESETS.size() - 1))
