class_name ScrapyardSeedLayout
extends RefCounted


static func generate(layout: Dictionary, seed: int) -> Dictionary:
	var rng := RandomNumberGenerator.new()
	rng.seed = seed
	var decorations: Array[Dictionary] = []
	var protected_paths: Array = layout.get("protected_paths", [])
	var slots: Array = layout.get("decoration_slots", [])
	for index: int in range(slots.size()):
		var slot: Array = slots[index]
		var enabled := rng.randf() >= 0.35
		var width := rng.randf_range(0.6, 1.5)
		var depth := rng.randf_range(0.6, 1.4)
		var height := rng.randf_range(0.55, 1.35)
		var candidate := {
			"slot_index": index,
			"position": [float(slot[0]), float(slot[1])],
			"size": [width, depth],
			"height": height,
			"variant": index % 3,
		}
		if enabled and not _overlaps_any(candidate, protected_paths):
			decorations.append(candidate)
	var enemy_markers := _select_markers(layout.get("enemy_markers", []), 8, rng)
	var container_markers := _select_markers(layout.get("container_markers", []), 6, rng)
	var signature := str(JSON.stringify([decorations, enemy_markers, container_markers]).hash())
	return {
		"decorations": decorations,
		"enemy_markers": enemy_markers,
		"container_markers": container_markers,
		"seed_signature": signature,
	}


static func has_clearance(layout: Dictionary, decorations: Array) -> bool:
	var protected_paths: Array = layout.get("protected_paths", [])
	for decoration: Dictionary in decorations:
		if _overlaps_any(decoration, protected_paths):
			return false
	for index: int in range(decorations.size()):
		for other_index: int in range(index + 1, decorations.size()):
			var a: Dictionary = decorations[index]
			var b: Dictionary = decorations[other_index]
			if _overlap(a.position, a.size, b.position, b.size):
				return false
	return true


static func build_navigation_mesh(layout: Dictionary, seed: int) -> NavigationMesh:
	var seeded: Dictionary = generate(layout, seed)
	var blockers: Array = layout.get("blocking_rects", []).duplicate(true)
	for decoration: Dictionary in seeded.decorations:
		blockers.append({
			"position": decoration.position,
			"size": decoration.size,
		})
	var map_size: Array = layout.get("size", [64, 48])
	var cell_size := 2.0
	var cell_count_x := floori(float(map_size[0]) / cell_size)
	var cell_count_z := floori(float(map_size[1]) / cell_size)
	var minimum_x := -float(map_size[0]) * 0.5
	var minimum_z := -float(map_size[1]) * 0.5
	var vertices := PackedVector3Array()
	var vertex_indices: Dictionary = {}
	var polygons: Array[PackedInt32Array] = []
	for cell_x: int in range(cell_count_x):
		for cell_z: int in range(cell_count_z):
			var x0 := minimum_x + cell_x * cell_size
			var z0 := minimum_z + cell_z * cell_size
			var cell_rect := {"position": [x0 + cell_size * 0.5, z0 + cell_size * 0.5], "size": [cell_size, cell_size]}
			if _overlaps_any(cell_rect, blockers):
				continue
			var v00 := _vertex_index(vertices, vertex_indices, x0, z0)
			var v01 := _vertex_index(vertices, vertex_indices, x0, z0 + cell_size)
			var v11 := _vertex_index(vertices, vertex_indices, x0 + cell_size, z0 + cell_size)
			var v10 := _vertex_index(vertices, vertex_indices, x0 + cell_size, z0)
			polygons.append(PackedInt32Array([v00, v01, v11, v10]))
	var navigation_mesh := NavigationMesh.new()
	navigation_mesh.vertices = vertices
	for polygon: PackedInt32Array in polygons:
		navigation_mesh.add_polygon(polygon)
	return navigation_mesh


static func actual_paths_exist(layout: Dictionary, navigation_mesh: NavigationMesh) -> bool:
	if navigation_mesh == null or navigation_mesh.get_polygon_count() == 0:
		return false
	var map_rid := NavigationServer3D.map_create()
	var region_rid := NavigationServer3D.region_create()
	NavigationServer3D.map_set_use_async_iterations(map_rid, false)
	NavigationServer3D.region_set_use_async_iterations(region_rid, false)
	NavigationServer3D.map_set_active(map_rid, true)
	NavigationServer3D.region_set_navigation_mesh(region_rid, navigation_mesh)
	NavigationServer3D.region_set_map(region_rid, map_rid)
	NavigationServer3D.map_force_update(map_rid)
	var valid := true
	for spawn: Dictionary in layout.get("spawn_points", []):
		var spawn_position: Array = spawn.position
		var start := Vector3(float(spawn_position[0]), 0.0, float(spawn_position[1]))
		for extraction: Dictionary in layout.get("extraction_points", []):
			var extraction_position: Array = extraction.position
			var target := Vector3(float(extraction_position[0]), 0.0, float(extraction_position[1]))
			var path := NavigationServer3D.map_get_path(map_rid, start, target, true)
			if path.is_empty():
				valid = false
	NavigationServer3D.free_rid(region_rid)
	NavigationServer3D.free_rid(map_rid)
	return valid


static func _vertex_index(
	vertices: PackedVector3Array,
	indices: Dictionary,
	x: float,
	z: float
) -> int:
	var key := "%0.3f:%0.3f" % [x, z]
	if indices.has(key):
		return indices[key]
	var index := vertices.size()
	vertices.append(Vector3(x, 0.1, z))
	indices[key] = index
	return index


static func _select_markers(markers: Array, requested_count: int, rng: RandomNumberGenerator) -> Array:
	var shuffled: Array = markers.duplicate(true)
	for index: int in range(shuffled.size() - 1, 0, -1):
		var swap_index := rng.randi_range(0, index)
		var value: Variant = shuffled[index]
		shuffled[index] = shuffled[swap_index]
		shuffled[swap_index] = value
	return shuffled.slice(0, mini(requested_count, shuffled.size()))


static func _overlaps_any(rectangle: Dictionary, others: Array) -> bool:
	for other: Dictionary in others:
		if _overlap(rectangle.position, rectangle.size, other.position, other.size):
			return true
	return false


static func _overlap(a_position: Array, a_size: Array, b_position: Array, b_size: Array) -> bool:
	return (
		absf(float(a_position[0]) - float(b_position[0])) * 2.0 < float(a_size[0]) + float(b_size[0])
		and absf(float(a_position[1]) - float(b_position[1])) * 2.0 < float(a_size[1]) + float(b_size[1])
	)
