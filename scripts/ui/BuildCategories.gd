class_name BuildCategories
extends RefCounted

## Maps data-driven building categories onto the construction panel tabs.

const ALL: String = "all"
const ECONOMY: String = "economy"
const MILITARY: String = "military"
const INFRASTRUCTURE: String = "infrastructure"

## Tab order: id, localization key, English fallback.
const TABS: Array[Array] = [
	[ALL, "hud.build.tab.all", "All"],
	[ECONOMY, "hud.build.tab.economy", "Economy"],
	[MILITARY, "hud.build.tab.military", "Military"],
	[INFRASTRUCTURE, "hud.build.tab.infrastructure", "Infrastructure"],
]

const CATEGORY_TO_TAB: Dictionary = {
	"housing": ECONOMY,
	"agriculture": ECONOMY,
	"production": ECONOMY,
	"storage": ECONOMY,
	"commerce": ECONOMY,
	"defense": MILITARY,
	"civic": INFRASTRUCTURE,
}


static func tab_for(category: String) -> String:
	return String(CATEGORY_TO_TAB.get(category, INFRASTRUCTURE))


static func matches(tab_id: String, category: String) -> bool:
	return tab_id == ALL or tab_for(category) == tab_id
