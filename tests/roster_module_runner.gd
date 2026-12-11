extends Node
## Prova que Badboon/Ronin usam o modulo de animacao em partida real: acao do controlador por estado, escala, KO, reset.
const MainScene: PackedScene = preload("res://main.tscn")
func _act(p) -> String:
	return AnimActions.action_name(p._anim_ctrl.get_current_action())
func _wait(n: int) -> void:
	for i in range(n):
		await get_tree().process_frame
func _ready() -> void:
	await _wait(8)
	var main := MainScene.instantiate()
	add_child(main)
	await _wait(8)
	var fails := 0
	for id in ["badboon", "ronin"]:
		main._select_human_character(id)
		main.start_match()
		await _wait(40)
		var h = main.human
		var has_ctrl: bool = h._anim_ctrl != null and h._anim_ctrl.is_bound()
		var def_id := String(h._anim_ctrl.character_def.id) if has_ctrl else "-"
		var scale0: float = (h._mummy_model as Node3D).scale.y
		var idle := _act(h)
		var run := ""
		for i in range(20):
			h.velocity = Vector3(6.0, 0, 0)
			h._mummy_update_anim(6.0)
			await get_tree().process_frame
			h.velocity = Vector3(6.0, 0, 0)
		run = _act(h)
		h.velocity = Vector3.ZERO
		h.take_damage(10.0, null, null)
		await _wait(8)
		var hit := _act(h)
		await _wait(60)
		h._anim_ctrl.cancel_action()
		var parry := ""
		for i in range(6):
			h.parry_timer = 0.4
			h._mummy_update_anim(0.0)
			await get_tree().process_frame
		parry = _act(h)
		h.parry_timer = 0.0
		await _wait(60)
		h.knock_out(Vector3(-4, 2, 0))
		await _wait(10)
		var ko := _act(h)
		var scale1: float = (h._mummy_model as Node3D).scale.y
		main.start_match()
		await _wait(30)
		var after := _act(main.human)
		var ok: bool = has_ctrl and idle == "IDLE" and run == "RUN" and hit == "HIT_LIGHT" and parry == "PARRY" and ko == "KO" and after == "IDLE" and absf(scale0 - scale1) < 0.08 * scale0
		if not ok:
			fails += 1
		print("MODULE_CHECK ", id, " ctrl=", has_ctrl, " def=", def_id, " scale=", snappedf(scale0, 0.01), "/", snappedf(scale1, 0.01), " idle=", idle, " run=", run, " hit=", hit, " parry=", parry, " ko=", ko, " apos_reset=", after, " ok=", ok)
	print("MODULE_RESULT fails=", fails)
	get_tree().quit(1 if fails > 0 else 0)
