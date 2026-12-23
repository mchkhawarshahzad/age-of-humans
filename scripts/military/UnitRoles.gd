class_name UnitRoles
extends RefCounted
## The enemy fighting roles and the counter system between them.
##
## Every hostile fighter is a `Raider` with a `role`. `kind` stays "raider" (melee) or "raider_archer"
## (ranged) so the renderer and older code keep working; the role decides health, damage, range,
## speed and who it is strong or weak against.
##
## Classes (what a unit counts as when someone hits it or it hits someone):
##   infantry, spear, shield, heavy, cavalry, ranged, civilian (a villager), siege.

const MILITIA: String = "militia"
const SPEARMAN: String = "spearman"
const SWORDSMAN: String = "swordsman"
const ARCHER: String = "archer"
const CROSSBOW: String = "crossbow"
const SHIELD: String = "shield"
const HEAVY: String = "heavy"
const LIGHT_CAVALRY: String = "light_cavalry"
const HEAVY_CAVALRY: String = "heavy_cavalry"

const ALL: Array[String] = [MILITIA, SPEARMAN, SWORDSMAN, ARCHER, CROSSBOW, SHIELD, HEAVY, LIGHT_CAVALRY, HEAVY_CAVALRY]

## health, damage, range, cooldown, speed (px/s), class, cost (strength points an army pays per unit),
## unlock = {"day": first lord day, "tier": troop tier, "barracks": barracks needed}, tint, scale.
const STATS: Dictionary = {
	"militia": {"name": "Militia", "health": 60.0, "damage": 6.0, "range": 24.0, "cooldown": 1.5, "speed": 55.0, "class": "infantry", "cost": 1.0, "unlock": {"day": 0, "tier": 0, "barracks": 0}, "tint": Color(1.0, 0.62, 0.55), "scale": 1.0},
	"spearman": {"name": "Spearman", "health": 70.0, "damage": 6.5, "range": 32.0, "cooldown": 1.4, "speed": 52.0, "class": "spear", "cost": 1.3, "unlock": {"day": 10, "tier": 0, "barracks": 1}, "tint": Color(0.95, 0.75, 0.55), "scale": 1.0},
	"swordsman": {"name": "Swordsman", "health": 85.0, "damage": 9.0, "range": 24.0, "cooldown": 1.3, "speed": 54.0, "class": "infantry", "cost": 1.7, "unlock": {"day": 16, "tier": 0, "barracks": 1}, "tint": Color(0.9, 0.55, 0.5), "scale": 1.03},
	"archer": {"name": "Archer", "health": 42.0, "damage": 4.0, "range": 170.0, "cooldown": 2.2, "speed": 55.0, "class": "ranged", "cost": 1.2, "unlock": {"day": 0, "tier": 0, "barracks": 0}, "tint": Color(1.0, 0.62, 0.55), "scale": 0.97},
	"crossbow": {"name": "Crossbowman", "health": 50.0, "damage": 7.0, "range": 190.0, "cooldown": 3.0, "speed": 50.0, "class": "ranged", "cost": 1.9, "unlock": {"day": 28, "tier": 1, "barracks": 2}, "tint": Color(0.85, 0.6, 0.45), "scale": 0.98},
	"shield": {"name": "Shield infantry", "health": 110.0, "damage": 4.5, "range": 24.0, "cooldown": 1.6, "speed": 46.0, "class": "shield", "cost": 1.8, "unlock": {"day": 14, "tier": 0, "barracks": 1}, "tint": Color(0.7, 0.72, 0.85), "scale": 1.06},
	"heavy": {"name": "Heavy infantry", "health": 150.0, "damage": 11.0, "range": 24.0, "cooldown": 1.8, "speed": 42.0, "class": "heavy", "cost": 2.6, "unlock": {"day": 35, "tier": 1, "barracks": 2}, "tint": Color(0.62, 0.64, 0.72), "scale": 1.14},
	"light_cavalry": {"name": "Light cavalry", "health": 80.0, "damage": 7.0, "range": 26.0, "cooldown": 1.1, "speed": 105.0, "class": "cavalry", "cost": 2.0, "unlock": {"day": 20, "tier": 0, "barracks": 2}, "tint": Color(1.0, 0.8, 0.45), "scale": 1.12},
	"heavy_cavalry": {"name": "Heavy cavalry", "health": 160.0, "damage": 12.0, "range": 28.0, "cooldown": 1.4, "speed": 90.0, "class": "cavalry", "cost": 3.4, "unlock": {"day": 45, "tier": 2, "barracks": 2}, "tint": Color(0.75, 0.55, 0.9), "scale": 1.22},
}

## Damage taken by a unit of the key's class from an attacker of the inner key's class.
## Anything missing counts as 1.0.
const TAKEN: Dictionary = {
	"cavalry": {"spear": 1.8, "ranged": 1.0},
	"shield": {"ranged": 0.4, "spear": 1.0},
	"heavy": {"ranged": 0.55, "spear": 0.95},
	"ranged": {"spear": 1.25, "cavalry": 1.0},
	"infantry": {"ranged": 1.0},
	"spear": {"ranged": 1.15},
}

## Damage a unit of the key's class deals to a victim of the inner key's class.
const DEALS: Dictionary = {
	"cavalry": {"ranged": 1.6, "civilian": 1.3, "spear": 0.6},
	"infantry": {"spear": 1.1, "ranged": 1.2},
	"spear": {"cavalry": 1.8},
	"heavy": {"spear": 1.1, "ranged": 1.2},
	"shield": {},
	"ranged": {"civilian": 1.0},
}


## How steady each role is under fire (1 = ordinary).
const RESOLVE: Dictionary = {"militia": 0.8, "spearman": 1.0, "swordsman": 1.1, "archer": 0.9, "crossbow": 0.95, "shield": 1.2, "heavy": 1.4, "light_cavalry": 1.0, "heavy_cavalry": 1.3}


static func resolve_of(role: String) -> float:
	return float(RESOLVE.get(role, 1.0))


static func stats(role: String) -> Dictionary:
	return STATS.get(role, STATS[MILITIA]) as Dictionary


static func is_ranged(role: String) -> bool:
	return String(stats(role)["class"]) == "ranged"


static func is_cavalry(role: String) -> bool:
	return String(stats(role)["class"]) == "cavalry"


static func class_of(role: String) -> String:
	return String(stats(role)["class"])


static func name_of(role: String) -> String:
	return String(stats(role)["name"])


## The role an older save or a plain spawn means by `kind`.
static func default_role(kind: String) -> String:
	return ARCHER if kind == "raider_archer" else MILITIA


## "raider_archer" for ranged roles, "raider" for the rest (what the renderer and old code know).
static func kind_for(role: String) -> String:
	return "raider_archer" if is_ranged(role) else "raider"


## Damage multiplier when a unit of `attacker_role` hits a victim of `victim_class`.
static func attack_factor(attacker_role: String, victim_class: String) -> float:
	var row: Dictionary = DEALS.get(class_of(attacker_role), {}) as Dictionary
	return float(row.get(victim_class, 1.0))


## Damage multiplier when `attacker_class` (spear, ranged, ...) hits a unit of `defender_role`.
static func taken_factor(defender_role: String, attacker_class: String) -> float:
	var row: Dictionary = TAKEN.get(class_of(defender_role), {}) as Dictionary
	return float(row.get(attacker_class, 1.0))


## Whether a lord on `day` with `tier` troops and `barracks` barracks can field `role`.
static func unlocked(role: String, day: int, tier: int, barracks: int) -> bool:
	var need: Dictionary = stats(role)["unlock"] as Dictionary
	return day >= int(need["day"]) and tier >= int(need["tier"]) and barracks >= int(need["barracks"])


static func available(day: int, tier: int, barracks: int) -> Array[String]:
	var result: Array[String] = []
	for role: String in ALL:
		if unlocked(role, day, tier, barracks):
			result.append(role)
	return result


static func cost_of(role: String) -> float:
	return float(stats(role)["cost"])
