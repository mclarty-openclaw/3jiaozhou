class_name ExtractionZone
extends Area3D

var raid_state: RefCounted
var extraction_duration := 10.0
var required_item_id: StringName = &""
var elapsed := 0.0
var active := false


func configure(
	new_raid_state: RefCounted,
	new_duration: float,
	new_required_item_id: StringName = &""
) -> void:
	raid_state = new_raid_state
	extraction_duration = maxf(0.0, new_duration)
	required_item_id = new_required_item_id
	elapsed = 0.0
	active = false


func begin(actor_alive: bool, has_required_item: bool) -> Dictionary:
	if not actor_alive:
		return {"accepted": false, "reason": &"actor_dead"}
	if not String(required_item_id).is_empty() and not has_required_item:
		return {"accepted": false, "reason": &"missing_required_item"}
	if raid_state == null or not raid_state.begin_extraction():
		return {"accepted": false, "reason": &"invalid_raid_state"}
	elapsed = 0.0
	active = true
	return {"accepted": true, "reason": &"ok"}


func advance(delta: float, actor_inside: bool) -> Dictionary:
	if not active:
		return {"state": &"idle", "progress": 0.0}
	if raid_state == null or raid_state.state != &"EXTRACTING":
		active = false
		return {"state": &"failed", "progress": 0.0, "reason": &"raid_ended"}
	if not actor_inside:
		active = false
		elapsed = 0.0
		raid_state.cancel_extraction()
		return {"state": &"cancelled", "progress": 0.0}
	elapsed = minf(extraction_duration, elapsed + maxf(0.0, delta))
	var progress := 1.0 if extraction_duration <= 0.0 else elapsed / extraction_duration
	if elapsed + 0.0001 < extraction_duration:
		return {"state": &"extracting", "progress": progress}
	active = false
	if not raid_state.complete_extraction():
		return {"state": &"failed", "progress": progress, "reason": &"raid_ended"}
	return {"state": &"complete", "progress": 1.0}
