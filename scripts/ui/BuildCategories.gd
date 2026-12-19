class_name BuildCategories
extends RefCounted

## Maps buildings onto the construction panel categories. Each building names its own
## `panel_category` in data/buildings/buildings.json; the old `category` is the fallback.

const RESIDENTIAL: String = "residential"
const GATHERING: String = "gathering"
const FOOD: String = "food"
const STORAGE: String = "storage"
const MILITARY: String = "military"
const DEFENSE: String = "defense"
const INFRASTRUCTURE: String = "infrastructure"
const TECHNOLOGY: String = "technology"
const DECORATIVE: String = "decorative"
const CULTURE: String = "culture"
const DEFAULT_TAB: String = RESIDENTIAL

## Tab order: id, localization key, English fallback, art used for its icon.
const TABS: Array[Array] = [
	[RESIDENTIAL, "hud.build.tab.residential", "Residential", "cat_houses"],
	[GATHERING, "hud.build.tab.gathering", "Resource gathering", "cat_industry"],
	[FOOD, "hud.build.tab.food", "Food production", "cat_farms"],
	[STORAGE, "hud.build.tab.storage", "Storage", "coins"],
	[MILITARY, "hud.build.tab.military", "Military", "cat_military"],
	[DEFENSE, "hud.build.tab.defense", "Defense", "garrison"],
	[INFRASTRUCTURE, "hud.build.tab.infrastructure", "Infrastructure", "cat_market"],
	[TECHNOLOGY, "hud.build.tab.technology", "Technology", "book"],
	[DECORATIVE, "hud.build.tab.decorative", "Decorative", "cat_other"],
	[CULTURE, "hud.build.tab.culture", "Religious and cultural", "heart"],
]

const CATEGORY_TO_TAB: Dictionary = {
	"housing": RESIDENTIAL,
	"agriculture": FOOD,
	"production": GATHERING,
	"storage": STORAGE,
	"defense": DEFENSE,
	"commerce": INFRASTRUCTURE,
	"civic": CULTURE,
	"decoration": DECORATIVE,
}


static func tab_for(category: String) -> String:
	return String(CATEGORY_TO_TAB.get(category, INFRASTRUCTURE))


static func tab_of(definition: BuildingDefinition) -> String:
	if definition == null:
		return INFRASTRUCTURE
	return definition.panel_category if not definition.panel_category.is_empty() else tab_for(definition.category)


static func matches(tab_id: String, definition: BuildingDefinition) -> bool:
	return tab_of(definition) == tab_id
