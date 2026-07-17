class_name LootRollService
extends RefCounted


static func roll(raid_seed: int, spawn_id: String, table: Resource) -> Dictionary:
	if table == null or String(table.get("id")).is_empty():
		return _rejected(&"invalid_loot_table")
	var entries: Array = table.get("entries")
	if entries.is_empty():
		return _rejected(&"invalid_loot_table")
	var total_weight := 0.0
	for entry: Dictionary in entries:
		var weight := float(entry.get("weight", 0.0))
		if weight <= 0.0 or String(entry.get("item_id", &"")).is_empty():
			return _rejected(&"invalid_loot_table")
		total_weight += weight
	var minimum := maxi(0, int(table.get("min_rolls")))
	var maximum := int(table.get("max_rolls"))
	if maximum < minimum:
		return _rejected(&"invalid_loot_table")
	var rng := RandomNumberGenerator.new()
	rng.seed = _derived_seed(raid_seed, spawn_id, String(table.get("id")))
	var roll_count := rng.randi_range(minimum, maximum)
	var items: Array[Dictionary] = []
	for roll_index: int in range(roll_count):
		var selected := _select_entry(entries, total_weight, rng.randf() * total_weight)
		var min_count := maxi(1, int(selected.get("min_count", 1)))
		var max_count := maxi(min_count, int(selected.get("max_count", min_count)))
		items.append({
			"instance_id": "raid-%d-%s-%s-%d" % [raid_seed, spawn_id, table.id, roll_index],
			"definition_id": StringName(selected.item_id),
			"stack_count": rng.randi_range(min_count, max_count),
			"runtime_data": {},
		})
	return {"accepted": true, "reason": &"ok", "items": items}


static func _select_entry(entries: Array, total_weight: float, value: float) -> Dictionary:
	var cursor := 0.0
	for entry: Dictionary in entries:
		cursor += float(entry.weight)
		if value <= cursor:
			return entry
	return entries.back()


static func _derived_seed(raid_seed: int, spawn_id: String, table_id: String) -> int:
	return raid_seed ^ (spawn_id.hash() << 1) ^ (table_id.hash() << 2)


static func _rejected(reason: StringName) -> Dictionary:
	return {"accepted": false, "reason": reason, "items": []}
