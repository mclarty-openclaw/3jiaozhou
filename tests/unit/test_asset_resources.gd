extends RefCounted


func run(context) -> void:
	var catalog_script := load("res://src/gameplay/animation/animation_catalog.gd")
	context.assert_true(catalog_script.has_method("play_action"), "animation catalog exposes timed action playback")
	context.assert_true(catalog_script.has_method("advance_action_lock"), "animation catalog exposes deterministic action locking")
	context.assert_true(catalog_script.has_method("play_action_if_unlocked"), "automatic fire cannot restart a locked action every shot")
	if catalog_script.has_method("play_action") and catalog_script.has_method("advance_action_lock"):
		var animation_player := AnimationPlayer.new()
		catalog_script.configure(animation_player)
		var action_duration: float = catalog_script.play_action(animation_player, &"anim_biped_fire_pistol")
		context.assert_true(action_duration >= 0.9, "fire action keeps its authored duration")
		context.assert_true(catalog_script.advance_action_lock(action_duration, 0.1) > 0.0, "locomotion stays locked during an action")
		context.assert_approx(catalog_script.advance_action_lock(action_duration, action_duration), 0.0, "locomotion unlocks when the action ends")
		if catalog_script.has_method("play_action_if_unlocked"):
			context.assert_approx(
				catalog_script.play_action_if_unlocked(animation_player, &"anim_biped_fire_pistol", 0.4),
				0.4,
				"follow-up shots preserve the current fire action instead of restarting it"
			)
		animation_player.free()

	var file := FileAccess.open("res://assets/generated/approved/asset_index.json", FileAccess.READ)
	context.assert_true(file != null, "approved asset index exists")
	if file == null:
		context.complete_suite()
		return
	var index = JSON.parse_string(file.get_as_text())
	context.assert_true(index is Dictionary, "approved asset index parses")
	if not index is Dictionary:
		context.complete_suite()
		return
	context.assert_equal(index.get("release_asset_count", 0), 324, "asset index covers every release asset")
	for asset: Dictionary in index.get("assets", []):
		var path := "res://%s" % String(asset.get("output", ""))
		context.assert_true(ResourceLoader.exists(path), "approved resource is importable: %s" % path)
		context.assert_true(load(path) != null, "approved resource loads: %s" % path)
	context.complete_suite()
