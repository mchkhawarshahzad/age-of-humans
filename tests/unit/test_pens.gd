class_name TestPens
extends RefCounted
## Livestock in pens and pastures wander, graze, drink and rest, and shelter in winter and storms.


func run(a: TestAssertions, _session: GameSession) -> void:
	a.section("Livestock behaviour")
	var w: float = 6.0
	var d: float = 5.0
	var root := Node3D.new()
	var herd: Array = []
	for k: int in range(4):
		var animal := Node3D.new()
		animal.position = Vector3((float(k) - 1.5) * 0.9, 0.04, (float(k % 2) - 0.5) * 1.2)
		root.add_child(animal)
		herd.append(PenLife.make(animal, k))
	var seen_states: Dictionary = {}
	var simultaneous_variety: int = 0
	var inside_fence: bool = true
	var closest: float = 99.0
	for step: int in range(3000):  # five minutes of play at 10 fps
		PenLife.tick(herd, 0.1, false, w, d)
		var states: Dictionary = {}
		for animal: Dictionary in herd:
			var node: Node3D = animal["node"]
			seen_states[String(animal["state"])] = true
			states[String(animal["state"])] = true
			if absf(node.position.x) > w * 0.5 or absf(node.position.z) > d * 0.5:
				inside_fence = false
		if states.size() >= 3:
			simultaneous_variety += 1
		for i: int in range(herd.size()):
			for j: int in range(i + 1, herd.size()):
				var pi: Node3D = herd[i]["node"]
				var pj: Node3D = herd[j]["node"]
				if pi.visible and pj.visible:
					closest = minf(closest, Vector2(pi.position.x, pi.position.z).distance_to(Vector2(pj.position.x, pj.position.z)))
	a.check(seen_states.has(PenLife.GRAZE) and seen_states.has(PenLife.WALK) and seen_states.has(PenLife.STAND), "animals graze, walk and stand")
	a.check(seen_states.has(PenLife.REST) and seen_states.has(PenLife.DRINK), "animals rest and drink at the trough")
	a.check(simultaneous_variety > 100, "the herd is never doing the same thing together (%d varied moments)" % simultaneous_variety)
	a.check(inside_fence, "animals stay inside the fence")
	a.check(closest > 0.15, "animals do not stand inside each other (closest %.2f)" % closest)
	# Winter: everyone walks to the shed and goes inside.
	for step: int in range(1800):
		PenLife.tick(herd, 0.1, PenLife.wants_shelter("winter", "clear"), w, d)
	var hidden: int = 0
	for animal: Dictionary in herd:
		if not (animal["node"] as Node3D).visible:
			hidden += 1
	a.equal(hidden, herd.size(), "in winter the whole herd shelters in the shed")
	# Spring: they come back out one after another.
	for step: int in range(900):
		PenLife.tick(herd, 0.1, false, w, d)
	var out: int = 0
	for animal: Dictionary in herd:
		if (animal["node"] as Node3D).visible:
			out += 1
	a.equal(out, herd.size(), "when the weather clears they come out again")
	a.check(PenLife.wants_shelter("autumn", "storm") and PenLife.wants_shelter("spring", "snow"), "storms and snow send animals indoors")
	a.check(not PenLife.wants_shelter("summer", "clear") and not PenLife.wants_shelter("spring", "rain"), "fair weather and ordinary rain keep them out")
	root.free()

	a.section("Apple orchards")
	var built: Dictionary = Models3D.build_building("orchard", Vector2i(3, 3), 1, 0, false)
	var fruit: Node3D = built.get("fruit", null) as Node3D
	a.check(fruit != null, "an orchard carries fruit")
	if fruit != null:
		for season: Array in [["spring", "blossom"], ["summer", "green"], ["autumn", "ripe"], ["winter", ""]]:
			Models3D.set_fruit_season(fruit, String(season[0]))
			var shown: String = ""
			for child: Node in fruit.get_children():
				if (child as Node3D).visible:
					shown = String(child.name)
			a.equal(shown, String(season[1]), "%s shows %s fruit" % [season[0], season[1] if season[1] != "" else "no"])
	var trees: Array[Dictionary] = Models3D._orchard_trees(4.95, 4.95)
	a.check(trees.size() >= 9, "an orchard has rows of trees (%d)" % trees.size())
	var scales: Dictionary = {}
	for tree: Dictionary in trees:
		scales[snappedf(float(tree["scale"]), 0.01)] = true
	a.check(scales.size() >= 3, "no two trees need look alike")
	(built["root"] as Node3D).free()
