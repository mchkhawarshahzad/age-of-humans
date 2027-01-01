extends SceneTree
## Wraps the optimised third-party models in assets/models/packs/ into per-civilization building scenes
## (assets/models/arch/<kind>_<civ>_<tier>.tscn). Scale and yaw only; no geometry is made here.
const PACKS := "res://assets/models/packs/"

func _save(kind: String, civ: String, pack: String, scl: float, yaw_deg: float) -> void:
	var root := Node3D.new(); root.name = kind.capitalize()
	var m: Node3D = (load(PACKS + pack + ".glb") as PackedScene).instantiate()
	m.scale = Vector3.ONE * scl; m.rotation.y = deg_to_rad(yaw_deg)
	root.add_child(m); m.owner = root
	for tier in 3:
		var scene := PackedScene.new(); scene.pack(root)
		print("saved ", kind, civ, tier, ResourceSaver.save(scene, "res://assets/models/arch/%s_%s_%d.tscn" % [kind, civ, tier]))
	root.free()

func _save_plain(id: String, pack: String, scl: float, yaw_deg: float) -> void:
	var root := Node3D.new(); root.name = id.capitalize()
	var m: Node3D = (load(PACKS + pack + ".glb") as PackedScene).instantiate()
	m.scale = Vector3.ONE * scl; m.rotation.y = deg_to_rad(yaw_deg)
	root.add_child(m); m.owner = root
	var scene := PackedScene.new(); scene.pack(root)
	print("saved ", id, ResourceSaver.save(scene, "res://assets/models/%s.tscn" % id))
	root.free()

func _init() -> void:
	var yaw_palace := 0.0
	var yaw_house := 0.0
	for a in OS.get_cmdline_user_args():
		if a.begins_with("palace_yaw="): yaw_palace = float(a.substr(11))
		if a.begins_with("house_yaw="): yaw_house = float(a.substr(10))
	_save("keep", "chinese", "palace", 0.8, yaw_palace)
	_save("house", "indian", "ancient_b", 0.75, yaw_house)
	quit()
