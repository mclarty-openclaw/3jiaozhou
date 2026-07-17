extends RefCounted


func run(context) -> void:
	var service := load("res://src/domain/inventory/crafting_service.gd")
	context.assert_true(service != null, "crafting service must load")
	if service == null:
		context.complete_suite()
		return
	var recipe := {
		"id": &"recipe_field_ammo",
		"workbench_level": 1,
		"inputs": [
			{"item_id": &"mat_scrap", "count": 3},
			{"item_id": &"mat_cloth", "count": 1},
		],
		"outputs": [{"item_id": &"ammo_light", "count": 12}],
	}
	var profile := {"stash_items": [_item("scrap-a", &"mat_scrap", 5), _item("cloth-a", &"mat_cloth", 2)]}
	var result: Dictionary = service.craft(profile, recipe, 1, "craft-001")
	context.assert_true(result.accepted, "valid recipe crafts")
	context.assert_equal(_count(profile.stash_items, &"mat_scrap"), 2, "craft atomically consumes scrap")
	context.assert_equal(_count(profile.stash_items, &"mat_cloth"), 1, "craft atomically consumes cloth")
	context.assert_equal(_count(profile.stash_items, &"ammo_light"), 12, "craft produces configured output")
	context.assert_true(_has_instance(profile.stash_items, "craft-craft-001-0"), "crafted output receives traceable unique id")

	var poor_profile := {"stash_items": [_item("scrap-poor", &"mat_scrap", 2)]}
	var poor_before := JSON.stringify(poor_profile)
	context.assert_false(service.craft(poor_profile, recipe, 1, "craft-002").accepted, "missing materials reject recipe")
	context.assert_equal(JSON.stringify(poor_profile), poor_before, "failed craft leaves stash unchanged")

	var low_bench := {"stash_items": [_item("scrap-b", &"mat_scrap", 5), _item("cloth-b", &"mat_cloth", 2)]}
	var low_before := JSON.stringify(low_bench)
	context.assert_false(service.craft(low_bench, recipe, 0, "craft-003").accepted, "insufficient workbench level rejects recipe")
	context.assert_equal(JSON.stringify(low_bench), low_before, "bench rejection is atomic")

	var exploit_profile := {"stash_items": []}
	var exploit := {"outputs": [{"item_id": &"weapon_rifle", "count": 999}]}
	context.assert_false(service.craft(exploit_profile, exploit, 99, "exploit").accepted, "zero-cost arbitrary output recipe is rejected")
	context.assert_true(exploit_profile.stash_items.is_empty(), "malicious recipe cannot mint stash items")
	var supplied_profile := {"stash_items": [
		{"instance_id": "supply-claim-weapon", "definition_id": &"weapon_pistol", "stack_count": 1, "runtime_data": {"recovery_supply": true}}
	]}
	var wash_recipe := {
		"id": &"wash_supply",
		"workbench_level": 1,
		"inputs": [{"item_id": &"weapon_pistol", "count": 1}],
		"outputs": [{"item_id": &"mat_scrap", "count": 1}],
	}
	context.assert_false(service.craft(supplied_profile, wash_recipe, 1, "wash").accepted, "recovery supply cannot be laundered through crafting")
	var workbench_script := load("res://src/gameplay/base/workbench_station.gd")
	var station = workbench_script.new()
	context.assert_false(station.craft(profile, &"unknown_recipe", "bad").accepted, "workbench rejects caller-defined recipe ids")
	station.free()
	context.complete_suite()


func _item(instance_id: String, definition_id: StringName, count: int) -> Dictionary:
	return {"instance_id": instance_id, "definition_id": definition_id, "stack_count": count, "runtime_data": {}}


func _count(items: Array, definition_id: StringName) -> int:
	var total := 0
	for item: Dictionary in items:
		if item.definition_id == definition_id:
			total += int(item.stack_count)
	return total


func _has_instance(items: Array, instance_id: String) -> bool:
	for item: Dictionary in items:
		if item.instance_id == instance_id:
			return true
	return false
