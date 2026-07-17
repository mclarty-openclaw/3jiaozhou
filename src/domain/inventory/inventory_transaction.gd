class_name InventoryTransaction
extends RefCounted

const RequestScript = preload("res://src/domain/inventory/inventory_request.gd")


static func execute(request: Dictionary) -> Dictionary:
	if request.is_empty() or request.get("source") == null or request.get("target") == null:
		return _rejected(&"invalid_request")
	var duplicate_id := _find_duplicate_id(request.source, request.target)
	if not duplicate_id.is_empty():
		return _rejected(&"duplicate_instance_id")
	match request.operation:
		RequestScript.MOVE:
			return _move(request)
		RequestScript.SPLIT:
			return _split(request)
		RequestScript.MERGE:
			return _merge(request)
		_:
			return _rejected(&"unknown_operation")


static func _move(request: Dictionary) -> Dictionary:
	if not request.source.has_instance(request.instance_id):
		return _rejected(&"missing_instance")
	if request.source == request.target:
		return request.source.relocate(request.instance_id, request.target_position)
	var item: RefCounted = request.source.get_item(request.instance_id)
	var validation: Dictionary = request.target.can_place(item, request.target_position)
	if not validation.accepted:
		return validation
	var source_position: Vector2i = request.source.get_position(request.instance_id)
	request.source.remove_item(request.instance_id)
	var result: Dictionary = request.target.add_item(item, request.target_position)
	if not result.accepted:
		request.source.add_item(item, source_position)
	return result


static func _split(request: Dictionary) -> Dictionary:
	if not request.source.has_instance(request.instance_id):
		return _rejected(&"missing_instance")
	if request.new_instance_id.is_empty():
		return _rejected(&"invalid_instance")
	if request.source.has_instance(request.new_instance_id) or request.target.has_instance(request.new_instance_id):
		return _rejected(&"duplicate_instance_id")
	var source_item: RefCounted = request.source.get_item(request.instance_id)
	if request.quantity <= 0 or request.quantity >= source_item.stack_count:
		return _rejected(&"invalid_quantity")
	var split_item: RefCounted = source_item.split_copy(request.new_instance_id, request.quantity)
	var weight_credit: float = request.source.item_weight(split_item) if request.source == request.target else 0.0
	var validation: Dictionary = request.target.can_place(
		split_item,
		request.target_position,
		"",
		weight_credit
	)
	if not validation.accepted:
		return validation
	source_item.stack_count -= request.quantity
	var result: Dictionary = request.target.add_item(split_item, request.target_position)
	if not result.accepted:
		source_item.stack_count += request.quantity
	return result


static func _merge(request: Dictionary) -> Dictionary:
	if not request.source.has_instance(request.instance_id):
		return _rejected(&"missing_instance")
	if not request.target.has_instance(request.target_instance_id):
		return _rejected(&"missing_target_instance")
	if request.source == request.target and request.instance_id == request.target_instance_id:
		return _rejected(&"same_instance")
	var source_item: RefCounted = request.source.get_item(request.instance_id)
	var target_item: RefCounted = request.target.get_item(request.target_instance_id)
	if source_item.definition_id != target_item.definition_id:
		return _rejected(&"incompatible_stack")
	var definition: Dictionary = request.target.get_definition(target_item.definition_id)
	var stack_limit := maxi(1, int(definition.get("stack_limit", 1)))
	if request.quantity <= 0 or request.quantity > source_item.stack_count:
		return _rejected(&"invalid_quantity")
	if target_item.stack_count + request.quantity > stack_limit:
		return _rejected(&"stack_limit")
	if request.source != request.target:
		var weight_result: Dictionary = request.target.can_accept_units(target_item.definition_id, request.quantity)
		if not weight_result.accepted:
			return weight_result
	target_item.stack_count += request.quantity
	source_item.stack_count -= request.quantity
	if source_item.stack_count == 0:
		request.source.remove_item(request.instance_id)
	return {
		"accepted": true,
		"reason": &"ok",
		"over_soft_limit": request.target.total_weight() > request.target.soft_weight_limit + 0.0001,
	}


static func _find_duplicate_id(source: RefCounted, target: RefCounted) -> String:
	if source == target:
		return ""
	for instance_id: String in source.instance_ids():
		if target.has_instance(instance_id):
			return instance_id
	return ""


static func _rejected(reason: StringName) -> Dictionary:
	return {"accepted": false, "reason": reason, "over_soft_limit": false}
