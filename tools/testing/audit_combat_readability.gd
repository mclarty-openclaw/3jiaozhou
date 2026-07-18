extends SceneTree

const REPORT_PATH := "res://assets/generated/approved/review/combat_readability_audit.json"

var failures: Array[String] = []
var queried_player: Node3D


func _init() -> void:
	call_deferred("_run")


func _run() -> void:
	var packed := load("res://scenes/maps/scrapyard/scrapyard.tscn") as PackedScene
	if packed == null:
		_fail("scrapyard scene did not load")
		_finish({})
		return
	var scene = packed.instantiate()
	root.add_child(scene)
	for _frame: int in range(10):
		await physics_frame
	for enemy in scene.dynamic_actors.get_children():
		enemy.set_physics_process(false)
	var player = scene.player
	player.set_physics_process(false)
	var enemies: Array = scene.dynamic_actors.get_children()
	if enemies.is_empty():
		_fail("runtime scene did not spawn enemies")
		_cleanup(scene)
		_finish({})
		return
	var target: Node3D
	for candidate in enemies:
		if candidate.attack_mode == &"ranged":
			target = candidate
			break
	if target == null:
		_fail("runtime scene did not spawn a ranged enemy")
		_cleanup(scene)
		_finish({})
		return
	var clear_target_position: Vector3 = await _place_clear_target(player, target)
	if clear_target_position == Vector3.INF:
		_fail("could not arrange a clear authoritative player shot")
	else:
		var friendly_before := _tracer_count(false)
		player.current_intent.wants_fire = true
		player.current_intent.wants_reload = false
		player.current_intent.aim_world = clear_target_position
		player._process_combat()
		player.current_intent.wants_fire = false
		if _tracer_count(false) <= friendly_before:
			_fail("accepted player attack did not spawn a friendly tracer")
		if not scene.hud.get_node("SafeArea/HitMarker").visible:
			_fail("authoritative player hit did not show the HUD hit marker")

	queried_player = player
	target.acquire_target(player.global_position)
	var hostile_before := _tracer_count(true)
	var hostile_result: Dictionary = target.request_attack(
		100.0,
		(player.global_position + Vector3.UP * 0.9 - (target.global_position + Vector3.UP * 1.15)).normalized(),
		Callable(self, "_query_player")
	)
	if not hostile_result.accepted:
		_fail("engaged ranged enemy did not fire an authoritative shot")
	if _tracer_count(true) <= hostile_before:
		_fail("accepted enemy attack did not spawn a hostile tracer")
	if not scene.hud.get_node("SafeArea/IncomingFire").visible:
		_fail("enemy shot did not label incoming fire")
	if not scene.hud.get_node("DamageFlash").visible:
		_fail("enemy hit did not produce the stronger damage flash")

	var portal: Node3D = scene.clinic_exterior_portal
	var beacon: Node3D = portal.get_node_or_null("EntranceBeacon")
	if beacon == null:
		_fail("clinic entrance beacon is missing at runtime")
	elif beacon.global_position.distance_to(portal.global_position) > 0.001:
		_fail("clinic beacon drifted away from the interaction point")
	elif not beacon.visible:
		_fail("clinic entrance beacon is not visible in the exterior scene")

	var report := {
		"schema_version": 1,
		"godot_version": Engine.get_version_info().string,
		"friendly_tracer_count": _tracer_count(false),
		"hostile_tracer_count": _tracer_count(true),
		"hit_marker_visible": scene.hud.get_node("SafeArea/HitMarker").visible,
		"incoming_fire_visible": scene.hud.get_node("SafeArea/IncomingFire").visible,
		"damage_flash_visible": scene.hud.get_node("DamageFlash").visible,
		"clinic_beacon_aligned": beacon != null and beacon.global_position.distance_to(portal.global_position) <= 0.001,
		"failures": failures,
	}
	await create_timer(0.28).timeout
	if not get_nodes_in_group("shot_tracer").is_empty():
		_fail("short-lived shot tracers were not released after their presentation window")
	_cleanup(scene)
	await create_timer(0.15).timeout
	_finish(report)


func _place_clear_target(player: Node3D, target: Node3D) -> Vector3:
	for offset: Vector3 in [
		Vector3(4.5, 0.0, 0.0),
		Vector3(-4.5, 0.0, 0.0),
		Vector3(0.0, 0.0, 4.5),
		Vector3(0.0, 0.0, -4.5),
	]:
		target.global_position = player.global_position + offset
		await physics_frame
		var target_position: Vector3 = target.global_position + Vector3.UP * 1.3
		var origin: Vector3 = player.global_position + Vector3.UP * 1.12
		var hit: Dictionary = player._query_weapon_hit((target_position - origin).normalized())
		var collider = hit.get("collider")
		if collider == target or (collider != null and collider.get_parent() == target):
			return Vector3(hit.get("position", target_position))
	return Vector3.INF


func _query_player(_direction: Vector3) -> Dictionary:
	return {
		"collider": queried_player,
		"position": queried_player.global_position + Vector3.UP * 0.9,
	}


func _tracer_count(hostile: bool) -> int:
	var count := 0
	for tracer in get_nodes_in_group("shot_tracer"):
		if bool(tracer.get_meta("hostile", false)) == hostile:
			count += 1
	return count


func _cleanup(scene: Node) -> void:
	for tracer: Node in get_nodes_in_group("shot_tracer"):
		for mesh: MeshInstance3D in tracer.find_children("*", "MeshInstance3D", true, false):
			mesh.material_override = null
			mesh.mesh = null
		if tracer.get_parent() != null:
			tracer.get_parent().remove_child(tracer)
		tracer.free()
	for player: AudioStreamPlayer in scene.find_children("*", "AudioStreamPlayer", true, false):
		player.stop()
		player.stream = null
	for player: AudioStreamPlayer3D in scene.find_children("*", "AudioStreamPlayer3D", true, false):
		player.stop()
		player.stream = null
	root.remove_child(scene)
	scene.free()


func _fail(message: String) -> void:
	failures.append(message)
	printerr("COMBAT READABILITY AUDIT FAIL: %s" % message)


func _finish(report: Dictionary) -> void:
	var file := FileAccess.open(REPORT_PATH, FileAccess.WRITE)
	if file != null:
		file.store_string(JSON.stringify(report, "  ") + "\n")
		file = null
	if failures.is_empty():
		print("COMBAT READABILITY AUDIT PASS: tracers, hit feedback, incoming fire and clinic beacon")
		quit(0)
	else:
		printerr("COMBAT READABILITY AUDIT FAILED: %d issue(s)" % failures.size())
		quit(1)
