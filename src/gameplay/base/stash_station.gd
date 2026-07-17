class_name StashStation
extends Node3D


static func validate_launch(loadout_items: Array, total_weight: float, hard_limit := 30.0) -> Dictionary:
	if total_weight > hard_limit + 0.0001:
		return {"accepted": false, "reason": &"overweight"}
	var has_weapon := false
	var has_ammo := false
	for item: Dictionary in loadout_items:
		var definition_id := String(item.get("definition_id", ""))
		has_weapon = has_weapon or definition_id.begins_with("weapon_")
		has_ammo = has_ammo or definition_id.begins_with("ammo_")
	if not has_weapon:
		return {"accepted": false, "reason": &"missing_weapon"}
	if not has_ammo:
		return {"accepted": false, "reason": &"missing_ammo"}
	return {"accepted": true, "reason": &"ok"}
