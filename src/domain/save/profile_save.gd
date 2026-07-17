class_name ProfileSave
extends RefCounted

const CURRENT_SCHEMA_VERSION := 2


static func create_default(profile_id: String) -> Dictionary:
	return {
		"schema_version": CURRENT_SCHEMA_VERSION,
		"profile_id": profile_id,
		"last_settlement_id": "",
		"applied_settlement_ids": [],
		"stash_items": [],
		"loadout_items": [],
		"tasks": {"tutorial": 0},
		"facility_levels": {"stash": 1, "workbench": 1, "supply": 1},
		"supply_claim_active": false,
	}


static func validate(data: Dictionary) -> Array[String]:
	var errors: Array[String] = []
	if int(data.get("schema_version", -1)) != CURRENT_SCHEMA_VERSION:
		errors.append("profile schema is not current")
	if String(data.get("profile_id", "")).is_empty():
		errors.append("profile id is empty")
	for array_key: String in ["applied_settlement_ids", "stash_items", "loadout_items"]:
		if not data.get(array_key, null) is Array:
			errors.append("profile field is not an array: %s" % array_key)
	for dictionary_key: String in ["tasks", "facility_levels"]:
		if not data.get(dictionary_key, null) is Dictionary:
			errors.append("profile field is not a dictionary: %s" % dictionary_key)
	if not errors.is_empty():
		return errors
	var seen: Dictionary = {}
	for collection_name: String in ["stash_items", "loadout_items"]:
		for item: Variant in data[collection_name]:
			if not item is Dictionary:
				errors.append("profile item is not a dictionary")
				continue
			var instance_id := String(item.get("instance_id", ""))
			if instance_id.is_empty():
				errors.append("profile item instance id is empty")
			elif seen.has(instance_id):
				errors.append("duplicate profile item instance id: %s" % instance_id)
			seen[instance_id] = true
			if String(item.get("definition_id", "")).is_empty():
				errors.append("profile item definition id is empty: %s" % instance_id)
			if int(item.get("stack_count", 0)) <= 0:
				errors.append("profile item stack is invalid: %s" % instance_id)
	return errors
