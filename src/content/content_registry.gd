class_name ContentRegistryService
extends RefCounted


func validate_all(
	items: Array,
	weapons: Array,
	enemies: Array,
	loot_tables: Array,
	release_mode: bool
) -> Array[String]:
	var errors: Array[String] = []
	var seen_ids: Dictionary = {}
	var item_ids: Dictionary = {}
	var weapon_ids: Dictionary = {}

	if release_mode:
		for pair: Array in [
			["items", items],
			["weapons", weapons],
			["enemies", enemies],
			["loot_tables", loot_tables],
		]:
			if pair[1].is_empty():
				errors.append("release content category is empty: %s" % pair[0])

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
		if definition.magazine_size <= 0 or definition.rounds_per_minute <= 0.0:
			errors.append("weapon %s has invalid firing values" % definition.id)

	for definition in enemies:
		_validate_id(definition, "enemy", seen_ids, errors)
		if not weapon_ids.has(definition.weapon_id):
			errors.append("enemy %s references missing weapon %s" % [definition.id, definition.weapon_id])

	for definition in loot_tables:
		_validate_id(definition, "loot_table", seen_ids, errors)
		if definition.min_rolls < 0 or definition.max_rolls < definition.min_rolls:
			errors.append("loot table %s has invalid roll range" % definition.id)
		for entry: Dictionary in definition.entries:
			var item_id: StringName = entry.get("item_id", &"")
			if not item_ids.has(item_id):
				errors.append("loot table %s references missing item %s" % [definition.id, item_id])
			if float(entry.get("weight", 0.0)) <= 0.0:
				errors.append("loot table %s has a non-positive weight" % definition.id)

	return errors


func _validate_id(definition: Resource, kind: String, seen_ids: Dictionary, errors: Array[String]) -> void:
	var content_id := String(definition.get("id"))
	if content_id.is_empty():
		errors.append("%s has an empty id" % kind)
		return
	if seen_ids.has(content_id):
		errors.append("duplicate content id: %s" % content_id)
		return
	seen_ids[content_id] = true

