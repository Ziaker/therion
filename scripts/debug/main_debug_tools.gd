extends RefCounted

## Ferramentas de debug/teste extraidas de main.gd (comportamento identico).
## Acesso ao jogo via `gm` (main). Carregado sob demanda por main._dbg().

var gm: Node


func _init(p_main: Node) -> void:
	gm = p_main


func _handle_cmdline() -> void:
	var args = OS.get_cmdline_user_args()
	if args.has("--anim-lab"):
		await gm.get_tree().create_timer(0.3).timeout
		gm.toggle_anim_lab()
		return
	if args.has("--hud-lab"):
		await gm.get_tree().create_timer(0.25).timeout
		gm._toggle_hud_lab()
		return
	if args.has("--capture-menu"):
		await gm.get_tree().create_timer(1.2).timeout
		await gm._capture("menu")
		await gm.get_tree().create_timer(0.2).timeout
		gm.get_tree().quit()
		return
	if args.has("--capture-player"):
		gm.start_match()
		await gm.get_tree().create_timer(0.8).timeout
		Input.warp_mouse(gm.get_viewport().get_visible_rect().size * Vector2(0.58, 0.52))
		await gm.get_tree().create_timer(0.4).timeout
		await gm._capture("player")
		await gm.get_tree().create_timer(0.2).timeout
		gm.get_tree().quit()
		return
	if args.has("--capture-game"):
		gm._autoplay = true
		gm.start_match()
		await gm.get_tree().create_timer(2.5).timeout
		await gm._capture("game_1")
		await gm.get_tree().create_timer(2.4).timeout
		await gm._capture("game_2")
		await gm.get_tree().create_timer(0.2).timeout
		gm.get_tree().quit()
		return
	if args.has("--capture-damage-numbers"):
		gm._autoplay = false
		gm.start_match()
		await gm.get_tree().create_timer(0.5).timeout
		for p in gm.players:
			p.set_physics_process(false)
		var shooter = gm.inner_team[0][0]
		var victim = gm.inner_team[1][0]
		shooter.global_position = Vector3(5.5, 0.03, 0.0)
		victim.global_position = Vector3(0.0, 0.03, 0.0)
		victim.catch_cd = 999.0
		victim.catch_timer = 0.0
		victim.parry_timer = 0.0
		victim._ai_timer = 999.0
		victim._ai_dir = Vector3.ZERO
		var cam2 = Camera3D.new()
		cam2.fov = 50.0
		gm.add_child(cam2)
		cam2.global_position = Vector3(3.4, 2.6, 5.6)
		cam2.look_at(Vector3(2.2, 1.2, 0.0), Vector3.UP)
		cam2.current = true
		if gm.hud_root:
			gm.hud_root.visible = false
		if gm.reticle:
			gm.reticle.visible = false
		var b0 = gm.balls[0]
		var origin = shooter.global_position + Vector3(-0.7, 1.1, 0.0)
		var hp_victim = float(victim.get("hp"))
		b0.launch(origin, gm.compute_launch_velocity(origin, victim.global_position + Vector3(0.0, 1.0, 0.0), 22.0),
			shooter, shooter.team, 20.0)
		for i in range(40):
			await gm.get_tree().create_timer(0.05).timeout
			if float(victim.get("hp")) < hp_victim:
				break
		print("DMG_DEMO dealt victim_hp=%.1f" % float(victim.get("hp")))
		await gm.get_tree().create_timer(0.18).timeout
		await gm._capture_to("res://captures/damage_number_dealt.png")
		await gm.get_tree().create_timer(1.2).timeout
		shooter.global_position = Vector3(0.0, 0.03, 0.0)
		victim.global_position = Vector3(-6.0, 0.03, 0.0)
		shooter.catch_cd = 999.0
		shooter.catch_timer = 0.0
		shooter.parry_timer = 0.0
		shooter._ai_timer = 999.0
		var b1 = gm.balls[1]
		var origin2 = victim.global_position + Vector3(0.7, 1.1, 0.0)
		var hp_human = float(shooter.get("hp"))
		b1.launch(origin2, gm.compute_launch_velocity(origin2, shooter.global_position + Vector3(0.0, 1.0, 0.0), 24.0),
			victim, victim.team, 24.0)
		cam2.global_position = Vector3(-3.4, 2.6, 5.6)
		cam2.look_at(Vector3(-2.2, 1.2, 0.0), Vector3.UP)
		for i in range(40):
			await gm.get_tree().create_timer(0.05).timeout
			if float(shooter.get("hp")) < hp_human:
				break
		print("DMG_DEMO taken human_hp=%.1f" % float(shooter.get("hp")))
		await gm.get_tree().create_timer(0.18).timeout
		await gm._capture_to("res://captures/damage_number_taken.png")
		await gm.get_tree().create_timer(0.3).timeout
		gm.get_tree().quit()
		return
	if args.has("--dodge-key-test"):
		gm._autoplay = false
		gm.start_match()
		await gm.get_tree().create_timer(0.9).timeout
		var ev = InputEventKey.new()
		ev.keycode = KEY_C
		ev.pressed = true
		gm._unhandled_input(ev)
		await gm.get_tree().create_timer(0.10).timeout
		print("DODGE_KEY active=%s pos=%s floor=%s" % [
			str(gm.human.dodge.human_active if gm.human.get("dodge") != null else false),
			str(gm.human.global_position), str(gm.human.is_on_floor())])
		await gm.get_tree().create_timer(0.25).timeout
		print("DODGE_KEY_END pos=%s hp=%.0f" % [str(gm.human.global_position), gm.human.hp])
		gm.get_tree().quit()
		return
	if args.has("--capture-dash-vfx"):
		gm._autoplay = true
		gm.start_match()
		await gm.get_tree().create_timer(0.8).timeout
		var md = gm.inner_team[1][0]
		var stage = Vector3(-4.0, 0.03, 0.0)
		for p in gm.players:
			if p != md:
				p.set_physics_process(false)
				p.visible = false
		for b in gm.balls:
			b.set_physics_process(false)
			b.collision_layer = 0
			b.collision_mask = 0
			b.visible = false
		if gm.hud_root:
			gm.hud_root.visible = false
		if gm.reticle:
			gm.reticle.visible = false
		var cam2 = Camera3D.new()
		cam2.fov = 40.0
		gm.add_child(cam2)
		cam2.global_position = stage + Vector3(3.2, 3.3, 4.6)
		cam2.look_at(stage + Vector3(0.0, 0.75, 0.0), Vector3.UP)
		cam2.current = true
		var layer = CanvasLayer.new()
		gm.add_child(layer)
		var label = Label.new()
		label.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_WIDE)
		label.offset_top = -96.0
		label.offset_bottom = -28.0
		label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		label.add_theme_font_size_override("font_size", 34)
		label.add_theme_color_override("font_color", Color("#f8efda"))
		label.add_theme_color_override("font_outline_color", Color("#0b1114"))
		label.add_theme_constant_override("outline_size", 7)
		layer.add_child(label)
		# Direções relativas ao corpo: a mímia encara +X (quadra adversária).
		var takes = [
			[Vector3(1.0, 0.0, 0.0), "FRENTE"],
			[Vector3(0.0, 0.0, -1.0), "DIREITA"],
			[Vector3(-1.0, 0.0, 0.0), "TRÁS"],
			[Vector3(0.0, 0.0, 1.0), "ESQUERDA"],
		]
		await gm.get_tree().create_timer(0.6).timeout
		for t in takes:
			label.text = "ESQUIVA  ·  " + str(t[1])
			md.reset_for_match(stage)
			md.capture_idle = true
			await gm.get_tree().create_timer(0.5).timeout
			print("DASH_TAKE %s before pos=%s floor=%s" % [str(t[1]), str(md.global_position), str(md.is_on_floor())])
			md.dodge.start_mummy(t[0])
			print("DASH_TAKE %s active=%s dir=%s speed=%.2f" % [str(t[1]), str(md.dodge.mummy_active), str(md.dodge.mummy_dir), float(md.dodge.mummy_speed)])
			await gm.get_tree().create_timer(0.45).timeout
			print("DASH_TAKE %s after pos=%s active=%s" % [str(t[1]), str(md.global_position), str(md.dodge.mummy_active)])
			await gm.get_tree().create_timer(0.95).timeout
		label.text = ""
		await gm.get_tree().create_timer(0.4).timeout
		gm.get_tree().quit()
		return
	if args.has("--capture-player-dodge"):
		gm._autoplay = false
		gm.start_match()
		await gm.get_tree().create_timer(0.8).timeout
		var stage = Vector3(6.0, 0.03, 0.0)
		for p in gm.players:
			if p != gm.human:
				p.set_physics_process(false)
				p.visible = false
		for b in gm.balls:
			b.set_physics_process(false)
			b.collision_layer = 0
			b.collision_mask = 0
			b.visible = false
		gm.human.call("_set_marker_visible", false)
		gm._lock_aim = true
		if gm.hud_root:
			gm.hud_root.visible = false
		if gm.reticle:
			gm.reticle.visible = false
		var cam2 = Camera3D.new()
		cam2.fov = 40.0
		gm.add_child(cam2)
		cam2.global_position = stage + Vector3(3.2, 3.3, 4.6)
		cam2.look_at(stage + Vector3(0.0, 0.75, 0.0), Vector3.UP)
		cam2.current = true
		var layer = CanvasLayer.new()
		gm.add_child(layer)
		var label = Label.new()
		label.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_WIDE)
		label.offset_top = -96.0
		label.offset_bottom = -28.0
		label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		label.add_theme_font_size_override("font_size", 34)
		label.add_theme_color_override("font_color", Color("#f8efda"))
		label.add_theme_color_override("font_outline_color", Color("#0b1114"))
		label.add_theme_constant_override("outline_size", 7)
		layer.add_child(label)
		# Relativas ao corpo do jogador: ele encara -X.
		var takes = [
			[Vector3(-1.0, 0.0, 0.0), "FRENTE"],
			[Vector3(0.0, 0.0, 1.0), "DIREITA"],
			[Vector3(1.0, 0.0, 0.0), "TRÁS"],
			[Vector3(0.0, 0.0, -1.0), "ESQUERDA"],
		]
		await gm.get_tree().create_timer(0.6).timeout
		for t in takes:
			label.text = "ESQUIVA (JOGADOR)  ·  " + str(t[1])
			gm.human.reset_for_match(stage)
			gm.human.capture_hide_marker = true
			gm.human.call("_set_marker_visible", false)
			await gm.get_tree().create_timer(0.5).timeout
			var ok: bool = gm.human.request_dodge(t[0])
			print("PLAYER_DODGE %s ok=%s pos=%s" % [str(t[1]), str(ok), str(gm.human.global_position)])
			await gm.get_tree().create_timer(1.4).timeout
		label.text = ""
		await gm.get_tree().create_timer(0.4).timeout
		gm.get_tree().quit()
		return
	if args.has("--capture-run-smear"):
		gm._autoplay = false
		gm.start_match()
		await gm.get_tree().create_timer(0.8).timeout
		for p in gm.players:
			if p != gm.human:
				p.set_physics_process(false)
				p.visible = false
		for b in gm.balls:
			b.set_physics_process(false)
			b.collision_layer = 0
			b.collision_mask = 0
			b.visible = false
		gm.human.capture_hide_marker = true
		gm.human.call("_set_marker_visible", false)
		gm._lock_aim = true
		if gm.hud_root:
			gm.hud_root.visible = false
		if gm.reticle:
			gm.reticle.visible = false
		var layer = CanvasLayer.new()
		gm.add_child(layer)
		var label = Label.new()
		label.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_WIDE)
		label.offset_top = -96.0
		label.offset_bottom = -28.0
		label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		label.add_theme_font_size_override("font_size", 34)
		label.add_theme_color_override("font_color", Color("#f8efda"))
		label.add_theme_color_override("font_outline_color", Color("#0b1114"))
		label.add_theme_constant_override("outline_size", 7)
		layer.add_child(label)
		label.text = "CORRIDA / SPRINT"
		gm.human.debug_sprint = true
		await gm.get_tree().create_timer(0.4).timeout
		_send_key(KEY_A, true)
		await gm.get_tree().create_timer(1.0).timeout
		_send_key(KEY_A, false)
		gm.human.debug_sprint = false
		label.text = ""
		await gm.get_tree().create_timer(0.6).timeout
		gm.get_tree().quit()
		return
	if args.has("--guardian-demo"):
		gm._autoplay = true
		gm.start_match()
		await gm.get_tree().create_timer(16.0).timeout
		gm.get_tree().quit()
		return
	if args.has("--capture-mummy"):
		gm._autoplay = true
		gm.start_match()
		await gm.get_tree().create_timer(0.6).timeout
		gm._capture_focus = gm.inner_team[1][0]
		gm._snap_camera()
		await gm.get_tree().create_timer(7.0).timeout
		gm.get_tree().quit()
		return
	if args.has("--capture-mummy-match"):
		gm._autoplay = true
		gm.start_match()
		await gm.get_tree().create_timer(1.0).timeout
		gm._capture_focus = gm.inner_team[1][0]
		gm._snap_camera()
		await gm.get_tree().create_timer(120.0).timeout
		gm.get_tree().quit()
		return
	if args.has("--showcase-dodge"):
		gm._autoplay = true
		gm.start_match()
		await gm.get_tree().create_timer(1.0).timeout
		var md = gm.inner_team[1][0]
		var spawn: Vector3 = gm.inner_spawns[1][0]
		gm._capture_focus = md
		var cam2 = Camera3D.new()
		cam2.fov = 48.0
		gm.add_child(cam2)
		cam2.global_position = spawn + Vector3(0, 3.2, 9.0)
		cam2.look_at(spawn + Vector3(0, 1.0, 0), Vector3.UP)
		cam2.current = true
		var t = 0.0
		var next_dash = 2.0
		while t < 60.0:
			await gm.get_tree().create_timer(0.5).timeout
			t += 0.5
			if t >= next_dash:
				if is_instance_valid(md):
					md.reset_for_match(spawn)
					md.force_mummy_dash()
				next_dash += 9.0
		gm.get_tree().quit()
		return
	if args.has("--showcase-dodge-slow"):
		gm._autoplay = true
		gm.start_match()
		await gm.get_tree().create_timer(1.0).timeout
		var md = gm.inner_team[1][0]
		var dashes = 10
		var start = Vector3(-8.0, 0.03, 0.0)
		gm._capture_focus = md
		md.global_position = start
		var box = AABB()
		var has_box = false
		for _m in md.find_children("*", "MeshInstance3D", true, false):
			var _mi = _m as MeshInstance3D
			if _mi == null or _mi.mesh == null:
				continue
			var _b: AABB = _mi.global_transform * _mi.mesh.get_aabb()
			if not has_box:
				box = _b
				has_box = true
			else:
				box = box.merge(_b)
		var focus_pos: Vector3 = md.global_position + Vector3(0, 1.0, 0)
		if has_box:
			focus_pos = box.get_center()
		var cam2 = Camera3D.new()
		cam2.fov = 42.0
		gm.add_child(cam2)
		cam2.global_position = focus_pos + Vector3(0, 2.0, 6.0)
		cam2.look_at(focus_pos + Vector3(0, 0.1, 0), Vector3.UP)
		cam2.current = true
		for i in range(dashes):
			md.global_position = start
			md.velocity = Vector3.ZERO
			await gm.get_tree().create_timer(1.2).timeout
			Engine.time_scale = 0.18
			md.force_mummy_dash()
			await gm.get_tree().create_timer(2.6, true, false, true).timeout
			Engine.time_scale = 1.0
			await gm.get_tree().create_timer(1.8).timeout
		await gm.get_tree().create_timer(1.0).timeout
		gm.get_tree().quit()
		return
	if args.has("--audit-mummy"):
		gm._autoplay = true
		gm.start_match()
		await gm.get_tree().create_timer(0.9).timeout
		var m = gm.inner_team[1][0]
		gm._capture_focus = m
		gm._snap_camera()
		m.set_physics_process(false)
		m.collision_layer = 0
		var layer = CanvasLayer.new()
		gm.add_child(layer)
		var bar = ColorRect.new()
		bar.position = Vector2(0, 168)
		bar.size = Vector2(gm.get_viewport().get_visible_rect().size.x, 74)
		bar.color = Color(0.04, 0.07, 0.09, 0.88)
		layer.add_child(bar)
		var label = Label.new()
		label.position = Vector2(0, 168)
		label.size = Vector2(gm.get_viewport().get_visible_rect().size.x, 74)
		label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		label.add_theme_font_size_override("font_size", 38)
		label.add_theme_color_override("font_color", gm.YELLOW)
		label.add_theme_color_override("font_outline_color", gm.INK)
		label.add_theme_constant_override("outline_size", 8)
		layer.add_child(label)
		var states = [
			["0137_00", "IDLE", 1.4, true, 1.0],
			["0137_01", "CORRIDA (1.25x)", 1.4, true, 1.25],
			["0137_11", "ATAQUE / DISPARO", 1.6, false, 1.0],
			["0137_10", "RECEBER DANO", 1.4, false, 1.0],
			["0137_32", "PARRY / TAPA", 1.6, false, 1.0],
			["0137_12", "SEGURAR / BLOQUEAR", 1.6, false, 1.0],
			["0137_30", "DERROTADO / TIME OUT", 2.6, false, 1.0],
			["0137_50", "DANÇA DA VITÓRIA", 3.0, true, 1.0],
		]
		for s in states:
			label.text = str(s[0]) + "  —  " + str(s[1])
			m.mummy_audit_play(str(s[0]), s[3], s[4])
			await gm.get_tree().create_timer(s[2]).timeout
		gm.get_tree().quit()
		return
	if args.has("--sim"):
		gm._autoplay = true
		gm.start_match()
		Engine.time_scale = 4.0
		var deadline = Time.get_ticks_msec() + 80000
		while gm.match_state == gm.MatchState.PLAYING and Time.get_ticks_msec() < deadline:
			await gm.get_tree().create_timer(0.35).timeout
		var a0 = gm._alive_inner(0)
		var a1 = gm._alive_inner(1)
		var h0 = gm._team_hp(0)
		var h1 = gm._team_hp(1)
		var title = gm.result_title.text if gm.result_title else ""
		var ok = gm.match_state == gm.MatchState.RESULT
		print("SIM_RESULT ok=%s state=%d inner0=%d inner1=%d hp0=%d hp1=%d time=%.1f title=%s" % [ok, gm.match_state, a0, a1, int(h0), int(h1), gm.time_left, title])
		await gm.get_tree().create_timer(0.7).timeout
		gm.get_tree().quit(0 if ok else 1)
		return
	if args.has("--capture-vfx"):
		gm.start_match()
		gm.human.debug_sprint = true
		await gm.get_tree().create_timer(0.4).timeout
		_send_key(KEY_A, true)
		await gm.get_tree().create_timer(0.18).timeout
		await gm._capture("vfx_ramps")
		await gm.get_tree().create_timer(0.8).timeout
		await gm._capture("vfx_dash")
		await gm.get_tree().create_timer(0.6).timeout
		_send_key(KEY_A, false)
		gm.human.debug_sprint = false
		gm.spawn_impact_vfx(gm.human.global_position + Vector3(0.0, 1.0, 1.5), 6.0)
		await gm.get_tree().create_timer(0.18).timeout
		await gm._capture("vfx_impact")
		if gm._atmo and gm._atmo.has_method("burst"):
			gm._atmo.burst()
		await gm.get_tree().create_timer(0.35).timeout
		await gm._capture("vfx_wind")
		await gm.get_tree().create_timer(0.3).timeout
		gm.get_tree().quit()
		return
	if args.has("--capture-trail"):
		gm.start_match()
		gm.human.debug_sprint = true
		await gm.get_tree().create_timer(0.5).timeout
		_send_key(KEY_A, true)
		await gm.get_tree().create_timer(1.0).timeout
		await gm._capture("trail_1")
		await gm.get_tree().create_timer(0.8).timeout
		await gm._capture("trail_2")
		await gm.get_tree().create_timer(0.6).timeout
		_send_key(KEY_A, false)
		gm.human.debug_sprint = false
		await gm.get_tree().create_timer(0.5).timeout
		await gm._capture("trail_3")
		await gm.get_tree().create_timer(0.2).timeout
		gm.get_tree().quit()
		return
	if args.has("--input-test"):
		_test_input.call_deferred()
		return
	if args.has("--ko-test"):
		_test_ko.call_deferred()
		return
	if args.has("--capture-ball"):
		_capture_ball_anim.call_deferred()
		return
	if args.has("--capture-ball-fx"):
		_capture_ball_fx.call_deferred()
		return
	if args.has("--camera-test"):
		_test_camera.call_deferred()
		return
	if args.has("--camera-audit"):
		_camera_audit.call_deferred()
		return
	if args.has("--capture-camera"):
		_capture_camera_ab.call_deferred()
		return
	if args.has("--capture-camera-profiles"):
		_capture_camera_profiles.call_deferred()
		return
	if args.has("--capture-options"):
		_capture_options.call_deferred()
		return
	if args.has("--filter-test"):
		gm._test_filters.call_deferred()
		return
	if args.has("--capture-filter"):
		gm._capture_filter_stills.call_deferred()
		return
	if args.has("--filter-demo"):
		gm._run_filter_demo.call_deferred()
		return
	if args.has("--filter-slider-demo"):
		gm._run_filter_slider_demo.call_deferred()
		return
	if args.has("--filter-reference-source"):
		gm._capture_filter_reference_source.call_deferred()
		return
	if args.has("--filter-reference"):
		gm._capture_filter_reference_outputs.call_deferred()
		return
	if args.has("--filter-sweep"):
		gm._capture_filter_sweep.call_deferred()
		return
	if args.has("--capture-filter-reticle"):
		gm._capture_filter_reticle.call_deferred()
		return
	if args.has("--filter-resolutions"):
		gm._capture_filter_resolutions.call_deferred()
		return
	if args.has("--filter-bench"):
		gm._run_filter_bench.call_deferred()
		return
	if args.has("--filter-bench-ref"):
		gm._run_filter_bench_reference.call_deferred()
		return
	if args.has("--filter-preview-test"):
		gm._test_filter_preview_animation.call_deferred()
		return
	if args.has("--filter-layout"):
		gm._debug_filter_layout.call_deferred()
		return
	if args.has("--filter-persist-write"):
		gm._filter_persist_write.call_deferred()
		return
	if args.has("--filter-persist-read"):
		gm._filter_persist_read.call_deferred()
		return
	if args.has("--capture-filter-ab"):
		gm._capture_filter_ab.call_deferred()
		return
	if args.has("--smear-all"):
		_test_smear_all.call_deferred()
		return
	if args.has("--hit-test"):
		_test_real_hit.call_deferred()
		return
	if args.has("--gameplay-test"):
		push_warning("--gameplay-test é legado; use scripts/tests/physical_gameplay_test.gd")
		print("GAMEPLAY_TEST_LEGACY use: godot --headless --path . --script res://scripts/tests/physical_gameplay_test.gd")
		gm.get_tree().quit(2)
		return
	if args.has("--hitstop-test"):
		_test_hitstop.call_deferred()
		return
	if args.has("--parry-test"):
		_test_parry.call_deferred()
		return
	if args.has("--dodge-test"):
		_test_human_dodge.call_deferred()
		return


func _test_input() -> void:
	gm.start_match()
	for p in gm.players:
		if p != gm.human:
			p.set_physics_process(false)
	await gm.get_tree().create_timer(0.5).timeout
	var start_pos: Vector3 = gm.human.global_position
	_send_key(KEY_W, true)
	await gm.get_tree().create_timer(0.45).timeout
	_send_key(KEY_W, false)
	await gm.get_tree().create_timer(0.1).timeout
	var moved: float = gm.human.global_position.distance_to(start_pos)

	# arremesso
	var b = gm.balls[0]
	b.capture(gm.human)
	gm.human.has_ball = true
	gm.human.held_ball = b
	gm.human._held_mesh.visible = true
	gm.aim_point = gm.inner_team[1][0].global_position
	_send_mouse_click()
	await gm.get_tree().create_timer(0.35).timeout
	var thrown: bool = not gm.human.has_ball

	# catch via input (RMB) + carga de especial
	gm.human.has_ball = false
	gm.human.held_ball = null
	gm.human._held_mesh.visible = false
	gm.human.catch_cd = 0.0
	gm.human.special_points = 0
	var catch_ball_obj = gm.balls[1]
	catch_ball_obj.team = 1
	# A bola precisa estar em voo para ser elegivel a catch (regra de Character Stats V1).
	catch_ball_obj.state = 1
	catch_ball_obj.linear_velocity = Vector3(-8.0, 0.0, 0.0)
	var hp_before: float = gm.human.hp
	_send_mouse_right_click()
	await gm.get_tree().create_timer(0.1).timeout
	gm.on_ball_hit(gm.human, catch_ball_obj, gm.human.global_position + Vector3(0, 1, 0))
	await gm.get_tree().process_frame
	var caught: bool = gm.human.hp == hp_before and gm.human.has_ball and gm.human.special_points == 1

	# especial
	var target = gm.inner_team[1][1]
	var enemy_hp_before: float = target.hp
	gm.human.special_points = 4
	var special_ball = gm.balls[2 % gm.balls.size()]
	special_ball.capture(gm.human)
	gm.human.has_ball = true
	gm.human.held_ball = special_ball
	gm.human._held_mesh.visible = true
	_send_key(KEY_E, true)
	await gm.get_tree().create_timer(0.1).timeout
	_send_key(KEY_E, false)
	await gm.get_tree().create_timer(0.2).timeout
	var special_ok: bool = target.hp < enemy_hp_before and gm.human.special_points == 0

	# troca de interno
	var old_human = gm.human
	_send_key(KEY_R, true)
	await gm.get_tree().create_timer(0.1).timeout
	_send_key(KEY_R, false)
	var switched: bool = gm.human != old_human

	_send_key(KEY_ESCAPE, true)
	await gm.get_tree().create_timer(0.1).timeout
	_send_key(KEY_ESCAPE, false)
	var paused = gm.match_state == gm.MatchState.PAUSED
	_send_key(KEY_ESCAPE, true)
	await gm.get_tree().create_timer(0.1).timeout
	_send_key(KEY_ESCAPE, false)
	var resumed = gm.match_state == gm.MatchState.PLAYING
	var ok = moved > 0.5 and thrown and caught and special_ok and switched and paused and resumed
	print("INPUT_TEST ok=%s moved=%.2f thrown=%s caught=%s special=%s switched=%s paused=%s resumed=%s" % [
		ok, moved, thrown, caught, special_ok, switched, paused, resumed
	])
	await gm.get_tree().create_timer(0.7).timeout
	gm.get_tree().quit(0 if ok else 1)

func _test_ko() -> void:
	gm._autoplay = false
	gm.start_match()
	for p in gm.players:
		p.set_physics_process(false)
	await gm.get_tree().create_timer(0.4).timeout
	var original = gm.human
	original.take_damage(999.0)
	await gm.get_tree().process_frame
	var switched: bool = gm.human != original and gm.human != null and gm.human.alive
	var still_playing: bool = gm.match_state == gm.MatchState.PLAYING
	for enemy in gm.inner_team[1]:
		if is_instance_valid(enemy) and enemy.alive:
			enemy.take_damage(999.0)
	await gm.get_tree().create_timer(0.2).timeout
	var ended: bool = gm.match_state == gm.MatchState.RESULT
	var title = gm.result_title.text if gm.result_title else ""
	var ok = switched and still_playing and ended and title == "VITÓRIA!"
	print("KO_TEST ok=%s switched=%s playing_after_switch=%s ended=%s title=%s" % [ok, switched, still_playing, ended, title])
	await gm.get_tree().create_timer(0.7).timeout
	gm.get_tree().quit(0 if ok else 1)

func _capture_ball_anim() -> void:
	gm.start_match()
	gm._autoplay = false
	gm.camera.current = false
	var cam = Camera3D.new()
	cam.projection = Camera3D.PROJECTION_PERSPECTIVE
	cam.fov = 32.0
	gm.add_child(cam)
	cam.current = true
	for p in gm.players:
		if p != gm.human:
			p.set_physics_process(false)
	var b = gm.balls[0]
	for i in range(gm.balls.size()):
		if gm.balls[i] != b:
			gm.balls[i].visible = false
			gm.balls[i].set_physics_process(false)
			gm.balls[i].collision_layer = 0
	gm.human.global_position = Vector3(3.0, 0.03, 0.0)
	var target = gm.inner_team[1][0]
	target.global_position = Vector3(-3.0, 0.03, 0.0)
	b.capture(gm.human)
	gm.human.has_ball = true
	gm.human.held_ball = b
	gm.human._held_mesh.visible = true
	gm.human._held_pop = 1.0
	gm._lock_aim = true
	gm.aim_point = target.global_position
	gm.human.aim_target = target.global_position
	if gm.hud_root:
		gm.hud_root.visible = false
	if gm.reticle:
		gm.reticle.visible = false
	await gm.get_tree().process_frame
	Engine.time_scale = 0.15
	gm.human.request_throw()
	for i in range(14):
		await gm.get_tree().create_timer(0.05).timeout
		if not gm.human.has_ball and gm.human.is_physics_processing():
			gm.human.set_physics_process(false)
			gm.human.set_human(false)
		var focus: Vector3 = gm.human._held_mesh.global_position if gm.human.has_ball and gm.human._held_mesh else b.global_position
		cam.global_position = focus + Vector3(0, 0.75, 5.4)
		cam.look_at(focus, Vector3.UP)
		await gm._capture("ballseq_%02d" % i)
	Engine.time_scale = 1.0
	gm.get_tree().quit()

# showcase das melhorias da bola na quadra real, com a câmera de gameplay
func _capture_ball_fx() -> void:
	gm._autoplay = false
	gm.start_match()
	if gm.human == null or not is_instance_valid(gm.human):
		Engine.time_scale = 1.0
		gm.get_tree().quit()
		return
	for p in gm.players:
		if is_instance_valid(p) and p != gm.human:
			p.set_physics_process(false)
	gm.human.global_position = Vector3(4.0, 0.03, 0.0)
	gm.human.velocity = Vector3.ZERO
	var target = gm.inner_team[1][0]
	target.global_position = Vector3(-4.0, 0.03, 0.0)
	target.velocity = Vector3.ZERO
	target.catch_cd = 999.0
	target.catch_timer = 0.0
	target._ai_timer = 999.0
	target._ai_dir = Vector3.ZERO
	gm._snap_camera()
	if gm.announce_label:
		gm.announce_label.visible = false
		gm._announce_timer = 0.0
	await gm.get_tree().process_frame
	var aim_screen: Vector2 = gm.camera.unproject_position(target.global_position + Vector3(0.0, 0.05, 0.0))
	Input.warp_mouse(aim_screen)
	var b = gm.balls[0]
	if b == null or not is_instance_valid(b):
		Engine.time_scale = 1.0
		gm.get_tree().quit()
		return

	Engine.time_scale = 0.45
	await gm.get_tree().create_timer(0.2).timeout

	# 1) voo: arco alto cruzando a câmera em terceira pessoa
	b.reset_to_spawn()
	b.launch(Vector3(4.0, 1.35, -1.5), Vector3(-13.0, 5.6, 5.0), gm.human, 0, 20.0)
	await gm.get_tree().create_timer(0.35).timeout
	await gm._capture("ballfx_flight")

	# 2) quique: mergulha e captura o contato com o piso
	if is_instance_valid(b) and b.is_flying():
		b.linear_velocity = Vector3(-2.5, -9.0, 1.5)
	var bounce_deadline = Time.get_ticks_msec() + 3000
	while Time.get_ticks_msec() < bounce_deadline:
		if not is_instance_valid(b):
			break
		if b.global_position.y <= 0.5 and b.linear_velocity.y > 0.0:
			break
		await gm.get_tree().physics_frame
	await gm.get_tree().create_timer(0.05).timeout
	await gm._capture("ballfx_bounce")

	# 3) arremesso real do humano e impacto no rival (fallback forçado se errar)
	b.reset_to_spawn()
	b.capture(gm.human)
	gm.human.has_ball = true
	gm.human.held_ball = b
	gm.human._held_mesh.visible = true
	gm.human._held_pop = 1.0
	gm._lock_aim = true
	gm.aim_point = target.global_position
	gm.human.aim_target = target.global_position
	gm._snap_camera()
	gm.human.request_throw()
	var release_deadline = Time.get_ticks_msec() + 1500
	while Time.get_ticks_msec() < release_deadline and gm.human.has_ball:
		await gm.get_tree().physics_frame
	gm._lock_aim = false
	if gm.human.has_ball and is_instance_valid(b):
		# fallback: lança direto se o arremesso não completar
		var hand: Vector3 = gm.human._held_mesh.global_position if gm.human._held_mesh else gm.human.global_position + Vector3(0.0, 1.2, 0.0)
		b.launch(hand, gm.compute_launch_velocity(hand, target.global_position + Vector3(0.0, 1.0, 0.0), 22.0), gm.human, 0, 20.0)
		gm.human.has_ball = false
		gm.human.held_ball = null
		if gm.human._held_mesh:
			gm.human._held_mesh.visible = false
	var hit_deadline = Time.get_ticks_msec() + 2500
	var hp_before: float = target.hp
	while Time.get_ticks_msec() < hit_deadline and is_instance_valid(b) and b.is_flying():
		await gm.get_tree().physics_frame
	if is_instance_valid(b) and target.hp >= hp_before:
		gm.on_ball_hit(target, b, target.global_position + Vector3(0.0, 1.0, 0.0))
	await gm.get_tree().create_timer(0.06).timeout
	await gm._capture("ballfx_hit")

	# 4) catch do rival com o rebote
	await gm.get_tree().create_timer(0.15).timeout
	if is_instance_valid(b) and is_instance_valid(target) and target.has_method("catch_ball"):
		target.catch_ball(b)
	await gm.get_tree().create_timer(0.25).timeout
	await gm._capture("ballfx_catch")

	Engine.time_scale = 1.0
	await gm.get_tree().create_timer(0.3).timeout
	gm.get_tree().quit()

func _capture_options() -> void:
	if gm.options_menu == null:
		gm.get_tree().quit(1)
		return
	await gm.options_menu.debug_capture()
	await gm.get_tree().create_timer(0.25).timeout
	gm.get_tree().quit()

func _capture_camera_profiles() -> void:
	gm._autoplay = false
	gm.start_match()
	for p in gm.players:
		if is_instance_valid(p) and p != gm.human:
			p.set_physics_process(false)
	if gm.human == null or not is_instance_valid(gm.human):
		gm.get_tree().quit(1)
		return
	if gm.camera_engine != null:
		gm.camera_engine.set_enabled(true)
	var target = gm.inner_team[1][0] if gm.inner_team[1].size() > 0 else null
	var profiles = ["ACTION", "TACTICAL", "CINEMATIC", "KINETIC", "TACTICAL+"]
	for profile_name in profiles:
		if gm.camera_engine != null:
			gm.camera_engine.set_profile(profile_name)
		gm.human.global_position = Vector3(10.0, 0.03, 0.0)
		gm.human.velocity = Vector3.ZERO
		if target != null and is_instance_valid(target):
			target.global_position = Vector3(-4.0, 0.03, 0.0)
			target.velocity = Vector3.ZERO
			target.catch_cd = 999.0
			target.catch_timer = 0.0
		if gm.camera_engine != null:
			gm.camera_engine.snap()
		await gm.get_tree().create_timer(0.3).timeout
		await _camera_profile_moves()
		await gm.get_tree().create_timer(0.4).timeout
	if gm.camera_engine != null:
		gm.camera_engine.set_enabled(false)
	gm._cam_shake = 0.0
	gm._snap_camera_baseline()
	_send_key(KEY_W, true)
	await gm.get_tree().create_timer(1.0).timeout
	_send_key(KEY_W, false)
	await gm.get_tree().create_timer(0.5).timeout
	gm.get_tree().quit()


func _camera_profile_moves() -> void:
	# Corrida frontal + sprint.
	_send_key(KEY_W, true)
	await gm.get_tree().create_timer(0.7).timeout
	gm.human.debug_sprint = true
	await gm.get_tree().create_timer(0.5).timeout
	gm.human.debug_sprint = false
	_send_key(KEY_W, false)
	await gm.get_tree().create_timer(0.15).timeout
	# Corrida lateral.
	_send_key(KEY_D, true)
	await gm.get_tree().create_timer(0.7).timeout
	_send_key(KEY_D, false)
	await gm.get_tree().create_timer(0.15).timeout
	# Recuo.
	_send_key(KEY_S, true)
	await gm.get_tree().create_timer(0.6).timeout
	_send_key(KEY_S, false)
	await gm.get_tree().create_timer(0.2).timeout
	# Mudan├ºas consecutivas de dire├º├úo.
	_send_key(KEY_W, true)
	await gm.get_tree().create_timer(0.4).timeout
	_send_key(KEY_A, true)
	await gm.get_tree().create_timer(0.32).timeout
	_send_key(KEY_A, false)
	_send_key(KEY_D, true)
	await gm.get_tree().create_timer(0.32).timeout
	_send_key(KEY_D, false)
	await gm.get_tree().create_timer(0.3).timeout
	_send_key(KEY_W, false)
	# Salto.
	_send_key(KEY_SPACE, true)
	await gm.get_tree().create_timer(0.08).timeout
	_send_key(KEY_SPACE, false)
	await gm.get_tree().create_timer(0.55).timeout
	# Ataque (arremesso) para leitura do enquadramento.
	var b = gm.balls[0] if gm.balls.size() > 0 else null
	if b != null and is_instance_valid(b) and gm.human != null:
		b.reset_to_spawn()
		b.capture(gm.human)
		gm.human.has_ball = true
		gm.human.held_ball = b
		if gm.human._held_mesh:
			gm.human._held_mesh.visible = true
		gm._lock_aim = true
		gm.aim_point = Vector3(-4.0, 0.0, 0.0)
		gm.human.aim_target = Vector3(-4.0, 1.0, 0.0)
		gm.human.request_throw()
		await gm.get_tree().create_timer(0.3).timeout
		gm._lock_aim = false
		gm.human.has_ball = false
		gm.human.held_ball = null
		if gm.human._held_mesh:
			gm.human._held_mesh.visible = false
	await gm.get_tree().create_timer(0.5).timeout


func _capture_camera_ab() -> void:
	gm._autoplay = false
	gm.start_match()
	for p in gm.players:
		if is_instance_valid(p) and p != gm.human:
			p.set_physics_process(false)
	if gm.human == null or not is_instance_valid(gm.human) or gm.camera_engine == null:
		gm.get_tree().quit(1)
		return
	var target = gm.inner_team[1][0]
	gm.human.global_position = Vector3(13.0, 0.03, 0.0)
	gm.human.velocity = Vector3.ZERO
	gm.camera_engine.set_enabled(true)
	gm.camera_engine.set_profile("ACTION")
	gm._snap_camera()
	await gm.get_tree().create_timer(0.5).timeout
	_print_camera_metrics("action_neutral")
	await gm._capture("camera_action_neutral")

	_send_key(KEY_W, true)
	await gm.get_tree().create_timer(0.7).timeout
	_print_camera_metrics("action_run")
	await gm._capture("camera_action_run")
	gm.human.debug_sprint = true
	await gm.get_tree().create_timer(0.5).timeout
	_print_camera_metrics("action_sprint")
	await gm._capture("camera_action_sprint")
	gm.human.debug_sprint = false
	_send_key(KEY_W, false)
	await gm.get_tree().create_timer(0.2).timeout

	gm.human.global_position = Vector3(6.0, 0.03, 0.0)
	gm._snap_camera()
	_send_key(KEY_D, true)
	await gm.get_tree().create_timer(0.7).timeout
	_print_camera_metrics("action_lateral")
	await gm._capture("camera_action_lateral")
	_send_key(KEY_D, false)
	await gm.get_tree().create_timer(0.15).timeout
	_send_key(KEY_S, true)
	await gm.get_tree().create_timer(0.8).timeout
	_print_camera_metrics("action_back")
	await gm._capture("camera_action_back")
	_send_key(KEY_S, false)

	gm.human.global_position = Vector3(6.0, 0.03, 0.0)
	gm._snap_camera()
	await gm.get_tree().create_timer(0.2).timeout
	_send_key(KEY_SPACE, true)
	await gm.get_tree().create_timer(0.08).timeout
	_send_key(KEY_SPACE, false)
	await gm.get_tree().create_timer(0.25).timeout
	_print_camera_metrics("action_air")
	await gm._capture("camera_action_air")
	await gm.get_tree().create_timer(0.6).timeout

	var b = gm.balls[0]
	if b != null and is_instance_valid(b):
		b.reset_to_spawn()
		b.capture(gm.human)
		gm.human.has_ball = true
		gm.human.held_ball = b
		if gm.human._held_mesh:
			gm.human._held_mesh.visible = true
		gm._lock_aim = true
		gm.aim_point = target.global_position
		gm.human.aim_target = target.global_position
		gm.human.request_throw()
		await gm.get_tree().create_timer(0.25).timeout
		_print_camera_metrics("action_throw")
		await gm._capture("camera_action_throw")
		gm._lock_aim = false
		await gm.get_tree().create_timer(0.4).timeout

	gm.camera_engine.set_enabled(false)
	gm._cam_shake = 0.0
	gm._snap_camera_baseline()
	gm.human.global_position = Vector3(13.0, 0.03, 0.0)
	gm.human.velocity = Vector3.ZERO
	await gm.get_tree().create_timer(0.5).timeout
	_print_camera_metrics("baseline_neutral")
	await gm._capture("camera_baseline_neutral")
	_send_key(KEY_W, true)
	await gm.get_tree().create_timer(0.7).timeout
	_print_camera_metrics("baseline_run")
	await gm._capture("camera_baseline_run")
	gm.human.debug_sprint = true
	await gm.get_tree().create_timer(0.5).timeout
	_print_camera_metrics("baseline_sprint")
	await gm._capture("camera_baseline_sprint")
	gm.human.debug_sprint = false
	_send_key(KEY_W, false)
	await gm.get_tree().create_timer(0.2).timeout
	gm.human.global_position = Vector3(6.0, 0.03, 0.0)
	gm._snap_camera()
	_send_key(KEY_D, true)
	await gm.get_tree().create_timer(0.7).timeout
	_print_camera_metrics("baseline_lateral")
	await gm._capture("camera_baseline_lateral")
	_send_key(KEY_D, false)

	gm.camera_engine.set_enabled(true)
	gm.camera_engine.set_profile("CINEMATIC")
	gm.human.global_position = Vector3(13.0, 0.03, 0.0)
	gm._snap_camera()
	await gm.get_tree().create_timer(0.4).timeout
	_send_key(KEY_W, true)
	gm.human.debug_sprint = true
	await gm.get_tree().create_timer(0.5).timeout
	_print_camera_metrics("cinematic_sprint")
	await gm._capture("camera_cinematic_sprint")
	gm.human.debug_sprint = false
	_send_key(KEY_W, false)

	gm.camera_engine.set_profile("TACTICAL")
	gm.human.global_position = Vector3(13.0, 0.03, 0.0)
	gm._snap_camera()
	await gm.get_tree().create_timer(0.4).timeout
	_send_key(KEY_W, true)
	await gm.get_tree().create_timer(0.7).timeout
	_print_camera_metrics("tactical_run")
	await gm._capture("camera_tactical_run")
	_send_key(KEY_W, false)
	await gm.get_tree().create_timer(0.3).timeout
	gm.get_tree().quit()

func _court_hit(cam: Camera3D, screen: Vector2) -> Variant:
	if cam == null or not is_instance_valid(cam):
		return null
	var from = cam.project_ray_origin(screen)
	var dir = cam.project_ray_normal(screen)
	return Plane(Vector3.UP, 0.0).intersects_ray(from, dir)


## Métrica real de mira: usa o raio da câmera de mira (mecânica) e o raio da
## câmera visível no MESMO ponto de tela; compara com o alvo mecânico.
func _camera_aim_probe(target_court: Vector3) -> Dictionary:
	var vis_cam: Camera3D = gm.camera
	var aim_cam: Camera3D = gm.camera
	if gm.camera_engine != null and gm.camera_engine.is_enabled():
		var helper = gm.camera_engine.get_aim_camera()
		if helper is Camera3D and is_instance_valid(helper):
			aim_cam = helper
	if vis_cam == null or aim_cam == null:
		return {"valid": false}
	var size = gm.get_viewport().get_visible_rect().size
	var cursor = aim_cam.unproject_position(target_court)
	if aim_cam.is_position_behind(target_court):
		cursor = size * 0.5
	var aim_hit_v = _court_hit(aim_cam, cursor)
	var vis_hit_v = _court_hit(vis_cam, cursor)
	var result = {
		"valid": aim_hit_v != null and vis_hit_v != null,
		"cursor": cursor,
		"screen": Vector2(cursor.x / maxf(size.x, 1.0), cursor.y / maxf(size.y, 1.0)),
	}
	if aim_hit_v == null or vis_hit_v == null:
		return result
	var aim_hit: Vector3 = aim_hit_v
	var vis_hit: Vector3 = vis_hit_v
	var target = Vector3(target_court.x, 0.0, target_court.z)
	var mechanical_err = Vector2(aim_hit.x - target.x, aim_hit.z - target.z).length()
	var visual_err = Vector2(vis_hit.x - target.x, vis_hit.z - target.z).length()
	var reticle_world = Vector3(aim_hit.x, 0.045, aim_hit.z)
	var reticle_screen = vis_cam.unproject_position(reticle_world)
	var pixel_err = reticle_screen.distance_to(cursor)
	result["aim_hit"] = aim_hit
	result["vis_hit"] = vis_hit
	result["mechanical_err_m"] = mechanical_err
	result["visual_err_m"] = visual_err
	result["pixel_err"] = pixel_err
	result["reticle_screen"] = reticle_screen
	return result


func _camera_audit() -> void:
	gm._autoplay = false
	gm.start_match()
	var requested_fps = _audit_requested_fps()
	if requested_fps > 0:
		DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
		Engine.max_fps = requested_fps
	for p in gm.players:
		if is_instance_valid(p) and p != gm.human:
			p.set_physics_process(false)
			p.collision_layer = 0
			p.collision_mask = 0
	if gm.human == null or not is_instance_valid(gm.human):
		gm.get_tree().quit(1)
		return
	var target = gm.inner_team[1][0] if gm.inner_team[1].size() > 0 else null
	if target == null:
		gm.get_tree().quit(1)
		return
	var profiles = ["ACTION", "TACTICAL", "CINEMATIC", "KINETIC", "TACTICAL+"]
	for profile_name in profiles:
		if gm.camera_engine != null:
			gm.camera_engine.set_enabled(true)
			gm.camera_engine.set_profile(profile_name)
		await _audit_camera_profile(profile_name, target)
	if gm.camera_engine != null:
		gm.camera_engine.set_enabled(false)
	gm._cam_shake = 0.0
	gm._baseline_noise_time = 0.0
	gm._snap_camera_baseline()
	await _audit_camera_profile("BASELINE", target)
	gm.get_tree().quit()


func _audit_camera_profile(profile_name: String, target: Node) -> void:
	gm._lock_aim = true
	gm._capture_focus = null
	gm._last_aim = Vector3.ZERO
	gm._camera_event_last.clear()
	gm.human.global_position = Vector3(4.0, 0.03, 0.0)
	gm.human.velocity = Vector3.ZERO
	if target is Node3D and is_instance_valid(target):
		target.global_position = Vector3(-6.0, 0.03, 0.0)
		target.velocity = Vector3.ZERO
		target.catch_cd = 999.0
		target.catch_timer = 0.0
		target.set_physics_process(false)
	var target_court = Vector3(-6.0, 0.0, 0.0)
	gm.aim_point = target_court
	gm.human.aim_target = target_court + Vector3(0.0, 1.0, 0.0)
	if gm.reticle:
		gm.reticle.visible = true
		gm.reticle.global_position = Vector3(target_court.x, 0.045, target_court.z)
	if gm.camera_engine != null and gm.camera_engine.is_enabled():
		gm.camera_engine.snap()
	else:
		gm._snap_camera_baseline()
	await gm.get_tree().create_timer(0.3).timeout
	var neutral = _camera_aim_probe(target_court)

	# Impulso de shake medido a partir do estado neutro.
	if gm.camera_engine != null and gm.camera_engine.is_enabled():
		gm.camera_engine.add_impulse("shake", 1.0)
	else:
		gm.add_camera_shake(0.35)
	var peak_visual = 0.0
	var peak_pixel = 0.0
	for _i in range(8):
		await gm.get_tree().create_timer(0.02).timeout
		var sample = _camera_aim_probe(target_court)
		peak_visual = maxf(peak_visual, float(sample.get("visual_err_m", 0.0)))
		peak_pixel = maxf(peak_pixel, float(sample.get("pixel_err", 0.0)))
	await gm.get_tree().create_timer(0.15).timeout

	_send_key(KEY_W, true)
	for _i in range(36):
		await gm.get_tree().physics_frame
	var run = _camera_aim_probe(target_court)
	var run_m: Dictionary = {}
	if gm.camera_engine != null:
		run_m = gm.camera_engine.get_metrics()
	_send_key(KEY_W, false)
	await gm.get_tree().create_timer(0.15).timeout

	# Sprint limpo em linha lateral (n├úo cruza a linha central).
	gm.human.global_position = Vector3(4.0, 0.03, 0.0)
	gm.human.velocity = Vector3.ZERO
	await gm.get_tree().create_timer(0.1).timeout
	gm.human.debug_sprint = true
	_send_key(KEY_D, true)
	for _i in range(48):
		await gm.get_tree().physics_frame
	var sprint_m: Dictionary = {}
	if gm.camera_engine != null:
		sprint_m = gm.camera_engine.get_metrics()
	_send_key(KEY_D, false)
	gm.human.debug_sprint = false
	await gm.get_tree().create_timer(0.2).timeout
	if target is Node3D and is_instance_valid(target):
		target.global_position = Vector3(-6.0, 0.03, 0.0)
	gm.human.global_position = Vector3(4.0, 0.03, 0.0)
	gm.human.velocity = Vector3.ZERO
	await gm.get_tree().create_timer(0.15).timeout

	# Deslocamento f├¡sico produzido pelo MESMO input (temporizado por rel├│gio).
	gm.human.global_position = Vector3(4.0, 0.03, 0.0)
	gm.human.velocity = Vector3.ZERO
	await gm.get_tree().create_timer(0.1).timeout
	var start_pos: Vector3 = gm.human.global_position
	_send_key(KEY_W, true)
	for _i in range(30):
		await gm.get_tree().physics_frame
	_send_key(KEY_W, false)
	await gm.get_tree().physics_frame
	var displacement = Vector2(
		gm.human.global_position.x - start_pos.x,
		gm.human.global_position.z - start_pos.z
	).length()
	_send_key(KEY_W, false)
	await gm.get_tree().create_timer(0.1).timeout

	# Seguran├ºa: canto com parede atr├ís da c├ómera (volume do near plane).
	gm.human.set_physics_process(false)
	var audit_wall = _audit_spawn_wall(Vector3(20.5, 3.0, 9.2), Vector3(2.0, 6.0, 2.0))
	gm.human.global_position = Vector3(17.8, 0.03, 8.7)
	gm.human.velocity = Vector3.ZERO
	await gm.get_tree().create_timer(0.15).timeout
	if gm.camera_engine != null and gm.camera_engine.is_enabled():
		gm.camera_engine.snap()
	else:
		gm._snap_camera_baseline()
	await gm.get_tree().create_timer(0.25).timeout
	var wall_m: Dictionary = {}
	if gm.camera_engine != null:
		wall_m = gm.camera_engine.get_metrics()
	var wall_cam: Vector3 = gm.camera.global_position if gm.camera != null else Vector3.ZERO
	var wall_human: Vector3 = gm.human.global_position
	if audit_wall != null and is_instance_valid(audit_wall):
		audit_wall.queue_free()
	gm.human.set_physics_process(true)
	gm.human.global_position = Vector3(4.0, 0.03, 0.0)
	gm.human.velocity = Vector3.ZERO
	await gm.get_tree().create_timer(0.1).timeout

	# Dire├º├úo resultante do lan├ºamento em rela├º├úo ├á mira mec├ónica.
	var throw_deg = -1.0
	var b = gm.balls[0] if gm.balls.size() > 0 else null
	if b != null and is_instance_valid(b):
		b.reset_to_spawn()
		b.capture(gm.human)
		gm.human.has_ball = true
		gm.human.held_ball = b
		if gm.human._held_mesh:
			gm.human._held_mesh.visible = true
		gm.human.request_throw()
		await gm.get_tree().create_timer(0.25).timeout
		if is_instance_valid(b) and b.linear_velocity.length() > 1.0:
			var v = Vector3(b.linear_velocity.x, 0.0, b.linear_velocity.z)
			var want = Vector3(gm.aim_point.x - b.global_position.x, 0.0, gm.aim_point.z - b.global_position.z)
			if v.length() > 0.1 and want.length() > 0.1:
				throw_deg = rad_to_deg(acos(clampf(v.normalized().dot(want.normalized()), -1.0, 1.0)))
		gm.human.has_ball = false
		gm.human.held_ball = null
		if gm.human._held_mesh:
			gm.human._held_mesh.visible = false

	# Amea├ºa real: bola inimiga voando na dire├º├úo do foco.
	var threat_m: Dictionary = {}
	var tb = gm.balls[0] if gm.balls.size() > 0 else null
	if tb != null and is_instance_valid(tb) and target is Node3D and is_instance_valid(target):
		tb.reset_to_spawn()
		tb.launch(Vector3(4.0, 1.0, -8.0), Vector3(0.0, 0.0, 9.0), target, 1, 20.0)
		await gm.get_tree().create_timer(0.1).timeout
		if gm.camera_engine != null:
			threat_m = gm.camera_engine.get_metrics()
		tb.consume()
		await gm.get_tree().create_timer(0.05).timeout

	var m: Dictionary = {}
	if gm.camera_engine != null:
		m = gm.camera_engine.get_metrics()
	var vp = gm.get_viewport().get_visible_rect().size
	var row = {
		"profile": profile_name,
		"fps": Engine.get_frames_per_second(),
		"requested_fps": _audit_requested_fps(),
		"physics_tps": Engine.physics_ticks_per_second,
		"viewport": [vp.x, vp.y],
		"aspect": snappedf(vp.x / maxf(vp.y, 1.0), 0.001),
		"mechanical_err_m": snappedf(float(neutral.get("mechanical_err_m", -1.0)), 0.001),
		"visual_err_m": snappedf(float(neutral.get("visual_err_m", -1.0)), 0.001),
		"pixel_err": snappedf(float(neutral.get("pixel_err", -1.0)), 0.1),
		"run_visual_err_m": snappedf(float(run.get("visual_err_m", -1.0)), 0.001),
		"run_pixel_err": snappedf(float(run.get("pixel_err", -1.0)), 0.1),
		"run_speed": snappedf(float(run_m.get("speed", 0.0)), 0.01),
		"sprint_fov": snappedf(float(sprint_m.get("fov", 0.0)), 0.01),
		"sprint_speed": snappedf(float(sprint_m.get("speed", 0.0)), 0.01),
		"peak_visual_m": snappedf(peak_visual, 0.001),
		"peak_pixel": snappedf(peak_pixel, 0.1),
		"displacement_m": snappedf(displacement, 0.001),
		"throw_deg": snappedf(throw_deg, 0.01),
		"speed": snappedf(float(m.get("speed", 0.0)), 0.01),
		"fov": snappedf(float(m.get("fov", 0.0)), 0.01),
		"collision": bool(m.get("collision", false)),
		"final_correction": snappedf(float(m.get("final_correction", 0.0)), 0.001),
		"threats": int(m.get("threat_count", 0)),
		"threat_count": int(threat_m.get("threat_count", 0)),
		"threat_kind": str(threat_m.get("threat_kind", "")),
		"threat_risk": snappedf(float(threat_m.get("threat_risk", 0.0)), 0.001),
		"threat_ttc": snappedf(float(threat_m.get("threat_ttc", 999.0)), 0.01),
		"wall_collision": bool(wall_m.get("collision", false)),
		"wall_final_blocked": bool(wall_m.get("final_blocked", false)),
		"wall_final_correction": snappedf(float(wall_m.get("final_correction", 0.0)), 0.001),
		"wall_cam": [snappedf(wall_cam.x, 0.01), snappedf(wall_cam.y, 0.01), snappedf(wall_cam.z, 0.01)],
		"wall_human": [snappedf(wall_human.x, 0.01), snappedf(wall_human.y, 0.01), snappedf(wall_human.z, 0.01)],
	}
	print("CAMERA_AUDIT " + JSON.stringify(row))
	gm._lock_aim = false


func _audit_spawn_wall(pos: Vector3, size: Vector3) -> StaticBody3D:
	var body = StaticBody3D.new()
	body.name = "CameraAuditWall"
	body.collision_layer = 1
	body.collision_mask = 0
	var cs = CollisionShape3D.new()
	var box = BoxShape3D.new()
	box.size = size
	cs.shape = box
	body.add_child(cs)
	gm.add_child(body)
	body.global_position = pos
	return body


func _audit_requested_fps() -> int:
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--audit-fps="):
			return int(arg.trim_prefix("--audit-fps="))
	return Engine.physics_ticks_per_second


func _test_camera() -> void:
	gm._autoplay = false
	gm.start_match()
	for p in gm.players:
		if is_instance_valid(p) and p != gm.human:
			p.set_physics_process(false)
	if gm.human == null or not is_instance_valid(gm.human):
		gm.get_tree().quit(1)
		return
	var target = gm.inner_team[1][0] if gm.inner_team[1].size() > 0 else null
	if target != null and is_instance_valid(target):
		target.global_position = Vector3(-6.0, 0.03, 0.0)
		target.velocity = Vector3.ZERO
		if target.has_method("set_physics_process"):
			target.set_physics_process(false)
	gm.human.global_position = Vector3(4.0, 0.03, 0.0)
	gm.human.velocity = Vector3.ZERO
	gm._lock_aim = true
	var target_court = Vector3(-6.0, 0.0, 0.0)
	gm.aim_point = target_court
	gm.human.aim_target = target_court + Vector3(0.0, 1.0, 0.0)
	if gm.reticle:
		gm.reticle.visible = true
		gm.reticle.global_position = Vector3(target_court.x, 0.045, target_court.z)
	if gm.camera_engine != null:
		gm.camera_engine.set_enabled(true)
		gm.camera_engine.set_profile("ACTION")
	gm._snap_camera()
	await gm.get_tree().create_timer(0.35).timeout
	if not gm._camera_lab_visible:
		gm._toggle_camera_lab()
	_print_camera_metrics("neutral")
	await gm._capture("camera_test_neutral")

	# Métrica REAL: raio de mira x alvo mecânico x retículo visível (não a câmera auxiliar).
	var before = _camera_aim_probe(target_court)
	var aim0: Transform3D = gm.camera_engine.get_aim_transform()
	gm.camera_engine.add_impulse("shake", 1.0)
	var peak_visual = float(before.get("visual_err_m", 0.0))
	var peak_pixel = float(before.get("pixel_err", 0.0))
	var after = before
	for _i in range(5):
		await gm.get_tree().create_timer(0.025).timeout
		after = _camera_aim_probe(target_court)
		peak_visual = maxf(peak_visual, float(after.get("visual_err_m", 0.0)))
		peak_pixel = maxf(peak_pixel, float(after.get("pixel_err", 0.0)))
	var aim1: Transform3D = gm.camera_engine.get_aim_transform()
	print("CAMERA_STABILITY mechanical_err=%.3f->%.3f visual_err=%.3f->%.3f peak_visual=%.3f pixel_err=%.1f->%.1f peak_pixel=%.1f aim_delta=%.6f cursor=%s" % [
		float(before.get("mechanical_err_m", -1.0)),
		float(after.get("mechanical_err_m", -1.0)),
		float(before.get("visual_err_m", -1.0)),
		float(after.get("visual_err_m", -1.0)),
		peak_visual,
		float(before.get("pixel_err", -1.0)),
		float(after.get("pixel_err", -1.0)),
		peak_pixel,
		aim0.origin.distance_to(aim1.origin),
		str(after.get("cursor", Vector2.ZERO)),
	])
	gm.camera_engine.snap()
	await gm.get_tree().create_timer(0.2).timeout

	_send_key(KEY_W, true)
	await gm.get_tree().create_timer(0.8).timeout
	_print_camera_metrics("run")
	await gm._capture("camera_test_run")
	_send_key(KEY_W, false)
	await gm.get_tree().create_timer(0.4).timeout

	gm.human.global_position = Vector3(17.0, 0.03, 8.0)
	gm.camera_engine.snap()
	await gm.get_tree().create_timer(0.5).timeout
	_print_camera_metrics("wall")
	await gm._capture("camera_test_wall")
	gm.human.global_position = Vector3(8.0, 0.03, 0.0)
	gm.camera_engine.snap()
	await gm.get_tree().create_timer(0.3).timeout

	if gm.camera_engine != null:
		gm.camera_engine.set_enabled(false)
	gm._cam_shake = 0.0
	gm._snap_camera_baseline()
	await gm.get_tree().create_timer(0.4).timeout
	_print_camera_metrics("baseline")
	await gm._capture("camera_test_baseline")
	await gm.get_tree().create_timer(0.2).timeout
	gm.get_tree().quit()

func _print_camera_metrics(tag: String) -> void:
	var m: Dictionary = {}
	if gm.camera_engine != null:
		m = gm.camera_engine.get_metrics()
	var cam_pos = gm.camera.global_position if gm.camera != null else Vector3.ZERO
	var focus_pos: Vector3 = m.get("focus_pos", Vector3.ZERO)
	print("CAMERA_DIAG %s enabled=%s profile=%s fov=%.2f cam=%s focus=%s screen=%s on=%s collision=%s final=%s push=%.3f speed=%.2f yaw=%.2f roll=%.2f" % [
		tag,
		str(m.get("enabled", false)),
		str(m.get("profile", "?")),
		float(m.get("fov", 0.0)),
		str(cam_pos),
		str(focus_pos),
		str(m.get("focus_screen", Vector2.ZERO)),
		str(m.get("focus_on_screen", false)),
		str(m.get("collision", false)),
		str(m.get("final_blocked", false)),
		float(m.get("final_correction", 0.0)),
		float(m.get("speed", 0.0)),
		float(m.get("yaw_deg", 0.0)),
		float(m.get("roll_deg", 0.0)),
	])

func _test_smear_all() -> void:
	gm._autoplay = true
	gm.start_match()
	for p in gm.players:
		if is_instance_valid(p):
			p.set_physics_process(false)
	await gm.get_tree().create_timer(0.35).timeout
	gm.trigger_smear_all()
	if gm.announce_label:
		gm.announce_label.visible = false
	await gm._capture("smear_all_00")
	Engine.time_scale = 0.35
	for i in range(1, 4):
		await gm.get_tree().create_timer(0.06).timeout
		await gm._capture("smear_all_%02d" % i)
	Engine.time_scale = 1.0
	await gm.get_tree().create_timer(0.4).timeout
	gm.get_tree().quit()

func _send_key(code: int, pressed: bool) -> void:
	var ev = InputEventKey.new()
	ev.keycode = code
	ev.physical_keycode = code
	ev.pressed = pressed
	Input.parse_input_event(ev)

func _send_mouse_click() -> void:
	var ev = InputEventMouseButton.new()
	ev.button_index = MOUSE_BUTTON_LEFT
	ev.pressed = true
	ev.position = gm.get_viewport().get_visible_rect().size * 0.5
	Input.parse_input_event(ev)
	var ev2 = InputEventMouseButton.new()
	ev2.button_index = MOUSE_BUTTON_LEFT
	ev2.pressed = false
	ev2.position = ev.position
	Input.parse_input_event(ev2)

func _send_mouse_right_click() -> void:
	var ev = InputEventMouseButton.new()
	ev.button_index = MOUSE_BUTTON_RIGHT
	ev.pressed = true
	ev.position = gm.get_viewport().get_visible_rect().size * 0.5
	Input.parse_input_event(ev)
	var ev2 = InputEventMouseButton.new()
	ev2.button_index = MOUSE_BUTTON_RIGHT
	ev2.pressed = false
	ev2.position = ev.position
	Input.parse_input_event(ev2)

func _test_hitstop() -> void:
	gm._autoplay = false
	gm.hitstop_enabled = true
	gm.hitstop_ticks = 4
	gm.start_match()
	var b = gm.balls[0]
	b.freeze = false
	b.global_position = Vector3(2.0, 1.0, 0.0)
	b.linear_velocity = Vector3(5.0, 2.0, 0.0)
	var p = gm.inner_team[1][0]
	p.global_position = Vector3(-4.0, 0.03, 0.0)
	p.velocity = Vector3(3.0, 0.0, 0.0)
	var bpos: Vector3 = b.global_position
	var ppos: Vector3 = p.global_position
	var start_frame = Engine.get_physics_frames()
	gm._start_hitstop(gm.hitstop_ticks)
	await gm.get_tree().physics_frame
	await gm.get_tree().physics_frame
	var frozen: bool = b.global_position.distance_to(bpos) < 0.001 and p.global_position.distance_to(ppos) < 0.001
	while gm._hitstop_ticks > 0:
		await gm.get_tree().physics_frame
	var elapsed = Engine.get_physics_frames() - start_frame - 1
	print("HITSTOP_TEST ticks=%d frozen=%s" % [elapsed, frozen])
	await gm.get_tree().create_timer(0.1).timeout
	gm.get_tree().quit(0 if elapsed == gm.hitstop_ticks and frozen else 1)

func _test_human_dodge() -> void:
	gm._autoplay = false
	gm.start_match()
	var uargs = OS.get_cmdline_user_args()
	if uargs.has("--dodge-style=echo"):
		gm._set_dodge_vfx_style(1)
	else:
		gm._set_dodge_vfx_style(0)
	for p in gm.players:
		if is_instance_valid(p) and p != gm.human:
			p.set_physics_process(false)
	if gm.human == null or not is_instance_valid(gm.human):
		gm.get_tree().quit(1)
		return
	var target = gm.inner_team[1][0] if gm.inner_team[1].size() > 0 else null
	if target != null and is_instance_valid(target):
		target.global_position = Vector3(2.0, 0.03, -4.0)
		target.velocity = Vector3.ZERO
		target.catch_cd = 999.0
		target.catch_timer = 0.0
		if target.has_method("set_physics_process"):
			target.set_physics_process(false)
	for b in gm.balls:
		if is_instance_valid(b):
			b.reset_to_spawn()
			b.freeze = true
			b.set_physics_process(false)
			b.collision_layer = 0
			b.collision_mask = 0
	gm.human.global_position = Vector3(8.0, 0.03, 0.0)
	gm.human.velocity = Vector3.ZERO
	var b = gm.balls[0] if gm.balls.size() > 0 else null
	var attacker = target if target != null else (gm.inner_team[1][1] if gm.inner_team[1].size() > 1 else null)
	if b != null and is_instance_valid(b) and attacker != null and is_instance_valid(attacker):
		b.reset_to_spawn()
		b.freeze = false
		b.set_physics_process(true)
		b.collision_layer = 4
		b.collision_mask = 5
		var origin: Vector3 = gm.human.global_position + Vector3(-7.0, 1.2, 0.0)
		var aim: Vector3 = gm.human.global_position + Vector3(0.0, 1.0, 0.0)
		b.launch(origin, (aim - origin).normalized() * 20.0, attacker, 1, 20.0)
	await gm.get_tree().create_timer(0.12).timeout
	gm.human.request_dodge(gm.get_camera_movement_basis().x)
	await gm.get_tree().create_timer(0.06).timeout
	print("DODGE_TEST active=%s pos=%s hp=%.0f" % [
		str(gm.human.dodge.human_active if gm.human.get("dodge") != null else false), str(gm.human.global_position), gm.human.hp
	])
	await gm.get_tree().create_timer(0.15).timeout
	await gm._capture("human_dodge_mid")
	await gm.get_tree().create_timer(0.25).timeout
	await gm._capture("human_dodge_end")
	var mate = gm.inner_team[0][1] if gm.inner_team[0].size() > 1 else null
	if mate != null and is_instance_valid(mate):
		mate.global_position = Vector3(5.0, 0.03, -3.0)
		mate.velocity = Vector3.ZERO
		mate.set_physics_process(true)
		if mate.get("dodge") != null:
			mate.dodge.begin_block(Vector3(-1.0, 0.0, 0.0))
		await gm.get_tree().create_timer(0.15).timeout
		await gm._capture("ai_dodge")
		await gm.get_tree().create_timer(0.35).timeout
		mate.set_physics_process(false)
	if target != null and is_instance_valid(target) and bool(target.get("alive")):
		target.set_physics_process(true)
		if target.has_method("force_mummy_dash"):
			target.force_mummy_dash()
		await gm.get_tree().create_timer(0.2).timeout
		await gm._capture("mummy_dash")
		await gm.get_tree().create_timer(0.5).timeout
		target.set_physics_process(false)
	var moved_ok: bool = gm.human.global_position.distance_to(Vector3(8.0, 0.03, 0.0)) > 1.2
	var survived_ok: bool = gm.human.hp >= 100.0
	var dodge_ok: bool = moved_ok and survived_ok
	print("DODGE_TEST_END ok=%s hp=%.0f moved=%.2f human_pos=%s mummy_pos=%s" % [
		str(dodge_ok),
		gm.human.hp,
		gm.human.global_position.distance_to(Vector3(8.0, 0.03, 0.0)),
		str(gm.human.global_position),
		str(target.global_position) if target != null and is_instance_valid(target) else "",
	])
	await gm.get_tree().create_timer(0.2).timeout
	gm.get_tree().quit(0 if dodge_ok else 1)


func _test_parry() -> void:
	gm._autoplay = false
	gm.start_match()
	for p in gm.players:
		p.set_physics_process(false)
	var p_human = gm.inner_team[0][0]
	var attacker = gm.inner_team[1][0]
	p_human.global_position = Vector3(4.0, 0.03, 0.0)
	attacker.global_position = Vector3(8.0, 0.03, 0.0)
	p_human.special_points = 2
	p_human.parry_cd = 0.0
	p_human.aim_target = Vector3(-6.0, 0.0, 0.0)
	var b = gm.balls[0]
	b.launch(Vector3(1.5, 1.0, 0.0), Vector3(18.0, 0.5, 0.0), attacker, 1, 20.0)
	var hp_before: float = p_human.hp
	var opened: bool = p_human.request_parry()
	gm.on_ball_hit(p_human, b, p_human.global_position + Vector3(0, 1.0, 0))
	var hitstop = gm._hitstop_ticks
	var ok: bool = opened and p_human.hp == hp_before and p_human.special_points == 1 and b.team == 0 and bool(b.get("sky_prep_active"))
	print("PARRY_TEST opened=%s hp=%.1f mp=%d team=%d vx=%.1f hitstop=%d ok=%s" % [
		opened, p_human.hp, p_human.special_points, b.team, b.linear_velocity.x, hitstop, ok
	])
	await gm.get_tree().create_timer(0.3).timeout
	gm.get_tree().quit(0 if ok else 1)

func _test_real_hit() -> void:
	gm._autoplay = false
	gm.start_match()
	for p in gm.players:
		p.set_physics_process(false)
	var shooter = gm.inner_team[0][0]
	var victim = gm.inner_team[1][0]
	shooter.global_position = Vector3(4.0, 0.03, 0.0)
	victim.global_position = Vector3(-4.0, 0.03, 0.0)
	victim.set_physics_process(true)
	# Determina o teste: sem catch da IA e sem movimento de IA, só o knockback.
	victim.catch_cd = 999.0
	victim.catch_timer = 0.0
	victim._ai_timer = 999.0
	victim._ai_dir = Vector3.ZERO
	var hp_before: float = victim.hp
	var pos_before: Vector3 = victim.global_position
	var b = gm.balls[0]
	var origin: Vector3 = shooter.global_position + Vector3(-0.7, 1.1, 0.0)
	var vel = gm.compute_launch_velocity(origin, victim.global_position + Vector3(0.0, 1.0, 0.0), 22.0)
	b.launch(origin, vel, shooter, shooter.team, 20.0)
	await gm.get_tree().create_timer(0.8).timeout
	var damaged: bool = victim.hp < hp_before
	var bounced: bool = b.linear_velocity.length() > 0.5 or not b.is_flying()
	var knocked: bool = victim.global_position.distance_to(pos_before) > 0.05
	var ok = damaged and knocked and bounced
	print("HIT_TEST damaged=%s hp_after=%.1f knocked=%s bounced=%s" % [damaged, victim.hp, knocked, bounced])
	await gm.get_tree().create_timer(0.2).timeout
	gm.get_tree().quit(0 if ok else 1)

## Suíte de regressão rígida (--gameplay-test): valida Ricochete Múltiplo, Parry, Voleio e Invasão Aérea.
func _test_gameplay_suite() -> void:
	gm._autoplay = false
	gm.start_match()
	for p in gm.players:
		p.set_physics_process(false)
	for b in gm.balls:
		b.consume()

	# 1) RICOCHETE OFENSIVO MÚLTIPLO
	var shooter = gm.inner_team[0][0]
	var v1 = gm.inner_team[1][0]
	var v2 = gm.inner_team[1][1]
	shooter.global_position = Vector3(4.0, 0.03, 0.0)
	v1.global_position = Vector3(-4.0, 0.03, 0.0)
	v2.global_position = Vector3(-6.2, 0.03, 0.8)
	v1.set_physics_process(true)
	v2.set_physics_process(true)
	var v1_pos0: Vector3 = v1.global_position
	var b0 = gm.balls[0]
	var orig0: Vector3 = shooter.global_position + Vector3(-0.7, 1.1, 0.0)
	b0.launch(orig0, gm.compute_launch_velocity(orig0, v1.global_position + Vector3(0, 1.0, 0), 22.0), shooter, shooter.team, 20.0)
	await gm.get_tree().create_timer(1.1).timeout
	var t_ricochet: bool = v1.hp < 100.0 and v1.global_position.distance_to(v1_pos0) > 0.08 and b0.ricochet_count >= 1 and v2.hp < 100.0
	b0.consume()

	# 2) TAPA / PARRY (custa 1 MP, anula dano, inverte time e direção)
	var p_human = gm.inner_team[0][0]
	p_human.global_position = Vector3(4.0, 0.03, 0.0)
	p_human.hp = 100.0
	p_human.has_ball = false
	p_human.special_points = 2
	p_human.parry_cd = 0.0
	p_human.aim_target = Vector3(-6.0, 0.0, 0.0)
	var b1 = gm.balls[1]
	b1.launch(Vector3(1.5, 1.0, 0.0), Vector3(18.0, 0.5, 0.0), v1, 1, 20.0)
	var parry_opened: bool = p_human.request_parry()
	gm.on_ball_hit(p_human, b1, p_human.global_position + Vector3(0, 1.0, 0))
	var t_parry: bool = parry_opened and p_human.hp == 100.0 and p_human.special_points == 1 and b1.team == 0 and b1.linear_velocity.x < -10.0 and b1.attack_profile == b1.AttackProfile.PARRY
	b1.consume()

	# 3) VOLEIO RÁPIDO (intercepta passe aliado no ar sem windup)
	var ally = gm.inner_team[0][1]
	ally.global_position = Vector3(8.0, 0.03, 0.0)
	p_human.has_ball = false
	p_human.throw_cd = 0.0
	p_human._throw_phase = 0
	p_human.aim_target = Vector3(-8.0, 0.0, 0.0)
	var b2 = gm.balls[2 % gm.balls.size()]
	b2.launch(p_human.global_position + Vector3(0.9, 1.1, 0.0), Vector3(-6.0, 1.2, 0.0), ally, 0, 0.0, true, p_human)
	p_human.request_throw()
	var t_volley: bool = b2.is_flying() and not b2.is_pass and b2.attack_profile == b2.AttackProfile.VOLLEY and b2.linear_velocity.length() > 22.0 and p_human._throw_phase == 2
	b2.consume()

	# 4) INVASÃO AÉREA (atravessa linha central no pulo, retorna ao próprio campo no chão)
	p_human.global_position = Vector3(1.0, 0.03, 0.0)
	p_human.velocity = Vector3(-9.0, p_human.JUMP_VELOCITY, 0.0)
	p_human.set_physics_process(true)
	var crossed_midair = false
	for _i in range(24):
		await gm.get_tree().physics_frame
		if not p_human.is_on_floor() and p_human.global_position.x < 0.0:
			crossed_midair = true
	await gm.get_tree().create_timer(0.55).timeout
	var clamped_on_land: bool = p_human.is_on_floor() and p_human.global_position.x >= 0.69
	var t_air_invasion: bool = crossed_midair and clamped_on_land

	var all_ok = t_ricochet and t_parry and t_volley and t_air_invasion
	print("GAMEPLAY_TEST all_ok=%s ricochet=%s parry=%s volley=%s air_invasion=%s (crossed=%s landed_x=%.2f)" % [
		all_ok, t_ricochet, t_parry, t_volley, t_air_invasion, crossed_midair, p_human.global_position.x
	])
	await gm.get_tree().create_timer(0.2).timeout
	gm.get_tree().quit(0 if all_ok else 1)



