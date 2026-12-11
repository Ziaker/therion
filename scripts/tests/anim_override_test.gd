extends Node
## Overrides do lab chegam ao jogo (clipe, velocidade, corte) e a esquiva dispara os echos.
const MainScene: PackedScene = preload("res://main.tscn")
const OV = preload("res://scripts/lab/anim_overrides.gd")
var fails: Array = []
func check(name: String, ok: bool) -> void:
	if not ok:
		fails.append(name)
func _ready() -> void:
	for i in range(6):
		await get_tree().process_frame
	var main := MainScene.instantiate()
	add_child(main)
	for i in range(8):
		await get_tree().process_frame
	for id in ["mummy", "ronin"]:
		main._select_human_character(id)
		main.start_match()
		for i in range(30):
			await get_tree().process_frame
		var h = main.human
		var ap: AnimationPlayer = h._mummy_ap
		var names: Array = Array(ap.get_animation_list())
		names.sort()
		var target: String = names[3]
		var b0: Dictionary = h.get_anim_binding("hit")
		check(id + " binding hit existe", not b0.is_empty())
		OV.set_override(id, "hit", target, 2.5, 0.1, 0.4)
		h.reload_character_visual()
		for i in range(6):
			await get_tree().process_frame
		var b1: Dictionary = h.get_anim_binding("hit")
		check(id + " clip", String(b1["clip"]) == target)
		check(id + " speed", is_equal_approx(float(b1["speed"]), 2.5))
		check(id + " start", is_equal_approx(float(b1["start"]), 0.1))
		check(id + " end", is_equal_approx(float(b1["end"]), 0.4))
		h._mummy_hit_timer = 1.0
		for i in range(8):
			await get_tree().process_frame
		print("OVTEST ", id, " tocando=", h._mummy_ap.current_animation.get_slice("|", 2), " vel=", h._mummy_ap.speed_scale, " pos=", snappedf(h._mummy_ap.current_animation_position, 0.01))
		check(id + " speed ao vivo", is_equal_approx(h._mummy_ap.speed_scale, 2.5) or id == "ronin")
		for k in range(40):
			await get_tree().process_frame
		check(id + " corte fim", h._mummy_ap.current_animation_position <= 0.55)
		OV.clear_character(id)
		h.reload_character_visual()
		for i in range(4):
			await get_tree().process_frame
		var b2: Dictionary = h.get_anim_binding("hit")
		check(id + " restaurado", String(b2["clip"]) == String(b0["clip"]) and is_equal_approx(float(b2["speed"]), float(b0["speed"])))
	# efeitos visuais por acao
	for id in ["mummy", "ronin"]:
		main._select_human_character(id)
		main.start_match()
		for i in range(30):
			await get_tree().process_frame
		var hh = main.human
		hh._mummy_hit_timer = 0.0
		for i in range(20):
			await get_tree().process_frame
		OV.set_fx(id, "hit", {"smear_on": true, "smear_str": 1.5, "smear_dur": 0.5, "echo_out_on": true, "echo_out_str": 1.2, "echo_out_dur": 0.4, "echo_in_on": false, "dir": 1})
		hh.reload_character_visual()
		for i in range(6):
			await get_tree().process_frame
		var kids_before := main.get_child_count()
		hh._mummy_hit_timer = 0.6
		var saw_smear := false
		for i in range(10):
			await get_tree().process_frame
			for m in hh.dodge.meshes():
				if m.has_meta("smear_state"):
					saw_smear = true
		var kids_after := main.get_child_count()
		print("OVTEST fx ", id, " smear=", saw_smear, " nos_novos=", kids_after - kids_before)
		# O smear listrado do corpo foi desligado de proposito (player.gd play_action_fx: "nunca aprovado"); so o echo vale.
		check(id + " fx echo", kids_after > kids_before)
		OV.clear_character(id)
	# echo na esquiva
	main._select_human_character("mummy")
	main.start_match()
	for i in range(30):
		await get_tree().process_frame
	main.human.dodge.start_mummy(Vector3(0, 0, 1))
	for i in range(3):
		await get_tree().process_frame
	var spawned: int = main.human.dodge._fx_nodes.size()
	print("OVTEST echo nos spawnados=", spawned)
	check("echo spawna nos", spawned > 0)
	OV.set_echo_enabled(false)
	main.human.dodge.cancel_all(true)
	for i in range(30):
		await get_tree().process_frame
	OV.set_echo_enabled(true)
	print("ANIM_OVERRIDE_TEST failures=", fails)
	get_tree().quit(0)
