class_name InventoryPresenter
extends CanvasLayer

const RequestScript = preload("res://src/domain/inventory/inventory_request.gd")
const TransactionScript = preload("res://src/domain/inventory/inventory_transaction.gd")

var source_inventory: RefCounted
var target_inventory: RefCounted
var transaction_executor := Callable()
var pause_callback := Callable()
var selected_instance_id := ""
var drag_instance_id := ""
var pause_owned := false


func _ready() -> void:
	var item_grid := get_node_or_null("Shade/Panel/VBox/Items")
	if item_grid == null:
		return
	item_grid.instance_selected.connect(_on_instance_selected)
	item_grid.instance_activated.connect(_on_instance_activated)
	item_grid.item_drop_requested.connect(_on_item_drop_requested)


func configure(source: RefCounted, target: RefCounted, executor := Callable()) -> void:
	source_inventory = source
	target_inventory = target
	transaction_executor = executor if executor.is_valid() else Callable(TransactionScript, "execute")


func request_move(instance_id: String, target_position: Vector2i) -> Dictionary:
	if source_inventory == null or target_inventory == null:
		return _rejected(&"not_configured")
	return transaction_executor.call(
		RequestScript.make_move(source_inventory, target_inventory, instance_id, target_position)
	)


func request_split(instance_id: String, new_instance_id: String, quantity: int, target_position: Vector2i) -> Dictionary:
	if source_inventory == null or target_inventory == null:
		return _rejected(&"not_configured")
	return transaction_executor.call(
		RequestScript.make_split(
			source_inventory,
			target_inventory,
			instance_id,
			new_instance_id,
			quantity,
			target_position
		)
	)


func request_merge(instance_id: String, target_instance_id: String, quantity: int) -> Dictionary:
	if source_inventory == null or target_inventory == null:
		return _rejected(&"not_configured")
	return transaction_executor.call(
		RequestScript.make_merge(
			source_inventory,
			target_inventory,
			instance_id,
			target_instance_id,
			quantity
		)
	)


func select_instance(instance_id: String) -> bool:
	if source_inventory == null or not source_inventory.has_instance(instance_id):
		return false
	selected_instance_id = instance_id
	return true


func move_selected(target_position: Vector2i) -> Dictionary:
	if selected_instance_id.is_empty():
		return _rejected(&"nothing_selected")
	return request_move(selected_instance_id, target_position)


func begin_drag(instance_id: String) -> bool:
	if not select_instance(instance_id):
		return false
	drag_instance_id = instance_id
	return true


func drop_at(target_position: Vector2i) -> Dictionary:
	if drag_instance_id.is_empty():
		return _rejected(&"nothing_dragged")
	var result := request_move(drag_instance_id, target_position)
	if result.accepted:
		drag_instance_id = ""
	return result


func set_open(open: bool) -> void:
	visible = open
	pause_owned = open
	if pause_callback.is_valid():
		pause_callback.call(open)
	var tree := get_tree() if is_inside_tree() else null
	if tree != null:
		tree.paused = open
	if open:
		_refresh_list()


func set_pause_callback(callback: Callable) -> void:
	pause_callback = callback


func release_pause() -> void:
	if not pause_owned:
		return
	pause_owned = false
	visible = false
	if pause_callback.is_valid():
		pause_callback.call(false)
	if is_inside_tree():
		get_tree().paused = false


func _exit_tree() -> void:
	release_pause()


func set_runtime_items(items: Array) -> void:
	if not is_node_ready():
		return
	var item_grid := get_node_or_null("Shade/Panel/VBox/Items")
	if item_grid == null:
		return
	item_grid.bind_items(items)


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("inventory"):
		set_open(not visible)
		get_viewport().set_input_as_handled()
	elif visible and event.is_action_pressed("ui_cancel"):
		set_open(false)
		get_viewport().set_input_as_handled()


func _refresh_list() -> void:
	if source_inventory == null or not is_node_ready():
		return
	var items: Array[Dictionary] = []
	for instance_id: String in source_inventory.instance_ids():
		var item: RefCounted = source_inventory.get_item(instance_id)
		items.append({
			"instance_id": instance_id,
			"definition_id": item.definition_id,
			"stack_count": item.stack_count,
			"grid_position": source_inventory.get_position(instance_id),
			"grid_size": source_inventory.get_definition(item.definition_id).get("grid_size", Vector2i.ONE),
		})
	set_runtime_items(items)


func _on_instance_selected(instance_id: String) -> void:
	select_instance(instance_id)


func _on_instance_activated(instance_id: String) -> void:
	_on_instance_selected(instance_id)
	var target_position := _next_available_position()
	var result := move_selected(target_position)
	_show_feedback(result)
	_refresh_list()


func _on_item_drop_requested(instance_id: String, target_position: Vector2i) -> void:
	begin_drag(instance_id)
	var result := drop_at(target_position)
	_show_feedback(result)
	_refresh_list()


func _next_available_position() -> Vector2i:
	if source_inventory == null or target_inventory == null or selected_instance_id.is_empty():
		return Vector2i.ZERO
	var item: RefCounted = source_inventory.get_item(selected_instance_id)
	var start := -1
	if source_inventory == target_inventory:
		var current: Vector2i = source_inventory.get_position(selected_instance_id)
		start = current.y * target_inventory.grid_size.x + current.x
	var cell_count: int = target_inventory.grid_size.x * target_inventory.grid_size.y
	for offset: int in range(1, cell_count + 1):
		var cell_index := (start + offset) % cell_count
		var position := Vector2i(cell_index % target_inventory.grid_size.x, cell_index / target_inventory.grid_size.x)
		var ignored := selected_instance_id if source_inventory == target_inventory else ""
		if target_inventory.can_place(item, position, ignored).accepted:
			return position
	return target_inventory.get_position(selected_instance_id) if source_inventory == target_inventory else Vector2i.ZERO


func _show_feedback(result: Dictionary) -> void:
	var feedback := get_node_or_null("Shade/Panel/VBox/Feedback") as Label
	if feedback != null:
		feedback.text = "移动成功" if result.get("accepted", false) else "无法移动：%s" % String(result.get("reason", &"unknown"))


static func _rejected(reason: StringName) -> Dictionary:
	return {"accepted": false, "reason": reason, "over_soft_limit": false}
