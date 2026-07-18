extends SceneTree


func _init() -> void:
	call_deferred("_run")


func _run() -> void:
	var packed := load("res://scenes/maps/scrapyard/scrapyard.tscn") as PackedScene
	if packed == null:
		_fail("scrapyard scene did not load")
		return
	var scene = packed.instantiate()
	root.add_child(scene)
	for _frame: int in range(8):
		await physics_frame
	var player = scene.player
	var enemies: Array = scene.dynamic_actors.get_children()
	if enemies.is_empty():
		_fail("scrapyard has no enemies")
		return
	for enemy in enemies:
		enemy.set_physics_process(false)
	var target: Node3D = enemies[0] as Node3D
	var camera := scene.get_node("Camera") as Camera3D
	Input.action_press("move_right")
	await physics_frame
	await physics_frame
	Input.action_release("move_right")
	var player_right_direction: StringName = player.remaster_sprite.current_direction
	Input.action_press("move_left")
	await physics_frame
	await physics_frame
	Input.action_release("move_left")
	var player_left_direction: StringName = player.remaster_sprite.current_direction
	if player_right_direction == player_left_direction:
		_fail("opposite player movement did not switch directional art")
		return
	var player_frame: String = player.remaster_sprite.visible_frame_path()
	if not player_frame.contains("player_pistol"):
		_fail("player is not rendering the directional character set: %s" % player_frame)
		return

	target.state = &"ENGAGE"
	target.target_actor = player
	target.global_position = player.global_position + Vector3(4.5, 0.0, 0.0)
	await physics_frame
	target._update_sprite_facing()
	var enemy_right_direction: StringName = target.remaster_sprite.current_direction
	target.global_position = player.global_position + Vector3(-4.5, 0.0, 0.0)
	await physics_frame
	target._update_sprite_facing()
	var enemy_left_direction: StringName = target.remaster_sprite.current_direction
	if enemy_right_direction == enemy_left_direction:
		_fail("opposite enemy facings did not switch directional art")
		return
	var enemy_frame: String = target.remaster_sprite.visible_frame_path()
	if not enemy_frame.contains("characters/") or not enemy_frame.contains("enemy_"):
		_fail("enemy is not rendering its directional character set")
		return

	var hit: Dictionary = {}
	var direct_hit: Dictionary = {}
	var screen_position := Vector2.ZERO
	for offset: Vector3 in [
		Vector3(4.5, 0.0, 0.0),
		Vector3(-4.5, 0.0, 0.0),
		Vector3(0.0, 0.0, 4.5),
		Vector3(0.0, 0.0, -4.5),
		Vector3(3.2, 0.0, 3.2),
		Vector3(-3.2, 0.0, -3.2),
	]:
		target.global_position = player.global_position + offset
		await physics_frame
		await physics_frame
		var silhouette_point: Vector3 = target.global_position + Vector3.UP * 1.82
		screen_position = camera.unproject_position(silhouette_point)
		var ray_origin := camera.project_ray_origin(screen_position)
		var ray_direction := camera.project_ray_normal(screen_position)
		hit = player.input_source.raycast_primary(ray_origin, ray_direction)
		var pointer_collider = hit.get("collider")
		if pointer_collider == null or pointer_collider.name != &"ClickHitProxy":
			continue
		var weapon_origin: Vector3 = player.global_position + Vector3.UP * 1.12
		direct_hit = player._query_weapon_hit((hit.position - weapon_origin).normalized())
		var weapon_collider = direct_hit.get("collider")
		if weapon_collider == target or (weapon_collider != null and weapon_collider.get_parent() == target):
			break
		hit = {}
	var collider = hit.get("collider")
	if collider == null or collider.name != &"ClickHitProxy":
		_fail("could not place a visible enemy for an upper-silhouette click")
		return

	var before_ammo: int = player.weapon.current_ammo
	var before_health: float = target.health_state.health + target.health_state.armor
	_set_mouse_position(scene, screen_position)
	await process_frame
	_send_primary_mouse_button(scene, screen_position, true)
	await physics_frame
	_send_primary_mouse_button(scene, screen_position, false)
	await physics_frame
	if player.weapon.current_ammo >= before_ammo:
		_fail("enemy silhouette click did not consume ammunition")
		return
	var after_health: float = target.health_state.health + target.health_state.armor
	if after_health >= before_health:
		var direct_collider = direct_hit.get("collider")
		_fail("enemy silhouette click did not damage the target; direct collider=%s" % (direct_collider.name if direct_collider != null else "none"))
		return
	Input.action_release("primary_action")
	_stop_audio(scene)
	await create_timer(0.12).timeout
	root.remove_child(scene)
	scene.free()
	await process_frame
	await process_frame
	print("CLICK COMBAT PASS: upper silhouette selected, fired, and dealt damage")
	call_deferred("_finish_success")


func _finish_success() -> void:
	await process_frame
	quit(0)


func _stop_audio(scene: Node) -> void:
	for player: AudioStreamPlayer in scene.find_children("*", "AudioStreamPlayer", true, false):
		player.stop()
		player.stream = null
	for player: AudioStreamPlayer3D in scene.find_children("*", "AudioStreamPlayer3D", true, false):
		player.stop()
		player.stream = null


func _set_mouse_position(scene: Node, screen_position: Vector2) -> void:
	Input.warp_mouse(screen_position)
	var motion := InputEventMouseMotion.new()
	motion.position = screen_position
	motion.global_position = screen_position
	Input.parse_input_event(motion)
	scene.get_viewport().push_input(motion, true)


func _send_primary_mouse_button(scene: Node, screen_position: Vector2, pressed: bool) -> void:
	var button := InputEventMouseButton.new()
	button.button_index = MOUSE_BUTTON_LEFT
	button.position = screen_position
	button.global_position = screen_position
	button.pressed = pressed
	Input.parse_input_event(button)
	scene.get_viewport().push_input(button, true)
	if pressed:
		Input.action_press("primary_action")
	else:
		Input.action_release("primary_action")


func _fail(message: String) -> void:
	printerr("CLICK COMBAT FAIL: %s" % message)
	quit(1)
