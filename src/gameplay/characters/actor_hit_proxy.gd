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


func click_aim_world_position() -> Vector3:
	var actor := get_parent() as Node3D
	if actor == null:
		return global_position if is_inside_tree() else position
	var actor_position := actor.global_position if actor.is_inside_tree() else actor.position
	return actor_position + Vector3.UP
