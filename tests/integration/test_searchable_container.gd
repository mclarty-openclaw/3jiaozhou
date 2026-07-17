extends RefCounted


func run(context) -> void:
	var container_script := load("res://src/gameplay/interaction/searchable_container.gd")
	var table_script := load("res://src/content/loot_table_definition.gd")
	context.assert_true(container_script != null, "searchable container script must load")
	context.assert_true(table_script != null, "search container table definition must load")
	if container_script == null or table_script == null:
		context.complete_suite()
		return

	var table = table_script.new()
	table.id = &"loot_tools"
	table.min_rolls = 1
	table.max_rolls = 1
	var entries: Array[Dictionary] = [
		{"item_id": &"mat_scrap", "weight": 1.0, "min_count": 2, "max_count": 2}
	]
	table.entries = entries
	var container = container_script.new()
	container.configure("toolbox-a", 88, table, 1.0)
	context.assert_false(container.begin_search(2.0, false, false).accepted, "container rejects search beyond interaction distance")
	context.assert_false(container.begin_search(1.0, true, false).accepted, "sprinting actor cannot search")
	context.assert_false(container.begin_search(1.0, false, true).accepted, "dead actor cannot search")
	context.assert_true(container.begin_search(1.0, false, false).accepted, "eligible actor starts search")
	var pending: Dictionary = container.advance_search(0.5)
	context.assert_equal(pending.state, &"searching", "partial duration keeps search in progress")
	context.assert_approx(pending.progress, 0.5, "search reports normalized progress")
	var opened: Dictionary = container.advance_search(0.5)
	context.assert_equal(opened.state, &"open", "completed duration opens container")
	context.assert_equal(opened.items.size(), 1, "first open exposes rolled contents")
	context.assert_equal(container.roll_count, 1, "first open rolls exactly once")
	var first_items: Array = opened.items.duplicate(true)
	container.close()
	context.assert_true(container.begin_search(1.0, false, false).accepted, "opened container can be reopened")
	var reopened: Dictionary = container.advance_search(0.0)
	context.assert_equal(reopened.items, first_items, "reopening returns persisted raid contents")
	context.assert_equal(container.roll_count, 1, "reopening never rerolls loot")
	var taken: Array = container.take_all_items()
	context.assert_equal(taken, first_items, "container contents can be transferred once")
	context.assert_true(container.take_all_items().is_empty(), "transferred container cannot duplicate loot")
	container.cancel_search()
	context.assert_false(container.is_searching, "search can be cancelled cleanly")
	container.free()
	context.complete_suite()
