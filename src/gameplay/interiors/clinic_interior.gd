class_name ClinicInterior
extends Node3D

const CELL_SIZE := 1.0
const MINIMUM_X := -6.5
const MINIMUM_Z := -4.5
const CELL_COUNT_X := 13
const CELL_COUNT_Z := 9
const SEARCH_MARKER_TEXTURE = preload("res://assets/generated/approved/ui/ui_action_search.svg")
const BLOCKERS := [
	{"position": Vector2(-4.65, 0.15), "size": Vector2(2.35, 4.5)},
	{"position": Vector2(4.65, -1.15), "size": Vector2(2.25, 1.8)},
	{"position": Vector2(4.65, 1.75), "size": Vector2(2.25, 1.8)},
]

@onready var navigation_region: NavigationRegion3D = $NavigationRegion3D
@onready var containers: Node3D = $InteriorContainers
@onready var ambience: AudioStreamPlayer = $ClinicAmbience


func _ready() -> void:
	navigation_region.navigation_mesh = build_navigation_mesh()
	configure_for_raid(1)


func configure_for_raid(raid_seed: int) -> void:
	for container in containers.get_children():
		container.configure(
			String(container.spawn_id),
			raid_seed,
			container.loot_table,
			float(container.search_duration)
		)
		_apply_clinic_loot_presentation(container)


func set_interior_active(active: bool) -> void:
	visible = active
	process_mode = Node.PROCESS_MODE_INHERIT if active else Node.PROCESS_MODE_DISABLED
	navigation_region.enabled = active
	if active:
		ambience.play()
	else:
		ambience.stop()


func build_navigation_mesh() -> NavigationMesh:
	var vertices := PackedVector3Array()
	var vertex_indices: Dictionary = {}
	var polygons: Array[PackedInt32Array] = []
	for cell_x: int in range(CELL_COUNT_X):
		for cell_z: int in range(CELL_COUNT_Z):
			var x0 := MINIMUM_X + cell_x * CELL_SIZE
			var z0 := MINIMUM_Z + cell_z * CELL_SIZE
			var center := Vector2(x0 + CELL_SIZE * 0.5, z0 + CELL_SIZE * 0.5)
			if _blocked(center):
				continue
			var v00 := _vertex_index(vertices, vertex_indices, x0, z0)
			var v01 := _vertex_index(vertices, vertex_indices, x0, z0 + CELL_SIZE)
			var v11 := _vertex_index(vertices, vertex_indices, x0 + CELL_SIZE, z0 + CELL_SIZE)
			var v10 := _vertex_index(vertices, vertex_indices, x0 + CELL_SIZE, z0)
			polygons.append(PackedInt32Array([v00, v01, v11, v10]))
	var navigation_mesh := NavigationMesh.new()
	navigation_mesh.vertices = vertices
	for polygon: PackedInt32Array in polygons:
		navigation_mesh.add_polygon(polygon)
	return navigation_mesh


func navigation_anchors_are_walkable() -> bool:
	var navigation_mesh := build_navigation_mesh()
	if navigation_mesh.get_polygon_count() < 12:
		return false
	var map_rid := NavigationServer3D.map_create()
	var region_rid := NavigationServer3D.region_create()
	NavigationServer3D.map_set_use_async_iterations(map_rid, false)
	NavigationServer3D.region_set_use_async_iterations(region_rid, false)
	NavigationServer3D.map_set_active(map_rid, true)
	NavigationServer3D.region_set_navigation_mesh(region_rid, navigation_mesh)
	NavigationServer3D.region_set_map(region_rid, map_rid)
	NavigationServer3D.map_force_update(map_rid)
	var start: Vector3 = $EntryMarker.position
	var anchors: Array[Vector3] = [$ExitReturnMarker.position]
	var container_root: Node3D = get_node("InteriorContainers")
	for container in container_root.get_children():
		anchors.append(container.position)
	var valid := true
	for anchor: Vector3 in anchors:
		if NavigationServer3D.map_get_path(map_rid, start, anchor, true).is_empty():
			valid = false
	NavigationServer3D.free_rid(region_rid)
	NavigationServer3D.free_rid(map_rid)
	return valid


func _apply_clinic_loot_presentation(container: Node3D) -> void:
	for visual_name: String in ["Body", "Lid", "Latch", "ApprovedVisual"]:
		var visual := container.get_node_or_null(visual_name) as Node3D
		if visual != null:
			visual.visible = false
	var marker := container.get_node_or_null("ClinicLootMarker") as Sprite3D
	if marker == null:
		marker = Sprite3D.new()
		marker.name = "ClinicLootMarker"
		marker.texture = SEARCH_MARKER_TEXTURE
		marker.position = Vector3(0, 1.15, 0)
		marker.pixel_size = 0.012
		marker.billboard = BaseMaterial3D.BILLBOARD_ENABLED
		marker.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
		container.add_child(marker)


static func _blocked(center: Vector2) -> bool:
	for blocker: Dictionary in BLOCKERS:
		var blocker_position: Vector2 = blocker.position
		var blocker_size: Vector2 = blocker.size
		if (
			absf(center.x - blocker_position.x) * 2.0 < blocker_size.x + CELL_SIZE
			and absf(center.y - blocker_position.y) * 2.0 < blocker_size.y + CELL_SIZE
		):
			return true
	return false


static func _vertex_index(
	vertices: PackedVector3Array,
	indices: Dictionary,
	x: float,
	z: float
) -> int:
	var key := "%0.3f:%0.3f" % [x, z]
	if indices.has(key):
		return int(indices[key])
	var index := vertices.size()
	vertices.append(Vector3(x, 0.1, z))
	indices[key] = index
	return index
