class_name ItemInstance
extends RefCounted

var instance_id := ""
var definition_id: StringName = &""
var stack_count := 1
var runtime_data: Dictionary = {}


func configure(
	new_instance_id: String,
	new_definition_id: StringName,
	new_stack_count := 1,
	new_runtime_data: Dictionary = {}
) -> void:
	instance_id = new_instance_id
	definition_id = new_definition_id
	stack_count = maxi(1, new_stack_count)
	runtime_data = new_runtime_data.duplicate(true)


func split_copy(new_instance_id: String, quantity: int):
	var copy = get_script().new()
	copy.configure(new_instance_id, definition_id, quantity, runtime_data)
	return copy
