class_name EnemyBrain
extends CharacterBody3D

const PerceptionSensorScript = preload("res://src/gameplay/ai/perception_sensor.gd")
const NoiseEventScript = preload("res://src/gameplay/ai/noise_event.gd")
const HealthStateScript = preload("res://src/combat/health_state.gd")
const WeaponRuntimeScript = preload("res://src/combat/weapon_runtime.gd")
const LocalAuthorityScript = preload("res://src/authority/local_raid_authority.gd")

const PATROL := &"PATROL"
const INVESTIGATE := &"INVESTIGATE"
const ENGAGE := &"ENGAGE"
const SEARCH := &"SEARCH"
const RETURN := &"RETURN"
const DEAD := &"DEAD"

signal combat_noise(source_position: Vector3)

@export var prototype_id: StringName = &"enemy_gunner"
@export var move_speed := 2.8
@export var search_duration := 5.0
@export var return_duration := 1.0
@export var sight_distance := 12.0
@export var field_of_view_degrees := 100.0
@export var perception_interval := 0.15

var state: StringName = PATROL
var state_elapsed := 0.0
var last_known_position := Vector3.ZERO
var has_last_known_position := false
var perception_elapsed := 0.0
var target_actor: Node3D
var health_state = HealthStateScript.new()
var weapon = WeaponRuntimeScript.new()
var combat_authority = LocalAuthorityScript.new()
var combat_actor_id := ""
var raid_active := true

@onready var navigation_agent: NavigationAgent3D = get_node_or_null("NavigationAgent3D")


func _init() -> void:
	health_state.configure(60.0, 0.0)
	weapon.configure({
		"definition_id": &"weapon_pistol",
		"magazine_size": 12,
		"rounds_per_minute": 180.0,
		"ammo": 12,
		"damage": 8.0,
		"base_spread": 2.2,
		"spread_per_shot": 0.25,
		"max_spread": 4.0,
		"spread_recovery": 2.0,
		"spread_recovery_delay": 0.3,
	})
	combat_actor_id = "enemy-%d" % get_instance_id()
	combat_authority.register_actor(combat_actor_id, weapon, 36)


func _ready() -> void:
	add_to_group("enemy_ai")
	target_actor = get_tree().get_first_node_in_group("player_actor") as Node3D


func configure(new_search_duration: float, new_return_duration: float) -> void:
	search_duration = maxf(0.0, new_search_duration)
	return_duration = maxf(0.0, new_return_duration)
	state = PATROL
	state_elapsed = 0.0
	has_last_known_position = false


func investigate(position: Vector3) -> bool:
	if state == DEAD:
		return false
	last_known_position = position
	has_last_known_position = true
	_set_state(INVESTIGATE)
	return true


func receive_noise(observer_position: Vector3, noise: RefCounted) -> bool:
	if state == DEAD or not PerceptionSensorScript.can_hear(observer_position, noise):
		return false
	return investigate(noise.position)


func acquire_target(position: Vector3) -> bool:
	if state == DEAD:
		return false
	last_known_position = position
	has_last_known_position = true
	_set_state(ENGAGE)
	return true


func observe_target(
	observer_position: Vector3,
	observer_forward: Vector3,
	target_position: Vector3,
	has_line_of_sight: bool
) -> bool:
	if state == DEAD:
		return false
	var visible := PerceptionSensorScript.can_see(
		observer_position,
		observer_forward,
		target_position,
		sight_distance,
		field_of_view_degrees,
		has_line_of_sight
	)
	if visible:
		acquire_target(target_position)
	elif state == ENGAGE:
		lose_target()
	return visible


func lose_target() -> void:
	if state == ENGAGE:
		_set_state(SEARCH)


func arrive_at_destination() -> void:
	if state == INVESTIGATE:
		_set_state(SEARCH)


func on_noise_event(
	noise_position: Vector3,
	noise_radius: float,
	source_id: StringName,
	timestamp: float
) -> void:
	var noise = NoiseEventScript.new()
	noise.configure(noise_position, noise_radius, source_id, timestamp)
	var observer_position := global_position if is_inside_tree() else position
	receive_noise(observer_position, noise)


func advance_state(delta: float) -> void:
	if state == DEAD:
		return
	state_elapsed += maxf(0.0, delta)
	if state == SEARCH and state_elapsed + 0.0001 >= search_duration:
		_set_state(RETURN)
	elif state == RETURN and state_elapsed + 0.0001 >= return_duration:
		has_last_known_position = false
		_set_state(PATROL)


func die() -> void:
	if state == DEAD:
		return
	velocity = Vector3.ZERO
	collision_layer = 0
	combat_authority.set_actor_alive(combat_actor_id, false)
	_set_state(DEAD)


func receive_damage_result(_hit_event: Dictionary, damage_result: Dictionary) -> void:
	if damage_result.get("killed", false):
		die()


func request_attack(now_seconds: float, direction: Vector3, hit_query: Callable) -> Dictionary:
	if not raid_active:
		return {"accepted": false, "reason": &"raid_inactive", "events": []}
	if state != ENGAGE:
		return {"accepted": false, "reason": &"not_engaged", "events": []}
	var result: Dictionary = combat_authority.request_fire(
		combat_actor_id,
		now_seconds,
		direction,
		230331,
		hit_query
	)
	if not result.accepted and result.reason == &"empty":
		combat_authority.request_reload(combat_actor_id)
	elif result.accepted:
		combat_noise.emit(global_position if is_inside_tree() else position)
	return result


func _physics_process(delta: float) -> void:
	if not raid_active:
		velocity = Vector3.ZERO
		return
	weapon.advance(delta)
	advance_state(delta)
	_update_runtime_perception(delta)
	if state in [INVESTIGATE, ENGAGE, SEARCH, RETURN] and has_last_known_position:
		var motion_target := last_known_position
		if navigation_agent != null:
			navigation_agent.target_position = last_known_position
			if not navigation_agent.is_navigation_finished():
				motion_target = navigation_agent.get_next_path_position()
		var offset := motion_target - global_position
		offset.y = 0.0
		if offset.length() > 0.35:
			velocity = offset.normalized() * move_speed
			move_and_slide()
			rotation.y = atan2(velocity.x, velocity.z)
		else:
			velocity = Vector3.ZERO
			arrive_at_destination()


func _update_runtime_perception(delta: float) -> void:
	if state == DEAD:
		return
	perception_elapsed += maxf(0.0, delta)
	if perception_elapsed + 0.0001 < perception_interval:
		return
	perception_elapsed = 0.0
	if not is_instance_valid(target_actor):
		target_actor = get_tree().get_first_node_in_group("player_actor") as Node3D
	if target_actor == null:
		return
	var origin := global_position + Vector3.UP * 1.15
	var target_position := target_actor.global_position + Vector3.UP * 0.9
	var query := PhysicsRayQueryParameters3D.create(origin, target_position, 1)
	query.exclude = [get_rid()]
	var hit := get_world_3d().direct_space_state.intersect_ray(query)
	var collider = hit.get("collider")
	var clear_sight: bool = collider == target_actor
	var visible := observe_target(global_position, -global_transform.basis.z, target_actor.global_position, clear_sight)
	if visible:
		var direction := (target_position - origin).normalized()
		request_attack(
			Time.get_ticks_msec() / 1000.0,
			direction,
			Callable(self, "_query_target_hit")
		)


func _query_target_hit(direction: Vector3) -> Dictionary:
	var origin := global_position + Vector3.UP * 1.15
	var query := PhysicsRayQueryParameters3D.create(origin, origin + direction * sight_distance, 1)
	query.exclude = [get_rid()]
	return get_world_3d().direct_space_state.intersect_ray(query)


func set_raid_active(active: bool) -> void:
	raid_active = active
	if not active:
		velocity = Vector3.ZERO
		combat_authority.set_actor_alive(combat_actor_id, false)


func _set_state(next_state: StringName) -> void:
	state = next_state
	state_elapsed = 0.0
