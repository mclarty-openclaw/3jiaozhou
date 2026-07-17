extends RefCounted


func run(context) -> void:
	var validator := load("res://tools/map/validate_map.gd")
	context.assert_true(validator != null, "scrapyard map validator must load")
	if validator == null:
		context.complete_suite()
		return
	var empty_result: Dictionary = validator.validate_layout({}, 1)
	context.assert_false(empty_result.accepted, "empty map fails path validation")
	var file := FileAccess.open("res://content/maps/scrapyard_layout.json", FileAccess.READ)
	context.assert_true(file != null, "scrapyard layout json exists")
	if file == null:
		context.complete_suite()
		return
	var layout: Dictionary = JSON.parse_string(file.get_as_text())
	var seed_layout := load("res://src/domain/map/scrapyard_seed_layout.gd")
	context.assert_equal(layout.get("points_of_interest", []).size(), 6, "scrapyard has six fixed points of interest")
	context.assert_equal(layout.get("spawn_points", []).size(), 3, "scrapyard has three spawn regions")
	context.assert_equal(layout.get("extraction_points", []).size(), 2, "scrapyard has two extraction points")
	var signatures: Dictionary = {}
	var marker_signatures: Dictionary = {}
	for seed: int in range(100):
		var result: Dictionary = validator.validate_layout(layout, seed)
		context.assert_true(result.accepted, "scrapyard seed %d preserves required paths and budgets" % seed)
		context.assert_true(result.errors.is_empty(), "scrapyard seed %d has no validation errors" % seed)
		context.assert_true(result.navigation_clearance, "scrapyard seed %d keeps protected paths clear" % seed)
		context.assert_true(result.actual_navigation_paths, "scrapyard seed %d has real NavigationServer spawn-to-exit paths" % seed)
		signatures[result.seed_signature] = true
		var seeded: Dictionary = seed_layout.generate(layout, seed)
		context.assert_equal(seeded.enemy_markers.size(), 8, "scrapyard seed %d selects eight active enemies" % seed)
		context.assert_equal(seeded.container_markers.size(), 6, "scrapyard seed %d selects six active containers" % seed)
		marker_signatures[JSON.stringify([seeded.enemy_markers, seeded.container_markers])] = true
	context.assert_true(signatures.size() > 1, "100-seed validation evaluates distinct runtime decoration layouts")
	context.assert_true(marker_signatures.size() > 1, "raid seed changes enemy and container marker selection")
	var scene := load("res://scenes/maps/scrapyard/scrapyard.tscn")
	context.assert_true(scene != null, "scrapyard scene must load")
	if scene != null:
		var instance = scene.instantiate()
		context.assert_true(instance.get_node_or_null("PlayerSpawn") != null, "scrapyard scene exposes player spawn")
		context.assert_true(instance.get_node_or_null("ExtractionWest") != null, "scrapyard scene exposes west extraction")
		context.assert_true(instance.get_node_or_null("ExtractionTunnel") != null, "scrapyard scene exposes tunnel extraction")
		context.assert_true(instance.get_node_or_null("RemasterEnvironment") != null, "scrapyard uses the concept-art presentation layer")
		var navigation_region := instance.get_node_or_null("NavigationRegion3D") as NavigationRegion3D
		context.assert_true(navigation_region != null, "scrapyard scene includes runtime navigation region")
		var generated_navigation: NavigationMesh = seed_layout.build_navigation_mesh(layout, 0)
		context.assert_true(generated_navigation.get_polygon_count() > 100, "scrapyard navigation mesh carves buildings into many walkable polygons")
		for marker: Array in layout.get("container_markers", []):
			context.assert_true(
				_mesh_contains_xz(generated_navigation, Vector2(float(marker[0]), float(marker[1]))),
				"container marker %s is on player-reachable navigation" % str(marker)
			)
		context.assert_false(
			_mesh_contains_xz(generated_navigation, Vector2(-23.0, 16.8)),
			"navigation mesh excludes the checkpoint left barrier collision"
		)
		context.assert_true(instance.has_method("seeded_spawn_plan"), "scrapyard controller exposes its shared seeded marker plan")
		context.assert_true(instance.has_method("enemy_prototype_id"), "scrapyard exposes deterministic enemy prototype assignment")
		if instance.has_method("enemy_prototype_id"):
			var prototype_ids: Dictionary = {}
			for enemy_index: int in range(8):
				prototype_ids[instance.enemy_prototype_id(enemy_index)] = true
			context.assert_equal(prototype_ids.size(), 5, "eight active enemies include all five release prototypes")
		if instance.has_method("seeded_spawn_plan"):
			var runtime_seed_zero: Dictionary = instance.seeded_spawn_plan(0)
			var runtime_seed_one: Dictionary = instance.seeded_spawn_plan(1)
			context.assert_false(
				JSON.stringify(runtime_seed_zero) == JSON.stringify(runtime_seed_one),
				"runtime controller uses raid seed for enemy and container positions"
			)
		var loot := [{"instance_id": "loot-a", "definition_id": &"mat_scrap", "stack_count": 2}]
		context.assert_true(instance.add_carried_items(loot).accepted, "raid controller accepts unique loot")
		context.assert_true(instance.backpack_inventory.relocate("loot-a", Vector2i(5, 3)).accepted, "runtime backpack can place an item in the sixth column")
		context.assert_true(
			instance.add_carried_items([{"instance_id": "loot-b", "definition_id": &"mat_scrap", "stack_count": 1}]).accepted,
			"runtime backpack accepts later loot"
		)
		context.assert_equal(instance.backpack_inventory.get_position("loot-a"), Vector2i(5, 3), "new loot preserves prior transactional placements")
		var before: String = JSON.stringify(instance.carried_items)
		context.assert_false(instance.add_carried_items(loot).accepted, "raid controller rejects duplicate instance id")
		context.assert_equal(JSON.stringify(instance.carried_items), before, "duplicate rejection leaves carried items unchanged")
		var too_many: Array[Dictionary] = []
		for item_index: int in range(30):
			too_many.append({"instance_id": "bulk-%d" % item_index, "definition_id": &"mat_scrap", "stack_count": 1})
		context.assert_false(instance.add_carried_items(too_many).accepted, "raid controller reports backpack full")
		context.assert_equal(JSON.stringify(instance.carried_items), before, "backpack-full rejection is atomic")
		instance.free()
	context.complete_suite()


func _mesh_contains_xz(navigation_mesh: NavigationMesh, point: Vector2) -> bool:
	var vertices: PackedVector3Array = navigation_mesh.vertices
	for polygon_index: int in range(navigation_mesh.get_polygon_count()):
		var polygon: PackedInt32Array = navigation_mesh.get_polygon(polygon_index)
		var minimum := Vector2(INF, INF)
		var maximum := Vector2(-INF, -INF)
		for vertex_index: int in polygon:
			var vertex: Vector3 = vertices[vertex_index]
			minimum.x = minf(minimum.x, vertex.x)
			minimum.y = minf(minimum.y, vertex.z)
			maximum.x = maxf(maximum.x, vertex.x)
			maximum.y = maxf(maximum.y, vertex.z)
		if point.x > minimum.x and point.x < maximum.x and point.y > minimum.y and point.y < maximum.y:
			return true
	return false
