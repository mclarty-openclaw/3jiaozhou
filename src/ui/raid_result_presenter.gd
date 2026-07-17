class_name RaidResultPresenter
extends CanvasLayer

signal return_requested


func _ready() -> void:
	$Center/Panel/VBox/ReturnButton.pressed.connect(request_return)


func show_result(outcome: StringName, retained: int, destroyed: int, elapsed_seconds: int) -> void:
	visible = true
	var titles := {
		&"SUCCESS": "撤离成功",
		&"DEAD": "行动失败",
		&"TIMED_OUT": "错过撤离",
		&"ABANDONED": "已放弃行动",
	}
	$Center/Panel/VBox/Title.text = titles.get(outcome, "行动结束")
	$Center/Panel/VBox/Summary.text = "带回 %d 组 · 损失 %d 组 · 用时 %02d:%02d" % [
		maxi(0, retained), maxi(0, destroyed), maxi(0, elapsed_seconds) / 60, maxi(0, elapsed_seconds) % 60,
	]


func hide_result() -> void:
	visible = false


func request_return() -> void:
	return_requested.emit()


func _unhandled_input(event: InputEvent) -> void:
	if visible and event.is_action_pressed("ui_accept"):
		request_return()
		get_viewport().set_input_as_handled()
