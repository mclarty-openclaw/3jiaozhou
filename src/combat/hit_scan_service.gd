class_name HitScanService
extends RefCounted


static func cast(
	space_state: PhysicsDirectSpaceState3D,
	origin: Vector3,
	direction: Vector3,
	max_distance: float,
	collision_mask: int,
	exclude: Array[RID] = []
) -> Dictionary:
	var query := PhysicsRayQueryParameters3D.create(
		origin,
		origin + direction.normalized() * maxf(0.0, max_distance),
		collision_mask,
		exclude
	)
	query.collide_with_areas = true
	return space_state.intersect_ray(query)
