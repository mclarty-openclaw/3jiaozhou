class_name SaveMigrator
extends RefCounted

const ProfileScript = preload("res://src/domain/save/profile_save.gd")


static func migrate(source: Dictionary) -> Dictionary:
	var data: Dictionary = source.duplicate(true)
	var version := int(data.get("schema_version", -1))
	if version > ProfileScript.CURRENT_SCHEMA_VERSION:
		return _rejected(&"future_version")
	if version < 1:
		return _rejected(&"invalid_version")
	var migrated := false
	while version < ProfileScript.CURRENT_SCHEMA_VERSION:
		match version:
			1:
				data["applied_settlement_ids"] = data.get("applied_settlement_ids", [])
				data["supply_claim_active"] = data.get("supply_claim_active", false)
				version = 2
				data["schema_version"] = version
				migrated = true
			_:
				return _rejected(&"missing_migration")
	var errors := ProfileScript.validate(data)
	if not errors.is_empty():
		return {"accepted": false, "reason": &"invalid_profile", "errors": errors, "data": {}}
	return {"accepted": true, "reason": &"ok", "migrated": migrated, "errors": [], "data": data}


static func _rejected(reason: StringName) -> Dictionary:
	return {"accepted": false, "reason": reason, "migrated": false, "errors": [], "data": {}}
