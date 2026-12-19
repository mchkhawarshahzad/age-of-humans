class_name TestFormation
extends RefCounted

## Group move shapes.


func run(a: TestAssertions, session: GameSession) -> void:
	a.section("Formations")
	session.start_new_game(1)
	for kind: int in range(Formation.NAMES.size()):
		var spots: Array[Vector2] = Formation.offsets(kind, 9, Vector2.RIGHT, 20.0)
		a.equal(spots.size(), 9, "%s gives every unit a place" % Formation.NAMES[kind])
		var distinct: Dictionary = {}
		for spot: Vector2 in spots:
			distinct["%d,%d" % [roundi(spot.x), roundi(spot.y)]] = true
		a.check(distinct.size() >= 7, "%s keeps units apart (%d distinct)" % [Formation.NAMES[kind], distinct.size()])
	# A line facing east spreads north-south; a column facing east stretches east-west.
	var line: Array[Vector2] = Formation.offsets(Formation.LINE, 6, Vector2.RIGHT, 20.0)
	var column: Array[Vector2] = Formation.offsets(Formation.COLUMN, 6, Vector2.RIGHT, 20.0)
	a.check(_spread(line, true) > _spread(line, false), "a line facing east is wider north-south than long")
	a.check(_spread(column, false) > _spread(column, true), "a column facing east is longer east-west than wide")
	var wedge: Array[Vector2] = Formation.offsets(Formation.WEDGE, 6, Vector2.RIGHT, 20.0)
	a.check(wedge[0].x > wedge[5].x, "the wedge leads with its point towards the enemy")
	a.equal(Formation.next(Formation.NAMES.size() - 1), 0, "formations cycle")
	# Orders use it.
	var pm: PopulationManager = session.population_manager
	var ids: Array = []
	for node: Villager in pm.get_all_nodes():
		ids.append(node.data.id)
		if ids.size() >= 4:
			break
	pm.formation = Formation.LINE
	a.equal(pm.command_move(ids, Vector2(900, 900)), ids.size(), "a move order in line formation still reaches everyone")
	pm.formation = Formation.SQUARE
	session.start_new_game(1)


static func _spread(points: Array[Vector2], vertical: bool) -> float:
	var low: float = INF
	var high: float = -INF
	for point: Vector2 in points:
		var value: float = point.y if vertical else point.x
		low = minf(low, value)
		high = maxf(high, value)
	return high - low
