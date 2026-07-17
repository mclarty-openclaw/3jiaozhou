class_name StatusEffectService
extends RefCounted

const BLEED_TICK_SECONDS := 2.0
const DamageServiceScript = preload("res://src/combat/damage_service.gd")


static func apply_bleed(state: RefCounted, tick_damage: float) -> bool:
	if state == null or state.is_dead:
		return false
	state.bleed_active = true
	state.bleed_tick_damage = maxf(0.0, tick_damage)
	state.bleed_elapsed = 0.0
	return true


static func advance(state: RefCounted, delta: float) -> Array:
	var events: Array = []
	if state == null or state.is_dead or not state.bleed_active:
		return events
	state.bleed_elapsed += maxf(0.0, delta)
	while state.bleed_elapsed >= BLEED_TICK_SECONDS and not state.is_dead:
		state.bleed_elapsed -= BLEED_TICK_SECONDS
		var result: Dictionary = DamageServiceScript.apply_damage(state, state.bleed_tick_damage, 0.0)
		events.append(result)
	return events


static func use_bandage(state: RefCounted) -> bool:
	if state == null or state.is_dead or not state.bleed_active:
		return false
	state.bleed_active = false
	state.bleed_tick_damage = 0.0
	state.bleed_elapsed = 0.0
	return true
