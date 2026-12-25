class_name MapTypes
extends RefCounted
## Map presets for new games. Each preset overrides a few world-generation
## settings (rivers, lakes, mountains, forests, deposits...); the seed still
## decides the exact layout, and the keep's starting area is always kept clear.

const IDS: Array[String] = ["classic", "river_valley", "lakes", "highlands", "plains", "forest", "marsh"]

const NAMES: Dictionary = {
	"classic": "Classic (mixed)",
	"river_valley": "River valley",
	"lakes": "Lakes and islands",
	"highlands": "Highlands",
	"plains": "Open plains",
	"forest": "Dense forest",
	"marsh": "Marshland",
}

const DESCRIPTIONS: Dictionary = {
	"classic": "A balanced mix of woods, a river, lakes and a few ranges.",
	"river_valley": "Several rivers cut fertile farmland; few mountains.",
	"lakes": "Many lakes and island groves; fish and shores everywhere.",
	"highlands": "Mountain ranges, rocky hills and rich ore, but little farmland.",
	"plains": "Wide open grassland with scattered woods. Easy to build, hard to hide.",
	"forest": "Thick woods everywhere; plenty of timber, little open ground.",
	"marsh": "Boggy ground and lakes; slow to cross, good for defence.",
}

const OVERRIDES: Dictionary = {
	"classic": {},
	"river_valley": {"world.rivers": 3, "world.lakes": 1, "world.islands": 0, "world.mountain_ranges": 1, "world.fertile_patches": 14},
	"lakes": {"world.rivers": 0, "world.lakes": 8, "world.islands": 5, "world.marsh_patches": 7, "world.mountain_ranges": 1},
	"highlands": {"world.mountain_ranges": 7, "world.hills_patches": 14, "world.lakes": 1, "world.rivers": 1, "world.forest_density": 0.07, "world.stone_clusters": 10, "world.iron_clusters": 5, "world.fertile_patches": 4},
	"plains": {"world.rivers": 0, "world.lakes": 1, "world.mountain_ranges": 0, "world.hills_patches": 2, "world.fertile_patches": 14, "world.forest_density": 0.05},
	"forest": {"world.forest_density": 0.2, "world.rivers": 1, "world.lakes": 2, "world.mountain_ranges": 1},
	"marsh": {"world.marsh_patches": 14, "world.lakes": 5, "world.rivers": 2, "world.mountain_ranges": 1, "world.fertile_patches": 3},
}


static func is_valid(id: String) -> bool:
	return OVERRIDES.has(id)


static func overrides_for(id: String) -> Dictionary:
	return (OVERRIDES.get(id, {}) as Dictionary).duplicate()
