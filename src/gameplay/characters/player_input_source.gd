class_name PlayerInputSource
extends Node

const IntentScript = preload("res://src/authority/player_intent.gd")

@export var enabled := true
@export_flags_3d_physics var ground_collision_mask := 2
@export_flags_3d_physics var attack_collision_mask := 4

var last_pointer_position := Vector2.ZERO
var has_pointer_event := false


func _input(event: InputEvent) -> void:
	if event is InputEventMouse:
		last_pointer_position = event.position
		has_pointer_event = true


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
	var mouse_position := last_pointer_position if has_pointer_event else get_viewport().get_mouse_position()
	var ray_origin := camera.project_ray_origin(mouse_position)
	var ray_direction := camera.project_ray_normal(mouse_position)
	var aim_position := project_to_ground(ray_origin, ray_direction, 0.0)
	var primary_pressed := Input.is_action_just_pressed("primary_action")
	var primary_hit: Dictionary = {}
	var pointer_over_ui := get_viewport().gui_get_hovered_control() != null
	if primary_pressed and not pointer_over_ui:
		primary_hit = raycast_primary(ray_origin, ray_direction)
	var primary_kind := classify_primary_hit(primary_hit)
	var issues_ground_move := (
		primary_pressed
		and primary_kind == &"move"
		and should_issue_ground_move(primary_hit, pointer_over_ui)
	)
	var issues_attack := primary_pressed and primary_kind == &"attack" and not pointer_over_ui
	var primary_position := resolve_primary_position(primary_hit, aim_position)
	if primary_pressed and not primary_hit.is_empty():
		aim_position = primary_position
	return build_intent(
		Input.get_vector("move_left", "move_right", "move_forward", "move_back"),
		aim_position,
		{
			"wants_fire": Input.is_action_pressed("fire") or issues_attack,
			"wants_aim": Input.is_action_pressed("aim"),
			"wants_reload": Input.is_action_just_pressed("reload"),
			"wants_sprint": Input.is_action_pressed("sprint"),
			"has_move_target": issues_ground_move,
			"move_target": primary_position,
		}
	)


func project_to_ground(ray_origin: Vector3, ray_direction: Vector3, ground_y: float) -> Vector3:
	if is_zero_approx(ray_direction.y):
		return Vector3(ray_origin.x, ground_y, ray_origin.z)
	var distance := (ground_y - ray_origin.y) / ray_direction.y
	if distance < 0.0:
		return Vector3(ray_origin.x, ground_y, ray_origin.z)
	return ray_origin + ray_direction * distance


func raycast_primary(ray_origin: Vector3, ray_direction: Vector3) -> Dictionary:
	var query := PhysicsRayQueryParameters3D.create(
		ray_origin,
		ray_origin + ray_direction * 1000.0,
		ground_collision_mask | attack_collision_mask
	)
	query.collide_with_areas = true
	return get_viewport().world_3d.direct_space_state.intersect_ray(query)


static func should_issue_ground_move(ground_hit: Dictionary, pointer_over_ui: bool) -> bool:
	return not pointer_over_ui and ground_hit.has("position")


static func resolve_primary_position(hit: Dictionary, fallback: Vector3) -> Vector3:
	var collider = hit.get("collider")
	if collider != null and collider.has_method("click_aim_world_position"):
		var actor_aim_position = collider.click_aim_world_position()
		if actor_aim_position is Vector3:
			return actor_aim_position
	return hit.get("position", fallback) as Vector3


static func classify_primary_hit(hit: Dictionary) -> StringName:
	var collider = hit.get("collider")
	if collider is CollisionObject3D and (collider.collision_layer & 4) != 0:
		return &"attack"
	if collider is CollisionObject3D and (collider.collision_layer & 2) != 0:
		return &"move"
	return &"none"
