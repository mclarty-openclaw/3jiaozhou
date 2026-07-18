class_name HudPresenter
extends CanvasLayer

var direction_priority := 0
var direction_hold_remaining := 0.0
var hit_hold_remaining := 0.0
var damage_hold_remaining := 0.0
var incoming_hold_remaining := 0.0


func _process(delta: float) -> void:
	direction_hold_remaining = maxf(0.0, direction_hold_remaining - delta)
	hit_hold_remaining = maxf(0.0, hit_hold_remaining - delta)
	damage_hold_remaining = maxf(0.0, damage_hold_remaining - delta)
	incoming_hold_remaining = maxf(0.0, incoming_hold_remaining - delta)
	if direction_hold_remaining <= 0.0:
		direction_priority = 0
		$SafeArea/Direction.visible = false
	if hit_hold_remaining <= 0.0:
		$SafeArea/HitMarker.visible = false
	if damage_hold_remaining <= 0.0:
		$DamageFlash.visible = false
	if incoming_hold_remaining <= 0.0:
		$SafeArea/IncomingFire.visible = false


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
	var kind: StringName = indicator.get("kind", &"")
	var priority := 3 if kind == &"damage" else (2 if kind == &"incoming" else 1)
	if direction_hold_remaining > 0.0 and priority < direction_priority:
		return
	direction_priority = priority
	direction_hold_remaining = 0.85 if priority == 3 else (0.65 if priority == 2 else 0.45)
	var label := $SafeArea/Direction as Label
	label.text = String(indicator.get("glyph", ""))
	label.rotation = deg_to_rad(float(indicator.get("angle_degrees", 0.0)))
	label.modulate = Color(1.0, 0.15, 0.08) if kind == &"damage" else (Color(1.0, 0.52, 0.12) if kind == &"incoming" else Color(0.92, 0.91, 0.82))
	label.visible = not label.text.is_empty()


func show_hit_confirmation(screen_position := Vector2(-1.0, -1.0)) -> void:
	hit_hold_remaining = 0.3
	var marker := $SafeArea/HitMarker as Control
	if screen_position.x >= 0.0 and screen_position.y >= 0.0:
		marker.global_position = screen_position - marker.size * 0.5
	marker.visible = true


func show_incoming_fire(indicator: Dictionary) -> void:
	show_direction(indicator)
	if damage_hold_remaining > 0.0:
		return
	incoming_hold_remaining = 0.65
	var label := $SafeArea/IncomingFire as Label
	label.text = "INCOMING FIRE"
	label.modulate = Color(1.0, 0.58, 0.16)
	label.visible = true


func show_damage_feedback(indicator: Dictionary) -> void:
	show_direction(indicator)
	damage_hold_remaining = 0.26
	incoming_hold_remaining = 0.85
	$DamageFlash.visible = true
	var label := $SafeArea/IncomingFire as Label
	label.text = "TAKING FIRE"
	label.modulate = Color(1.0, 0.2, 0.12)
	label.visible = true
