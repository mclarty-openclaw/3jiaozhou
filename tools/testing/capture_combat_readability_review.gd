extends SceneTree

const OUTPUT_PATH := "res://assets/generated/approved/review/combat_readability_runtime.png"


func _init() -> void:
	call_deferred("_capture")


func _capture() -> void:
	root.size = Vector2i(1280, 800)
	OS.set_environment("GODOT_QA_CAPTURE", "1")
	var packed := load("res://scenes/maps/scrapyard/scrapyard.tscn") as PackedScene
	if packed == null:
		printerr("COMBAT READABILITY CAPTURE ERROR: scrapyard scene did not load")
		quit(1)
		return
	var scene = packed.instantiate()
	root.add_child(scene)
	for _frame: int in range(10):
		await process_frame
	var portal: Node3D = scene.clinic_exterior_portal
	var player: Node3D = scene.player
	var camera := scene.get_node("Camera") as Camera3D
	player.set_physics_process(false)
	player.global_position = portal.global_position + Vector3(-4.2, 0.1, 4.3)
	player.remaster_sprite.face_world_direction(Vector3(1.0, 0.0, -0.2), camera)
	var enemies: Array = scene.dynamic_actors.get_children()
	for enemy in enemies:
		enemy.set_physics_process(false)
		enemy.visible = false
	var enemy: Node3D = enemies[0]
	var enemy_position := portal.global_position + Vector3(4.0, 0.1, 2.8)
	enemy.global_position = enemy_position
	enemy.visible = true
	enemy.remaster_sprite.face_world_direction(player.global_position - enemy.global_position, camera)
	camera.size = 18.5
	camera.global_position = camera.calculate_follow_position(player.global_position, camera.global_transform.basis, camera.follow_distance)
	await process_frame

	var vfx = scene.get_node("GameplayVfx")
	vfx.tracer_lifetime = 5.0
	var player_origin := player.global_position + Vector3.UP * 1.12
	var enemy_origin := enemy.global_position + Vector3.UP * 1.15
	vfx.show_shot(player_origin, enemy.global_position + Vector3.UP * 1.2, false, true)
	vfx.show_shot(enemy_origin, player.global_position + Vector3(1.25, 0.9, 0.4), true, false)
	scene.hud.show_hit_confirmation(camera.unproject_position(enemy.global_position + Vector3.UP * 1.2))
	scene.hud.hit_hold_remaining = 5.0
	scene.hud.show_incoming_fire({"glyph": "△", "angle_degrees": 52.0, "kind": &"incoming"})
	var muzzle_flash := player.get_node_or_null("WeaponMount/MuzzleFlash") as GeometryInstance3D
	if muzzle_flash != null:
		muzzle_flash.visible = true
	for _frame: int in range(3):
		await process_frame
	await RenderingServer.frame_post_draw
	var image := root.get_texture().get_image()
	var error := image.save_png(ProjectSettings.globalize_path(OUTPUT_PATH))
	_stop_runtime(scene)
	root.remove_child(scene)
	scene.free()
	await process_frame
	await process_frame
	if error != OK:
		printerr("COMBAT READABILITY CAPTURE ERROR: %s" % error_string(error))
		quit(2)
		return
	print("COMBAT READABILITY CAPTURE PASS: %s" % OUTPUT_PATH)
	quit(0)


func _stop_runtime(scene: Node) -> void:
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
