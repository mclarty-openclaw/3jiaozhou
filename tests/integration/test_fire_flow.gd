extends RefCounted

var queried_target: Object


func run(context) -> void:
	var runtime_script := load("res://src/combat/weapon_runtime.gd")
	var authority_script := load("res://src/authority/local_raid_authority.gd")
	var input_script := load("res://src/gameplay/characters/player_input_source.gd")
	var target_script := load("res://src/gameplay/characters/target_dummy.gd")
	context.assert_true(runtime_script != null, "weapon runtime is available to fire flow")
	context.assert_true(authority_script != null, "local raid authority script must load")
	context.assert_true(input_script != null, "input source is available to classify attacks")
	context.assert_true(target_script != null, "combat target script must load")
	if runtime_script == null or authority_script == null or input_script == null or target_script == null:
		context.complete_suite()
		return

	var weapon = runtime_script.new()
	weapon.configure({"magazine_size": 12, "rounds_per_minute": 600.0, "ammo": 2, "damage": 24.0})
	var authority = authority_script.new()
	authority.register_actor("player", weapon, 5)
	var result: Dictionary = authority.request_fire("player", 0.0, Vector3.FORWARD, 99)
	context.assert_true(result.accepted, "authority accepts a valid player shot")
	context.assert_equal(result.events.size(), 1, "one accepted fire request emits one event")
	context.assert_equal(result.events[0].type, &"shot_fired", "fire event has a stable type")
	context.assert_approx(
		float(result.events[0].get("damage", -1.0)),
		24.0,
		"fire event carries authoritative weapon damage"
	)
	context.assert_equal(weapon.current_ammo, 1, "authority owns ammunition mutation")
	var normal_accuracy_weapon = runtime_script.new()
	normal_accuracy_weapon.configure({
		"magazine_size": 12,
		"rounds_per_minute": 600.0,
		"ammo": 1,
		"damage": 24.0,
		"base_spread": 2.0,
	})
	var normal_accuracy_authority = authority_script.new()
	normal_accuracy_authority.register_actor("normal_accuracy", normal_accuracy_weapon)
	var normal_accuracy_result: Dictionary = normal_accuracy_authority.request_fire(
		"normal_accuracy", 0.0, Vector3.FORWARD, 99
	)
	var aimed_weapon = runtime_script.new()
	aimed_weapon.configure({
		"magazine_size": 12,
		"rounds_per_minute": 600.0,
		"ammo": 1,
		"damage": 24.0,
		"base_spread": 2.0,
	})
	var aimed_authority = authority_script.new()
	aimed_authority.register_actor("aimed", aimed_weapon)
	var aimed_result: Dictionary = aimed_authority.request_fire(
		"aimed", 0.0, Vector3.FORWARD, 99, Callable(), 0.55
	)
	var normal_deviation := Vector3.FORWARD.angle_to(normal_accuracy_result.events[0].direction)
	var aimed_deviation := Vector3.FORWARD.angle_to(aimed_result.events[0].direction)
	context.assert_true(aimed_deviation < normal_deviation, "precise aim narrows authoritative shot spread")

	var early_result: Dictionary = authority.request_fire("player", 0.01, Vector3.FORWARD, 99)
	context.assert_false(early_result.accepted, "authority rejects rate-limited fire")
	context.assert_true(early_result.events.is_empty(), "rejected fire emits no hit event")
	var reload_result: Dictionary = authority.request_reload("player")
	context.assert_true(reload_result.accepted, "living actor can request an authoritative reload")
	context.assert_equal(reload_result.consumed, 5, "authority consumes only available reserve rounds")
	context.assert_equal(weapon.current_ammo, 6, "authority owns magazine mutation during reload")
	context.assert_equal(reload_result.reserve_ammo, 0, "authority owns reserve ammunition mutation")

	authority.set_actor_alive("player", false)
	var dead_result: Dictionary = authority.request_fire("player", 1.0, Vector3.FORWARD, 99)
	context.assert_false(dead_result.accepted, "dead actor cannot fire")
	context.assert_equal(weapon.current_ammo, 6, "dead actor rejection consumes no ammunition")
	context.assert_false(authority.request_reload("player").accepted, "dead actor cannot reload")
	context.assert_equal(weapon.current_ammo, 6, "dead reload rejection cannot mutate magazine")
	for action: StringName in [&"move", &"pickup", &"extract"]:
		context.assert_false(
			authority.request_actor_action("player", action).accepted,
			"dead actor cannot request %s" % action
		)

	var enemy := StaticBody3D.new()
	enemy.collision_layer = 4
	var ground := StaticBody3D.new()
	ground.collision_layer = 3
	context.assert_equal(
		input_script.classify_primary_hit({"collider": enemy}),
		&"attack",
		"left click on enemy is classified as attack"
	)
	context.assert_equal(
		input_script.classify_primary_hit({"collider": ground}),
		&"move",
		"left click on ground remains movement"
	)
	var click_proxy_script := load("res://src/gameplay/characters/actor_hit_proxy.gd")
	var proxy_actor := Node3D.new()
	proxy_actor.position = Vector3(3.0, 0.0, 4.0)
	var click_proxy = click_proxy_script.new()
	proxy_actor.add_child(click_proxy)
	context.assert_equal(
		input_script.resolve_primary_position(
			{"collider": click_proxy, "position": Vector3(3.0, 2.35, 4.0)},
			Vector3.ZERO
		),
		Vector3(3.0, 1.0, 4.0),
		"silhouette selection aims at the actor torso instead of the proxy roof"
	)
	var hit_weapon = runtime_script.new()
	hit_weapon.configure({"magazine_size": 12, "rounds_per_minute": 600.0, "ammo": 2, "damage": 24.0})
	var hit_authority = authority_script.new()
	hit_authority.register_actor("shooter", hit_weapon)
	var target = target_script.new()
	queried_target = target
	var hit_result: Dictionary = hit_authority.request_fire(
		"shooter",
		0.0,
		Vector3.FORWARD,
		99,
		Callable(self, "_query_target")
	)
	context.assert_true(hit_result.accepted, "authority accepts fire with a world hit query")
	context.assert_equal(hit_result.events.size(), 2, "authority emits shot and resolved hit exactly once")
	context.assert_equal(hit_result.events[1].type, &"hit_resolved", "authority emits a resolved hit event")
	context.assert_true(
		Vector3(hit_result.events[1].get("direction", Vector3.ZERO)).length() > 0.9,
		"resolved hit carries shooter-to-target direction for non-color HUD feedback"
	)
	context.assert_equal(target.hit_count, 1, "hit scan target receives one hit event")
	context.assert_approx(target.last_damage, 24.0, "hit target receives authoritative damage value")
	context.assert_approx(target.health_state.health, 36.0, "target presentation delegates damage to shared health rules")
	hit_weapon.damage = 50.0
	hit_authority.request_fire("shooter", 0.1, Vector3.FORWARD, 99, Callable(self, "_query_target"))
	context.assert_true(target.health_state.is_dead, "target presentation reflects shared death state")
	context.assert_equal(target.collision_layer, 0, "dead target stops receiving hit scan collisions")
	target.free()

	var shotgun = runtime_script.new()
	shotgun.configure({"magazine_size": 6, "rounds_per_minute": 75.0, "ammo": 1, "damage": 10.0, "pellets": 8})
	var shotgun_authority = authority_script.new()
	shotgun_authority.register_actor("shotgunner", shotgun)
	var durable_target = target_script.new()
	durable_target.health_state.configure(200.0, 0.0)
	queried_target = durable_target
	var shotgun_result: Dictionary = shotgun_authority.request_fire(
		"shotgunner", 0.0, Vector3.FORWARD, 101, Callable(self, "_query_target")
	)
	context.assert_equal(durable_target.hit_count, 8, "shotgun resolves every authored pellet")
	context.assert_approx(durable_target.health_state.health, 120.0, "shotgun applies per-pellet damage")
	context.assert_equal(shotgun_result.events.size(), 9, "shotgun emits one fire event plus eight hit events")
	durable_target.free()
	enemy.free()
	ground.free()
	proxy_actor.free()
	context.complete_suite()


func _query_target(_direction: Vector3) -> Dictionary:
	return {"collider": queried_target, "position": Vector3.FORWARD}
