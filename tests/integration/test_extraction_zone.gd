extends RefCounted


func run(context) -> void:
	var state_script := load("res://src/domain/raid/raid_state.gd")
	var zone_script := load("res://src/gameplay/interaction/extraction_zone.gd")
	context.assert_true(state_script != null, "extraction raid state must load")
	context.assert_true(zone_script != null, "extraction zone script must load")
	if state_script == null or zone_script == null:
		context.complete_suite()
		return

	var raid = state_script.new()
	raid.start(90.0)
	var zone = zone_script.new()
	zone.configure(raid, 2.0, &"quest_fuse")
	context.assert_false(zone.begin(false, false).accepted, "dead actor cannot start extraction")
	context.assert_false(zone.begin(true, false).accepted, "required condition item blocks extraction")
	context.assert_true(zone.begin(true, true).accepted, "eligible actor starts extraction countdown")
	var pending: Dictionary = zone.advance(1.0, true)
	context.assert_equal(pending.state, &"extracting", "countdown remains active inside zone")
	context.assert_approx(pending.progress, 0.5, "extraction exposes normalized progress")
	var cancelled: Dictionary = zone.advance(0.1, false)
	context.assert_equal(cancelled.state, &"cancelled", "leaving zone cancels extraction")
	context.assert_equal(raid.state, &"ACTIVE", "cancelled extraction restores active raid")
	context.assert_true(zone.begin(true, true).accepted, "actor can restart cancelled extraction")
	var complete: Dictionary = zone.advance(2.0, true)
	context.assert_equal(complete.state, &"complete", "full countdown completes extraction")
	context.assert_equal(raid.state, &"SUCCESS", "zone completion settles raid terminal state")
	zone.free()

	var timed_out_raid = state_script.new()
	timed_out_raid.start(0.5)
	var interrupted_zone = zone_script.new()
	interrupted_zone.configure(timed_out_raid, 2.0)
	context.assert_true(interrupted_zone.begin(true, true).accepted, "second extraction starts before timeout")
	timed_out_raid.advance_time(0.5)
	var interrupted: Dictionary = interrupted_zone.advance(2.0, true)
	context.assert_equal(interrupted.state, &"failed", "terminal raid cannot be reported as successful extraction")
	context.assert_equal(timed_out_raid.state, &"TIMED_OUT", "failed extraction preserves prior terminal outcome")
	interrupted_zone.free()
	context.complete_suite()
