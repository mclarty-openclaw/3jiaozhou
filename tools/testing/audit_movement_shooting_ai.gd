extends SceneTree

const FireSolutionScript = preload("res://src/combat/fire_solution.gd")
const EnemyScene = preload("res://scenes/characters/enemies/enemy_base.tscn")
const REPORT_PATH := "res://assets/generated/approved/review/movement_shooting_ai_audit.json"
const PROTOTYPES := [
	&"enemy_rummager",
	&"enemy_gunner",
	&"enemy_guard",
	&"enemy_hound",
	&"enemy_foreman",
]

var failures: Array[String] = []


func _init() -> void:
	call_deferred("_run")


func _run() -> void:
	var packed := load("res://scenes/testbeds/movement_range.tscn") as PackedScene
	if packed == null:
		_fail("movement range did not load")
		_finish({})
		return
	var scene := packed.instantiate()
	root.add_child(scene)
	for _frame: int in range(8):
		await physics_frame
	var movement: Dictionary = await _audit_movement(scene)
	var shooting := _audit_shooting_accuracy(scene.get_node("Player").aim_spread_multiplier)
	var enemy_ai: Array[Dictionary] = await _audit_enemy_ai(scene)
	_release_actions()
	_stop_audio(scene)
	root.remove_child(scene)
	scene.free()
	await process_frame
	await process_frame
	_finish({
		"godot_version": Engine.get_version_info().string,
		"physics_ticks_per_second": Engine.physics_ticks_per_second,
		"movement": movement,
		"shooting": shooting,
		"enemy_ai": enemy_ai,
		"failures": failures,
	})


func _audit_movement(scene: Node) -> Dictionary:
	var player = scene.get_node("Player")
	player.global_position = Vector3.ZERO
	await physics_frame
	await physics_frame
	var right_steps: Array[float] = []
	var previous: Vector3 = player.global_position
	Input.action_press("move_right")
	for frame: int in range(102):
		await physics_frame
		if frame >= 2:
			right_steps.append(previous.distance_to(player.global_position))
		previous = player.global_position
	Input.action_release("move_right")
	await physics_frame
	var right_facing: StringName = player.remaster_sprite.current_direction
	_assert_steps("WASD", right_steps, player.walk_speed / Engine.physics_ticks_per_second)
	if not player.velocity.is_zero_approx():
		_fail("WASD release left residual player velocity")

	Input.action_press("move_left")
	for _frame: int in range(4):
		await physics_frame
	Input.action_release("move_left")
	await physics_frame
	var left_facing: StringName = player.remaster_sprite.current_direction
	if right_facing == left_facing:
		_fail("opposite movement did not produce an immediate directional turn")

	player.global_position = Vector3.ZERO
	await physics_frame
	await physics_frame
	var click_destination := Vector3(4.0, 0.0, 3.0)
	var click_steps: Array[float] = []
	var camera := scene.get_node("Camera") as Camera3D
	camera.global_position = camera.calculate_follow_position(
		player.global_position,
		camera.global_transform.basis,
		camera.follow_distance
	)
	var screen_position: Vector2 = camera.unproject_position(click_destination + Vector3.UP * 0.05)
	_set_mouse_position(scene, screen_position)
	await process_frame
	_send_primary_mouse_button(scene, screen_position, true)
	await physics_frame
	_send_primary_mouse_button(scene, screen_position, false)
	previous = player.global_position
	for _frame: int in range(120):
		await physics_frame
		var step := previous.distance_to(player.global_position)
		if step > 0.00001:
			click_steps.append(step)
		previous = player.global_position
		if not player.has_click_destination:
			break
	_assert_steps("click movement", click_steps, player.walk_speed / Engine.physics_ticks_per_second)
	var arrival_error: float = player.global_position.distance_to(click_destination)
	if arrival_error > player.click_arrival_distance + 0.12:
		_fail("click movement arrival error %.3f exceeded tolerance" % arrival_error)
	if not player.velocity.is_zero_approx():
		_fail("click movement left residual player velocity")
	var click_final_position: Vector3 = player.global_position

	player.global_position = Vector3.ZERO
	await physics_frame
	await physics_frame
	var aim_steps: Array[float] = []
	previous = player.global_position
	Input.action_press("aim")
	Input.action_press("move_right")
	for frame: int in range(62):
		await physics_frame
		if frame >= 2:
			aim_steps.append(previous.distance_to(player.global_position))
		previous = player.global_position
	Input.action_release("move_right")
	Input.action_release("aim")
	await physics_frame
	var expected_aim_step: float = player.walk_speed * player.aim_move_multiplier / Engine.physics_ticks_per_second
	_assert_steps("precise-aim movement", aim_steps, expected_aim_step)
	return {
		"wasd_mean_step": _mean(right_steps),
		"wasd_step_jitter": _range(right_steps),
		"click_mean_step": _mean(click_steps),
		"click_step_jitter": _range(click_steps),
		"click_arrival_error": arrival_error,
		"click_final_position": [click_final_position.x, click_final_position.y, click_final_position.z],
		"aim_mean_step": _mean(aim_steps),
		"right_facing": String(right_facing),
		"left_facing": String(left_facing),
	}


func _audit_shooting_accuracy(aim_spread_multiplier: float) -> Dictionary:
	var output := {}
	for weapon_id: StringName in [&"weapon_pistol", &"weapon_smg", &"weapon_shotgun", &"weapon_rifle"]:
		var definition = load("res://content/weapons/%s.tres" % String(weapon_id))
		var normal_rate := _silhouette_hit_rate(definition.effective_range, definition.spread_degrees, 4000)
		var aimed_rate := _silhouette_hit_rate(
			definition.effective_range,
			definition.spread_degrees * aim_spread_multiplier,
			4000
		)
		var sustained_rate := _silhouette_hit_rate(definition.effective_range, definition.spread_degrees + 2.6, 4000)
		var minimum_normal := 0.5 if int(definition.pellets) > 1 else 0.95
		if normal_rate < minimum_normal:
			_fail("%s base-spread silhouette hit rate %.3f is below %.3f" % [weapon_id, normal_rate, minimum_normal])
		if aimed_rate + 0.0001 < normal_rate:
			_fail("%s precise aim did not improve or preserve accuracy" % weapon_id)
		output[String(weapon_id)] = {
			"distance": definition.effective_range,
			"base_spread_degrees": definition.spread_degrees,
			"normal_hit_rate": normal_rate,
			"precise_aim_hit_rate": aimed_rate,
			"sustained_max_spread_hit_rate": sustained_rate,
			"pellets": definition.pellets,
		}
	return output


func _silhouette_hit_rate(distance: float, spread_degrees: float, samples: int) -> float:
	var origin := Vector3(0.0, 1.12, 0.0)
	var target_aim := Vector3(0.0, 1.0, -distance)
	var base_direction := (target_aim - origin).normalized()
	var hits := 0
	for sample: int in range(samples):
		var direction := FireSolutionScript.calculate_direction(
			base_direction,
			spread_degrees,
			230331,
			sample + 1
		)
		if direction.z >= -0.0001:
			continue
		var travel: float = -distance / direction.z
		var point := origin + direction * travel
		if absf(point.x) <= 0.9 and point.y >= -0.05 and point.y <= 2.35:
			hits += 1
	return float(hits) / samples


func _audit_enemy_ai(scene: Node) -> Array[Dictionary]:
	var output: Array[Dictionary] = []
	var player = scene.get_node("Player")
	var target_dummy := scene.get_node_or_null("TargetDummy")
	if target_dummy != null:
		scene.remove_child(target_dummy)
		target_dummy.free()
	player.set_physics_process(false)
	player.global_position = Vector3.ZERO
	for prototype_id: StringName in PROTOTYPES:
		player.health_state.configure(100.0, 0.0)
		var enemy = EnemyScene.instantiate()
		var distance := _audit_distance_for(prototype_id)
		enemy.position = Vector3(0.0, 0.0, distance)
		enemy.configure_prototype(prototype_id)
		enemy.perception_interval = 0.05
		enemy.search_duration = 0.25
		var navigation_agent := enemy.get_node_or_null("NavigationAgent3D")
		if navigation_agent != null:
			enemy.remove_child(navigation_agent)
			navigation_agent.free()
		scene.add_child(enemy)
		var initial_distance: float = enemy.global_position.distance_to(player.global_position)
		var initial_ammo: int = enemy.weapon.current_ammo
		var starts_beyond_weapon_range: bool = enemy.attack_mode == &"ranged" and initial_distance > enemy.weapon.effective_range
		for _frame: int in range(3):
			await physics_frame
		if starts_beyond_weapon_range:
			for _frame: int in range(8):
				await physics_frame
			if enemy.weapon.current_ammo != initial_ammo:
				_fail("%s fired before entering effective range" % prototype_id)
		var engaged: bool = enemy.state == &"ENGAGE"
		var minimum_distance := initial_distance
		var damaged_player: bool = player.health_state.health < player.health_state.max_health
		for _frame: int in range(360):
			await physics_frame
			engaged = engaged or enemy.state == &"ENGAGE"
			minimum_distance = minf(minimum_distance, enemy.global_position.distance_to(player.global_position))
			damaged_player = damaged_player or player.health_state.health < player.health_state.max_health
			if damaged_player:
				break
		if not engaged:
			_fail("%s never acquired a clear visible target" % prototype_id)
		if not damaged_player:
			_fail("%s never completed an automatic attack" % prototype_id)
		if starts_beyond_weapon_range and minimum_distance >= initial_distance - 0.25:
			_fail("%s did not approach from outside effective range" % prototype_id)
		if enemy.attack_mode == &"melee" and minimum_distance >= initial_distance - 0.5:
			_fail("%s did not chase into melee range" % prototype_id)

		var wall := _create_los_wall(enemy.global_position.z * 0.5)
		scene.add_child(wall)
		for _frame: int in range(12):
			await physics_frame
		var lost_target: bool = enemy.state != &"ENGAGE"
		if not lost_target:
			_fail("%s did not lose a target behind solid cover" % prototype_id)
		enemy.perception_interval = 999.0
		enemy.perception_elapsed = 0.0
		scene.remove_child(wall)
		wall.free()
		var returned_to_patrol := false
		for _frame: int in range(420):
			await physics_frame
			if enemy.state == &"PATROL" and enemy.global_position.distance_to(enemy.patrol_origin) <= 0.5:
				returned_to_patrol = true
				break
		if not returned_to_patrol:
			_fail("%s did not return to its patrol origin after search" % prototype_id)
		output.append({
			"prototype_id": String(prototype_id),
			"attack_mode": String(enemy.attack_mode),
			"initial_distance": initial_distance,
			"minimum_distance": minimum_distance,
			"engaged": engaged,
			"damaged_player": damaged_player,
			"lost_target_behind_cover": lost_target,
			"returned_to_patrol": returned_to_patrol,
			"ammo_used": initial_ammo - enemy.weapon.current_ammo,
		})
		scene.remove_child(enemy)
		enemy.free()
		await physics_frame
	player.set_physics_process(true)
	return output


func _audit_distance_for(prototype_id: StringName) -> float:
	match prototype_id:
		&"enemy_gunner":
			return 18.0
		&"enemy_guard":
			return 18.0
		&"enemy_foreman":
			return 16.0
		_:
			return 6.0


func _create_los_wall(z_position: float) -> StaticBody3D:
	var wall := StaticBody3D.new()
	wall.collision_layer = 1
	wall.position = Vector3(0.0, 1.5, z_position)
	var collision := CollisionShape3D.new()
	var shape := BoxShape3D.new()
	shape.size = Vector3(4.0, 3.0, 0.5)
	collision.shape = shape
	wall.add_child(collision)
	return wall


func _assert_steps(label: String, steps: Array[float], expected: float) -> void:
	if steps.is_empty():
		_fail("%s produced no movement samples" % label)
		return
	if absf(_mean(steps) - expected) > 0.002:
		_fail("%s mean step %.5f differs from expected %.5f" % [label, _mean(steps), expected])
	if _range(steps) > 0.002:
		_fail("%s frame-to-frame step jitter %.5f exceeded tolerance" % [label, _range(steps)])


func _mean(values: Array[float]) -> float:
	if values.is_empty():
		return 0.0
	var total := 0.0
	for value: float in values:
		total += value
	return total / values.size()


func _range(values: Array[float]) -> float:
	if values.is_empty():
		return 0.0
	var minimum := values[0]
	var maximum := values[0]
	for value: float in values:
		minimum = minf(minimum, value)
		maximum = maxf(maximum, value)
	return maximum - minimum


func _set_mouse_position(scene: Node, screen_position: Vector2) -> void:
	Input.warp_mouse(screen_position)
	var motion := InputEventMouseMotion.new()
	motion.position = screen_position
	motion.global_position = screen_position
	Input.parse_input_event(motion)
	scene.get_viewport().push_input(motion, true)


func _send_primary_mouse_button(scene: Node, screen_position: Vector2, pressed: bool) -> void:
	var event := InputEventMouseButton.new()
	event.position = screen_position
	event.global_position = screen_position
	event.button_index = MOUSE_BUTTON_LEFT
	event.pressed = pressed
	Input.parse_input_event(event)
	scene.get_viewport().push_input(event, true)


func _release_actions() -> void:
	for action: StringName in [&"move_left", &"move_right", &"move_forward", &"move_back", &"aim", &"primary_action"]:
		Input.action_release(action)


func _stop_audio(scene: Node) -> void:
	for player: AudioStreamPlayer in scene.find_children("*", "AudioStreamPlayer", true, false):
		player.stop()
		player.stream = null
	for player: AudioStreamPlayer3D in scene.find_children("*", "AudioStreamPlayer3D", true, false):
		player.stop()
		player.stream = null


func _fail(message: String) -> void:
	failures.append(message)
	printerr("AUDIT FAIL: %s" % message)


func _finish(report: Dictionary) -> void:
	var file := FileAccess.open(REPORT_PATH, FileAccess.WRITE)
	if file != null:
		file.store_string(JSON.stringify(report, "  "))
	if failures.is_empty():
		print("MOVEMENT/SHOOTING/AI AUDIT PASS")
		quit(0)
	else:
		printerr("MOVEMENT/SHOOTING/AI AUDIT FAILED: %d issue(s)" % failures.size())
		quit(1)
