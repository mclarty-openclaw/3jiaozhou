extends SceneTree

const TestContextScript = preload("res://tests/support/test_context.gd")

const SUITES := [
	"res://tests/unit/test_smoke.gd",
	"res://tests/unit/test_content_registry.gd",
	"res://tests/unit/test_tutorial_flow.gd",
	"res://tests/unit/test_asset_resources.gd",
	"res://tests/unit/test_player_intent.gd",
	"res://tests/unit/test_isometric_camera.gd",
	"res://tests/unit/test_player_visual.gd",
	"res://tests/unit/test_weapon_runtime.gd",
	"res://tests/unit/test_damage_service.gd",
	"res://tests/unit/test_status_effects.gd",
	"res://tests/unit/test_grid_inventory.gd",
	"res://tests/unit/test_inventory_transaction.gd",
	"res://tests/unit/test_loot_roll_service.gd",
	"res://tests/unit/test_enemy_state_machine.gd",
	"res://tests/unit/test_raid_state.gd",
	"res://tests/unit/test_raid_settlement.gd",
	"res://tests/unit/test_crafting_service.gd",
	"res://tests/unit/test_supply_claim.gd",
	"res://tests/unit/test_save_migration.gd",
	"res://tests/integration/test_fire_flow.gd",
	"res://tests/integration/test_combat_readability.gd",
	"res://tests/integration/test_searchable_container.gd",
	"res://tests/integration/test_clinic_interior.gd",
	"res://tests/integration/test_enemy_perception.gd",
	"res://tests/integration/test_extraction_zone.gd",
	"res://tests/integration/test_scrapyard_paths.gd",
	"res://tests/integration/test_inventory_presenter.gd",
	"res://tests/integration/test_atomic_save.gd",
	"res://tests/integration/test_first_sortie.gd",
]




func _init() -> void:
	var context = TestContextScript.new()
	if SUITES.is_empty():
		printerr("TEST ERROR: zero test suites discovered")
		quit(2)
		return

	for suite_path: String in SUITES:
		var suite_script := load(suite_path)
		if suite_script == null:
			context.failures.append("cannot load suite: %s" % suite_path)
			continue
		if not suite_script.can_instantiate():
			context.failures.append("suite cannot instantiate: %s" % suite_path)
			continue
		var suite = suite_script.new()
		if not suite.has_method("run"):
			context.failures.append("suite has no run(context): %s" % suite_path)
			continue
		context.begin_suite()
		suite.run(context)
		if not context.current_suite_completed:
			context.failures.append("suite did not complete: %s" % suite_path)

	if context.failures.is_empty() and context.assertions > 0:
		print("PASS: %d assertions across %d suites" % [context.assertions, SUITES.size()])
		quit(0)
		return

	for failure: String in context.failures:
		printerr("FAIL: %s" % failure)
	printerr("FAILED: %d failures, %d assertions" % [context.failures.size(), context.assertions])
	quit(1)
