class_name RaidSnapshot
extends RefCounted

const CURRENT_SCHEMA_VERSION := 1
const RaidResultScript = preload("res://src/domain/raid/raid_result.gd")


static func create(
	raid_id: String,
	profile_id: String,
	raid_seed: int,
	elapsed: float,
	carried_items: Array,
	secure_instance_ids: Array
) -> Dictionary:
	return {
		"schema_version": CURRENT_SCHEMA_VERSION,
		"raid_id": raid_id,
		"profile_id": profile_id,
		"raid_seed": raid_seed,
		"elapsed": maxf(0.0, elapsed),
		"carried_items": carried_items.duplicate(true),
		"secure_instance_ids": secure_instance_ids.duplicate(true),
	}


static func validate(data: Dictionary) -> Array[String]:
	var errors: Array[String] = []
	if int(data.get("schema_version", -1)) != CURRENT_SCHEMA_VERSION:
		errors.append("raid snapshot version is unsupported")
	if String(data.get("raid_id", "")).is_empty():
		errors.append("raid snapshot id is empty")
	if String(data.get("profile_id", "")).is_empty():
		errors.append("raid snapshot profile id is empty")
	if float(data.get("elapsed", -1.0)) < 0.0:
		errors.append("raid snapshot elapsed is negative")
	if not data.get("carried_items", null) is Array:
		errors.append("raid snapshot carried items are invalid")
	if not data.get("secure_instance_ids", null) is Array:
		errors.append("raid snapshot secure ids are invalid")
	return errors


static func to_abandoned_result(snapshot: Dictionary) -> RefCounted:
	var result = RaidResultScript.new()
	result.configure(
		String(snapshot.get("raid_id", "")),
		&"ABANDONED",
		snapshot.get("carried_items", []),
		snapshot.get("secure_instance_ids", [])
	)
	return result
