class_name IsometricCamera
extends Camera3D

@export var target_path: NodePath
@export var follow_speed := 8.0
@export var follow_distance := 17.0
@export var aim_offset_distance := 2.5

@onready var target: Node3D = get_node(target_path)


func _ready() -> void:
	projection = Camera3D.PROJECTION_ORTHOGONAL
	size = 14.0
	rotation_degrees = Vector3(-55.0, 45.0, 0.0)
	if target != null:
		global_position = calculate_follow_position(
			target.global_position, global_transform.basis, follow_distance
		)


func _process(delta: float) -> void:
	if target == null:
		return
	var desired := calculate_follow_position(
		target.global_position, global_transform.basis, follow_distance
	)
	if "current_intent" in target and target.current_intent.wants_aim:
		var aim_direction: Vector3 = target.current_intent.aim_world - target.global_position
		aim_direction.y = 0.0
		desired += aim_direction.normalized() * aim_offset_distance
	global_position = global_position.lerp(desired, 1.0 - exp(-follow_speed * delta))


static func calculate_follow_position(
	target_position: Vector3,
	camera_basis: Basis,
	distance: float
) -> Vector3:
	return target_position + camera_basis.z.normalized() * distance
