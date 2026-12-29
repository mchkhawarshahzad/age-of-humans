extends SceneTree
## Prints start-richness scores for plain vs fair mirrored starts: godot4 --headless --rendering-method dummy --path . --script tools/fair_probe.gd -- seeds=4301,4302 map=classic
var n := 0
var session
var seeds: PackedStringArray = ["4301", "4302", "4303"]
var map_type := "classic"
func _init() -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("seeds="): seeds = a.substr(6).split(",")
		if a.begins_with("map="): map_type = a.substr(4)
func _process(_d) -> bool:
	n += 1
	if n == 1: root.add_child(load("res://scenes/main/Main.tscn").instantiate())
	if n == 3:
		for c in root.get_children():
			if c.get("session") != null: session = c.get("session")
		session.main_menu.close(); session.hud.tutorial_dialog.close_modal()
		for s in seeds:
			for fair in [false, true]:
				session.next_map_type = map_type
				session.next_start_layout = 1
				session.next_fair_start = fair
				session.start_rival_game(int(s), 1, 2)
				var r: Dictionary = session.last_start_report
				print("PROBE seed=", s, " fair=", fair, " scores=", r["scores"], " balance=", snappedf(float(r["balance"]), 0.01), " sites=", r["sites"])
		quit()
	return false
