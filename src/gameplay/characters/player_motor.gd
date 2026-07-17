class_name PlayerMotor
extends CharacterBody3D

const IntentScript = preload("res://src/authority/player_intent.gd")

@export var walk_speed := 4.5
@export var sprint_multiplier := 1.5
@export var input_source_path: NodePath = ^"PlayerInputSource"

var current_intent = IntentScript.new()

@onready var input_source: Node = get_node(input_source_path)


func _physics_process(_delta: float) -> void:
	current_intent = input_source.read_live_intent(get_viewport().get_camera_3d())
	var speed := walk_speed * (sprint_multiplier if current_intent.wants_sprint else 1.0)
	velocity.x = current_intent.move.x * speed
	velocity.z = current_intent.move.y * speed
	velocity.y = 0.0
	move_and_slide()
	_face_aim_point(current_intent.aim_world)


func _face_aim_point(aim_point: Vector3) -> void:
	var flat_direction := aim_point - global_position
	flat_direction.y = 0.0
	if flat_direction.length_squared() < 0.001:
		return
	rotation.y = atan2(flat_direction.x, flat_direction.z)
