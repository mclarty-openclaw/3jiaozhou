extends RefCounted


func run(context) -> void:
	var camera_script := load("res://src/gameplay/characters/isometric_camera.gd")
	context.assert_true(camera_script != null, "isometric camera script must load")
	if camera_script == null:
		context.complete_suite()
		return
	context.assert_true(
		camera_script.has_method("calculate_follow_position"),
		"camera exposes deterministic follow framing"
	)
	if camera_script.has_method("calculate_follow_position"):
		var target_position := Vector3(3.0, 0.0, -2.0)
		var camera_basis := Basis.from_euler(Vector3(deg_to_rad(-55.0), deg_to_rad(45.0), 0.0))
		var camera_position: Vector3 = camera_script.calculate_follow_position(
			target_position, camera_basis, 17.0
		)
		var view_direction := -camera_basis.z.normalized()
		var target_direction := (target_position - camera_position).normalized()
		context.assert_true(
			view_direction.is_equal_approx(target_direction),
			"fixed camera forward axis points at its target"
		)
	context.complete_suite()
