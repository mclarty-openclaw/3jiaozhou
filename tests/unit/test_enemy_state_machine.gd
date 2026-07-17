extends RefCounted

var queried_target: Object


func run(context) -> void:
	var brain_script := load("res://src/gameplay/ai/enemy_brain.gd")
	var enemy_scene := load("res://scenes/characters/enemies/enemy_base.tscn")
	context.assert_true(brain_script != null, "enemy brain script must load")
	context.assert_true(enemy_scene != null, "enemy base scene must load")
	if brain_script == null or enemy_scene == null:
		context.complete_suite()
		return
	var enemy = enemy_scene.instantiate()
	context.assert_true(enemy.get_node_or_null("NavigationAgent3D") != null, "enemy base includes navigation agent")
	context.assert_true(enemy.health_state != null, "enemy exposes shared health state")
	var damage_service := load("res://src/combat/damage_service.gd")
	var lethal: Dictionary = damage_service.apply_damage(enemy.health_state, 999.0, 0.0)
	enemy.receive_damage_result({"damage": 999.0, "actor_id": "player"}, lethal)
	context.assert_equal(enemy.state, &"DEAD", "authoritative lethal hit drives enemy death state")
	context.assert_equal(enemy.collision_layer, 0, "dead enemy leaves hit scan collision layer")
	enemy.free()

	var brain = brain_script.new()
	brain.configure(2.0, 1.0)
	context.assert_equal(brain.state, &"PATROL", "enemy begins patrolling")
	context.assert_true(brain.investigate(Vector3(4, 0, 2)), "noise sends living enemy to investigate")
	context.assert_equal(brain.state, &"INVESTIGATE", "investigation has explicit state")
	context.assert_equal(brain.last_known_position, Vector3(4, 0, 2), "investigation stores last known position")
	brain.arrive_at_destination()
	context.assert_equal(brain.state, &"SEARCH", "arrival at investigated noise begins bounded search")
	brain.advance_state(2.0)
	brain.advance_state(1.0)
	context.assert_equal(brain.state, &"PATROL", "noise investigation eventually returns to patrol")
	brain.acquire_target(Vector3(3, 0, 1))
	context.assert_equal(brain.state, &"ENGAGE", "visible target enters engage")
	brain.lose_target()
	context.assert_equal(brain.state, &"SEARCH", "lost target enters bounded search")
	brain.advance_state(1.9)
	context.assert_equal(brain.state, &"SEARCH", "search persists until timeout")
	brain.advance_state(0.1)
	context.assert_equal(brain.state, &"RETURN", "search timeout returns toward patrol")
	brain.advance_state(1.0)
	context.assert_equal(brain.state, &"PATROL", "return completes back at patrol")
	var target_script := load("res://src/gameplay/characters/target_dummy.gd")
	var target = target_script.new()
	queried_target = target
	brain.acquire_target(Vector3.FORWARD)
	var attack: Dictionary = brain.request_attack(0.0, Vector3.FORWARD, Callable(self, "_query_target"))
	context.assert_true(attack.accepted, "engaged enemy fires through local authority")
	context.assert_approx(target.health_state.health, 52.0, "enemy authoritative shot damages player target")
	brain.set_raid_active(false)
	var stopped_attack: Dictionary = brain.request_attack(1.0, Vector3.FORWARD, Callable(self, "_query_target"))
	context.assert_false(stopped_attack.accepted, "terminal raid stops enemy attacks")
	context.assert_equal(stopped_attack.reason, &"raid_inactive", "stopped enemy attack has stable reason")
	target.free()

	brain.die()
	context.assert_equal(brain.state, &"DEAD", "death enters terminal state")
	context.assert_false(brain.investigate(Vector3.ZERO), "dead enemy ignores noise")
	brain.acquire_target(Vector3.ONE)
	brain.advance_state(99.0)
	context.assert_equal(brain.state, &"DEAD", "dead state cannot transition")
	brain.free()
	context.complete_suite()


func _query_target(_direction: Vector3) -> Dictionary:
	return {"collider": queried_target, "position": Vector3.FORWARD}
