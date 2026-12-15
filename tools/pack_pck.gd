extends SceneTree

## Creates a Linux-runnable PCK from the project source without requiring the
## Godot editor. Run with the custom 4.8 template binary:
##   godot --headless --path . --script res://tools/pack_pck.gd
##
## The generated PCK is ignored by Git. It is loaded by a Godot 4.8 runtime:
##   godot --main-pack build/age-of-humans.pck

var project_root: String = ProjectSettings.globalize_path("res://").trim_suffix("/")
var output: String = project_root.path_join("build/age-of-humans.pck")

const EXCLUDED_TOP_LEVEL = [
	".git",
	"build",
	"logs",
	".venv",
	"__pycache__",
]

const INCLUDED_DOT_GODOT = [
	"res://.godot/global_script_class_cache.cfg",
]


func _initialize() -> void:
	call_deferred("_pack")


func _pack() -> void:
	for included: String in INCLUDED_DOT_GODOT:
		if not FileAccess.file_exists(project_root + "/" + included.substr(6)):
			printerr("Missing global script cache. Run: python3 tools/prepare_headless_cache.py")
			quit(1)
			return
	DirAccess.make_dir_recursive_absolute(project_root + "/build")
	var packer := PCKPacker.new()
	var result: Error = packer.pck_start(output, 32)
	if result != OK:
		printerr("PCKPacker start failed: ", result)
		quit(1)
		return
	var count: int = 0
	for relative_path: String in _collect_files(project_root):
		var source_path: String = project_root + "/" + relative_path
		var target_path: String = "res://" + relative_path
		result = packer.add_file(target_path, source_path)
		if result != OK:
			printerr("PCKPacker add failed for ", target_path, ": ", result)
			quit(1)
			return
		count += 1
	result = packer.flush(false)
	if result != OK:
		printerr("PCKPacker flush failed: ", result)
		quit(1)
		return
	print("Packed ", count, " files into ", output)
	quit(0)


func _collect_files(directory_path: String) -> PackedStringArray:
	var result: PackedStringArray = PackedStringArray()
	var directory: DirAccess = DirAccess.open(directory_path)
	if directory == null:
		return result
	# Hidden entries are skipped by default, including the required .godot
	# cache. Only inspect hidden entries at the root and whitelist that cache.
	if directory_path == project_root:
		directory.include_hidden = true
	directory.list_dir_begin()
	var entry: String = directory.get_next()
	while entry != "":
		if entry.begins_with("."):
			if entry == ".godot":
				for included: String in INCLUDED_DOT_GODOT:
					var relative: String = included.substr(6)
					if FileAccess.file_exists(project_root + "/" + relative):
						result.append(relative)
			entry = directory.get_next()
			continue
		if EXCLUDED_TOP_LEVEL.has(entry):
			entry = directory.get_next()
			continue
		var full_path: String = directory_path.path_join(entry)
		if directory.current_is_dir():
			var children: PackedStringArray = _collect_files(full_path)
			for child: String in children:
				result.append(entry + "/" + child)
		else:
			if (
				entry.ends_with(".tmp")
				or entry.ends_with(".bak")
				or entry.ends_with(".gd.uid")
				or entry.ends_with(".import")
			):
				entry = directory.get_next()
				continue
			result.append(entry)
		entry = directory.get_next()
	directory.list_dir_end()
	return result
