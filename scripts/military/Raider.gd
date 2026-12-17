class_name Raider
extends Node2D

## Presentation of one hostile raider. MilitarySystem owns all state changes;
## the node only draws itself. It counter-rotates with the camera like villagers.

var id: int = -1
var health: float = 60.0
var max_health: float = 60.0
## "raider" (human) or "wolf" (winter pack animal).
var kind: String = "raider"
## 0..1 for a rival structure still being built (1 = finished).
var build_progress: float = 1.0
## Strength multiplier for rival towers (grows with the lord's tier).
var power: float = 1.0
## Rival garrison: where a defender stands guard, and whether an archer stands on a wall.
var home: Vector2 = Vector2.ZERO
var on_wall: bool = false
## Height (3D units) of the wall walk or tower top an archer stands on.
var perch: float = 3.3
## Seconds left of a sally: the defender chases further and leaves its post.
var sally: float = 0.0
## True while a rival gate stands open for a sally.
var gate_open: bool = false
## Rival peasants: "build", "wood", "stone", "food" or "idle"; where the goods are dropped; work state.
var job: String = "idle"
var depot: Vector2 = Vector2.ZERO
var work_timer: float = 0.0
var carrying: bool = false
var working: bool = false
## Seconds a peasant keeps running after seeing a soldier.
var fear: float = 0.0
## The building or wall piece a repairing peasant looks after (enemy id).
## Palisade crossing for peasants: wall centre, and the two sides of the standing gate (INF = none).
var wall_centre: Vector2 = Vector2(INF, INF)
var gate_inner: Vector2 = Vector2(INF, INF)
var gate_outer: Vector2 = Vector2(INF, INF)
## Border raiders: ids of enemy structures they are sent to burn (empty = march on the player).
var strike_ids: Array[int] = []
## Scouts walk to unexplored ground instead of attacking (INF = not scouting).
var scout_goal: Vector2 = Vector2(INF, INF)
## Where the border raiders came from (their lord's fort), so its own garrison leaves them alone.
var strike_from: Vector2 = Vector2.ZERO
var repair_target: int = -1

## Rival base buildings are enemies of kind "r_<type>"; they never move.
const STRUCTURE_HEALTH: Dictionary = {"wall": 200.0, "wallv": 200.0, "gate": 320.0, "gatev": 320.0, "house": 140.0, "woodcutter": 120.0, "farm": 100.0, "quarry": 160.0, "barracks": 340.0, "tower": 380.0, "siege": 300.0}
## Side length in pixels, for drawing and for hit testing.
const STRUCTURE_SIZE: Dictionary = {"house": 56.0, "woodcutter": 56.0, "farm": 72.0, "quarry": 72.0, "barracks": 76.0, "tower": 52.0, "siege": 76.0}
const STRUCTURE_COLOURS: Dictionary = {
	"house": Color("#b79a6b"), "woodcutter": Color("#8a6a3f"), "farm": Color("#a9b24a"),
	"quarry": Color("#8c8f94"), "barracks": Color("#7a4a3a"), "tower": Color("#7f7a74"), "siege": Color("#5a4636"),
}


var _walk := WalkCycle.new()


func is_structure() -> bool:
	return kind == "fort" or kind.begins_with("r_")


func is_wall() -> bool:
	return ["r_wall", "r_wallv", "r_gate", "r_gatev"].has(kind)


func structure_type() -> String:
	return kind.substr(2) if kind.begins_with("r_") else ""


static func structure_health(structure_kind: String) -> float:
	return float(STRUCTURE_HEALTH.get(structure_kind.substr(2), 150.0))


## Radius within which a click or a soldier's blow counts as hitting this.
## Defenders and wall archers hold their post instead of marching on the keep.
func is_garrison() -> bool:
	return kind == "defender" or kind == "wall_archer" or kind == "peasant" or kind == "caravan"


func is_siege() -> bool:
	return kind == "ram" or kind == "catapult"


func hit_radius() -> float:
	if is_siege():
		return 16.0
	if kind == "fort":
		return 60.0
	if is_wall():
		return 30.0
	if kind.begins_with("r_"):
		return float(STRUCTURE_SIZE.get(structure_type(), 50.0)) * 0.5
	return 0.0


func _process(_delta: float) -> void:
	if _walk.update(global_position, rotation):
		queue_redraw()


func set_camera_rotation(radians: float) -> void:
	rotation = radians
	queue_redraw()


func take_damage(amount: float) -> void:
	health = clampf(health - maxf(0.0, amount), 0.0, max_health)
	queue_redraw()


func is_dead() -> bool:
	return health <= 0.0


func _draw_wolf() -> void:
	draw_circle(Vector2(1.5, 5.0), 9.0, Color(0.05, 0.05, 0.05, 0.35))
	_walk.apply(self)
	draw_rect(Rect2(-9.0, -3.0, 16.0, 8.0), Color("#5d5f66"))
	draw_rect(Rect2(6.0, -6.0, 7.0, 6.0), Color("#6d7078"))
	draw_rect(Rect2(11.0, -4.0, 4.0, 2.5), Color("#3b3d42"))
	draw_rect(Rect2(-12.0, -2.0, 4.0, 2.0), Color("#4b4d54"))
	draw_rect(Rect2(-7.0, 4.0, 2.5, 5.0), Color("#44464c"))
	draw_rect(Rect2(3.0, 4.0, 2.5, 5.0), Color("#44464c"))
	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
	if health < max_health:
		draw_rect(Rect2(-8.0, -14.0, 16.0, 3.0), Color("#2a1210"))
		draw_rect(Rect2(-8.0, -14.0, 16.0 * (health / maxf(1.0, max_health)), 3.0), Color("#d9534f"))


func _draw_fort() -> void:
	draw_rect(Rect2(-60.0, -34.0, 120.0, 80.0), Color(0.05, 0.05, 0.05, 0.3))
	draw_rect(Rect2(-56.0, -44.0, 112.0, 76.0), Color("#6b625a"))
	draw_rect(Rect2(-56.0, -44.0, 112.0, 10.0), Color("#8a8076"))
	for tower_x: float in [-62.0, 44.0]:
		draw_rect(Rect2(tower_x, -66.0, 18.0, 62.0), Color("#7a7066"))
		draw_rect(Rect2(tower_x - 2.0, -70.0, 22.0, 8.0), Color("#5a524a"))
	draw_rect(Rect2(-14.0, -22.0, 28.0, 54.0), Color("#3a2a20"))
	draw_rect(Rect2(-1.0, -110.0, 2.0, 44.0), Color("#3a2a20"))
	draw_rect(Rect2(1.0, -110.0, 24.0, 14.0), Color("#a02a24"))
	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
	draw_rect(Rect2(-50.0, -120.0, 100.0, 7.0), Color("#2a1210"))
	draw_rect(Rect2(-50.0, -120.0, 100.0 * (health / maxf(1.0, max_health)), 7.0), Color("#d9534f"))


func _draw_wall() -> void:
	var vertical: bool = kind.ends_with("v")
	var gate: bool = kind.begins_with("r_gate")
	var extent := Vector2(20.0, 64.0) if vertical else Vector2(64.0, 20.0)
	var built: float = clampf(build_progress, 0.2, 1.0)
	var rect := Rect2(-extent * 0.5, extent)
	draw_rect(Rect2(rect.position + Vector2(2.0, 4.0), extent), Color(0.05, 0.05, 0.05, 0.3))
	draw_rect(Rect2(rect.position + Vector2(0.0, extent.y * (1.0 - built) if vertical else 0.0), Vector2(extent.x, extent.y * built if vertical else extent.y)), Color("#7a6a52") if gate else Color("#8a8278"))
	if gate and gate_open:
		var leaf := Vector2(8.0, 30.0) if vertical else Vector2(30.0, 8.0)
		draw_rect(Rect2(-extent * 0.5 - Vector2(2.0, 2.0) + Vector2(0.0, 0.0), leaf), Color("#6a4a2e"))
		draw_rect(Rect2(extent * 0.5 - leaf + Vector2(2.0, 2.0), leaf), Color("#6a4a2e"))
		draw_rect(Rect2(-extent * 0.5, extent), Color(0.2, 0.15, 0.1, 0.0), false, 1.0)
	elif gate:
		var door := Rect2(Vector2(-7.0, -22.0), Vector2(14.0, 44.0)) if vertical else Rect2(Vector2(-22.0, -7.0), Vector2(44.0, 14.0))
		draw_rect(door, Color("#3a2a20"))
		draw_rect(Rect2(-extent * 0.5 - Vector2(2.0, 2.0), extent + Vector2(4.0, 4.0)), Color("#a02a24"), false, 2.0)
	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
	if health < max_health:
		draw_rect(Rect2(-16.0, -22.0, 32.0, 4.0), Color("#2a1210"))
		draw_rect(Rect2(-16.0, -22.0, 32.0 * (health / maxf(1.0, max_health)), 4.0), Color("#d9534f"))


func _draw_structure() -> void:
	if is_wall():
		_draw_wall()
		return
	var type: String = structure_type()
	var size: float = float(STRUCTURE_SIZE.get(type, 50.0))
	var half: float = size * 0.5
	var body: Color = STRUCTURE_COLOURS.get(type, Color("#888888"))
	var built: float = clampf(build_progress, 0.15, 1.0)
	draw_rect(Rect2(-half + 3.0, -half + 6.0, size, size), Color(0.05, 0.05, 0.05, 0.3))
	draw_rect(Rect2(-half, -half * built, size, size * 0.5 + half * built), body.darkened(0.25 if build_progress < 1.0 else 0.0))
	if type == "tower":
		draw_rect(Rect2(-half - 3.0, -half * built - 6.0, size + 6.0, 8.0), body.lightened(0.25))
	elif type == "farm":
		for row: int in range(4):
			draw_rect(Rect2(-half + 6.0, -half + 8.0 + float(row) * 18.0, size - 12.0, 6.0), Color("#6f8a2e"))
	elif type != "quarry":
		draw_rect(Rect2(-half - 3.0, -half * built - 8.0, size + 6.0, 12.0), Color("#8a3a2e"))
	draw_rect(Rect2(half - 12.0, -half * built - 26.0, 2.0, 26.0), Color("#3a2a20"))
	draw_rect(Rect2(half - 10.0, -half * built - 26.0, 12.0, 8.0), Color("#a02a24"))
	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
	if health < max_health or build_progress < 1.0:
		draw_rect(Rect2(-half, half + 4.0, size, 5.0), Color("#2a1210"))
		draw_rect(Rect2(-half, half + 4.0, size * (health / maxf(1.0, max_health)), 5.0), Color("#d9534f"))


func _draw_siege() -> void:
	draw_circle(Vector2(2.0, 8.0), 15.0, Color(0.05, 0.05, 0.05, 0.3))
	var wood := Color("#7a5a38")
	var dark := Color("#4a3622")
	if kind == "ram":
		draw_rect(Rect2(-16.0, -4.0, 32.0, 10.0), wood)
		draw_rect(Rect2(-16.0, -12.0, 32.0, 8.0), Color("#6a4a2e"))
		draw_rect(Rect2(14.0, -7.0, 8.0, 8.0), Color("#9a9ea4"))
		draw_circle(Vector2(-10.0, 8.0), 4.0, dark)
		draw_circle(Vector2(8.0, 8.0), 4.0, dark)
	else:
		draw_rect(Rect2(-14.0, -2.0, 28.0, 8.0), wood)
		draw_line(Vector2(-12.0, -2.0), Vector2(10.0, -22.0), dark, 3.0)
		draw_circle(Vector2(10.0, -22.0), 4.0, Color("#6b6b6b"))
		draw_rect(Rect2(-4.0, -12.0, 3.0, 10.0), dark)
		draw_circle(Vector2(-9.0, 8.0), 4.0, dark)
		draw_circle(Vector2(9.0, 8.0), 4.0, dark)
	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
	if health < max_health:
		draw_rect(Rect2(-14.0, -30.0, 28.0, 4.0), Color("#2a1210"))
		draw_rect(Rect2(-14.0, -30.0, 28.0 * (health / maxf(1.0, max_health)), 4.0), Color("#d9534f"))


func _draw_peasant() -> void:
	draw_circle(Vector2(1.5, 5.0), 8.0, Color(0.05, 0.05, 0.05, 0.35))
	var art: Texture2D = CharacterSprites.sprite("villager")
	_walk.apply(self)
	if art != null:
		draw_texture_rect(art, Rect2(-20.0, -34.0, 40.0, 44.0), false)
	else:
		draw_circle(Vector2(0.0, -4.0), 6.0, Color("#b59a54"))
	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
	if carrying:
		draw_rect(Rect2(-5.0, -12.0, 10.0, 6.0), Color("#8a6a3f") if job == "wood" else Color("#9a9a94") if job == "stone" else Color("#d4b95a"))
	if health < max_health:
		draw_rect(Rect2(-8.0, -40.0, 16.0, 3.0), Color("#2a1210"))
		draw_rect(Rect2(-8.0, -40.0, 16.0 * (health / maxf(1.0, max_health)), 3.0), Color("#d9534f"))


func _draw() -> void:
	if kind == "peasant" or kind == "caravan":
		_draw_peasant()
		return
	if is_siege():
		_draw_siege()
		return
	if kind.begins_with("r_"):
		_draw_structure()
		return
	if kind == "fort":
		_draw_fort()
		return
	if kind == "wolf":
		_draw_wolf()
		return
	draw_circle(Vector2(1.5, 5.0), 8.0, Color(0.05, 0.05, 0.05, 0.35))
	var art: Texture2D = CharacterSprites.sprite("raider")
	_walk.apply(self)
	if art != null:
		draw_texture_rect(art, Rect2(-20.0, -34.0, 40.0, 44.0), false)
		draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
		if health < max_health:
			draw_rect(Rect2(-8.0, -40.0, 16.0, 3.0), Color("#2a1210"))
			draw_rect(Rect2(-8.0, -40.0, 16.0 * (health / maxf(1.0, max_health)), 3.0), Color("#d9534f"))
		return
	# Dark red tunic, iron cap and an axe, readable against grass at default zoom.
	draw_rect(Rect2(-5.5, -1.5, 11.0, 9.0), Color("#3a1d1b"))
	draw_rect(Rect2(-4.5, -1.5, 9.0, 7.5), Color("#7a2b25"))
	draw_rect(Rect2(-5.0, 3.5, 10.0, 1.5), Color("#2b2320"))
	draw_rect(Rect2(-4.5, 6.0 + _walk.foot(-1), 3.5, 3.0), Color("#2b2320"))
	draw_rect(Rect2(1.0, 6.0 + _walk.foot(1), 3.5, 3.0), Color("#2b2320"))
	draw_circle(Vector2(0.0, -6.0), 4.5, Color("#c79a78"))
	draw_rect(Rect2(-4.5, -10.5, 9.0, 4.0), Color("#4a4d52"))
	draw_line(Vector2(7.0, -8.0), Vector2(7.0, 8.0), Color("#6b4a2e"), 2.0)
	draw_rect(Rect2(7.0, -9.0, 5.0, 5.0), Color("#b8bcc2"))
	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
	if health < max_health:
		var width: float = 16.0
		draw_rect(Rect2(-width * 0.5, -17.0, width, 3.0), Color("#2a1210"))
		draw_rect(
			Rect2(-width * 0.5, -17.0, width * (health / maxf(1.0, max_health)), 3.0),
			Color("#d9534f")
		)
