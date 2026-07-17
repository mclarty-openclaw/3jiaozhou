class_name DamageService
extends RefCounted


static func apply_damage(state: RefCounted, incoming: float, armor_ratio := 0.0) -> Dictionary:
	if state == null or state.is_dead:
		return {
			"accepted": false,
			"incoming": 0.0,
			"absorbed": 0.0,
			"health_damage": 0.0,
			"killed": false,
		}

	var safe_incoming := maxf(0.0, incoming)
	var safe_ratio := clampf(armor_ratio, 0.0, 1.0)
	var absorbed := minf(safe_incoming * safe_ratio, state.armor)
	var health_damage := safe_incoming - absorbed
	state.armor -= absorbed
	var killed: bool = state.apply_health_damage(health_damage)
	var result := {
		"accepted": true,
		"incoming": safe_incoming,
		"absorbed": absorbed,
		"health_damage": health_damage,
		"killed": killed,
	}
	state.damaged.emit(result)
	return result
