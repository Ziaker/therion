extends Node
const MainScene: PackedScene = preload("res://main.tscn")
func _wait(sec: float) -> void:
	await get_tree().create_timer(sec).timeout
func _ready() -> void:
	await _wait(0.3)
	var main := MainScene.instantiate()
	add_child(main)
	await _wait(0.5)
	main.start_match()
	await _wait(4.5)
	for c in ["ronin", "badboon"]:
		main._select_human_character(c)
		await _wait(1.0)
		var h = main.human
		for p in main.players:
			if p != h:
				p.set_physics_process(false)
		h.global_position = Vector3(8.0, 0.0, 0.0)
		h.has_ball = false
		for i in range(3):
			print("CATCHC i=", i, " incap=", h.is_incapacitated(), " dodge=", h.stat_dodge_active(), " human=", h.is_human, " alive=", h.alive, " role=", h.role, " playing=", main.is_playing(), " has_ball=", h.has_ball, " cd=", h.catch_cd)
			h.request_catch()
			var states := []
			for k in range(8):
				await _wait(0.25)
				var act := -1
				var locked := false
				if h._anim_ctrl != null:
					act = h._anim_ctrl.get_current_action()
					locked = h._anim_ctrl._current_is_action_locked
				if h._anim_ctrl != null and false:
					var ac = h._anim_ctrl
					print("CATCHD ", ac._current_clip_def.clip_name if ac._current_clip_def else "null", " pos=", ac.anim_player.current_animation_position, " slice=", ac._current_slice_start, "-", ac._current_slice_end, " playing=", ac.anim_player.is_playing(), " cur=", ac.anim_player.current_animation, " completed=", ac._current_action_completed, " blend=", ac._blend_remaining, " looping=", ac._current_is_looping, " audit=", h._mummy_audit, " speed=", ac.anim_player.speed_scale, " active=", ac.anim_player.active, " callback=", ac.anim_player.callback_mode_process)
				states.append("t%.2f cd%.2f anim=%s act=%d lock=%s" % [h.catch_timer, h.catch_cd, h._mummy_anim, act, str(locked)])
			print("CATCHP ", c, " try", i, " ", states)
	print("CATCHP done")
	get_tree().quit()
