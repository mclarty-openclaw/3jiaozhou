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
	var bootstrap_scene := load("res://scenes/bootstrap/bootstrap.tscn") as PackedScene
	context.assert_true(bootstrap_scene != null, "bootstrap scene must load")
	if bootstrap_scene != null:
		var bootstrap = bootstrap_scene.instantiate()
		context.assert_true(bootstrap.has_node("Stage/Scrapyard"), "current build boots into complete scrapyard raid loop")
		context.assert_true(bootstrap.has_node("AppStateMachine"), "scene transitions are owned by the app state machine")
		bootstrap.free()
	context.complete_suite()
