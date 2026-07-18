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
	var target: Node3D = enemies[0] as Node3D
	target.set_physics_process(false)
	target.global_position = player.global_position + Vector3(0.0, 0.0, 4.5)
	await physics_frame

	var camera := scene.get_node("Camera") as Camera3D
	var silhouette_point: Vector3 = target.global_position + Vector3.UP * 1.82
	var screen_position := camera.unproject_position(silhouette_point)
	var ray_origin := camera.project_ray_origin(screen_position)
	var ray_direction := camera.project_ray_normal(screen_position)
	var hit: Dictionary = player.input_source.raycast_primary(ray_origin, ray_direction)
	var collider = hit.get("collider")
	if collider == null or collider.name != &"ClickHitProxy":
		_fail("upper silhouette click did not hit ClickHitProxy")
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
		_fail("enemy silhouette click did not damage the target")
		return
	print("CLICK COMBAT PASS: upper silhouette selected, fired, and dealt damage")
	quit(0)


func _set_mouse_position(scene: Node, screen_position: Vector2) -> void:
	var motion := InputEventMouseMotion.new()
	motion.position = screen_position
	motion.global_position = screen_position
	Input.parse_input_event(motion)
	scene.get_viewport().set_input_as_handled()


func _send_primary_mouse_button(scene: Node, screen_position: Vector2, pressed: bool) -> void:
	var button := InputEventMouseButton.new()
	button.button_index = MOUSE_BUTTON_LEFT
	button.position = screen_position
	button.global_position = screen_position
	button.pressed = pressed
	Input.parse_input_event(button)
	if pressed:
		Input.action_press("primary_action")
	else:
		Input.action_release("primary_action")
	scene.get_viewport().set_input_as_handled()


func _fail(message: String) -> void:
	printerr("CLICK COMBAT FAIL: %s" % message)
	quit(1)
