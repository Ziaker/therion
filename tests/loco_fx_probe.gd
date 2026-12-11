extends Node
const MainScene: PackedScene = preload("res://main.tscn")
const AnimOverrides = preload("res://scripts/lab/anim_overrides.gd")
func _wait(sec: float) -> void:
	await get_tree().create_timer(sec).timeout
func _drive(p, vel: Vector3, spr: bool) -> String:
	p.set("sprinting", spr)
	p.velocity = vel
	if p._anim_ctrl != null:
		p._anim_ctrl.update_locomotion(vel, true, spr, false, 0.0)
		p._anim_ctrl.step(0.05)
		return p._module_key_for_action(p._anim_ctrl.get_current_action())
	return p._loco_fx_key("run")
func _ready() -> void:
	AnimOverrides.persist = false
	await _wait(0.3)
	var main := MainScene.instantiate()
	add_child(main)
	await _wait(0.4)
	main.toggle_anim_lab()
	var lab = main.anim_lab
	await _wait(0.8)
	for c in ["ronin", "badboon", "mummy"]:
		lab._set_character(c)
		await _wait(0.5)
		var p = lab._subject
		AnimOverrides.set_fx(c, "sprint", {"echo_out_on": true, "echo_out_str": 1.2, "echo_out_dur": 0.4, "echo_in_on": false, "dir": 0})
		var kw := _drive(p, Vector3(1.5, 0, 0), false)
		var kr := _drive(p, Vector3(6.0, 0, 0), false)
		var ks := _drive(p, Vector3(9.5, 0, 0), true)
		var fx_w: bool = AnimOverrides.fx_any_on(AnimOverrides.get_fx(c, kw))
		var fx_r: bool = AnimOverrides.fx_any_on(AnimOverrides.get_fx(c, kr))
		var fx_s: bool = AnimOverrides.fx_any_on(AnimOverrides.get_fx(c, ks))
		print("LOCO ", c, " keys walk/run/sprint=", kw, "/", kr, "/", ks, " fx_on(walk,run,sprint)=", fx_w, ",", fx_r, ",", fx_s, " binding_sprint=", p.get_anim_binding("sprint"))
	print("LOCO done")
	get_tree().quit()
