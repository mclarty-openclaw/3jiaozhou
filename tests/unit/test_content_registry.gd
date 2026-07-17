extends RefCounted


func run(context) -> void:
	var registry_script := load("res://src/content/content_registry.gd")
	context.assert_true(registry_script != null, "content registry script must load")
	if registry_script == null:
		context.complete_suite()
		return

	var registry = registry_script.new()
	context.assert_equal(
		ProjectSettings.get_setting("autoload/ContentRegistry", ""),
		"*res://src/content/content_registry.gd",
		"content registry is wired as a startup autoload"
	)
	context.assert_true(
		registry.has_method("validate_project_content"),
		"content registry exposes startup directory validation"
	)
	var valid_item = _item("mat_scrap", 20)
	var valid_ammo = _item("ammo_light", 30)
	var valid_items: Array = [valid_item, valid_ammo]
	var valid_weapon = _weapon("weapon_pistol", "ammo_light")
	var valid_enemy = _enemy("enemy_rummager", "weapon_pistol")
	var valid_loot = _loot_table("loot_tools", "mat_scrap")
	var valid_recipe = _recipe("recipe_bandage", "mat_scrap", "mat_scrap")
	var errors: Array[String] = registry.validate_all(
		valid_items, [valid_weapon], [valid_enemy], [valid_loot], [valid_recipe], false
	)
	context.assert_equal(errors, [], "valid linked content passes")

	var duplicate_errors: Array[String] = registry.validate_all(
		[valid_item, valid_ammo, _item("mat_scrap", 1)], [valid_weapon], [valid_enemy], [valid_loot], [valid_recipe], false
	)
	context.assert_true(not duplicate_errors.is_empty(), "duplicate IDs fail validation")

	var empty_id_errors: Array[String] = registry.validate_all(
		[_item("", 1)], [valid_weapon], [valid_enemy], [valid_loot], [valid_recipe], false
	)
	context.assert_true(not empty_id_errors.is_empty(), "empty IDs fail validation")

	var bad_stack_errors: Array[String] = registry.validate_all(
		[_item("mat_scrap", 0), valid_ammo], [valid_weapon], [valid_enemy], [valid_loot], [valid_recipe], false
	)
	context.assert_true(not bad_stack_errors.is_empty(), "non-positive stack limits fail validation")

	var bad_ammo_errors: Array[String] = registry.validate_all(
		[valid_item], [_weapon("weapon_pistol", "")], [valid_enemy], [valid_loot], [valid_recipe], false
	)
	context.assert_true(not bad_ammo_errors.is_empty(), "weapon without ammo type fails validation")

	var missing_reference_errors: Array[String] = registry.validate_all(
		valid_items, [valid_weapon], [_enemy("enemy_rummager", "missing_weapon")], [valid_loot], [valid_recipe], false
	)
	context.assert_true(not missing_reference_errors.is_empty(), "missing references fail validation")

	var missing_recipe_reference_errors: Array[String] = registry.validate_all(
		valid_items, [valid_weapon], [valid_enemy], [valid_loot],
		[_recipe("recipe_bad", "missing_input", "mat_scrap")], false
	)
	context.assert_true(not missing_recipe_reference_errors.is_empty(), "recipe item references must exist")

	var release_errors: Array[String] = registry.validate_all([], [], [], [], [], true)
	context.assert_true(release_errors.size() >= 5, "release validation requires every content category")
	if registry.has_method("validate_project_content"):
		context.assert_equal(
			registry.validate_project_content(true),
			[],
			"checked-in project content passes startup release validation"
		)
	var counts: Dictionary = registry.project_content_counts()
	context.assert_equal(counts, {
		"items": 30,
		"weapons": 4,
		"enemies": 5,
		"loot_tables": 5,
		"recipes": 6,
	}, "release content has the exact fixed v1 counts")
	if registry is Node:
		registry.free()
	context.complete_suite()


func _item(id: String, stack_limit: int):
	var definition = load("res://src/content/item_definition.gd").new()
	definition.id = id
	definition.stack_limit = stack_limit
	return definition


func _weapon(id: String, ammo_type: String):
	var definition = load("res://src/content/weapon_definition.gd").new()
	definition.id = id
	definition.ammo_type = ammo_type
	return definition


func _enemy(id: String, weapon_id: String):
	var definition = load("res://src/content/enemy_definition.gd").new()
	definition.id = id
	definition.weapon_id = weapon_id
	return definition


func _loot_table(id: String, item_id: String):
	var definition = load("res://src/content/loot_table_definition.gd").new()
	definition.id = id
	var entries: Array[Dictionary] = [{"item_id": item_id, "weight": 1.0}]
	definition.entries = entries
	return definition


func _recipe(id: String, input_id: String, output_id: String):
	var definition = load("res://src/content/recipe_definition.gd").new()
	definition.id = id
	var inputs: Array[Dictionary] = [{"item_id": input_id, "count": 1}]
	var outputs: Array[Dictionary] = [{"item_id": output_id, "count": 1}]
	definition.inputs = inputs
	definition.outputs = outputs
	return definition
