class_name PlayerMotor
extends CharacterBody3D

const IntentScript = preload("res://src/authority/player_intent.gd")
const WeaponRuntimeScript = preload("res://src/combat/weapon_runtime.gd")
const LocalAuthorityScript = preload("res://src/authority/local_raid_authority.gd")
const HitScanScript = preload("res://src/combat/hit_scan_service.gd")
const HealthStateScript = preload("res://src/combat/health_state.gd")
const AnimationCatalogScript = preload("res://src/gameplay/animation/animation_catalog.gd")
const GameplayVfxScript = preload("res://src/gameplay/vfx/gameplay_vfx.gd")
const WEAPON_INPUTS := {
	"weapon_1": &"weapon_pistol",
	"weapon_2": &"weapon_smg",
	"weapon_3": &"weapon_shotgun",
	"weapon_4": &"weapon_rifle",
}

signal died
signal damaged_from(source_direction: Vector3)
signal hit_confirmed(world_position: Vector3)

@export var walk_speed := 4.5
@export var sprint_multiplier := 1.5
@export var aim_move_multiplier := 0.65
@export var aim_spread_multiplier := 0.55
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
var weapon_reserves: Dictionary = {}
var weapon_magazines: Dictionary = {}
var action_animation_remaining := 0.0

@onready var input_source: Node = get_node(input_source_path)
@onready var click_marker: Node3D = get_node_or_null(click_marker_path)
@onready var muzzle_flash: GeometryInstance3D = get_node_or_null(muzzle_flash_path)
@onready var shot_sfx: AudioStreamPlayer3D = get_node_or_null("ShotSFX")
@onready var reload_sfx: AudioStreamPlayer3D = get_node_or_null("ReloadSFX")
@onready var animation_player: AnimationPlayer = get_node_or_null("AnimationPlayer")
@onready var remaster_sprite: ActorSpritePresenter = get_node_or_null("RemasterSprite")
@onready var navigation_agent: NavigationAgent3D = get_node_or_null("NavigationAgent3D")


func _init() -> void:
	health_state.configure(100.0, 25.0)


func _ready() -> void:
	add_to_group("player_actor")
	equip_weapon(&"weapon_pistol")
	_configure_character_lods()
	AnimationCatalogScript.configure(animation_player)
	AnimationCatalogScript.play(animation_player, &"anim_biped_idle_pistol")


func _physics_process(delta: float) -> void:
	if not can_accept_input():
		velocity = Vector3.ZERO
		return
	weapon.advance(delta)
	action_animation_remaining = AnimationCatalogScript.advance_action_lock(action_animation_remaining, delta)
	_process_weapon_selection()
	muzzle_flash_remaining = maxf(0.0, muzzle_flash_remaining - delta)
	if muzzle_flash != null:
		muzzle_flash.visible = muzzle_flash_remaining > 0.0
	current_intent = input_source.read_live_intent(get_viewport().get_camera_3d())
	if current_intent.has_move_target:
		has_click_destination = true
		click_destination = current_intent.move_target
		if navigation_agent != null:
			navigation_agent.target_position = click_destination
		_show_click_marker(click_destination)
	if not current_intent.move.is_zero_approx():
		cancel_click_movement()
	var movement_destination := click_destination
	var movement_arrival_distance := click_arrival_distance
	var navigation_path_available := (
		has_click_destination
		and navigation_agent != null
		and navigation_agent.get_current_navigation_path().size() >= 2
		and not navigation_agent.is_navigation_finished()
	)
	if navigation_path_available:
		movement_destination = navigation_agent.get_next_path_position()
		movement_arrival_distance = minf(click_arrival_distance, navigation_agent.path_desired_distance * 0.5)
	var move_direction := resolve_movement_direction(
		global_position,
		current_intent.move,
		has_click_destination,
		movement_destination,
		movement_arrival_distance
	)
	if has_click_destination and _click_destination_reached(move_direction):
		cancel_click_movement()
	var is_sprinting := resolve_sprint(
		current_intent.wants_sprint,
		has_click_destination,
		current_intent.sprint_held,
		current_intent.wants_aim
	)
	var speed := resolve_move_speed(
		walk_speed,
		is_sprinting,
		current_intent.wants_aim,
		sprint_multiplier,
		aim_move_multiplier
	)
	velocity.x = move_direction.x * speed
	velocity.z = move_direction.y * speed
	velocity.y = 0.0
	move_and_slide()
	_update_movement_animation(is_sprinting)
	_face_aim_point(current_intent.aim_world)
	_update_sprite_facing()
	_process_combat()


func _face_aim_point(aim_point: Vector3) -> void:
	var flat_direction := aim_point - global_position
	flat_direction.y = 0.0
	if flat_direction.length_squared() < 0.001:
		return
	rotation.y = atan2(flat_direction.x, flat_direction.z)


func _update_sprite_facing() -> void:
	if remaster_sprite == null:
		return
	var facing_direction := Vector3(velocity.x, 0.0, velocity.z)
	if current_intent.wants_aim or current_intent.wants_fire:
		facing_direction = current_intent.aim_world - global_position
		facing_direction.y = 0.0
	remaster_sprite.face_world_direction(facing_direction, get_viewport().get_camera_3d())


func _show_click_marker(destination: Vector3) -> void:
	if click_marker == null:
		return
	click_marker.global_position = marker_position(destination)
	click_marker.visible = true


func _hide_click_marker() -> void:
	if click_marker != null:
		click_marker.visible = false


func cancel_click_movement() -> void:
	has_click_destination = false
	click_destination = global_position
	if navigation_agent != null and navigation_agent.is_inside_tree():
		navigation_agent.target_position = global_position
	_hide_click_marker()


func _click_destination_reached(move_direction: Vector2) -> bool:
	if global_position.distance_to(click_destination) <= click_arrival_distance:
		return true
	if navigation_agent == null:
		return move_direction.is_zero_approx()
	return navigation_agent.is_navigation_finished() and move_direction.is_zero_approx()


func _process_combat() -> void:
	if current_intent.wants_reload:
		var reload_result: Dictionary = authority.request_reload("player")
		if reload_result.accepted:
			reserve_ammo = int(reload_result.reserve_ammo)
			if reload_sfx != null:
				reload_sfx.play()
			action_animation_remaining = AnimationCatalogScript.play_action(
				animation_player,
				StringName("anim_biped_reload_%s" % _weapon_suffix())
			)
			if remaster_sprite != null:
				remaster_sprite.play_action(&"reload", maxf(0.65, action_animation_remaining))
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
		Callable(self, "_query_weapon_hit"),
		aim_spread_multiplier if current_intent.wants_aim else 1.0
	)
	if not result.accepted:
		return
	muzzle_flash_remaining = 0.06
	if shot_sfx != null:
		shot_sfx.play()
	action_animation_remaining = AnimationCatalogScript.play_action_if_unlocked(
		animation_player,
		StringName("anim_biped_fire_%s" % _weapon_suffix()),
		action_animation_remaining
	)
	if remaster_sprite != null:
		remaster_sprite.play_action(&"fire", 0.18)
	var shot: Dictionary = GameplayVfxScript.describe_shot(result, origin, weapon.effective_range)
	if not shot.confirmed_hit:
		var presentation_hit: Dictionary = _query_weapon_hit(shot.direction)
		if presentation_hit.has("position"):
			shot.end = Vector3(presentation_hit.position)
	get_tree().call_group("gameplay_vfx", "show_shot", shot.origin, shot.end, false, shot.confirmed_hit)
	if shot.confirmed_hit:
		hit_confirmed.emit(shot.end)
	get_tree().call_group("gameplay_vfx", "burst", StringName("vfx_muzzle_%s" % _weapon_suffix()), global_position + Vector3.UP * 1.1)
	get_tree().call_group(
		"enemy_ai",
		"on_noise_event",
		global_position,
		10.0,
		&"player",
		Time.get_ticks_msec() / 1000.0
	)


func equip_weapon(definition_id: StringName) -> bool:
	var path := "res://content/weapons/%s.tres" % String(definition_id)
	if not ResourceLoader.exists(path):
		return false
	if not String(weapon.definition_id).is_empty():
		weapon_magazines[weapon.definition_id] = weapon.current_ammo
		weapon_reserves[weapon.definition_id] = reserve_ammo
	var definition := load(path)
	if definition == null:
		return false
	var magazine := int(weapon_magazines.get(definition_id, definition.magazine_size))
	reserve_ammo = int(weapon_reserves.get(definition_id, int(definition.magazine_size) * 3))
	weapon.configure({
		"definition_id": definition.id,
		"magazine_size": definition.magazine_size,
		"rounds_per_minute": definition.rounds_per_minute,
		"ammo": magazine,
		"damage": definition.damage,
		"pellets": definition.pellets,
		"effective_range": definition.effective_range,
		"base_spread": definition.spread_degrees,
		"spread_per_shot": 0.35,
		"max_spread": definition.spread_degrees + 2.6,
		"spread_recovery": 2.4,
		"spread_recovery_delay": 0.2,
	})
	authority.register_actor("player", weapon, reserve_ammo)
	_apply_weapon_visual(definition_id)
	_apply_weapon_audio(definition_id)
	return true


func _process_weapon_selection() -> void:
	for action: String in WEAPON_INPUTS:
		if Input.is_action_just_pressed(action):
			equip_weapon(WEAPON_INPUTS[action])
			return


func _apply_weapon_visual(definition_id: StringName) -> void:
	var names := {
		&"weapon_pistol": "ApprovedPistol",
		&"weapon_smg": "ApprovedSMG",
		&"weapon_shotgun": "ApprovedShotgun",
		&"weapon_rifle": "ApprovedRifle",
	}
	for weapon_id: StringName in names:
		var visual := get_node_or_null("WeaponMount/%s" % names[weapon_id]) as Node3D
		if visual != null:
			visual.visible = false
	var sprite := get_node_or_null("RemasterSprite") as Sprite3D
	var remaster_path := remaster_texture_for_weapon(definition_id)
	if sprite != null and ResourceLoader.exists(remaster_path):
		sprite.texture = load(remaster_path)
	if sprite is ActorSpritePresenter:
		sprite.set_directional_asset_key("player_%s" % String(definition_id).trim_prefix("weapon_"))


func remaster_texture_for_weapon(definition_id: StringName) -> String:
	var suffix := String(definition_id).trim_prefix("weapon_")
	return "res://assets/generated/approved/remaster/characters/player_%s.png" % suffix


func _apply_weapon_audio(definition_id: StringName) -> void:
	var suffix := String(definition_id).trim_prefix("weapon_")
	var shot_player := get_node_or_null("ShotSFX") as AudioStreamPlayer3D
	var reload_player := get_node_or_null("ReloadSFX") as AudioStreamPlayer3D
	var shot_path := "res://assets/generated/approved/audio/sfx/sfx_weapon_%s_shot_01.ogg" % suffix
	var reload_path := "res://assets/generated/approved/audio/sfx/sfx_weapon_%s_reload.ogg" % suffix
	if shot_player != null and ResourceLoader.exists(shot_path):
		shot_player.stream = load(shot_path)
	if reload_player != null and ResourceLoader.exists(reload_path):
		reload_player.stream = load(reload_path)


func _weapon_suffix() -> String:
	return String(weapon.definition_id).trim_prefix("weapon_")


func _update_movement_animation(is_sprinting: bool) -> void:
	if remaster_sprite != null:
		remaster_sprite.set_motion_state(velocity.length_squared() > 0.01, is_sprinting)
	if action_animation_remaining > 0.0:
		return
	if velocity.length_squared() > 0.01:
		AnimationCatalogScript.play(animation_player, &"anim_biped_run" if is_sprinting else &"anim_biped_walk")
	else:
		var idle := &"anim_biped_idle_pistol" if weapon.definition_id == &"weapon_pistol" else &"anim_biped_idle_longgun"
		AnimationCatalogScript.play(animation_player, idle)


func _configure_character_lods() -> void:
	var detailed := get_node_or_null("Visual")
	if detailed != null:
		for mesh: MeshInstance3D in detailed.find_children("*", "MeshInstance3D", true, false):
			mesh.visibility_range_end = 22.0
	var approved := get_node_or_null("ApprovedCharacterLOD")
	if approved == null:
		return
	for mesh: MeshInstance3D in approved.find_children("*", "MeshInstance3D", true, false):
		if mesh.name.begins_with("LOD0"):
			mesh.visibility_range_begin = 20.0
			mesh.visibility_range_end = 36.0
		elif mesh.name.begins_with("LOD1"):
			mesh.visibility_range_begin = 34.0
			mesh.visibility_range_end = 52.0
		else:
			mesh.visibility_range_begin = 50.0


func receive_damage_result(hit_event: Dictionary, damage_result: Dictionary) -> void:
	last_damage = maxf(0.0, float(hit_event.get("damage", 0.0)))
	var shot_direction: Vector3 = hit_event.get("direction", Vector3.ZERO)
	if not shot_direction.is_zero_approx():
		damaged_from.emit(-shot_direction.normalized())
	if remaster_sprite != null:
		remaster_sprite.flash_hit()
	if damage_result.get("killed", false):
		AnimationCatalogScript.play(animation_player, &"anim_biped_death_a")
		authority.set_actor_alive("player", false)
		raid_active = false
		velocity = Vector3.ZERO
		if remaster_sprite != null:
			remaster_sprite.set_dead(true)
		died.emit()
	else:
		action_animation_remaining = AnimationCatalogScript.play_action(animation_player, &"anim_biped_hit")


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
		weapon.effective_range,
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


static func resolve_move_speed(
	base_speed: float,
	is_sprinting: bool,
	is_aiming: bool,
	sprint_scale: float,
	aim_scale: float
) -> float:
	if is_aiming:
		return base_speed * clampf(aim_scale, 0.0, 1.0)
	return base_speed * (maxf(1.0, sprint_scale) if is_sprinting else 1.0)
