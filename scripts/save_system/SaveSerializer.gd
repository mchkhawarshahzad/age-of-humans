class_name SaveSerializer
extends RefCounted

## Adds immutable save-envelope fields to a session snapshot.


static func pack(session_state: Dictionary) -> Dictionary:
	var result: Dictionary = session_state.duplicate(true)
	result["schema_version"] = GameSettings.get_schema_version()
	result["game_version"] = GameSettings.get_game_version()
	result["saved_at"] = Time.get_datetime_string_from_system(true, true)
	return result
