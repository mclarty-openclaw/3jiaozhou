class_name WorkbenchStation
extends Node3D

const CraftingServiceScript = preload("res://src/domain/inventory/crafting_service.gd")

const RECIPES := {
	&"recipe_field_ammo": {
		"id": &"recipe_field_ammo", "workbench_level": 1,
		"inputs": [{"item_id": &"mat_scrap", "count": 3}, {"item_id": &"mat_cloth", "count": 1}],
		"outputs": [{"item_id": &"ammo_light", "count": 12}],
	},
	&"recipe_bandage": {
		"id": &"recipe_bandage", "workbench_level": 1,
		"inputs": [{"item_id": &"mat_cloth", "count": 2}],
		"outputs": [{"item_id": &"med_bandage", "count": 1}],
	},
	&"recipe_fuse": {
		"id": &"recipe_fuse", "workbench_level": 1,
		"inputs": [{"item_id": &"mat_wire", "count": 2}, {"item_id": &"mat_electronics", "count": 1}],
		"outputs": [{"item_id": &"quest_fuse", "count": 1}],
	},
	&"recipe_armor_patch": {
		"id": &"recipe_armor_patch", "workbench_level": 1,
		"inputs": [{"item_id": &"mat_scrap", "count": 2}, {"item_id": &"mat_cloth", "count": 1}],
		"outputs": [{"item_id": &"med_armor_patch", "count": 1}],
	},
	&"recipe_medkit": {
		"id": &"recipe_medkit", "workbench_level": 2,
		"inputs": [{"item_id": &"med_bandage", "count": 2}, {"item_id": &"mat_chemical", "count": 1}],
		"outputs": [{"item_id": &"med_smallkit", "count": 1}],
	},
	&"recipe_shells": {
		"id": &"recipe_shells", "workbench_level": 2,
		"inputs": [{"item_id": &"mat_scrap", "count": 4}, {"item_id": &"mat_chemical", "count": 1}],
		"outputs": [{"item_id": &"ammo_shell", "count": 8}],
	},
}

@export var workbench_level := 1


func craft(profile: Dictionary, recipe_id: StringName, craft_id: String) -> Dictionary:
	if not RECIPES.has(recipe_id):
		return {"accepted": false, "reason": &"unknown_recipe", "outputs": 0}
	return CraftingServiceScript.craft(profile, RECIPES[recipe_id], workbench_level, craft_id)
