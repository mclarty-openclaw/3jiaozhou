class_name SupplyStation
extends Node3D


func claim(profile: Dictionary, claim_id: String) -> Dictionary:
	if profile.get("supply_claim_active", false) or _has_supplied_items(profile):
		return {"accepted": false, "reason": &"claim_active", "items": []}
	if claim_id.is_empty():
		return {"accepted": false, "reason": &"invalid_claim", "items": []}
	var supplied: Array[Dictionary] = [
		{"instance_id": "supply-%s-weapon" % claim_id, "definition_id": &"weapon_pistol", "stack_count": 1, "runtime_data": {"ammo": 12, "recovery_supply": true}},
		{"instance_id": "supply-%s-ammo" % claim_id, "definition_id": &"ammo_light", "stack_count": 24, "runtime_data": {"recovery_supply": true}},
		{"instance_id": "supply-%s-bandage" % claim_id, "definition_id": &"med_bandage", "stack_count": 1, "runtime_data": {"recovery_supply": true}},
	]
	var stash: Array = profile.get("stash_items", [])
	var seen: Dictionary = {}
	for item: Dictionary in stash:
		seen[String(item.get("instance_id", ""))] = true
	for item: Dictionary in supplied:
		if seen.has(item.instance_id):
			return {"accepted": false, "reason": &"duplicate_instance_id", "items": []}
	stash.append_array(supplied)
	profile["stash_items"] = stash
	profile["supply_claim_active"] = true
	return {"accepted": true, "reason": &"ok", "items": supplied.duplicate(true)}


func release_claim(profile: Dictionary) -> bool:
	if _has_supplied_items(profile):
		return false
	profile["supply_claim_active"] = false
	return true


func _has_supplied_items(profile: Dictionary) -> bool:
	for collection_name: String in ["stash_items", "loadout_items"]:
		for item: Dictionary in profile.get(collection_name, []):
			if String(item.get("instance_id", "")).begins_with("supply-"):
				return true
	return false
