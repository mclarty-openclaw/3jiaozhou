extends RefCounted

const DEFINITIONS := {
	&"scrap": {"grid_size": Vector2i.ONE, "unit_weight": 1.0, "stack_limit": 20},
	&"rifle": {"grid_size": Vector2i(2, 1), "unit_weight": 4.0, "stack_limit": 1},
}


func run(context) -> void:
	var item_script := load("res://src/domain/inventory/item_instance.gd")
	var grid_script := load("res://src/domain/inventory/grid_inventory.gd")
	context.assert_true(item_script != null, "item instance script must load")
	context.assert_true(grid_script != null, "grid inventory script must load")
	if item_script == null or grid_script == null:
		context.complete_suite()
		return

	var inventory = grid_script.new()
	inventory.configure(Vector2i(4, 3), DEFINITIONS, 20.0, 30.0)
	var rifle = _item(item_script, "rifle-a", &"rifle", 1)
	context.assert_false(inventory.add_item(rifle, Vector2i(3, 2)).accepted, "item cannot cross grid boundary")
	context.assert_true(inventory.add_item(rifle, Vector2i(0, 0)).accepted, "valid item fits inside grid")
	var overlapping = _item(item_script, "rifle-b", &"rifle", 1)
	context.assert_false(inventory.add_item(overlapping, Vector2i(1, 0)).accepted, "items cannot overlap occupied cells")
	context.assert_true(inventory.add_item(overlapping, Vector2i(2, 0)).accepted, "non-overlapping item can be placed")
	context.assert_equal(inventory.occupied_cell_count(), 4, "occupied cell count reflects item footprints")
	context.assert_approx(inventory.total_weight(), 8.0, "inventory sums instance unit weights")

	var weighted = grid_script.new()
	weighted.configure(Vector2i(4, 2), DEFINITIONS, 2.0, 5.0)
	var soft_stack = _item(item_script, "scrap-soft", &"scrap", 3)
	var soft_result: Dictionary = weighted.add_item(soft_stack, Vector2i.ZERO)
	context.assert_true(soft_result.accepted, "soft weight limit does not reject placement")
	context.assert_true(soft_result.over_soft_limit, "placement reports crossing the soft weight limit")
	var hard_stack = _item(item_script, "scrap-hard", &"scrap", 3)
	context.assert_false(weighted.add_item(hard_stack, Vector2i(1, 0)).accepted, "hard weight limit rejects placement")
	context.assert_false(weighted.has_instance("scrap-hard"), "hard limit rejection leaves inventory unchanged")
	context.complete_suite()


func _item(script: GDScript, id: String, definition_id: StringName, count: int):
	var item = script.new()
	item.configure(id, definition_id, count)
	return item
