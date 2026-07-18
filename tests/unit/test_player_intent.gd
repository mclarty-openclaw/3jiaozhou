extends RefCounted


func run(context) -> void:
	var intent_script := load("res://src/authority/player_intent.gd")
	var input_source_script := load("res://src/gameplay/characters/player_input_source.gd")
	var motor_script := load("res://src/gameplay/characters/player_motor.gd")
	context.assert_true(intent_script != null, "player intent script must load")
	context.assert_true(input_source_script != null, "player input source script must load")
	context.assert_true(motor_script != null, "player motor script must load")
	if intent_script == null or input_source_script == null or motor_script == null:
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
	context.assert_true(
		stationary_sprint.get("sprint_held") == true,
		"intent retains raw Shift state for an existing click destination"
	)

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

	var click_target := Vector3(8.0, 0.0, -4.0)
	var click_intent = intent_script.create(Vector2.ZERO, click_target, {
		"has_move_target": true,
		"move_target": click_target,
	})
	context.assert_true(click_intent.get("has_move_target") == true, "left-click intent carries a move target")
	context.assert_equal(click_intent.get("move_target"), click_target, "left-click target position is preserved")
	context.assert_true(InputMap.has_action("primary_action"), "left mouse primary action is configured")
	context.assert_true(
		input_source_script.has_method("should_issue_ground_move"),
		"primary action classifies ground hits before moving"
	)
	if input_source_script.has_method("should_issue_ground_move"):
		context.assert_true(
			input_source_script.should_issue_ground_move({"position": click_target}, false),
			"ground hit issues a move command"
		)
		context.assert_false(
			input_source_script.should_issue_ground_move({}, false),
			"missing ground hit does not issue a move command"
		)
		context.assert_false(
			input_source_script.should_issue_ground_move({"position": click_target}, true),
			"UI click does not issue a move command"
		)

	context.assert_true(
		motor_script.has_method("resolve_movement_direction"),
		"player motor exposes deterministic click movement resolution"
	)
	context.assert_true(
		motor_script.has_method("resolve_sprint"),
		"player motor resolves Shift while following a click destination"
	)
	context.assert_true(
		motor_script.has_method("marker_position"),
		"click marker placement clears the ground surface"
	)
	context.assert_true(
		motor_script.has_method("resolve_move_speed"),
		"player motor exposes aim-aware movement speed"
	)
	if motor_script.has_method("resolve_movement_direction"):
		var click_direction: Vector2 = motor_script.resolve_movement_direction(
			Vector3.ZERO, Vector2.ZERO, true, Vector3(3.0, 0.0, 4.0), 0.2
		)
		context.assert_equal(click_direction, Vector2(0.6, 0.8), "click movement heads toward destination")
		var keyboard_direction: Vector2 = motor_script.resolve_movement_direction(
			Vector3.ZERO, Vector2.LEFT, true, Vector3(3.0, 0.0, 4.0), 0.2
		)
		context.assert_equal(keyboard_direction, Vector2.LEFT, "WASD immediately overrides click movement")
		var arrived_direction: Vector2 = motor_script.resolve_movement_direction(
			Vector3(3.0, 0.0, 3.95), Vector2.ZERO, true, Vector3(3.0, 0.0, 4.0), 0.2
		)
		context.assert_equal(arrived_direction, Vector2.ZERO, "click movement stops inside arrival radius")
	if motor_script.has_method("resolve_sprint"):
		context.assert_true(
			motor_script.resolve_sprint(false, true, true, false),
			"holding Shift keeps click navigation sprinting after the click frame"
		)
	if motor_script.has_method("marker_position"):
		context.assert_true(
			motor_script.marker_position(Vector3.ZERO).y > 0.1,
			"destination marker sits above the graybox ground top"
		)
	if motor_script.has_method("resolve_move_speed"):
		context.assert_approx(
			motor_script.resolve_move_speed(4.5, false, true, 1.5, 0.65),
			2.925,
			"precise aim slows movement for stable shooting"
		)
		context.assert_approx(
			motor_script.resolve_move_speed(4.5, true, false, 1.5, 0.65),
			6.75,
			"sprint speed remains unchanged outside precise aim"
		)
	input_source.free()
	context.complete_suite()
