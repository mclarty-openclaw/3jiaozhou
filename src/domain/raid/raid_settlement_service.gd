class_name RaidSettlementService
extends RefCounted


static func apply(profile: Dictionary, result: RefCounted) -> Dictionary:
	if result == null or result.settlement_id.is_empty():
		return _rejected(&"invalid_result")
	var applied_ids: Array = profile.get("applied_settlement_ids", [])
	if applied_ids.has(result.settlement_id):
		var replay_retained := _retained_count(result)
		return {
			"accepted": true,
			"applied": false,
			"reason": &"already_applied",
			"retained": replay_retained,
			"destroyed": result.carried_items.size() - replay_retained,
		}
	if result.outcome not in [&"SUCCESS", &"DEAD", &"ABANDONED", &"TIMED_OUT"]:
		return _rejected(&"invalid_outcome")
	var retained: Array = []
	for item: Dictionary in result.carried_items:
		if result.outcome == &"SUCCESS" or result.secure_instance_ids.has(String(item.get("instance_id", ""))):
			retained.append(item.duplicate(true))
	var seen: Dictionary = {}
	for item: Dictionary in profile.get("stash_items", []):
		seen[String(item.get("instance_id", ""))] = true
	for item: Dictionary in retained:
		var instance_id := String(item.get("instance_id", ""))
		if instance_id.is_empty() or seen.has(instance_id):
			return _rejected(&"duplicate_instance_id")
		seen[instance_id] = true
	var stash: Array = profile.get("stash_items", [])
	stash.append_array(retained)
	applied_ids.append(result.settlement_id)
	profile["stash_items"] = stash
	profile["applied_settlement_ids"] = applied_ids
	return {
		"accepted": true,
		"applied": true,
		"reason": &"ok",
		"retained": retained.size(),
		"destroyed": result.carried_items.size() - retained.size(),
	}


static func _rejected(reason: StringName) -> Dictionary:
	return {"accepted": false, "applied": false, "reason": reason, "retained": 0, "destroyed": 0}


static func _retained_count(result: RefCounted) -> int:
	var retained := 0
	for item: Dictionary in result.carried_items:
		if result.outcome == &"SUCCESS" or result.secure_instance_ids.has(String(item.get("instance_id", ""))):
			retained += 1
	return retained
