class_name RemasterEnvironment
extends Node3D

const PROP_PATHS := [
	"res://assets/generated/approved/remaster/environment/prop_wreck_cluster.png",
	"res://assets/generated/approved/remaster/environment/prop_crate_stack.png",
	"res://assets/generated/approved/remaster/environment/prop_barrels_tires.png",
	"res://assets/generated/approved/remaster/environment/prop_chainlink_fence.png",
	"res://assets/generated/approved/remaster/environment/prop_generator.png",
	"res://assets/generated/approved/remaster/environment/prop_yard_lamp.png",
	"res://assets/generated/approved/remaster/environment/prop_pipe_valve.png",
	"res://assets/generated/approved/remaster/environment/prop_dry_scrub.png",
	"res://assets/generated/approved/remaster/environment/prop_road_barriers.png",
	"res://assets/generated/approved/remaster/environment/prop_scrap_heap.png",
	"res://assets/generated/approved/remaster/environment/prop_guard_shack.png",
	"res://assets/generated/approved/remaster/environment/prop_tool_cart.png",
]


func hide_legacy_visuals(ground_mesh: GeometryInstance3D, fixed_geometry: Node3D) -> void:
	if ground_mesh != null:
		ground_mesh.visible = false
	for visual: GeometryInstance3D in fixed_geometry.find_children("*", "GeometryInstance3D", true, false):
		visual.visible = false
	for label: Label3D in fixed_geometry.find_children("*", "Label3D", true, false):
		label.visible = false
	_attach_prop_art(fixed_geometry)


func _attach_prop_art(fixed_geometry: Node3D) -> void:
	var decorations: Array[Node] = fixed_geometry.find_children("Decor*", "StaticBody3D", true, false)
	for index: int in range(decorations.size()):
		var decoration := decorations[index] as Node3D
		var sprite := Sprite3D.new()
		sprite.name = "RemasterProp"
		sprite.texture = load(PROP_PATHS[index % PROP_PATHS.size()])
		sprite.position = Vector3(0, 1.45, 0)
		sprite.pixel_size = 0.0105
		sprite.billboard = BaseMaterial3D.BILLBOARD_ENABLED
		sprite.alpha_cut = SpriteBase3D.ALPHA_CUT_DISCARD
		sprite.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
		sprite.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
		decoration.add_child(sprite)
