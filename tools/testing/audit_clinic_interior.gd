extends SceneTree

const REPORT_PATH := "res://assets/generated/approved/review/clinic_interior_audit.json"


func _init() -> void:
	call_deferred("_run")


func _run() -> void:
	var packed := load("res://scenes/maps/scrapyard/scrapyard.tscn") as PackedScene
	if packed == null:
		_fail("scrapyard scene did not load")
		return
	var scene = packed.instantiate()
	root.add_child(scene)
	await _wait_frames(10)
	for enemy in scene.dynamic_actors.get_children():
		enemy.set_physics_process(false)

	var player = scene.player
	var exterior_portal: BuildingPortal = scene.clinic_exterior_portal
	player.global_position = exterior_portal.global_position + Vector3(0, 0.1, 1.0)
	var before: Dictionary = scene.capture_raid_continuity()
	var closed_rotation: float = exterior_portal.door_pivot.rotation.y
	Input.action_press("interact")
	await create_timer(0.05).timeout
	Input.action_release("interact")
	if not scene.building_transitioning:
		_fail("E interaction did not start the clinic enter transition")
		return
	await create_timer(0.16).timeout
	var opening_rotation: float = exterior_portal.door_pivot.rotation.y
	await _wait_for_transition(scene)
	var completed_open_rotation: float = exterior_portal.door_pivot.rotation.y
	var after_enter: Dictionary = scene.capture_raid_continuity()
	if scene.current_interior_id != &"clinic":
		_fail("scene transition did not activate clinic interior")
		return
	if is_equal_approx(closed_rotation, opening_rotation):
		_fail("clinic exterior door did not animate")
		return
	if absf(completed_open_rotation - deg_to_rad(exterior_portal.open_angle_degrees)) > 0.02:
		_fail("clinic exterior door did not reach its authored open angle")
		return
	if scene.dynamic_actors.process_mode != Node.PROCESS_MODE_DISABLED:
		_fail("outdoor enemy AI was not paused inside the clinic")
		return
	if scene.remaster_environment.visible:
		_fail("exterior roof and scenery remain visible inside the clinic")
		return
	if not _continuity_matches(before, after_enter):
		_fail("enter transition reset health, armor, weapon or backpack state")
		return
	if float(after_enter.elapsed) < float(before.elapsed):
		_fail("enter transition reset raid elapsed time")
		return

	var interior: ClinicInterior = scene.clinic_interior
	if not interior.navigation_anchors_are_walkable():
		_fail("clinic navigation anchors are not connected")
		return
	var navigation_map: RID = player.navigation_agent.get_navigation_map()
	var navigation_target: Vector3 = interior.to_global(interior.get_node("InteriorContainers/MedicalCase").position)
	var path := NavigationServer3D.map_get_path(navigation_map, player.global_position, navigation_target, true)
	if path.size() < 2:
		_fail("runtime NavigationAgent3D did not find an indoor click path")
		return

	var container = interior.get_node("InteriorContainers/MedicalCase")
	var begin: Dictionary = container.begin_search(1.0, false, false)
	if not begin.accepted:
		_fail("clinic medical case could not be searched")
		return
	var opened: Dictionary = container.advance_search(10.0)
	if opened.state != &"open" or opened.items.is_empty():
		_fail("clinic medical case did not roll formal loot")
		return
	var transfer: Dictionary = scene.add_carried_items(container.contents())
	if not transfer.accepted:
		_fail("clinic loot did not enter the raid backpack")
		return
	container.take_all_items()
	if not container.take_all_items().is_empty():
		_fail("clinic loot container duplicated transferred contents")
		return
	var before_exit: Dictionary = scene.capture_raid_continuity()

	Input.action_press("interact")
	await create_timer(0.05).timeout
	Input.action_release("interact")
	if not scene.building_transitioning:
		_fail("E interaction did not start the clinic exit transition: current=%s distance=%s can_interact=%s portal_active=%s" % [
			String(scene.current_interior_id),
			player.global_position.distance_to(scene.clinic_exit_portal.global_position),
			scene.clinic_exit_portal.can_interact(player.global_position),
			scene.clinic_exit_portal.transition_active,
		])
		return
	await _wait_for_transition(scene)
	var after_exit: Dictionary = scene.capture_raid_continuity()
	if scene.current_interior_id != &"":
		_fail("exit transition did not return to the scrapyard")
		return
	if scene.dynamic_actors.process_mode == Node.PROCESS_MODE_DISABLED:
		_fail("outdoor enemy AI did not resume after leaving the clinic")
		return
	if not scene.remaster_environment.visible:
		_fail("clinic roof and exterior scenery did not restore on exit")
		return
	if not _continuity_matches(before_exit, after_exit):
		_fail("exit transition reset health, armor, weapon or backpack state: before=%s after=%s" % [JSON.stringify(before_exit), JSON.stringify(after_exit)])
		return
	if float(after_exit.elapsed) < float(before_exit.elapsed):
		_fail("exit transition reset raid elapsed time")
		return

	var report := {
		"schema_version": 1,
		"godot_version": Engine.get_version_info().string,
		"door_open_rotation_radians": snappedf(completed_open_rotation, 0.001),
		"roof_hidden_inside": true,
		"indoor_navigation_points": path.size(),
		"searchable_container_count": interior.containers.get_child_count(),
		"loot_transferred": opened.items.size(),
		"raid_continuity_preserved": true,
		"enemy_ai_paused_and_resumed": true,
		"scene_transition_round_trip": true,
	}
	var report_file := FileAccess.open(REPORT_PATH, FileAccess.WRITE)
	if report_file == null:
		_fail("could not write clinic audit report")
		return
	report_file.store_string(JSON.stringify(report, "  ") + "\n")
	report_file = null
	_stop_runtime(scene)
	await create_timer(0.12).timeout
	root.remove_child(scene)
	scene.free()
	await process_frame
	await process_frame
	print("CLINIC INTERIOR AUDIT PASS: door, roof, navigation, loot and round-trip transition")
	call_deferred("_finish_success")


func _finish_success() -> void:
	await process_frame
	quit(0)


func _continuity_matches(before: Dictionary, after: Dictionary) -> bool:
	for key: String in ["health", "armor", "ammo", "reserve", "carried_items"]:
		if before.get(key) != after.get(key):
			return false
	return true


func _wait_frames(count: int) -> void:
	for _frame: int in range(count):
		await process_frame


func _wait_for_transition(scene: Node) -> void:
	for _frame: int in range(180):
		if not scene.building_transitioning:
			return
		await process_frame


func _stop_runtime(scene: Node) -> void:
	for player: AudioStreamPlayer in scene.find_children("*", "AudioStreamPlayer", true, false):
		player.stop()
		player.stream = null
	for player: AudioStreamPlayer3D in scene.find_children("*", "AudioStreamPlayer3D", true, false):
		player.stop()
		player.stream = null
	for particles: GPUParticles3D in scene.find_children("*", "GPUParticles3D", true, false):
		particles.emitting = false
		particles.process_material = null
		particles.draw_pass_1 = null


func _fail(message: String) -> void:
	printerr("CLINIC INTERIOR AUDIT FAIL: %s" % message)
	quit(1)
