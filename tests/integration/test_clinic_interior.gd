extends RefCounted


func run(context) -> void:
	var portal_script := load("res://src/gameplay/interaction/building_portal.gd")
	context.assert_true(portal_script != null, "reusable building portal script must load")
	if portal_script != null:
		var portal = portal_script.new()
		portal.configure(&"clinic", true, 1.8)
		context.assert_false(portal.can_interact(Vector3(3.0, 0.0, 0.0)), "building portal rejects distant actors")
		context.assert_true(portal.can_interact(Vector3(1.0, 0.0, 0.0)), "building portal accepts actors at the door")
		context.assert_true(portal.begin_open(), "closed building door starts opening")
		context.assert_false(portal.begin_open(), "door transition cannot be started twice")
		portal.free()

	var interior_scene := load("res://scenes/interiors/clinic/clinic_interior.tscn")
	context.assert_true(interior_scene != null, "clinic interior scene must load")
	if interior_scene != null:
		var interior = interior_scene.instantiate()
		context.assert_true(interior.has_method("configure_for_raid"), "clinic interior exposes deterministic raid configuration")
		context.assert_true(interior.get_node_or_null("EntryMarker") != null, "clinic interior has an entry marker")
		context.assert_true(interior.get_node_or_null("ExitReturnMarker") != null, "clinic interior has an exit return marker")
		context.assert_true(interior.get_node_or_null("ExitPortal") != null, "clinic interior has a reusable exit portal")
		var region := interior.get_node_or_null("NavigationRegion3D") as NavigationRegion3D
		context.assert_true(region != null, "clinic interior includes a navigation region")
		var navigation_mesh: NavigationMesh = interior.build_navigation_mesh()
		context.assert_true(navigation_mesh != null, "clinic interior builds its own navigation mesh")
		if navigation_mesh != null:
			context.assert_true(navigation_mesh.get_polygon_count() >= 12, "clinic navigation mesh covers rooms and corridors")
		var containers: Node = interior.get_node_or_null("InteriorContainers")
		context.assert_true(containers != null, "clinic interior has an isolated container root")
		if containers != null:
			context.assert_equal(containers.get_child_count(), 3, "clinic interior provides three searchable loot points")
			var spawn_ids: Dictionary = {}
			for container in containers.get_children():
				spawn_ids[String(container.spawn_id)] = true
			context.assert_equal(spawn_ids.size(), 3, "clinic loot points have unique deterministic spawn ids")
		context.assert_true(interior.has_method("navigation_anchors_are_walkable"), "clinic exposes navigation acceptance audit")
		if interior.has_method("navigation_anchors_are_walkable"):
			context.assert_true(interior.navigation_anchors_are_walkable(), "entry, loot and exit anchors are on walkable navigation")
		interior.free()

	var player_scene := load("res://scenes/characters/player/player.tscn")
	context.assert_true(player_scene != null, "player scene remains loadable with indoor navigation")
	if player_scene != null:
		var player = player_scene.instantiate()
		context.assert_true(player.get_node_or_null("NavigationAgent3D") != null, "click movement uses a navigation agent around indoor obstacles")
		context.assert_true(player.has_method("cancel_click_movement"), "scene transitions can clear stale click destinations")
		player.free()

	var scrapyard_scene := load("res://scenes/maps/scrapyard/scrapyard.tscn")
	context.assert_true(scrapyard_scene != null, "scrapyard scene remains loadable with the interior system")
	if scrapyard_scene != null:
		var scrapyard = scrapyard_scene.instantiate()
		context.assert_true(scrapyard.get_node_or_null("ClinicInterior") != null, "scrapyard owns the clinic interior subscene")
		context.assert_true(scrapyard.get_node_or_null("ClinicExteriorPortal") != null, "scrapyard owns the animated clinic entrance")
		var portal := scrapyard.get_node_or_null("ClinicExteriorPortal") as Node3D
		var beacon := scrapyard.get_node_or_null("ClinicExteriorPortal/EntranceBeacon") as Node3D
		context.assert_true(beacon != null, "clinic entrance owns a persistent visual beacon")
		if portal != null and beacon != null:
			context.assert_equal(beacon.position, Vector3.ZERO, "clinic beacon local origin is the actual interaction point")
			context.assert_true(beacon.get_node_or_null("GroundRing") != null, "clinic entrance has a glowing ground ring")
			context.assert_true(beacon.get_node_or_null("GroundArrow") != null, "clinic entrance has a ground arrow pointing into the doorway")
			context.assert_true(beacon.get_node_or_null("CrossVertical") != null, "clinic entrance repeats the green medical cross above the door")
			context.assert_true(beacon.get_node_or_null("CrossHorizontal") != null, "clinic entrance medical cross has both bars")
			context.assert_true(beacon.get_node_or_null("EntranceLight") != null, "clinic entrance casts a green beacon light")
			var entrance_label := beacon.get_node_or_null("EntranceLabel") as Label3D
			context.assert_true(entrance_label != null, "clinic entrance has an explicit interaction label")
			if entrance_label != null:
				context.assert_equal(entrance_label.text, "诊所入口 · E 进入", "clinic entrance label states where and how to enter")
		context.assert_true(scrapyard.get_node_or_null("InteriorTransition") != null, "scrapyard owns a scene transition overlay")
		context.assert_true(scrapyard.has_method("enter_building_now"), "scrapyard exposes a testable enter transition")
		context.assert_true(scrapyard.has_method("exit_building_now"), "scrapyard exposes a testable exit transition")
		context.assert_true(scrapyard.has_method("capture_raid_continuity"), "scrapyard exposes continuity state for transition audits")
		context.assert_true(scrapyard.has_method("can_continue_building_transition"), "building transitions expose a terminal-state guard")
		if scrapyard.has_method("can_continue_building_transition"):
			context.assert_true(scrapyard.can_continue_building_transition(false, false), "live players can complete a building transition")
			context.assert_false(scrapyard.can_continue_building_transition(true, false), "terminal raids abort a building transition")
			context.assert_false(scrapyard.can_continue_building_transition(false, true), "dead players abort a building transition")
		scrapyard.free()
	context.complete_suite()
