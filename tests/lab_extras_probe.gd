extends Node
const MainScene: PackedScene = preload("res://main.tscn")
func _wait(sec: float) -> void:
	await get_tree().create_timer(sec, true, false, true).timeout
func _ready() -> void:
	await _wait(0.3)
	var main := MainScene.instantiate()
	add_child(main)
	await _wait(0.4)
	main.toggle_anim_lab()
	var lab = main.anim_lab
	var x = lab._x
	await _wait(0.8)
	print("XP tabs=", lab._tabs_count() if lab.has_method("_tabs_count") else "?", " human=", lab._subject.is_human)
	var steps := [
		["catch", func(): await x.act_catch()],
		["parry", func(): await x.act_parry()],
		["feint", func(): await x.act_feint()],
		["pass", func(): await x.act_pass()],
		["throw", func(): await x.act_throw()],
		["special", func(): await x.act_special()],
		["skyjump", func(): await x.act_sky(false)],
		["skystrike", func(): await x.act_sky(true)],
		["dodge_vs_ball", func(): await x.act_dodge_vs_ball(true)],
		["control", func(): await x.act_dodge_vs_ball(false)],
		["hit_subject", func(): await x.act_hit()],
	]
	for st in steps:
		await st[1].call()
		print("XP ", st[0], " -> ", lab._status.text)
		await _wait(0.3)
	x._t_who.select(1)
	await x.act_hit()
	print("XP hit_dummy -> ", lab._status.text)
	x.align_side_by_side()
	await _wait(0.6)
	print("XP align -> ", lab._status.text)
	x.undo_align()
	print("XP measure ", x._measure_text(lab._subject, "S"))
	print("XP measure ", x._measure_text(lab._dummy, "D"))
	x.set_dummy_character("ronin")
	await _wait(0.3)
	print("XP dummy -> ", lab._status.text, " h=", x._measure_text(lab._dummy, "D"))
	x.give_ball(lab._subject)
	print("XP give has_ball=", lab._subject.has_ball, " held=", lab._subject.held_ball != null)
	x.give_ball(lab._dummy)
	print("XP give2 subj=", lab._subject.has_ball, " dummy=", lab._dummy.has_ball)
	x._gpause.button_pressed = true
	await _wait(0.3)
	print("XP time_scale paused=", Engine.time_scale)
	lab._ball.call("launch", Vector3(0, 3, 0), Vector3(10, 0, 0), lab._subject, 0, 10.0)
	var a = lab._ball.global_position
	await x.step_frames(5)
	var b = lab._ball.global_position
	print("XP step moved=", snappedf(a.distance_to(b), 0.001))
	x._gpause.button_pressed = false
	await _wait(0.2)
	print("XP time_scale resumed=", Engine.time_scale)
	x.save_scale()
	print("XP save_scale -> ", lab._status.text)
	x.set_arena(1)
	await _wait(0.5)
	print("XP arena -> ", lab._status.text, " subj_valid=", is_instance_valid(lab._subject), " state=", main.match_state)
	x.set_arena(0)
	x.bring_all()
	x.park_others()
	x.restore_lab()
	x.copy_values()
	print("XP copy -> ", lab._status.text)
	x.screenshot()
	await _wait(0.6)
	print("XP shot -> ", lab._status.text)
	x.toggle_record()
	await _wait(1.5)
	x.toggle_record()
	await _wait(6.0)
	print("XP rec -> ", lab._status.text)
	x.save_state()
	print("XP done")
	get_tree().quit()
