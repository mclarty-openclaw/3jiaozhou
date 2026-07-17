class_name TutorialFlow
extends RefCounted

const TASKS := [
	{
		"id": &"movement",
		"event": &"movement_completed",
		"prompt": "点击地面移动；WASD 也可微调位置",
	},
	{
		"id": &"search",
		"event": &"loot_collected",
		"prompt": "靠近发光容器，按住 E 搜索物资",
	},
	{
		"id": &"extract",
		"event": &"extraction_completed",
		"prompt": "前往撤离标记，按住 E 完成撤离",
	},
]

var current_index := 0


func task_count() -> int:
	return TASKS.size()


func current_prompt() -> String:
	if is_complete():
		return ""
	return TASKS[current_index].prompt


func current_task_id() -> StringName:
	return &"" if is_complete() else TASKS[current_index].id


func record_event(event: StringName) -> bool:
	if is_complete() or TASKS[current_index].event != event:
		return false
	current_index += 1
	return true


func is_complete() -> bool:
	return current_index >= TASKS.size()


func restore_completed(completed: bool) -> void:
	current_index = TASKS.size() if completed else 0
