class_name RaidResult
extends RefCounted

var settlement_id := ""
var outcome: StringName = &""
var carried_items: Array = []
var secure_instance_ids: Array[String] = []


func configure(
	new_settlement_id: String,
	new_outcome: StringName,
	new_carried_items: Array,
	new_secure_instance_ids: Array
) -> void:
	settlement_id = new_settlement_id
	outcome = new_outcome
	carried_items = new_carried_items.duplicate(true)
	secure_instance_ids.clear()
	for instance_id: Variant in new_secure_instance_ids:
		secure_instance_ids.append(String(instance_id))
