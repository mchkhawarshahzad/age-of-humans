class_name NotificationLog
extends RefCounted

## Bounded UI-side history of simulation and command notifications.
## This is presentation state; it is deliberately not part of the save schema.

var capacity: int = 32
var entries: Array[Dictionary] = []


func _init(max_entries: int = 32) -> void:
	capacity = maxi(1, max_entries)


func add(text: String, kind: int, day_label: String = "") -> void:
	(
		entries
		. append(
			{
				"text": text,
				"kind": kind,
				"day": day_label,
				"timestamp_msec": Time.get_ticks_msec(),
			}
		)
	)
	while entries.size() > capacity:
		entries.remove_at(0)


func get_entries() -> Array[Dictionary]:
	var result: Array[Dictionary] = []
	for entry: Dictionary in entries:
		result.append(entry.duplicate(true))
	return result


func get_recent(count: int) -> Array[Dictionary]:
	var result: Array[Dictionary] = []
	var start: int = maxi(0, entries.size() - maxi(0, count))
	for i: int in range(start, entries.size()):
		result.append(entries[i].duplicate(true))
	return result


func size() -> int:
	return entries.size()


func clear() -> void:
	entries.clear()
