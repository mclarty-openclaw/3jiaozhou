extends SceneTree


func _init() -> void:
	call_deferred("_capture")


func _capture() -> void:
	var arguments := OS.get_cmdline_user_args()
	var output_path := (
		arguments[0]
		if not arguments.is_empty()
		else "res://assets/generated/approved/review/scrapyard_runtime.png"
	)
	root.size = Vector2i(1280, 800)
	OS.set_environment("GODOT_QA_CAPTURE", "1")
	var packed := load("res://scenes/maps/scrapyard/scrapyard.tscn") as PackedScene
	if packed == null:
		printerr("CAPTURE ERROR: scrapyard scene did not load")
		quit(1)
		return
	var scene := packed.instantiate()
	root.add_child(scene)
	for _frame: int in range(8):
		await process_frame
	await RenderingServer.frame_post_draw
	var image := root.get_texture().get_image()
	var absolute_path := ProjectSettings.globalize_path(output_path) if output_path.begins_with("res://") else output_path
	DirAccess.make_dir_recursive_absolute(absolute_path.get_base_dir())
	var error := image.save_png(absolute_path)
	for player: AudioStreamPlayer in scene.find_children("*", "AudioStreamPlayer", true, false):
		player.stop()
	for player: AudioStreamPlayer3D in scene.find_children("*", "AudioStreamPlayer3D", true, false):
		player.stop()
	for particles: GPUParticles3D in scene.find_children("*", "GPUParticles3D", true, false):
		particles.emitting = false
		particles.process_material = null
		particles.draw_pass_1 = null
	root.remove_child(scene)
	scene.free()
	await process_frame
	await process_frame
	if error != OK:
		printerr("CAPTURE ERROR: %s" % error_string(error))
		quit(2)
		return
	print("CAPTURE PASS: %s" % output_path)
	quit(0)
