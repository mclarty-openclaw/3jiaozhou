extends RefCounted


func run(context) -> void:
	var player_scene := load("res://scenes/characters/player/player.tscn") as PackedScene
	context.assert_true(player_scene != null, "player scene must load")
	if player_scene == null:
		context.complete_suite()
		return
	var player := player_scene.instantiate()
	context.assert_true(player.has_node("Visual/Head"), "player has a modeled fox head")
	context.assert_true(player.has_node("Visual/EarLeft"), "player has readable fox ears")
	context.assert_true(player.has_node("Visual/Tail"), "player has a readable fox tail")
	context.assert_true(player.has_node("Visual/ArmorVest"), "player has a scavenger armor silhouette")
	context.assert_true(player.has_node("Visual/Backpack"), "player has extraction gear")
	context.assert_true(player.has_node("WeaponMount/WeaponPistol"), "player carries a modeled pistol")
	context.assert_true(player.has_node("ApprovedCharacterLOD"), "player scene uses the approved character model as its far LOD")
	for weapon_id: String in ["Pistol", "SMG", "Shotgun", "Rifle"]:
		context.assert_true(player.has_node("WeaponMount/Approved%s" % weapon_id), "player includes approved %s world model" % weapon_id)
	context.assert_true(player.has_node("AnimationPlayer"), "player has runtime animation playback")
	context.assert_true(player.has_node("RemasterSprite"), "player renders the approved high-detail remaster sprite")
	var remaster_sprite = player.get_node("RemasterSprite")
	context.assert_true(remaster_sprite.has_method("set_motion_state"), "visible player sprite accepts locomotion state")
	context.assert_true(remaster_sprite.has_method("play_action"), "visible player sprite accepts combat actions")
	context.assert_true(remaster_sprite.has_method("visible_animation_state"), "visible player animation can be audited")
	context.assert_true(remaster_sprite.has_method("visible_frame_path"), "visible player frame can be audited")
	if remaster_sprite.has_method("set_motion_state") and remaster_sprite.has_method("visible_animation_state"):
		remaster_sprite.set_directional_asset_key("player_pistol")
		remaster_sprite.set_motion_state(true, false)
		context.assert_equal(remaster_sprite.visible_animation_state(), &"walk", "player movement selects visible walk frames")
		var walk_paths := {}
		for _frame in range(4):
			remaster_sprite._process(0.13)
			walk_paths[remaster_sprite.visible_frame_path()] = true
		context.assert_true(walk_paths.size() >= 3, "visible walk cycles through neutral and two authored stride frames")
		remaster_sprite.set_motion_state(true, true)
		context.assert_equal(remaster_sprite.visible_animation_state(), &"run", "player sprint selects faster visible run frames")
	if remaster_sprite.has_method("play_action") and remaster_sprite.has_method("visible_animation_state"):
		remaster_sprite.play_action(&"fire", 0.18)
		context.assert_equal(remaster_sprite.visible_animation_state(), &"fire", "player fire overrides locomotion on the visible sprite")
		context.assert_true(remaster_sprite.visible_frame_path().ends_with("south_action.png"), "player fire uses an authored directional recoil frame")
		remaster_sprite.play_action(&"reload", 0.8)
		context.assert_equal(remaster_sprite.visible_animation_state(), &"reload", "player reload overrides fire for its action window")
		context.assert_true(remaster_sprite.visible_frame_path().ends_with("south_reload.png"), "player reload uses an authored directional hand pose")
	context.assert_true(player.has_method("remaster_texture_for_weapon"), "player switches remaster art with equipped weapon")
	context.assert_true(player.has_method("equip_weapon"), "player can equip every release weapon")
	if player.has_method("equip_weapon"):
		for weapon_id: StringName in [&"weapon_pistol", &"weapon_smg", &"weapon_shotgun", &"weapon_rifle"]:
			context.assert_true(player.equip_weapon(weapon_id), "player can equip %s" % weapon_id)
			context.assert_equal(player.weapon.definition_id, weapon_id, "equipped weapon uses release definition")
			context.assert_equal(
				player.get_node("RemasterSprite").directional_asset_key,
				"player_%s" % String(weapon_id).trim_prefix("weapon_"),
				"equipped weapon selects its directional character set"
			)
	context.assert_true(player.has_node("WeaponMount/MuzzleFlash"), "player weapon has muzzle feedback")
	context.assert_true(player.has_node("ClickMarker"), "click movement has destination feedback")
	context.assert_true(player.get_node_or_null("Body") == null, "placeholder capsule body is removed")
	context.assert_true(player.health_state != null, "player exposes shared health state to authoritative damage")
	var damage_service := load("res://src/combat/damage_service.gd")
	var damage_result: Dictionary = damage_service.apply_damage(player.health_state, 12.0, 0.0)
	player.receive_damage_result({"damage": 12.0, "actor_id": "enemy"}, damage_result)
	context.assert_approx(player.health_state.health, 88.0, "player receives shared damage service results")
	var lethal_result: Dictionary = damage_service.apply_damage(player.health_state, 999.0, 0.0)
	player.receive_damage_result({"damage": 999.0, "actor_id": "enemy"}, lethal_result)
	context.assert_false(player.can_accept_input(), "dead player rejects all movement and combat input")
	player.free()

	var presenter_script := load("res://src/gameplay/visual/actor_sprite_presenter.gd")
	context.assert_true(presenter_script.has_method("direction_name_from_screen_vector"), "actor presenter exposes eight-direction quantization")
	var directional_cases := {
		Vector2(0.0, -1.0): &"north",
		Vector2(1.0, -1.0): &"northeast",
		Vector2(1.0, 0.0): &"east",
		Vector2(1.0, 1.0): &"southeast",
		Vector2(0.0, 1.0): &"south",
		Vector2(-1.0, 1.0): &"southwest",
		Vector2(-1.0, 0.0): &"west",
		Vector2(-1.0, -1.0): &"northwest",
	}
	if presenter_script.has_method("direction_name_from_screen_vector"):
		for screen_direction: Vector2 in directional_cases:
			context.assert_equal(
				presenter_script.direction_name_from_screen_vector(screen_direction),
				directional_cases[screen_direction],
				"screen direction maps to a distinct actor-facing image"
			)
	context.assert_true(
		presenter_script.has_method("direction_name_with_hysteresis"),
		"actor presenter exposes stable boundary-aware facing"
	)
	if presenter_script.has_method("direction_name_with_hysteresis"):
		var boundary_jitter := Vector2(sin(deg_to_rad(24.0)), -cos(deg_to_rad(24.0)))
		var committed_turn := Vector2(sin(deg_to_rad(30.0)), -cos(deg_to_rad(30.0)))
		context.assert_equal(
			presenter_script.direction_name_with_hysteresis(boundary_jitter, &"north", 4.0),
			&"north",
			"small pointer jitter at an octant boundary does not flicker the sprite"
		)
		context.assert_equal(
			presenter_script.direction_name_with_hysteresis(committed_turn, &"north", 4.0),
			&"northeast",
			"a deliberate turn still switches to the next directional sprite"
		)
	var presenter_host := CharacterBody3D.new()
	var presenter = presenter_script.new()
	presenter.position.y = 1.0
	presenter_host.add_child(presenter)
	presenter._ready()
	presenter.set_dead(true)
	presenter._process(0.1)
	var first_death_tilt: float = absf(presenter.rotation.z)
	presenter._process(0.1)
	context.assert_true(absf(presenter.rotation.z) > first_death_tilt, "death presentation accumulates toward its final pose")
	presenter_host.free()

	var range_scene := load("res://scenes/testbeds/movement_range.tscn") as PackedScene
	context.assert_true(range_scene != null, "movement range scene must load")
	if range_scene != null:
		var movement_range := range_scene.instantiate()
		var ground := movement_range.get_node("Ground") as StaticBody3D
		context.assert_true(
			(ground.collision_layer & 1) != 0 and (ground.collision_layer & 2) != 0,
			"ground supports both body collision and click-ray classification"
		)
		context.assert_true(
			movement_range.has_node("TargetDummy"),
			"movement range contains a clickable combat target"
		)
		movement_range.free()
	context.complete_suite()
