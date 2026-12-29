extends SceneTree
## Writes one preview PNG per map type: godot4 --headless --script tools/map_previews.gd -- out=/abs/dir seed=7
func _init() -> void:
	var out: String = "/tmp/map_previews"
	var seed_value: int = 7
	for a: String in OS.get_cmdline_user_args():
		if a.begins_with("out="): out = a.substr(4)
		if a.begins_with("seed="): seed_value = int(a.substr(5))
	DirAccess.make_dir_recursive_absolute(out)
	var config := ConfigRepository.new()
	config.load_from_file("res://data/config/game_config.json")
	var size := Vector2i(128, 128)
	var MB: GDScript = load("res://scripts/world/MapBuilder.gd")
	var MT: GDScript = load("res://scripts/world/MapTypes.gd")
	for id: String in MT.MENU:
		var built: Dictionary = MB.build(config, size, id, {}, seed_value, true)
		MB.preview_image(config, size, built, 2).save_png("%s/%s.png" % [out, id])
		print("%s attempt=%d problems=%s" % [id, built["attempt"], built["problems"]])
	quit()
