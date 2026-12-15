class_name IdGenerator
extends RefCounted

## Single source of stable entity IDs for a game session.
## The counter is serialized so restored entities never collide with new ones.

var _next_id: int = 1


func next_id() -> int:
	var result: int = _next_id
	_next_id += 1
	return result


func observe(entity_id: int) -> void:
	_next_id = maxi(_next_id, entity_id + 1)


func get_next_id() -> int:
	return _next_id


func serialize() -> int:
	return _next_id


func restore(next_id: int) -> void:
	_next_id = maxi(1, next_id)
