extends RefCounted


func run(context) -> void:
	var health_script := load("res://src/combat/health_state.gd")
	var damage_script := load("res://src/combat/damage_service.gd")
	context.assert_true(health_script != null, "health state script must load")
	context.assert_true(damage_script != null, "damage service script must load")
	if health_script == null or damage_script == null:
		context.complete_suite()
		return

	var armored = health_script.new()
	armored.configure(100.0, 40.0)
	var result: Dictionary = damage_script.apply_damage(armored, 50.0, 0.5)
	context.assert_approx(result.absorbed, 25.0, "armor absorbs the configured fraction")
	context.assert_approx(armored.armor, 15.0, "absorbed damage consumes armor durability")
	context.assert_approx(armored.health, 75.0, "unabsorbed damage reaches health")

	var low_armor = health_script.new()
	low_armor.configure(100.0, 10.0)
	var spill: Dictionary = damage_script.apply_damage(low_armor, 50.0, 0.8)
	context.assert_approx(spill.absorbed, 10.0, "armor absorption is capped by remaining armor")
	context.assert_approx(low_armor.health, 60.0, "damage spills through depleted armor")

	var fragile = health_script.new()
	fragile.configure(20.0, 0.0)
	var fatal: Dictionary = damage_script.apply_damage(fragile, 99.0, 0.5)
	context.assert_true(fatal.killed, "lethal damage reports a kill")
	context.assert_approx(fragile.health, 0.0, "health never falls below zero")
	context.assert_equal(fragile.death_count, 1, "death triggers exactly once")
	var after_death: Dictionary = damage_script.apply_damage(fragile, 10.0, 0.5)
	context.assert_false(after_death.accepted, "dead targets reject further damage")
	context.assert_equal(fragile.death_count, 1, "repeated damage cannot retrigger death")
	context.complete_suite()
