class_name WorkbenchStation
extends Node3D

const CraftingServiceScript = preload("res://src/domain/inventory/crafting_service.gd")

@export var workbench_level := 1


func craft(profile: Dictionary, recipe_id: StringName, craft_id: String) -> Dictionary:
	var resource_path := "res://content/recipes/%s.tres" % String(recipe_id)
	var definition = load(resource_path) if ResourceLoader.exists(resource_path) else null
	if definition == null:
		return {"accepted": false, "reason": &"unknown_recipe", "outputs": 0}
	var recipe := {
		"id": definition.id,
		"workbench_level": definition.workbench_level,
		"inputs": definition.inputs.duplicate(true),
		"outputs": definition.outputs.duplicate(true),
	}
	return CraftingServiceScript.craft(profile, recipe, workbench_level, craft_id)
