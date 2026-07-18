extends SceneTree

const RUN_COUNT := 10
const FIRST_SEED := 230331
const TEST_TIME_SCALE := 3.0
const WEAPON_IDS := [&"weapon_pistol", &"weapon_smg", &"weapon_shotgun", &"weapon_rifle"]
const MOVEMENT_ACTIONS := [&"move_left", &"move_right", &"move_forward", &"move_back", &"sprint"]


func _init() -> void:
	call_deferred("_run")


func _run() -> void:
	Engine.time_scale = TEST_TIME_SCALE
	var arguments := OS.get_cmdline_user_args()
	var report_path := (
		arguments[0]
		if not arguments.is_empty()
		else "res://assets/generated/approved/review/first_sortie_10_runs.json"
	)
	var run_count := maxi(1, int(arguments[1])) if arguments.size() > 1 else RUN_COUNT
	var first_seed := int(arguments[2]) if arguments.size() > 2 else FIRST_SEED
	var first_run_index := int(arguments[3]) if arguments.size() > 3 else 0
	var runs: Array[Dictionary] = []
	var total_value := 0
	var total_ammo_consumed := 0
	var total_distance := 0.0
	var total_combat_hits := 0
	var completed_runs := 0
	var extracted_runs := 0
	var death_reasons: Dictionary = {}
	var stuck_points: Array[String] = []
	for index: int in range(run_count):
		var run: Dictionary = await _run_scene_sortie(first_seed + index, first_run_index + index)
		print("FIRST SORTIE QA RUN %d/%d: %s %s" % [index + 1, run_count, run.outcome, run.stuck_points])
		runs.append(run)
		total_value += int(run.backpack_value)
		total_ammo_consumed += int(run.ammo_consumed)
		total_distance += float(run.distance_travelled)
		total_combat_hits += int(run.combat_hits)
		if bool(run.completed):
			completed_runs += 1
		if String(run.outcome) == "SUCCESS":
			extracted_runs += 1
		if not String(run.death_reason).is_empty():
			death_reasons[run.death_reason] = int(death_reasons.get(run.death_reason, 0)) + 1
		for point: String in run.stuck_points:
			if not stuck_points.has(point):
				stuck_points.append(point)

	var report := {
		"schema_version": 3,
		"method": "automated accelerated internal playthrough using an instantiated scrapyard scene, real Input actions, PlayerMotor movement without teleporting, live enemies and the gameplay physics raycast",
		"time_scale": TEST_TIME_SCALE,
		"run_count": run_count,
		"completed_runs": completed_runs,
		"extraction_rate": float(extracted_runs) / float(run_count),
		"death_reasons": death_reasons,
		"average_backpack_value": float(total_value) / float(run_count),
		"average_ammo_consumed": float(total_ammo_consumed) / float(run_count),
		"average_distance_travelled": total_distance / float(run_count),
		"total_combat_hits": total_combat_hits,
		"stuck_points": stuck_points,
		"runs": runs,
	}
	_release_all_actions()
	Engine.time_scale = 1.0
	if not _write_report(report_path, report):
		printerr("FIRST SORTIE QA ERROR: could not write %s" % report_path)
		quit(2)
		return
	await create_timer(0.1).timeout
	print("FIRST SORTIE QA: %d/%d live-input runs concluded; %d extracted; report=%s" % [completed_runs, run_count, extracted_runs, report_path])
	quit(0 if completed_runs == run_count and stuck_points.is_empty() else 1)


func _run_scene_sortie(seed: int, run_index: int) -> Dictionary:
	var stuck_points: Array[String] = []
	var packed := load("res://scenes/maps/scrapyard/scrapyard.tscn") as PackedScene
	var scene = packed.instantiate()
	scene.raid_seed = seed
	root.add_child(scene)
	for _frame: int in range(6):
		await physics_frame

	var player = scene.player
	var player_total_before: float = player.health_state.health + player.health_state.armor
	var enemies: Array = scene.dynamic_actors.get_children()
	var prototype_ids: Dictionary = {}
	for enemy in enemies:
		prototype_ids[enemy.prototype_id] = true
	if prototype_ids.size() != 5:
		stuck_points.append("enemy_prototypes")

	var input_action_frames := 0
	var distance_travelled := 0.0
	var click_target: Vector3 = player.global_position + Vector3(2.6, 0.0, 0.0)
	var click_move: Dictionary = await _click_ground_and_wait(scene, click_target, 80)
	input_action_frames += int(click_move.frames)
	distance_travelled += float(click_move.distance)
	if not click_move.arrived:
		stuck_points.append("click_movement")
	if scene.tutorial.current_task_id() != &"search":
		stuck_points.append("movement_tutorial")

	var selected_weapon: StringName = WEAPON_IDS[run_index % WEAPON_IDS.size()]
	await _tap_action(StringName("weapon_%d" % (run_index % WEAPON_IDS.size() + 1)))
	input_action_frames += 1
	if player.weapon.definition_id != selected_weapon:
		stuck_points.append("weapon_equip")

	var target = _nearest_living_enemy(player, enemies)
	var combat_hits := 0
	var shots_fired := 0
	var ammo_before: int = player.weapon.current_ammo
	if target == null:
		stuck_points.append("combat_target")
	else:
		var stand_off := _stand_off_position(player.global_position, target.global_position, minf(7.0, player.weapon.effective_range * 0.55))
		var approach: Dictionary = await _drive_player(scene, stand_off, 1.1, 260)
		input_action_frames += int(approach.frames)
		distance_travelled += float(approach.distance)
		if not player.health_state.is_dead:
			target = _select_attack_target(scene, enemies)
			if target == null:
				target = _nearest_living_enemy(player, enemies)
				if target != null:
					stand_off = _stand_off_position(player.global_position, target.global_position, minf(5.0, player.weapon.effective_range * 0.4))
					var second_approach: Dictionary = await _drive_player(scene, stand_off, 1.1, 220)
					input_action_frames += int(second_approach.frames)
					distance_travelled += float(second_approach.distance)
					target = _select_attack_target(scene, enemies)
			if target == null:
				target = _nearest_living_enemy(player, enemies)
			if target != null:
				var combat: Dictionary = await _fire_with_primary_input(scene, target, 6)
				input_action_frames += int(combat.frames)
				combat_hits = int(combat.hits)
				shots_fired = int(combat.shots)
				if combat_hits == 0:
					stuck_points.append("combat_hitscan")

	var container = _nearest_reachable_node(scene, player, scene.interactables.get_children(), 1.7)
	if container == null:
		stuck_points.append("container_target")
	elif not player.health_state.is_dead:
		var to_container: Dictionary = await _drive_player(scene, container.global_position, 1.35, 520)
		input_action_frames += int(to_container.frames)
		distance_travelled += float(to_container.distance)
		if not to_container.arrived:
			stuck_points.append("container_path")
		else:
			Input.action_press("interact")
			for _frame: int in range(100):
				input_action_frames += 1
				await physics_frame
				if not scene.carried_items.is_empty() or player.health_state.is_dead:
					break
			Input.action_release("interact")
			await physics_frame
			if scene.carried_items.is_empty() and not player.health_state.is_dead:
				stuck_points.append("search")
			if scene.tutorial.current_task_id() != &"extract" and not player.health_state.is_dead:
				stuck_points.append("search_tutorial")

	if not player.health_state.is_dead:
		var to_extract: Dictionary = await _drive_player(scene, scene.extraction_west.global_position, 2.25, 720)
		input_action_frames += int(to_extract.frames)
		distance_travelled += float(to_extract.distance)
		if not to_extract.arrived and not player.health_state.is_dead:
			stuck_points.append("extraction_path")
		elif not player.health_state.is_dead:
			Input.action_press("interact")
			for _frame: int in range(260):
				input_action_frames += 1
				await physics_frame
				if scene.raid_state.is_terminal():
					break
			Input.action_release("interact")
			await physics_frame
			if scene.raid_state.state != &"SUCCESS" and not player.health_state.is_dead:
				stuck_points.append("extraction")
			if not scene.tutorial.is_complete() and scene.raid_state.state == &"SUCCESS":
				stuck_points.append("extraction_tutorial")

	var backpack_value := _backpack_value(scene.carried_items)
	var backpack_stacks: int = scene.carried_items.size()
	var player_damage_taken := maxf(0.0, player_total_before - player.health_state.health - player.health_state.armor)
	var death_reason := "combat" if player.health_state.is_dead else ""
	if combat_hits == 0 and player_damage_taken <= 0.0:
		stuck_points.append("combat_evidence")
	var outcome := String(scene.raid_state.state)
	var concluded: bool = scene.raid_state.is_terminal() and stuck_points.is_empty()
	var ammo_consumed: int = ammo_before - player.weapon.current_ammo
	_release_all_actions()
	_stop_audio(scene)
	await create_timer(0.12).timeout
	root.remove_child(scene)
	scene.free()
	await process_frame
	await process_frame
	return {
		"run": run_index + 1,
		"seed": seed,
		"weapon_id": String(selected_weapon),
		"outcome": outcome,
		"completed": concluded,
		"death_reason": death_reason,
		"backpack_stacks": backpack_stacks,
		"backpack_value": backpack_value,
		"ammo_consumed": ammo_consumed,
		"shots_fired": shots_fired,
		"combat_hits": combat_hits,
		"player_damage_taken": snappedf(player_damage_taken, 0.01),
		"input_action_frames": input_action_frames,
		"distance_travelled": snappedf(distance_travelled, 0.01),
		"movement_modes": ["mouse_click_ground", "keyboard_wasd"],
		"enemies_active_during_combat": true,
		"used_direct_position_assignment": false,
		"stuck_points": stuck_points,
	}


func _click_ground_and_wait(scene: Node, destination: Vector3, maximum_frames: int) -> Dictionary:
	var player = scene.player
	var start: Vector3 = player.global_position
	var previous := start
	var distance := 0.0
	var screen_position: Vector2 = scene.get_node("Camera").unproject_position(destination + Vector3.UP * 0.05)
	_set_mouse_position(scene, screen_position)
	await process_frame
	_send_primary_mouse_button(scene, screen_position, true)
	await physics_frame
	_send_primary_mouse_button(scene, screen_position, false)
	var frames := 1
	for _frame: int in range(maximum_frames):
		await physics_frame
		frames += 1
		distance += previous.distance_to(player.global_position)
		previous = player.global_position
		if player.global_position.distance_to(destination) <= player.click_arrival_distance + 0.3:
			return {"arrived": true, "frames": frames, "distance": distance}
		if player.health_state.is_dead:
			break
	return {"arrived": false, "frames": frames, "distance": distance}


func _drive_player(scene: Node, destination: Vector3, arrival_distance: float, maximum_frames: int) -> Dictionary:
	var player = scene.player
	var path: PackedVector3Array = NavigationServer3D.map_get_path(
		scene.navigation_region.get_navigation_map(),
		player.global_position,
		destination,
		false
	)
	if path.is_empty():
		path = PackedVector3Array([destination])
	var waypoint_index := 0
	var previous: Vector3 = player.global_position
	var distance := 0.0
	var frames := 0
	while frames < maximum_frames and not player.health_state.is_dead:
		if player.global_position.distance_to(destination) <= arrival_distance:
			_release_movement_actions()
			return {"arrived": true, "frames": frames, "distance": distance}
		while waypoint_index < path.size() - 1 and player.global_position.distance_to(path[waypoint_index]) <= 0.65:
			waypoint_index += 1
		var target: Vector3 = path[mini(waypoint_index, path.size() - 1)]
		if waypoint_index == path.size() - 1 and player.global_position.distance_to(target) <= 0.5:
			_release_movement_actions()
			return {"arrived": player.global_position.distance_to(destination) <= arrival_distance, "frames": frames, "distance": distance}
		_set_movement_actions(target - player.global_position)
		await physics_frame
		frames += 1
		distance += previous.distance_to(player.global_position)
		previous = player.global_position
	_release_movement_actions()
	return {"arrived": player.global_position.distance_to(destination) <= arrival_distance, "frames": frames, "distance": distance}


func _fire_with_primary_input(scene: Node, target: Node3D, maximum_shots: int) -> Dictionary:
	var player = scene.player
	var hits := 0
	var shots := 0
	var frames := 0
	for _shot: int in range(maximum_shots):
		if not is_instance_valid(target) or target.state == &"DEAD" or player.health_state.is_dead:
			break
		var before_total: float = target.health_state.health + target.health_state.armor
		var before_ammo: int = player.weapon.current_ammo
		var screen_position: Vector2 = scene.get_node("Camera").unproject_position(target.global_position + Vector3.UP * 0.9)
		_set_mouse_position(scene, screen_position)
		await process_frame
		_send_primary_mouse_button(scene, screen_position, true)
		await physics_frame
		_send_primary_mouse_button(scene, screen_position, false)
		await physics_frame
		frames += 2
		if player.weapon.current_ammo < before_ammo:
			shots += 1
		var after_total: float = target.health_state.health + target.health_state.armor
		if after_total < before_total:
			hits += 1
			if target.state == &"DEAD":
				break
		var cooldown_frames := ceili(Engine.physics_ticks_per_second * 60.0 / player.weapon.rounds_per_minute) + 2
		for _wait: int in range(cooldown_frames):
			await physics_frame
			frames += 1
	return {"hits": hits, "shots": shots, "frames": frames}


func _tap_action(action: StringName) -> void:
	Input.action_press(action)
	await physics_frame
	Input.action_release(action)
	await physics_frame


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
	if pressed:
		Input.action_press("primary_action")
	else:
		Input.action_release("primary_action")


func _set_movement_actions(offset: Vector3) -> void:
	Input.action_release("move_left")
	Input.action_release("move_right")
	Input.action_release("move_forward")
	Input.action_release("move_back")
	if offset.x < -0.12:
		Input.action_press("move_left")
	elif offset.x > 0.12:
		Input.action_press("move_right")
	if offset.z < -0.12:
		Input.action_press("move_forward")
	elif offset.z > 0.12:
		Input.action_press("move_back")
	Input.action_press("sprint")


func _release_movement_actions() -> void:
	for action: StringName in MOVEMENT_ACTIONS:
		Input.action_release(action)


func _release_all_actions() -> void:
	_release_movement_actions()
	for action: StringName in [&"primary_action", &"interact", &"fire", &"reload", &"weapon_1", &"weapon_2", &"weapon_3", &"weapon_4"]:
		Input.action_release(action)


func _nearest_living_enemy(player: Node3D, enemies: Array):
	var candidates: Array = []
	for enemy in enemies:
		if enemy.state != &"DEAD":
			candidates.append(enemy)
	return _nearest_node(player, candidates, false)


func _select_attack_target(scene: Node, enemies: Array):
	var player = scene.player
	var camera := scene.get_node("Camera") as Camera3D
	var viewport_size := camera.get_viewport().get_visible_rect().size
	var best_target
	var best_distance := INF
	for enemy in enemies:
		if enemy.state == &"DEAD" or camera.is_position_behind(enemy.global_position + Vector3.UP * 0.9):
			continue
		var screen_position := camera.unproject_position(enemy.global_position + Vector3.UP * 0.9)
		if screen_position.x < 100.0 or screen_position.x > viewport_size.x - 100.0:
			continue
		if screen_position.y < 100.0 or screen_position.y > viewport_size.y - 100.0:
			continue
		var origin: Vector3 = player.global_position + Vector3.UP * 1.12
		var target_position: Vector3 = enemy.global_position + Vector3.UP * 0.9
		if origin.distance_to(target_position) > player.weapon.effective_range:
			continue
		var query := PhysicsRayQueryParameters3D.create(origin, target_position, player.weapon_collision_mask)
		query.exclude = [player.get_rid()]
		var hit: Dictionary = player.get_world_3d().direct_space_state.intersect_ray(query)
		var collider = hit.get("collider")
		if collider != enemy and (collider == null or collider.get_parent() != enemy):
			continue
		var distance: float = player.global_position.distance_to(enemy.global_position)
		if distance < best_distance:
			best_target = enemy
			best_distance = distance
	return best_target


func _nearest_reachable_node(scene: Node, player: Node3D, nodes: Array, maximum_endpoint_distance: float):
	var nearest
	var nearest_path_length := INF
	for node in nodes:
		if node.get("contents_taken") == true:
			continue
		var path: PackedVector3Array = NavigationServer3D.map_get_path(
			scene.navigation_region.get_navigation_map(),
			player.global_position,
			node.global_position,
			false
		)
		if path.is_empty() or path[path.size() - 1].distance_to(node.global_position) > maximum_endpoint_distance:
			continue
		var path_length := 0.0
		for index: int in range(1, path.size()):
			path_length += path[index - 1].distance_to(path[index])
		if path_length < nearest_path_length:
			nearest = node
			nearest_path_length = path_length
	return nearest


func _nearest_node(player: Node3D, nodes: Array, skip_taken: bool):
	var nearest
	var nearest_distance := INF
	for node in nodes:
		if skip_taken and node.get("contents_taken") == true:
			continue
		var distance := player.global_position.distance_to(node.global_position)
		if distance < nearest_distance:
			nearest = node
			nearest_distance = distance
	return nearest


func _stand_off_position(player_position: Vector3, target_position: Vector3, distance: float) -> Vector3:
	var away := player_position - target_position
	away.y = 0.0
	if away.is_zero_approx():
		away = Vector3.BACK
	return target_position + away.normalized() * distance


func _backpack_value(items: Array) -> int:
	var total := 0
	for item: Dictionary in items:
		var item_id := String(item.get("definition_id", ""))
		var definition := load("res://content/items/%s.tres" % item_id)
		if definition != null:
			total += int(definition.base_value) * int(item.get("stack_count", 1))
	return total


func _stop_audio(scene: Node) -> void:
	for player: AudioStreamPlayer in scene.find_children("*", "AudioStreamPlayer", true, false):
		player.stop()
		player.stream = null
	for player: AudioStreamPlayer3D in scene.find_children("*", "AudioStreamPlayer3D", true, false):
		player.stop()
		player.stream = null


func _write_report(report_path: String, report: Dictionary) -> bool:
	var absolute_path := ProjectSettings.globalize_path(report_path) if report_path.begins_with("res://") else report_path
	if DirAccess.make_dir_recursive_absolute(absolute_path.get_base_dir()) != OK:
		return false
	var file := FileAccess.open(absolute_path, FileAccess.WRITE)
	if file == null:
		return false
	file.store_string(JSON.stringify(report, "\t") + "\n")
	return true
