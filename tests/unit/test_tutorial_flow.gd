extends RefCounted


func run(context) -> void:
	var tutorial_script := load("res://src/gameplay/tutorial/tutorial_flow.gd")
	context.assert_true(tutorial_script != null, "tutorial flow script loads")
	if tutorial_script == null:
		context.complete_suite()
		return
	var tutorial = tutorial_script.new()
	context.assert_equal(tutorial.task_count(), 3, "first-run tutorial has exactly three contextual tasks")
	context.assert_true("点击" in tutorial.current_prompt(), "first task teaches click movement")
	context.assert_false(tutorial.record_event(&"loot_collected"), "future task events do not skip the current task")
	context.assert_true(tutorial.record_event(&"movement_completed"), "movement completes task one")
	context.assert_true("搜索" in tutorial.current_prompt(), "second task teaches searching")
	context.assert_true(tutorial.record_event(&"loot_collected"), "loot completes task two")
	context.assert_true("撤离" in tutorial.current_prompt(), "third task teaches extraction")
	context.assert_false(tutorial.record_event(&"extraction_started"), "starting a countdown does not complete extraction teaching")
	context.assert_true(tutorial.record_event(&"extraction_completed"), "completed extraction finishes task three")
	context.assert_true(tutorial.is_complete(), "tutorial completes after the three required actions")
	context.assert_equal(tutorial.current_prompt(), "", "completed tutorial stops showing prompts")
	var restored = tutorial_script.new()
	restored.restore_completed(true)
	context.assert_true(restored.is_complete(), "saved tutorial completion restores without replaying prompts")
	context.complete_suite()
