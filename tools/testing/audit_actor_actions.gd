extends SceneTree

const PlayerScene = preload("res://scenes/characters/player/player.tscn")
const EnemyScene = preload("res://scenes/characters/enemies/enemy_base.tscn")
const TargetDummyScript = preload("res://src/gameplay/characters/target_dummy.gd")
const DamageServiceScript = preload("res://src/combat/damage_service.gd")
const REPORT_PATH := "res://assets/generated/approved/review/actor_actions_audit.json"

var failures: Array[String] = []
var queried_target: Object


func _init() -> void:
	call_deferred("_run")


func _run() -> void:
	var world := Node3D.new()
	root.add_child(world)
	var player = PlayerScene.instantiate()
	world.add_child(player)
	player.set_physics_process(false)
	player.remaster_sprite.set_process(false)
	var player_report := _audit_player(player)

	var ranged_enemy = EnemyScene.instantiate()
	ranged_enemy.configure_prototype(&"enemy_gunner")
	world.add_child(ranged_enemy)
	ranged_enemy.set_physics_process(false)
	ranged_enemy.remaster_sprite.set_process(false)
	var enemy_report := _audit_ranged_enemy(ranged_enemy)

	var hound = EnemyScene.instantiate()
	hound.configure_prototype(&"enemy_hound")
	world.add_child(hound)
	hound.set_physics_process(false)
	hound.remaster_sprite.set_process(false)
	var hound_report := _audit_hound(hound)

	_stop_audio(world)
	root.remove_child(world)
	world.free()
	await process_frame
	_finish({
		"godot_version": Engine.get_version_info().string,
		"player": player_report,
		"ranged_enemy": enemy_report,
		"hound": hound_report,
		"failures": failures,
	})


func _audit_player(player) -> Dictionary:
	player.remaster_sprite.set_directional_asset_key("player_pistol")
	player.velocity = Vector3(1.0, 0.0, 0.0)
	player._update_movement_animation(false)
	var walk_paths := _sample_paths(player.remaster_sprite, 4, 0.13)
	_assert_unique_paths("player walk", walk_paths, 3)
	player._update_movement_animation(true)
	if player.remaster_sprite.visible_animation_state() != &"run":
		_fail("player sprint did not select the visible run state")

	var ammo_before: int = player.weapon.current_ammo
	player.current_intent.wants_fire = true
	player.current_intent.wants_reload = false
	player.current_intent.aim_world = Vector3(0.0, 1.0, -6.0)
	player._process_combat()
	var fire_path: String = player.remaster_sprite.visible_frame_path()
	if player.weapon.current_ammo >= ammo_before or not fire_path.ends_with("south_action.png"):
		_fail("authoritative player fire did not drive its directional recoil frame")
	var ammo_consumed: int = ammo_before - int(player.weapon.current_ammo)
	player.remaster_sprite._process(0.2)
	player.current_intent.wants_fire = false
	player.current_intent.wants_reload = true
	player._process_combat()
	var reload_path: String = player.remaster_sprite.visible_frame_path()
	if not reload_path.ends_with("south_reload.png"):
		_fail("authoritative player reload did not drive its directional hand pose")
	return {
		"walk_paths": walk_paths,
		"fire_path": fire_path,
		"reload_path": reload_path,
		"ammo_consumed": ammo_consumed,
	}


func _audit_ranged_enemy(enemy) -> Dictionary:
	queried_target = TargetDummyScript.new()
	enemy.acquire_target(Vector3.FORWARD)
	var result: Dictionary = enemy.request_attack(10.0, Vector3.FORWARD, Callable(self, "_query_target"))
	var fire_path: String = enemy.remaster_sprite.visible_frame_path()
	if not result.accepted or not fire_path.ends_with("south_action.png"):
		_fail("authoritative ranged-enemy fire did not drive its recoil frame")
	enemy.remaster_sprite._process(0.2)
	enemy.weapon.current_ammo = 0
	var empty_result: Dictionary = enemy.request_attack(20.0, Vector3.FORWARD, Callable(self, "_query_target"))
	var reload_path: String = enemy.remaster_sprite.visible_frame_path()
	if empty_result.reason != &"empty" or not reload_path.ends_with("south_reload.png"):
		_fail("empty ranged enemy did not trigger its visible reload frame")
	queried_target.free()
	queried_target = null
	return {
		"fire_path": fire_path,
		"reload_path": reload_path,
		"fire_accepted": result.accepted,
	}


func _audit_hound(hound) -> Dictionary:
	var target = TargetDummyScript.new()
	var result: Dictionary = hound.request_melee_attack(10.0, target, 1.0)
	var windup_path: String = hound.remaster_sprite.visible_frame_path()
	hound.remaster_sprite._process(hound.remaster_sprite.action_duration * 0.3)
	var follow_through_path: String = hound.remaster_sprite.visible_frame_path()
	if not result.accepted or not windup_path.ends_with("south_action.png"):
		_fail("hound melee did not begin on its directional lunge frame")
	if not follow_through_path.ends_with("south_reload.png"):
		_fail("hound melee did not advance to its directional follow-through frame")
	var hit_result: Dictionary = DamageServiceScript.apply_damage(hound.health_state, 1.0, 0.0)
	hound.receive_damage_result({"damage": 1.0}, hit_result)
	if hound.remaster_sprite.visible_animation_state() != &"hit":
		_fail("hound damage did not override the visible action with hit feedback")
	var lethal: Dictionary = DamageServiceScript.apply_damage(hound.health_state, 999.0, 0.0)
	hound.receive_damage_result({"damage": 999.0}, lethal)
	if hound.remaster_sprite.visible_animation_state() != &"death":
		_fail("hound lethal damage did not enter the visible death state")
	target.free()
	return {
		"windup_path": windup_path,
		"follow_through_path": follow_through_path,
		"hit_state": "hit",
		"death_state": String(hound.remaster_sprite.visible_animation_state()),
	}


func _sample_paths(presenter, sample_count: int, delta: float) -> Array[String]:
	var paths: Array[String] = []
	for _index: int in range(sample_count):
		presenter._process(delta)
		paths.append(presenter.visible_frame_path())
	return paths


func _assert_unique_paths(label: String, paths: Array[String], minimum_count: int) -> void:
	var unique := {}
	for path: String in paths:
		unique[path] = true
	if unique.size() < minimum_count:
		_fail("%s sampled %d unique textures; expected at least %d" % [label, unique.size(), minimum_count])


func _query_target(_direction: Vector3) -> Dictionary:
	return {"collider": queried_target, "position": Vector3.FORWARD}


func _stop_audio(scene: Node) -> void:
	for player: AudioStreamPlayer in scene.find_children("*", "AudioStreamPlayer", true, false):
		player.stop()
		player.stream = null
	for player: AudioStreamPlayer3D in scene.find_children("*", "AudioStreamPlayer3D", true, false):
		player.stop()
		player.stream = null


func _fail(message: String) -> void:
	failures.append(message)
	printerr("ACTOR ACTION AUDIT FAIL: %s" % message)


func _finish(report: Dictionary) -> void:
	var file := FileAccess.open(REPORT_PATH, FileAccess.WRITE)
	if file != null:
		file.store_string(JSON.stringify(report, "  "))
	if failures.is_empty():
		print("ACTOR ACTION AUDIT PASS")
		quit(0)
	else:
		printerr("ACTOR ACTION AUDIT FAILED: %d issue(s)" % failures.size())
		quit(1)
