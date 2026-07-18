extends RefCounted


func run(context) -> void:
	var vfx_script := load("res://src/gameplay/vfx/gameplay_vfx.gd")
	var vfx_scene := load("res://scenes/vfx/gameplay_vfx.tscn") as PackedScene
	context.assert_true(vfx_script != null, "combat readability keeps presentation in the gameplay VFX service")
	context.assert_true(vfx_scene != null, "gameplay VFX scene remains loadable with shot tracers")
	if vfx_script != null:
		context.assert_true(vfx_script.has_method("describe_shot"), "accepted authority results can be converted into a visible shot segment")
		context.assert_true(vfx_script.has_method("describe_tracer"), "tracer geometry has a deterministic audit descriptor")
		if vfx_script.has_method("describe_shot"):
			var miss_result := {
				"accepted": true,
				"events": [{"type": &"shot_fired", "direction": Vector3.RIGHT}],
			}
			var miss: Dictionary = vfx_script.describe_shot(miss_result, Vector3(1.0, 2.0, 3.0), 10.0)
			context.assert_equal(miss.end, Vector3(11.0, 2.0, 3.0), "miss tracer follows the authoritative spread direction to effective range")
			context.assert_false(miss.confirmed_hit, "miss tracer never produces a false hit confirmation")
			var hit_result := {
				"accepted": true,
				"events": [
					{"type": &"shot_fired", "direction": Vector3.RIGHT},
					{"type": &"hit_resolved", "position": Vector3(4.0, 2.0, 3.0)},
				],
			}
			var hit: Dictionary = vfx_script.describe_shot(hit_result, Vector3(1.0, 2.0, 3.0), 10.0)
			context.assert_equal(hit.end, Vector3(4.0, 2.0, 3.0), "hit tracer terminates at the authoritative impact position")
			context.assert_true(hit.confirmed_hit, "resolved actor hit drives explicit hit confirmation")
		if vfx_script.has_method("describe_tracer"):
			var friendly: Dictionary = vfx_script.describe_tracer(Vector3.ZERO, Vector3(0.0, 0.0, -8.0), false, true)
			var hostile: Dictionary = vfx_script.describe_tracer(Vector3.ZERO, Vector3(0.0, 0.0, -8.0), true, false)
			context.assert_approx(float(friendly.length), 8.0, "tracer descriptor preserves shot distance")
			context.assert_equal(friendly.midpoint, Vector3(0.0, 0.0, -4.0), "tracer descriptor centers geometry on the segment")
			context.assert_true(friendly.color != hostile.color, "friendly and hostile tracers are distinguishable without guessing the shooter")
			context.assert_true(friendly.confirmed_hit, "tracer descriptor preserves hit state")
	if vfx_scene != null:
		var vfx = vfx_scene.instantiate()
		context.assert_true(vfx.has_method("show_shot"), "gameplay VFX can render a complete shot presentation")
		if vfx.has_method("show_shot"):
			var friendly_tracer = vfx.show_shot(Vector3.ZERO, Vector3(0.0, 1.0, -6.0), false, true)
			var hostile_tracer = vfx.show_shot(Vector3(2.0, 1.0, -5.0), Vector3.ZERO, true, false)
			context.assert_true(friendly_tracer != null, "friendly shot creates visible tracer geometry")
			context.assert_true(hostile_tracer != null, "hostile shot creates visible tracer geometry")
			if friendly_tracer != null and hostile_tracer != null:
				context.assert_false(bool(friendly_tracer.get_meta("hostile", true)), "player tracer is tagged friendly for runtime audit")
				context.assert_true(bool(hostile_tracer.get_meta("hostile", false)), "enemy tracer is tagged hostile for runtime audit")
		vfx.free()

	var player_scene := load("res://scenes/characters/player/player.tscn") as PackedScene
	var enemy_scene := load("res://scenes/characters/enemies/enemy_base.tscn") as PackedScene
	if player_scene != null:
		var player = player_scene.instantiate()
		context.assert_true(player.has_signal("hit_confirmed"), "player attack path exposes authoritative hit confirmation")
		player.free()
	if enemy_scene != null:
		var enemy = enemy_scene.instantiate()
		context.assert_true(enemy.has_signal("ranged_shot_fired"), "enemy attack path exposes incoming fire even when the shot misses")
		enemy.free()

	var hud_scene := load("res://scenes/ui/hud.tscn") as PackedScene
	context.assert_true(hud_scene != null, "HUD remains loadable with combat feedback")
	if hud_scene != null:
		var hud = hud_scene.instantiate()
		context.assert_true(hud.has_method("show_hit_confirmation"), "HUD exposes explicit player hit confirmation")
		context.assert_true(hud.has_method("show_incoming_fire"), "HUD exposes enemy fire warning before damage")
		context.assert_true(hud.has_method("show_damage_feedback"), "HUD exposes a stronger actual-damage flash")
		context.assert_true(hud.get_node_or_null("SafeArea/HitMarker") != null, "HUD owns a centered authored hit marker")
		context.assert_true(hud.get_node_or_null("DamageFlash") != null, "HUD owns a visible damage overlay")
		context.assert_true(hud.get_node_or_null("SafeArea/IncomingFire") != null, "HUD labels hostile fire instead of presenting an unexplained glyph")
		hud.free()
	context.complete_suite()
