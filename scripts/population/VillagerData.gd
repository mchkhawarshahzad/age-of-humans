class_name VillagerData
extends Resource

## Complete runtime identity and needs for one villager.
## PopulationManager is the sole owner; the Villager node only presents it.

@export var id: int = -1
@export var villager_name: String = ""
@export var age: int = 18
@export var home_id: int = -1
@export var workplace_id: int = -1
@export var profession_id: String = "woodcutter"
@export var health: float = 100.0
@export var hunger: float = 0.0
@export var warmth: float = 100.0
@export var morale: float = 75.0
@export var position: Vector2 = Vector2.ZERO
@export var activity: int = GameEnums.Activity.IDLE
@export var current_task: VillagerTask = null
@export var life_stage: int = GameEnums.LifeStage.ADULT
## Family: spouse and parents (-1 = none), and days until the next child.
@export var spouse_id: int = -1
@export var parent_a: int = -1
@export var parent_b: int = -1
@export var birth_cooldown: int = 0


func get_life_stage(adult_age: int, old_age: int) -> int:
	if age < adult_age:
		return GameEnums.LifeStage.CHILD
	if age >= old_age:
		return GameEnums.LifeStage.ELDER
	return GameEnums.LifeStage.ADULT


func serialize() -> Dictionary:
	return {
		"id": id,
		"name": villager_name,
		"age": age,
		"home_id": home_id,
		"workplace_id": workplace_id,
		"profession": profession_id,
		"health": health,
		"hunger": hunger,
		"warmth": warmth,
		"morale": morale,
		"position": [position.x, position.y],
		"activity": activity,
		"life_stage": life_stage,
		"spouse": spouse_id,
		"parents": [parent_a, parent_b],
		"birth_cooldown": birth_cooldown,
		"task":
		current_task.serialize() if current_task != null else VillagerTask.idle(id).serialize(),
	}


static func from_dictionary(data: Dictionary) -> VillagerData:
	var villager := VillagerData.new()
	villager.id = int(data.get("id", -1))
	villager.villager_name = String(data.get("name", "Villager"))
	villager.age = maxi(0, int(data.get("age", 18)))
	villager.home_id = int(data.get("home_id", -1))
	villager.workplace_id = int(data.get("workplace_id", -1))
	villager.profession_id = String(data.get("profession", "woodcutter"))
	villager.health = clampf(float(data.get("health", 100.0)), 0.0, 100.0)
	villager.hunger = clampf(float(data.get("hunger", 0.0)), 0.0, 100.0)
	villager.warmth = clampf(float(data.get("warmth", 100.0)), 0.0, 100.0)
	villager.morale = clampf(float(data.get("morale", 75.0)), 0.0, 100.0)
	var raw_position: Variant = data.get("position", [0, 0])
	if typeof(raw_position) == TYPE_ARRAY:
		var position_items: Array = raw_position
		if position_items.size() >= 2:
			villager.position = Vector2(float(position_items[0]), float(position_items[1]))
	villager.activity = clampi(int(data.get("activity", GameEnums.Activity.IDLE)), 0, 4)
	villager.life_stage = clampi(int(data.get("life_stage", GameEnums.LifeStage.ADULT)), 0, 2)
	villager.spouse_id = int(data.get("spouse", -1))
	var raw_parents: Variant = data.get("parents", [])
	if typeof(raw_parents) == TYPE_ARRAY and (raw_parents as Array).size() >= 2:
		villager.parent_a = int((raw_parents as Array)[0])
		villager.parent_b = int((raw_parents as Array)[1])
	villager.birth_cooldown = maxi(0, int(data.get("birth_cooldown", 0)))
	var raw_task: Variant = data.get("task", {})
	villager.current_task = (
		VillagerTask.from_dictionary(raw_task)
		if typeof(raw_task) == TYPE_DICTIONARY
		else VillagerTask.idle(villager.id)
	)
	villager.current_task.villager_id = villager.id
	return villager
