class_name AnimationCatalog
extends RefCounted

const ANIMATION_PATHS := {
	&"anim_biped_aim": "res://assets/generated/approved/animations/anim_biped_aim.tres",
	&"anim_biped_death_a": "res://assets/generated/approved/animations/anim_biped_death_a.tres",
	&"anim_biped_death_b": "res://assets/generated/approved/animations/anim_biped_death_b.tres",
	&"anim_biped_fire_pistol": "res://assets/generated/approved/animations/anim_biped_fire_pistol.tres",
	&"anim_biped_fire_rifle": "res://assets/generated/approved/animations/anim_biped_fire_rifle.tres",
	&"anim_biped_fire_shotgun": "res://assets/generated/approved/animations/anim_biped_fire_shotgun.tres",
	&"anim_biped_fire_smg": "res://assets/generated/approved/animations/anim_biped_fire_smg.tres",
	&"anim_biped_hit": "res://assets/generated/approved/animations/anim_biped_hit.tres",
	&"anim_biped_idle_longgun": "res://assets/generated/approved/animations/anim_biped_idle_longgun.tres",
	&"anim_biped_idle_pistol": "res://assets/generated/approved/animations/anim_biped_idle_pistol.tres",
	&"anim_biped_idle_unarmed": "res://assets/generated/approved/animations/anim_biped_idle_unarmed.tres",
	&"anim_biped_interact": "res://assets/generated/approved/animations/anim_biped_interact.tres",
	&"anim_biped_reload_pistol": "res://assets/generated/approved/animations/anim_biped_reload_pistol.tres",
	&"anim_biped_reload_rifle": "res://assets/generated/approved/animations/anim_biped_reload_rifle.tres",
	&"anim_biped_reload_shotgun": "res://assets/generated/approved/animations/anim_biped_reload_shotgun.tres",
	&"anim_biped_reload_smg": "res://assets/generated/approved/animations/anim_biped_reload_smg.tres",
	&"anim_biped_run": "res://assets/generated/approved/animations/anim_biped_run.tres",
	&"anim_biped_use_medical": "res://assets/generated/approved/animations/anim_biped_use_medical.tres",
	&"anim_biped_walk": "res://assets/generated/approved/animations/anim_biped_walk.tres",
	&"anim_hound_bite": "res://assets/generated/approved/animations/anim_hound_bite.tres",
	&"anim_hound_death": "res://assets/generated/approved/animations/anim_hound_death.tres",
	&"anim_hound_hit": "res://assets/generated/approved/animations/anim_hound_hit.tres",
	&"anim_hound_idle": "res://assets/generated/approved/animations/anim_hound_idle.tres",
	&"anim_hound_run": "res://assets/generated/approved/animations/anim_hound_run.tres",
	&"anim_hound_walk": "res://assets/generated/approved/animations/anim_hound_walk.tres",
}


static func configure(player: AnimationPlayer) -> void:
	if player == null or player.has_animation_library(&""):
		return
	var library := AnimationLibrary.new()
	for animation_id: StringName in ANIMATION_PATHS:
		var animation := load(ANIMATION_PATHS[animation_id]) as Animation
		if animation != null:
			library.add_animation(animation_id, animation)
	player.add_animation_library(&"", library)


static func play(player: AnimationPlayer, animation_id: StringName) -> void:
	if player == null or not player.has_animation(animation_id):
		return
	if player.current_animation != animation_id:
		player.play(animation_id)


static func play_action(player: AnimationPlayer, animation_id: StringName) -> float:
	if player == null or not player.has_animation(animation_id):
		return 0.0
	player.play(animation_id)
	return player.get_animation(animation_id).length


static func play_action_if_unlocked(
	player: AnimationPlayer,
	animation_id: StringName,
	current_remaining: float
) -> float:
	if current_remaining > 0.0:
		return current_remaining
	return play_action(player, animation_id)


static func advance_action_lock(remaining: float, delta: float) -> float:
	return maxf(0.0, remaining - maxf(0.0, delta))
