extends SceneTree


func _init() -> void:
	call_deferred("_capture")


func _capture() -> void:
	root.size = Vector2i(1280, 800)
	OS.set_environment("GODOT_QA_CAPTURE", "1")
	var packed := load("res://scenes/maps/scrapyard/scrapyard.tscn") as PackedScene
	if packed == null:
		printerr("ACTOR ACTION CAPTURE ERROR: scrapyard scene did not load")
		quit(1)
		return
	var scene = packed.instantiate()
	root.add_child(scene)
	for _frame: int in range(8):
		await process_frame

	var player = scene.player
	var camera := scene.get_node("Camera") as Camera3D
	camera.size = 14.0
	player.set_physics_process(false)
	player.remaster_sprite.set_process(false)
	player.remaster_sprite.face_world_direction(Vector3.RIGHT, camera)
	player.remaster_sprite.set_motion_state(true, false)
	player.remaster_sprite._process(0.13)

	var offsets := [
		Vector3(-3.6, 0.0, -2.0),
		Vector3(0.0, 0.0, -3.4),
		Vector3(3.6, 0.0, -2.0),
		Vector3(-2.8, 0.0, 2.5),
		Vector3(2.8, 0.0, 2.5),
	]
	var facings := [Vector3.FORWARD, Vector3.RIGHT, Vector3.BACK, Vector3.LEFT, Vector3(1.0, 0.0, 1.0)]
	var actions := [&"fire", &"reload", &"melee", &"hit", &"run"]
	var enemies: Array = scene.dynamic_actors.get_children()
	for index: int in range(mini(enemies.size(), offsets.size())):
		var enemy = enemies[index]
		enemy.set_physics_process(false)
		enemy.remaster_sprite.set_process(false)
		enemy.global_position = player.global_position + offsets[index]
		enemy.remaster_sprite.face_world_direction(facings[index], camera)
		match actions[index]:
			&"run":
				enemy.remaster_sprite.set_motion_state(true, true)
				enemy.remaster_sprite._process(0.09)
			&"hit":
				enemy.remaster_sprite.flash_hit()
			&"melee":
				enemy.remaster_sprite.play_action(&"melee", 0.36)
				enemy.remaster_sprite._process(0.1)
			_:
				enemy.remaster_sprite.play_action(actions[index], 1.0)

	var muzzle_flash := player.get_node_or_null("WeaponMount/MuzzleFlash") as GeometryInstance3D
	if muzzle_flash != null:
		muzzle_flash.visible = true
	for _frame: int in range(3):
		await process_frame
	await RenderingServer.frame_post_draw
	var output_path := "res://assets/generated/approved/review/actor_actions_runtime.png"
	var image := root.get_texture().get_image()
	var error := image.save_png(ProjectSettings.globalize_path(output_path))
	_stop_audio(scene)
	await create_timer(0.12).timeout
	root.remove_child(scene)
	scene.free()
	await process_frame
	await process_frame
	if error != OK:
		printerr("ACTOR ACTION CAPTURE ERROR: %s" % error_string(error))
		quit(2)
		return
	print("ACTOR ACTION CAPTURE PASS: %s" % output_path)
	quit(0)


func _stop_audio(scene: Node) -> void:
	for player: AudioStreamPlayer in scene.find_children("*", "AudioStreamPlayer", true, false):
		player.stop()
		player.stream = null
	for player: AudioStreamPlayer3D in scene.find_children("*", "AudioStreamPlayer3D", true, false):
		player.stop()
		player.stream = null
