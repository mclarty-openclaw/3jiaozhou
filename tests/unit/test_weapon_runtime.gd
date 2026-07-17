extends RefCounted


func run(context) -> void:
	var runtime_script := load("res://src/combat/weapon_runtime.gd")
	var solution_script := load("res://src/combat/fire_solution.gd")
	context.assert_true(runtime_script != null, "weapon runtime script must load")
	context.assert_true(solution_script != null, "fire solution script must load")
	if runtime_script == null or solution_script == null:
		context.complete_suite()
		return

	var empty_weapon = runtime_script.new()
	empty_weapon.configure({"magazine_size": 12, "rounds_per_minute": 600.0, "ammo": 0})
	context.assert_false(empty_weapon.try_fire(0.0).accepted, "empty magazine cannot fire")

	var weapon = runtime_script.new()
	weapon.configure({
		"magazine_size": 12,
		"pellets": 8,
		"effective_range": 12.0,
		"rounds_per_minute": 600.0,
		"ammo": 2,
		"base_spread": 1.0,
		"spread_per_shot": 0.75,
		"max_spread": 4.0,
		"spread_recovery": 2.0,
	})
	context.assert_equal(weapon.pellets, 8, "weapon runtime preserves multi-pellet definitions")
	context.assert_approx(weapon.effective_range, 12.0, "weapon runtime preserves authored effective range")
	var first_shot: Dictionary = weapon.try_fire(0.0)
	context.assert_true(first_shot.accepted, "loaded weapon fires")
	context.assert_equal(weapon.current_ammo, 1, "accepted shot consumes exactly one round")
	context.assert_false(weapon.try_fire(0.05).accepted, "rate limit rejects an early shot")
	context.assert_equal(weapon.current_ammo, 1, "rejected shot consumes no ammunition")
	context.assert_true(weapon.try_fire(0.1).accepted, "weapon fires at its RPM interval")
	context.assert_true(weapon.current_spread > weapon.base_spread, "continuous fire increases spread")
	weapon.advance(2.0)
	context.assert_approx(weapon.current_spread, weapon.base_spread, "spread recovers after stopping")

	var frame_weapon = runtime_script.new()
	frame_weapon.configure({
		"magazine_size": 12,
		"rounds_per_minute": 360.0,
		"ammo": 3,
		"base_spread": 0.6,
		"spread_per_shot": 0.35,
		"max_spread": 3.2,
		"spread_recovery": 2.4,
		"spread_recovery_delay": 0.2,
	})
	context.assert_true(frame_weapon.try_fire(0.0).accepted, "configured pistol fires first shot")
	frame_weapon.advance(1.0 / 6.0)
	var frame_second: Dictionary = frame_weapon.try_fire(1.0 / 6.0)
	context.assert_true(frame_second.accepted, "configured pistol fires at 360 RPM cadence")
	context.assert_true(
		float(frame_second.spread) > frame_weapon.base_spread,
		"configured pistol accumulates spread across real frame updates"
	)

	var reload_weapon = runtime_script.new()
	reload_weapon.configure({"magazine_size": 12, "rounds_per_minute": 360.0, "ammo": 9})
	var consumed: int = reload_weapon.reload(8)
	context.assert_equal(consumed, 3, "reload only consumes rounds needed to fill magazine")
	context.assert_equal(reload_weapon.current_ammo, 12, "reload never exceeds magazine capacity")

	var direction_a: Vector3 = solution_script.calculate_direction(Vector3.FORWARD, 3.0, 42, 7)
	var direction_b: Vector3 = solution_script.calculate_direction(Vector3.FORWARD, 3.0, 42, 7)
	var direction_c: Vector3 = solution_script.calculate_direction(Vector3.FORWARD, 3.0, 42, 8)
	context.assert_true(direction_a.is_equal_approx(direction_b), "same seed and shot index reproduce spread")
	context.assert_false(direction_a.is_equal_approx(direction_c), "different shot index changes spread")
	context.assert_approx(direction_a.length(), 1.0, "fire solution returns normalized direction")
	context.complete_suite()
