class_name PenLife
extends RefCounted
## Behaviour of the animals in a sheep pen or pasture. Each animal runs its own little state machine
## so a flock never does the same thing at once: it stands, grazes, walks to a new spot, rests, goes
## to the trough to drink. In winter and severe weather they walk to the shed at the back and go
## inside; when it clears they come out again. Animals keep apart from each other and stay inside
## the fence.
##
## Positions are local to the pen model (x, z on its floor).

const GRAZE: String = "graze"
const STAND: String = "stand"
const REST: String = "rest"
const WALK: String = "walk"
const DRINK: String = "drink"
const GO_DRINK: String = "go_drink"
const GO_SHELTER: String = "go_shelter"
const INSIDE: String = "inside"

const CLIPS: Dictionary = {
	GRAZE: ["eat"], STAND: ["idle"], REST: ["idle_2", "idle"], WALK: ["walk"], DRINK: ["eat"],
}
const KEEP_APART: float = 0.8
const ARRIVE: float = 0.1

## The shed door and the trough, as shares of the pen size.
const DOOR: Vector2 = Vector2(0.0, -0.34)
const TROUGH: Vector2 = Vector2(-0.32, 0.27)


## Wraps an animal node that was placed in the pen.
static func make(node: Node3D, index: int) -> Dictionary:
	return {
		"node": node, "state": STAND, "timer": randf_range(0.5, 5.0) + float(index) * 0.8, "target": Vector2.ZERO,
		"speed": randf_range(0.32, 0.5), "seed": index, "clip": "", "delay": float(index) * 1.3,
	}


## Weather and season that send the herd indoors.
static func wants_shelter(season_id: String, weather_id: String) -> bool:
	return season_id == "winter" or weather_id == "storm" or weather_id == "snow"


static func tick(animals: Array, delta: float, shelter: bool, w: float, d: float) -> void:
	for animal: Dictionary in animals:
		var node: Node3D = animal["node"] as Node3D
		if node == null or not is_instance_valid(node):
			continue
		var at := Vector2(node.position.x, node.position.z)
		var state: String = String(animal["state"])
		if state == INSIDE:
			if not shelter:
				animal["delay"] = float(animal["delay"]) - delta
				if float(animal["delay"]) <= 0.0:
					node.visible = true
					node.position = Vector3(DOOR.x * w, node.position.y, (DOOR.y + 0.08) * d)
					_set_state(animal, STAND, randf_range(0.5, 2.5))
			continue
		if shelter and state != GO_SHELTER:
			animal["delay"] = float(animal["delay"]) - delta
			if float(animal["delay"]) <= 0.0:
				animal["target"] = Vector2(DOOR.x * w, (DOOR.y + 0.08) * d)
				animal["state"] = GO_SHELTER
				state = GO_SHELTER
		if state == WALK or state == GO_DRINK or state == GO_SHELTER:
			_walk(animals, animal, node, at, delta, w, d)
			continue
		animal["timer"] = float(animal["timer"]) - delta
		if float(animal["timer"]) <= 0.0:
			_choose(animals, animal, at, w, d)


static func _walk(animals: Array, animal: Dictionary, node: Node3D, at: Vector2, delta: float, w: float, d: float) -> void:
	var to: Vector2 = (animal["target"] as Vector2) - at
	if to.length() <= ARRIVE:
		match String(animal["state"]):
			GO_SHELTER:
				animal["state"] = INSIDE
				animal["delay"] = float(animal["seed"]) * 1.1
				node.visible = false
			GO_DRINK:
				_set_state(animal, DRINK, randf_range(3.0, 5.0))
				_face(node, Vector2(TROUGH.x * w, (TROUGH.y + 0.1) * d) - at, 1.0)
			_:
				_set_state(animal, STAND, randf_range(1.0, 3.0))
		return
	var heading: Vector2 = to.normalized()
	var ahead: Vector2 = at + heading * 0.55
	for other: Dictionary in animals:
		# Animals heading for cover never wait on each other (two of them yielding in turn would jam at the door).
		if other == animal or String(other["state"]) == INSIDE or String(animal["state"]) == GO_SHELTER:
			continue
		var other_node: Node3D = other["node"] as Node3D
		if other_node == null:
			continue
		if Vector2(other_node.position.x, other_node.position.z).distance_to(ahead) < 0.5:
			_set_state(animal, STAND, randf_range(0.6, 1.4))  # let the other pass
			_face(node, heading, delta)
			return
	var step: float = minf(to.length(), float(animal["speed"]) * delta * (1.4 if String(animal["state"]) == GO_SHELTER else 1.0))
	var moved: Vector2 = at + heading * step
	node.position = Vector3(clampf(moved.x, -w * 0.42, w * 0.42), node.position.y, clampf(moved.y, -d * 0.42, d * 0.42))
	_face(node, heading, delta)
	_play(animal, "walk")


static func _face(node: Node3D, direction: Vector2, delta: float) -> void:
	if direction.length() > 0.001:
		node.rotation.y = lerp_angle(node.rotation.y, atan2(direction.x, direction.y), clampf(delta * 5.0, 0.0, 1.0))


static func _set_state(animal: Dictionary, state: String, timer: float) -> void:
	animal["state"] = state
	animal["timer"] = timer
	_play(animal, state)


static func _play(animal: Dictionary, state: String) -> void:
	var key: String = state if CLIPS.has(state) else STAND
	if String(animal["clip"]) == key:
		return
	animal["clip"] = key
	Models3D.play_any(animal["node"] as Node3D, CLIPS[key])


## After a pause: graze, rest, drink or wander, never the same thing as the whole flock at once.
static func _choose(animals: Array, animal: Dictionary, at: Vector2, w: float, d: float) -> void:
	var roll: float = randf()
	if roll < 0.38:
		_set_state(animal, GRAZE, randf_range(4.0, 9.0))
	elif roll < 0.52:
		_set_state(animal, STAND, randf_range(2.0, 5.0))
	elif roll < 0.62:
		_set_state(animal, REST, randf_range(8.0, 16.0))
	elif roll < 0.72:
		animal["target"] = Vector2(TROUGH.x * w, (TROUGH.y + 0.1) * d)
		animal["state"] = GO_DRINK
	else:
		for attempt: int in range(6):
			var spot := Vector2(randf_range(-0.36, 0.36) * w, randf_range(-0.28, 0.36) * d)
			if _free_spot(animals, animal, spot):
				animal["target"] = spot
				animal["state"] = WALK
				return
		_set_state(animal, GRAZE, randf_range(3.0, 6.0))


static func _free_spot(animals: Array, animal: Dictionary, spot: Vector2) -> bool:
	for other: Dictionary in animals:
		if other == animal:
			continue
		var node: Node3D = other["node"] as Node3D
		if node != null and Vector2(node.position.x, node.position.z).distance_to(spot) < KEEP_APART:
			return false
		if (other["target"] as Vector2).distance_to(spot) < KEEP_APART and String(other["state"]) in [WALK, GO_DRINK]:
			return false
	return true
