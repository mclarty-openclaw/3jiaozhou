class_name AppStateMachine
extends Node

const SaveRepositoryScript = preload("res://src/platform/save_repository.gd")
const ProfileScript = preload("res://src/domain/save/profile_save.gd")
const SnapshotScript = preload("res://src/domain/save/raid_snapshot.gd")
const RaidResultScript = preload("res://src/domain/raid/raid_result.gd")
const SettlementScript = preload("res://src/domain/raid/raid_settlement_service.gd")

const SCENES := {
	&"BASE": "res://scenes/base/base.tscn",
	&"RAID": "res://scenes/maps/scrapyard/scrapyard.tscn",
}

@export var stage_path := NodePath("../Stage")
var current_state: StringName = &"RAID"
var transitioning := false
var repository: RefCounted
var profile: Dictionary = {}
var current_raid_snapshot: Dictionary = {}
var storage_error := ""
var storage_warning := ""


func _ready() -> void:
	add_to_group("app_state_machine")
	if repository == null:
		_initialize_storage()
	load_pending_raid()


func configure_storage(configured_repository: RefCounted, configured_profile: Dictionary) -> void:
	repository = configured_repository
	profile = configured_profile
	storage_error = ""
	storage_warning = ""


func is_tutorial_complete() -> bool:
	return int(profile.get("tasks", {}).get("tutorial", 0)) > 0


func complete_tutorial() -> Dictionary:
	if repository == null or profile.is_empty():
		return {"accepted": false, "reason": &"storage_unavailable"}
	if is_tutorial_complete():
		return {"accepted": true, "applied": false, "reason": &"already_complete"}
	var candidate: Dictionary = profile.duplicate(true)
	var tasks: Dictionary = candidate.get("tasks", {}).duplicate(true)
	tasks["tutorial"] = 1
	candidate["tasks"] = tasks
	var saved: Dictionary = repository.save_profile(candidate)
	if not saved.accepted:
		return {"accepted": false, "reason": &"profile_save_failed"}
	profile = candidate
	return {"accepted": true, "applied": true, "reason": &"ok"}


func load_pending_raid() -> Dictionary:
	if repository == null:
		return {"accepted": false, "reason": &"storage_unavailable", "data": {}}
	var loaded: Dictionary = repository.load_raid_snapshot()
	if loaded.accepted and loaded.data.get("profile_id", "") == profile.get("profile_id", ""):
		current_raid_snapshot = loaded.data.duplicate(true)
		return {"accepted": true, "reason": &"ok", "data": current_raid_snapshot.duplicate(true)}
	current_raid_snapshot = {}
	return {"accepted": false, "reason": loaded.reason, "data": {}}


func get_or_create_raid_snapshot(raid_seed: int) -> Dictionary:
	if not current_raid_snapshot.is_empty():
		return {"accepted": true, "reason": &"resumed", "data": current_raid_snapshot.duplicate(true)}
	if repository == null or profile.is_empty():
		return {"accepted": false, "reason": &"storage_unavailable", "data": {}}
	var raid_id := "raid-%s-%d" % [String(profile.profile_id), Time.get_ticks_usec()]
	current_raid_snapshot = SnapshotScript.create(raid_id, String(profile.profile_id), raid_seed, 0.0, [], [])
	var saved: Dictionary = repository.save_raid_snapshot(current_raid_snapshot)
	if not saved.accepted:
		current_raid_snapshot = {}
		return {"accepted": false, "reason": saved.reason, "data": {}}
	return {"accepted": true, "reason": &"created", "data": current_raid_snapshot.duplicate(true)}


func update_raid_snapshot(
	raid_seed: int,
	elapsed: float,
	carried_items: Array,
	secure_instance_ids: Array
) -> Dictionary:
	if current_raid_snapshot.is_empty():
		var created := get_or_create_raid_snapshot(raid_seed)
		if not created.accepted:
			return created
	current_raid_snapshot = SnapshotScript.create(
		String(current_raid_snapshot.raid_id),
		String(profile.profile_id),
		raid_seed,
		elapsed,
		carried_items,
		secure_instance_ids
	)
	return repository.save_raid_snapshot(current_raid_snapshot)


func settle_raid(outcome: StringName, carried_items: Array, secure_instance_ids: Array) -> Dictionary:
	if current_raid_snapshot.is_empty() or repository == null or profile.is_empty():
		return {"accepted": false, "reason": &"no_active_raid", "retained": 0, "destroyed": carried_items.size()}
	var result = RaidResultScript.new()
	result.configure(String(current_raid_snapshot.raid_id), outcome, carried_items, secure_instance_ids)
	var candidate_profile: Dictionary = profile.duplicate(true)
	var settlement: Dictionary = SettlementScript.apply(candidate_profile, result)
	if not settlement.accepted:
		return settlement
	candidate_profile["last_settlement_id"] = result.settlement_id
	var saved: Dictionary = repository.save_profile(candidate_profile)
	if not saved.accepted:
		return {"accepted": false, "reason": &"profile_save_failed", "retained": 0, "destroyed": carried_items.size()}
	profile = candidate_profile
	repository.delete_raid_snapshot()
	current_raid_snapshot = {}
	return settlement


func _initialize_storage() -> void:
	repository = SaveRepositoryScript.new()
	repository.configure("user://")
	var loaded: Dictionary = repository.load_profile()
	if loaded.accepted:
		profile = loaded.data
		storage_warning = String(loaded.get("warning", ""))
		return
	if loaded.reason == &"missing":
		profile = ProfileScript.create_default("local-%d" % Time.get_unix_time_from_system())
		var saved: Dictionary = repository.save_profile(profile)
		if not saved.accepted:
			storage_error = "无法创建本地存档：%s" % String(saved.reason)
		return
	storage_error = "本地存档无法读取：%s" % String(loaded.reason)


func request_transition(next_state: StringName) -> Dictionary:
	if transitioning:
		return {"accepted": false, "reason": &"transition_in_progress"}
	if not SCENES.has(next_state):
		return {"accepted": false, "reason": &"unknown_state"}
	var stage := get_node_or_null(stage_path)
	var packed := load(SCENES[next_state]) as PackedScene
	if stage == null or packed == null:
		return {"accepted": false, "reason": &"scene_unavailable"}
	transitioning = true
	for child: Node in stage.get_children():
		stage.remove_child(child)
		child.queue_free()
	stage.add_child(packed.instantiate())
	current_state = next_state
	transitioning = false
	return {"accepted": true, "reason": &"ok"}
