class_name SearchableContainer
extends "res://src/gameplay/interaction/interactable.gd"

const LootRollServiceScript = preload("res://src/domain/loot/loot_roll_service.gd")

signal search_progress(progress: float)
signal opened(items: Array)
signal closed

@export var spawn_id := "container"
@export var raid_seed := 1
@export var search_duration := 1.0
@export var loot_table: Resource

var is_searching := false
var is_open := false
var has_rolled := false
var search_elapsed := 0.0
var rolled_items: Array = []
var roll_count := 0
var contents_taken := false


func configure(
	new_spawn_id: String,
	new_raid_seed: int,
	new_loot_table: Resource,
	new_search_duration := 1.0
) -> void:
	spawn_id = new_spawn_id
	raid_seed = new_raid_seed
	loot_table = new_loot_table
	search_duration = maxf(0.0, new_search_duration)
	is_searching = false
	is_open = false
	has_rolled = false
	search_elapsed = 0.0
	rolled_items.clear()
	roll_count = 0
	contents_taken = false
	_apply_approved_visual()


func begin_search(distance: float, sprinting: bool, actor_dead: bool) -> Dictionary:
	var eligibility := validate_interaction(distance, sprinting, actor_dead)
	if not eligibility.accepted:
		return eligibility
	is_searching = true
	search_elapsed = search_duration if has_rolled else 0.0
	return {"accepted": true, "reason": &"ok"}


func advance_search(delta: float) -> Dictionary:
	if not is_searching:
		return {"state": &"idle", "progress": 0.0, "items": []}
	if has_rolled:
		return _open_existing()
	search_elapsed = minf(search_duration, search_elapsed + maxf(0.0, delta))
	var progress := 1.0 if search_duration <= 0.0 else search_elapsed / search_duration
	search_progress.emit(progress)
	if search_elapsed + 0.0001 < search_duration:
		return {"state": &"searching", "progress": progress, "items": []}
	var result: Dictionary = LootRollServiceScript.roll(raid_seed, spawn_id, loot_table)
	if not result.accepted:
		is_searching = false
		return {"state": &"error", "progress": progress, "items": [], "reason": result.reason}
	rolled_items = result.items.duplicate(true)
	has_rolled = true
	roll_count += 1
	return _open_existing()


func cancel_search() -> void:
	is_searching = false
	search_elapsed = 0.0


func close() -> void:
	is_open = false
	is_searching = false
	closed.emit()


func contents() -> Array:
	return rolled_items.duplicate(true)


func take_all_items() -> Array:
	if contents_taken or not has_rolled:
		return []
	contents_taken = true
	var taken := contents()
	rolled_items.clear()
	return taken


func _open_existing() -> Dictionary:
	is_searching = false
	is_open = true
	var items := contents()
	opened.emit(items)
	return {"state": &"open", "progress": 1.0, "items": items}


func _apply_approved_visual() -> void:
	if loot_table == null:
		return
	var suffix_by_table := {
		&"loot_tools": "toolbox",
		&"loot_medbox": "medbox",
		&"loot_locker": "locker",
		&"loot_crate": "crate",
		&"loot_elite": "elite",
	}
	var table_id: StringName = loot_table.id
	if not suffix_by_table.has(table_id):
		return
	var existing := get_node_or_null("ApprovedVisual")
	if existing != null:
		remove_child(existing)
		existing.free()
	for node_name: String in ["Body", "Lid", "Latch"]:
		var legacy := get_node_or_null(node_name) as Node3D
		if legacy != null:
			legacy.visible = false
	var path := "res://assets/generated/approved/models/environment_module/container_%s.tscn" % suffix_by_table[table_id]
	var packed := load(path) as PackedScene
	if packed == null:
		return
	var visual := packed.instantiate() as Node3D
	visual.name = "ApprovedVisual"
	visual.scale = Vector3(0.75, 0.75, 0.75)
	add_child(visual)
