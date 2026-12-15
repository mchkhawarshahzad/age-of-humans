extends Node

## Autoload: central real-time, fixed-step simulation clock.
## The accumulator uses wall-clock microseconds, not rendered frame counts.

signal simulation_tick(step)

var fixed_step: float = 0.1
var speed: float = 1.0
var paused: bool = false
var speed_options: Array[float] = [0.0, 1.0, 2.0, 4.0]

var _accumulator: float = 0.0
var _last_usec: int = 0
var _max_catch_up_steps: int = 8


func _ready() -> void:
	fixed_step = maxf(0.01, GameSettings.get_float("simulation.fixed_step", 0.1))
	speed = maxf(0.0, GameSettings.get_float("simulation.default_speed", 1.0))
	_max_catch_up_steps = maxi(1, GameSettings.get_int("simulation.max_catch_up_steps", 8))
	var options: Array = GameSettings.get_array("simulation.speed_options", [0.0, 1.0, 2.0, 4.0])
	if not options.is_empty():
		speed_options.clear()
		for option: Variant in options:
			speed_options.append(maxf(0.0, float(option)))
	_last_usec = Time.get_ticks_usec()
	set_process(true)


func _process(_delta: float) -> void:
	var now: int = Time.get_ticks_usec()
	var elapsed: float = clampf(float(now - _last_usec) / 1000000.0, 0.0, 0.25)
	_last_usec = now
	if paused or speed <= 0.0:
		return
	_advance(elapsed * speed)


## Deterministic helper for tests and scripted simulation. Does not depend on frames.
func advance_real_seconds(seconds: float) -> void:
	_last_usec = Time.get_ticks_usec()
	if paused or speed <= 0.0 or seconds <= 0.0:
		return
	_advance(seconds * speed)


func _advance(scaled_seconds: float) -> void:
	_accumulator += scaled_seconds
	var steps: int = 0
	while _accumulator >= fixed_step and steps < _max_catch_up_steps:
		_accumulator -= fixed_step
		simulation_tick.emit(fixed_step)
		steps += 1
	if steps >= _max_catch_up_steps:
		# Drop an excessive backlog instead of spiralling after a long stall.
		_accumulator = 0.0


func set_speed(value: float) -> void:
	if value <= 0.0:
		set_paused(true)
		return
	speed = value
	paused = false
	_accumulator = 0.0
	EventBus.simulation_speed_changed.emit(get_effective_speed(), paused)


func set_paused(value: bool) -> void:
	paused = value
	_accumulator = 0.0
	EventBus.simulation_speed_changed.emit(get_effective_speed(), paused)


func toggle_pause() -> void:
	set_paused(not paused)


func set_speed_index(index: int) -> void:
	if index < 0 or index >= speed_options.size():
		return
	set_speed(speed_options[index])


func get_effective_speed() -> float:
	return 0.0 if paused else speed


func get_speed_label() -> String:
	if paused:
		return "Paused"
	if is_equal_approx(speed, 1.0):
		return "Normal"
	if is_equal_approx(speed, 2.0):
		return "Fast"
	if is_equal_approx(speed, 4.0):
		return "Very fast"
	return "%0.1fx" % speed


func serialize() -> Dictionary:
	return {"speed": speed, "paused": paused}


func restore(state: Dictionary) -> bool:
	if typeof(state) != TYPE_DICTIONARY:
		return false
	speed = maxf(0.0, float(state.get("speed", 1.0)))
	paused = bool(state.get("paused", false))
	_accumulator = 0.0
	_last_usec = Time.get_ticks_usec()
	EventBus.simulation_speed_changed.emit(get_effective_speed(), paused)
	return true
