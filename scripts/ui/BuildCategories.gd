class_name BuildCategories
extends RefCounted

## Maps data-driven building categories onto the six construction panel tabs.

const HOUSES: String = "houses"
const FARMS: String = "farms"
const INDUSTRY: String = "industry"
const MILITARY: String = "military"
const MARKET: String = "market"
const OTHER: String = "other"
const DEFAULT_TAB: String = HOUSES

## Tab order: id, localization key, English fallback, art used for its icon.
const TABS: Array[Array] = [
	[HOUSES, "hud.build.tab.houses", "Houses", "house"],
	[FARMS, "hud.build.tab.farms", "Farms", "farm"],
	[INDUSTRY, "hud.build.tab.industry", "Industry", "smithy"],
	[MILITARY, "hud.build.tab.military", "Military", "barracks"],
	[MARKET, "hud.build.tab.market", "Market", "market"],
	[OTHER, "hud.build.tab.other", "Other", "chapel"],
]

const CATEGORY_TO_TAB: Dictionary = {
	"housing": HOUSES,
	"agriculture": FARMS,
	"production": INDUSTRY,
	"storage": INDUSTRY,
	"defense": MILITARY,
	"commerce": MARKET,
	"civic": OTHER,
}


static func tab_for(category: String) -> String:
	return String(CATEGORY_TO_TAB.get(category, OTHER))


static func matches(tab_id: String, category: String) -> bool:
	return tab_for(category) == tab_id
