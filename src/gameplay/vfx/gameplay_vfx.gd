class_name GameplayVfx
extends Node3D

const FRIENDLY_TRACER_COLOR := Color(1.0, 0.78, 0.2, 0.96)
const FRIENDLY_HIT_COLOR := Color(0.28, 1.0, 0.78, 1.0)
const HOSTILE_TRACER_COLOR := Color(1.0, 0.16, 0.06, 0.98)

@export var effects: Dictionary = {}
@export var tracer_lifetime := 0.22

var tracer_serial := 0


func _ready() -> void:
	add_to_group("gameplay_vfx")
	if DisplayServer.get_name() == "headless" or OS.has_environment("GODOT_QA_CAPTURE"):
		return
	for effect_id: StringName in effects:
		var particles := GPUParticles3D.new()
		particles.name = String(effect_id)
		particles.emitting = false
		particles.one_shot = true
		particles.amount = 12
		particles.lifetime = 0.65
		particles.process_material = effects[effect_id]
		var quad := QuadMesh.new()
		quad.size = Vector2(0.14, 0.14)
		particles.draw_pass_1 = quad
		add_child(particles)


func _process(delta: float) -> void:
	for child: Node in get_children():
		if not child.has_meta("tracer_remaining"):
			continue
		var remaining := maxf(0.0, float(child.get_meta("tracer_remaining")) - delta)
		child.set_meta("tracer_remaining", remaining)
		if remaining <= 0.0:
			child.queue_free()


func burst(effect_id: StringName, world_position: Vector3) -> bool:
	var particles := get_node_or_null(String(effect_id)) as GPUParticles3D
	if particles == null:
		return false
	particles.global_position = world_position
	particles.restart()
	particles.emitting = true
	return true


func show_shot(
	origin: Vector3,
	end: Vector3,
	hostile := false,
	confirmed_hit := false
) -> Node3D:
	var descriptor := describe_tracer(origin, end, hostile, confirmed_hit)
	if not descriptor.valid:
		return null
	tracer_serial += 1
	var tracer := Node3D.new()
	tracer.name = "%sTracer%03d" % ["Hostile" if hostile else "Friendly", tracer_serial]
	tracer.set_meta("hostile", hostile)
	tracer.set_meta("confirmed_hit", confirmed_hit)
	tracer.set_meta("tracer_remaining", maxf(0.08, tracer_lifetime))
	tracer.add_to_group("shot_tracer")
	add_child(tracer)

	var outer := _segment_mesh(float(descriptor.length), 0.075, descriptor.color, 5.5)
	outer.name = "OuterGlow"
	tracer.add_child(outer)
	_set_world_transform(outer, descriptor.basis, descriptor.midpoint)
	var core := _segment_mesh(float(descriptor.length), 0.026, Color(1.0, 0.96, 0.78, 1.0), 7.5)
	core.name = "BrightCore"
	tracer.add_child(core)
	_set_world_transform(core, descriptor.basis, descriptor.midpoint)

	var impact := MeshInstance3D.new()
	impact.name = "HitImpact" if confirmed_hit else "EndpointFlash"
	var impact_mesh := SphereMesh.new()
	impact_mesh.radius = 0.13 if confirmed_hit else 0.085
	impact_mesh.height = impact_mesh.radius * 2.0
	impact.mesh = impact_mesh
	impact.material_override = _emissive_material(
		FRIENDLY_HIT_COLOR if confirmed_hit and not hostile else descriptor.color,
		7.0
	)
	tracer.add_child(impact)
	if is_inside_tree():
		impact.global_position = end
	else:
		impact.position = end

	return tracer


func _set_world_transform(node: Node3D, basis: Basis, world_position: Vector3) -> void:
	if is_inside_tree():
		node.global_transform = Transform3D(basis, world_position)
	else:
		node.transform = Transform3D(basis, world_position)


static func describe_shot(result: Dictionary, origin: Vector3, maximum_range: float) -> Dictionary:
	var shot_direction := Vector3.ZERO
	var confirmed_hit := false
	var end := origin
	for event: Dictionary in result.get("events", []):
		if event.get("type", &"") == &"shot_fired" and shot_direction.is_zero_approx():
			shot_direction = Vector3(event.get("direction", Vector3.ZERO)).normalized()
		elif event.get("type", &"") == &"hit_resolved" and not confirmed_hit:
			end = Vector3(event.get("position", origin))
			confirmed_hit = true
	if shot_direction.is_zero_approx():
		shot_direction = Vector3.FORWARD
	if not confirmed_hit:
		end = origin + shot_direction * maxf(0.0, maximum_range)
	return {
		"origin": origin,
		"end": end,
		"direction": shot_direction,
		"confirmed_hit": confirmed_hit,
	}


static func describe_tracer(
	origin: Vector3,
	end: Vector3,
	hostile: bool,
	confirmed_hit: bool
) -> Dictionary:
	var offset := end - origin
	var length := offset.length()
	var direction := offset.normalized() if length > 0.001 else Vector3.FORWARD
	var up := Vector3.FORWARD if absf(direction.dot(Vector3.UP)) > 0.98 else Vector3.UP
	return {
		"valid": length > 0.001,
		"midpoint": origin.lerp(end, 0.5),
		"length": length,
		"direction": direction,
		"basis": Basis.looking_at(direction, up),
		"color": HOSTILE_TRACER_COLOR if hostile else (FRIENDLY_HIT_COLOR if confirmed_hit else FRIENDLY_TRACER_COLOR),
		"hostile": hostile,
		"confirmed_hit": confirmed_hit,
	}


func _segment_mesh(length: float, thickness: float, color: Color, energy: float) -> MeshInstance3D:
	var instance := MeshInstance3D.new()
	var mesh := BoxMesh.new()
	mesh.size = Vector3(thickness, thickness, length)
	instance.mesh = mesh
	instance.material_override = _emissive_material(color, energy)
	instance.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return instance


func _emissive_material(color: Color, energy: float) -> StandardMaterial3D:
	var material := StandardMaterial3D.new()
	material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	material.albedo_color = color
	material.emission_enabled = true
	material.emission = Color(color.r, color.g, color.b, 1.0)
	material.emission_energy_multiplier = energy
	material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	return material
