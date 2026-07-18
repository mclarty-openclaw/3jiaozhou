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
@export var moving_bob_height := 0.075
@export var moving_bob_speed := 8.0
@export var direction_hysteresis_degrees := 4.0

var base_y := 0.0
var elapsed := 0.0
var hit_flash_remaining := 0.0
var dead := false
var directional_asset_key := ""
var current_direction: StringName = &"south"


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
	var actor := get_parent() as CharacterBody3D
	var moving := actor != null and actor.velocity.length_squared() > 0.04
	var bob_height := moving_bob_height if moving else idle_bob_height
	var bob_speed := moving_bob_speed if moving else idle_bob_speed
	position.y = base_y + sin(elapsed * bob_speed) * bob_height
	rotation.z = sin(elapsed * bob_speed * 0.5) * (0.025 if moving else 0.01)


func flash_hit() -> void:
	hit_flash_remaining = 0.12


func set_dead(value: bool) -> void:
	dead = value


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
	var path := "res://assets/generated/approved/remaster/characters/directional/%s_%s.png" % [
		directional_asset_key,
		String(current_direction),
	]
	if ResourceLoader.exists(path):
		texture = load(path)
