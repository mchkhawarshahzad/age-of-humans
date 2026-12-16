class_name StatsHistory
extends RefCounted
## Rolling daily record of key numbers, used to spot trends early (for example
## food falling several days in a row).

const MAX_DAYS: int = 60

var days: Array[Dictionary] = []


func record(snapshot: Dictionary) -> void:
	days.append(snapshot.duplicate())
	while days.size() > MAX_DAYS:
		days.pop_front()


func latest(key: String, default_value: int = 0) -> int:
	return int(days.back().get(key, default_value)) if not days.is_empty() else default_value


## Change in `key` over the last `span` recorded days (0 without enough data).
func change(key: String, span: int) -> int:
	if days.size() <= span or span <= 0:
		return 0
	return int(days[days.size() - 1].get(key, 0)) - int(days[days.size() - 1 - span].get(key, 0))


## True when `key` fell on each of the last `span` days.
func falling(key: String, span: int) -> bool:
	if days.size() <= span or span <= 0:
		return false
	for i: int in range(span):
		var now: int = int(days[days.size() - 1 - i].get(key, 0))
		var before: int = int(days[days.size() - 2 - i].get(key, 0))
		if now >= before:
			return false
	return true


## Days until `key` reaches zero at the average recent rate of decline, or -1
## when it is not shrinking (or there is too little history).
func days_until_empty(key: String, span: int = 3) -> int:
	var drop: int = -change(key, span)
	if drop <= 0:
		return -1
	var per_day: float = float(drop) / float(span)
	return int(ceil(float(latest(key)) / per_day))


func serialize() -> Array:
	return days.duplicate(true)


func restore(raw: Variant) -> void:
	days.clear()
	if typeof(raw) != TYPE_ARRAY:
		return
	for entry: Variant in raw:
		if typeof(entry) == TYPE_DICTIONARY:
			days.append(entry as Dictionary)
	while days.size() > MAX_DAYS:
		days.pop_front()
