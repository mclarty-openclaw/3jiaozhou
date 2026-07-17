class_name PerceptionSensor
extends RefCounted


static func can_see(
	observer_position: Vector3,
	observer_forward: Vector3,
	target_position: Vector3,
	max_distance: float,
	field_of_view_degrees: float,
	has_line_of_sight: bool
) -> bool:
	if not has_line_of_sight:
		return false
	var offset := target_position - observer_position
	offset.y = 0.0
	if offset.length_squared() <= 0.0001:
		return true
	if offset.length() > maxf(0.0, max_distance):
		return false
	var forward := observer_forward
	forward.y = 0.0
	if forward.length_squared() <= 0.0001:
		return false
	var half_angle := deg_to_rad(clampf(field_of_view_degrees, 0.0, 360.0) * 0.5)
	return forward.normalized().dot(offset.normalized()) >= cos(half_angle)


static func can_hear(observer_position: Vector3, noise: RefCounted) -> bool:
	if noise == null:
		return false
	return observer_position.distance_to(noise.position) <= noise.radius
