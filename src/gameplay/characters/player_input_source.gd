class_name PlayerInputSource
extends Node

const IntentScript = preload("res://src/authority/player_intent.gd")

@export var enabled := true


func build_intent(
	move_input: Vector2,
	aim_position: Vector3,
	flags: Dictionary = {}
) -> Variant:
	if not enabled:
		return IntentScript.create(Vector2.ZERO, Vector3.ZERO)
	return IntentScript.create(move_input, aim_position, flags)


func read_live_intent(camera: Camera3D) -> Variant:
	if not enabled or camera == null:
		return IntentScript.create(Vector2.ZERO, Vector3.ZERO)
	var mouse_position := get_viewport().get_mouse_position()
	var ray_origin := camera.project_ray_origin(mouse_position)
	var ray_direction := camera.project_ray_normal(mouse_position)
	var aim_position := project_to_ground(ray_origin, ray_direction, 0.0)
	return build_intent(
		Input.get_vector("move_left", "move_right", "move_forward", "move_back"),
		aim_position,
		{
			"wants_fire": Input.is_action_pressed("fire"),
			"wants_aim": Input.is_action_pressed("aim"),
			"wants_reload": Input.is_action_just_pressed("reload"),
			"wants_sprint": Input.is_action_pressed("sprint"),
		}
	)


func project_to_ground(ray_origin: Vector3, ray_direction: Vector3, ground_y: float) -> Vector3:
	if is_zero_approx(ray_direction.y):
		return Vector3(ray_origin.x, ground_y, ray_origin.z)
	var distance := (ground_y - ray_origin.y) / ray_direction.y
	if distance < 0.0:
		return Vector3(ray_origin.x, ground_y, ray_origin.z)
	return ray_origin + ray_direction * distance
