class_name CraftingService
extends RefCounted


static func craft(
	profile: Dictionary,
	recipe: Dictionary,
	workbench_level: int,
	craft_id: String
) -> Dictionary:
	if not _valid_recipe(recipe) or craft_id.is_empty():
		return _rejected(&"invalid_recipe")
	if workbench_level < int(recipe.get("workbench_level", 1)):
		return _rejected(&"workbench_level")
	var current_items: Array = profile.get("stash_items", [])
	var available := _definition_counts(current_items)
	for input: Dictionary in recipe.get("inputs", []):
		var item_id: StringName = input.get("item_id", &"")
		var required := maxi(0, int(input.get("count", 0)))
		if required <= 0 or int(available.get(item_id, 0)) < required:
			return _rejected(&"missing_materials")
	var next_items: Array = current_items.duplicate(true)
	for input: Dictionary in recipe.get("inputs", []):
		_consume(next_items, input.item_id, int(input.count))
	var existing_ids: Dictionary = {}
	for item: Dictionary in next_items:
		existing_ids[String(item.get("instance_id", ""))] = true
	var outputs: Array = recipe.get("outputs", [])
	for output_index: int in range(outputs.size()):
		var output: Dictionary = outputs[output_index]
		var instance_id := "craft-%s-%d" % [craft_id, output_index]
		if existing_ids.has(instance_id):
			return _rejected(&"duplicate_instance_id")
		next_items.append({
			"instance_id": instance_id,
			"definition_id": StringName(output.get("item_id", &"")),
			"stack_count": maxi(1, int(output.get("count", 1))),
			"runtime_data": {},
		})
	profile["stash_items"] = next_items
	return {"accepted": true, "reason": &"ok", "outputs": outputs.size()}


static func _definition_counts(items: Array) -> Dictionary:
	var counts: Dictionary = {}
	for item: Dictionary in items:
		if _is_recovery_supply(item):
			continue
		var definition_id: StringName = item.get("definition_id", &"")
		counts[definition_id] = int(counts.get(definition_id, 0)) + int(item.get("stack_count", 0))
	return counts


static func _consume(items: Array, definition_id: StringName, quantity: int) -> void:
	var remaining := quantity
	for index: int in range(items.size() - 1, -1, -1):
		var item: Dictionary = items[index]
		if item.get("definition_id", &"") != definition_id or _is_recovery_supply(item):
			continue
		var consumed := mini(remaining, int(item.get("stack_count", 0)))
		item["stack_count"] = int(item.stack_count) - consumed
		remaining -= consumed
		if int(item.stack_count) <= 0:
			items.remove_at(index)
		if remaining <= 0:
			return


static func _valid_recipe(recipe: Dictionary) -> bool:
	if String(recipe.get("id", &"")).is_empty():
		return false
	var inputs: Array = recipe.get("inputs", [])
	var outputs: Array = recipe.get("outputs", [])
	if inputs.is_empty() or outputs.is_empty():
		return false
	for entry: Dictionary in inputs + outputs:
		var count := int(entry.get("count", 0))
		if String(entry.get("item_id", &"")).is_empty() or count <= 0 or count > 99:
			return false
	return true


static func _is_recovery_supply(item: Dictionary) -> bool:
	return (
		String(item.get("instance_id", "")).begins_with("supply-")
		or bool(item.get("runtime_data", {}).get("recovery_supply", false))
	)


static func _rejected(reason: StringName) -> Dictionary:
	return {"accepted": false, "reason": reason, "outputs": 0}
