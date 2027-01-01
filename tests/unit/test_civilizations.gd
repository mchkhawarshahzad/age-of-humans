class_name TestCivilizations
extends RefCounted

## Civilization catalogue, architecture shells per civilization and stage, rival civilizations,
## research for rival lords, saving and loading.


func run(a: TestAssertions, session: GameSession) -> void:
	session.start_new_game(4242)
	_test_catalogue(a)
	_test_architecture(a)
	_test_authored_houses(a)
	_test_outfits(a)
	_test_slope(a, session)
	_test_session(a, session)
	_test_rivals(a, session)
	session.start_new_game(1)


func _test_catalogue(a: TestAssertions) -> void:
	a.section("Civilization catalogue")
	var ids: Array[String] = Civilizations.ids()
	a.check(ids.size() >= 4, "at least four civilizations are defined")
	for id: String in ids:
		a.check(Civilizations.display_name(id) != id, "%s has a display name" % id)
		a.check(not Civilizations.ai_plan(id).is_empty(), "%s has an AI plan" % id)
	a.equal(Civilizations.stage_for_age(9), 4, "stages clamp to the last")
	a.equal(Civilizations.stage_for_day(41), 2, "a rival's stage is one per 20 days")
	var seen: Dictionary = {}
	for i: int in range(3):
		var rival: String = Civilizations.rival_civ("chinese", i)
		a.check(rival != "chinese", "rival %d is not the player's civilization" % i)
		seen[rival] = true
	a.equal(seen.size(), 3, "three rivals get three different civilizations")
	a.equal(Civilizations.info("nonsense").get("id", ""), Civilizations.DEFAULT_ID, "an unknown id falls back to the default")


func _test_architecture(a: TestAssertions) -> void:
	a.section("Architecture differs by civilization and by stage")
	var signatures: Dictionary = {}
	for civ: String in Civilizations.ids():
		for id: String in ["house", "keep", "tower", "barracks", "storage", "market", "chapel", "tech_center", "wall", "gate", "smithy"]:
			var cells: Vector2i = Vector2i(3, 3) if id == "keep" or id == "barracks" else Vector2i(2, 2)
			if id == "gate":
				cells = Vector2i(4, 1)
			if id == "wall":
				cells = Vector2i(1, 1)
			var built: Dictionary = Models3D.build_building(id, cells, 1, 0, false, -1, civ, 2)
			var root: Node3D = built.get("root") as Node3D
			a.check(root != null and root.get_child_count() > 0, "%s %s has a model" % [civ, id])
			if root == null:
				continue
			var mesh: MeshInstance3D = root.get_child(0) as MeshInstance3D
			if mesh != null and mesh.mesh != null:
				var key: String = id
				var shape: String = "%d:%s" % [mesh.mesh.get_faces().size(), str(mesh.get_aabb().size)]
				if not signatures.has(key):
					signatures[key] = {}
				signatures[key][shape] = true
	for id: String in ["house", "keep", "tower", "barracks", "chapel", "market"]:
		a.equal((signatures[id] as Dictionary).size(), Civilizations.ids().size(), "%s has a different shape in every civilization" % id)
	var sizes: Dictionary = {}
	for stage: int in range(Civilizations.STAGES):
		var node: Node3D = Models3D.build_building("house", Vector2i(2, 2), 1, 0, false, -1, "indian", stage).get("root") as Node3D
		var house_mesh: MeshInstance3D = node.get_child(0) as MeshInstance3D
		sizes[house_mesh.mesh.get_faces().size()] = true
	a.check(sizes.size() >= 3, "a house grows through the stages (%d distinct meshes)" % sizes.size())
	for annex_id: String in ["farm", "orchard", "pasture", "sheep_pen", "gate"]:
		var annex_cells: Vector2i = Vector2i(4, 1) if annex_id == "gate" else Vector2i(3, 3)
		var seen_shapes: Dictionary = {}
		for civ: String in Civilizations.ids():
			var annex_built: Dictionary = Models3D.build_building(annex_id, annex_cells, 1, 0, false, -1, civ, 2)
			var annex_root: Node3D = annex_built.get("root") as Node3D
			var faces: int = 0
			for child: Node in annex_root.get_children():
				var mi: MeshInstance3D = child as MeshInstance3D
				if mi != null and mi.mesh != null:
					faces += mi.mesh.get_faces().size()
				elif child.name.begins_with("Annex"):
					for inner: Node in child.get_children():
						if inner is MeshInstance3D and (inner as MeshInstance3D).mesh != null:
							faces += (inner as MeshInstance3D).mesh.get_faces().size()
			seen_shapes[faces] = true
			if annex_id == "gate":
				a.check(annex_built.get("leaves") != null, "%s gate keeps its swinging leaves" % civ)
		a.equal(seen_shapes.size(), Civilizations.ids().size(), "%s is built differently in every civilization" % annex_id)
	a.equal(Models3D.damage_geometry(Vector2i(2, 2), 4.0, 0.0, 1).get_child_count(), 0, "an undamaged roof gets no damage geometry")
	var light_damage: Node3D = Models3D.damage_geometry(Vector2i(2, 2), 4.0, 0.25, 1)
	var heavy_damage: Node3D = Models3D.damage_geometry(Vector2i(2, 2), 4.0, 1.0, 1)
	a.check(light_damage.get_child_count() == 1 and heavy_damage.get_child_count() == 1, "damage is one mesh")
	a.check((heavy_damage.get_child(0) as MeshInstance3D).mesh.get_faces().size() > (light_damage.get_child(0) as MeshInstance3D).mesh.get_faces().size(), "a wrecked roof has more broken geometry than a scorched one")
	for infra_id: String in ["well", "platform", "moat", "road", "bridge"]:
		var infra_shapes: Dictionary = {}
		for civ_id: String in Civilizations.ids():
			var infra: Dictionary = Models3D.build_building(infra_id, Vector2i(2, 2), 1, 0, false, -1, civ_id, 4)
			infra_shapes[_face_count(infra["root"] as Node3D)] = true
		a.equal(infra_shapes.size(), Civilizations.ids().size(), "%s is built differently in every civilization" % infra_id)
	for form_ids: Array in [["storage", "granary", "warehouse"], ["market", "trading_post", "merchant_house", "tavern"], ["barracks", "archery_range", "stable", "armory"], ["woodcutter", "quarry", "iron_mine", "gold_mine", "fishing_hut", "hunting_lodge", "shipyard", "dock", "bakery", "smithy", "siege_workshop"]]:
		var type_shapes: Dictionary = {}
		for type_id: Variant in form_ids:
			var shell: Node3D = ArchitectureKit.build(String(type_id), Vector2i(2, 2), "turkish", 2)
			type_shapes[_face_count(shell)] = true
			shell.free()
		a.check(type_shapes.size() >= form_ids.size() - 1, "far-distance shells of %s differ between building types" % [form_ids])
	var english_texts: Dictionary = {}
	for civ_id: String in Civilizations.ids():
		for key: String in ["name", "epithet", "description", "bonus_text"]:
			a.check(not Civilizations.localized(civ_id, key).is_empty(), "%s has a %s" % [civ_id, key])
			english_texts[Civilizations.localized(civ_id, key)] = true
	a.equal(english_texts.size(), Civilizations.ids().size() * 4, "every civilization text is its own")
	var catalog: Dictionary = (JSON.parse_string(FileAccess.get_file_as_string("res://localization/strings.es.json")) as Dictionary)["strings"] as Dictionary
	for civ_id: String in Civilizations.ids():
		for key: String in ["name", "epithet", "description", "bonus_text"]:
			var english: String = String(Civilizations.info(civ_id).get(key, ""))
			a.check(catalog.has("t:" + english) and String(catalog["t:" + english]) != english, "%s %s is translated to Spanish" % [civ_id, key])
	for trade: String in ["farmer", "woodcutter", "builder", "stone_miner"]:
		var woman: Dictionary = Models3D.build_person(trade, 3)
		var man: Dictionary = Models3D.build_person(trade, 1)
		a.check(bool(woman.get("female", false)), "every third %s is a woman" % trade)
		a.check(not bool(man.get("female", true)), "other %ss are men" % trade)
		(woman["root"] as Node3D).free()
		(man["root"] as Node3D).free()
	var soldier_woman: Dictionary = Models3D.build_person("soldier", 3)
	a.check(not bool(soldier_woman.get("female", true)), "soldiers stay as they are")
	(soldier_woman["root"] as Node3D).free()
	var icon_keys: Dictionary = {}
	for civ_id: String in Civilizations.ids():
		for icon_stage: int in range(Civilizations.STAGES):
			icon_keys[BuildingIconStudio.key_of("house", civ_id, icon_stage, 1)] = true
	a.equal(icon_keys.size(), Civilizations.ids().size() * Civilizations.STAGES, "a building icon is kept per civilization and age")
	a.check(BuildingIconStudio.key_of("tower", "chinese", 2, 1) != BuildingIconStudio.key_of("tower", "chinese", 2, 2), "an upgraded building gets its own icon")
	var road_cells: Dictionary = {}
	for road_x: int in range(0, 6):
		road_cells[Vector2i(road_x, 2 + (road_x / 3))] = true
	var ground_fn := func(_x: float, _z: float) -> float: return 0.0
	var road_mesh: ArrayMesh = RoadRibbon.build(road_cells, ground_fn, "cobble", Color("#a8a49a"), 1, Vector2i(0, 0), Vector2i(8, 8))
	a.check(road_mesh != null and road_mesh.get_aabb().size.x > 8.0, "a run of road cells becomes one continuous road surface")
	a.check(RoadRibbon.build({}, ground_fn, "dirt", Color.WHITE, 1, Vector2i.ZERO, Vector2i(8, 8)) == null, "no road cells give no road surface")
	a.check(RoadRibbon.material_for_stage(0) != RoadRibbon.material_for_stage(4), "roads are dirt early and paved later")
	var bridge_faces: Dictionary = {}
	for bridge_stage: int in [0, 2, 3, 4]:
		var bridge: Dictionary = Models3D.build_building("bridge", Vector2i(1, 1), 1, 0, false, -1, "chinese", bridge_stage)
		bridge_faces[_face_count(bridge["root"] as Node3D)] = true
	a.equal(bridge_faces.size(), 4, "a bridge gains stone piers, parapets and gilded posts as the ages advance")
	var gear_faces: Dictionary = {}
	for civ_id: String in Civilizations.ids():
		var soldier: Dictionary = Models3D.build_person("soldier", 3)
		Models3D.add_civ_gear(soldier, civ_id)
		var gear_parts: Array = soldier.get("gear_parts", []) as Array
		a.check(not gear_parts.is_empty(), "%s soldiers wear gear" % civ_id)
		var total_faces: int = 0
		for part: Variant in gear_parts:
			total_faces += (part as MeshInstance3D).mesh.get_faces().size()
		if not gear_parts.is_empty():
			gear_faces[total_faces] = true
		var first_part: Object = gear_parts[0] if not gear_parts.is_empty() else null
		Models3D.add_civ_gear(soldier, civ_id)
		a.check(first_part == null or not is_instance_valid(first_part), "gear is not stacked twice")
		(soldier["root"] as Node3D).free()
	a.equal(gear_faces.size(), Civilizations.ids().size(), "every civilization's soldiers look different")
	var war: Dictionary = UtilityAi.pressures(2, 20, 6.0, false, true)
	var peace: Dictionary = UtilityAi.pressures(20, 2, 6.0, false, false)
	var hunger: Dictionary = UtilityAi.pressures(10, 10, 0.5, false, false)
	var swords: Dictionary = {"id": "swords", "category": "military", "tier": 1, "cost": {"gold": 50}}
	var ploughs: Dictionary = {"id": "plough", "category": "agriculture", "tier": 1, "cost": {"gold": 50}}
	var trade: Dictionary = {"id": "trade", "category": "economy", "tier": 1, "cost": {"gold": 50}}
	a.check(UtilityAi.tech_score(swords, war, -1) > UtilityAi.tech_score(trade, war, -1), "outmatched, a rival picks military research")
	a.check(UtilityAi.tech_score(trade, peace, -1) > UtilityAi.tech_score(swords, peace, -1), "at peace, a rival picks economy")
	a.check(UtilityAi.tech_score(ploughs, hunger, -1) > UtilityAi.tech_score(swords, hunger, -1), "hungry, a rival picks farming")
	a.equal(UtilityAi.best([swords, ploughs, trade], func(t: Dictionary) -> float: return UtilityAi.tech_score(t, hunger, -1)), "plough", "best() returns the top-scoring id")
	a.equal(UtilityAi.best([], func(_t: Dictionary) -> float: return 0.0), "", "no options, no pick")
	a.equal(FootIk.foot_offset(1.0, 1.0), 0.0, "level ground leaves the feet alone")
	a.check(FootIk.foot_offset(3.0, 1.0) == FootIk.MAX_OFFSET and FootIk.foot_offset(-3.0, 1.0) == -FootIk.MAX_OFFSET, "a step is limited so the leg cannot fold")
	var hip := Vector3(0, 1.0, 0)
	var knee: Vector3 = FootIk.knee_position(hip, Vector3(0, 0.3, 0.0), 0.5, 0.5, Vector3(0, 0, 1))
	a.check(absf(hip.distance_to(knee) - 0.5) < 0.001 and absf(knee.distance_to(Vector3(0, 0.3, 0)) - 0.5) < 0.001, "the knee sits one leg-length from hip and ankle")
	a.check(knee.z > 0.0, "the knee bends the way the animation bent it")
	var stretched: Vector3 = FootIk.knee_position(hip, Vector3(0, -5.0, 0.0), 0.5, 0.5, Vector3(0, 0, 1))
	a.check(absf(hip.distance_to(stretched) - 0.5) < 0.001 and stretched.y > -0.1, "an out-of-reach target straightens the leg without overstretching")
	var ik_rig: Dictionary = Models3D.build_person("farmer", 4)
	if ik_rig.has("skeleton"):
		a.check(ik_rig.get("foot_ik") is FootIk, "a skinned person gets foot IK")
	var plain: Dictionary = Models3D.build_building("house", Vector2i(2, 2))
	a.check(plain.get("root") != null, "a building without a civilization still builds")
	var dressed: Node3D = Models3D.build_building("farm", Vector2i(3, 3), 1, 0, false, -1, "turkish", 3).get("root") as Node3D
	a.check(dressed != null and dressed.get_child_count() >= 2, "buildings that keep their own model get the civilization's signature added")


func _test_slope(a: TestAssertions, session: GameSession) -> void:
	a.section("Steep ground at a mountain's foot")
	var world: WorldManager = session.world_manager
	var target := Vector2i(-1, -1)
	for cell: Vector2i in [Vector2i(30, 30), Vector2i(40, 40)]:
		pass
	var spot: Vector2i = session.config.get_vector2i("world.spawn_origin", Vector2i(59, 65)) + Vector2i(12, 0)
	var saved: int = world.get_terrain_value(spot + Vector2i(2, 0))
	world.terrain[session.grid.index(spot + Vector2i(2, 0))] = GameEnums.Terrain.MOUNTAIN
	a.check(not bool(session.building_manager.slope_check("house", spot, 0)["ok"]), "a house cannot stand right at a mountain's foot")
	a.check(bool(session.building_manager.slope_check("tower", spot, 0)["ok"]), "a tower may")
	world.terrain[session.grid.index(spot + Vector2i(2, 0))] = saved
	a.check(bool(session.building_manager.slope_check("house", spot, 0)["ok"]), "and the same spot is fine without the mountain")


func _test_session(a: TestAssertions, session: GameSession) -> void:
	a.section("The player's civilization")
	session.set_player_civ("mongol")
	a.equal(session.view3d.player_civ, "mongol", "the view uses the chosen civilization")
	a.equal(session.view3d.kit_civ(), "mongol", "a chosen civilization is built from the architecture kit")
	session.set_player_civ("chinese")
	a.equal(session.view3d.kit_civ(), "chinese", "the default civilization is built from the architecture kit too")
	a.equal(Civilizations.canonical("valmont"), "indian", "an old civilization id maps to its successor")
	session.set_player_civ("aldmere")
	a.equal(session.player_civ, "chinese", "an old save's civilization loads as its successor")
	session.set_player_civ("chinese")
	session.set_player_civ("mongol")
	a.check(session.research_system.bonus("soldier_armor") >= 0.08 - 0.0001, "Mongol soldiers take less damage")
	session.set_player_civ("indian")
	a.check(session.research_system.bonus("build_speed") >= 0.1 - 0.0001, "Indian builders are faster")
	session.set_player_civ("turkish")
	a.check(session.research_system.bonus("trade_sell") >= 0.15 - 0.0001, "Turkish trade pays more")
	session.set_player_civ("chinese")
	a.check(session.research_system.bonus("yield", "wheat") >= 0.1 - 0.0001, "Chinese farms yield more")
	session.set_player_civ("turkish")
	var saved: Dictionary = session.serialize()
	a.equal(String(saved.get("civilization", "")), "turkish", "the civilization is saved")
	session.set_player_civ("indian")
	saved.erase("civilization")
	session.set_player_civ(String(saved.get("civilization", Civilizations.DEFAULT_ID)))
	a.equal(session.player_civ, Civilizations.DEFAULT_ID, "an old save without one loads with the default")
	session.set_player_civ("nonsense")
	a.equal(session.player_civ, Civilizations.DEFAULT_ID, "an unknown civilization falls back")


func _test_rivals(a: TestAssertions, session: GameSession) -> void:
	a.section("Rivals follow the same civilization and research rules")
	session.set_player_civ("chinese")
	var council: RivalCouncil = session.rival_council
	council.assign_civilizations("chinese", 4242)
	var civs: Dictionary = {}
	for lord: RivalLord in council.lords:
		a.check(lord.civ != "" and lord.civ != "chinese", "%s has its own civilization (%s)" % [lord.name if false else str(lord.index), lord.civ])
		civs[lord.civ] = true
	a.equal(civs.size(), council.lords.size(), "each lord has a different civilization")
	var lord: RivalLord = council.lords[0]
	a.equal(lord.stage(), 0, "a new lord is at stage 0")
	lord.days = 80
	a.equal(lord.stage(), 4, "80 days: the last stage")
	lord.days = 20
	for n: int in range(6):
		lord.base.structures.append({"id": -1 - n})
	lord.base.stock = {"wood": 600.0, "stone": 600.0, "food": 900.0}
	lord._research_day()
	a.check(lord.research.current_id != "", "a lord starts researching when it can pay (%s / %s / structures %d days %d)" % [lord.research.current_id, str(lord.research.can_start("crop_rotation")), lord.base.structures.size(), lord.days])
	var tech: String = lord.research.current_id
	var needed: int = int(lord.research.get_tech(tech).get("days", 1))
	a.equal(lord.research.days_left(), needed, "research takes the technology's in-game days")
	for i: int in range(needed - 1):
		lord.research.on_day_passed(0, "", 0)
	a.equal(lord.research.days_left(), 1, "one day left after %d days" % (needed - 1))
	lord.research.on_day_passed(0, "", 0)
	a.check(lord.research.is_done(tech), "research completes after its days")
	lord.base.structures.clear()
	var state: Dictionary = lord.serialize()
	var copy := RivalLord.new()
	copy.setup(session.military_system, session.ending_system)
	copy.restore(state)
	a.equal(copy.civ, lord.civ, "a lord's civilization survives save and load")
	a.check(copy.research.is_done(tech), "a lord's research survives save and load")
	a.check(not council.style_of(-12345).has("civ"), "an unknown enemy has no style")
	a.equal(council.civ_of_unit(-12345), "", "an unknown soldier wears no civilization's colours")
	lord.field_ids.append(987654)
	a.equal(council.civ_of_unit(987654), lord.civ, "a lord's soldier wears its civilization")
	lord.field_ids.clear()
	session.set_player_civ(Civilizations.DEFAULT_ID, false)


func _test_authored_houses(a: TestAssertions) -> void:
	a.section("Authored civilization houses and distance LOD")
	var tagged: Color = LowPoly.tag(Color(0.5, 0.5, 0.5), LowPoly.STONE)
	a.check(tagged.a < 0.99, "a tagged surface colour is told apart from an untagged one")
	a.check(LowPoly.tag(Color.WHITE, LowPoly.PLANKS).a < LowPoly.tag(Color.WHITE, LowPoly.TILE).a, "surface ids are ordered in the alpha")
	for civ: String in ["chinese", "mongol", "indian", "turkish"]:
		for tier: int in range(3):
			for id: String in Models3D.CIV_MODEL_KIND.keys():
				var kind: String = Models3D.CIV_MODEL_KIND[id]
				a.check(Models3D.authored_exists("arch/%s_%s_%d" % [kind, civ, tier]), "authored %s %s tier %d exists" % [kind, civ, tier])
		var built: Dictionary = Models3D.build_building("house", Vector2i(2, 2), 1, 0, false, -1, civ, 3)
		var root: Node3D = built.get("root") as Node3D
		a.check(root != null, "%s house builds" % civ)
		if root == null:
			continue
		var near: int = 0
		var far: int = 0
		for node: Node in root.find_children("*", "MeshInstance3D", true, false):
			var mesh_instance: MeshInstance3D = node as MeshInstance3D
			if mesh_instance.visibility_range_end > 0.0:
				near += 1
			if mesh_instance.visibility_range_begin > 0.0:
				far += 1
		a.check(near > 0 and far > 0, "%s house has a near mesh and a far mesh" % civ)
		root.free()
	var kinds: Dictionary = {}
	for id: String in Models3D.CIV_MODEL_KIND.keys():
		kinds[Models3D.CIV_MODEL_KIND[id]] = id
	a.equal(kinds.size(), Models3D.CIV_MODEL_KIND.size(), "no two building types share one culture model")
	var plain: Dictionary = Models3D.build_building("house", Vector2i(2, 2), 1, 0, false, -1, "chinese", 3)
	if plain.get("root") != null:
		(plain["root"] as Node3D).free()


func _test_outfits(a: TestAssertions) -> void:
	a.section("Culture clothing")
	var looks: Dictionary = {}
	for civ: String in Civilizations.ids():
		var rig: Dictionary = Models3D.build_person("farmer", 3)
		Models3D.add_civ_outfit(rig, civ, 3, false)
		var parts: Array = rig.get("outfit_parts", []) as Array
		a.check(parts.size() >= 2, "%s villagers are dressed in pieces (head, chest, hips)" % civ)
		var faces: int = 0
		for part: Variant in parts:
			var piece := part as MeshInstance3D
			faces += piece.mesh.get_faces().size()
			a.equal(piece.visibility_range_end, Models3D.PERSON_DETAIL_RANGE, "%s clothing is not drawn far from the camera" % civ)
			if rig.has("skeleton"):
				a.check(piece.get_parent() is BoneAttachment3D, "%s clothing follows a bone of the animated skeleton" % civ)
		looks[faces] = true
		var first: Object = parts[0] if not parts.is_empty() else null
		Models3D.add_civ_outfit(rig, civ, 3, true)
		a.check(first == null or not is_instance_valid(first), "%s outfit is replaced, not stacked" % civ)
		Models3D.add_civ_gear(rig, civ)
		a.check((rig.get("gear_parts", []) as Array).size() >= 1, "%s soldiers wear a helmet piece" % civ)
		(rig["root"] as Node3D).free()
	a.equal(looks.size(), Civilizations.ids().size(), "every culture dresses differently")


func _face_count(node: Node) -> int:
	var total: int = 0
	if node is MeshInstance3D and (node as MeshInstance3D).mesh != null:
		total += (node as MeshInstance3D).mesh.get_faces().size()
	for child: Node in node.get_children():
		total += _face_count(child)
	return total
