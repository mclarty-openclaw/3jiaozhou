class_name ActorSpritePresenter
extends Sprite3D

@export var idle_bob_height := 0.035
@export var idle_bob_speed := 2.4
@export var moving_bob_height := 0.075
@export var moving_bob_speed := 8.0

var base_y := 0.0
var elapsed := 0.0
var hit_flash_remaining := 0.0
var dead := false


func _ready() -> void:
	base_y = position.y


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
