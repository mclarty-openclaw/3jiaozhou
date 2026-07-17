class_name InventoryItemGrid
extends GridContainer

const CellScript = preload("res://src/ui/inventory_grid_cell.gd")

signal instance_selected(instance_id: String)
signal instance_activated(instance_id: String)
signal item_drop_requested(instance_id: String, target_position: Vector2i)

@export var grid_size := Vector2i(6, 4)
var occupied_cells: Dictionary = {}


func _ready() -> void:
	columns = grid_size.x
	_rebuild_cells()


func bind_items(items: Array) -> void:
	columns = grid_size.x
	if get_child_count() != grid_size.x * grid_size.y:
		_rebuild_cells()
	occupied_cells.clear()
	for cell in get_children():
		cell.clear_item()
	var fallback_cell := 0
	for item: Dictionary in items:
		var position: Vector2i = item.get("grid_position", Vector2i(-1, -1))
		if position.x < 0 or position.y < 0:
			position = Vector2i(fallback_cell % grid_size.x, fallback_cell / grid_size.x)
			fallback_cell += 1
		var footprint: Vector2i = item.get("grid_size", Vector2i.ONE)
		for offset_y: int in range(maxi(1, footprint.y)):
			for offset_x: int in range(maxi(1, footprint.x)):
				var cell := position + Vector2i(offset_x, offset_y)
				if _inside(cell):
					occupied_cells[cell] = String(item.get("instance_id", ""))
		var origin_cell = _cell_at(position)
		if origin_cell != null:
			var definition_id := String(item.get("definition_id", "未知物品"))
			origin_cell.set_item(
				String(item.get("instance_id", "")),
				definition_id,
				"%s\n×%d" % [definition_id, maxi(1, int(item.get("stack_count", 1)))]
			)
	for cell_position: Vector2i in occupied_cells:
		var cell = _cell_at(cell_position)
		if cell != null and cell.instance_id.is_empty():
			cell.set_item(String(occupied_cells[cell_position]), "", "·")


func instance_at(position: Vector2i) -> String:
	return String(occupied_cells.get(position, ""))


func _rebuild_cells() -> void:
	for child: Node in get_children():
		remove_child(child)
		child.free()
	for y: int in range(grid_size.y):
		for x: int in range(grid_size.x):
			var cell = CellScript.new()
			cell.configure(Vector2i(x, y))
			cell.item_selected.connect(_on_cell_selected)
			cell.item_activated.connect(_on_cell_activated)
			cell.item_dropped.connect(_on_cell_dropped)
			add_child(cell)


func _cell_at(position: Vector2i):
	if not _inside(position):
		return null
	var index := position.y * grid_size.x + position.x
	return get_child(index) if index < get_child_count() else null


func _inside(position: Vector2i) -> bool:
	return position.x >= 0 and position.y >= 0 and position.x < grid_size.x and position.y < grid_size.y


func _on_cell_selected(instance_id: String) -> void:
	if not instance_id.is_empty():
		instance_selected.emit(instance_id)


func _on_cell_activated(instance_id: String) -> void:
	if not instance_id.is_empty():
		instance_activated.emit(instance_id)


func _on_cell_dropped(instance_id: String, position: Vector2i) -> void:
	item_drop_requested.emit(instance_id, position)
