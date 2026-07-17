extends RefCounted


func run(context) -> void:
	var repository_script := load("res://src/platform/save_repository.gd")
	var profile_script := load("res://src/domain/save/profile_save.gd")
	context.assert_true(repository_script != null, "save repository must load")
	context.assert_true(profile_script != null, "profile save model must load for repository test")
	if repository_script == null or profile_script == null:
		context.complete_suite()
		return
	var root := "user://save-test-%d" % Time.get_ticks_usec()
	var repository = repository_script.new()
	repository.configure(root)
	var default_repository = repository_script.new()
	default_repository.configure("user://")
	context.assert_equal(default_repository.profile_path, "user://profile.json", "Godot user virtual path keeps its double slash")
	var profile: Dictionary = profile_script.create_default("profile-atomic")
	profile.stash_items = [{"instance_id": "stash-v1", "definition_id": &"mat_scrap", "stack_count": 1}]
	context.assert_true(repository.save_profile(profile).accepted, "first profile save succeeds")
	var loaded_v1: Dictionary = repository.load_profile()
	context.assert_true(loaded_v1.accepted, "saved profile loads")
	context.assert_equal(loaded_v1.data.stash_items[0].instance_id, "stash-v1", "loaded profile preserves data")

	var profile_v2: Dictionary = profile.duplicate(true)
	profile_v2.stash_items = [{"instance_id": "stash-v2", "definition_id": &"mat_wire", "stack_count": 2}]
	context.assert_true(repository.save_profile(profile_v2).accepted, "second profile save creates backup")
	var interrupted: Dictionary = profile_v2.duplicate(true)
	interrupted.stash_items = [{"instance_id": "tmp-only", "definition_id": &"mat_scrap", "stack_count": 99}]
	context.assert_true(repository.write_profile_tmp_for_test(interrupted).accepted, "interrupted write leaves a validated tmp file")
	context.assert_equal(repository.load_profile().data.stash_items[0].instance_id, "stash-v2", "orphan tmp never replaces valid main save")

	context.assert_true(repository.corrupt_main_for_test("{broken-json"), "test corrupts only main save")
	var recovered: Dictionary = repository.load_profile()
	context.assert_true(recovered.accepted, "corrupt main recovers valid backup")
	context.assert_true(recovered.recovered_from_backup, "backup recovery is reported explicitly")
	context.assert_equal(recovered.data.stash_items[0].instance_id, "stash-v1", "backup preserves the prior valid generation")

	var future: Dictionary = profile_script.create_default("future-profile")
	future.schema_version = profile_script.CURRENT_SCHEMA_VERSION + 1
	context.assert_true(repository.replace_main_for_test(JSON.stringify(future)), "future-version fixture written")
	var future_load: Dictionary = repository.load_profile()
	context.assert_false(future_load.accepted, "future version is rejected instead of silently loading backup")
	context.assert_equal(future_load.reason, &"future_version", "repository preserves future-version reason")

	var settings := {"master_volume": 0.7, "music_volume": 0.4, "mouse_sensitivity": 1.2, "fullscreen": false}
	context.assert_true(repository.save_settings(settings).accepted, "settings ConfigFile saves")
	context.assert_equal(repository.load_settings().data.master_volume, 0.7, "settings ConfigFile round-trips")

	var snapshot := {"schema_version": 1, "raid_id": "raid-atomic", "profile_id": "profile-atomic", "raid_seed": 12, "elapsed": 3.5, "carried_items": [], "secure_instance_ids": []}
	context.assert_true(repository.save_raid_snapshot(snapshot).accepted, "raid snapshot saves")
	context.assert_equal(repository.load_raid_snapshot().data.raid_id, "raid-atomic", "raid snapshot loads")
	var newer_snapshot: Dictionary = snapshot.duplicate(true)
	newer_snapshot.raid_id = "raid-tmp-only"
	context.assert_true(repository.write_snapshot_tmp_for_test(newer_snapshot).accepted, "interrupted raid checkpoint leaves validated tmp")
	context.assert_equal(repository.load_raid_snapshot().data.raid_id, "raid-atomic", "orphan raid tmp cannot truncate the last checkpoint")
	context.assert_true(repository.delete_raid_snapshot(), "resolved raid snapshot deletes")
	context.assert_false(repository.load_raid_snapshot().accepted, "deleted raid snapshot no longer resumes")

	var state_script := load("res://src/app/app_state_machine.gd")
	context.assert_true(state_script != null, "app state machine loads for raid recovery integration")
	if state_script != null:
		var session_profile: Dictionary = profile_script.create_default("profile-session")
		context.assert_true(repository.save_profile(session_profile).accepted, "session profile fixture saves")
		var session = state_script.new()
		session.configure_storage(repository, session_profile)
		context.assert_false(session.is_tutorial_complete(), "new profile starts with contextual tutorial")
		context.assert_true(session.complete_tutorial().accepted, "tutorial completion saves through the profile repository")
		context.assert_true(session.is_tutorial_complete(), "session exposes saved tutorial completion")
		context.assert_equal(repository.load_profile().data.tasks.tutorial, 1, "tutorial completion persists across sessions")
		var created: Dictionary = session.get_or_create_raid_snapshot(230331)
		context.assert_true(created.accepted, "new raid creates recoverable snapshot")
		var risk_item := {"instance_id": "resume-risk", "definition_id": &"valuable_watch", "stack_count": 1, "grid_position": [5, 3]}
		context.assert_true(session.update_raid_snapshot(230331, 18.0, [risk_item], []).accepted, "active raid checkpoint updates atomically")
		var resumed = state_script.new()
		resumed.configure_storage(repository, session_profile)
		context.assert_true(resumed.load_pending_raid().accepted, "new session detects unfinished raid")
		var saved_position: Array = resumed.current_raid_snapshot.carried_items[0].grid_position
		context.assert_equal(Vector2i(int(saved_position[0]), int(saved_position[1])), Vector2i(5, 3), "resume preserves backpack placement")
		var death_settlement: Dictionary = resumed.settle_raid(&"DEAD", [risk_item], [])
		context.assert_true(death_settlement.accepted, "resumed raid can settle death")
		context.assert_equal(death_settlement.destroyed, 1, "resumed death does not return risk loot")
		context.assert_false(repository.load_raid_snapshot().accepted, "settled raid removes pending snapshot")

		var crash_session = state_script.new()
		var crash_profile: Dictionary = profile_script.create_default("profile-crash-window")
		context.assert_true(repository.save_profile(crash_profile).accepted, "crash-window profile fixture saves")
		crash_session.configure_storage(repository, crash_profile)
		var crash_snapshot: Dictionary = crash_session.get_or_create_raid_snapshot(91)
		var crash_raid_id := String(crash_snapshot.data.raid_id)
		crash_profile.applied_settlement_ids = [crash_raid_id]
		crash_profile.last_settlement_id = crash_raid_id
		context.assert_true(repository.save_profile(crash_profile).accepted, "profile can commit before snapshot deletion")
		var crash_resume = state_script.new()
		crash_resume.configure_storage(repository, crash_profile)
		context.assert_true(crash_resume.load_pending_raid().accepted, "stale post-settlement snapshot is detected")
		var replayed: Dictionary = crash_resume.settle_raid(&"DEAD", [risk_item], [])
		context.assert_true(replayed.accepted, "already-applied settlement replay completes cleanup")
		context.assert_equal(replayed.destroyed, 1, "already-applied replay retains complete result fields")
		context.assert_false(repository.load_raid_snapshot().accepted, "already-applied replay removes stale snapshot")
		session.free()
		resumed.free()
		crash_session.free()
		crash_resume.free()
	repository.cleanup_for_test()
	context.complete_suite()
