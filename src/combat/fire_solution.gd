class_name FireSolution
extends RefCounted


static func calculate_direction(
	base_direction: Vector3,
	spread_degrees: float,
	battle_seed: int,
	shot_index: int
) -> Vector3:
	var forward := base_direction.normalized()
	if forward.is_zero_approx():
		forward = Vector3.FORWARD
	var reference_up := Vector3.UP
	if absf(forward.dot(reference_up)) > 0.98:
		reference_up = Vector3.RIGHT
	var right := forward.cross(reference_up).normalized()
	var local_up := right.cross(forward).normalized()
	var rng := RandomNumberGenerator.new()
	rng.seed = battle_seed + shot_index * 7919
	var radius := tan(deg_to_rad(maxf(0.0, spread_degrees)))
	var horizontal := rng.randf_range(-radius, radius)
	var vertical := rng.randf_range(-radius, radius)
	return (forward + right * horizontal + local_up * vertical).normalized()

