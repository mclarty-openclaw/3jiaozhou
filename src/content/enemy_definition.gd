class_name EnemyDefinition
extends Resource

@export var id: StringName
@export var display_name: String
@export var weapon_id: StringName
@export var max_health := 50.0
@export var armor := 0.0
@export var move_speed := 3.0
@export var hearing_radius := 12.0
@export var sight_range := 18.0
@export var attack_mode: StringName = &"ranged"
@export var melee_damage := 0.0
@export var melee_range := 0.0
