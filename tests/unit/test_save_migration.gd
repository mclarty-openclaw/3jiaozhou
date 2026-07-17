extends RefCounted


func run(context) -> void:
	var profile_script := load("res://src/domain/save/profile_save.gd")
	var migrator_script := load("res://src/domain/save/save_migrator.gd")
	var snapshot_script := load("res://src/domain/save/raid_snapshot.gd")
	var settlement_script := load("res://src/domain/raid/raid_settlement_service.gd")
	context.assert_true(profile_script != null, "profile save model must load")
	context.assert_true(migrator_script != null, "save migrator must load")
	context.assert_true(snapshot_script != null, "raid snapshot model must load")
	if profile_script == null or migrator_script == null or snapshot_script == null:
		context.complete_suite()
		return

	var previous := {
		"schema_version": 1,
		"profile_id": "profile-test",
		"last_settlement_id": "",
		"stash_items": [],
		"loadout_items": [],
		"tasks": {},
		"facility_levels": {"workbench": 1},
	}
	var migrated: Dictionary = migrator_script.migrate(previous)
	context.assert_true(migrated.accepted, "previous save version migrates forward")
	context.assert_equal(migrated.data.schema_version, profile_script.CURRENT_SCHEMA_VERSION, "migration reaches current schema")
	context.assert_true(migrated.data.has("applied_settlement_ids"), "migration adds settlement idempotency field")
	context.assert_false(previous.has("applied_settlement_ids"), "migration never mutates source evidence")
	context.assert_true(profile_script.validate(migrated.data).is_empty(), "migrated profile validates")

	var future: Dictionary = migrated.data.duplicate(true)
	future.schema_version = profile_script.CURRENT_SCHEMA_VERSION + 1
	var future_result: Dictionary = migrator_script.migrate(future)
	context.assert_false(future_result.accepted, "unknown future save version is rejected")
	context.assert_equal(future_result.reason, &"future_version", "future rejection has stable reason")

	var snapshot: Dictionary = snapshot_script.create(
		"raid-save-test",
		"profile-test",
		230331,
		42.0,
		[
			{"instance_id": "risk-a", "definition_id": &"valuable_watch", "stack_count": 1},
			{"instance_id": "secure-a", "definition_id": &"mat_scrap", "stack_count": 2},
		],
		["secure-a"]
	)
	context.assert_true(snapshot_script.validate(snapshot).is_empty(), "current raid snapshot validates")
	var abandoned_result: RefCounted = snapshot_script.to_abandoned_result(snapshot)
	var profile := {"stash_items": [], "applied_settlement_ids": []}
	var settlement: Dictionary = settlement_script.apply(profile, abandoned_result)
	context.assert_true(settlement.accepted, "abandoned recovered raid settles")
	context.assert_equal(settlement.retained, 1, "abandon keeps only secure-container item")
	context.assert_equal(settlement.destroyed, 1, "abandon destroys risk item instead of returning it free")
	context.complete_suite()
