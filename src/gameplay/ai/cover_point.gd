class_name CoverPoint
extends Marker3D

@export var cover_normal := Vector3.FORWARD
@export var reserved_by := ""


func is_available() -> bool:
	return reserved_by.is_empty()
