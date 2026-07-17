extends RefCounted


func run(context) -> void:
	var state_script := load("res://src/domain/raid/raid_state.gd")
	context.assert_true(state_script != null, "raid state script must load")
	if state_script == null:
		context.complete_suite()
		return
	var raid = state_script.new()
	context.assert_equal(raid.state, &"PREPARING", "raid begins in preparation")
	context.assert_false(raid.begin_extraction(), "cannot extract before raid starts")
	context.assert_true(raid.start(60.0), "prepared raid starts")
	context.assert_equal(raid.state, &"ACTIVE", "started raid is active")
	context.assert_true(raid.begin_extraction(), "active raid can begin extraction")
	context.assert_equal(raid.state, &"EXTRACTING", "extraction has explicit state")
	context.assert_true(raid.cancel_extraction(), "leaving extraction cancels countdown")
	context.assert_equal(raid.state, &"ACTIVE", "cancel returns to active raid")
	raid.advance_time(60.0)
	context.assert_equal(raid.state, &"TIMED_OUT", "raid timer reaches irreversible timeout")
	context.assert_false(raid.start(60.0), "terminal raid cannot restart")
	context.assert_false(raid.die(), "terminal timeout cannot change to death")

	var fatal = state_script.new()
	fatal.start(30.0)
	context.assert_true(fatal.die(), "active raid can end in death")
	context.assert_equal(fatal.state, &"DEAD", "death is a terminal outcome")
	context.assert_false(fatal.begin_extraction(), "dead raid cannot extract")
	context.complete_suite()
