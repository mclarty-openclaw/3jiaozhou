class_name LocalRaidAuthority
extends "res://src/authority/raid_authority.gd"

const FireSolutionScript = preload("res://src/combat/fire_solution.gd")
const DamageServiceScript = preload("res://src/combat/damage_service.gd")

var actor_weapons: Dictionary = {}
var actor_alive: Dictionary = {}
var actor_reserve_ammo: Dictionary = {}


func register_actor(actor_id: String, weapon: Variant, reserve_ammo := 0) -> void:
	actor_weapons[actor_id] = weapon
	actor_alive[actor_id] = true
	actor_reserve_ammo[actor_id] = maxi(0, reserve_ammo)


func set_actor_alive(actor_id: String, alive: bool) -> void:
	actor_alive[actor_id] = alive


func request_reload(actor_id: String) -> Dictionary:
	if not actor_weapons.has(actor_id):
		return _rejected(&"unknown_actor")
	if not actor_alive.get(actor_id, false):
		return _rejected(&"actor_dead")
	var weapon = actor_weapons[actor_id]
	var reserve: int = actor_reserve_ammo.get(actor_id, 0)
	var consumed: int = weapon.reload(reserve)
	actor_reserve_ammo[actor_id] = reserve - consumed
	return {
		"accepted": true,
		"reason": &"ok",
		"consumed": consumed,
		"reserve_ammo": actor_reserve_ammo[actor_id],
		"events": [{"type": &"weapon_reloaded", "actor_id": actor_id, "consumed": consumed}],
	}


func request_actor_action(actor_id: String, action: StringName) -> Dictionary:
	if not actor_alive.has(actor_id):
		return _rejected(&"unknown_actor")
	if not actor_alive[actor_id]:
		return _rejected(&"actor_dead")
	if not action in [&"move", &"pickup", &"extract"]:
		return _rejected(&"unknown_action")
	return {"accepted": true, "reason": &"ok", "events": []}


func request_fire(
	actor_id: String,
	now_seconds: float,
	aim_direction: Vector3,
	battle_seed: int,
	hit_query: Callable = Callable(),
	spread_multiplier := 1.0
) -> Dictionary:
	if not actor_weapons.has(actor_id):
		return _rejected(&"unknown_actor")
	if not actor_alive.get(actor_id, false):
		return _rejected(&"actor_dead")
	var weapon = actor_weapons[actor_id]
	var fire_result: Dictionary = weapon.try_fire(now_seconds)
	if not fire_result.accepted:
		return _rejected(fire_result.reason)
	var direction := FireSolutionScript.calculate_direction(
		aim_direction,
		float(fire_result.spread) * clampf(float(spread_multiplier), 0.0, 1.0),
		battle_seed,
		int(fire_result.shot_index)
	)
	var events: Array[Dictionary] = [{
			"type": &"shot_fired",
			"actor_id": actor_id,
			"weapon_id": weapon.definition_id,
			"damage": weapon.damage,
			"direction": direction,
			"shot_index": fire_result.shot_index,
		}]
	if hit_query.is_valid():
		for pellet_index: int in range(weapon.pellets):
			var pellet_direction := FireSolutionScript.calculate_direction(
				aim_direction,
				float(fire_result.spread) * clampf(float(spread_multiplier), 0.0, 1.0),
				battle_seed,
				int(fire_result.shot_index) * 31 + pellet_index
			)
			_resolve_hit(actor_id, weapon.damage, pellet_direction, hit_query, events)
	return {
		"accepted": true,
		"reason": &"ok",
		"events": events,
	}


func request_melee(
	actor_id: String,
	target: Object,
	damage: float,
	distance: float,
	maximum_range: float
) -> Dictionary:
	if not actor_weapons.has(actor_id):
		return _rejected(&"unknown_actor")
	if not actor_alive.get(actor_id, false):
		return _rejected(&"actor_dead")
	if target == null or distance > maximum_range or distance < 0.0:
		return _rejected(&"out_of_range")
	var health_state: RefCounted = target.get("health_state")
	if health_state == null:
		return _rejected(&"invalid_target")
	var damage_result: Dictionary = DamageServiceScript.apply_damage(health_state, damage, 0.0)
	if not damage_result.accepted:
		return _rejected(&"invalid_target")
	var hit_event := {
		"type": &"melee_hit",
		"actor_id": actor_id,
		"damage": damage,
		"health_damage": damage_result.health_damage,
		"killed": damage_result.killed,
		"direction": Vector3.ZERO,
		"position": target.global_position if target is Node3D and target.is_inside_tree() else Vector3.ZERO,
	}
	if target.has_method("receive_damage_result"):
		target.receive_damage_result(hit_event, damage_result)
	return {"accepted": true, "reason": &"ok", "events": [hit_event]}


func _resolve_hit(
	actor_id: String,
	damage: float,
	direction: Vector3,
	hit_query: Callable,
	events: Array[Dictionary]
) -> void:
	var hit: Dictionary = hit_query.call(direction)
	var collider = hit.get("collider")
	if collider == null:
		return
	var health_state: RefCounted = collider.get("health_state")
	if health_state == null:
		return
	var damage_result: Dictionary = DamageServiceScript.apply_damage(health_state, damage, 0.0)
	if not damage_result.accepted:
		return
	var hit_event := {
		"type": &"hit_resolved",
		"actor_id": actor_id,
		"damage": damage,
		"health_damage": damage_result.health_damage,
		"killed": damage_result.killed,
		"direction": direction,
		"position": hit.get("position", Vector3.ZERO),
	}
	events.append(hit_event)
	if collider.has_method("receive_damage_result"):
		collider.receive_damage_result(hit_event, damage_result)


func _rejected(reason: StringName) -> Dictionary:
	return {"accepted": false, "reason": reason, "events": []}
