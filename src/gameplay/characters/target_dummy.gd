class_name TargetDummy
extends StaticBody3D

const HealthStateScript = preload("res://src/combat/health_state.gd")

signal hit_received(damage: float, source_id: String)
signal died

var hit_count := 0
var last_damage := 0.0
var health_state = HealthStateScript.new()


func _init() -> void:
	health_state.configure(60.0, 0.0)


func receive_damage_result(hit_event: Dictionary, damage_result: Dictionary) -> void:
	hit_count += 1
	last_damage = maxf(0.0, float(hit_event.get("damage", 0.0)))
	hit_received.emit(last_damage, String(hit_event.get("actor_id", "")))
	if damage_result.killed:
		collision_layer = 0
		died.emit()
