class_name AppStateMachine
extends Node

const SCENES := {
	&"BASE": "res://scenes/base/base.tscn",
	&"RAID": "res://scenes/maps/scrapyard/scrapyard.tscn",
}

@export var stage_path := NodePath("../Stage")
var current_state: StringName = &"RAID"
var transitioning := false


func _ready() -> void:
	add_to_group("app_state_machine")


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
