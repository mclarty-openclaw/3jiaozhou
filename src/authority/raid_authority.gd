class_name RaidAuthority
extends RefCounted


func register_actor(_actor_id: String, _weapon: Variant, _reserve_ammo := 0) -> void:
	pass


func request_reload(_actor_id: String) -> Dictionary:
	return {"accepted": false, "reason": &"not_implemented", "events": []}


func request_actor_action(_actor_id: String, _action: StringName) -> Dictionary:
	return {"accepted": false, "reason": &"not_implemented", "events": []}


func request_fire(
	_actor_id: String,
	_now_seconds: float,
	_aim_direction: Vector3,
	_battle_seed: int,
	_hit_query: Callable = Callable(),
	_spread_multiplier := 1.0
) -> Dictionary:
	return {"accepted": false, "reason": &"not_implemented", "events": []}
