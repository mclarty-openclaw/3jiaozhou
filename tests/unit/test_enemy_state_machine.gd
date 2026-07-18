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
	context.assert_true(enemy.has_node("RemasterSprite"), "enemy renders a high-detail prototype-specific sprite")
	var remaster_sprite = enemy.get_node("RemasterSprite")
	context.assert_true(remaster_sprite.has_method("set_motion_state"), "visible enemy sprite accepts locomotion state")
	context.assert_true(remaster_sprite.has_method("play_action"), "visible enemy sprite accepts combat actions")
	context.assert_true(enemy.has_node("ClickHitProxy/CollisionShape3D"), "enemy has a silhouette-sized click hit proxy")
	var click_proxy := enemy.get_node_or_null("ClickHitProxy") as Area3D
	if click_proxy != null:
		context.assert_true((click_proxy.collision_layer & 4) != 0, "click hit proxy is classified as an attack target")
		context.assert_true(click_proxy.get("health_state") == enemy.health_state, "click hit proxy forwards the enemy health state")
		var click_shape := click_proxy.get_node("CollisionShape3D").shape as BoxShape3D
		context.assert_true(click_shape.size.x > 1.2 and click_shape.size.y > 1.8, "click hit proxy covers the rendered silhouette")
	context.assert_true(enemy.has_method("remaster_texture_for_prototype"), "enemy selects remaster art from its prototype")
	context.assert_true(enemy.has_method("configure_prototype"), "enemy supports release content prototypes")
	if enemy.has_method("configure_prototype"):
		context.assert_true(enemy.configure_prototype(&"enemy_foreman"), "enemy loads a checked-in prototype definition")
		context.assert_equal(enemy.prototype_id, &"enemy_foreman", "prototype id is applied")
		context.assert_equal(enemy.get_node("RemasterSprite").directional_asset_key, "enemy_foreman", "prototype selects its directional character set")
		context.assert_approx(enemy.health_state.max_health, 180.0, "foreman uses release health")
		context.assert_approx(enemy.health_state.armor, 45.0, "foreman uses release armor")
		context.assert_approx(enemy.move_speed, 2.4, "foreman uses release movement speed")
		context.assert_approx(enemy.sight_distance, 23.0, "foreman uses release sight range")
		context.assert_equal(enemy.weapon.definition_id, &"weapon_shotgun", "foreman uses its release weapon")
		context.assert_approx(enemy.weapon.damage, 2.0, "enemy ranged damage is tuned separately from the player weapon")
		context.assert_approx(enemy.weapon.rounds_per_minute, 37.5, "enemy ranged fire cadence leaves a readable response window")
		context.assert_true(enemy.get_node_or_null("ApprovedPrototypeVisual") != null, "enemy renders its approved character model")
		context.assert_true(enemy.configure_prototype(&"enemy_hound"), "hound prototype loads")
		context.assert_equal(enemy.attack_mode, &"melee", "hound uses melee instead of a pistol hitscan")
		context.assert_approx(enemy.melee_damage, 10.8, "melee damage leaves time for the player to disengage")
		var melee_target = load("res://src/gameplay/characters/target_dummy.gd").new()
		enemy.remaster_sprite = remaster_sprite
		context.assert_true(enemy.request_melee_attack(0.0, melee_target, 1.0).accepted, "hound can perform an in-range melee attack")
		context.assert_true(melee_target.health_state.health < melee_target.health_state.max_health, "melee attack damages its target")
		if remaster_sprite.has_method("visible_animation_state"):
			context.assert_equal(remaster_sprite.visible_animation_state(), &"melee", "hound attack drives its visible action frame")
			context.assert_true(remaster_sprite.visible_frame_path().ends_with("south_action.png"), "hound attack begins on an authored lunge frame")
			remaster_sprite._process(remaster_sprite.action_duration * 0.3)
			context.assert_true(remaster_sprite.visible_frame_path().ends_with("south_reload.png"), "hound attack advances to its second authored bite frame")
		melee_target.free()
	var damage_service := load("res://src/combat/damage_service.gd")
	var lethal: Dictionary = damage_service.apply_damage(enemy.health_state, 999.0, 0.0)
	enemy.receive_damage_result({"damage": 999.0, "actor_id": "player"}, lethal)
	context.assert_equal(enemy.state, &"DEAD", "authoritative lethal hit drives enemy death state")
	context.assert_equal(enemy.collision_layer, 0, "dead enemy leaves hit scan collision layer")
	enemy.free()

	var brain = brain_script.new()
	context.assert_true(brain_script.has_method("yaw_for_world_direction"), "enemy movement exposes forward-facing yaw")
	if brain_script.has_method("yaw_for_world_direction"):
		var travel_direction := Vector3(0.2, 0.0, -1.0).normalized()
		var travel_yaw: float = brain_script.yaw_for_world_direction(travel_direction)
		var perception_forward := Basis(Vector3.UP, travel_yaw) * Vector3.FORWARD
		context.assert_true(
			perception_forward.dot(travel_direction) > 0.99,
			"moving enemy keeps its perception cone facing its travel direction"
		)
	context.assert_true(brain_script.has_method("combat_motion_offset"), "enemy AI exposes range-aware combat movement")
	context.assert_true(brain_script.has_method("target_in_attack_range"), "enemy AI gates attacks by weapon range")
	context.assert_true(brain_script.has_method("clamp_to_patrol_leash"), "enemy AI keeps pursuit inside its patrol region")
	if brain_script.has_method("combat_motion_offset"):
		context.assert_true(
			brain_script.combat_motion_offset(Vector3(0.0, 0.0, -14.0), &"ranged", 10.0).z < 0.0,
			"ranged enemy approaches a distant visible target"
		)
		context.assert_true(
			brain_script.combat_motion_offset(Vector3(0.0, 0.0, -6.0), &"ranged", 10.0).is_zero_approx(),
			"ranged enemy holds inside its useful firing band"
		)
		context.assert_true(
			brain_script.combat_motion_offset(Vector3(0.0, 0.0, -2.0), &"ranged", 10.0).z > 0.0,
			"ranged enemy backs away from a target that gets too close"
		)
	if brain_script.has_method("target_in_attack_range"):
		context.assert_true(brain_script.target_in_attack_range(9.0, &"ranged", 10.0, 0.0), "ranged enemy fires inside effective range")
		context.assert_false(brain_script.target_in_attack_range(11.0, &"ranged", 10.0, 0.0), "ranged enemy does not waste ammunition beyond effective range")
	if brain_script.has_method("clamp_to_patrol_leash"):
		context.assert_equal(
			brain_script.clamp_to_patrol_leash(Vector3(20.0, 0.0, 0.0), Vector3.ZERO, 12.0),
			Vector3(12.0, 0.0, 0.0),
			"pursuit target is clamped to the authored patrol leash"
		)
	brain.configure(2.0, 1.0)
	context.assert_equal(brain.state, &"PATROL", "enemy begins patrolling")
	context.assert_true(brain.investigate(Vector3(4, 0, 2)), "noise sends living enemy to investigate")
	context.assert_equal(brain.state, &"INVESTIGATE", "investigation has explicit state")
	context.assert_equal(brain.last_known_position, Vector3(4, 0, 2), "investigation stores last known position")
	brain.arrive_at_destination()
	context.assert_equal(brain.state, &"SEARCH", "arrival at investigated noise begins bounded search")
	brain.advance_state(2.0)
	brain.advance_state(1.0)
	context.assert_equal(brain.state, &"RETURN", "noise investigation returns toward the patrol origin")
	brain.arrive_at_destination()
	context.assert_equal(brain.state, &"PATROL", "noise investigation eventually returns to patrol")
	brain.acquire_target(Vector3(3, 0, 1))
	context.assert_equal(brain.state, &"ENGAGE", "visible target enters engage")
	brain.advance_state(0.4)
	brain.acquire_target(Vector3(2, 0, 1))
	context.assert_approx(brain.state_elapsed, 0.4, "continuous sight does not restart the enemy reaction window")
	brain.lose_target()
	context.assert_equal(brain.state, &"SEARCH", "lost target enters bounded search")
	brain.advance_state(1.9)
	context.assert_equal(brain.state, &"SEARCH", "search persists until timeout")
	brain.advance_state(0.1)
	context.assert_equal(brain.state, &"RETURN", "search timeout returns toward patrol")
	brain.advance_state(1.0)
	context.assert_equal(brain.state, &"RETURN", "return state persists until the patrol origin is reached")
	brain.arrive_at_destination()
	context.assert_equal(brain.state, &"PATROL", "arrival at the patrol origin completes return")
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
