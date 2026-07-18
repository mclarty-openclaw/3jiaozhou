class_name ActorHitProxy
extends Area3D


var health_state:
	get:
		var actor := get_parent()
		return actor.get("health_state") if actor != null else null


func receive_damage_result(hit_event: Dictionary, damage_result: Dictionary) -> void:
	var actor := get_parent()
	if actor != null and actor.has_method("receive_damage_result"):
		actor.receive_damage_result(hit_event, damage_result)
