class_name BuildingPortal
extends Area3D

signal transition_requested(interior_id: StringName, entering: bool)

@export var interior_id: StringName = &"clinic"
@export var entering := true
@export var interaction_distance := 1.8
@export var open_angle_degrees := -96.0
@export var open_duration := 0.28
@export var door_pivot_path: NodePath = ^"DoorPivot"
@export var door_collision_path: NodePath = ^"DoorPivot/DoorBody/Collision"

var door_open := false
var transition_active := false

@onready var door_pivot: Node3D = get_node_or_null(door_pivot_path)
@onready var door_collision: CollisionShape3D = get_node_or_null(door_collision_path)


func configure(new_interior_id: StringName, enters_building: bool, distance: float = 1.8) -> void:
	interior_id = new_interior_id
	entering = enters_building
	interaction_distance = maxf(0.1, distance)


func can_interact(actor_world_position: Vector3) -> bool:
	var portal_position := global_position if is_inside_tree() else position
	return not transition_active and actor_world_position.distance_to(portal_position) <= interaction_distance


func request_transition(actor_world_position: Vector3) -> bool:
	if not can_interact(actor_world_position):
		return false
	transition_requested.emit(interior_id, entering)
	return true


func begin_open() -> bool:
	if transition_active:
		return false
	transition_active = true
	door_open = true
	if door_collision != null:
		door_collision.set_deferred("disabled", true)
	_animate_door(deg_to_rad(open_angle_degrees))
	return true


func finish_transition() -> void:
	transition_active = false


func close_door() -> void:
	door_open = false
	transition_active = false
	if door_collision != null:
		door_collision.set_deferred("disabled", false)
	_animate_door(0.0)


func interaction_prompt() -> String:
	return "E 开门进入废弃诊所" if entering else "E 开门离开废弃诊所"


func _animate_door(target_rotation_y: float) -> void:
	if door_pivot == null or not is_inside_tree():
		return
	var tween := create_tween()
	tween.set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	tween.tween_property(door_pivot, "rotation:y", target_rotation_y, open_duration)
