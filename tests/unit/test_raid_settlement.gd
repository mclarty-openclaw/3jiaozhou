extends RefCounted


func run(context) -> void:
	var result_script := load("res://src/domain/raid/raid_result.gd")
	var settlement_script := load("res://src/domain/raid/raid_settlement_service.gd")
	context.assert_true(result_script != null, "raid result script must load")
	context.assert_true(settlement_script != null, "raid settlement service must load")
	if result_script == null or settlement_script == null:
		context.complete_suite()
		return

	var profile := {"stash_items": [], "applied_settlement_ids": []}
	var death = result_script.new()
	death.configure(
		"settlement-death-1",
		&"DEAD",
		[_item("risk-a"), _item("secure-a")],
		["secure-a"]
	)
	var applied: Dictionary = settlement_script.apply(profile, death)
	context.assert_true(applied.accepted and applied.applied, "first settlement applies")
	context.assert_equal(profile.stash_items.size(), 1, "death retains only secure container items")
	context.assert_equal(profile.stash_items[0].instance_id, "secure-a", "secure instance survives death")
	var replay: Dictionary = settlement_script.apply(profile, death)
	context.assert_true(replay.accepted, "settlement replay is safe")
	context.assert_false(replay.applied, "same settlement id is idempotent")
	context.assert_equal(replay.retained, 1, "idempotent replay preserves retained count for result UI")
	context.assert_equal(replay.destroyed, 1, "idempotent replay preserves destroyed count for result UI")
	context.assert_equal(profile.stash_items.size(), 1, "replay cannot duplicate retained items")

	var success = result_script.new()
	success.configure("settlement-success-1", &"SUCCESS", [_item("loot-a"), _item("loot-b")], [])
	context.assert_true(settlement_script.apply(profile, success).applied, "successful extraction settles all carried items")
	context.assert_equal(profile.stash_items.size(), 3, "success retains all carried instances")

	var simulation_profile := {"stash_items": [], "applied_settlement_ids": []}
	for raid_index: int in range(20):
		var simulated = result_script.new()
		var carried: Array[Dictionary] = []
		for item_index: int in range(3):
			carried.append(_item("raid-%d-item-%d" % [raid_index, item_index]))
		simulated.configure("simulation-%d" % raid_index, &"SUCCESS", carried, [])
		context.assert_true(settlement_script.apply(simulation_profile, simulated).applied, "simulation raid %d settles" % raid_index)
	context.assert_equal(simulation_profile.stash_items.size(), 60, "20 simulated raids conserve all successful loot")
	context.assert_true(_ids_unique(simulation_profile.stash_items), "20 settlements preserve global instance id uniqueness")
	context.complete_suite()


func _item(instance_id: String) -> Dictionary:
	return {"instance_id": instance_id, "definition_id": &"mat_scrap", "stack_count": 1}


func _ids_unique(items: Array) -> bool:
	var seen: Dictionary = {}
	for item: Dictionary in items:
		if seen.has(item.instance_id):
			return false
		seen[item.instance_id] = true
	return true
