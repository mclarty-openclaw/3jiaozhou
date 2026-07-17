class_name SaveRepository
extends RefCounted

const ProfileScript = preload("res://src/domain/save/profile_save.gd")
const MigratorScript = preload("res://src/domain/save/save_migrator.gd")
const SnapshotScript = preload("res://src/domain/save/raid_snapshot.gd")

var root_path := "user://"
var profile_path := ""
var backup_path := ""
var tmp_path := ""
var snapshot_path := ""
var snapshot_tmp_path := ""
var settings_path := ""


func configure(new_root_path := "user://") -> void:
	root_path = new_root_path if new_root_path == "user://" else new_root_path.trim_suffix("/")
	profile_path = root_path.path_join("profile.json")
	backup_path = root_path.path_join("profile.backup.json")
	tmp_path = root_path.path_join("profile.tmp.json")
	snapshot_path = root_path.path_join("raid_snapshot.json")
	snapshot_tmp_path = root_path.path_join("raid_snapshot.tmp.json")
	settings_path = root_path.path_join("settings.cfg")
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(root_path))


func save_profile(profile: Dictionary) -> Dictionary:
	var errors := ProfileScript.validate(profile)
	if not errors.is_empty():
		return {"accepted": false, "reason": &"invalid_profile", "errors": errors}
	var tmp_result := _write_validated_json(tmp_path, profile, Callable(ProfileScript, "validate"))
	if not tmp_result.accepted:
		return tmp_result
	if FileAccess.file_exists(profile_path):
		var existing := _load_profile_path(profile_path)
		if existing.accepted and not _copy_file(profile_path, backup_path):
			return {"accepted": false, "reason": &"backup_write_failed", "errors": []}
	var replace_error := _replace_file(tmp_path, profile_path)
	if replace_error != OK:
		return {"accepted": false, "reason": &"replace_failed", "error_code": replace_error, "errors": []}
	return {"accepted": true, "reason": &"ok", "errors": []}


func load_profile() -> Dictionary:
	var main := _load_profile_path(profile_path)
	if main.accepted:
		main["recovered_from_backup"] = false
		return main
	if main.reason == &"future_version":
		main["recovered_from_backup"] = false
		return main
	var backup := _load_profile_path(backup_path)
	if backup.accepted:
		backup["recovered_from_backup"] = true
		backup["warning"] = "主存档损坏，已从备份恢复"
		return backup
	return {
		"accepted": false,
		"reason": main.reason,
		"data": {},
		"recovered_from_backup": false,
		"warning": "",
	}


func save_settings(settings: Dictionary) -> Dictionary:
	var config := ConfigFile.new()
	for key: String in settings:
		var section := "audio" if key in ["master_volume", "music_volume", "sfx_volume"] else "gameplay"
		config.set_value(section, key, settings[key])
	var error := config.save(settings_path)
	return {"accepted": error == OK, "reason": &"ok" if error == OK else &"write_failed"}


func load_settings() -> Dictionary:
	var config := ConfigFile.new()
	var error := config.load(settings_path)
	if error != OK:
		return {"accepted": false, "reason": &"missing", "data": {}}
	var data: Dictionary = {}
	for section: String in config.get_sections():
		for key: String in config.get_section_keys(section):
			data[key] = config.get_value(section, key)
	return {"accepted": true, "reason": &"ok", "data": data}


func save_raid_snapshot(snapshot: Dictionary) -> Dictionary:
	var errors := SnapshotScript.validate(snapshot)
	if not errors.is_empty():
		return {"accepted": false, "reason": &"invalid_snapshot", "errors": errors}
	var tmp_result := _write_validated_json(snapshot_tmp_path, snapshot, Callable(SnapshotScript, "validate"))
	if not tmp_result.accepted:
		return tmp_result
	var replace_error := _replace_file(snapshot_tmp_path, snapshot_path)
	if replace_error != OK:
		return {"accepted": false, "reason": &"replace_failed", "error_code": replace_error, "errors": []}
	return {"accepted": true, "reason": &"ok", "errors": []}


func load_raid_snapshot() -> Dictionary:
	if not FileAccess.file_exists(snapshot_path):
		return {"accepted": false, "reason": &"missing", "data": {}}
	var parsed: Variant = _read_json(snapshot_path)
	if not parsed is Dictionary:
		return {"accepted": false, "reason": &"corrupt", "data": {}}
	var errors := SnapshotScript.validate(parsed)
	if not errors.is_empty():
		return {"accepted": false, "reason": &"invalid_snapshot", "data": {}, "errors": errors}
	return {"accepted": true, "reason": &"ok", "data": parsed}


func delete_raid_snapshot() -> bool:
	if not FileAccess.file_exists(snapshot_path):
		return true
	return DirAccess.remove_absolute(ProjectSettings.globalize_path(snapshot_path)) == OK


func write_profile_tmp_for_test(profile: Dictionary) -> Dictionary:
	return _write_validated_json(tmp_path, profile, Callable(ProfileScript, "validate"))


func write_snapshot_tmp_for_test(snapshot: Dictionary) -> Dictionary:
	return _write_validated_json(snapshot_tmp_path, snapshot, Callable(SnapshotScript, "validate"))


func corrupt_main_for_test(contents: String) -> bool:
	return replace_main_for_test(contents)


func replace_main_for_test(contents: String) -> bool:
	var file := FileAccess.open(profile_path, FileAccess.WRITE)
	if file == null:
		return false
	file.store_string(contents)
	file.flush()
	return true


func cleanup_for_test() -> void:
	for path: String in [profile_path, backup_path, tmp_path, snapshot_path, snapshot_tmp_path, settings_path]:
		if FileAccess.file_exists(path):
			DirAccess.remove_absolute(ProjectSettings.globalize_path(path))
	DirAccess.remove_absolute(ProjectSettings.globalize_path(root_path))


func _load_profile_path(path: String) -> Dictionary:
	if not FileAccess.file_exists(path):
		return {"accepted": false, "reason": &"missing", "data": {}}
	var parsed: Variant = _read_json(path)
	if not parsed is Dictionary:
		return {"accepted": false, "reason": &"corrupt", "data": {}}
	return MigratorScript.migrate(parsed)


func _write_validated_json(path: String, data: Dictionary, validator: Callable) -> Dictionary:
	var file := FileAccess.open(path, FileAccess.WRITE)
	if file == null:
		return {"accepted": false, "reason": &"write_failed", "errors": []}
	file.store_string(JSON.stringify(data, "  "))
	file.flush()
	file = null
	var parsed: Variant = _read_json(path)
	if not parsed is Dictionary:
		return {"accepted": false, "reason": &"validation_read_failed", "errors": []}
	var errors: Array = validator.call(parsed)
	if not errors.is_empty():
		return {"accepted": false, "reason": &"validation_failed", "errors": errors}
	return {"accepted": true, "reason": &"ok", "errors": []}


func _read_json(path: String) -> Variant:
	var file := FileAccess.open(path, FileAccess.READ)
	if file == null:
		return null
	var json := JSON.new()
	if json.parse(file.get_as_text()) != OK:
		return null
	return json.data


func _copy_file(source: String, target: String) -> bool:
	var bytes := FileAccess.get_file_as_bytes(source)
	var target_file := FileAccess.open(target, FileAccess.WRITE)
	if target_file == null:
		return false
	target_file.store_buffer(bytes)
	target_file.flush()
	return true


func _replace_file(source: String, target: String) -> Error:
	var absolute_source := ProjectSettings.globalize_path(source)
	var absolute_target := ProjectSettings.globalize_path(target)
	return DirAccess.rename_absolute(absolute_source, absolute_target)
