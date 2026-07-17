class_name ItemDefinition
extends Resource

@export var id: StringName
@export var display_name: String
@export var category: StringName
@export var grid_size: Vector2i = Vector2i.ONE
@export var unit_weight := 0.1
@export var stack_limit := 1
@export var base_value := 0
@export var tags: Array[StringName] = []

