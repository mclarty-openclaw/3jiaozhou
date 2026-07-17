class_name ScrapyardController
extends Node3D

const EnemyScene = preload("res://scenes/characters/enemies/enemy_base.tscn")
const ContainerScene = preload("res://scenes/interactables/searchable_container.tscn")
const RaidStateScript = preload("res://src/domain/raid/raid_state.gd")
const SeedLayoutScript = preload("res://src/domain/map/scrapyard_seed_layout.gd")

@export var raid_seed := 230331

var raid_state = RaidStateScript.new()
var materials: Dictionary = {}
var carried_items: Array = []
var last_feedback := "进入旧货场，搜索物资并撤离"
var active_container
var active_zone
var actors_stopped := false

@onready var fixed_geometry: Node3D = $FixedGeometry
@onready var dynamic_actors: Node3D = $DynamicActors
@onready var interactables: Node3D = $Interactables
@onready var extraction_west = $ExtractionWest
@onready var extraction_tunnel = $ExtractionTunnel
@onready var player = $Player
@onready var status_label: Label = $Status/Label
@onready var navigation_region: NavigationRegion3D = $NavigationRegion3D


func _ready() -> void:
	_create_materials()
	_build_paths()
	_build_points_of_interest()
	_build_seeded_decorations()
	_assign_navigation_mesh()
	_spawn_containers()
	_spawn_enemies()
	raid_state.start(900.0)
	extraction_west.configure(raid_state, 10.0)
	extraction_tunnel.configure(raid_state, 6.0, &"quest_fuse")


func _assign_navigation_mesh() -> void:
	var file := FileAccess.open("res://content/maps/scrapyard_layout.json", FileAccess.READ)
	if file == null:
		return
	var layout: Dictionary = JSON.parse_string(file.get_as_text())
	navigation_region.navigation_mesh = SeedLayoutScript.build_navigation_mesh(layout, raid_seed)


func _process(delta: float) -> void:
	if raid_state.is_terminal():
		_stop_raid_actors()
		_update_status()
		return
	raid_state.advance_time(delta)
	if raid_state.is_terminal():
		last_feedback = "本局时间耗尽"
		_stop_raid_actors()
		_update_status()
		return
	if player.health_state.is_dead:
		raid_state.die()
		last_feedback = "灰尾倒下，本局仅保留安全箱物品"
		_stop_raid_actors()
		_update_status()
		return
	_handle_container_interaction(delta)
	_handle_extraction(delta)
	if raid_state.is_terminal():
		_stop_raid_actors()
	_update_status()


func add_carried_items(items: Array) -> Dictionary:
	var seen: Dictionary = {}
	for item: Dictionary in carried_items:
		seen[String(item.get("instance_id", ""))] = true
	for item: Dictionary in items:
		var instance_id := String(item.get("instance_id", ""))
		if instance_id.is_empty() or seen.has(instance_id):
			return {"accepted": false, "reason": &"duplicate_instance_id"}
		seen[instance_id] = true
	if carried_items.size() + items.size() > 24:
		return {"accepted": false, "reason": &"backpack_full"}
	carried_items.append_array(items.duplicate(true))
	return {"accepted": true, "reason": &"ok"}


func seeded_spawn_plan(seed: int = raid_seed) -> Dictionary:
	var file := FileAccess.open("res://content/maps/scrapyard_layout.json", FileAccess.READ)
	if file == null:
		return {"enemy_markers": [], "container_markers": []}
	var layout: Dictionary = JSON.parse_string(file.get_as_text())
	var seeded: Dictionary = SeedLayoutScript.generate(layout, seed)
	return {
		"enemy_markers": seeded.enemy_markers.duplicate(true),
		"container_markers": seeded.container_markers.duplicate(true),
	}


func _handle_container_interaction(delta: float) -> void:
	var interacting := Input.is_action_pressed("interact")
	if not interacting:
		if active_container != null and active_container.is_searching:
			active_container.cancel_search()
		active_container = null
		return
	if active_container == null:
		active_container = _nearest_container()
		if active_container == null:
			return
		var distance: float = player.global_position.distance_to(active_container.global_position)
		var begin: Dictionary = active_container.begin_search(distance, false, player.health_state.is_dead)
		if not begin.accepted:
			last_feedback = _reason_text(begin.reason)
			active_container = null
			return
	var result: Dictionary = active_container.advance_search(delta)
	if result.state == &"searching":
		last_feedback = "搜索中 %d%%" % roundi(float(result.progress) * 100.0)
	elif result.state == &"open":
		var pending_items: Array = active_container.contents()
		var transfer := add_carried_items(pending_items)
		if transfer.accepted:
			active_container.take_all_items()
			last_feedback = "获得 %d 组物资" % pending_items.size()
		else:
			last_feedback = _reason_text(transfer.reason)
		active_container.close()
		active_container = null


func _handle_extraction(delta: float) -> void:
	var interacting := Input.is_action_pressed("interact")
	if active_zone == null:
		active_zone = _nearby_extraction_zone()
	if active_zone == null:
		return
	var inside: bool = player.global_position.distance_to(active_zone.global_position) <= 2.8
	if not interacting or not inside:
		if active_zone.active:
			active_zone.advance(0.0, false)
		active_zone = null
		return
	if not active_zone.active:
		var has_fuse := _has_item(&"quest_fuse")
		var begin: Dictionary = active_zone.begin(not player.health_state.is_dead, has_fuse)
		if not begin.accepted:
			last_feedback = _reason_text(begin.reason)
			active_zone = null
			return
	var result: Dictionary = active_zone.advance(delta, true)
	if result.state == &"extracting":
		last_feedback = "撤离中 %d%%" % roundi(float(result.progress) * 100.0)
	elif result.state == &"complete":
		last_feedback = "撤离成功，带出 %d 组物资" % carried_items.size()
		player.set_physics_process(false)
	elif result.state == &"failed":
		last_feedback = "撤离失败"


func _nearest_container():
	var nearest
	var nearest_distance := 1.81
	for container in interactables.get_children():
		if container.contents_taken:
			continue
		var distance: float = player.global_position.distance_to(container.global_position)
		if distance < nearest_distance:
			nearest = container
			nearest_distance = distance
	return nearest


func _nearby_extraction_zone():
	for zone in [extraction_west, extraction_tunnel]:
		if player.global_position.distance_to(zone.global_position) <= 2.8:
			return zone
	return null


func _has_item(definition_id: StringName) -> bool:
	for item: Dictionary in carried_items:
		if item.get("definition_id", &"") == definition_id:
			return true
	return false


func _update_status() -> void:
	if status_label == null:
		return
	status_label.text = "生命 %d  护甲 %d  弹匣 %d/%d  背包 %d/24  剩余 %02d:%02d\n%s" % [
		roundi(player.health_state.health),
		roundi(player.health_state.armor),
		player.weapon.current_ammo,
		player.reserve_ammo,
		carried_items.size(),
		floori(maxf(0.0, raid_state.duration - raid_state.elapsed) / 60.0),
		floori(maxf(0.0, raid_state.duration - raid_state.elapsed)) % 60,
		last_feedback,
	]


func _reason_text(reason: StringName) -> String:
	match reason:
		&"backpack_full":
			return "背包已满"
		&"missing_required_item":
			return "排水隧道需要保险丝"
		&"out_of_range":
			return "距离太远"
		&"actor_dead":
			return "死亡状态无法操作"
		_:
			return "当前无法操作"


func _stop_raid_actors() -> void:
	if actors_stopped:
		return
	actors_stopped = true
	player.set_raid_active(false)
	for enemy in dynamic_actors.get_children():
		if enemy.has_method("set_raid_active"):
			enemy.set_raid_active(false)


func _create_materials() -> void:
	materials = {
		"road": _material(Color(0.25, 0.25, 0.21), 0.96),
		"sand": _material(Color(0.37, 0.31, 0.23), 0.95),
		"rust": _material(Color(0.49, 0.18, 0.1), 0.84, 0.18),
		"rust_dark": _material(Color(0.27, 0.12, 0.09), 0.9, 0.12),
		"steel": _material(Color(0.31, 0.37, 0.36), 0.7, 0.35),
		"charcoal": _material(Color(0.12, 0.14, 0.14), 0.92),
		"teal": _material(Color(0.08, 0.49, 0.46), 0.7, 0.08),
		"cream": _material(Color(0.64, 0.58, 0.43), 0.9),
		"amber": _material(Color(0.9, 0.43, 0.08), 0.75, 0.05),
	}


func _build_paths() -> void:
	var paths := [
		[Vector3(0, 0.12, -16), Vector3(0, 0.08, 34)],
		[Vector3(-15, 0.13, 0), Vector3(30, 0.08, 0)],
		[Vector3(15, 0.13, 9), Vector3(30, 0.08, 0)],
		[Vector3(-15, 0.13, 10), Vector3(30, 0.08, 0)],
	]
	for index: int in range(paths.size()):
		_add_visual_box(
			fixed_geometry,
			"MainPath%02d" % index,
			paths[index][0],
			paths[index][1],
			materials.road
		)


func _build_points_of_interest() -> void:
	_build_warehouse(Vector3(-17, 0, -11))
	_build_clinic(Vector3(2, 0, -15))
	_build_garage(Vector3(18, 0, -7))
	_build_water_tower(Vector3(19, 0, 14))
	_build_checkpoint(Vector3(-18, 0, 15))
	_build_scrap_pit(Vector3(0, 0, 5))


func _build_warehouse(center: Vector3) -> void:
	var poi := _poi_root("Warehouse", center, "旧仓库")
	_add_box(poi, "BackWall", Vector3(0, 2.1, -4), Vector3(12, 4.2, 0.45), materials.rust_dark)
	_add_box(poi, "LeftWall", Vector3(-6, 2.1, 0), Vector3(0.45, 4.2, 8), materials.rust)
	_add_box(poi, "RightWall", Vector3(6, 2.1, 0), Vector3(0.45, 4.2, 8), materials.rust)
	_add_box(poi, "Roof", Vector3(0, 4.35, 0), Vector3(12.4, 0.35, 8.4), materials.steel, false)
	_add_box(poi, "CargoA", Vector3(-2.7, 0.8, 0.8), Vector3(2.5, 1.6, 1.8), materials.cream)
	_add_box(poi, "CargoB", Vector3(2.4, 0.6, -1.3), Vector3(2.2, 1.2, 1.6), materials.teal)


func _build_clinic(center: Vector3) -> void:
	var poi := _poi_root("Clinic", center, "废弃诊所")
	_add_box(poi, "Body", Vector3(0, 1.5, 0), Vector3(8, 3, 6), materials.cream)
	_add_box(poi, "Entrance", Vector3(0, 1.1, 3.05), Vector3(2.4, 2.2, 0.35), materials.teal, false)
	_add_box(poi, "Roof", Vector3(0, 3.2, 0), Vector3(8.5, 0.35, 6.5), materials.steel, false)
	_add_box(poi, "Sign", Vector3(0, 3.85, 2.7), Vector3(2.2, 0.55, 0.18), materials.teal, false)


func _build_garage(center: Vector3) -> void:
	var poi := _poi_root("Garage", center, "拆车车库")
	_add_box(poi, "Back", Vector3(0, 1.7, -3.5), Vector3(10, 3.4, 0.4), materials.charcoal)
	_add_box(poi, "Left", Vector3(-5, 1.7, 0), Vector3(0.4, 3.4, 7), materials.rust)
	_add_box(poi, "Right", Vector3(5, 1.7, 0), Vector3(0.4, 3.4, 7), materials.rust)
	_add_box(poi, "LiftA", Vector3(-2.2, 0.35, 0), Vector3(0.45, 0.7, 4), materials.amber)
	_add_box(poi, "LiftB", Vector3(2.2, 0.35, 0), Vector3(0.45, 0.7, 4), materials.amber)
	_add_box(poi, "Roof", Vector3(0, 3.6, 0), Vector3(10.5, 0.3, 7.4), materials.steel, false)


func _build_water_tower(center: Vector3) -> void:
	var poi := _poi_root("WaterTower", center, "水塔")
	for x: float in [-1.7, 1.7]:
		for z: float in [-1.7, 1.7]:
			_add_box(poi, "Leg_%s_%s" % [x, z], Vector3(x, 2.0, z), Vector3(0.32, 4, 0.32), materials.steel)
	var tank := MeshInstance3D.new()
	tank.name = "Tank"
	var tank_mesh := CylinderMesh.new()
	tank_mesh.top_radius = 2.35
	tank_mesh.bottom_radius = 2.35
	tank_mesh.height = 2.7
	tank_mesh.radial_segments = 12
	tank.mesh = tank_mesh
	tank.material_override = materials.teal
	tank.position = Vector3(0, 5.1, 0)
	poi.add_child(tank)
	_add_box(poi, "Platform", Vector3(0, 3.9, 0), Vector3(5.2, 0.28, 5.2), materials.rust)


func _build_checkpoint(center: Vector3) -> void:
	var poi := _poi_root("Checkpoint", center, "检查站")
	_add_box(poi, "Cabin", Vector3(0, 1.3, 0), Vector3(4.4, 2.6, 4), materials.steel)
	_add_box(poi, "Window", Vector3(0, 1.6, 2.05), Vector3(2.2, 0.75, 0.15), materials.teal, false)
	_add_box(poi, "BarrierLeft", Vector3(-4.7, 0.65, 1.8), Vector3(5.2, 0.35, 0.4), materials.amber)
	_add_box(poi, "BarrierRight", Vector3(4.7, 0.65, -1.8), Vector3(5.2, 0.35, 0.4), materials.amber)
	_add_box(poi, "Sandbags", Vector3(0, 0.45, -3.2), Vector3(5, 0.9, 1), materials.cream)


func _build_scrap_pit(center: Vector3) -> void:
	var poi := _poi_root("ScrapPit", center, "废铁坑")
	for index: int in range(10):
		var angle := TAU * index / 10.0
		var radius := 3.5 + float(index % 3) * 0.45
		var size := Vector3(1.5 + (index % 2), 1.0 + (index % 3) * 0.5, 1.2)
		_add_box(
			poi,
			"Scrap%02d" % index,
			Vector3(cos(angle) * radius, size.y * 0.5, sin(angle) * radius),
			size,
			materials.rust if index % 2 == 0 else materials.steel
		)
	_add_visual_box(poi, "PitFloor", Vector3(0, 0.04, 0), Vector3(8, 0.08, 5), materials.charcoal)


func _build_seeded_decorations() -> void:
	var file := FileAccess.open("res://content/maps/scrapyard_layout.json", FileAccess.READ)
	if file == null:
		return
	var layout: Dictionary = JSON.parse_string(file.get_as_text())
	var seeded_layout: Dictionary = SeedLayoutScript.generate(layout, raid_seed)
	for decoration: Dictionary in seeded_layout.decorations:
		var slot: Array = decoration.position
		var height: float = decoration.height
		var footprint: Array = decoration.size
		var size := Vector3(float(footprint[0]), height, float(footprint[1]))
		_add_box(
			fixed_geometry,
			"Decor%02d" % int(decoration.slot_index),
			Vector3(float(slot[0]), height * 0.5, float(slot[1])),
			size,
			materials.rust_dark if int(decoration.variant) == 0 else materials.steel
		)


func _spawn_containers() -> void:
	var markers: Array = seeded_spawn_plan().container_markers
	var table := load("res://content/loot_tables/loot_tools.tres")
	for index: int in range(markers.size()):
		var marker: Array = markers[index]
		var container = ContainerScene.instantiate()
		container.name = "Container%02d" % index
		container.position = Vector3(float(marker[0]), 0.1, float(marker[1]))
		container.configure("scrapyard-container-%02d" % index, raid_seed, table, 0.8 + index * 0.12)
		interactables.add_child(container)


func _spawn_enemies() -> void:
	var markers: Array = seeded_spawn_plan().enemy_markers
	for index: int in range(markers.size()):
		var marker: Array = markers[index]
		var enemy = EnemyScene.instantiate()
		enemy.name = "Enemy%02d" % index
		enemy.position = Vector3(float(marker[0]), 0.1, float(marker[1]))
		enemy.rotation.y = index * 0.7
		dynamic_actors.add_child(enemy)


func _poi_root(node_name: String, position: Vector3, display_name: String) -> Node3D:
	var root := Node3D.new()
	root.name = node_name
	root.position = position
	fixed_geometry.add_child(root)
	var label := Label3D.new()
	label.name = "Label"
	label.text = display_name
	label.position = Vector3(0, 5.8, 0)
	label.font_size = 34
	label.outline_size = 8
	label.modulate = Color(0.86, 0.89, 0.82)
	root.add_child(label)
	return root


func _add_box(
	parent: Node3D,
	node_name: String,
	position: Vector3,
	size: Vector3,
	material: Material,
	with_collision := true
) -> Node3D:
	if not with_collision:
		return _add_visual_box(parent, node_name, position, size, material)
	var body := StaticBody3D.new()
	body.name = node_name
	body.position = position
	body.collision_layer = 1
	var mesh_instance := MeshInstance3D.new()
	var mesh := BoxMesh.new()
	mesh.size = size
	mesh_instance.mesh = mesh
	mesh_instance.material_override = material
	body.add_child(mesh_instance)
	var collision := CollisionShape3D.new()
	var shape := BoxShape3D.new()
	shape.size = size
	collision.shape = shape
	body.add_child(collision)
	parent.add_child(body)
	return body


func _add_visual_box(
	parent: Node3D,
	node_name: String,
	position: Vector3,
	size: Vector3,
	material: Material
) -> Node3D:
	var mesh_instance := MeshInstance3D.new()
	mesh_instance.name = node_name
	mesh_instance.position = position
	var mesh := BoxMesh.new()
	mesh.size = size
	mesh_instance.mesh = mesh
	mesh_instance.material_override = material
	parent.add_child(mesh_instance)
	return mesh_instance


func _material(color: Color, roughness: float, metallic := 0.0) -> StandardMaterial3D:
	var material := StandardMaterial3D.new()
	material.albedo_color = color
	material.roughness = roughness
	material.metallic = metallic
	return material
