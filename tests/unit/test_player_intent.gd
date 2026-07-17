extends RefCounted


func run(context) -> void:
	var intent_script := load("res://src/authority/player_intent.gd")
	var input_source_script := load("res://src/gameplay/characters/player_input_source.gd")
	context.assert_true(intent_script != null, "player intent script must load")
	context.assert_true(input_source_script != null, "player input source script must load")
	if intent_script == null or input_source_script == null:
		context.complete_suite()
		return

	var diagonal = intent_script.create(Vector2(1.0, 1.0), Vector3(4.0, 0.0, 2.0))
	context.assert_approx(diagonal.move.length(), 1.0, "diagonal movement is normalized")

	var aiming_sprint = intent_script.create(Vector2.RIGHT, Vector3.ZERO, {
		"wants_aim": true,
		"wants_sprint": true,
	})
	context.assert_true(aiming_sprint.wants_aim, "aim request is preserved")
	context.assert_false(aiming_sprint.wants_sprint, "aiming prevents sprinting")

	var stationary_sprint = intent_script.create(Vector2.ZERO, Vector3.ZERO, {
		"wants_sprint": true,
	})
	context.assert_false(stationary_sprint.wants_sprint, "stationary intent cannot sprint")

	var input_source = input_source_script.new()
	input_source.enabled = false
	var disabled_intent = input_source.build_intent(Vector2.RIGHT, Vector3(9.0, 0.0, 9.0), {
		"wants_fire": true,
		"wants_sprint": true,
	})
	context.assert_equal(disabled_intent.move, Vector2.ZERO, "disabled input produces no movement")
	context.assert_false(disabled_intent.wants_fire, "disabled input produces no fire request")
	context.assert_false(disabled_intent.wants_sprint, "disabled input produces no sprint request")

	var ground_point = input_source.project_to_ground(
		Vector3(1.0, 10.0, 3.0), Vector3(0.0, -1.0, 0.0), 0.0
	)
	context.assert_equal(ground_point, Vector3(1.0, 0.0, 3.0), "mouse ray projects onto ground")
	input_source.free()
	context.complete_suite()
