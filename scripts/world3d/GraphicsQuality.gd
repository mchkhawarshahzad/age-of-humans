class_name GraphicsQuality
extends RefCounted

## Graphics presets. Every setting is applied by World3DView.apply_quality(); the
## chosen level is stored in the player preferences. Nothing here changes gameplay.

const LOW: int = 0
const MEDIUM: int = 1
const HIGH: int = 2
const ULTRA: int = 3
const CINEMATIC: int = 4
const CUSTOM: int = 5
const NAMES: Array[String] = ["Low", "Medium", "High", "Ultra", "Cinematic", "Custom"]
const CUSTOM_KEY: String = "graphics_custom"
## Settings a player can change one by one; Custom starts from High and applies these on top.
const CUSTOM_FIELDS: Array[String] = ["shadows", "ssao", "glow", "msaa", "scale"]
const SCALES: Array[float] = [0.6, 0.8, 1.0, 1.25]
const PREFERENCE_KEY: String = "graphics_quality"
## Screen-corner darkening per level (Low, Medium, High, Ultra, Cinematic, Custom).
const VIGNETTE: Array[float] = [0.0, 0.0, 0.18, 0.24, 0.32, 0.18]


static func vignette_for(level: int) -> float:
	return VIGNETTE[clampi(level, 0, VIGNETTE.size() - 1)]

## Per level: shadows, shadow splits and distance, SSAO, glow, MSAA (0/2/4/8 as an enum
## index), render scale, share of decorative grass and flowers kept, view-range factor
## for scenery and trees, and the share of birds and particles kept.
const PRESETS: Array[Dictionary] = [
	{"shadows": false, "splits": 1, "shadow_distance": 40.0, "shadow_range": 40.0, "ssao": false, "glow": false, "msaa": 0, "scale": 0.8, "density": 0.35, "range": 0.55, "birds": false, "particles": 0.4, "small_shadows": false, "lights": 0, "depth": false},
	{"shadows": true, "splits": 2, "shadow_distance": 60.0, "shadow_range": 60.0, "ssao": false, "glow": true, "msaa": 0, "scale": 1.0, "density": 0.65, "range": 0.8, "birds": true, "particles": 0.7, "small_shadows": false, "lights": 6, "depth": false},
	{"shadows": true, "splits": 2, "shadow_distance": 90.0, "shadow_range": 60.0, "ssao": true, "glow": true, "msaa": 1, "scale": 1.0, "density": 1.0, "range": 1.0, "birds": true, "particles": 1.0, "small_shadows": false, "lights": 12, "depth": false},
	{"shadows": true, "splits": 4, "shadow_distance": 140.0, "shadow_range": 110.0, "ssao": true, "glow": true, "msaa": 2, "scale": 1.0, "density": 1.0, "range": 1.5, "birds": true, "particles": 1.0, "small_shadows": true, "lights": 20, "depth": true},
	# Screenshots and strong GPUs: longest shadows and view range, most lights, 1.25x supersampling.
	{"shadows": true, "splits": 4, "shadow_distance": 220.0, "shadow_range": 180.0, "ssao": true, "glow": true, "msaa": 2, "scale": 1.25, "density": 1.0, "range": 2.0, "birds": true, "particles": 1.0, "small_shadows": true, "lights": 32, "depth": true},
]


static func preset(level: int) -> Dictionary:
	if level == CUSTOM:
		return custom_preset(stored_custom())
	return PRESETS[clampi(level, 0, PRESETS.size() - 1)]


## High with the player's own choices on top (unknown keys and bad types are ignored).
static func custom_preset(overrides: Dictionary) -> Dictionary:
	var result: Dictionary = (PRESETS[HIGH] as Dictionary).duplicate()
	for field: String in CUSTOM_FIELDS:
		if not overrides.has(field):
			continue
		var value: Variant = overrides[field]
		match field:
			"shadows", "ssao", "glow":
				if typeof(value) == TYPE_BOOL:
					result[field] = value
			"msaa":
				if typeof(value) == TYPE_FLOAT or typeof(value) == TYPE_INT:
					result[field] = clampi(int(value), 0, 2)
			"scale":
				if typeof(value) == TYPE_FLOAT or typeof(value) == TYPE_INT:
					result[field] = clampf(float(value), SCALES[0], SCALES[SCALES.size() - 1])
	if not bool(result["shadows"]):
		result["splits"] = 1
	return result


static func stored_custom() -> Dictionary:
	var value: Variant = GameSettings.preferences.get_value(CUSTOM_KEY, {})
	return value as Dictionary if typeof(value) == TYPE_DICTIONARY else {}


static func name_of(level: int) -> String:
	return NAMES[clampi(level, 0, NAMES.size() - 1)]


## First-run default: integrated or software GPUs start on Low, the Compatibility
## renderer on Medium, discrete GPUs on High.
static func detect() -> int:
	var adapter: int = RenderingServer.get_video_adapter_type()
	if adapter == RenderingDevice.DEVICE_TYPE_INTEGRATED_GPU or adapter == RenderingDevice.DEVICE_TYPE_CPU:
		return LOW
	if adapter == RenderingDevice.DEVICE_TYPE_DISCRETE_GPU or adapter == RenderingDevice.DEVICE_TYPE_VIRTUAL_GPU:
		return HIGH if RenderingServer.get_current_rendering_method() != "gl_compatibility" else MEDIUM
	return MEDIUM


## The saved level, or the detected one on first run.
static func saved_level() -> int:
	var stored: float = GameSettings.preferences.get_float(PREFERENCE_KEY, -1.0)
	return detect() if stored < 0.0 else clampi(int(stored), LOW, CUSTOM)
