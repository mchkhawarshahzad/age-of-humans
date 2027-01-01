class_name Civilizations
extends RefCounted

## The playable civilizations (data/civilizations/civilizations.json): what each looks like, its small
## bonus, and how its lords like to play. The player and the rival lords use the same catalogue and the
## same architecture stages, so every civilization grows through its own look as its age advances.

const PATH: String = "res://data/civilizations/civilizations.json"
const DEFAULT_ID: String = "chinese"
const STAGES: int = 5
## Saves from before the civilizations were redrawn after real cultures keep their old civilization's role.
const LEGACY_IDS: Dictionary = {"aldmere": "chinese", "skarhold": "mongol", "sahrabad": "turkish", "valmont": "indian"}

static var _catalog: Dictionary = {}
static var _order: Array[String] = []


static func _load() -> void:
	if not _catalog.is_empty():
		return
	var text: String = FileAccess.get_file_as_string(PATH)
	var parsed: Variant = JSON.parse_string(text)
	if typeof(parsed) != TYPE_DICTIONARY:
		return
	for entry: Variant in (parsed as Dictionary).get("civilizations", []):
		var civ: Dictionary = entry as Dictionary
		_catalog[String(civ["id"])] = civ
		_order.append(String(civ["id"]))


static func ids() -> Array[String]:
	_load()
	return _order.duplicate()


## The id a (possibly pre-redesign) civilization id stands for.
static func canonical(id: String) -> String:
	return String(LEGACY_IDS.get(id, id))


static func has(id: String) -> bool:
	_load()
	return _catalog.has(canonical(id))


## The whole record for a civilization (the default one for an unknown id, so old saves still work).
static func info(id: String) -> Dictionary:
	_load()
	id = canonical(id)
	if _catalog.has(id):
		return _catalog[id] as Dictionary
	return _catalog.get(DEFAULT_ID, {}) as Dictionary


static func display_name(id: String) -> String:
	return localized(id, "name")


## A civilization's text (name, epithet, description, bonus_text) in the player's language. The English text is the
## catalog key (see Tx), so a missing translation falls back to the English JSON value.
static func localized(id: String, key: String) -> String:
	var text: String = String(info(id).get(key, id if key == "name" else ""))
	return Tx.t(text) if not text.is_empty() else text


static func color(id: String, key: String) -> Color:
	return Color(String((info(id).get("palette", {}) as Dictionary).get(key, "#888888")))


## The architecture stage (0..4) for an age index (0 tribal .. 4 late medieval).
static func stage_for_age(age_index: int) -> int:
	return clampi(age_index, 0, STAGES - 1)


## A rival lord's stage follows how long they have been building: one stage per 20 days.
static func stage_for_day(day: int) -> int:
	return clampi(day / 20, 0, STAGES - 1)


## The civilization of rival number `index`: never the player's, and neighbours differ from one another.
static func rival_civ(player_civ: String, index: int, seed_value: int = 0) -> String:
	_load()
	var others: Array[String] = []
	for id: String in _order:
		if id != player_civ:
			others.append(id)
	if others.is_empty():
		return DEFAULT_ID
	return others[(index + absi(seed_value)) % others.size()]


## 0.0 for none; the bonus a civilization has for something ("soldier_armor", "build_speed", "trade", "yield_bonus").
static func bonus(id: String, key: String) -> float:
	return float((info(id).get("bonuses", {}) as Dictionary).get(key, 0.0))


static func yields_more(id: String, resource_id: String) -> float:
	var bonuses: Dictionary = info(id).get("bonuses", {}) as Dictionary
	if (bonuses.get("yield", []) as Array).has(resource_id):
		return float(bonuses.get("yield_bonus", 0.0))
	return 0.0


static func ai_plan(id: String) -> Dictionary:
	return info(id).get("ai", {}) as Dictionary
