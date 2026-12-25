class_name CampaignSystem
extends RefCounted
## A short campaign of four scenarios played in order. Each fixes the map seed,
## raid difficulty and a goal; finishing one unlocks the next. Progress is kept
## in the player preferences, not in the save files.

const SCENARIOS: Array[Dictionary] = [
	{
		"id": "quiet_start", "tip": "Tip: build houses for beds, farms and a granary for food, then train villagers at the keep.", "title": "A Quiet Start", "seed": 101, "difficulty": 0, "first_raid_day": 45,
		"brief": "Found the village in peace. Reach 20 villagers and survive 40 days.",
		"days": 40, "population": 20, "waves": 0, "rival": false,
	},
	{
		"id": "first_winter", "tip": "Tip: stock wood and food before winter; farms stop growing in the cold.", "title": "The Long Winter", "seed": 202, "difficulty": 1, "first_raid_day": 30,
		"brief": "Outlast the cold. Reach 30 villagers, survive 100 days and beat back two raids.",
		"days": 100, "population": 30, "waves": 2, "rival": false,
	},
	{
		"id": "hold_the_line", "tip": "Tip: raise walls and towers, train soldiers at a barracks and ring the bell (K) when raiders come.", "title": "Hold the Line", "seed": 303, "difficulty": 2, "first_raid_day": 20,
		"brief": "Raiders come early and in force. Repel six waves.",
		"days": 0, "population": 0, "waves": 6, "rival": false,
	},
	{
		"id": "rival_lord", "tip": "Tip: build a barracks, train many soldiers, then press O to march on the fortress.", "title": "The Rival Lord", "seed": 404, "difficulty": 1, "first_raid_day": 30,
		"brief": "A rival lord has raised a fortress across the map. Raze it.",
		"days": 0, "population": 0, "waves": 0, "rival": true,
	},
]

## Index of the running scenario, or -1 outside the campaign.
var active: int = -1
var completed: int = 0
## Tests switch this off so they never touch the player's preferences.
var persist: bool = true


func load_progress() -> void:
	completed = clampi(int(round(GameSettings.preferences.get_float("campaign_progress", 0.0) * 10.0)), 0, SCENARIOS.size())


func save_progress() -> void:
	GameSettings.preferences.set_value("campaign_progress", float(completed) / 10.0)


func count() -> int:
	return SCENARIOS.size()


func is_unlocked(index: int) -> bool:
	return index >= 0 and index < SCENARIOS.size() and index <= completed


func scenario(index: int) -> Dictionary:
	return SCENARIOS[clampi(index, 0, SCENARIOS.size() - 1)]


func is_running() -> bool:
	return active >= 0


## Evaluates the running scenario's goal against a snapshot
## {"days", "population", "waves", "raiders", "rival_fallen"}. True when won.
func goal_met(snapshot: Dictionary) -> bool:
	if active < 0:
		return false
	var goal: Dictionary = scenario(active)
	if bool(goal["rival"]):
		return bool(snapshot.get("rival_fallen", false))
	return (
		int(snapshot.get("days", 0)) >= int(goal["days"])
		and int(snapshot.get("population", 0)) >= int(goal["population"])
		and int(snapshot.get("waves", 0)) >= int(goal["waves"])
		and (int(goal["waves"]) == 0 or int(snapshot.get("raiders", 0)) == 0)
	)


## Goal checklist for the objectives panel: [{"text", "done"}].
func progress_lines(snapshot: Dictionary) -> Array[Dictionary]:
	var lines: Array[Dictionary] = []
	if active < 0:
		return lines
	var goal: Dictionary = scenario(active)
	if bool(goal["rival"]):
		lines.append({"text": "Destroy the rival fortress", "done": bool(snapshot.get("rival_fallen", false))})
		return lines
	var population: int = int(snapshot.get("population", 0))
	var days: int = int(snapshot.get("days", 0))
	var waves: int = int(snapshot.get("waves", 0))
	if int(goal["population"]) > 0:
		lines.append({"text": "Reach %d villagers (%d / %d)" % [goal["population"], population, goal["population"]], "done": population >= int(goal["population"])})
	if int(goal["days"]) > 0:
		lines.append({"text": "Survive %d days (%d / %d)" % [goal["days"], days, goal["days"]], "done": days >= int(goal["days"])})
	if int(goal["waves"]) > 0:
		lines.append({"text": "Repel %d raids (%d / %d)" % [goal["waves"], waves, goal["waves"]], "done": waves >= int(goal["waves"]) and int(snapshot.get("raiders", 0)) == 0})
	return lines


## Marks the running scenario as won. Returns the index of the next scenario or -1.
func complete_active() -> int:
	if active < 0:
		return -1
	completed = maxi(completed, active + 1)
	if persist:
		save_progress()
	var next_index: int = active + 1
	active = -1
	return next_index if next_index < SCENARIOS.size() else -1
