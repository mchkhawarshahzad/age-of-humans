class_name AiProfile
extends RefCounted
## What makes one computer opponent different from another: how well it plays (the six skill levels)
## and what it likes to do (the personalities). Skill changes how the AI *thinks*: how well it
## scouts, whether it counters your army, flanks, retreats and regroups. Raw numbers (income,
## raid size) move only a little, so the lower levels stay friendly and the higher ones are smarter
## and not just tougher.

const LEVEL_NAMES: Array[String] = ["Very Easy", "Easy", "Normal", "Hard", "Expert", "Nightmare"]

## Per skill level.
## interval: multiplier on days between attacks; economy: income and training multiplier;
## counter: 0..1 how much army composition answers yours; recon: 0..1 accuracy of its picture of your
## defences; groups: how many attack groups it can run at once (1 = a single column);
## retreat: pulls an army back when this fraction of it is left (0 = fights to the death);
## regroup: it re-attacks after a retreat; ratio: army power needed compared with your defence before
## it sets off; raid_size: extra multiplier on scheduled raid waves; reaction: seconds between its
## tactical decisions (the lower, the faster).
const LEVELS: Array[Dictionary] = [
	{"interval": 1.5, "economy": 0.65, "counter": 0.0, "recon": 0.0, "groups": 1, "retreat": 0.0, "regroup": false, "ratio": 0.4, "raid_size": 0.6, "reaction": 6.0, "focus": false},
	{"interval": 1.25, "economy": 0.8, "counter": 0.2, "recon": 0.25, "groups": 1, "retreat": 0.2, "regroup": false, "ratio": 0.6, "raid_size": 0.8, "reaction": 4.0, "focus": false},
	{"interval": 1.0, "economy": 1.0, "counter": 0.5, "recon": 0.6, "groups": 1, "retreat": 0.34, "regroup": true, "ratio": 0.8, "raid_size": 1.0, "reaction": 2.0, "focus": false},
	{"interval": 0.85, "economy": 1.25, "counter": 0.85, "recon": 0.9, "groups": 2, "retreat": 0.5, "regroup": true, "ratio": 1.0, "raid_size": 1.2, "reaction": 1.5, "focus": true},
	{"interval": 0.7, "economy": 1.45, "counter": 1.0, "recon": 1.0, "groups": 3, "retreat": 0.55, "regroup": true, "ratio": 1.1, "raid_size": 1.5, "reaction": 1.0, "focus": true},
	{"interval": 0.55, "economy": 1.7, "counter": 1.0, "recon": 1.0, "groups": 3, "retreat": 0.6, "regroup": true, "ratio": 1.2, "raid_size": 1.9, "reaction": 0.7, "focus": true},
]

## Legacy raid difficulty (0 easy, 1 normal, 2 hard: saves, campaign) <-> skill level.
const LEVEL_FOR_LEGACY: Array[int] = [1, 2, 3]
const LEGACY_FOR_LEVEL: Array[int] = [0, 0, 1, 2, 2, 2]

## Personalities. Old fields (interval, army, scout, repair, towers, barracks, sally) are the base
## economy and defence habits; `aggression` scales how much stronger than you it wants to be before
## attacking (lower = attacks sooner); `weights` is its taste in troops; `focus` what it likes to hit;
## `flank` how readily it splits its army; `siege` extra siege weapons; `economy` income bonus;
## `retreat` shifts the retreat threshold (cautious lords pull back sooner).
const PERSONALITIES: Array[Dictionary] = [
	{"id": "aggressive", "label": "Aggressive", "desc": "Early attacks and frequent raids.",
		"interval": 0.8, "army": 1.1, "scout": 1.0, "repair": 1.0, "towers": 2, "barracks": 3, "sally": 0.5,
		"aggression": 0.75, "flank": 0.4, "siege": 0.0, "economy": 1.0, "retreat": -0.1, "focus": "keep",
		"weights": {"militia": 3, "swordsman": 3, "light_cavalry": 2, "archer": 1, "heavy": 1}},
	{"id": "defensive", "label": "Defensive", "desc": "Strong fortifications and counterattacks.",
		"interval": 1.3, "army": 1.5, "scout": 2.0, "repair": 2.0, "towers": 5, "barracks": 2, "sally": 1.3,
		"aggression": 1.3, "flank": 0.1, "siege": 0.0, "economy": 1.0, "retreat": 0.1, "focus": "keep",
		"weights": {"shield": 3, "spearman": 3, "archer": 2, "crossbow": 2, "heavy": 1}},
	{"id": "economic", "label": "Economic", "desc": "Trade, resources and technological development.",
		"interval": 1.4, "army": 1.2, "scout": 1.5, "repair": 1.2, "towers": 2, "barracks": 2, "sally": 0.8,
		"aggression": 1.25, "flank": 0.2, "siege": 0.0, "economy": 1.2, "retreat": 0.1, "focus": "economy",
		"weights": {"militia": 2, "spearman": 2, "crossbow": 2, "shield": 1, "archer": 2}},
	{"id": "balanced", "label": "Balanced", "desc": "A balanced economy and military.",
		"interval": 1.0, "army": 1.0, "scout": 1.0, "repair": 1.0, "towers": 3, "barracks": 2, "sally": 0.8,
		"aggression": 1.0, "flank": 0.3, "siege": 0.0, "economy": 1.0, "retreat": 0.0, "focus": "keep",
		"weights": {"militia": 2, "spearman": 2, "swordsman": 2, "archer": 2, "shield": 1, "light_cavalry": 1}},
	{"id": "expansionist", "label": "Expansionist", "desc": "Rapid territorial expansion; many small groups.",
		"interval": 1.0, "army": 0.9, "scout": 0.6, "repair": 1.0, "towers": 2, "barracks": 3, "sally": 0.6,
		"aggression": 0.9, "flank": 0.6, "siege": 0.0, "economy": 1.1, "retreat": 0.0, "focus": "workers",
		"weights": {"militia": 3, "light_cavalry": 3, "spearman": 1, "archer": 2}},
	{"id": "tactical", "label": "Tactical", "desc": "Intelligent formations and coordinated attacks.",
		"interval": 1.0, "army": 1.1, "scout": 0.7, "repair": 1.0, "towers": 3, "barracks": 3, "sally": 0.7,
		"aggression": 1.0, "flank": 1.0, "siege": 0.0, "economy": 1.0, "retreat": 0.05, "focus": "workers",
		"weights": {"spearman": 2, "swordsman": 2, "archer": 2, "crossbow": 2, "light_cavalry": 2, "shield": 1}},
	{"id": "opportunist", "label": "Opportunist", "desc": "Attacks weak or distracted opponents.",
		"interval": 0.9, "army": 0.8, "scout": 0.5, "repair": 1.0, "towers": 1, "barracks": 2, "sally": 0.4,
		"aggression": 0.85, "flank": 0.5, "siege": 0.0, "economy": 1.0, "retreat": 0.1, "focus": "economy",
		"weights": {"light_cavalry": 3, "militia": 2, "archer": 3, "swordsman": 1}},
	{"id": "siege_master", "label": "Siege Master", "desc": "Fortifications and siege warfare.",
		"interval": 1.3, "army": 1.2, "scout": 1.2, "repair": 1.5, "towers": 4, "barracks": 3, "sally": 0.9,
		"aggression": 1.15, "flank": 0.2, "siege": 2.0, "economy": 1.0, "retreat": 0.05, "focus": "walls",
		"weights": {"heavy": 3, "shield": 2, "crossbow": 2, "spearman": 1, "swordsman": 1}},
	{"id": "naval", "label": "Naval", "desc": "Fleets that bombard the coast and land marines.",
		"interval": 1.1, "army": 0.9, "scout": 1.0, "repair": 1.0, "towers": 2, "barracks": 2, "sally": 0.5,
		"aggression": 1.0, "flank": 0.6, "siege": 0.0, "economy": 1.0, "retreat": 0.15, "focus": "economy", "navy": 2.5,
		"weights": {"archer": 3, "crossbow": 2, "spearman": 2, "militia": 1, "swordsman": 1}},
]

## The personality each lord slot had before personalities were selectable.
const DEFAULT_FOR_SLOT: Array[String] = ["aggressive", "opportunist", "defensive"]


static func level_count() -> int:
	return LEVELS.size()


static func level(index: int) -> Dictionary:
	return LEVELS[clampi(index, 0, LEVELS.size() - 1)]


static func level_name(index: int) -> String:
	return LEVEL_NAMES[clampi(index, 0, LEVEL_NAMES.size() - 1)]


static func level_for_legacy(difficulty: int) -> int:
	return LEVEL_FOR_LEGACY[clampi(difficulty, 0, LEVEL_FOR_LEGACY.size() - 1)]


static func legacy_for_level(level_index: int) -> int:
	return LEGACY_FOR_LEVEL[clampi(level_index, 0, LEGACY_FOR_LEVEL.size() - 1)]


static func personality_ids() -> Array[String]:
	var ids: Array[String] = []
	for entry: Dictionary in PERSONALITIES:
		ids.append(String(entry["id"]))
	return ids


static func personality(id: String) -> Dictionary:
	for entry: Dictionary in PERSONALITIES:
		if String(entry["id"]) == id:
			return entry
	return PERSONALITIES[3]  # balanced


static func default_for_slot(slot: int) -> String:
	return DEFAULT_FOR_SLOT[clampi(slot, 0, DEFAULT_FOR_SLOT.size() - 1)]


## A different personality per lord, chosen by the map seed so every match has its own cast.
static func pick_for(seed_value: int, slot: int, taken: Array[String] = []) -> String:
	var ids: Array[String] = personality_ids()
	var start: int = absi(seed_value * 31 + slot * 17) % ids.size()
	for offset: int in range(ids.size()):
		var candidate: String = ids[(start + offset) % ids.size()]
		if not taken.has(candidate):
			return candidate
	return ids[start]
