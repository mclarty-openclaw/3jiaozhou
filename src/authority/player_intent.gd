class_name PlayerIntent
extends RefCounted

var move := Vector2.ZERO
var aim_world := Vector3.ZERO
var has_move_target := false
var move_target := Vector3.ZERO
var wants_fire := false
var wants_aim := false
var wants_reload := false
var wants_sprint := false
var sprint_held := false
var interact_target_id := ""
var quick_slot := -1


static func create(
	move_input: Vector2,
	aim_position: Vector3,
	flags: Dictionary = {}
):
	var intent = new()
	intent.move = move_input.limit_length(1.0)
	intent.aim_world = aim_position
	intent.has_move_target = flags.get("has_move_target", false) == true
	intent.move_target = flags.get("move_target", aim_position) as Vector3
	intent.wants_fire = bool(flags.get("wants_fire", false))
	intent.wants_aim = bool(flags.get("wants_aim", false))
	intent.wants_reload = bool(flags.get("wants_reload", false))
	intent.sprint_held = bool(flags.get("wants_sprint", false))
	intent.wants_sprint = (
		intent.sprint_held
		and not intent.wants_aim
		and (not intent.move.is_zero_approx() or intent.has_move_target)
	)
	intent.interact_target_id = String(flags.get("interact_target_id", ""))
	intent.quick_slot = int(flags.get("quick_slot", -1))
	return intent
