extends SceneTree

const OUTPUT_PATH := "res://assets/generated/approved/review/clinic_interior_runtime.png"


func _init() -> void:
	call_deferred("_capture")


func _capture() -> void:
	root.size = Vector2i(1280, 800)
	OS.set_environment("GODOT_QA_CAPTURE", "1")
	var packed := load("res://scenes/maps/scrapyard/scrapyard.tscn") as PackedScene
	if packed == null:
		printerr("CLINIC CAPTURE ERROR: scrapyard scene did not load")
		quit(1)
		return
	var scene = packed.instantiate()
	root.add_child(scene)
	for _frame: int in range(10):
		await process_frame
	var entered: Dictionary = scene.enter_building_now(&"clinic")
	if not entered.accepted:
		printerr("CLINIC CAPTURE ERROR: direct interior transition failed")
		quit(2)
		return
	var interior: ClinicInterior = scene.clinic_interior
	scene.player.global_position = interior.to_global(Vector3(0, 0.1, 1.25))
	scene.player.cancel_click_movement()
	var camera := scene.get_node("Camera") as Camera3D
	camera.size = 16.5
	for _frame: int in range(12):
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
		printerr("CLINIC CAPTURE ERROR: %s" % error_string(error))
		quit(3)
		return
	print("CLINIC CAPTURE PASS: %s" % OUTPUT_PATH)
	quit(0)


func _stop_runtime(scene: Node) -> void:
	for player: AudioStreamPlayer in scene.find_children("*", "AudioStreamPlayer", true, false):
		player.stop()
		player.stream = null
	for player: AudioStreamPlayer3D in scene.find_children("*", "AudioStreamPlayer3D", true, false):
		player.stop()
		player.stream = null
