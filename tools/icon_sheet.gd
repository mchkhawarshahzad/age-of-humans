extends SceneTree
## Writes a contact sheet of the tech, diplomacy and market icons:
##   godot4 --headless --path . --script tools/icon_sheet.gd -- out=/abs/file.png
func _init() -> void:
	var out := "/tmp/icons.png"
	for a in OS.get_cmdline_user_args():
		if a.begins_with("out="): out = a.substr(4)
	var ids: Array[String] = []
	ids.append_array(TechIcons.TECHS)
	ids.append_array(TechIcons.ACTIONS)
	var cols := 9
	var rows := int(ceil(float(ids.size()) / float(cols)))
	var sheet := Image.create(cols * 72, rows * 72, false, Image.FORMAT_RGBA8)
	sheet.fill(Color("#3a2e22"))
	for i in range(ids.size()):
		var im: Image = TechIcons.image_for(ids[i])
		sheet.blend_rect(im, Rect2i(0, 0, 64, 64), Vector2i((i % cols) * 72 + 4, (i / cols) * 72 + 4))
	sheet.save_png(out)
	quit()
