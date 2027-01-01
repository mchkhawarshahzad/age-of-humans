class_name Raider
extends Node2D

## Presentation of one hostile raider. MilitarySystem owns all state changes;
## the node only draws itself. It counter-rotates with the camera like villagers.

var id: int = -1
var health: float = 60.0
var max_health: float = 60.0
## "raider" (human) or "wolf" (winter pack animal).
var kind: String = "raider"
## Fighting role (see UnitRoles): decides health, damage, range, speed and counters. "" = plain militia/archer.
var role: String = ""
## Where the unit first walks to (a staging or flanking point) and until when it waits there (military clock).
var approach: Vector2 = Vector2(INF, INF)
var hold_until: float = 0.0
## What the unit goes for: "keep" (default), "workers", "economy".
var focus: String = "keep"
## Nerve, 0..1. Falls when comrades die nearby or the unit is outnumbered; below ROUT_AT it runs.
var morale: float = 1.0
## How well the unit holds its nerve (heavy troops and well-led armies are steadier).
var resolve: float = 1.0
## Military clock time until which the unit is fleeing, and where to.
var routed_until: float = 0.0
var rout_goal: Vector2 = Vector2(INF, INF)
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
const STRUCTURE_HEALTH: Dictionary = {"wall": 200.0, "wallv": 200.0, "gate": 320.0, "gatev": 320.0, "house": 140.0, "woodcutter": 120.0, "farm": 100.0, "quarry": 160.0, "well": 90.0, "barracks": 340.0, "tower": 380.0, "siege": 300.0, "camp": 220.0}
## Side length in pixels, for drawing and for hit testing.
const STRUCTURE_SIZE: Dictionary = {"house": 56.0, "woodcutter": 56.0, "farm": 72.0, "quarry": 72.0, "well": 44.0, "barracks": 76.0, "tower": 52.0, "siege": 76.0, "camp": 80.0}
const STRUCTURE_COLOURS: Dictionary = {
	"house": Color("#b79a6b"), "woodcutter": Color("#8a6a3f"), "farm": Color("#a9b24a"),
	"quarry": Color("#8c8f94"), "well": Color("#6f9cb8"), "barracks": Color("#7a4a3a"), "tower": Color("#7f7a74"), "siege": Color("#5a4636"),
}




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


func set_camera_rotation(radians: float) -> void:
	rotation = radians


func take_damage(amount: float) -> void:
	health = clampf(health - maxf(0.0, amount), 0.0, max_health)


func is_dead() -> bool:
	return health <= 0.0
