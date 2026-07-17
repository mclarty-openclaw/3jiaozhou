class_name WeaponRuntime
extends RefCounted

var definition_id: StringName = &""
var magazine_size := 1
var rounds_per_minute := 60.0
var damage := 0.0
var pellets := 1
var effective_range := 10.0
var current_ammo := 0
var base_spread := 0.0
var spread_per_shot := 0.0
var max_spread := 0.0
var spread_recovery := 0.0
var spread_recovery_delay := 0.2
var current_spread := 0.0
var recovery_delay_remaining := 0.0
var shot_index := 0
var last_fire_time := -1000000.0


func configure(values: Dictionary) -> void:
	definition_id = values.get("definition_id", &"")
	magazine_size = maxi(1, int(values.get("magazine_size", 1)))
	rounds_per_minute = maxf(1.0, float(values.get("rounds_per_minute", 60.0)))
	damage = maxf(0.0, float(values.get("damage", 0.0)))
	pellets = maxi(1, int(values.get("pellets", 1)))
	effective_range = maxf(0.1, float(values.get("effective_range", 10.0)))
	current_ammo = clampi(int(values.get("ammo", magazine_size)), 0, magazine_size)
	base_spread = maxf(0.0, float(values.get("base_spread", 0.0)))
	spread_per_shot = maxf(0.0, float(values.get("spread_per_shot", 0.0)))
	max_spread = maxf(base_spread, float(values.get("max_spread", base_spread)))
	spread_recovery = maxf(0.0, float(values.get("spread_recovery", 0.0)))
	spread_recovery_delay = maxf(0.0, float(values.get("spread_recovery_delay", 0.2)))
	current_spread = base_spread
	recovery_delay_remaining = 0.0
	shot_index = 0
	last_fire_time = -1000000.0


func try_fire(now_seconds: float) -> Dictionary:
	if current_ammo <= 0:
		return {"accepted": false, "reason": &"empty"}
	var interval := 60.0 / rounds_per_minute
	if now_seconds - last_fire_time + 0.000001 < interval:
		return {"accepted": false, "reason": &"rate_limited"}
	var fired_spread := current_spread
	current_ammo -= 1
	last_fire_time = now_seconds
	shot_index += 1
	current_spread = minf(max_spread, current_spread + spread_per_shot)
	recovery_delay_remaining = spread_recovery_delay
	return {
		"accepted": true,
		"reason": &"ok",
		"shot_index": shot_index,
		"spread": fired_spread,
	}


func reload(reserve_ammo: int) -> int:
	var consumed := mini(maxi(0, reserve_ammo), magazine_size - current_ammo)
	current_ammo += consumed
	return consumed


func advance(delta: float) -> void:
	var recovery_time := maxf(delta, 0.0)
	if recovery_delay_remaining > 0.0:
		var delayed := minf(recovery_time, recovery_delay_remaining)
		recovery_delay_remaining -= delayed
		recovery_time -= delayed
	if recovery_time > 0.0:
		current_spread = move_toward(current_spread, base_spread, spread_recovery * recovery_time)
