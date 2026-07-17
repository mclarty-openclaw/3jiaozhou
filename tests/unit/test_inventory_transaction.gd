extends RefCounted

const DEFINITIONS := {
	&"scrap": {"grid_size": Vector2i.ONE, "unit_weight": 0.5, "stack_limit": 20},
	&"rifle": {"grid_size": Vector2i(2, 1), "unit_weight": 4.0, "stack_limit": 1},
}


func run(context) -> void:
	var item_script := load("res://src/domain/inventory/item_instance.gd")
	var grid_script := load("res://src/domain/inventory/grid_inventory.gd")
	var request_script := load("res://src/domain/inventory/inventory_request.gd")
	var transaction_script := load("res://src/domain/inventory/inventory_transaction.gd")
	context.assert_true(item_script != null, "transaction item script must load")
	context.assert_true(grid_script != null, "transaction grid script must load")
	context.assert_true(request_script != null, "inventory request script must load")
	context.assert_true(transaction_script != null, "inventory transaction script must load")
	if item_script == null or grid_script == null or request_script == null or transaction_script == null:
		context.complete_suite()
		return

	var source = _inventory(grid_script, Vector2i(5, 3))
	var target = _inventory(grid_script, Vector2i(5, 3))
	var stack = _item(item_script, "stack-a", &"scrap", 10)
	context.assert_true(source.add_item(stack, Vector2i.ZERO).accepted, "source setup succeeds")
	var split_request = request_script.make_split(source, target, "stack-a", "stack-b", 3, Vector2i(1, 0))
	var split_result: Dictionary = transaction_script.execute(split_request)
	context.assert_true(split_result.accepted, "stack can split across inventories")
	context.assert_equal(source.get_item("stack-a").stack_count, 7, "split decrements source stack")
	context.assert_equal(target.get_item("stack-b").stack_count, 3, "split creates requested target stack")

	var merge_request = request_script.make_merge(target, source, "stack-b", "stack-a", 3)
	context.assert_true(transaction_script.execute(merge_request).accepted, "compatible stacks merge transactionally")
	context.assert_equal(source.get_item("stack-a").stack_count, 10, "merge adds units to destination stack")
	context.assert_false(target.has_instance("stack-b"), "fully merged source instance is removed")
	var at_limit = grid_script.new()
	at_limit.configure(Vector2i(5, 2), DEFINITIONS, 4.0, 5.0)
	context.assert_true(at_limit.add_item(_item(item_script, "limit-stack", &"scrap", 10), Vector2i.ZERO).accepted, "hard-limit split setup")
	var local_split = request_script.make_split(at_limit, at_limit, "limit-stack", "limit-split", 3, Vector2i(1, 0))
	context.assert_true(transaction_script.execute(local_split).accepted, "splitting inside one inventory keeps total weight unchanged")
	context.assert_approx(at_limit.total_weight(), 5.0, "same-inventory split conserves weight at hard limit")

	var rifle = _item(item_script, "rifle-a", &"rifle", 1)
	context.assert_true(source.add_item(rifle, Vector2i(0, 1)).accepted, "cross-move setup succeeds")
	var move_request = request_script.make_move(source, target, "rifle-a", Vector2i(2, 1))
	context.assert_true(transaction_script.execute(move_request).accepted, "item moves across inventories")
	context.assert_false(source.has_instance("rifle-a"), "cross move removes source instance")
	context.assert_true(target.has_instance("rifle-a"), "cross move preserves instance id at target")

	var blocked = _item(item_script, "blocked", &"rifle", 1)
	context.assert_true(source.add_item(blocked, Vector2i(0, 1)).accepted, "rollback blocker setup succeeds")
	var before_source: String = source.state_digest()
	var before_target: String = target.state_digest()
	var invalid_move = request_script.make_move(source, target, "blocked", Vector2i(2, 1))
	context.assert_false(transaction_script.execute(invalid_move).accepted, "overlapping target move is rejected")
	context.assert_equal(source.state_digest(), before_source, "failed transaction leaves source unchanged")
	context.assert_equal(target.state_digest(), before_target, "failed transaction leaves target unchanged")

	var duplicate_source = _inventory(grid_script, Vector2i(3, 2))
	var duplicate_target = _inventory(grid_script, Vector2i(3, 2))
	context.assert_true(duplicate_source.add_item(_item(item_script, "duplicate", &"scrap", 1), Vector2i.ZERO).accepted, "duplicate source setup")
	context.assert_true(duplicate_target.add_item(_item(item_script, "duplicate", &"scrap", 1), Vector2i.ZERO).accepted, "duplicate target setup")
	var duplicate_request = request_script.make_move(duplicate_source, duplicate_target, "duplicate", Vector2i(1, 0))
	var duplicate_result: Dictionary = transaction_script.execute(duplicate_request)
	context.assert_false(duplicate_result.accepted, "one instance id cannot exist in both inventories")
	context.assert_equal(duplicate_result.reason, &"duplicate_instance_id", "duplicate invariant has stable rejection reason")

	var hard_target = grid_script.new()
	hard_target.configure(Vector2i(3, 2), DEFINITIONS, 2.0, 3.0)
	var heavy_source = _inventory(grid_script, Vector2i(3, 2))
	context.assert_true(heavy_source.add_item(_item(item_script, "heavy", &"rifle", 1), Vector2i.ZERO).accepted, "heavy source setup")
	var hard_move = request_script.make_move(heavy_source, hard_target, "heavy", Vector2i.ZERO)
	context.assert_false(transaction_script.execute(hard_move).accepted, "transaction respects target hard weight limit")
	context.assert_true(heavy_source.has_instance("heavy"), "hard-limit rejection rolls source back")

	var random_a = _inventory(grid_script, Vector2i(8, 6))
	var random_b = _inventory(grid_script, Vector2i(8, 6))
	for index: int in range(8):
		var destination = random_a if index < 4 else random_b
		destination.add_item(
			_item(item_script, "random-%d" % index, &"scrap", index + 1),
			Vector2i(index % 4, 0)
		)
	var initial_units: int = random_a.total_unit_count() + random_b.total_unit_count()
	var initial_weight: float = random_a.total_weight() + random_b.total_weight()
	var random := RandomNumberGenerator.new()
	random.seed = 230331
	var split_index := 0
	for operation: int in range(1000):
		var random_source = random_a if random.randi_range(0, 1) == 0 else random_b
		var random_target = random_a if random.randi_range(0, 1) == 0 else random_b
		var source_ids: Array[String] = random_source.instance_ids()
		if source_ids.is_empty():
			random_source = random_b if random_source == random_a else random_a
			source_ids = random_source.instance_ids()
		var source_id: String = source_ids[random.randi_range(0, source_ids.size() - 1)]
		var position := Vector2i(random.randi_range(-1, 8), random.randi_range(-1, 6))
		var request: Dictionary
		match operation % 3:
			0:
				request = request_script.make_move(random_source, random_target, source_id, position)
			1:
				var source_count: int = random_source.get_item(source_id).stack_count
				var new_id := "split-%d" % split_index
				split_index += 1
				if operation % 17 == 0:
					new_id = source_id
				request = request_script.make_split(
					random_source,
					random_target,
					source_id,
					new_id,
					random.randi_range(0, source_count),
					position
				)
			_:
				var target_ids: Array[String] = random_target.instance_ids()
				var target_id := source_id if target_ids.is_empty() else target_ids[random.randi_range(0, target_ids.size() - 1)]
				var merge_count: int = random_source.get_item(source_id).stack_count
				request = request_script.make_merge(
					random_source,
					random_target,
					source_id,
					target_id,
					random.randi_range(0, merge_count)
				)
		var before_a: String = random_a.state_digest()
		var before_b: String = random_b.state_digest()
		var random_result: Dictionary = transaction_script.execute(request)
		if not random_result.accepted:
			context.assert_equal(random_a.state_digest(), before_a, "rejected random transaction %d preserves inventory A" % operation)
			context.assert_equal(random_b.state_digest(), before_b, "rejected random transaction %d preserves inventory B" % operation)
		context.assert_equal(
			random_a.total_unit_count() + random_b.total_unit_count(),
			initial_units,
			"random transaction %d conserves item units" % operation
		)
		context.assert_approx(
			random_a.total_weight() + random_b.total_weight(),
			initial_weight,
			"random transaction %d conserves total weight" % operation
		)
		context.assert_true(_cross_ids_unique(random_a, random_b), "random transaction %d preserves global instance ids" % operation)
		context.assert_true(random_a.validate_invariants().is_empty(), "random transaction %d preserves inventory A layout" % operation)
		context.assert_true(random_b.validate_invariants().is_empty(), "random transaction %d preserves inventory B layout" % operation)
	context.complete_suite()


func _inventory(script: GDScript, size: Vector2i):
	var inventory = script.new()
	inventory.configure(size, DEFINITIONS, 20.0, 30.0)
	return inventory


func _item(script: GDScript, id: String, definition_id: StringName, count: int):
	var item = script.new()
	item.configure(id, definition_id, count)
	return item


func _cross_ids_unique(a: RefCounted, b: RefCounted) -> bool:
	var seen: Dictionary = {}
	for instance_id: String in a.instance_ids() + b.instance_ids():
		if seen.has(instance_id):
			return false
		seen[instance_id] = true
	return true
