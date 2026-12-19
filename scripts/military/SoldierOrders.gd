class_name SoldierOrders
extends RefCounted
## Standing orders of the player's soldiers: combat stance, the post they hold, and group routes
## (patrols and attack-moves). Pure data plus bookkeeping; MilitarySystem acts on it every tick.

const AGGRESSIVE: int = 0
const DEFENSIVE: int = 1
const STAND_GROUND: int = 2
const PASSIVE: int = 3
const HOLD: int = 4
const NAMES: Array[String] = ["Aggressive", "Defensive", "Stand ground", "Passive", "Hold position"]
const HINTS: Array[String] = [
	"Aggressive: attack anything nearby and chase it a long way, then return to post.",
	"Defensive: defend the post; fight enemies close to it and do not chase far.",
	"Stand ground: stay put and shoot or strike whatever comes within weapon range.",
	"Passive: never start a fight; keep following movement orders.",
	"Hold position: keep this exact spot; only hit enemies already within reach.",
]
const DEFAULT_STANCE: int = DEFENSIVE

const PATROL: String = "patrol"
const ATTACK_MOVE: String = "attack_move"

var stances: Dictionary = {}  ## soldier id -> stance
var anchors: Dictionary = {}  ## soldier id -> Vector2 post
## group id -> {"kind", "ids": Array, "points": Array[Vector2], "index": int}
var routes: Dictionary = {}
var route_of: Dictionary = {}  ## soldier id -> group id
var _next_group: int = 1


func reset() -> void:
	stances.clear()
	anchors.clear()
	routes.clear()
	route_of.clear()
	_next_group = 1


func stance_of(soldier_id: int) -> int:
	return int(stances.get(soldier_id, DEFAULT_STANCE))


func set_stance(ids: Array, stance: int) -> void:
	for value: Variant in ids:
		stances[int(value)] = clampi(stance, AGGRESSIVE, HOLD)


func on_route(soldier_id: int) -> bool:
	return route_of.has(soldier_id)


func route_of_soldier(soldier_id: int) -> Dictionary:
	return routes.get(int(route_of.get(soldier_id, -1)), {}) as Dictionary


## Starts a patrol or attack-move for a group; members leave any route they were on.
func start_route(kind: String, ids: Array, points: Array[Vector2]) -> int:
	if ids.is_empty() or points.is_empty():
		return -1
	leave_routes(ids)
	var group: int = _next_group
	_next_group += 1
	var members: Array = []
	for value: Variant in ids:
		members.append(int(value))
		route_of[int(value)] = group
	routes[group] = {"kind": kind, "ids": members, "points": points.duplicate(), "index": 0}
	return group


## Takes soldiers off their routes (a direct order, a stop, death); empty routes disappear.
func leave_routes(ids: Array) -> void:
	for value: Variant in ids:
		var id: int = int(value)
		var group: int = int(route_of.get(id, -1))
		route_of.erase(id)
		if not routes.has(group):
			continue
		(routes[group]["ids"] as Array).erase(id)
		if (routes[group]["ids"] as Array).is_empty():
			routes.erase(group)


func forget(soldier_id: int) -> void:
	stances.erase(soldier_id)
	anchors.erase(soldier_id)
	leave_routes([soldier_id])


func serialize() -> Dictionary:
	var saved_routes: Array = []
	for group: Variant in routes.keys():
		var r: Dictionary = routes[group]
		var pts: Array = []
		for p: Variant in r["points"] as Array:
			pts.append([(p as Vector2).x, (p as Vector2).y])
		saved_routes.append({"kind": r["kind"], "ids": (r["ids"] as Array).duplicate(), "points": pts, "index": int(r["index"])})
	var saved_anchors: Dictionary = {}
	for id: Variant in anchors.keys():
		saved_anchors[str(id)] = [(anchors[id] as Vector2).x, (anchors[id] as Vector2).y]
	var saved_stances: Dictionary = {}
	for id: Variant in stances.keys():
		saved_stances[str(id)] = int(stances[id])
	return {"stances": saved_stances, "anchors": saved_anchors, "routes": saved_routes}


func restore(state: Dictionary) -> void:
	reset()
	var s: Variant = state.get("stances", {})
	if typeof(s) == TYPE_DICTIONARY:
		for key: Variant in (s as Dictionary).keys():
			stances[int(key)] = clampi(int((s as Dictionary)[key]), AGGRESSIVE, HOLD)
	var a: Variant = state.get("anchors", {})
	if typeof(a) == TYPE_DICTIONARY:
		for key: Variant in (a as Dictionary).keys():
			var pair: Variant = (a as Dictionary)[key]
			if typeof(pair) == TYPE_ARRAY and (pair as Array).size() == 2:
				anchors[int(key)] = Vector2(float(pair[0]), float(pair[1]))
	var rs: Variant = state.get("routes", [])
	if typeof(rs) == TYPE_ARRAY:
		for entry: Variant in rs:
			if typeof(entry) != TYPE_DICTIONARY:
				continue
			var points: Array[Vector2] = []
			for p: Variant in (entry as Dictionary).get("points", []) as Array:
				if typeof(p) == TYPE_ARRAY and (p as Array).size() == 2:
					points.append(Vector2(float(p[0]), float(p[1])))
			var group: int = start_route(String((entry as Dictionary).get("kind", PATROL)), (entry as Dictionary).get("ids", []) as Array, points)
			if group >= 0:
				routes[group]["index"] = clampi(int((entry as Dictionary).get("index", 0)), 0, maxi(0, points.size() - 1))
