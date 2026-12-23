class_name AchievementSystem
extends RefCounted
## Settlement milestones. Each is checked once a day against a small snapshot
## of the colony, unlocks once, announces itself and pays a gold reward.

## id -> {"text": announcement, "reward": gold, "stat": snapshot key, "goal": int}
const MILESTONES: Array[Dictionary] = [
	{"id": "pop_15", "text": "Milestone: 15 villagers call this place home!", "reward": 20, "stat": "population", "goal": 15},
	{"id": "pop_30", "text": "Milestone: a settlement of 30 villagers!", "reward": 40, "stat": "population", "goal": 30},
	{"id": "pop_60", "text": "Milestone: a thriving town of 60 villagers!", "reward": 80, "stat": "population", "goal": 60},
	{"id": "soldiers_5", "text": "Milestone: five trained soldiers defend the village.", "reward": 25, "stat": "soldiers", "goal": 5},
	{"id": "buildings_20", "text": "Milestone: twenty buildings raised.", "reward": 30, "stat": "buildings", "goal": 20},
	{"id": "wave_1", "text": "Milestone: the first raid has been survived.", "reward": 40, "stat": "wave", "goal": 1},
	{"id": "wave_5", "text": "Milestone: five raids repelled. The raiders fear you.", "reward": 100, "stat": "wave", "goal": 5},
	{"id": "gold_500", "text": "Milestone: 500 gold in the treasury.", "reward": 50, "stat": "gold", "goal": 500},
	{"id": "kills_10", "text": "Milestone: ten raiders defeated.", "reward": 30, "stat": "kills", "goal": 10},
	{"id": "kills_50", "text": "Milestone: fifty raiders defeated. Songs are sung of your defenders.", "reward": 120, "stat": "kills", "goal": 50},
	{"id": "day_100", "text": "Milestone: one hundred days of survival.", "reward": 60, "stat": "days", "goal": 100},
]

var resource_manager: ResourceManager = null
var unlocked: Dictionary = {}


func setup(resources: ResourceManager) -> void:
	resource_manager = resources


func is_unlocked(id: String) -> bool:
	return unlocked.has(id)


func unlocked_count() -> int:
	return unlocked.size()


## Checks every milestone. Returns the announcement texts of new unlocks.
func evaluate(snapshot: Dictionary) -> Array[String]:
	var messages: Array[String] = []
	for milestone: Dictionary in MILESTONES:
		var id: String = String(milestone["id"])
		if unlocked.has(id):
			continue
		if int(snapshot.get(String(milestone["stat"]), 0)) < int(milestone["goal"]):
			continue
		unlocked[id] = true
		var reward: int = int(milestone["reward"])
		var text: String = Tx.t(String(milestone["text"]))
		if reward > 0 and resource_manager != null:
			resource_manager.credit("gold", reward, "milestone:" + id, "Milestone")
			text += Tx.t(" +%d gold.") % reward
		messages.append(text)
	return messages


func serialize() -> Dictionary:
	return {"unlocked": unlocked.keys()}


func restore(state: Dictionary) -> void:
	unlocked.clear()
	var ids: Variant = state.get("unlocked", [])
	if typeof(ids) == TYPE_ARRAY:
		for value: Variant in ids:
			unlocked[String(value)] = true
