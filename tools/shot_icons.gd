extends SceneTree
## Renders the build-menu icons of some buildings for some civilizations and ages into one contact sheet:
##   xvfb-run -a godot4 --rendering-method gl_compatibility --path . --script tools/shot_icons.gd -- out=/abs/file.png ids=house,well civs=chinese,mongol stage=2
var n := 0
var studio: BuildingIconStudio
var ids: PackedStringArray = ["house"]
var civs: PackedStringArray = ["chinese", "mongol", "turkish", "indian"]
var stages: PackedStringArray = ["2"]
var out := "/tmp/icons.png"
var defs := {}
func _process(_d) -> bool:
	n += 1
	if n == 1:
		for a in OS.get_cmdline_user_args():
			if a.begins_with("out="): out = a.substr(4)
			if a.begins_with("ids="): ids = a.substr(4).split(",")
			if a.begins_with("civs="): civs = a.substr(5).split(",")
			if a.begins_with("stage="): stages = a.substr(6).split(",")
		var data: Variant = JSON.parse_string(FileAccess.get_file_as_string("res://data/buildings/buildings.json"))
		var list: Array = data if data is Array else data["buildings"]
		for b in list:
			defs[b["id"]] = Vector2i(int(b["footprint"][0]), int(b["footprint"][1]))
		studio = BuildingIconStudio.new(); root.add_child(studio)
	if n == 3:
		for stage in stages:
			for civ in civs:
				for id in ids:
					var cells: Vector2i = defs.get(id, Vector2i(2, 2))
					if id in ["road", "bridge", "moat"]: cells = Vector2i(2, 2)
					studio.request(id, cells, civ, int(stage), 1)
	if n > 3 and n % 20 == 0:
		var all := true
		for stage in stages:
			for civ in civs:
				for id in ids:
					if studio.cached(id, civ, int(stage), 1) == null: all = false
		if all or n > 400:
			var cols: int = ids.size()
			var rows: int = civs.size() * stages.size()
			var sheet := Image.create(cols * 160, rows * 160, false, Image.FORMAT_RGBA8)
			sheet.fill(Color("#2a2016"))
			var r := 0
			for stage in stages:
				for civ in civs:
					var c := 0
					for id in ids:
						var tex: Texture2D = studio.cached(id, civ, int(stage), 1)
						if tex != null:
							var img: Image = tex.get_image(); img.convert(Image.FORMAT_RGBA8)
							sheet.blend_rect(img, Rect2i(0, 0, 160, 160), Vector2i(c * 160, r * 160))
						c += 1
					r += 1
			sheet.save_png(out)
			print("ICONS saved ", out)
			quit(); return true
	return false
