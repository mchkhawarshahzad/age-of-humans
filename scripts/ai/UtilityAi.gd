class_name UtilityAi
extends RefCounted
## A small utility-scoring layer for rival decisions. Every option gets a score from a handful of
## considerations (each 0..1, weighted); the highest score wins, with the civilization's own plan as a
## bonus so each rival keeps its character. Pure functions: nothing here touches the world.

## How much each technology category matters under each pressure. Pressures: "war" (I am outmatched or
## about to attack), "hunger" (food is short), "growth" (peaceful, rich), "walls" (I am being raided).
const CATEGORY_WEIGHTS: Dictionary = {
	"military": {"war": 1.0, "walls": 0.7, "hunger": 0.1, "growth": 0.3},
	"construction": {"war": 0.4, "walls": 1.0, "hunger": 0.2, "growth": 0.6},
	"agriculture": {"war": 0.1, "walls": 0.1, "hunger": 1.0, "growth": 0.7},
	"woodworking": {"war": 0.2, "walls": 0.3, "hunger": 0.2, "growth": 0.8},
	"mining": {"war": 0.4, "walls": 0.3, "hunger": 0.1, "growth": 0.8},
	"economy": {"war": 0.2, "walls": 0.1, "hunger": 0.4, "growth": 1.0},
	"naval": {"war": 0.2, "walls": 0.1, "hunger": 0.2, "growth": 0.3},
	"society": {"war": 0.1, "walls": 0.1, "hunger": 0.3, "growth": 0.6},
}


## The four pressures, 0..1, from simple facts about the lord's situation.
static func pressures(my_soldiers: int, enemy_soldiers: int, food_days: float, raided_recently: bool, attack_soon: bool) -> Dictionary:
	var ratio: float = float(enemy_soldiers) / float(maxi(1, my_soldiers + enemy_soldiers))
	var war: float = clampf(ratio * 1.4 - 0.2 + (0.35 if attack_soon else 0.0), 0.0, 1.0)
	var hunger: float = clampf(1.0 - food_days / 6.0, 0.0, 1.0)
	var walls: float = 1.0 if raided_recently else 0.0
	var growth: float = clampf(1.0 - maxf(war, maxf(hunger, walls)), 0.0, 1.0)
	return {"war": war, "hunger": hunger, "walls": walls, "growth": growth}


## Utility of researching `tech` (a technology dictionary) now. `plan_rank` is its position in the civilization's
## research order (-1 when absent); `pressure` comes from `pressures`.
static func tech_score(tech: Dictionary, pressure: Dictionary, plan_rank: int) -> float:
	var weights: Dictionary = CATEGORY_WEIGHTS.get(String(tech.get("category", "")), {}) as Dictionary
	var need: float = 0.0
	for key: String in ["war", "hunger", "walls", "growth"]:
		need += float(weights.get(key, 0.0)) * float(pressure.get(key, 0.0))
	# Cheap, quick techs pay back sooner; higher tiers are worth a little more once reachable.
	var cost: float = 0.0
	for amount: Variant in (tech.get("cost", {}) as Dictionary).values():
		cost += float(amount)
	var thrift: float = 1.0 / (1.0 + cost / 400.0)
	var plan_bonus: float = 0.0 if plan_rank < 0 else 0.5 / float(plan_rank + 1)
	return need * 0.6 + thrift * 0.25 + float(tech.get("tier", 1)) * 0.03 + plan_bonus


## The best of `options` (dictionaries with "id") by `scorer`, or "" when none.
static func best(options: Array, scorer: Callable) -> String:
	var best_id: String = ""
	var best_score: float = -INF
	for option: Variant in options:
		var score: float = float(scorer.call(option))
		if score > best_score:
			best_score = score
			best_id = String((option as Dictionary)["id"])
	return best_id
