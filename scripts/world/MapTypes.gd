class_name MapTypes
extends RefCounted
## Map presets for new games. Each preset overrides a few world-generation settings (rivers, lakes,
## mountains, forests, sea shape, deposits, climate...); the seed still decides the exact layout, and
## the keep's starting area is always kept clear. The old seven ids stay valid so saves keep loading.

## Shown in the new-game menu, in this order.
const MENU: Array[String] = [
	"classic", "arabia", "highland", "islands", "archipelago", "continental", "mediterranean",
	"black_forest", "oasis", "riverlands", "snowlands", "savannah", "coastal_kingdoms", "great_plains",
	"mountain_pass", "marshlands", "volcanic", "fertile_crescent", "fortress_valley", "highland_lakes",
	"random_world",
]
## Older ids, still loadable from saves and used by game modes.
const LEGACY: Array[String] = ["river_valley", "lakes", "highlands", "plains", "forest", "marsh"]
const IDS: Array[String] = [
	"classic", "arabia", "highland", "islands", "archipelago", "continental", "mediterranean",
	"black_forest", "oasis", "riverlands", "snowlands", "savannah", "coastal_kingdoms", "great_plains",
	"mountain_pass", "marshlands", "volcanic", "fertile_crescent", "fortress_valley", "highland_lakes",
	"random_world", "river_valley", "lakes", "highlands", "plains", "forest", "marsh",
]

const NAMES: Dictionary = {
	"classic": "Classic (mixed)",
	"arabia": "Arabia",
	"highland": "Highland",
	"islands": "Islands",
	"archipelago": "Archipelago",
	"continental": "Continental",
	"mediterranean": "Mediterranean",
	"black_forest": "Black Forest",
	"oasis": "Oasis",
	"riverlands": "Riverlands",
	"snowlands": "Snowlands",
	"savannah": "Savannah",
	"coastal_kingdoms": "Coastal Kingdoms",
	"great_plains": "Great Plains",
	"mountain_pass": "Mountain Pass",
	"marshlands": "Marshlands",
	"volcanic": "Volcanic Lands",
	"fertile_crescent": "Fertile Crescent",
	"fortress_valley": "Fortress Valley",
	"highland_lakes": "Highland Lakes",
	"random_world": "Random World",
	"river_valley": "River valley",
	"lakes": "Lakes and islands",
	"highlands": "Highlands",
	"plains": "Open plains",
	"forest": "Dense forest",
	"marsh": "Marshland",
}

const DESCRIPTIONS: Dictionary = {
	"classic": "A balanced mix of woods, a river, lakes and a few ranges.",
	"arabia": "Open dry steppe with scattered woods and little water.",
	"highland": "Mountains, hills and narrow valleys with rich ore.",
	"islands": "Several islands separated by sea; a dock and boats open the shores.",
	"archipelago": "Many small islands and sea lanes.",
	"continental": "One large landmass ringed by sea.",
	"mediterranean": "A sunny coast with hills and fertile land.",
	"black_forest": "Dense woods and narrow clearings.",
	"oasis": "Desert with a few lakes and green land around them.",
	"riverlands": "Several rivers cut the land into fertile strips.",
	"snowlands": "Snow-covered ground, pine woods and mountains.",
	"savannah": "Dry grassland with scattered trees and plenty of game.",
	"coastal_kingdoms": "A long coast with fertile shores and open water.",
	"great_plains": "Huge open ground made for large battles.",
	"mountain_pass": "Mountain walls with a few passes to hold.",
	"marshlands": "Wetlands, shallow lakes and boggy ground.",
	"volcanic": "Dark rock, rich ore and rugged ground.",
	"fertile_crescent": "Rivers and lakes with the best farmland.",
	"fortress_valley": "A valley ringed by mountains, easy to defend.",
	"highland_lakes": "Lakes among hills and rocky ridges.",
	"random_world": "A different mix of climates and terrain every seed.",
	"river_valley": "Several rivers cut fertile farmland; few mountains.",
	"lakes": "Many lakes and island groves; fish and shores everywhere.",
	"highlands": "Mountain ranges, rocky hills and rich ore, but little farmland.",
	"plains": "Wide open grassland with scattered woods. Easy to build, hard to hide.",
	"forest": "Thick woods everywhere; plenty of timber, little open ground.",
	"marsh": "Boggy ground and lakes; slow to cross, good for defence.",
}

## Generation overrides per map type. "world.sea" shapes oceans ("islands", "archipelago",
## "continental", "coast"); "world.sea_level" is the share of ground lost to the sea.
const OVERRIDES: Dictionary = {
	"classic": {},
	"arabia": {"world.rivers": 0, "world.lakes": 1, "world.islands": 0, "world.mountain_ranges": 1, "world.hills_patches": 4, "world.forest_density": 0.04, "world.fertile_patches": 5, "world.stone_clusters": 8},
	"highland": {"world.mountain_ranges": 11, "world.hills_patches": 36, "world.lakes": 1, "world.rivers": 1, "world.forest_density": 0.09, "world.stone_clusters": 10, "world.iron_clusters": 5, "world.fertile_patches": 5},
	"islands": {"world.rivers": 0, "world.lakes": 0, "world.islands": 0, "world.mountain_ranges": 1, "world.sea": "islands", "world.sea_level": 0.4, "world.forest_density": 0.12, "world.fertile_patches": 9},
	"archipelago": {"world.rivers": 0, "world.lakes": 0, "world.islands": 0, "world.mountain_ranges": 1, "world.sea": "archipelago", "world.sea_level": 0.5, "world.forest_density": 0.12, "world.fertile_patches": 8},
	"continental": {"world.rivers": 1, "world.lakes": 2, "world.mountain_ranges": 2, "world.sea": "continental", "world.sea_level": 0.35, "world.fertile_patches": 9},
	"mediterranean": {"world.rivers": 1, "world.lakes": 0, "world.mountain_ranges": 2, "world.hills_patches": 10, "world.sea": "coast", "world.sea_level": 0.3, "world.fertile_patches": 12, "world.forest_density": 0.07},
	"black_forest": {"world.forest_density": 0.3, "world.rivers": 1, "world.lakes": 1, "world.mountain_ranges": 1, "world.forest_cluster_passes": 4},
	"oasis": {"world.rivers": 0, "world.lakes": 4, "world.islands": 0, "world.mountain_ranges": 1, "world.forest_density": 0.03, "world.fertile_patches": 4, "world.stone_clusters": 8},
	"riverlands": {"world.ford_period": 64, "world.ford_width": 3, "world.river_spacing": 20.0, "world.rivers": 3, "world.lakes": 1, "world.islands": 0, "world.mountain_ranges": 1, "world.fertile_patches": 14, "world.forest_density": 0.1},
	"snowlands": {"world.rivers": 1, "world.lakes": 2, "world.mountain_ranges": 4, "world.hills_patches": 8, "world.forest_density": 0.16, "world.fertile_patches": 5},
	"savannah": {"world.rivers": 0, "world.lakes": 2, "world.mountain_ranges": 0, "world.hills_patches": 3, "world.forest_density": 0.035, "world.fertile_patches": 7},
	"coastal_kingdoms": {"world.rivers": 2, "world.lakes": 0, "world.mountain_ranges": 2, "world.sea": "coast", "world.sea_level": 0.4, "world.fertile_patches": 12},
	"great_plains": {"world.rivers": 0, "world.lakes": 1, "world.mountain_ranges": 0, "world.hills_patches": 2, "world.fertile_patches": 14, "world.forest_density": 0.04},
	"mountain_pass": {"world.mountain_wall": "pass", "world.pass_count": 2, "world.pass_width": 3.5, "world.mountain_ranges": 3, "world.hills_patches": 10, "world.rivers": 1, "world.lakes": 1, "world.forest_density": 0.08, "world.stone_clusters": 9, "world.iron_clusters": 5},
	"marshlands": {"world.marsh_patches": 80, "world.lakes": 6, "world.rivers": 2, "world.mountain_ranges": 0, "world.fertile_patches": 3, "world.forest_density": 0.12},
	"volcanic": {"world.mountain_ranges": 7, "world.hills_patches": 14, "world.rivers": 0, "world.lakes": 1, "world.forest_density": 0.03, "world.stone_clusters": 10, "world.iron_clusters": 6, "world.gold_clusters": 3, "world.fertile_patches": 4},
	"fertile_crescent": {"world.rivers": 3, "world.lakes": 3, "world.islands": 1, "world.mountain_ranges": 1, "world.fertile_patches": 16, "world.forest_density": 0.08},
	"fortress_valley": {"world.mountain_wall": "ring", "world.mountain_ranges": 2, "world.hills_patches": 8, "world.rivers": 1, "world.lakes": 1, "world.fertile_patches": 7, "world.forest_density": 0.1},
	"highland_lakes": {"world.mountain_ranges": 3, "world.hills_patches": 14, "world.lakes": 7, "world.islands": 2, "world.rivers": 1, "world.forest_density": 0.1, "world.fertile_patches": 5},
	"random_world": {"world.random_mix": true},
	"river_valley": {"world.rivers": 3, "world.lakes": 1, "world.islands": 0, "world.mountain_ranges": 1, "world.fertile_patches": 14},
	"lakes": {"world.rivers": 0, "world.lakes": 8, "world.islands": 5, "world.marsh_patches": 7, "world.mountain_ranges": 1},
	"highlands": {"world.mountain_ranges": 7, "world.hills_patches": 14, "world.lakes": 1, "world.rivers": 1, "world.forest_density": 0.07, "world.stone_clusters": 10, "world.iron_clusters": 5, "world.fertile_patches": 4},
	"plains": {"world.rivers": 0, "world.lakes": 1, "world.mountain_ranges": 0, "world.hills_patches": 2, "world.fertile_patches": 14, "world.forest_density": 0.05},
	"forest": {"world.forest_density": 0.2, "world.rivers": 1, "world.lakes": 2, "world.mountain_ranges": 1},
	"marsh": {"world.marsh_patches": 14, "world.lakes": 5, "world.rivers": 2, "world.mountain_ranges": 1, "world.fertile_patches": 3},
}

## The ground climate each map type paints (-1 keeps the seed's natural mix).
const CLIMATES: Dictionary = {
	"arabia": BiomeMap.STEPPE, "oasis": BiomeMap.DESERT, "snowlands": BiomeMap.SNOW,
	"savannah": BiomeMap.STEPPE, "volcanic": BiomeMap.VOLCANIC, "great_plains": BiomeMap.TEMPERATE,
	"fertile_crescent": BiomeMap.LUSH, "black_forest": BiomeMap.BOREAL,
}

## Player-chosen scales applied on top of a preset: share of the preset's value, 0.25..3.
const OPTION_KEYS: Array[String] = ["forest", "water", "resources", "roughness"]
const LEVELS: Array[float] = [0.4, 1.0, 1.7]


static func is_valid(id: String) -> bool:
	return OVERRIDES.has(id)


## The preset a type really uses: Random World picks a different real type for each seed.
static func resolve(id: String, seed_value: int) -> String:
	if id != "random_world":
		return id
	var pool: Array[String] = []
	for entry: String in MENU:
		if entry != "random_world":
			pool.append(entry)
	return pool[absi(seed_value * 2654435761) % pool.size()]


static func overrides_for(id: String, seed_value: int = 0) -> Dictionary:
	return (OVERRIDES.get(resolve(id, seed_value), {}) as Dictionary).duplicate()


static func climate_for(id: String, seed_value: int = 0) -> int:
	return int(CLIMATES.get(resolve(id, seed_value), -1))


## Overrides that scale the generated values by the player's choices. `base` supplies the numbers.
static func scaled(base: ConfigRepository, options: Dictionary) -> Dictionary:
	var out: Dictionary = {}
	var forest: float = clampf(float(options.get("forest", 1.0)), 0.25, 3.0)
	var water: float = clampf(float(options.get("water", 1.0)), 0.0, 3.0)
	var resources: float = clampf(float(options.get("resources", 1.0)), 0.25, 3.0)
	var rough: float = clampf(float(options.get("roughness", 1.0)), 0.0, 3.0)
	if not is_equal_approx(forest, 1.0):
		out["world.forest_density"] = clampf(base.get_float("world.forest_density", 0.1) * forest, 0.01, 0.45)
	if not is_equal_approx(water, 1.0):
		out["world.lakes"] = int(round(base.get_float("world.lakes", 3.0) * water))
		out["world.rivers"] = int(round(base.get_float("world.rivers", 1.0) * water))
		out["world.sea_level"] = clampf(base.get_float("world.sea_level", 0.0) * water, 0.0, 0.6)
	if not is_equal_approx(resources, 1.0):
		for key: String in ["world.stone_clusters", "world.iron_clusters", "world.gold_clusters"]:
			var fallback: float = {"world.stone_clusters": 7.0, "world.iron_clusters": 3.0, "world.gold_clusters": 2.0}[key]
			out[key] = maxi(1, int(round(base.get_float(key, fallback) * resources)))
	if not is_equal_approx(rough, 1.0):
		out["world.mountain_ranges"] = int(round(base.get_float("world.mountain_ranges", 3.0) * rough))
		out["world.hills_patches"] = int(round(base.get_float("world.hills_patches", 6.0) * rough))
	return out
