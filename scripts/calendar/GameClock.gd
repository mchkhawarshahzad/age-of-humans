class_name GameClock
extends RefCounted

## Deterministic real-time in-game clock.
## Total days and fractional day progress are the only time state saved.

var seconds_per_day: float = 24.0
var total_days: int = 0
var _day_seconds: float = 0.0


func setup(value: float) -> void:
	seconds_per_day = maxf(0.001, value)
	_day_seconds = 0.0
	total_days = 0


func advance(delta_seconds: float) -> int:
	if delta_seconds <= 0.0:
		return 0
	_day_seconds += delta_seconds
	var elapsed_days: int = 0
	while _day_seconds >= seconds_per_day:
		_day_seconds -= seconds_per_day
		total_days += 1
		elapsed_days += 1
	return elapsed_days


## Deterministic day skipping for tests and calendar restoration.
func advance_days(days: int) -> void:
	total_days += maxi(0, days)


func get_day_progress() -> float:
	return clampf(_day_seconds / seconds_per_day, 0.0, 0.999999)


func get_elapsed_seconds() -> float:
	return _day_seconds


func serialize() -> Dictionary:
	return {"total_days": total_days, "day_progress": get_day_progress()}


func restore(total_days_value: int, day_progress: float) -> bool:
	if total_days_value < 0 or day_progress < 0.0 or day_progress >= 1.0:
		return false
	total_days = total_days_value
	_day_seconds = day_progress * seconds_per_day
	return true
