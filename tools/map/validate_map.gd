class_name ScrapyardMapValidator
extends RefCounted

const SeedLayoutScript = preload("res://src/domain/map/scrapyard_seed_layout.gd")


static func validate_layout(layout: Dictionary, seed: int) -> Dictionary:
	var errors: Array[String] = []
	for key: String in ["points_of_interest", "spawn_points", "extraction_points", "paths"]:
		if layout.get(key, []).is_empty():
			errors.append("missing map data: %s" % key)
	if not errors.is_empty():
		return {"accepted": false, "errors": errors, "selected_decorations": 0}
	var graph := _build_graph(layout.paths)
	for spawn: Dictionary in layout.spawn_points:
		for extraction: Dictionary in layout.extraction_points:
			if not _has_path(graph, String(spawn.node), String(extraction.node)):
				errors.append("no path: %s -> %s" % [spawn.id, extraction.id])
	_validate_rectangles(layout.get("blocking_rects", []), errors)
	var seeded_layout: Dictionary = SeedLayoutScript.generate(layout, seed)
	var decorations: Array = seeded_layout.decorations
	var navigation_clearance := SeedLayoutScript.has_clearance(layout, decorations)
	if not navigation_clearance:
		errors.append("seeded decorations block navigation clearance")
	var navigation_mesh: NavigationMesh = SeedLayoutScript.build_navigation_mesh(layout, seed)
	var actual_navigation_paths := SeedLayoutScript.actual_paths_exist(layout, navigation_mesh)
	if not actual_navigation_paths:
		errors.append("NavigationServer path validation failed")
	var module_count: int = layout.points_of_interest.size() + decorations.size()
	if module_count > int(layout.get("max_modules", 95)):
		errors.append("module budget exceeded")
	if layout.get("enemy_markers", []).size() > int(layout.get("max_active_enemies", 19)):
		errors.append("enemy budget exceeded")
	for resource_path: String in layout.get("required_resources", []):
		if not ResourceLoader.exists(resource_path):
			errors.append("missing resource: %s" % resource_path)
	return {
		"accepted": errors.is_empty(),
		"errors": errors,
		"selected_decorations": decorations.size(),
		"module_count": module_count,
		"navigation_clearance": navigation_clearance,
		"actual_navigation_paths": actual_navigation_paths,
		"seed_signature": seeded_layout.seed_signature,
	}


static func _build_graph(edges: Array) -> Dictionary:
	var graph: Dictionary = {}
	for edge: Array in edges:
		if edge.size() != 2:
			continue
		var a := String(edge[0])
		var b := String(edge[1])
		if not graph.has(a):
			graph[a] = []
		if not graph.has(b):
			graph[b] = []
		graph[a].append(b)
		graph[b].append(a)
	return graph


static func _has_path(graph: Dictionary, start: String, target: String) -> bool:
	if not graph.has(start) or not graph.has(target):
		return false
	var queue: Array[String] = [start]
	var visited := {start: true}
	while not queue.is_empty():
		var current: String = queue.pop_front()
		if current == target:
			return true
		for neighbor: String in graph.get(current, []):
			if not visited.has(neighbor):
				visited[neighbor] = true
				queue.append(neighbor)
	return false


static func _validate_rectangles(rectangles: Array, errors: Array[String]) -> void:
	for index: int in range(rectangles.size()):
		var a: Dictionary = rectangles[index]
		for other_index: int in range(index + 1, rectangles.size()):
			var b: Dictionary = rectangles[other_index]
			if _overlap(a.position, a.size, b.position, b.size):
				errors.append("blocking overlap: %s/%s" % [a.id, b.id])


static func _overlap(a_position: Array, a_size: Array, b_position: Array, b_size: Array) -> bool:
	return (
		absf(float(a_position[0]) - float(b_position[0])) * 2.0 < float(a_size[0]) + float(b_size[0])
		and absf(float(a_position[1]) - float(b_position[1])) * 2.0 < float(a_size[1]) + float(b_size[1])
	)
