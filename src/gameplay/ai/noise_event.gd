class_name NoiseEvent
extends RefCounted

var position := Vector3.ZERO
var radius := 0.0
var source_id: StringName = &""
var timestamp := 0.0


func configure(
	new_position: Vector3,
	new_radius: float,
	new_source_id: StringName,
	new_timestamp: float
) -> void:
	position = new_position
	radius = maxf(0.0, new_radius)
	source_id = new_source_id
	timestamp = new_timestamp
