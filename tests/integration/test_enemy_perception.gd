extends RefCounted


func run(context) -> void:
	var sensor_script := load("res://src/gameplay/ai/perception_sensor.gd")
	var noise_script := load("res://src/gameplay/ai/noise_event.gd")
	var brain_script := load("res://src/gameplay/ai/enemy_brain.gd")
	context.assert_true(sensor_script != null, "perception sensor script must load")
	context.assert_true(noise_script != null, "noise event script must load")
	context.assert_true(brain_script != null, "perception integration brain must load")
	if sensor_script == null or noise_script == null or brain_script == null:
		context.complete_suite()
		return

	var observer := Vector3.ZERO
	var forward := Vector3.FORWARD
	var target := Vector3(0, 0, -6)
	context.assert_true(
		sensor_script.can_see(observer, forward, target, 10.0, 90.0, true),
		"target inside range and field of view is visible"
	)
	context.assert_false(
		sensor_script.can_see(observer, forward, target, 10.0, 90.0, false),
		"wall obstruction blocks visual perception"
	)
	context.assert_false(
		sensor_script.can_see(observer, forward, Vector3(6, 0, 0), 10.0, 60.0, true),
		"target outside field of view is not visible"
	)

	var noise = noise_script.new()
	noise.configure(Vector3(3, 0, 4), 6.0, &"player", 1.5)
	context.assert_true(sensor_script.can_hear(Vector3.ZERO, noise), "noise inside radius is heard")
	context.assert_false(sensor_script.can_hear(Vector3(10, 0, 4), noise), "noise outside radius is ignored")
	var brain = brain_script.new()
	brain.configure(3.0, 1.0)
	context.assert_false(
		brain.observe_target(observer, forward, target, false),
		"runtime observation respects blocked line of sight"
	)
	context.assert_equal(brain.state, &"PATROL", "blocked target does not change runtime state")
	context.assert_true(
		brain.observe_target(observer, forward, target, true),
		"runtime observation acquires visible target"
	)
	context.assert_equal(brain.state, &"ENGAGE", "visible runtime target enters engage")
	brain.observe_target(observer, forward, target, false)
	context.assert_equal(brain.state, &"SEARCH", "runtime sight loss enters search")
	brain.on_noise_event(Vector3(2, 0, 0), 4.0, &"player", 2.0)
	context.assert_equal(brain.state, &"INVESTIGATE", "runtime noise broadcast reaches enemy listener")
	context.assert_true(brain.receive_noise(Vector3.ZERO, noise), "heard noise is forwarded to enemy brain")
	context.assert_equal(brain.state, &"INVESTIGATE", "heard noise triggers investigation")
	context.assert_equal(brain.last_known_position, noise.position, "brain stores noise position, not permanent actor tracking")
	brain.hearing_radius = 2.0
	context.assert_false(brain.receive_noise(Vector3.ZERO, noise), "prototype hearing radius limits otherwise loud noise")
	brain.free()
	context.complete_suite()
