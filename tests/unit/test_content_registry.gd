extends RefCounted


func run(context) -> void:
	var registry_script := load("res://src/content/content_registry.gd")
	context.assert_true(registry_script != null, "content registry script must load")
	if registry_script == null:
		context.complete_suite()
		return

	var registry = registry_script.new()
	var valid_item = _item("mat_scrap", 20)
	var valid_weapon = _weapon("weapon_pistol", "ammo_light")
	var valid_enemy = _enemy("enemy_rummager", "weapon_pistol")
	var valid_loot = _loot_table("loot_tools", "mat_scrap")
	var errors: Array[String] = registry.validate_all(
		[valid_item], [valid_weapon], [valid_enemy], [valid_loot], false
	)
	context.assert_equal(errors, [], "valid linked content passes")

	var duplicate_errors: Array[String] = registry.validate_all(
		[valid_item, _item("mat_scrap", 1)], [valid_weapon], [valid_enemy], [valid_loot], false
	)
	context.assert_true(not duplicate_errors.is_empty(), "duplicate IDs fail validation")

	var empty_id_errors: Array[String] = registry.validate_all(
		[_item("", 1)], [valid_weapon], [valid_enemy], [valid_loot], false
	)
	context.assert_true(not empty_id_errors.is_empty(), "empty IDs fail validation")

	var bad_stack_errors: Array[String] = registry.validate_all(
		[_item("mat_scrap", 0)], [valid_weapon], [valid_enemy], [valid_loot], false
	)
	context.assert_true(not bad_stack_errors.is_empty(), "non-positive stack limits fail validation")

	var bad_ammo_errors: Array[String] = registry.validate_all(
		[valid_item], [_weapon("weapon_pistol", "")], [valid_enemy], [valid_loot], false
	)
	context.assert_true(not bad_ammo_errors.is_empty(), "weapon without ammo type fails validation")

	var missing_reference_errors: Array[String] = registry.validate_all(
		[valid_item], [valid_weapon], [_enemy("enemy_rummager", "missing_weapon")], [valid_loot], false
	)
	context.assert_true(not missing_reference_errors.is_empty(), "missing references fail validation")

	var release_errors: Array[String] = registry.validate_all([], [], [], [], true)
	context.assert_true(release_errors.size() >= 4, "release validation requires every content category")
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
