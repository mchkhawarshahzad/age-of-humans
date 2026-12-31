class_name KeyBindings
extends RefCounted

## Rebindable keyboard shortcuts. Each action has a default key; the player's own keys are
## stored in the preferences ("keybinds": action id -> key code). InputRouter still handles
## every action by its default key, so `resolve` translates what was pressed into that key.

const ACTIONS: Array[Dictionary] = [
	{"id": "rotate_left", "label": "Rotate camera left", "key": KEY_Q},
	{"id": "rotate_right", "label": "Rotate camera right", "key": KEY_E},
	{"id": "rotate_building", "label": "Rotate building", "key": KEY_R},
	{"id": "toggle_panel", "label": "Hide or show the bottom panel", "key": KEY_SPACE},
	{"id": "center_selection", "label": "Centre on selection", "key": KEY_BACKSLASH},
	{"id": "center_keep", "label": "Centre on keep", "key": KEY_HOME},
	{"id": "select_idle", "label": "Select idle villager", "key": KEY_PERIOD},
	{"id": "select_soldiers", "label": "Select soldiers", "key": KEY_G},
	{"id": "ring_bell", "label": "Ring the bell", "key": KEY_K},
	{"id": "demolish", "label": "Demolish tool", "key": KEY_X},
	{"id": "help", "label": "Help", "key": KEY_H},
	{"id": "research", "label": "Research", "key": KEY_T},
	{"id": "trade", "label": "Trade", "key": KEY_B},
	{"id": "diplomacy", "label": "Diplomacy", "key": KEY_N},
	{"id": "pause", "label": "Pause", "key": KEY_P},
	{"id": "speed_normal", "label": "Normal speed", "key": KEY_F1},
	{"id": "speed_fast", "label": "Fast speed", "key": KEY_F2},
	{"id": "speed_faster", "label": "Fastest speed", "key": KEY_F4},
	{"id": "repair_all", "label": "Repair all", "key": KEY_Z},
	{"id": "festival", "label": "Hold a festival", "key": KEY_F},
	{"id": "auto_repair", "label": "Auto repair", "key": KEY_U},
	{"id": "alert_pause", "label": "Pause on alert", "key": KEY_Y},
	{"id": "show_status", "label": "Show status", "key": KEY_V},
	{"id": "recall_soldiers", "label": "Recall soldiers", "key": KEY_I},
	{"id": "assault_rival", "label": "Assault the rival", "key": KEY_O},
	{"id": "auto_bell", "label": "Auto bell", "key": KEY_L},
	{"id": "auto_staff", "label": "Auto staff", "key": KEY_J},
]
## Keys that cannot be given to an action (camera panning, menus, fixed shortcuts).
const RESERVED: Array[int] = [
	KEY_W, KEY_A, KEY_S, KEY_D, KEY_M, KEY_ESCAPE, KEY_F3, KEY_F5, KEY_F6, KEY_F7, KEY_F8, KEY_F10,
	KEY_1, KEY_2, KEY_3, KEY_4, KEY_5, KEY_0, KEY_BRACKETLEFT, KEY_BRACKETRIGHT, KEY_CTRL, KEY_SHIFT, KEY_ALT,
]
const PREFERENCE: String = "keybinds"


static func overrides() -> Dictionary:
	var stored: Variant = GameSettings.preferences.get_value(PREFERENCE, {})
	var result: Dictionary = {}
	if typeof(stored) == TYPE_DICTIONARY:
		for id: Variant in (stored as Dictionary).keys():
			result[String(id)] = int((stored as Dictionary)[id])
	return result


static func default_key(id: String) -> int:
	for action: Dictionary in ACTIONS:
		if String(action["id"]) == id:
			return int(action["key"])
	return -1


static func key_of(id: String) -> int:
	var custom: Dictionary = overrides()
	return int(custom[id]) if custom.has(id) else default_key(id)


## The key a pressed key stands for (its action's default), or -1 when that key was moved
## to another action and must do nothing.
static func resolve(code: int) -> int:
	var custom: Dictionary = overrides()
	if custom.is_empty():
		return code
	for id: Variant in custom.keys():
		if int(custom[id]) == code:
			return default_key(String(id))
	for id: Variant in custom.keys():
		if default_key(String(id)) == code:
			return -1
	return code


## Which action uses a key right now ("" when it is free).
static func action_using(code: int) -> String:
	for action: Dictionary in ACTIONS:
		if key_of(String(action["id"])) == code:
			return String(action["id"])
	return ""


## Gives an action a key. Returns "" on success, otherwise why it was refused.
static func rebind(id: String, code: int) -> String:
	if RESERVED.has(code):
		return "That key is reserved."
	var owner_id: String = action_using(code)
	if owner_id != "" and owner_id != id:
		return "Already used by: " + label_of(owner_id)
	var custom: Dictionary = overrides()
	if code == default_key(id):
		custom.erase(id)
	else:
		# A default key some other action no longer uses may be taken, but never one that
		# another action still answers to.
		custom[id] = code
	GameSettings.preferences.set_value(PREFERENCE, custom)
	return ""


static func reset_all() -> void:
	GameSettings.preferences.set_value(PREFERENCE, {})


static func label_of(id: String) -> String:
	for action: Dictionary in ACTIONS:
		if String(action["id"]) == id:
			return String(action["label"])
	return id
