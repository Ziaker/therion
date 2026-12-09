extends SceneTree

## Headless HUD contract tests.
## Run:
##   godot --headless --path game --script res://hud/tests/run_hud_tests.gd

const ControllerScript = preload("res://hud/core/hud_controller.gd")
const BusScript = preload("res://hud/core/hud_event_bus.gd")

var failures := 0
var checks := 0


class FakePlayer extends Node:
	var team := 0
	var role := 0
	var index := 0
	var is_human := false
	var alive := true
	var hp := 100.0
	var special_points := 0
	var has_ball := false
	var held_ball: Node = null
	var catch_timer := 0.0
	var parry_timer := 0.0
	var catch_cd := 0.0
	var parry_cd := 0.0
	var throw_cd := 0.0
	var _throw_phase := 0


class FakeBall extends Node:
	var state := 0
	var pickable := true
	var visible := true

	func can_pickup() -> bool:
		return state == 0 and pickable and visible

	func is_flying() -> bool:
		return state == 1


class FakeGame extends Node:
	const BALL_COUNT := 6
	var match_state := 1
	var time_left := 138.0
	var _match_id := 1
	var inner_team: Array = [[], []]
	var outer_team: Array = [[], []]
	var balls: Array = []
	var human: Node = null
	var hud_events: Node = null

	func is_playing() -> bool:
		return match_state == 1

	func _camera_focus() -> Node:
		return human


func _init() -> void:
	call_deferred("_run")


func _check(condition: bool, name: String, detail: String = "") -> void:
	checks += 1
	if condition:
		print("HUD_TEST PASS ", name)
	else:
		failures += 1
		print("HUD_TEST FAIL ", name, " | ", detail)


func _make_rig() -> Dictionary:
	var fake := FakeGame.new()
	fake.name = "FakeGame"
	fake.match_state = 1
	fake.time_left = 138.0
	fake._match_id = 7
	get_root().add_child(fake)
	var bus: Node = BusScript.new()
	bus.name = "HudEvents"
	fake.add_child(bus)
	fake.hud_events = bus
	bus.begin_match(7)
	for team in range(2):
		for i in range(3):
			var p := FakePlayer.new()
			p.name = "Inner_%d_%d" % [team, i]
			p.team = team
			p.role = 0
			p.index = i
			p.hp = [84.0, 100.0, 62.0][i] if team == 0 else [100.0, 76.0, 48.0][i]
			p.is_human = team == 0 and i == 0
			fake.inner_team[team].append(p)
			fake.add_child(p)
		for i in range(3):
			var p := FakePlayer.new()
			p.name = "Outer_%d_%d" % [team, i]
			p.team = team
			p.role = 1
			p.index = i
			p.hp = 0.0
			fake.outer_team[team].append(p)
			fake.add_child(p)
	fake.human = fake.inner_team[0][0]
	for i in range(6):
		var b := FakeBall.new()
		b.name = "Ball%d" % i
		b.state = 0
		b.pickable = true
		fake.balls.append(b)
		fake.add_child(b)
	var ctrl = ControllerScript.new()
	ctrl.game = fake
	get_root().add_child(ctrl)
	return {"fake": fake, "bus": bus, "ctrl": ctrl}


func _dispose(rig: Dictionary) -> void:
	var fake: Node = rig["fake"]
	var ctrl: Node = rig["ctrl"]
	if is_instance_valid(ctrl):
		ctrl.queue_free()
	if is_instance_valid(fake):
		fake.queue_free()
	await process_frame


func _snap(rig: Dictionary) -> Dictionary:
	return rig["ctrl"].adapter.build_snapshot()


func _run() -> void:
	await process_frame
	await _test_profiles()
	await _test_adapter()
	await _test_context()
	await _test_hp_animation()
	await _test_events()
	await _test_theme_switching()
	await _test_thresholds()
	print("HUD_TEST SUMMARY checks=%d failures=%d" % [checks, failures])
	quit(0 if failures == 0 else 1)


func _test_profiles() -> void:
	print("HUD_TEST GROUP profiles")
	var specs := [
		["res://hud/profiles/panel_break.tres", "panel", "121719", "f8efda", 570.0, 184.02],
		["res://hud/profiles/print_league.tres", "zine", "222621", "f3e9ce", 238.0, 190.1],
		["res://hud/profiles/hyper_ink.tres", "hyper", "161423", "f5f2e8", 516.0, 200.66],
	]
	for spec in specs:
		var p := load(spec[0]) as HudThemeProfile
		_check(p != null, "profile_load_" + spec[1], spec[0])
		if p == null:
			continue
		_check(String(p.id) == spec[1], "profile_id_" + spec[1], String(p.id))
		_check(p.view_scene != null, "profile_scene_" + spec[1])
		_check(p.color("ink").to_html(false).to_lower() == spec[2], "profile_ink_" + spec[1], p.color("ink").to_html(false))
		_check(p.color("paper").to_html(false).to_lower() == spec[3], "profile_paper_" + spec[1], p.color("paper").to_html(false))
		_check(is_equal_approx(p.layout_float("team_width", 0.0), spec[4]), "profile_team_width_" + spec[1], str(p.layout_float("team_width", 0.0)))
		_check(is_equal_approx(p.layout_vector("clock_size", Vector2.ZERO).x, spec[5]), "profile_clock_width_" + spec[1], str(p.layout_vector("clock_size", Vector2.ZERO)))
		_check(is_equal_approx(p.anim("hp_duration", 0.0), 0.3), "profile_hp_duration_" + spec[1])
		_check(is_equal_approx(p.anim("announce_fade", 0.0), 0.12), "profile_announce_fade_" + spec[1])
		_check(is_equal_approx(p.anim("announce_duration", 0.0), 1.3), "profile_announce_duration_" + spec[1])
		_check(p.font_names("display").size() >= 2, "profile_display_font_" + spec[1])
		_check(p.font_names("mono").size() >= 2, "profile_mono_font_" + spec[1])


func _test_adapter() -> void:
	print("HUD_TEST GROUP adapter")
	var rig := _make_rig()
	var fake: FakeGame = rig["fake"]
	var ctrl = rig["ctrl"]
	await process_frame
	var snap := _snap(rig)
	_check(snap["controlled_id"] == "Inner_0_0", "adapter_1p_controlled", str(snap["controlled_id"]))
	_check(snap["mode"] == "1P", "adapter_mode_1p", str(snap["mode"]))
	_check(snap["teams"][0]["alive"] == 3, "adapter_alive_team0", str(snap["teams"][0]["alive"]))
	_check(snap["time_ceil"] == 138, "adapter_time_ceil", str(snap["time_ceil"]))

	fake.human.is_human = false
	snap = _snap(rig)
	_check(snap["controlled_id"] == "", "adapter_ia_no_1p", str(snap["controlled_id"]))
	_check(snap["observed_id"] == "Inner_0_0", "adapter_ia_observed", str(snap["observed_id"]))
	_check(snap["mode"] == "IA_VS_IA", "adapter_mode_ia", str(snap["mode"]))
	fake.human.is_human = true

	fake.inner_team[1][0].hp = 0.0
	fake.inner_team[1][0].alive = false
	snap = _snap(rig)
	var ko_entry := {}
	for entry in snap["players"]:
		if entry["id"] == "Inner_1_0":
			ko_entry = entry
	_check(not bool(ko_entry.get("alive", true)) and bool(ko_entry.get("ko", false)), "adapter_ko_entry")
	_check(snap["teams"][1]["alive"] == 2, "adapter_alive_after_ko", str(snap["teams"][1]["alive"]))

	fake.inner_team[1][2] = null
	snap = _snap(rig)
	var missing := {}
	for entry in snap["players"]:
		if entry["id"] == "Inner_1_2" or (entry["team"] == 1 and entry["index"] == 2 and entry["role"] == "inner"):
			missing = entry
	_check(not bool(missing.get("present", true)), "adapter_missing_player_safe")

	for i in range(6):
		fake.balls[i].state = 0
		fake.balls[i].pickable = true
	fake.balls[0].state = 1
	fake.balls[1].state = 2
	fake.human.has_ball = true
	fake.human.held_ball = fake.balls[1]
	fake.balls[2].state = 2
	fake.balls[3].state = 2
	snap = _snap(rig)
	var balls: Dictionary = snap["balls"]
	_check(int(balls["configured"]) == 6, "adapter_balls_configured", str(balls))
	_check(int(balls["pickable"]) == 2, "adapter_balls_pickable", str(balls))
	_check(int(balls["flying"]) == 1, "adapter_balls_flying", str(balls))
	_check(int(balls["held"]) == 1, "adapter_balls_held", str(balls))
	_check(int(balls["consumed"]) == 2, "adapter_balls_consumed", str(balls))

	# A ground ball in pickup cooldown is in world, but not pickable.
	fake.balls[2].state = 0
	fake.balls[2].pickable = false
	snap = _snap(rig)
	balls = snap["balls"]
	_check(int(balls["ground"]) == 3, "adapter_balls_ground", str(balls))
	_check(int(balls["pickable"]) == 2, "adapter_balls_ground_not_pickable", str(balls))
	_check(int(balls["consumed"]) == 1, "adapter_balls_ground_in_world", str(balls))

	fake.time_left = 138.9
	snap = _snap(rig)
	var key_a := String(snap["state_key"])
	fake.time_left = 138.1
	snap = _snap(rig)
	var key_b := String(snap["state_key"])
	_check(key_a == key_b, "adapter_key_subsecond_stable")
	fake.time_left = 137.0
	snap = _snap(rig)
	_check(key_a != String(snap["state_key"]), "adapter_key_second_changes")
	await _dispose(rig)


func _test_context() -> void:
	print("HUD_TEST GROUP context")
	var rig := _make_rig()
	var fake: FakeGame = rig["fake"]
	var ctrl = rig["ctrl"]
	await process_frame
	var snap := _snap(rig)
	var p: FakePlayer = fake.human
	p.special_points = 4
	p.has_ball = true
	snap = _snap(rig)
	var ctx: Dictionary = ctrl._context_for(snap)
	_check(ctx["kind"] == "special_ready" and bool(ctx["ready"]), "context_special_ready", str(ctx))
	_check(String(ctx["notice"]).contains("4/4") and String(ctx["notice"]).contains("PRONTO"), "context_special_ready_notice", str(ctx["notice"]))

	p.has_ball = false
	# Zero pickable balls: absence of possession must not claim a free ball.
	for b in fake.balls:
		b.state = 2
		b.pickable = false
	snap = _snap(rig)
	ctx = ctrl._context_for(snap)
	_check(ctx["kind"] == "special_no_ball", "context_special_no_ball", str(ctx))
	_check(String(ctx["notice"]) == "4/4 · SEM BOLA LIVRE", "context_special_no_ball_notice", str(ctx["notice"]))

	fake.balls[0].state = 0
	fake.balls[0].pickable = true
	snap = _snap(rig)
	ctx = ctrl._context_for(snap)
	_check(String(ctx["notice"]) == "4/4 · PEGUE UMA BOLA", "context_special_free_ball_notice", str(ctx["notice"]))

	p.special_points = 0
	snap = _snap(rig)
	for b in fake.balls:
		b.state = 2
		b.pickable = false
	snap = _snap(rig)
	ctx = ctrl._context_for(snap)
	_check(String(ctx["notice"]) == "SEM BOLA EM CAMPO", "context_no_ball_no_free_claim", str(ctx["notice"]))

	for b in fake.balls:
		b.state = 0
		b.pickable = false
	snap = _snap(rig)
	ctx = ctrl._context_for(snap)
	_check(String(ctx["notice"]) == "BOLA EM REPOSIÇÃO", "context_ground_notice", str(ctx["notice"]))

	fake.match_state = 2
	snap = _snap(rig)
	ctx = ctrl._context_for(snap)
	_check(ctx["kind"] == "pause", "context_pause", str(ctx))
	fake.match_state = 1
	snap = _snap(rig)

	var ia_snap: Dictionary = snap.duplicate(true)
	ia_snap["controlled_id"] = ""
	ia_snap["observed_id"] = "Inner_0_0"
	ia_snap["mode"] = "IA_VS_IA"
	ctx = ctrl._context_for(ia_snap)
	_check(ctx["kind"] == "observed", "context_observed", str(ctx))
	var none_snap: Dictionary = ia_snap.duplicate(true)
	none_snap["observed_id"] = ""
	ctx = ctrl._context_for(none_snap)
	_check(ctx["kind"] == "none", "context_no_character", str(ctx))
	await _dispose(rig)


func _test_hp_animation() -> void:
	print("HUD_TEST GROUP hp_animation")
	var rig := _make_rig()
	var fake: FakeGame = rig["fake"]
	var ctrl = rig["ctrl"]
	await process_frame
	ctrl.begin_preview()
	fake.human.hp = 100.0
	ctrl.set_preview_snapshot(_snap(rig), true)
	fake.human.hp = 40.0
	ctrl.set_preview_snapshot(_snap(rig), false)
	var first_display := float(ctrl.hp_display[0][0])
	_check(is_equal_approx(float(fake.human.hp), 40.0), "hp_number_target_immediate")
	_check(is_equal_approx(first_display, 100.0), "hp_bar_starts_previous", str(first_display))
	ctrl._advance(0.10)
	var mid := float(ctrl.hp_display[0][0])
	_check(mid < 100.0 and mid > 40.0, "hp_bar_interpolates", str(mid))
	ctrl._advance(0.25)
	_check(is_equal_approx(float(ctrl.hp_display[0][0]), 40.0), "hp_bar_reaches_target", str(ctrl.hp_display[0][0]))
	ctrl.end_preview()
	await _dispose(rig)


func _test_events() -> void:
	print("HUD_TEST GROUP events")
	var rig := _make_rig()
	var fake: FakeGame = rig["fake"]
	var bus: HudEventBus = rig["bus"]
	var ctrl = rig["ctrl"]
	await process_frame
	var p: FakePlayer = fake.human
	var ball: FakeBall = fake.balls[0]
	p.special_points = 4
	var ev := bus.capture_confirmed(p, ball, 84.0, 84.0, 4, 4)
	_check(ctrl.announce["text"] == "CATCH!", "event_capture_text", str(ctrl.announce))
	_check(String(ctrl.announce["sub"]) == "CAPTURA · ESPECIAL 4/4", "event_capture_4_charges_sub", str(ctrl.announce["sub"]))
	_check(not String(ctrl.announce["sub"]).contains("+1"), "event_capture_4_no_false_gain", str(ctrl.announce["sub"]))
	_check(int(ev.value) == 0, "event_capture_4_gain_zero", str(ev.value))

	bus.capture_confirmed(p, ball, 84.0, 84.0, 0, 1)
	_check(String(ctrl.announce["sub"]) == "CAPTURA · ESPECIAL 1/4", "event_capture_0_charges", str(ctrl.announce["sub"]))
	bus.capture_confirmed(p, ball, 84.0, 84.0, 3, 4)
	_check(String(ctrl.announce["sub"]) == "CAPTURA · ESPECIAL 4/4", "event_capture_3_charges", str(ctrl.announce["sub"]))

	ctrl.announce["remaining"] = 0.5
	ctrl._on_event(ev)
	_check(is_equal_approx(float(ctrl.announce["remaining"]), 0.5), "event_duplicate_dropped", str(ctrl.announce["remaining"]))

	bus.parry_attempted(p, true, "", 1, 0)
	_check(ctrl.announce["text"] == "PARRY!", "event_parry_attempt_text", str(ctrl.announce))
	_check(String(ctrl.announce["sub"]).contains("TAPA ATIVO"), "event_parry_attempt_cost", str(ctrl.announce["sub"]))
	_check(String(ctrl.context_override.get("notice", "")) == "TAPA ATIVO", "event_parry_attempt_not_contact", str(ctrl.context_override))
	bus.parry_contact(p, ball, 30.0)
	_check(String(ctrl.context_override.get("notice", "")) == "CONTATO CONFIRMADO", "event_parry_contact_confirmed", str(ctrl.context_override))
	_check(String(ctrl.announce["sub"]).contains("REBATEU"), "event_parry_contact_sub", str(ctrl.announce["sub"]))
	bus.block_confirmed(p, ball, 8.0)
	_check(ctrl.announce["text"] == "BLOCK!", "event_block_text", str(ctrl.announce))
	_check(String(ctrl.announce["sub"]).contains("8 HP"), "event_block_damage", str(ctrl.announce["sub"]))

	bus.parry_attempted(p, false, "no_charge", 0, 0)
	_check(ctrl.announce["text"] == "SEM MP!", "event_parry_no_charge_text", str(ctrl.announce))
	_check(ctrl.announce["sub"] == "TAPA INDISPONÍVEL", "event_parry_no_charge_sub", str(ctrl.announce))

	bus.pass_rejected(p, ball, "unavailable")
	_check(ctrl.announce["text"] == "PASSE PERDIDO", "event_pass_rejected_text", str(ctrl.announce))
	_check(ctrl.announce["sub"] == "RECEPÇÃO FALHOU", "event_pass_rejected_sub", str(ctrl.announce))

	var victim: FakePlayer = fake.inner_team[1][0]
	victim.hp = 0.0
	victim.alive = false
	bus.damage_applied(victim, 10.0, 0.0, 10.0, p, ball)
	ctrl._advance(0.31)
	_check(is_equal_approx(float(ctrl.hp_display[1][0]), 0.0), "event_fatal_hp_zero", str(ctrl.hp_display[1][0]))
	var snap := _snap(rig)
	var ko_entry := {}
	for entry in snap["players"]:
		if entry["id"] == victim.name:
			ko_entry = entry
	_check(ctrl.view.hp_text(ko_entry) == "KO", "event_fatal_numeric_ko", ctrl.view.hp_text(ko_entry))
	_check(String(ctrl.announce["sub"]).contains("−10 HP"), "event_fatal_damage_sub", str(ctrl.announce["sub"]))

	bus.knockout(victim)
	_check(ctrl.announce["text"] == "K.O.!", "event_ko_text", str(ctrl.announce))
	bus.control_changed(victim, p, "ko")
	_check(ctrl.announce["text"] == "K.O.!", "event_ko_not_overwritten_by_auto_switch", str(ctrl.announce))
	fake.match_state = 3
	bus.match_ended(1, "KO", 0.0, 100.0)
	_check(ctrl.view_host.visible == false, "event_match_end_hides_hud")
	_check(String(ctrl.announce["text"]) == "", "event_match_end_clears_announce", str(ctrl.announce))
	await _dispose(rig)


func _test_theme_switching() -> void:
	print("HUD_TEST GROUP theme_switching")
	var rig := _make_rig()
	var bus: HudEventBus = rig["bus"]
	var ctrl = rig["ctrl"]
	await process_frame
	ctrl.animation_paused = true
	ctrl.hp_display[0][0] = 42.0
	ctrl._show_announce("CATCH!", "CAPTURA · ESPECIAL 3/4")
	ctrl.announce["remaining"] = 0.7
	ctrl.announce["alpha"] = 1.0
	var baseline: int = int(ctrl.count_nodes(ctrl))
	var ids: Array[String] = ctrl.theme_ids()
	for i in range(100):
		ctrl.apply_theme(ids[i % ids.size()], false)
		await process_frame
	_check(ctrl.view_host.get_child_count() == 1, "switch_100_single_view", str(ctrl.view_host.get_child_count()))
	_check(ctrl.count_nodes(ctrl) <= baseline + 2, "switch_100_no_node_leak", "%d -> %d" % [baseline, ctrl.count_nodes(ctrl)])
	_check(bus.occurred.get_connections().size() == 1, "switch_100_single_bus_connection", str(bus.occurred.get_connections().size()))
	_check(is_equal_approx(float(ctrl.announce["remaining"]), 0.7), "switch_100_preserve_announce", str(ctrl.announce["remaining"]))
	_check(is_equal_approx(float(ctrl.hp_display[0][0]), 42.0), "switch_100_preserve_hp", str(ctrl.hp_display[0][0]))
	_check(ctrl.view.profile != null and String(ctrl.view.profile.id) == ctrl.theme_id, "switch_100_profile_matches")
	var saved_before: String = ctrl._load_saved_theme()
	ctrl.apply_theme("hyper", true)
	_check(ctrl._load_saved_theme() == "hyper", "switch_100_persist_saved", ctrl._load_saved_theme())
	ctrl.apply_theme(saved_before, true)
	await _dispose(rig)


func _test_thresholds() -> void:
	print("HUD_TEST GROUP thresholds")
	var rig := _make_rig()
	var fake: FakeGame = rig["fake"]
	var ctrl = rig["ctrl"]
	await process_frame
	var snap := _snap(rig)
	var entry: Dictionary = ctrl._entry_by_id(snap, "Inner_0_0")
	entry["hp_ratio"] = 0.25
	entry["alive"] = true
	_check(ctrl.view.is_low(entry), "threshold_low_25")
	entry["hp_ratio"] = 0.2501
	_check(not ctrl.view.is_low(entry), "threshold_low_above_25")
	entry["is_human"] = false
	_check(not ctrl.view.is_active(entry), "threshold_1p_requires_human")
	fake.time_left = 15.0
	snap = _snap(rig)
	_check(bool(snap["time_critical"]), "threshold_time_15")
	fake.time_left = 16.0
	snap = _snap(rig)
	_check(not bool(snap["time_critical"]), "threshold_time_16")
	await _dispose(rig)
