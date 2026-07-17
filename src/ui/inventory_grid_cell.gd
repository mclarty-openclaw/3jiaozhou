class_name InventoryGridCell
extends Button

signal item_selected(instance_id: String)
signal item_activated(instance_id: String)
signal item_dropped(instance_id: String, target_position: Vector2i)

var cell_position := Vector2i.ZERO
var instance_id := ""


func configure(position: Vector2i) -> void:
	cell_position = position
	custom_minimum_size = Vector2(76.0, 68.0)
	text = ""
	expand_icon = true
	focus_mode = Control.FOCUS_ALL
	tooltip_text = "格子 %d,%d" % [position.x + 1, position.y + 1]


func set_item(new_instance_id: String, definition_id: String, display_text: String) -> void:
	instance_id = new_instance_id
	text = display_text
	var icon_path := "res://assets/generated/approved/ui/icon_item_%s.svg" % definition_id
	icon = load(icon_path) if ResourceLoader.exists(icon_path) else null


func clear_item() -> void:
	instance_id = ""
	text = ""
	icon = null


func _gui_input(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT and event.pressed:
		grab_focus()
		if event.double_click:
			item_activated.emit(instance_id)
		else:
			item_selected.emit(instance_id)
	elif event.is_action_pressed("ui_accept"):
		item_selected.emit(instance_id)
		item_activated.emit(instance_id)


func _get_drag_data(_at_position: Vector2) -> Variant:
	if instance_id.is_empty():
		return null
	var preview := Label.new()
	preview.text = text
	preview.modulate = Color(0.95, 0.84, 0.5)
	set_drag_preview(preview)
	return {"type": &"inventory_item", "instance_id": instance_id}


func _can_drop_data(_at_position: Vector2, data: Variant) -> bool:
	return data is Dictionary and data.get("type", &"") == &"inventory_item" and not String(data.get("instance_id", "")).is_empty()


func _drop_data(_at_position: Vector2, data: Variant) -> void:
	item_dropped.emit(String(data.instance_id), cell_position)
