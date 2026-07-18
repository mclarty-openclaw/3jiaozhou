class_name AudioDirectionIndicator
extends RefCounted


static func describe(actor_forward: Vector3, source_direction: Vector3, kind: StringName) -> Dictionary:
	var forward := Vector2(actor_forward.x, actor_forward.z).normalized()
	var source := Vector2(source_direction.x, source_direction.z).normalized()
	if forward.is_zero_approx() or source.is_zero_approx():
		return {"angle_degrees": 0.0, "glyph": "", "kind": kind}
	var angle := rad_to_deg(atan2(forward.cross(source), forward.dot(source)))
	var glyph := "▲" if kind == &"damage" else ("△" if kind == &"incoming" else "◉")
	return {"angle_degrees": angle, "glyph": glyph, "kind": kind}
