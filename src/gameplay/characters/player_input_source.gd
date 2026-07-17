class_name PlayerInputSource
extends Node

const IntentScript = preload("res://src/authority/player_intent.gd")

@export var enabled := true
@export_flags_3d_physics var ground_collision_mask := 2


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
	var primary_pressed := Input.is_action_just_pressed("primary_action")
	var ground_hit: Dictionary = {}
	var pointer_over_ui := get_viewport().gui_get_hovered_control() != null
	if primary_pressed and not pointer_over_ui:
		ground_hit = raycast_ground(ray_origin, ray_direction)
	var issues_ground_move := primary_pressed and should_issue_ground_move(
		ground_hit, pointer_over_ui
	)
	var move_target: Vector3 = ground_hit.get("position", aim_position)
	return build_intent(
		Input.get_vector("move_left", "move_right", "move_forward", "move_back"),
		aim_position,
		{
			"wants_fire": Input.is_action_pressed("fire"),
			"wants_aim": Input.is_action_pressed("aim"),
			"wants_reload": Input.is_action_just_pressed("reload"),
			"wants_sprint": Input.is_action_pressed("sprint"),
			"has_move_target": issues_ground_move,
			"move_target": move_target,
		}
	)


func project_to_ground(ray_origin: Vector3, ray_direction: Vector3, ground_y: float) -> Vector3:
	if is_zero_approx(ray_direction.y):
		return Vector3(ray_origin.x, ground_y, ray_origin.z)
	var distance := (ground_y - ray_origin.y) / ray_direction.y
	if distance < 0.0:
		return Vector3(ray_origin.x, ground_y, ray_origin.z)
	return ray_origin + ray_direction * distance


func raycast_ground(ray_origin: Vector3, ray_direction: Vector3) -> Dictionary:
	var query := PhysicsRayQueryParameters3D.create(
		ray_origin,
		ray_origin + ray_direction * 1000.0,
		ground_collision_mask
	)
	return get_viewport().world_3d.direct_space_state.intersect_ray(query)


static func should_issue_ground_move(ground_hit: Dictionary, pointer_over_ui: bool) -> bool:
	return not pointer_over_ui and ground_hit.has("position")
