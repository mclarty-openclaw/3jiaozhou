extends SceneTree

const RegistryScript = preload("res://src/content/content_registry.gd")

const GROUPS := {
	"items": "res://content/items",
	"weapons": "res://content/weapons",
	"enemies": "res://content/enemies",
	"loot_tables": "res://content/loot_tables",
	"recipes": "res://content/recipes",
}


func _init() -> void:
	var groups: Dictionary = {}
	for group_name: String in GROUPS:
		groups[group_name] = _load_resources(GROUPS[group_name])
	var release_mode := "--release" in OS.get_cmdline_user_args()
	var registry := RegistryScript.new()
	var errors: Array[String] = registry.validate_all(
		groups.items,
		groups.weapons,
		groups.enemies,
		groups.loot_tables,
		groups.recipes,
		release_mode
	)
	registry.free()
	if errors.is_empty():
		print("CONTENT PASS: %d items, %d weapons, %d enemies, %d loot tables, %d recipes" % [
			groups.items.size(), groups.weapons.size(), groups.enemies.size(), groups.loot_tables.size(), groups.recipes.size()
		])
		quit(0)
		return
	for error: String in errors:
		printerr("CONTENT FAIL: %s" % error)
	quit(1)


func _load_resources(directory_path: String) -> Array:
	var resources: Array = []
	var directory := DirAccess.open(directory_path)
	if directory == null:
		return resources
	for filename: String in directory.get_files():
		if filename.get_extension() != "tres":
			continue
		var resource := load(directory_path.path_join(filename))
		if resource != null:
			resources.append(resource)
	return resources
