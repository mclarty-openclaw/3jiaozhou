class_name PlayerMotor
extends CharacterBody3D

const IntentScript = preload("res://src/authority/player_intent.gd")
const WeaponRuntimeScript = preload("res://src/combat/weapon_runtime.gd")
const LocalAuthorityScript = preload("res://src/authority/local_raid_authority.gd")
const HitScanScript = preload("res://src/combat/hit_scan_service.gd")
const HealthStateScript = preload("res://src/combat/health_state.gd")

signal died
signal damaged_from(source_direction: Vector3)

@export var walk_speed := 4.5
@export var sprint_multiplier := 1.5
@export var click_arrival_distance := 0.25
@export var input_source_path: NodePath = ^"PlayerInputSource"
@export var click_marker_path: NodePath = ^"ClickMarker"
@export var muzzle_flash_path: NodePath = ^"WeaponMount/MuzzleFlash"
@export_flags_3d_physics var weapon_collision_mask := 5

var current_intent = IntentScript.new()
var has_click_destination := false
var click_destination := Vector3.ZERO
var reserve_ammo := 36
var battle_seed := 230331
var muzzle_flash_remaining := 0.0
var weapon = WeaponRuntimeScript.new()
var authority = LocalAuthorityScript.new()
var health_state = HealthStateScript.new()
var last_damage := 0.0
var raid_active := true

@onready var input_source: Node = get_node(input_source_path)
@onready var click_marker: Node3D = get_node_or_null(click_marker_path)
@onready var muzzle_flash: GeometryInstance3D = get_node_or_null(muzzle_flash_path)


func _init() -> void:
	health_state.configure(100.0, 25.0)


func _ready() -> void:
	add_to_group("player_actor")
	weapon.configure({
		"definition_id": &"weapon_pistol",
		"magazine_size": 12,
		"rounds_per_minute": 360.0,
		"ammo": 12,
		"damage": 24.0,
		"base_spread": 0.6,
		"spread_per_shot": 0.35,
		"max_spread": 3.2,
		"spread_recovery": 2.4,
		"spread_recovery_delay": 0.2,
	})
	authority.register_actor("player", weapon, reserve_ammo)


func _physics_process(delta: float) -> void:
	if not can_accept_input():
		velocity = Vector3.ZERO
		return
	weapon.advance(delta)
	muzzle_flash_remaining = maxf(0.0, muzzle_flash_remaining - delta)
	if muzzle_flash != null:
		muzzle_flash.visible = muzzle_flash_remaining > 0.0
	current_intent = input_source.read_live_intent(get_viewport().get_camera_3d())
	if current_intent.has_move_target:
		has_click_destination = true
		click_destination = current_intent.move_target
		_show_click_marker(click_destination)
	if not current_intent.move.is_zero_approx():
		has_click_destination = false
		_hide_click_marker()
	var move_direction := resolve_movement_direction(
		global_position,
		current_intent.move,
		has_click_destination,
		click_destination,
		click_arrival_distance
	)
	if has_click_destination and move_direction.is_zero_approx():
		has_click_destination = false
		_hide_click_marker()
	var is_sprinting := resolve_sprint(
		current_intent.wants_sprint,
		has_click_destination,
		current_intent.sprint_held,
		current_intent.wants_aim
	)
	var speed := walk_speed * (sprint_multiplier if is_sprinting else 1.0)
	velocity.x = move_direction.x * speed
	velocity.z = move_direction.y * speed
	velocity.y = 0.0
	move_and_slide()
	_face_aim_point(current_intent.aim_world)
	_process_combat()


func _face_aim_point(aim_point: Vector3) -> void:
	var flat_direction := aim_point - global_position
	flat_direction.y = 0.0
	if flat_direction.length_squared() < 0.001:
		return
	rotation.y = atan2(flat_direction.x, flat_direction.z)


func _show_click_marker(destination: Vector3) -> void:
	if click_marker == null:
		return
	click_marker.global_position = marker_position(destination)
	click_marker.visible = true


func _hide_click_marker() -> void:
	if click_marker != null:
		click_marker.visible = false


func _process_combat() -> void:
	if current_intent.wants_reload:
		var reload_result: Dictionary = authority.request_reload("player")
		if reload_result.accepted:
			reserve_ammo = int(reload_result.reserve_ammo)
	if not current_intent.wants_fire:
		return
	var origin := global_position + Vector3.UP * 1.12
	var aim_world: Vector3 = current_intent.aim_world
	var aim_direction: Vector3 = (aim_world - origin).normalized()
	var result: Dictionary = authority.request_fire(
		"player",
		Time.get_ticks_msec() / 1000.0,
		aim_direction,
		battle_seed,
		Callable(self, "_query_weapon_hit")
	)
	if not result.accepted:
		return
	muzzle_flash_remaining = 0.06
	get_tree().call_group(
		"enemy_ai",
		"on_noise_event",
		global_position,
		10.0,
		&"player",
		Time.get_ticks_msec() / 1000.0
	)


func receive_damage_result(hit_event: Dictionary, damage_result: Dictionary) -> void:
	last_damage = maxf(0.0, float(hit_event.get("damage", 0.0)))
	var shot_direction: Vector3 = hit_event.get("direction", Vector3.ZERO)
	if not shot_direction.is_zero_approx():
		damaged_from.emit(-shot_direction.normalized())
	if damage_result.get("killed", false):
		authority.set_actor_alive("player", false)
		raid_active = false
		velocity = Vector3.ZERO
		died.emit()


func set_raid_active(active: bool) -> void:
	raid_active = active
	if not active:
		velocity = Vector3.ZERO


func can_accept_input() -> bool:
	return raid_active and not health_state.is_dead


func _query_weapon_hit(direction: Vector3) -> Dictionary:
	var origin := global_position + Vector3.UP * 1.12
	return HitScanScript.cast(
		get_viewport().world_3d.direct_space_state,
		origin,
		direction,
		18.0,
		weapon_collision_mask,
		[get_rid()]
	)


static func resolve_movement_direction(
	actor_position: Vector3,
	keyboard_move: Vector2,
	has_destination: bool,
	destination: Vector3,
	arrival_distance: float
) -> Vector2:
	if not keyboard_move.is_zero_approx():
		return keyboard_move.limit_length(1.0)
	if not has_destination:
		return Vector2.ZERO
	var delta := Vector2(destination.x - actor_position.x, destination.z - actor_position.z)
	if delta.length() <= arrival_distance:
		return Vector2.ZERO
	return delta.normalized()


static func resolve_sprint(
	intent_sprint: bool,
	has_destination: bool,
	sprint_held: bool,
	is_aiming: bool
) -> bool:
	return intent_sprint or (has_destination and sprint_held and not is_aiming)


static func marker_position(destination: Vector3) -> Vector3:
	return destination + Vector3.UP * 0.13
