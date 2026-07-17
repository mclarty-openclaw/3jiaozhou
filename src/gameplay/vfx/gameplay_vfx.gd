class_name GameplayVfx
extends Node3D

@export var effects: Dictionary = {}


func _ready() -> void:
	add_to_group("gameplay_vfx")
	if DisplayServer.get_name() == "headless" or OS.has_environment("GODOT_QA_CAPTURE"):
		return
	for effect_id: StringName in effects:
		var particles := GPUParticles3D.new()
		particles.name = String(effect_id)
		particles.emitting = false
		particles.one_shot = true
		particles.amount = 12
		particles.lifetime = 0.65
		particles.process_material = effects[effect_id]
		var quad := QuadMesh.new()
		quad.size = Vector2(0.14, 0.14)
		particles.draw_pass_1 = quad
		add_child(particles)


func burst(effect_id: StringName, world_position: Vector3) -> bool:
	var particles := get_node_or_null(String(effect_id)) as GPUParticles3D
	if particles == null:
		return false
	particles.global_position = world_position
	particles.restart()
	particles.emitting = true
	return true
