class_name HealthState
extends RefCounted

signal damaged(result: Dictionary)
signal died

var max_health := 100.0
var health := 100.0
var armor := 0.0
var is_dead := false
var death_count := 0

var bleed_active := false
var bleed_tick_damage := 0.0
var bleed_elapsed := 0.0


func configure(new_max_health: float, starting_armor: float) -> void:
	max_health = maxf(1.0, new_max_health)
	health = max_health
	armor = maxf(0.0, starting_armor)
	is_dead = false
	death_count = 0
	bleed_active = false
	bleed_tick_damage = 0.0
	bleed_elapsed = 0.0


func apply_health_damage(amount: float) -> bool:
	if is_dead:
		return false
	health = maxf(0.0, health - maxf(0.0, amount))
	if health > 0.0:
		return false
	is_dead = true
	death_count += 1
	bleed_active = false
	died.emit()
	return true
