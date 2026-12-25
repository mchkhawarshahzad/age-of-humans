class_name TestSaveSlots
extends RefCounted


func run(a: TestAssertions, session: GameSession) -> void:
	a.section("Save slots and autosave")
	var saves: Node = TestAssertions.autoload("SaveManager")
	if saves == null:
		a.check(false, "SaveManager autoload is available")
		return
	var original_slot: String = String(saves.get("current_slot"))
	var path_one: String = String(saves.call("path_for", "slot1"))
	var path_two: String = String(saves.call("path_for", "slot2"))
	var path_auto: String = String(saves.call("path_for", "autosave"))
	a.check(path_one != path_two and path_two != path_auto, "each slot has its own file")
	a.check(path_one == String(saves.call("get_save_path")), "slot 1 keeps the original save file")
	saves.set("current_slot", "slot1")
	for _i: int in range(4):
		saves.call("cycle_slot")
	a.equal(String(saves.get("current_slot")), "slot1", "cycling the slot wraps around after four steps")
	session.start_new_game(777)
	var result: Dictionary = saves.call("save_state", session.serialize(), "slot2")
	a.check(bool(result.get("ok", false)), "saving into slot 2 works")
	a.check(bool(saves.call("has_save", "slot2")), "slot 2 now holds a save")
	var loaded: Dictionary = saves.call("load_state", "slot2")
	a.check(bool(loaded.get("ok", false)), "slot 2 loads back")
	a.check(not String(saves.call("slot_stamp", "slot2")).is_empty(), "a used slot reports a save time")
	a.check(String(saves.call("slot_summary", "slot2")).contains("villagers"), "a used slot summarises day and population")
	DirAccess.remove_absolute(path_two)
	DirAccess.remove_absolute(path_two + ".bak")
	saves.set("current_slot", original_slot)
