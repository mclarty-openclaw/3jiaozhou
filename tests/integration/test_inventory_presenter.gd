extends RefCounted

const DEFINITIONS := {
	&"scrap": {"grid_size": Vector2i.ONE, "unit_weight": 0.5, "stack_limit": 20},
}

var captured_requests: Array[Dictionary] = []
var pause_states: Array[bool] = []
var retry_requests := 0


func run(context) -> void:
	var presenter_script := load("res://src/ui/inventory_presenter.gd")
	var grid_script := load("res://src/domain/inventory/grid_inventory.gd")
	var item_script := load("res://src/domain/inventory/item_instance.gd")
	context.assert_true(presenter_script != null, "inventory presenter must load")
	context.assert_true(grid_script != null, "inventory presenter test grid must load")
	context.assert_true(item_script != null, "inventory presenter test item must load")
	if presenter_script == null or grid_script == null or item_script == null:
		context.complete_suite()
		return

	var source = grid_script.new()
	var target = grid_script.new()
	source.configure(Vector2i(4, 3), DEFINITIONS)
	target.configure(Vector2i(4, 3), DEFINITIONS)
	var item = item_script.new()
	item.configure("scrap-a", &"scrap", 4)
	context.assert_true(source.add_item(item, Vector2i.ZERO).accepted, "presenter fixture item added")

	var presenter = presenter_script.new()
	presenter.configure(source, target, Callable(self, "_capture_request"))
	var source_before: String = source.state_digest()
	var target_before: String = target.state_digest()
	var rejected: Dictionary = presenter.request_move("scrap-a", Vector2i(2, 1))
	context.assert_false(rejected.accepted, "fake transaction executor rejects request")
	context.assert_equal(source.state_digest(), source_before, "presenter never mutates source directly")
	context.assert_equal(target.state_digest(), target_before, "presenter never mutates target directly")
	context.assert_equal(captured_requests.size(), 1, "presenter submits exactly one transaction request")
	context.assert_equal(captured_requests[0].operation, &"move", "presenter submits move operation")

	presenter.configure(source, target)
	context.assert_true(presenter.select_instance("scrap-a"), "keyboard selection accepts existing item")
	context.assert_true(presenter.move_selected(Vector2i(2, 1)).accepted, "keyboard-confirmed move uses transaction service")
	context.assert_false(source.has_instance("scrap-a"), "accepted presenter transaction updates source through service")
	context.assert_true(target.has_instance("scrap-a"), "accepted presenter transaction updates target through service")
	presenter.free()

	var hud_scene := load("res://scenes/ui/hud.tscn")
	var inventory_scene := load("res://scenes/ui/inventory_screen.tscn")
	var result_scene := load("res://scenes/ui/raid_result_screen.tscn")
	context.assert_true(hud_scene != null, "raid HUD scene loads")
	context.assert_true(inventory_scene != null, "inventory screen scene loads")
	context.assert_true(result_scene != null, "raid result scene loads")
	if hud_scene != null:
		var hud = hud_scene.instantiate()
		context.assert_true(hud.has_method("present"), "HUD exposes presenter-only state update")
		hud.present({"health": 75, "armor": 18, "ammo": 7, "reserve": 28, "weight": 12.5, "time": 125, "objective": "前往西门", "prompt": "E 搜索"})
		context.assert_true("75" in hud.get_node("SafeArea/TopLeft/Vitals").text, "HUD renders health")
		context.assert_true("02:05" in hud.get_node("SafeArea/TopRight/Objective").text, "HUD renders raid time")
		hud.show_direction({"glyph": "▲", "angle_degrees": 90.0, "kind": &"damage"})
		hud.show_direction({"glyph": "◉", "angle_degrees": -30.0, "kind": &"sound"})
		context.assert_equal(hud.get_node("SafeArea/Direction").text, "▲", "damage direction cannot be overwritten by lower-priority sound in the same frame")
		hud.free()
	if inventory_scene != null:
		var inventory = inventory_scene.instantiate()
		var item_grid = inventory.get_node("Shade/Panel/VBox/Items")
		context.assert_true(item_grid.has_method("bind_items"), "inventory item grid supports mouse drag payload metadata")
		item_grid.bind_items([{"instance_id": "drag-a", "definition_id": &"scrap", "stack_count": 2, "grid_position": Vector2i(5, 3)}])
		context.assert_equal(item_grid.get("columns"), 6, "runtime inventory renders all six GridInventory columns")
		context.assert_equal(item_grid.instance_at(Vector2i(5, 3)), "drag-a", "mouse cell maps to the true 6x4 placement")
		item_grid.bind_items([{"instance_id": "drag-a", "definition_id": &"scrap", "stack_count": 2, "grid_position": Vector2i.ZERO}])
		context.assert_equal(item_grid.get_child(23).instance_id, "", "rebinding clears the old visual cell after a transaction")
		inventory.set_pause_callback(Callable(self, "_capture_pause"))
		inventory.set_open(true)
		context.assert_true(inventory.visible, "opened inventory is visible")
		inventory.set_open(false)
		context.assert_equal(pause_states, [true, false], "inventory requests pause on open and resume on close")
		inventory.set_open(true)
		inventory.release_pause()
		context.assert_false(pause_states.back(), "inventory cleanup releases global pause state")
		inventory.free()
	if result_scene != null:
		var result = result_scene.instantiate()
		context.assert_true(result.has_signal("return_requested"), "raid result exposes an actionable return-to-base signal")
		result.return_requested.connect(Callable(self, "_capture_return"))
		result.show_result(&"SUCCESS", 5, 0, 180)
		context.assert_true(result.visible, "raid result becomes visible")
		context.assert_true("撤离成功" in result.get_node("Center/Panel/VBox/Title").text, "raid result renders localized outcome")
		result.request_return()
		context.assert_equal(return_requests, 1, "keyboard/button return action emits exactly once")
		context.assert_true(result.has_signal("retry_requested"), "save failure result exposes retry instead of false success")
		result.retry_requested.connect(Callable(self, "_capture_retry"))
		result.show_save_failure(&"profile_save_failed")
		context.assert_true("未保存" in result.get_node("Center/Panel/VBox/Title").text, "save failure never claims loot was retained")
		result.request_return()
		context.assert_equal(retry_requests, 1, "failure action requests settlement retry")
		context.assert_equal(return_requests, 1, "failure action cannot return to base before settlement saves")
		result.free()

	var direction_script := load("res://src/ui/audio_direction_indicator.gd")
	context.assert_true(direction_script != null, "direction indicator must load")
	if direction_script != null:
		var direction: Dictionary = direction_script.describe(Vector3.FORWARD, Vector3.LEFT, &"damage")
		context.assert_true(not String(direction.glyph).is_empty(), "direction feedback includes a shape glyph, not color alone")
		context.assert_true(absf(float(direction.angle_degrees)) > 45.0, "direction feedback encodes relative angle")
	context.complete_suite()


func _capture_request(request: Dictionary) -> Dictionary:
	captured_requests.append(request)
	return {"accepted": false, "reason": &"test_rejected", "over_soft_limit": false}


func _capture_pause(paused: bool) -> void:
	pause_states.append(paused)


var return_requests := 0


func _capture_return() -> void:
	return_requests += 1


func _capture_retry() -> void:
	retry_requests += 1
