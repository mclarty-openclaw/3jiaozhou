class_name ScrapyardController
extends Node3D

const EnemyScene = preload("res://scenes/characters/enemies/enemy_base.tscn")
const ContainerScene = preload("res://scenes/interactables/searchable_container.tscn")
const RaidStateScript = preload("res://src/domain/raid/raid_state.gd")
const SeedLayoutScript = preload("res://src/domain/map/scrapyard_seed_layout.gd")
const DirectionIndicatorScript = preload("res://src/ui/audio_direction_indicator.gd")
const GridInventoryScript = preload("res://src/domain/inventory/grid_inventory.gd")
const ItemInstanceScript = preload("res://src/domain/inventory/item_instance.gd")
const TutorialFlowScript = preload("res://src/gameplay/tutorial/tutorial_flow.gd")
const APPROVED_DECORATION_PATHS := [
	"res://assets/generated/approved/models/environment_module/env_cover_01.tscn",
	"res://assets/generated/approved/models/environment_module/env_cover_02.tscn",
	"res://assets/generated/approved/models/environment_module/env_cover_03.tscn",
	"res://assets/generated/approved/models/environment_module/env_cover_04.tscn",
	"res://assets/generated/approved/models/environment_module/env_cover_05.tscn",
	"res://assets/generated/approved/models/environment_module/env_cover_06.tscn",
	"res://assets/generated/approved/models/environment_module/env_cover_07.tscn",
	"res://assets/generated/approved/models/environment_module/env_cover_08.tscn",
	"res://assets/generated/approved/models/environment_module/env_cover_09.tscn",
	"res://assets/generated/approved/models/environment_module/env_cover_10.tscn",
	"res://assets/generated/approved/models/environment_module/env_cover_11.tscn",
	"res://assets/generated/approved/models/environment_module/env_cover_12.tscn",
]
const ENEMY_PROTOTYPE_IDS := [
	&"enemy_rummager",
	&"enemy_gunner",
	&"enemy_guard",
	&"enemy_hound",
	&"enemy_foreman",
]

@export var raid_seed := 230331

var raid_state = RaidStateScript.new()
var materials: Dictionary = {}
var carried_items: Array = []
var last_feedback := "进入旧货场，搜索物资并撤离"
var active_container
var active_zone
var actors_stopped := false
var result_shown := false
var backpack_inventory = GridInventoryScript.new()
var raid_session: Node
var checkpoint_elapsed := 0.0
var resumed_elapsed := 0.0
var tutorial = TutorialFlowScript.new()
var tutorial_start_position := Vector3.ZERO
var current_interior_id: StringName = &""
var building_transitioning := false

@onready var fixed_geometry: Node3D = $FixedGeometry
@onready var dynamic_actors: Node3D = $DynamicActors
@onready var interactables: Node3D = $Interactables
@onready var extraction_west = $ExtractionWest
@onready var extraction_tunnel = $ExtractionTunnel
@onready var player = $Player
@onready var navigation_region: NavigationRegion3D = $NavigationRegion3D
@onready var hud = $HUD
@onready var inventory_screen = $InventoryScreen
@onready var raid_result_screen = $RaidResultScreen
@onready var pickup_sfx: AudioStreamPlayer = $PickupSFX
@onready var extraction_start_sfx: AudioStreamPlayer = $ExtractionStartSFX
@onready var extraction_success_sfx: AudioStreamPlayer = $ExtractionSuccessSFX
@onready var extraction_failure_sfx: AudioStreamPlayer = $ExtractionFailureSFX
@onready var combat_music: AudioStreamPlayer = $CombatMusic
@onready var remaster_environment: RemasterEnvironment = $RemasterEnvironment
@onready var scrapyard_wind: AudioStreamPlayer = $ScrapyardWind
@onready var clinic_interior: ClinicInterior = $ClinicInterior
@onready var clinic_exterior_portal: BuildingPortal = $ClinicExteriorPortal
@onready var clinic_exit_portal: BuildingPortal = $ClinicInterior/ExitPortal
@onready var interior_transition: ColorRect = $InteriorTransition/Fade
@onready var world_environment: WorldEnvironment = $WorldEnvironment


func _ready() -> void:
	raid_session = get_tree().get_first_node_in_group("app_state_machine")
	if raid_session != null and raid_session.has_method("is_tutorial_complete"):
		tutorial.restore_completed(raid_session.is_tutorial_complete())
	_restore_or_create_snapshot()
	_create_materials()
	_build_paths()
	_build_points_of_interest()
	_build_seeded_decorations()
	remaster_environment.hide_legacy_visuals($Ground/Mesh, fixed_geometry)
	_assign_navigation_mesh()
	_spawn_containers()
	_spawn_enemies()
	clinic_interior.configure_for_raid(raid_seed)
	clinic_interior.set_interior_active(false)
	clinic_exterior_portal.transition_requested.connect(_on_building_transition_requested)
	clinic_exit_portal.transition_requested.connect(_on_building_transition_requested)
	raid_state.start(900.0)
	raid_state.elapsed = clampf(resumed_elapsed, 0.0, raid_state.duration)
	player.damaged_from.connect(_on_player_damaged_from)
	player.hit_confirmed.connect(_on_player_hit_confirmed)
	raid_result_screen.return_requested.connect(_on_return_to_base_requested)
	raid_result_screen.retry_requested.connect(_on_retry_settlement_requested)
	extraction_west.configure(raid_state, 10.0)
	extraction_tunnel.configure(raid_state, 6.0, &"mat_fuse")
	backpack_inventory = _build_backpack_inventory(carried_items)
	inventory_screen.configure(backpack_inventory, backpack_inventory)
	tutorial_start_position = player.global_position
	_update_status()


func _assign_navigation_mesh() -> void:
	var file := FileAccess.open("res://content/maps/scrapyard_layout.json", FileAccess.READ)
	if file == null:
		return
	var layout: Dictionary = JSON.parse_string(file.get_as_text())
	navigation_region.navigation_mesh = SeedLayoutScript.build_navigation_mesh(layout, raid_seed)


func _process(delta: float) -> void:
	if raid_state.is_terminal():
		_stop_raid_actors()
		_show_raid_result()
		_update_status()
		return
	raid_state.advance_time(delta)
	if raid_state.is_terminal():
		last_feedback = "本局时间耗尽"
		_stop_raid_actors()
		_show_raid_result()
		_update_status()
		return
	if player.health_state.is_dead:
		raid_state.die()
		last_feedback = "灰尾倒下，本局仅保留安全箱物品"
		_stop_raid_actors()
		_show_raid_result()
		_update_status()
		return
	var building_interaction_active := _handle_building_interaction()
	if not building_interaction_active:
		_handle_container_interaction(delta)
		_handle_extraction(delta)
	_update_combat_music()
	if not tutorial.is_complete() and player.global_position.distance_to(tutorial_start_position) >= 2.0:
		tutorial.record_event(&"movement_completed")
	checkpoint_elapsed += delta
	if checkpoint_elapsed >= 5.0:
		checkpoint_elapsed = 0.0
		_checkpoint_raid()
	if raid_state.is_terminal():
		_stop_raid_actors()
		_show_raid_result()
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
	var candidate: Array = carried_items.duplicate(true)
	candidate.append_array(items.duplicate(true))
	var packed = _build_backpack_inventory(candidate)
	if packed == null:
		return {"accepted": false, "reason": &"backpack_full"}
	carried_items = candidate
	backpack_inventory = packed
	if inventory_screen != null:
		inventory_screen.configure(backpack_inventory, backpack_inventory)
	_checkpoint_raid()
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


func enemy_prototype_id(index: int) -> StringName:
	return ENEMY_PROTOTYPE_IDS[posmod(index, ENEMY_PROTOTYPE_IDS.size())]


func _handle_building_interaction() -> bool:
	if building_transitioning:
		return true
	var portal: BuildingPortal = _active_building_portal()
	if portal == null or not portal.can_interact(player.global_position):
		return false
	last_feedback = portal.interaction_prompt()
	if Input.is_action_just_pressed("interact"):
		portal.request_transition(player.global_position)
	return true


func _active_building_portal() -> BuildingPortal:
	if current_interior_id == &"clinic":
		return clinic_exit_portal
	if current_interior_id == &"":
		return clinic_exterior_portal
	return null


func request_building_transition(interior_id: StringName, entering: bool) -> Dictionary:
	if building_transitioning or raid_state.is_terminal() or player.health_state.is_dead:
		return {"accepted": false, "reason": &"unavailable"}
	if interior_id != &"clinic" or entering == (current_interior_id == &"clinic"):
		return {"accepted": false, "reason": &"invalid_transition"}
	var portal: BuildingPortal = clinic_exterior_portal if entering else clinic_exit_portal
	if not portal.begin_open():
		return {"accepted": false, "reason": &"door_busy"}
	building_transitioning = true
	player.set_raid_active(false)
	if active_container != null and active_container.is_searching:
		active_container.cancel_search()
	active_container = null
	_run_building_transition(interior_id, entering, portal)
	return {"accepted": true, "reason": &"ok"}


func _run_building_transition(
	interior_id: StringName,
	entering: bool,
	portal: BuildingPortal
) -> void:
	if entering:
		_fade_clinic_roof(0.0, 0.28)
	await get_tree().create_timer(0.24).timeout
	if not can_continue_building_transition(raid_state.is_terminal(), player.health_state.is_dead):
		_abort_building_transition(portal)
		return
	await _fade_transition(1.0, 0.14)
	if not can_continue_building_transition(raid_state.is_terminal(), player.health_state.is_dead):
		_abort_building_transition(portal)
		return
	if entering:
		enter_building_now(interior_id)
	else:
		exit_building_now(interior_id)
	await get_tree().process_frame
	await _fade_transition(0.0, 0.18)
	portal.finish_transition()
	if entering:
		clinic_exit_portal.close_door()
	else:
		clinic_exterior_portal.close_door()
	building_transitioning = false
	player.set_raid_active(
		can_continue_building_transition(raid_state.is_terminal(), player.health_state.is_dead)
	)
	last_feedback = "已进入废弃诊所，搜索医疗物资" if entering else "已离开废弃诊所"


func can_continue_building_transition(raid_terminal: bool, player_dead: bool) -> bool:
	return not raid_terminal and not player_dead


func _abort_building_transition(portal: BuildingPortal) -> void:
	portal.close_door()
	building_transitioning = false
	interior_transition.modulate.a = 0.0
	var clinic_art := remaster_environment.get_node_or_null("Landmarks/Clinic") as Sprite3D
	if clinic_art != null:
		clinic_art.modulate.a = 1.0
	player.set_raid_active(false)


func enter_building_now(interior_id: StringName) -> Dictionary:
	if interior_id != &"clinic" or current_interior_id != &"":
		return {"accepted": false, "reason": &"invalid_transition"}
	current_interior_id = interior_id
	_set_outdoor_active(false)
	clinic_interior.set_interior_active(true)
	player.global_position = clinic_interior.to_global(clinic_interior.get_node("EntryMarker").position)
	player.cancel_click_movement()
	return {"accepted": true, "reason": &"ok"}


func exit_building_now(interior_id: StringName) -> Dictionary:
	if interior_id != &"clinic" or current_interior_id != interior_id:
		return {"accepted": false, "reason": &"invalid_transition"}
	clinic_interior.set_interior_active(false)
	current_interior_id = &""
	_set_outdoor_active(true)
	player.global_position = Vector3(2.0, 0.1, -10.55)
	player.cancel_click_movement()
	var clinic_art := remaster_environment.get_node_or_null("Landmarks/Clinic") as Sprite3D
	if clinic_art != null:
		clinic_art.modulate.a = 1.0
	return {"accepted": true, "reason": &"ok"}


func capture_raid_continuity() -> Dictionary:
	return {
		"health": player.health_state.health,
		"armor": player.health_state.armor,
		"ammo": player.weapon.current_ammo,
		"reserve": player.reserve_ammo,
		"elapsed": raid_state.elapsed,
		"carried_items": JSON.stringify(_serialized_carried_items()),
	}


func _set_outdoor_active(active: bool) -> void:
	fixed_geometry.visible = active
	remaster_environment.visible = active
	dynamic_actors.visible = active
	dynamic_actors.process_mode = Node.PROCESS_MODE_INHERIT if active else Node.PROCESS_MODE_DISABLED
	interactables.visible = active
	interactables.process_mode = Node.PROCESS_MODE_INHERIT if active else Node.PROCESS_MODE_DISABLED
	extraction_west.visible = active
	extraction_tunnel.visible = active
	navigation_region.enabled = active
	clinic_exterior_portal.visible = active
	scrapyard_wind.volume_db = -21.0 if active else -60.0
	if world_environment.environment != null:
		world_environment.environment.fog_enabled = active
		world_environment.environment.background_color = (
			Color(0.075, 0.09, 0.095) if active else Color(0.025, 0.045, 0.043)
		)


func _fade_transition(target_alpha: float, duration: float) -> void:
	var tween := create_tween()
	tween.set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	tween.tween_property(interior_transition, "modulate:a", target_alpha, duration)
	await tween.finished


func _fade_clinic_roof(target_alpha: float, duration: float) -> void:
	var clinic_art := remaster_environment.get_node_or_null("Landmarks/Clinic") as Sprite3D
	if clinic_art == null:
		return
	var tween := create_tween()
	tween.set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	tween.tween_property(clinic_art, "modulate:a", target_alpha, duration)


func _on_building_transition_requested(interior_id: StringName, entering: bool) -> void:
	request_building_transition(interior_id, entering)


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
			var clinic_marker := active_container.get_node_or_null("ClinicLootMarker") as Sprite3D
			if clinic_marker != null:
				clinic_marker.visible = false
			last_feedback = "获得 %d 组物资" % pending_items.size()
			pickup_sfx.play()
			get_tree().call_group("gameplay_vfx", "burst", &"vfx_pickup", active_container.global_position + Vector3.UP)
			tutorial.record_event(&"loot_collected")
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
		var has_fuse := _has_item(&"mat_fuse")
		var begin: Dictionary = active_zone.begin(not player.health_state.is_dead, has_fuse)
		if not begin.accepted:
			last_feedback = _reason_text(begin.reason)
			extraction_failure_sfx.play()
			active_zone = null
			return
		extraction_start_sfx.play()
		get_tree().call_group("gameplay_vfx", "burst", &"vfx_extract", active_zone.global_position + Vector3.UP * 0.2)
	var result: Dictionary = active_zone.advance(delta, true)
	if result.state == &"extracting":
		last_feedback = "撤离中 %d%%" % roundi(float(result.progress) * 100.0)
	elif result.state == &"complete":
		last_feedback = "撤离成功，带出 %d 组物资" % carried_items.size()
		extraction_success_sfx.play()
		get_tree().call_group("gameplay_vfx", "burst", &"vfx_sparks", active_zone.global_position + Vector3.UP)
		if tutorial.record_event(&"extraction_completed") and raid_session != null:
			raid_session.complete_tutorial()
		player.set_physics_process(false)
	elif result.state == &"failed":
		last_feedback = "撤离失败"
		extraction_failure_sfx.play()


func _nearest_container():
	var nearest
	var nearest_distance := 1.81
	var container_root: Node = clinic_interior.containers if current_interior_id == &"clinic" else interactables
	for container in container_root.get_children():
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


func _update_combat_music() -> void:
	var engaged := false
	if current_interior_id == &"":
		for enemy in dynamic_actors.get_children():
			if enemy.get("state") == &"ENGAGE":
				engaged = true
				break
	combat_music.volume_db = move_toward(combat_music.volume_db, -20.0 if engaged else -80.0, 1.5)


func _has_item(definition_id: StringName) -> bool:
	for item: Dictionary in carried_items:
		if item.get("definition_id", &"") == definition_id:
			return true
	return false


func _update_status() -> void:
	if hud == null:
		return
	var objective := "1–4 切换武器 · 撤往西门，或携保险丝进入排水隧道"
	if current_interior_id == &"clinic":
		objective = "搜索废弃诊所 · 回到南侧门离开"
	var prompt := tutorial.current_prompt() if not tutorial.is_complete() else last_feedback
	var portal: BuildingPortal = _active_building_portal()
	if portal != null and portal.can_interact(player.global_position):
		prompt = portal.interaction_prompt()
	hud.present({
		"health": roundi(player.health_state.health),
		"armor": roundi(player.health_state.armor),
		"ammo": player.weapon.current_ammo,
		"reserve": player.reserve_ammo,
		"weight": _carried_weight(),
		"time": floori(maxf(0.0, raid_state.duration - raid_state.elapsed)),
		"objective": objective,
		"prompt": prompt,
	})


func _show_raid_result() -> void:
	if result_shown or raid_result_screen == null:
		return
	result_shown = true
	if inventory_screen.visible:
		inventory_screen.set_open(false)
	var retained := carried_items.size() if raid_state.state == &"SUCCESS" else 0
	var destroyed := carried_items.size() - retained
	if raid_session != null:
		var settlement: Dictionary = raid_session.settle_raid(raid_state.state, _serialized_carried_items(), [])
		if settlement.accepted:
			retained = int(settlement.retained)
			destroyed = int(settlement.destroyed)
		else:
			last_feedback = "结算存档失败：%s" % String(settlement.reason)
			raid_result_screen.show_save_failure(settlement.reason)
			return
	raid_result_screen.show_result(
		raid_state.state,
		retained,
		destroyed,
		floori(raid_state.elapsed)
	)


func _carried_weight() -> float:
	return backpack_inventory.total_weight() if backpack_inventory != null else 0.0


func _build_backpack_inventory(items: Array):
	var definitions: Dictionary = {}
	for item: Dictionary in items:
		var definition_id: StringName = item.get("definition_id", &"")
		if String(definition_id).is_empty():
			return null
		var resource_path := "res://content/items/%s.tres" % String(definition_id)
		var definition := load(resource_path) if ResourceLoader.exists(resource_path) else null
		definitions[definition_id] = {
			"grid_size": definition.grid_size if definition != null else Vector2i.ONE,
			"unit_weight": definition.unit_weight if definition != null else 0.5,
			"stack_limit": definition.stack_limit if definition != null else 99,
		}
	var inventory = GridInventoryScript.new()
	inventory.configure(Vector2i(6, 4), definitions, 20.0, 30.0)
	for item_data: Dictionary in items:
		var item = ItemInstanceScript.new()
		item.configure(
			String(item_data.get("instance_id", "")),
			item_data.get("definition_id", &""),
			int(item_data.get("stack_count", 1)),
			item_data.get("runtime_data", {})
		)
		var placed := false
		if item_data.has("grid_position"):
			var saved_position := _grid_position(item_data.grid_position)
			placed = inventory.add_item(item, saved_position).accepted
		elif backpack_inventory != null and backpack_inventory.has_instance(item.instance_id):
			var previous_position: Vector2i = backpack_inventory.get_position(item.instance_id)
			placed = inventory.add_item(item, previous_position).accepted
		for y: int in range(inventory.grid_size.y):
			if placed:
				break
			for x: int in range(inventory.grid_size.x):
				var result: Dictionary = inventory.add_item(item, Vector2i(x, y))
				if result.accepted:
					placed = true
					break
			if placed:
				break
		if not placed:
			return null
	return inventory


func _restore_or_create_snapshot() -> void:
	if raid_session == null:
		return
	var snapshot: Dictionary = raid_session.get_or_create_raid_snapshot(raid_seed)
	if not snapshot.accepted:
		last_feedback = "单局存档不可用：%s" % String(snapshot.reason)
		return
	var data: Dictionary = snapshot.data
	raid_seed = int(data.get("raid_seed", raid_seed))
	resumed_elapsed = float(data.get("elapsed", 0.0))
	carried_items = data.get("carried_items", []).duplicate(true)
	if snapshot.reason == &"resumed" and resumed_elapsed > 0.0:
		last_feedback = "已恢复未完成的旧货场行动"


func _checkpoint_raid() -> void:
	if raid_session == null or raid_state.is_terminal():
		return
	var result: Dictionary = raid_session.update_raid_snapshot(
		raid_seed,
		raid_state.elapsed,
		_serialized_carried_items(),
		[]
	)
	if not result.accepted:
		last_feedback = "单局检查点保存失败：%s" % String(result.reason)


func _serialized_carried_items() -> Array:
	var serialized: Array = carried_items.duplicate(true)
	for item: Dictionary in serialized:
		var instance_id := String(item.get("instance_id", ""))
		if backpack_inventory != null and backpack_inventory.has_instance(instance_id):
			var position: Vector2i = backpack_inventory.get_position(instance_id)
			item["grid_position"] = [position.x, position.y]
	return serialized


func _grid_position(value: Variant) -> Vector2i:
	if value is Vector2i:
		return value
	if value is Array and value.size() >= 2:
		return Vector2i(int(value[0]), int(value[1]))
	return Vector2i.ZERO


func _on_return_to_base_requested() -> void:
	get_tree().call_group("app_state_machine", "request_transition", &"BASE")


func _on_retry_settlement_requested() -> void:
	result_shown = false
	_show_raid_result()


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
		[Vector3(0, 0.12, -6), Vector3(5, 0.08, 38)],
		[Vector3(-15, 0.13, 0), Vector3(30, 0.08, 5)],
		[Vector3(15, 0.13, 9), Vector3(30, 0.08, 4)],
		[Vector3(-15, 0.13, 10), Vector3(30, 0.08, 4)],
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
	_add_approved_landmark(poi, "landmark_warehouse")
	_add_box(poi, "BackWall", Vector3(0, 2.1, -4), Vector3(12, 4.2, 0.45), materials.rust_dark)
	_add_box(poi, "LeftWall", Vector3(-6, 2.1, 0), Vector3(0.45, 4.2, 8), materials.rust)
	_add_box(poi, "RightWall", Vector3(6, 2.1, 0), Vector3(0.45, 4.2, 8), materials.rust)
	_add_box(poi, "Roof", Vector3(0, 4.35, 0), Vector3(12.4, 0.35, 8.4), materials.steel, false)
	_add_box(poi, "CargoA", Vector3(-2.7, 0.8, 0.8), Vector3(2.5, 1.6, 1.8), materials.cream)
	_add_box(poi, "CargoB", Vector3(2.4, 0.6, -1.3), Vector3(2.2, 1.2, 1.6), materials.teal)


func _build_clinic(center: Vector3) -> void:
	var poi := _poi_root("Clinic", center, "废弃诊所")
	_add_approved_landmark(poi, "landmark_clinic")
	_add_box(poi, "BackWall", Vector3(0, 1.5, -3), Vector3(8, 3, 0.35), materials.cream)
	_add_box(poi, "LeftWall", Vector3(-4, 1.5, 0), Vector3(0.35, 3, 6), materials.cream)
	_add_box(poi, "RightWall", Vector3(4, 1.5, 0), Vector3(0.35, 3, 6), materials.cream)
	_add_box(poi, "FrontLeft", Vector3(-2.65, 1.5, 3), Vector3(2.7, 3, 0.35), materials.cream)
	_add_box(poi, "FrontRight", Vector3(2.65, 1.5, 3), Vector3(2.7, 3, 0.35), materials.cream)
	_add_box(poi, "Entrance", Vector3(0, 1.1, 3.05), Vector3(2.4, 2.2, 0.35), materials.teal, false)
	_add_box(poi, "Roof", Vector3(0, 3.2, 0), Vector3(8.5, 0.35, 6.5), materials.steel, false)
	_add_box(poi, "Sign", Vector3(0, 3.85, 2.7), Vector3(2.2, 0.55, 0.18), materials.teal, false)


func _build_garage(center: Vector3) -> void:
	var poi := _poi_root("Garage", center, "拆车车库")
	_add_approved_landmark(poi, "landmark_garage")
	_add_box(poi, "Back", Vector3(0, 1.7, -3.5), Vector3(10, 3.4, 0.4), materials.charcoal)
	_add_box(poi, "Left", Vector3(-5, 1.7, 0), Vector3(0.4, 3.4, 7), materials.rust)
	_add_box(poi, "Right", Vector3(5, 1.7, 0), Vector3(0.4, 3.4, 7), materials.rust)
	_add_box(poi, "LiftA", Vector3(-2.2, 0.35, 0), Vector3(0.45, 0.7, 4), materials.amber)
	_add_box(poi, "LiftB", Vector3(2.2, 0.35, 0), Vector3(0.45, 0.7, 4), materials.amber)
	_add_box(poi, "Roof", Vector3(0, 3.6, 0), Vector3(10.5, 0.3, 7.4), materials.steel, false)


func _build_water_tower(center: Vector3) -> void:
	var poi := _poi_root("WaterTower", center, "水塔")
	_add_approved_landmark(poi, "landmark_watertower")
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
	_add_approved_landmark(poi, "landmark_checkpoint")
	_add_box(poi, "Cabin", Vector3(0, 1.3, 0), Vector3(4.4, 2.6, 4), materials.steel)
	_add_box(poi, "Window", Vector3(0, 1.6, 2.05), Vector3(2.2, 0.75, 0.15), materials.teal, false)
	_add_box(poi, "BarrierLeft", Vector3(-4.7, 0.65, 1.8), Vector3(5.2, 0.35, 0.4), materials.amber)
	_add_box(poi, "BarrierRight", Vector3(4.7, 0.65, -1.8), Vector3(5.2, 0.35, 0.4), materials.amber)
	_add_box(poi, "Sandbags", Vector3(0, 0.45, -3.2), Vector3(5, 0.9, 1), materials.cream)


func _build_scrap_pit(center: Vector3) -> void:
	var poi := _poi_root("ScrapPit", center, "废铁坑")
	_add_approved_landmark(poi, "landmark_scrappit")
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
		_add_approved_decoration(
			fixed_geometry,
			"Decor%02d" % int(decoration.slot_index),
			Vector3(float(slot[0]), 0.0, float(slot[1])),
			size,
			APPROVED_DECORATION_PATHS[int(decoration.slot_index) % APPROVED_DECORATION_PATHS.size()],
			int(decoration.variant) * PI * 0.5
		)


func _spawn_containers() -> void:
	var markers: Array = seeded_spawn_plan().container_markers
	var table_ids := ["loot_tools", "loot_medbox", "loot_locker", "loot_crate", "loot_elite"]
	for index: int in range(markers.size()):
		var marker: Array = markers[index]
		var table := load("res://content/loot_tables/%s.tres" % table_ids[index % table_ids.size()])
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
		enemy.configure_prototype(enemy_prototype_id(index))
		enemy.combat_noise.connect(_on_enemy_combat_noise)
		enemy.ranged_shot_fired.connect(_on_enemy_ranged_shot_fired)
		dynamic_actors.add_child(enemy)


func _on_player_damaged_from(source_direction: Vector3) -> void:
	hud.show_damage_feedback(DirectionIndicatorScript.describe(-player.global_transform.basis.z, source_direction, &"damage"))


func _on_player_hit_confirmed(world_position: Vector3) -> void:
	var camera := get_viewport().get_camera_3d()
	if camera == null or camera.is_position_behind(world_position):
		hud.show_hit_confirmation()
	else:
		hud.show_hit_confirmation(camera.unproject_position(world_position))


func _on_enemy_ranged_shot_fired(source_position: Vector3) -> void:
	var source_direction: Vector3 = source_position - player.global_position
	hud.show_incoming_fire(DirectionIndicatorScript.describe(-player.global_transform.basis.z, source_direction, &"incoming"))


func _on_enemy_combat_noise(source_position: Vector3) -> void:
	var source_direction: Vector3 = source_position - player.global_position
	hud.show_direction(DirectionIndicatorScript.describe(-player.global_transform.basis.z, source_direction, &"sound"))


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


func _add_approved_decoration(
	parent: Node3D,
	node_name: String,
	position: Vector3,
	size: Vector3,
	resource_path: String,
	rotation_y: float
) -> Node3D:
	var body := StaticBody3D.new()
	body.name = node_name
	body.position = position
	body.rotation.y = rotation_y
	body.collision_layer = 1
	var packed := load(resource_path) as PackedScene
	if packed != null:
		var visual := packed.instantiate() as Node3D
		visual.name = "ApprovedVisual"
		visual.scale = Vector3(size.x / 1.4, size.y / 1.4, size.z)
		body.add_child(visual)
	var collision := CollisionShape3D.new()
	collision.position.y = size.y * 0.5
	var shape := BoxShape3D.new()
	shape.size = size
	collision.shape = shape
	body.add_child(collision)
	parent.add_child(body)
	return body


func _add_approved_landmark(parent: Node3D, asset_id: String) -> void:
	var path := "res://assets/generated/approved/models/environment_module/%s.tscn" % asset_id
	var packed := load(path) as PackedScene
	if packed == null:
		return
	var visual := packed.instantiate() as Node3D
	visual.name = "ApprovedLandmark"
	visual.scale = Vector3(2.2, 2.2, 2.2)
	parent.add_child(visual)


func _material(color: Color, roughness: float, metallic := 0.0) -> StandardMaterial3D:
	var material := StandardMaterial3D.new()
	material.albedo_color = color
	material.roughness = roughness
	material.metallic = metallic
	return material
