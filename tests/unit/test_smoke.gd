extends RefCounted


func run(context) -> void:
	var bootstrap_script := load("res://src/app/bootstrap.gd")
	context.assert_true(bootstrap_script != null, "bootstrap script must load")
	context.assert_equal(
		ProjectSettings.get_setting("rendering/renderer/rendering_method"),
		"mobile",
		"project uses the mobile renderer"
	)
	context.assert_equal(
		Vector2i(
			ProjectSettings.get_setting("display/window/size/viewport_width"),
			ProjectSettings.get_setting("display/window/size/viewport_height")
		),
		Vector2i(1280, 800),
		"project has a 16:10 reference viewport"
	)
	context.complete_suite()
