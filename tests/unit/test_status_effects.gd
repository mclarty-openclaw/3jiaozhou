extends RefCounted


func run(context) -> void:
	var health_script := load("res://src/combat/health_state.gd")
	var status_script := load("res://src/combat/status_effect_service.gd")
	context.assert_true(health_script != null, "health state script must load for statuses")
	context.assert_true(status_script != null, "status effect service script must load")
	if health_script == null or status_script == null:
		context.complete_suite()
		return

	var target = health_script.new()
	target.configure(30.0, 0.0)
	status_script.apply_bleed(target, 4.0)
	context.assert_true(target.bleed_active, "bleed can be applied to a living target")
	status_script.advance(target, 1.99)
	context.assert_approx(target.health, 30.0, "bleed does not tick before two seconds")
	var ticks: Array = status_script.advance(target, 0.01)
	context.assert_equal(ticks.size(), 1, "bleed emits one tick every two seconds")
	context.assert_approx(target.health, 26.0, "bleed tick applies fixed damage")
	status_script.advance(target, 4.0)
	context.assert_approx(target.health, 18.0, "large steps apply every elapsed bleed tick")

	context.assert_true(status_script.use_bandage(target), "bandage clears active bleed")
	context.assert_false(target.bleed_active, "bandage removes bleed state")
	status_script.advance(target, 4.0)
	context.assert_approx(target.health, 18.0, "cleared bleed no longer deals damage")
	context.assert_false(status_script.use_bandage(target), "bandage is not consumed without bleed")

	var dead = health_script.new()
	dead.configure(1.0, 0.0)
	status_script.apply_bleed(dead, 2.0)
	status_script.advance(dead, 2.0)
	context.assert_true(dead.is_dead, "bleed can cause death through shared damage rules")
	context.assert_equal(dead.death_count, 1, "bleed death triggers once")
	status_script.advance(dead, 10.0)
	context.assert_equal(dead.death_count, 1, "dead actors stop processing status ticks")
	context.complete_suite()
