extends RefCounted


func run(context) -> void:
	var service := load("res://src/domain/loot/loot_roll_service.gd")
	var table_script := load("res://src/content/loot_table_definition.gd")
	context.assert_true(service != null, "loot roll service must load")
	context.assert_true(table_script != null, "loot table definition must load for rolling")
	if service == null or table_script == null:
		context.complete_suite()
		return

	var table = table_script.new()
	table.id = &"loot_tools"
	table.min_rolls = 2
	table.max_rolls = 4
	var entries: Array[Dictionary] = [
		{"item_id": &"mat_scrap", "weight": 3.0, "min_count": 1, "max_count": 3},
		{"item_id": &"med_bandage", "weight": 1.0, "min_count": 1, "max_count": 1},
	]
	table.entries = entries
	var first: Dictionary = service.roll(230331, "toolbox-north", table)
	var replay: Dictionary = service.roll(230331, "toolbox-north", table)
	var other_spawn: Dictionary = service.roll(230331, "toolbox-south", table)
	context.assert_true(first.accepted, "valid loot table rolls")
	context.assert_equal(first.items, replay.items, "same raid seed, spawn and table replay exactly")
	context.assert_false(first.items == other_spawn.items, "different spawn id derives different loot")
	context.assert_true(first.items.size() >= 2 and first.items.size() <= 4, "roll count remains in table bounds")
	for item: Dictionary in first.items:
		context.assert_true(String(item.instance_id).begins_with("raid-230331-toolbox-north-"), "rolled instance ids are traceable and stable")
		context.assert_true(item.stack_count >= 1 and item.stack_count <= 3, "rolled stack count remains in entry bounds")

	var invalid: Dictionary = service.roll(1, "bad", null)
	context.assert_false(invalid.accepted, "missing loot table is rejected")
	context.assert_equal(invalid.reason, &"invalid_loot_table", "invalid table has stable reason")
	var empty = table_script.new()
	empty.id = &"empty"
	context.assert_false(service.roll(1, "bad", empty).accepted, "empty loot entries are rejected")
	var alternate = table_script.new()
	alternate.id = &"loot_medical"
	alternate.min_rolls = 2
	alternate.max_rolls = 4
	alternate.entries = entries
	var alternate_result: Dictionary = service.roll(230331, "toolbox-north", alternate)
	context.assert_false(
		first.items[0].instance_id == alternate_result.items[0].instance_id,
		"different loot tables at one spawn cannot mint duplicate instance ids"
	)
	context.complete_suite()
