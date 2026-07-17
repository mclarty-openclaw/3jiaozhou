class_name Interactable
extends Area3D

@export var interaction_distance := 1.8


func validate_interaction(distance: float, sprinting: bool, actor_dead: bool) -> Dictionary:
	if actor_dead:
		return {"accepted": false, "reason": &"actor_dead"}
	if sprinting:
		return {"accepted": false, "reason": &"actor_sprinting"}
	if distance > interaction_distance:
		return {"accepted": false, "reason": &"out_of_range"}
	return {"accepted": true, "reason": &"ok"}
