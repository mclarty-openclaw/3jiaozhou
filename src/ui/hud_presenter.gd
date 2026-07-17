class_name HudPresenter
extends CanvasLayer

var direction_priority := 0
var direction_hold_remaining := 0.0


func _process(delta: float) -> void:
	direction_hold_remaining = maxf(0.0, direction_hold_remaining - delta)
	if direction_hold_remaining <= 0.0:
		direction_priority = 0
		$SafeArea/Direction.visible = false


func present(state: Dictionary) -> void:
	var health := maxi(0, int(state.get("health", 0)))
	var armor := maxi(0, int(state.get("armor", 0)))
	var ammo := maxi(0, int(state.get("ammo", 0)))
	var reserve := maxi(0, int(state.get("reserve", 0)))
	var weight := maxf(0.0, float(state.get("weight", 0.0)))
	var seconds := maxi(0, int(state.get("time", 0)))
	$SafeArea/TopLeft/Vitals.text = "生命 %d  ◆ 护甲 %d\n弹匣 %d / %d  ·  负重 %.1f kg" % [health, armor, ammo, reserve, weight]
	$SafeArea/TopRight/Objective.text = "%02d:%02d\n%s" % [seconds / 60, seconds % 60, String(state.get("objective", "寻找撤离点"))]
	$SafeArea/BottomCenter/Prompt.text = String(state.get("prompt", ""))


func show_direction(indicator: Dictionary) -> void:
	var priority := 2 if indicator.get("kind", &"") == &"damage" else 1
	if direction_hold_remaining > 0.0 and priority < direction_priority:
		return
	direction_priority = priority
	direction_hold_remaining = 0.85 if priority == 2 else 0.45
	var label := $SafeArea/Direction as Label
	label.text = String(indicator.get("glyph", ""))
	label.rotation = deg_to_rad(float(indicator.get("angle_degrees", 0.0)))
	label.visible = not label.text.is_empty()
