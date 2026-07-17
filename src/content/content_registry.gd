class_name ContentRegistryService
extends Node

const CONTENT_GROUPS := {
	"items": "res://content/items",
	"weapons": "res://content/weapons",
	"enemies": "res://content/enemies",
	"loot_tables": "res://content/loot_tables",
	"recipes": "res://content/recipes",
}

const EXPECTED_IDS := {
	"items": [
		"weapon_pistol", "weapon_smg", "weapon_shotgun", "weapon_rifle",
		"ammo_light", "ammo_shell", "ammo_rifle",
		"med_bandage", "med_smallkit", "med_largekit", "med_armor_patch",
		"mat_scrap", "mat_cloth", "mat_wire", "mat_circuit", "mat_fuse",
		"mat_chemical", "mat_spring", "mat_tape", "mat_screws", "mat_rubber", "mat_battery",
		"valuable_watch", "valuable_badge", "valuable_radio", "valuable_figure", "valuable_ration",
		"quest_clinic_ledger", "quest_yard_keycard", "quest_foreman_badge",
	],
	"weapons": ["weapon_pistol", "weapon_smg", "weapon_shotgun", "weapon_rifle"],
	"enemies": ["enemy_rummager", "enemy_gunner", "enemy_guard", "enemy_hound", "enemy_foreman"],
	"loot_tables": ["loot_tools", "loot_medbox", "loot_locker", "loot_crate", "loot_elite"],
	"recipes": [
		"recipe_field_ammo", "recipe_bandage", "recipe_fuse",
		"recipe_armor_patch", "recipe_medkit", "recipe_shells",
	],
}

var startup_errors: Array[String] = []


func _ready() -> void:
	startup_errors = validate_project_content(not OS.has_feature("editor"))
	for error: String in startup_errors:
		push_error("Content validation: %s" % error)


func validate_project_content(release_mode: bool) -> Array[String]:
	var groups := _project_groups()
	return validate_all(
		groups.items,
		groups.weapons,
		groups.enemies,
		groups.loot_tables,
		groups.recipes,
		release_mode
	)


func project_content_counts() -> Dictionary:
	var groups := _project_groups()
	return {
		"items": groups.items.size(),
		"weapons": groups.weapons.size(),
		"enemies": groups.enemies.size(),
		"loot_tables": groups.loot_tables.size(),
		"recipes": groups.recipes.size(),
	}


func validate_all(
	items: Array,
	weapons: Array,
	enemies: Array,
	loot_tables: Array,
	recipes: Array,
	release_mode: bool
) -> Array[String]:
	var errors: Array[String] = []
	var seen_ids: Dictionary = {}
	var item_ids: Dictionary = {}
	var weapon_ids: Dictionary = {}
	var groups := {
		"items": items,
		"weapons": weapons,
		"enemies": enemies,
		"loot_tables": loot_tables,
		"recipes": recipes,
	}

	for group_name: String in groups:
		if release_mode:
			_validate_release_ids(group_name, groups[group_name], errors)

	for definition in items:
		_validate_id(definition, "item", seen_ids, errors)
		if not String(definition.id).is_empty():
			item_ids[definition.id] = true
		if definition.stack_limit <= 0:
			errors.append("item %s has invalid stack_limit" % definition.id)
		if definition.grid_size.x <= 0 or definition.grid_size.y <= 0:
			errors.append("item %s has invalid grid_size" % definition.id)
		if definition.unit_weight < 0.0:
			errors.append("item %s has negative weight" % definition.id)

	for definition in weapons:
		_validate_id(definition, "weapon", seen_ids, errors)
		if not String(definition.id).is_empty():
			weapon_ids[definition.id] = true
		if String(definition.ammo_type).is_empty():
			errors.append("weapon %s has no ammo_type" % definition.id)
		elif not item_ids.has(definition.ammo_type):
			errors.append("weapon %s references missing ammo item %s" % [definition.id, definition.ammo_type])
		if definition.magazine_size <= 0 or definition.rounds_per_minute <= 0.0:
			errors.append("weapon %s has invalid firing values" % definition.id)

	for definition in enemies:
		_validate_id(definition, "enemy", seen_ids, errors)
		if not weapon_ids.has(definition.weapon_id):
			errors.append("enemy %s references missing weapon %s" % [definition.id, definition.weapon_id])
		if definition.max_health <= 0.0 or definition.move_speed <= 0.0:
			errors.append("enemy %s has invalid combat values" % definition.id)
		if definition.attack_mode not in [&"ranged", &"melee"]:
			errors.append("enemy %s has invalid attack mode" % definition.id)
		elif definition.attack_mode == &"melee" and (definition.melee_damage <= 0.0 or definition.melee_range <= 0.0):
			errors.append("enemy %s has invalid melee values" % definition.id)

	for definition in loot_tables:
		_validate_id(definition, "loot_table", seen_ids, errors)
		if definition.min_rolls < 0 or definition.max_rolls < definition.min_rolls:
			errors.append("loot table %s has invalid roll range" % definition.id)
		for entry: Dictionary in definition.entries:
			_validate_item_entry(entry, "loot table %s" % definition.id, item_ids, errors, true)

	for definition in recipes:
		_validate_id(definition, "recipe", seen_ids, errors)
		if definition.workbench_level <= 0:
			errors.append("recipe %s has invalid workbench level" % definition.id)
		if definition.inputs.is_empty() or definition.outputs.is_empty():
			errors.append("recipe %s requires inputs and outputs" % definition.id)
		for entry: Dictionary in definition.inputs:
			_validate_item_entry(entry, "recipe %s input" % definition.id, item_ids, errors, false)
		for entry: Dictionary in definition.outputs:
			_validate_item_entry(entry, "recipe %s output" % definition.id, item_ids, errors, false)

	return errors


func _project_groups() -> Dictionary:
	var groups: Dictionary = {}
	for group_name: String in CONTENT_GROUPS:
		groups[group_name] = _load_resources(CONTENT_GROUPS[group_name])
	return groups


func _validate_release_ids(group_name: String, definitions: Array, errors: Array[String]) -> void:
	var actual: Dictionary = {}
	for definition in definitions:
		actual[String(definition.get("id"))] = true
	var expected: Array = EXPECTED_IDS[group_name]
	if definitions.size() != expected.size():
		errors.append("release content count mismatch for %s: %d != %d" % [group_name, definitions.size(), expected.size()])
	for content_id: String in expected:
		if not actual.has(content_id):
			errors.append("release content missing %s: %s" % [group_name, content_id])
	for content_id: String in actual:
		if not expected.has(content_id):
			errors.append("release content has unexpected %s: %s" % [group_name, content_id])


func _validate_item_entry(
	entry: Dictionary,
	owner: String,
	item_ids: Dictionary,
	errors: Array[String],
	require_weight: bool
) -> void:
	var item_id: StringName = entry.get("item_id", &"")
	if not item_ids.has(item_id):
		errors.append("%s references missing item %s" % [owner, item_id])
	if int(entry.get("count", entry.get("min_count", 1))) <= 0:
		errors.append("%s has a non-positive item count" % owner)
	if int(entry.get("max_count", entry.get("count", 1))) < int(entry.get("min_count", entry.get("count", 1))):
		errors.append("%s has an invalid item count range" % owner)
	if require_weight and float(entry.get("weight", 0.0)) <= 0.0:
		errors.append("%s has a non-positive weight" % owner)


func _validate_id(definition: Resource, kind: String, seen_ids: Dictionary, errors: Array[String]) -> void:
	var content_id := String(definition.get("id"))
	if content_id.is_empty():
		errors.append("%s has an empty id" % kind)
		return
	var scoped_id := "%s:%s" % [kind, content_id]
	if seen_ids.has(scoped_id):
		errors.append("duplicate content id: %s" % content_id)
		return
	seen_ids[scoped_id] = true


func _load_resources(directory_path: String) -> Array:
	var resources: Array = []
	var directory := DirAccess.open(directory_path)
	if directory == null:
		return resources
	var filenames := directory.get_files()
	filenames.sort()
	for filename: String in filenames:
		if filename.get_extension() != "tres":
			continue
		var resource := load(directory_path.path_join(filename))
		if resource != null:
			resources.append(resource)
	return resources
