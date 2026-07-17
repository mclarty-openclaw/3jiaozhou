extends SceneTree

const ValidatorScript = preload("res://tools/map/validate_map.gd")


func _init() -> void:
	var layout_file := FileAccess.open("res://content/maps/scrapyard_layout.json", FileAccess.READ)
	if layout_file == null:
		printerr("scrapyard build: layout missing")
		quit(1)
		return
	var layout: Dictionary = JSON.parse_string(layout_file.get_as_text())
	var seed := 230331
	var result: Dictionary = ValidatorScript.validate_layout(layout, seed)
	if not result.accepted:
		for error: String in result.errors:
			printerr(error)
		quit(1)
		return
	print(JSON.stringify({
		"map_id": layout.id,
		"seed": seed,
		"module_count": result.module_count,
		"selected_decorations": result.selected_decorations,
		"spawn_count": layout.spawn_points.size(),
		"extraction_count": layout.extraction_points.size(),
	}))
	quit(0)
