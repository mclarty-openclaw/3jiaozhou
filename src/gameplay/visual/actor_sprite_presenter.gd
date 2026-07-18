class_name ActorSpritePresenter
extends Sprite3D

const DIRECTION_ORDER := [
	&"north",
	&"northeast",
	&"east",
	&"southeast",
	&"south",
	&"southwest",
	&"west",
	&"northwest",
]

@export var idle_bob_height := 0.035
@export var idle_bob_speed := 2.4
@export var walk_frames_per_second := 8.0
@export var run_frames_per_second := 12.0
@export var direction_hysteresis_degrees := 4.0

var base_y := 0.0
var elapsed := 0.0
var hit_flash_remaining := 0.0
var dead := false
var directional_asset_key := ""
var current_direction: StringName = &"south"
var motion_state: StringName = &"idle"
var action_state: StringName = &""
var action_elapsed := 0.0
var action_duration := 0.0
var current_frame_path := ""
var texture_cache: Dictionary = {}


func _ready() -> void:
	base_y = position.y
	_refresh_directional_texture()


func _process(delta: float) -> void:
	elapsed += delta
	hit_flash_remaining = maxf(0.0, hit_flash_remaining - delta)
	modulate = Color(1.45, 0.72, 0.58, 1.0) if hit_flash_remaining > 0.0 else Color.WHITE
	if dead:
		rotation.z = lerpf(rotation.z, -1.35, minf(1.0, delta * 8.0))
		position.y = lerpf(position.y, 0.55, minf(1.0, delta * 8.0))
		return
	if not action_state.is_empty():
		action_elapsed += delta
		if action_elapsed + 0.0001 >= action_duration:
			action_state = &""
			action_elapsed = 0.0
			action_duration = 0.0
	position.y = base_y + sin(elapsed * idle_bob_speed) * idle_bob_height if motion_state == &"idle" else base_y
	rotation.z = sin(elapsed * idle_bob_speed * 0.5) * 0.01 if motion_state == &"idle" else 0.0
	_refresh_directional_texture()


func flash_hit() -> void:
	hit_flash_remaining = 0.12
	play_action(&"hit", 0.16)


func set_dead(value: bool) -> void:
	dead = value
	if value:
		action_state = &""
		motion_state = &"idle"
	_refresh_directional_texture()


func set_motion_state(moving: bool, sprinting: bool) -> void:
	var next_state: StringName = &"idle"
	if moving:
		next_state = &"run" if sprinting else &"walk"
	if next_state == motion_state:
		return
	motion_state = next_state
	elapsed = 0.0
	_refresh_directional_texture()


func play_action(value: StringName, duration: float) -> bool:
	if dead or duration <= 0.0:
		return false
	if not action_state.is_empty() and _action_priority(value) < _action_priority(action_state):
		return false
	action_state = value
	action_elapsed = 0.0
	action_duration = duration
	_refresh_directional_texture()
	return true


func visible_animation_state() -> StringName:
	if dead:
		return &"death"
	if not action_state.is_empty():
		return action_state
	return motion_state


func visible_frame_path() -> String:
	return current_frame_path


func animation_frame_path(state: StringName, frame_index: int = 0) -> String:
	if directional_asset_key.is_empty():
		return ""
	var frame_name := ""
	match state:
		&"walk", &"run":
			var locomotion_cycle := ["", "walk_1", "", "walk_2"]
			frame_name = locomotion_cycle[posmod(frame_index, locomotion_cycle.size())]
		&"fire", &"hit":
			frame_name = "action"
		&"reload":
			frame_name = "reload"
		&"melee":
			frame_name = "action" if posmod(frame_index, 2) == 0 else "reload"
	if frame_name.is_empty():
		return _idle_frame_path()
	return "res://assets/generated/approved/remaster/characters/actions/%s/%s_%s.png" % [
		directional_asset_key,
		String(current_direction),
		frame_name,
	]


func set_directional_asset_key(value: String) -> void:
	directional_asset_key = value
	_refresh_directional_texture()


func face_world_direction(world_direction: Vector3, camera: Camera3D) -> void:
	if camera == null:
		return
	var flat_direction := Vector3(world_direction.x, 0.0, world_direction.z)
	if flat_direction.length_squared() < 0.0001:
		return
	var actor_position := global_position
	var screen_direction := camera.unproject_position(actor_position + flat_direction.normalized()) - camera.unproject_position(actor_position)
	var next_direction := direction_name_with_hysteresis(
		screen_direction,
		current_direction,
		direction_hysteresis_degrees
	)
	if next_direction == current_direction:
		return
	current_direction = next_direction
	_refresh_directional_texture()


static func direction_name_from_screen_vector(screen_direction: Vector2) -> StringName:
	if screen_direction.length_squared() < 0.0001:
		return &"south"
	var angle := atan2(screen_direction.x, -screen_direction.y)
	var octant := posmod(roundi(angle / (PI * 0.25)), DIRECTION_ORDER.size())
	return DIRECTION_ORDER[octant]


static func direction_name_with_hysteresis(
	screen_direction: Vector2,
	current: StringName,
	hysteresis_degrees: float
) -> StringName:
	if screen_direction.length_squared() < 0.0001 or not DIRECTION_ORDER.has(current):
		return direction_name_from_screen_vector(screen_direction)
	var angle := atan2(screen_direction.x, -screen_direction.y)
	var current_angle: float = DIRECTION_ORDER.find(current) * PI * 0.25
	var difference := absf(wrapf(angle - current_angle, -PI, PI))
	var switch_threshold := PI * 0.125 + deg_to_rad(maxf(0.0, hysteresis_degrees))
	if difference <= switch_threshold:
		return current
	return direction_name_from_screen_vector(screen_direction)


func _refresh_directional_texture() -> void:
	if directional_asset_key.is_empty():
		return
	var state := visible_animation_state()
	var frame_index := 0
	if state in [&"walk", &"run"]:
		var frame_rate := run_frames_per_second if state == &"run" else walk_frames_per_second
		frame_index = floori(elapsed * frame_rate)
	elif state == &"melee":
		frame_index = floori(_action_progress() * 4.0)
	var path := animation_frame_path(state, frame_index)
	if path == current_frame_path:
		return
	if not ResourceLoader.exists(path):
		path = _idle_frame_path()
	if not ResourceLoader.exists(path):
		return
	current_frame_path = path
	if not texture_cache.has(path):
		texture_cache[path] = load(path)
	texture = texture_cache[path]


func _idle_frame_path() -> String:
	return "res://assets/generated/approved/remaster/characters/directional/%s_%s.png" % [
		directional_asset_key,
		String(current_direction),
	]


func _action_progress() -> float:
	if action_duration <= 0.0:
		return 1.0
	return clampf(action_elapsed / action_duration, 0.0, 1.0)


func _action_priority(value: StringName) -> int:
	match value:
		&"death":
			return 5
		&"hit":
			return 4
		&"reload":
			return 3
		&"fire", &"melee":
			return 2
	return 1
