class_name EnemyBrain
extends CharacterBody3D

const PerceptionSensorScript = preload("res://src/gameplay/ai/perception_sensor.gd")
const NoiseEventScript = preload("res://src/gameplay/ai/noise_event.gd")
const HealthStateScript = preload("res://src/combat/health_state.gd")
const WeaponRuntimeScript = preload("res://src/combat/weapon_runtime.gd")
const LocalAuthorityScript = preload("res://src/authority/local_raid_authority.gd")
const AnimationCatalogScript = preload("res://src/gameplay/animation/animation_catalog.gd")
const GameplayVfxScript = preload("res://src/gameplay/vfx/gameplay_vfx.gd")

const PATROL := &"PATROL"
const INVESTIGATE := &"INVESTIGATE"
const ENGAGE := &"ENGAGE"
const SEARCH := &"SEARCH"
const RETURN := &"RETURN"
const DEAD := &"DEAD"

signal combat_noise(source_position: Vector3)
signal ranged_shot_fired(source_position: Vector3)

@export var prototype_id: StringName = &"enemy_gunner"
@export var move_speed := 2.8
@export var search_duration := 5.0
@export var return_duration := 1.0
@export var sight_distance := 12.0
@export var field_of_view_degrees := 100.0
@export var perception_interval := 0.15
@export var hearing_radius := 12.0
@export var attack_mode: StringName = &"ranged"
@export var reaction_delay := 0.6
@export var patrol_leash_distance := 12.0
@export var ranged_damage_multiplier := 0.2
@export var ranged_fire_rate_multiplier := 0.5
@export var melee_damage_multiplier := 0.6
@export var melee_damage := 0.0
@export var melee_range := 0.0
@export var melee_cooldown := 1.0

var state: StringName = PATROL
var state_elapsed := 0.0
var last_known_position := Vector3.ZERO
var has_last_known_position := false
var patrol_origin := Vector3.ZERO
var has_patrol_origin := false
var perception_elapsed := 0.0
var target_actor: Node3D
var health_state = HealthStateScript.new()
var weapon = WeaponRuntimeScript.new()
var combat_authority = LocalAuthorityScript.new()
var combat_actor_id := ""
var raid_active := true
var last_melee_time := -1000000.0
var action_animation_remaining := 0.0

@onready var navigation_agent: NavigationAgent3D = get_node_or_null("NavigationAgent3D")
@onready var animation_player: AnimationPlayer = get_node_or_null("AnimationPlayer")
@onready var voice_sfx: AudioStreamPlayer3D = get_node_or_null("VoiceSFX")
@onready var remaster_sprite: ActorSpritePresenter = get_node_or_null("RemasterSprite")
@onready var click_hit_proxy: Area3D = get_node_or_null("ClickHitProxy")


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
	_capture_patrol_origin()
	if get_node_or_null("ApprovedPrototypeVisual") == null:
		configure_prototype(prototype_id)
	AnimationCatalogScript.configure(animation_player)
	AnimationCatalogScript.play(animation_player, _idle_animation())
	target_actor = get_tree().get_first_node_in_group("player_actor") as Node3D


func configure_prototype(new_prototype_id: StringName) -> bool:
	var definition_path := "res://content/enemies/%s.tres" % String(new_prototype_id)
	if not ResourceLoader.exists(definition_path):
		return false
	var definition := load(definition_path)
	if definition == null:
		return false
	var weapon_path := "res://content/weapons/%s.tres" % String(definition.weapon_id)
	if not ResourceLoader.exists(weapon_path):
		return false
	var weapon_definition := load(weapon_path)
	if weapon_definition == null:
		return false
	prototype_id = new_prototype_id
	move_speed = float(definition.move_speed)
	hearing_radius = float(definition.hearing_radius)
	sight_distance = float(definition.sight_range)
	attack_mode = definition.attack_mode
	melee_damage = float(definition.melee_damage) * melee_damage_multiplier
	melee_range = float(definition.melee_range)
	health_state.configure(float(definition.max_health), float(definition.armor))
	weapon.configure({
		"definition_id": definition.weapon_id,
		"magazine_size": weapon_definition.magazine_size,
		"rounds_per_minute": weapon_definition.rounds_per_minute * ranged_fire_rate_multiplier,
		"ammo": weapon_definition.magazine_size,
		"damage": weapon_definition.damage * ranged_damage_multiplier,
		"pellets": weapon_definition.pellets,
		"effective_range": weapon_definition.effective_range,
		"base_spread": weapon_definition.spread_degrees,
		"spread_per_shot": 0.25,
		"max_spread": weapon_definition.spread_degrees + 2.0,
		"spread_recovery": 2.0,
		"spread_recovery_delay": 0.3,
	})
	combat_authority.register_actor(combat_actor_id, weapon, int(weapon_definition.magazine_size) * 3)
	_apply_prototype_visual()
	return true


func _apply_prototype_visual() -> void:
	var model_path := "res://assets/generated/approved/models/character_model/%s.tscn" % String(prototype_id)
	if not ResourceLoader.exists(model_path):
		return
	var existing := get_node_or_null("ApprovedPrototypeVisual")
	if existing != null:
		remove_child(existing)
		existing.free()
	for node_name: String in ["Body", "Head", "EarLeft", "EarRight", "Vest", "Weapon"]:
		var legacy_visual := get_node_or_null(node_name) as Node3D
		if legacy_visual != null:
			legacy_visual.visible = false
	var model := (load(model_path) as PackedScene).instantiate() as Node3D
	model.name = "ApprovedPrototypeVisual"
	model.visible = false
	add_child(model)
	var sprite := get_node_or_null("RemasterSprite") as Sprite3D
	var remaster_path := remaster_texture_for_prototype(prototype_id)
	if sprite != null and ResourceLoader.exists(remaster_path):
		sprite.texture = load(remaster_path)
	if sprite is ActorSpritePresenter:
		sprite.set_directional_asset_key(String(prototype_id))


func remaster_texture_for_prototype(value: StringName) -> String:
	return "res://assets/generated/approved/remaster/characters/%s.png" % String(value)


func configure(new_search_duration: float, new_return_duration: float) -> void:
	search_duration = maxf(0.0, new_search_duration)
	return_duration = maxf(0.0, new_return_duration)
	state = PATROL
	state_elapsed = 0.0
	has_last_known_position = false
	_capture_patrol_origin()


func investigate(position: Vector3) -> bool:
	if state == DEAD:
		return false
	last_known_position = position
	has_last_known_position = true
	_set_state(INVESTIGATE)
	return true


func receive_noise(observer_position: Vector3, noise: RefCounted) -> bool:
	if state == DEAD or noise == null:
		return false
	if observer_position.distance_to(noise.position) > hearing_radius or not PerceptionSensorScript.can_hear(observer_position, noise):
		return false
	return investigate(noise.position)


func acquire_target(position: Vector3) -> bool:
	if state == DEAD:
		return false
	last_known_position = position
	has_last_known_position = true
	if state != ENGAGE:
		_play_voice("alert")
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
	elif state == RETURN:
		has_last_known_position = false
		_set_state(PATROL)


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
	elif state == RETURN and not has_patrol_origin and state_elapsed + 0.0001 >= return_duration:
		has_last_known_position = false
		_set_state(PATROL)


func die() -> void:
	if state == DEAD:
		return
	velocity = Vector3.ZERO
	collision_layer = 0
	if click_hit_proxy != null:
		click_hit_proxy.collision_layer = 0
	combat_authority.set_actor_alive(combat_actor_id, false)
	AnimationCatalogScript.play(animation_player, &"anim_hound_death" if prototype_id == &"enemy_hound" else &"anim_biped_death_b")
	_play_voice("death")
	if remaster_sprite != null:
		remaster_sprite.set_dead(true)
	if is_inside_tree():
		get_tree().call_group("gameplay_vfx", "burst", &"vfx_death", global_position + Vector3.UP)
	_set_state(DEAD)


func receive_damage_result(_hit_event: Dictionary, damage_result: Dictionary) -> void:
	if remaster_sprite != null:
		remaster_sprite.flash_hit()
	if damage_result.get("killed", false):
		die()
	else:
		action_animation_remaining = AnimationCatalogScript.play_action(
			animation_player,
			&"anim_hound_hit" if prototype_id == &"enemy_hound" else &"anim_biped_hit"
		)
		_play_voice("hurt")
		if is_inside_tree():
			get_tree().call_group("gameplay_vfx", "burst", &"vfx_hit_actor", global_position + Vector3.UP)


func request_attack(now_seconds: float, direction: Vector3, hit_query: Callable) -> Dictionary:
	if not raid_active:
		return {"accepted": false, "reason": &"raid_inactive", "events": []}
	if state != ENGAGE:
		return {"accepted": false, "reason": &"not_engaged", "events": []}
	if attack_mode != &"ranged":
		return {"accepted": false, "reason": &"wrong_attack_mode", "events": []}
	var result: Dictionary = combat_authority.request_fire(
		combat_actor_id,
		now_seconds,
		direction,
		230331,
		hit_query
	)
	if not result.accepted and result.reason == &"empty":
		var reload_result: Dictionary = combat_authority.request_reload(combat_actor_id)
		if reload_result.accepted and int(reload_result.consumed) > 0:
			action_animation_remaining = AnimationCatalogScript.play_action(
				animation_player,
				StringName("anim_biped_reload_%s" % String(weapon.definition_id).trim_prefix("weapon_"))
			)
			if remaster_sprite != null:
				remaster_sprite.play_action(&"reload", maxf(0.65, action_animation_remaining))
	elif result.accepted:
		action_animation_remaining = AnimationCatalogScript.play_action_if_unlocked(
			animation_player,
			StringName("anim_biped_fire_%s" % String(weapon.definition_id).trim_prefix("weapon_")),
			action_animation_remaining
		)
		if remaster_sprite != null:
			remaster_sprite.play_action(&"fire", 0.18)
		var origin := (global_position if is_inside_tree() else position) + Vector3.UP * 1.15
		var shot: Dictionary = GameplayVfxScript.describe_shot(result, origin, weapon.effective_range)
		if not shot.confirmed_hit and hit_query.is_valid():
			var presentation_hit: Dictionary = hit_query.call(shot.direction)
			if presentation_hit.has("position"):
				shot.end = Vector3(presentation_hit.position)
		if is_inside_tree():
			get_tree().call_group("gameplay_vfx", "show_shot", shot.origin, shot.end, true, shot.confirmed_hit)
			get_tree().call_group(
				"gameplay_vfx",
				"burst",
				StringName("vfx_muzzle_%s" % String(weapon.definition_id).trim_prefix("weapon_")),
				origin
			)
		ranged_shot_fired.emit(origin)
		combat_noise.emit(global_position if is_inside_tree() else position)
	return result


func request_melee_attack(now_seconds: float, target: Object, distance: float) -> Dictionary:
	if not raid_active:
		return {"accepted": false, "reason": &"raid_inactive", "events": []}
	if attack_mode != &"melee":
		return {"accepted": false, "reason": &"wrong_attack_mode", "events": []}
	if now_seconds - last_melee_time + 0.000001 < melee_cooldown:
		return {"accepted": false, "reason": &"rate_limited", "events": []}
	var result: Dictionary = combat_authority.request_melee(
		combat_actor_id,
		target,
		melee_damage,
		distance,
		melee_range
	)
	if result.accepted:
		last_melee_time = now_seconds
		action_animation_remaining = AnimationCatalogScript.play_action(
			animation_player,
			&"anim_hound_bite" if prototype_id == &"enemy_hound" else &"anim_biped_interact"
		)
		if remaster_sprite != null:
			remaster_sprite.play_action(&"melee", maxf(0.32, action_animation_remaining))
		combat_noise.emit(global_position if is_inside_tree() else position)
	return result


func _physics_process(delta: float) -> void:
	if not raid_active:
		velocity = Vector3.ZERO
		return
	weapon.advance(delta)
	action_animation_remaining = AnimationCatalogScript.advance_action_lock(action_animation_remaining, delta)
	advance_state(delta)
	_update_runtime_perception(delta)
	var has_motion_target := state in [INVESTIGATE, ENGAGE, SEARCH] and has_last_known_position
	has_motion_target = has_motion_target or (state == RETURN and has_patrol_origin)
	if has_motion_target:
		var motion_target := _motion_target_position()
		if navigation_agent != null:
			navigation_agent.target_position = motion_target
			if not navigation_agent.is_navigation_finished():
				motion_target = navigation_agent.get_next_path_position()
		var offset := motion_target - global_position
		offset.y = 0.0
		if offset.length() > 0.35:
			velocity = offset.normalized() * move_speed
			move_and_slide()
			var facing_direction := velocity
			if state == ENGAGE and is_instance_valid(target_actor):
				facing_direction = target_actor.global_position - global_position
			rotation.y = yaw_for_world_direction(facing_direction)
			if action_animation_remaining <= 0.0:
				AnimationCatalogScript.play(animation_player, &"anim_hound_run" if prototype_id == &"enemy_hound" else &"anim_biped_run")
		else:
			velocity = Vector3.ZERO
			if action_animation_remaining <= 0.0:
				AnimationCatalogScript.play(animation_player, _idle_animation())
			arrive_at_destination()
	else:
		velocity = Vector3.ZERO
	if remaster_sprite != null:
		remaster_sprite.set_motion_state(velocity.length_squared() > 0.01, prototype_id == &"enemy_hound")
	_update_sprite_facing()


func _update_sprite_facing() -> void:
	if remaster_sprite == null:
		return
	var facing_direction := Vector3(velocity.x, 0.0, velocity.z)
	if state == ENGAGE and is_instance_valid(target_actor):
		facing_direction = target_actor.global_position - global_position
		facing_direction.y = 0.0
	remaster_sprite.face_world_direction(facing_direction, get_viewport().get_camera_3d())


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
	var observer_forward := -global_transform.basis.z
	if state == ENGAGE:
		observer_forward = target_actor.global_position - global_position
	var visible := observe_target(global_position, observer_forward, target_actor.global_position, clear_sight)
	if visible and state_elapsed + 0.0001 >= reaction_delay:
		var now_seconds := Time.get_ticks_msec() / 1000.0
		var target_distance := global_position.distance_to(target_actor.global_position)
		if attack_mode == &"melee" and target_in_attack_range(target_distance, attack_mode, weapon.effective_range, melee_range):
			request_melee_attack(now_seconds, target_actor, target_distance)
		elif attack_mode == &"ranged" and target_in_attack_range(target_distance, attack_mode, weapon.effective_range, melee_range):
			var direction := (target_position - origin).normalized()
			request_attack(now_seconds, direction, Callable(self, "_query_target_hit"))


func _query_target_hit(direction: Vector3) -> Dictionary:
	var origin := global_position + Vector3.UP * 1.15
	var query := PhysicsRayQueryParameters3D.create(origin, origin + direction * weapon.effective_range, 1)
	query.exclude = [get_rid()]
	return get_world_3d().direct_space_state.intersect_ray(query)


func set_raid_active(active: bool) -> void:
	raid_active = active
	if not active:
		velocity = Vector3.ZERO
		combat_authority.set_actor_alive(combat_actor_id, false)


func _idle_animation() -> StringName:
	if prototype_id == &"enemy_hound":
		return &"anim_hound_idle"
	return &"anim_biped_idle_unarmed" if attack_mode == &"melee" else &"anim_biped_idle_longgun"


func _capture_patrol_origin() -> void:
	patrol_origin = global_position if is_inside_tree() else position
	has_patrol_origin = true


func _motion_target_position() -> Vector3:
	if state == RETURN and has_patrol_origin:
		return patrol_origin
	if state == ENGAGE and is_instance_valid(target_actor):
		var desired_position := global_position + combat_motion_offset(
			target_actor.global_position - global_position,
			attack_mode,
			weapon.effective_range
		)
		return clamp_to_patrol_leash(desired_position, patrol_origin, patrol_leash_distance)
	return last_known_position


static func yaw_for_world_direction(world_direction: Vector3) -> float:
	var flat_direction := Vector3(world_direction.x, 0.0, world_direction.z)
	if flat_direction.length_squared() < 0.0001:
		return 0.0
	return atan2(-flat_direction.x, -flat_direction.z)


static func combat_motion_offset(
	to_target: Vector3,
	mode: StringName,
	effective_range: float
) -> Vector3:
	var flat_offset := Vector3(to_target.x, 0.0, to_target.z)
	if flat_offset.length_squared() < 0.0001 or mode == &"melee":
		return flat_offset
	var distance := flat_offset.length()
	var minimum_distance := maxf(1.5, effective_range * 0.35)
	var maximum_distance := maxf(minimum_distance + 0.5, effective_range * 0.75)
	if distance > maximum_distance:
		return flat_offset
	if distance < minimum_distance:
		return -flat_offset.normalized() * (minimum_distance - distance + 0.75)
	return Vector3.ZERO


static func target_in_attack_range(
	distance: float,
	mode: StringName,
	effective_range: float,
	melee_attack_range: float
) -> bool:
	var maximum_distance := melee_attack_range if mode == &"melee" else effective_range
	return distance >= 0.0 and distance <= maxf(0.0, maximum_distance)


static func clamp_to_patrol_leash(
	desired_position: Vector3,
	origin: Vector3,
	maximum_distance: float
) -> Vector3:
	var offset := desired_position - origin
	offset.y = 0.0
	var leash := maxf(0.0, maximum_distance)
	if offset.length() <= leash:
		return desired_position
	var clamped := origin + offset.normalized() * leash
	clamped.y = desired_position.y
	return clamped


func _play_voice(event_name: String) -> void:
	var player := get_node_or_null("VoiceSFX") as AudioStreamPlayer3D
	var path := "res://assets/generated/approved/audio/sfx/sfx_%s_%s.ogg" % [String(prototype_id), event_name]
	if player != null and is_inside_tree() and ResourceLoader.exists(path):
		player.stream = load(path)
		player.play()


func _set_state(next_state: StringName) -> void:
	state = next_state
	state_elapsed = 0.0
