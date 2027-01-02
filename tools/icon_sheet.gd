extends SceneTree

## Renders the live build-menu icons (BuildingIconStudio) of some buildings for all four civilizations into one sheet.
##   xvfb-run -a godot4 --rendering-method gl_compatibility --path . --script tools/icon_sheet.gd -- out=/tmp/sheet.png stage=3
const IDS: Array[String] = ["house", "barracks", "keep", "well", "gate", "bridge", "wall", "tower", "archery_range", "market"]
const CELLS: Dictionary = {"house": Vector2i(2, 2), "barracks": Vector2i(3, 3), "keep": Vector2i(3, 3), "well": Vector2i(2, 2), "gate": Vector2i(4, 1),
	"bridge": Vector2i(2, 2), "wall": Vector2i(1, 1), "tower": Vector2i(2, 2), "archery_range": Vector2i(3, 2), "market": Vector2i(3, 3)}
var _studio: BuildingIconStudio = null
var _frames: int = 0
var _out: String = "/tmp/icon_sheet.png"
var _stage: int = 3
var _level: int = 1
var _asked: bool = false


func _initialize() -> void:
	for a: String in OS.get_cmdline_user_args():
		if a.begins_with("out="):
			_out = a.substr(4)
		elif a.begins_with("level="):
			_level = int(a.substr(6))
		elif a.begins_with("stage="):
			_stage = int(a.substr(6))
	root.size = Vector2i(1700, 700)
	_studio = BuildingIconStudio.new()
	root.add_child(_studio)


func _process(_d: float) -> bool:
	_frames += 1
	if _frames == 3 and not _asked:
		_asked = true
		for civ: String in Civilizations.ids():
			for id: String in IDS:
				_studio.request(id, CELLS[id], civ, _stage, _level)
	if _asked and _frames > 20 and _studio._queue.is_empty() and not _studio._busy:
		var size: int = BuildingIconStudio.SIZE
		var sheet := Image.create(size * IDS.size(), size * 4, false, Image.FORMAT_RGBA8)
		sheet.fill(Color("#3a3228"))
		var row: int = 0
		for civ: String in Civilizations.ids():
			var col: int = 0
			for id: String in IDS:
				var t: Texture2D = _studio.cached(id, civ, _stage, _level)
				print("ICON ", civ, " ", id, " ", t != null)
				if t != null:
					sheet.blend_rect(t.get_image(), Rect2i(0, 0, size, size), Vector2i(col * size, row * size))
				col += 1
			row += 1
		sheet.save_png(_out)
		quit()
		return true
	return false
