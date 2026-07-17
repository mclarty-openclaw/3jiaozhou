class_name InventoryRequest
extends RefCounted

const MOVE := &"move"
const SPLIT := &"split"
const MERGE := &"merge"

static func make_move(
	request_source: RefCounted,
	request_target: RefCounted,
	request_instance_id: String,
	position: Vector2i
) -> Dictionary:
	return {
		"operation": MOVE,
		"source": request_source,
		"target": request_target,
		"instance_id": request_instance_id,
		"target_position": position,
	}


static func make_split(
	request_source: RefCounted,
	request_target: RefCounted,
	request_instance_id: String,
	request_new_instance_id: String,
	request_quantity: int,
	position: Vector2i
) -> Dictionary:
	return {
		"operation": SPLIT,
		"source": request_source,
		"target": request_target,
		"instance_id": request_instance_id,
		"new_instance_id": request_new_instance_id,
		"quantity": request_quantity,
		"target_position": position,
	}


static func make_merge(
	request_source: RefCounted,
	request_target: RefCounted,
	request_instance_id: String,
	request_target_instance_id: String,
	request_quantity: int
) -> Dictionary:
	return {
		"operation": MERGE,
		"source": request_source,
		"target": request_target,
		"instance_id": request_instance_id,
		"target_instance_id": request_target_instance_id,
		"quantity": request_quantity,
	}
