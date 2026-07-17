class_name PlayerMotor
extends CharacterBody3D

const IntentScript = preload("res://src/authority/player_intent.gd")

@export var walk_speed := 4.5
@export var sprint_multiplier := 1.5
@export var click_arrival_distance := 0.25
@export var input_source_path: NodePath = ^"PlayerInputSource"
@export var click_marker_path: NodePath = ^"ClickMarker"

var current_intent = IntentScript.new()
var has_click_destination := false
var click_destination := Vector3.ZERO

@onready var input_source: Node = get_node(input_source_path)
@onready var click_marker: Node3D = get_node_or_null(click_marker_path)


func _physics_process(_delta: float) -> void:
	current_intent = input_source.read_live_intent(get_viewport().get_camera_3d())
	if current_intent.has_move_target:
		has_click_destination = true
		click_destination = current_intent.move_target
		_show_click_marker(click_destination)
	if not current_intent.move.is_zero_approx():
		has_click_destination = false
		_hide_click_marker()
	var move_direction := resolve_movement_direction(
		global_position,
		current_intent.move,
		has_click_destination,
		click_destination,
		click_arrival_distance
	)
	if has_click_destination and move_direction.is_zero_approx():
		has_click_destination = false
		_hide_click_marker()
	var is_sprinting := resolve_sprint(
		current_intent.wants_sprint,
		has_click_destination,
		current_intent.sprint_held,
		current_intent.wants_aim
	)
	var speed := walk_speed * (sprint_multiplier if is_sprinting else 1.0)
	velocity.x = move_direction.x * speed
	velocity.z = move_direction.y * speed
	velocity.y = 0.0
	move_and_slide()
	_face_aim_point(current_intent.aim_world)


func _face_aim_point(aim_point: Vector3) -> void:
	var flat_direction := aim_point - global_position
	flat_direction.y = 0.0
	if flat_direction.length_squared() < 0.001:
		return
	rotation.y = atan2(flat_direction.x, flat_direction.z)


func _show_click_marker(destination: Vector3) -> void:
	if click_marker == null:
		return
	click_marker.global_position = marker_position(destination)
	click_marker.visible = true


func _hide_click_marker() -> void:
	if click_marker != null:
		click_marker.visible = false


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
