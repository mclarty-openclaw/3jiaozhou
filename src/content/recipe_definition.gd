class_name RecipeDefinition
extends Resource

@export var id: StringName
@export var display_name: String
@export var workbench_level := 1
@export var inputs: Array[Dictionary] = []
@export var outputs: Array[Dictionary] = []
