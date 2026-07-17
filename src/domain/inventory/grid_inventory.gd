class_name GridInventory
extends RefCounted

var grid_size := Vector2i.ONE
var definitions: Dictionary = {}
var soft_weight_limit := 20.0
var hard_weight_limit := 30.0
var placements: Dictionary = {}


func configure(
	new_grid_size: Vector2i,
	new_definitions: Dictionary,
	new_soft_weight_limit := 20.0,
	new_hard_weight_limit := 30.0
) -> void:
	grid_size = Vector2i(maxi(1, new_grid_size.x), maxi(1, new_grid_size.y))
	definitions = new_definitions.duplicate(true)
	soft_weight_limit = maxf(0.0, new_soft_weight_limit)
	hard_weight_limit = maxf(soft_weight_limit, new_hard_weight_limit)
	placements.clear()


func add_item(item: RefCounted, position: Vector2i) -> Dictionary:
	var result := can_place(item, position)
	if not result.accepted:
		return result
	placements[item.instance_id] = {"item": item, "position": position}
	return result


func can_place(
	item: RefCounted,
	position: Vector2i,
	ignored_instance_id := "",
	weight_credit := 0.0
) -> Dictionary:
	if item == null or item.instance_id.is_empty():
		return _rejected(&"invalid_instance")
	var definition: Dictionary = definitions.get(item.definition_id, {})
	if definition.is_empty():
		return _rejected(&"unknown_definition")
	var footprint: Vector2i = definition.get("grid_size", Vector2i.ONE)
	var stack_limit := maxi(1, int(definition.get("stack_limit", 1)))
	if item.stack_count <= 0 or item.stack_count > stack_limit:
		return _rejected(&"invalid_stack_count")
	if placements.has(item.instance_id) and item.instance_id != ignored_instance_id:
		return _rejected(&"duplicate_instance_id")
	if position.x < 0 or position.y < 0:
		return _rejected(&"out_of_bounds")
	if position.x + footprint.x > grid_size.x or position.y + footprint.y > grid_size.y:
		return _rejected(&"out_of_bounds")
	for existing_id: String in placements:
		if existing_id == ignored_instance_id:
			continue
		var existing: Dictionary = placements[existing_id]
		var existing_item: RefCounted = existing.item
		var existing_definition: Dictionary = definitions.get(existing_item.definition_id, {})
		var existing_size: Vector2i = existing_definition.get("grid_size", Vector2i.ONE)
		if _rects_overlap(position, footprint, existing.position, existing_size):
			return _rejected(&"overlap")
	var prospective_weight := total_weight() + item_weight(item) - maxf(0.0, weight_credit)
	if not ignored_instance_id.is_empty() and placements.has(ignored_instance_id):
		prospective_weight -= item_weight(placements[ignored_instance_id].item)
	if prospective_weight > hard_weight_limit + 0.0001:
		return _rejected(&"hard_weight_limit")
	return {
		"accepted": true,
		"reason": &"ok",
		"over_soft_limit": prospective_weight > soft_weight_limit + 0.0001,
	}


func relocate(instance_id: String, position: Vector2i) -> Dictionary:
	if not placements.has(instance_id):
		return _rejected(&"missing_instance")
	var result := can_place(placements[instance_id].item, position, instance_id)
	if result.accepted:
		placements[instance_id].position = position
	return result


func remove_item(instance_id: String):
	if not placements.has(instance_id):
		return null
	var item = placements[instance_id].item
	placements.erase(instance_id)
	return item


func has_instance(instance_id: String) -> bool:
	return placements.has(instance_id)


func get_item(instance_id: String):
	if not placements.has(instance_id):
		return null
	return placements[instance_id].item


func get_position(instance_id: String) -> Vector2i:
	if not placements.has(instance_id):
		return Vector2i(-1, -1)
	return placements[instance_id].position


func get_definition(definition_id: StringName) -> Dictionary:
	return definitions.get(definition_id, {})


func item_weight(item: RefCounted) -> float:
	var definition: Dictionary = definitions.get(item.definition_id, {})
	return maxf(0.0, float(definition.get("unit_weight", 0.0))) * item.stack_count


func can_accept_units(definition_id: StringName, quantity: int) -> Dictionary:
	var definition: Dictionary = definitions.get(definition_id, {})
	if definition.is_empty():
		return _rejected(&"unknown_definition")
	var prospective_weight := total_weight() + maxf(0.0, float(definition.get("unit_weight", 0.0))) * quantity
	if prospective_weight > hard_weight_limit + 0.0001:
		return _rejected(&"hard_weight_limit")
	return {
		"accepted": true,
		"reason": &"ok",
		"over_soft_limit": prospective_weight > soft_weight_limit + 0.0001,
	}


func total_weight() -> float:
	var weight := 0.0
	for entry: Dictionary in placements.values():
		weight += item_weight(entry.item)
	return weight


func total_unit_count() -> int:
	var count := 0
	for entry: Dictionary in placements.values():
		count += entry.item.stack_count
	return count


func occupied_cell_count() -> int:
	var count := 0
	for entry: Dictionary in placements.values():
		var definition: Dictionary = definitions.get(entry.item.definition_id, {})
		var footprint: Vector2i = definition.get("grid_size", Vector2i.ONE)
		count += footprint.x * footprint.y
	return count


func instance_ids() -> Array[String]:
	var ids: Array[String] = []
	for instance_id: String in placements:
		ids.append(instance_id)
	return ids


func state_digest() -> String:
	var ids := instance_ids()
	ids.sort()
	var parts: Array[String] = []
	for instance_id: String in ids:
		var entry: Dictionary = placements[instance_id]
		parts.append("%s:%s:%d:%d,%d" % [
			instance_id,
			entry.item.definition_id,
			entry.item.stack_count,
			entry.position.x,
			entry.position.y,
		])
	return "|".join(parts)


func validate_invariants() -> Array[String]:
	var errors: Array[String] = []
	var ids := instance_ids()
	for index: int in range(ids.size()):
		var instance_id: String = ids[index]
		var entry: Dictionary = placements[instance_id]
		var item: RefCounted = entry.item
		if item.instance_id != instance_id:
			errors.append("instance id key mismatch: %s" % instance_id)
		var definition: Dictionary = definitions.get(item.definition_id, {})
		if definition.is_empty():
			errors.append("unknown definition: %s" % item.definition_id)
			continue
		var footprint: Vector2i = definition.get("grid_size", Vector2i.ZERO)
		var position: Vector2i = entry.position
		if (
			footprint.x <= 0
			or footprint.y <= 0
			or position.x < 0
			or position.y < 0
			or position.x + footprint.x > grid_size.x
			or position.y + footprint.y > grid_size.y
		):
			errors.append("out of bounds: %s" % instance_id)
		var stack_limit := maxi(1, int(definition.get("stack_limit", 1)))
		if item.stack_count <= 0 or item.stack_count > stack_limit:
			errors.append("invalid stack count: %s" % instance_id)
		for other_index: int in range(index + 1, ids.size()):
			var other_entry: Dictionary = placements[ids[other_index]]
			var other_definition: Dictionary = definitions.get(other_entry.item.definition_id, {})
			var other_size: Vector2i = other_definition.get("grid_size", Vector2i.ZERO)
			if _rects_overlap(position, footprint, other_entry.position, other_size):
				errors.append("overlap: %s/%s" % [instance_id, ids[other_index]])
	if total_weight() > hard_weight_limit + 0.0001:
		errors.append("hard weight limit exceeded")
	return errors


static func _rects_overlap(a_position: Vector2i, a_size: Vector2i, b_position: Vector2i, b_size: Vector2i) -> bool:
	return (
		a_position.x < b_position.x + b_size.x
		and a_position.x + a_size.x > b_position.x
		and a_position.y < b_position.y + b_size.y
		and a_position.y + a_size.y > b_position.y
	)


static func _rejected(reason: StringName) -> Dictionary:
	return {"accepted": false, "reason": reason, "over_soft_limit": false}
