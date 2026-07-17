class_name RaidResultPresenter
extends CanvasLayer

signal return_requested
signal retry_requested

var save_failed := false


func _ready() -> void:
	$Center/Panel/VBox/ReturnButton.pressed.connect(request_return)


func show_result(outcome: StringName, retained: int, destroyed: int, elapsed_seconds: int) -> void:
	visible = true
	save_failed = false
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
	$Center/Panel/VBox/ReturnButton.text = "返回基地  [Enter]"


func show_save_failure(reason: StringName) -> void:
	visible = true
	save_failed = true
	$Center/Panel/VBox/Title.text = "结算未保存"
	$Center/Panel/VBox/Summary.text = "本局物资尚未写入仓库（%s）" % String(reason)
	$Center/Panel/VBox/ReturnButton.text = "重试保存  [Enter]"


func hide_result() -> void:
	visible = false


func request_return() -> void:
	if save_failed:
		retry_requested.emit()
	else:
		return_requested.emit()


func _unhandled_input(event: InputEvent) -> void:
	if visible and event.is_action_pressed("ui_accept"):
		request_return()
		get_viewport().set_input_as_handled()
