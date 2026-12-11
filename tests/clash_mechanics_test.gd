extends Node

## COURTSIDE POWER CLASH — mechanical acceptance suite.
##
## Runs on the real main scene and real RigidBody physics. It never fakes the
## lock, never uses Engine.time_scale and never measures with a hardcoded 60 Hz
## conversion: it records the effective physics delta and tick count.
##
## Scenarios in this first gate:
##   lock          two frontal flying balls, 60-tick sustain, single impulse
##   transfer      flying ball vs resting ball
##   third         third ball physically cancels the lock -> normal impact
##   simultaneous  three balls in the same contact event -> normal impact only
##   held          held ball is immune
##   guards        pickup/capture/volley blocked during the lock
##   lifecycle     reset ends the session atomically
##   double        duplicate A->B/B->A contact yields one session

const BALL_FLYING := 1
const BALL_GROUND := 0
const BALL_HELD := 2

var game: Node
var director: Node
var results: Array = []
var failures: Array = []
var _players_home: Array = []


func _ready() -> void:
	seed(20261209)
	process_mode = Node.PROCESS_MODE_ALWAYS
	game = load("res://main.tscn").instantiate()
	add_child(game)
	await get_tree().process_frame
	game._autoplay = false
	game.start_match()
	await get_tree().process_frame
	director = game.power_clash_director
	director.verbose = true
	_players_home.clear()
	for p in game.players:
		_players_home.append({
			"p": p, "pos": p.global_position, "layer": p.collision_layer,
			"mask": p.collision_mask, "hp": p.hp,
		})
	await _scenario_lock()
	await _scenario_transfer()
	await _scenario_third()
	await _scenario_simultaneous()
	await _scenario_held()
	await _scenario_guards()
	await _scenario_lifecycle()
	await _scenario_double_callback()
	await _scenario_third_early()
	await _scenario_third_mid()
	await _scenario_third_late()
	await _scenario_third_miss()
	await _scenario_two_clashes()
	await _scenario_four_plus()
	await _scenario_ownership()
	await _scenario_hitstop()
	await _scenario_hud_camera()
	await _scenario_repetition()
	await _scenario_axis_variants()
	await _scenario_crossing_trails()
	await _scenario_player_crossing()
	await _scenario_consume_and_match_end()
	await _scenario_pause()
	await _scenario_removal()
	var ok := failures.is_empty()
	print("CLASH_MECH_RESULT ok=%s scenarios=%s failures=%s" % [
		str(ok), " ".join(results), str(failures)])
	game.queue_free()
	await get_tree().process_frame
	get_tree().quit(0 if ok else 1)


# ---------------------------------------------------------------------------
# Scenarios
# ---------------------------------------------------------------------------
func _scenario_lock() -> void:
	var name := "lock"
	_prepare()
	var a = game.balls[0]
	var b = game.balls[1]
	_launch(a, Vector3(-0.9, 1.05, 0.0), Vector3(9.0, 0.0, 0.0))
	_launch(b, Vector3(0.9, 1.05, 0.0), Vector3(-9.0, 0.0, 0.0))
	var started := await _wait_session(120)
	if not started:
		_fail(name, "session_not_started", {})
		return
	var s = director.sessions[0]
	var a0: Vector3 = a.global_position
	var b0: Vector3 = b.global_position
	var ticks := 0
	var max_drift := 0.0
	var max_speed := 0.0
	var deltas: Array[float] = []
	var last_time := 0.0
	while not s.ended and ticks < 240:
		await get_tree().physics_frame
		var dt := float(get_physics_process_delta_time())
		deltas.append(dt)
		ticks += 1
		if s.ended:
			break
		max_drift = maxf(max_drift, maxf(a.global_position.distance_to(a0), b.global_position.distance_to(b0)))
		max_speed = maxf(max_speed, maxf(a.linear_velocity.length(), b.linear_velocity.length()))
		last_time = float(s.time)
	var reason := String(s.end_reason)
	var freeze_ok: bool = max_drift <= 0.02 and max_speed <= 0.01
	var duration_ok: bool = absf(float(s.time) - 1.0) <= 0.0001 and int(s.ticks) == 60
	var natural_ok := reason == "natural"
	var single := _session_count() == 1
	var va: Vector3 = a.linear_velocity
	var vb: Vector3 = b.linear_velocity
	var impulses_ok := va.x < -0.5 and vb.x > 0.5 and va.length() < 9.5 and vb.length() < 9.5
	var no_damage := _no_damage()
	var dt_ok := deltas.size() > 0 and absf(deltas[0] - 1.0 / 60.0) < 0.002
	_record(name, started and freeze_ok and duration_ok and natural_ok and single and impulses_ok and no_damage and dt_ok, {
		"started": started,
		"hold_ticks": int(s.ticks),
		"hold_time": float(s.time),
		"max_drift": max_drift,
		"max_speed": max_speed,
		"reason": reason,
		"single_session": single,
		"va": va,
		"vb": vb,
		"impulses_ok": impulses_ok,
		"no_damage": no_damage,
		"physics_dt": deltas[0] if deltas.size() > 0 else 0.0,
		"dt_60hz": dt_ok,
	}, name)


func _scenario_transfer() -> void:
	var name := "transfer"
	_prepare()
	var a = game.balls[0]
	var b = game.balls[1]
	b.drop_at(Vector3(0.0, 0.32, 0.0))
	await get_tree().physics_frame
	var start_b: Vector3 = b.global_position
	_launch(a, Vector3(-1.4, 0.72, 0.0), Vector3(9.5, 0.0, 0.0))
	# Bola rapida x bola parada: NAO e Power Clash (exige as duas em voo e rapidas).
	var started := await _wait_session(60)
	await _wait_physics(30)
	var moved: bool = b.global_position.distance_to(start_b) > 0.15 or b.linear_velocity.length() > 0.4
	_record(name, (not started) and _session_count() == 0 and moved, {
		"clash_started": started,
		"sessions": _session_count(),
		"b_speed": b.linear_velocity.length(),
		"b_state": b.state,
		"b_moved": moved,
	}, name)


func _scenario_third() -> void:
	var name := "third"
	_prepare()
	var a = game.balls[0]
	var b = game.balls[1]
	var c = game.balls[2]
	_launch(a, Vector3(-0.9, 1.05, 0.0), Vector3(9.0, 0.0, 0.0))
	_launch(b, Vector3(0.9, 1.05, 0.0), Vector3(-9.0, 0.0, 0.0))
	var started := await _wait_session(120)
	if not started:
		_fail(name, "session_not_started", {})
		return
	var s = director.sessions[0]
	await _wait_physics(20)
	_launch(c, Vector3(0.0, 1.05, -1.6), Vector3(0.0, 0.0, 10.0))
	var contact := await _wait_true(func() -> bool: return bool(s.ended), 120)
	var end_reason := String(s.end_reason)
	var end_time := float(s.time)
	var c_moved: bool = c.linear_velocity.length() > 0.4 or c.global_position.z > -1.0
	var pair_released := not bool(a.get("_clash_active")) and not bool(b.get("_clash_active"))
	var ids_ok: bool = s.ball_a == a and s.ball_b == b and s.ball_a != c and s.ball_b != c
	var instant_ok: bool = end_time > 0.0 and end_time < 1.0
	var normal_phase: bool = int(s.phase) == 3
	var renderer_normal: bool = s.renderer != null and is_instance_valid(s.renderer) and int(s.renderer.phase) == 3
	await _wait_physics(20)
	var no_restart := not bool(a.get("_clash_active")) and not bool(b.get("_clash_active"))
	var visual_cleared: bool = s.visual_done and s.renderer == null
	var hud_ends := 0
	if game.hud_events != null:
		for e in game.hud_events.history:
			if e.kind == HudEvent.Kind.CLASH_ENDED and String(e.reason) == "clash_break":
				hud_ends += 1
	_record(name, started and contact and end_reason == "clash_break" and instant_ok and c_moved and pair_released and no_restart and ids_ok and normal_phase and renderer_normal and visual_cleared and hud_ends == 1, {
		"contact": contact,
		"reason": end_reason,
		"end_time": end_time,
		"c_moved": c_moved,
		"pair_released": pair_released,
		"no_restart": no_restart,
		"ids_ok": ids_ok,
		"normal_phase": normal_phase,
		"renderer_normal": renderer_normal,
		"visual_cleared": visual_cleared,
		"hud_ends": hud_ends,
		"c_speed": c.linear_velocity.length(),
	}, name)


func _scenario_simultaneous() -> void:
	var name := "simultaneous"
	_prepare()
	var a = game.balls[0]
	var b = game.balls[1]
	var c = game.balls[2]
	# Equilateral contact: all three pairs reach the 0.56 m contact distance on
	# the same physics step (no ordered A->B then C).
	var dirs := [Vector3(0.0, 0.0, -1.0),
		Vector3(-0.8660254, 0.0, 0.5),
		Vector3(0.8660254, 0.0, 0.5)]
	var r := 0.36
	var speed := 5.0
	_launch(a, Vector3(0.0, 1.05, 0.0) + dirs[0] * r, -dirs[0] * speed)
	_launch(b, Vector3(0.0, 1.05, 0.0) + dirs[1] * r, -dirs[1] * speed)
	_launch(c, Vector3(0.0, 1.05, 0.0) + dirs[2] * r, -dirs[2] * speed)
	var clash_started := false
	for _i in range(80):
		await get_tree().physics_frame
		if _session_count() > 0:
			clash_started = true
			break
	var normal_events: int = int(director.get("_last_triple_frame")) >= 0
	var hud_clash := 0
	if game.hud_events != null:
		for e in game.hud_events.history:
			if e.kind == HudEvent.Kind.CLASH_STARTED:
				hud_clash += 1
	var all_free := not bool(a.get("_clash_active")) and not bool(b.get("_clash_active")) and not bool(c.get("_clash_active"))
	_record(name, not clash_started and normal_events and hud_clash == 0 and all_free, {
		"clash_started": clash_started,
		"normal_frame": director.get("_last_triple_frame"),
		"hud_clash": hud_clash,
		"all_free": all_free,
	}, name)


func _scenario_held() -> void:
	var name := "held"
	_prepare()
	var h = game.inner_team[0][0]
	h.global_position = Vector3(4.0, 0.03, 0.0)
	h.collision_layer = 0
	h.collision_mask = 0
	var held = game.balls[1]
	held.capture(h)
	h.has_ball = true
	h.held_ball = held
	held.global_position = Vector3(4.0, 1.0, 0.0)
	var flyer = game.balls[0]
	_launch(flyer, Vector3(2.0, 1.0, 0.0), Vector3(10.0, 0.0, 0.0))
	await _wait_physics(100)
	var no_clash := _session_count() == 0
	_record(name, no_clash and held.state == BALL_HELD and not held.visible and h.has_ball and h.hp == 100.0, {
		"no_clash": no_clash,
		"held_state": held.state,
		"held_visible": held.visible,
		"player_has_ball": h.has_ball,
		"hp": h.hp,
	}, name)


func _scenario_guards() -> void:
	var name := "guards"
	_prepare()
	var a = game.balls[0]
	var b = game.balls[1]
	var player = game.inner_team[0][0]
	_launch(a, Vector3(-0.9, 1.05, 0.0), Vector3(9.0, 0.0, 0.0))
	_launch(b, Vector3(0.9, 1.05, 0.0), Vector3(-9.0, 0.0, 0.0))
	var started := await _wait_session(120)
	if not started:
		_fail(name, "session_not_started", {})
		return
	var pickup_blocked: bool = not a.can_pickup()
	var volley_blocked: bool = not a.can_volley_by(player)
	var state_before: int = a.state
	var team_before: int = a.team
	a.capture(player)
	var capture_blocked: bool = a.state == state_before and not player.has_ball
	player.special_points = 1
	player.global_position = Vector3(0.0, 0.03, 0.0)
	player.catch_cd = 999.0
	var parry_result: bool = false
	if player.has_method("request_parry"):
		parry_result = bool(player.request_parry())
	var parry_blocked: bool = a.team == team_before and player.hp == 100.0 and a.state == state_before
	_record(name, started and pickup_blocked and volley_blocked and capture_blocked and parry_blocked, {
		"pickup_blocked": pickup_blocked,
		"volley_blocked": volley_blocked,
		"capture_blocked": capture_blocked,
		"parry_blocked": parry_blocked,
		"parry_result": parry_result,
		"state": a.state,
	}, name)


func _scenario_lifecycle() -> void:
	var name := "lifecycle"
	_prepare()
	var a = game.balls[0]
	var b = game.balls[1]
	_launch(a, Vector3(-0.9, 1.05, 0.0), Vector3(9.0, 0.0, 0.0))
	_launch(b, Vector3(0.9, 1.05, 0.0), Vector3(-9.0, 0.0, 0.0))
	var started := await _wait_session(120)
	if not started:
		_fail(name, "session_not_started", {})
		return
	var s = director.sessions[0]
	a.reset_to_spawn()
	var released := not bool(b.get("_clash_active")) and not bool(b.get("_clash_pending"))
	var session_gone := _session_count() == 0
	var no_orphan: bool = s.visual_done or s.renderer == null
	_record(name, started and released and session_gone and no_orphan, {
		"b_active": bool(b.get("_clash_active")),
		"session_gone": session_gone,
		"no_orphan": no_orphan,
	}, name)


func _scenario_double_callback() -> void:
	var name := "double_callback"
	_prepare()
	var a = game.balls[0]
	var b = game.balls[1]
	_launch(a, Vector3(-0.9, 1.05, 0.0), Vector3(9.0, 0.0, 0.0))
	_launch(b, Vector3(0.9, 1.05, 0.0), Vector3(-9.0, 0.0, 0.0))
	var started := await _wait_session(120)
	if not started:
		_fail(name, "session_not_started", {})
		return
	director.report_contact(b, a)
	director.report_contact(a, b)
	await get_tree().physics_frame
	var one := _session_count() == 1
	var id := int(director.sessions[0].id)
	_record(name, one and id > 0, {"sessions": _session_count(), "id": id}, name)


func _scenario_third_early() -> void:
	await _third_timing("third_early", 2, -1.35) # launch ~0.03 s after lock


func _scenario_third_mid() -> void:
	await _third_timing("third_mid", 30, -1.35)


func _scenario_third_late() -> void:
	await _third_timing("third_late", 50, -1.15)


func _third_timing(name: String, delay_frames: int, launch_z: float) -> void:
	_prepare()
	var a = game.balls[0]
	var b = game.balls[1]
	var c = game.balls[2]
	_launch(a, Vector3(-0.9, 1.05, 0.0), Vector3(9.0, 0.0, 0.0))
	_launch(b, Vector3(0.9, 1.05, 0.0), Vector3(-9.0, 0.0, 0.0))
	var started := await _wait_session(120)
	if not started:
		_fail(name, "session_not_started", {})
		return
	var s = director.sessions[0]
	await _wait_physics(delay_frames)
	_launch(c, Vector3(0.0, 1.05, launch_z), Vector3(0.0, 0.0, 14.0))
	var contact := await _wait_true(func() -> bool: return bool(s.ended), 90)
	var cancel_ok: bool = String(s.end_reason) == "clash_break" and float(s.time) < 1.0
	var released: bool = not bool(a.get("_clash_active")) and not bool(b.get("_clash_active"))
	_record(name, contact and cancel_ok and released, {
		"contact": contact,
		"reason": s.end_reason,
		"end_time": s.time,
		"launch_z": launch_z,
	}, name)


func _scenario_third_miss() -> void:
	var name := "third_miss"
	_prepare()
	var a = game.balls[0]
	var b = game.balls[1]
	var c = game.balls[2]
	_launch(a, Vector3(-0.9, 1.05, 0.0), Vector3(9.0, 0.0, 0.0))
	_launch(b, Vector3(0.9, 1.05, 0.0), Vector3(-9.0, 0.0, 0.0))
	var started := await _wait_session(120)
	if not started:
		_fail(name, "session_not_started", {})
		return
	var s = director.sessions[0]
	_launch(c, Vector3(5.0, 1.05, -3.0), Vector3(0.0, 0.0, 10.0))
	var completed := await _wait_true(func() -> bool: return bool(s.ended), 150)
	_record(name, started and completed and String(s.end_reason) == "natural", {
		"completed": completed,
		"reason": s.end_reason,
		"time": s.time,
	}, name)


func _scenario_two_clashes() -> void:
	_prepare()
	var a = game.balls[0]
	var b = game.balls[1]
	var c = game.balls[2]
	var d = game.balls[3]
	_launch(a, Vector3(-0.9, 1.05, 3.0), Vector3(9.0, 0.0, 0.0))
	_launch(b, Vector3(0.9, 1.05, 3.0), Vector3(-9.0, 0.0, 0.0))
	_launch(c, Vector3(-3.0, 1.05, -0.9), Vector3(0.0, 0.0, 9.0))
	_launch(d, Vector3(-3.0, 1.05, 0.9), Vector3(0.0, 0.0, -9.0))
	var two := false
	for _i in range(120):
		await get_tree().physics_frame
		if _session_count() == 2:
			two = true
			break
	var sessions_ok := _session_count() == 2
	var ended := 0
	var max_ticks := 0
	if two:
		var s1 = director.sessions[0]
		var s2 = director.sessions[1]
		for _i in range(120):
			await get_tree().physics_frame
			if s1.ended:
				ended |= 1
			if s2.ended:
				ended |= 2
			max_ticks = maxi(max_ticks, maxi(int(s1.ticks), int(s2.ticks)))
			if ended == 3:
				break
	var reasons_ok: bool = two and String(director.sessions[0].end_reason) == "natural" and String(director.sessions[1].end_reason) == "natural"
	_record("two_clashes", two and sessions_ok and ended == 3 and reasons_ok and max_ticks == 60, {
		"two_started": two,
		"sessions": _session_count(),
		"ended_mask": ended,
		"max_ticks": max_ticks,
	}, "two_clashes")


func _scenario_four_plus() -> void:
	_prepare()
	var balls: Array = game.balls.slice(0, 4)
	var dirs := [Vector3(-1.0, 0.0, -1.0), Vector3(1.0, 0.0, -1.0),
		Vector3(-1.0, 0.0, 1.0), Vector3(1.0, 0.0, 1.0)]
	var before_clash := 0
	if game.hud_events != null:
		for e in game.hud_events.history:
			if e.kind == HudEvent.Kind.CLASH_STARTED:
				before_clash += 1
	for i in range(4):
		var d: Vector3 = dirs[i].normalized()
		_launch(balls[i], Vector3(0.0, 1.05, 0.0) + d * 0.41, -d * 8.0)
	for _i in range(100):
		await get_tree().physics_frame
	var normal := int(director.pending_4plus) > 0
	var no_session := _session_count() == 0
	var hud_after := 0
	if game.hud_events != null:
		for e in game.hud_events.history:
			if e.kind == HudEvent.Kind.CLASH_STARTED:
				hud_after += 1
	# 4+ balls: normal impact only; the definitive rule is still pending.
	_record("four_plus_pending", normal and no_session and hud_after == before_clash, {
		"normal": normal,
		"no_session": no_session,
		"pending_count": director.pending_4plus,
		"hud_clash": hud_after,
	}, "four_plus_pending")


func _scenario_ownership() -> void:
	_prepare()
	var a = game.balls[0]
	var b = game.balls[1]
	var target = game.inner_team[0][2]
	a.launch(Vector3(-0.9, 1.05, 0.0), Vector3(9.0, 0.0, 0.0), game.inner_team[0][1], 1, 27.0, true, target)
	b.launch(Vector3(0.9, 1.05, 0.0), Vector3(-9.0, 0.0, 0.0), game.inner_team[0][1], 1, 27.0, true, target)
	var started := await _wait_session(120)
	if not started:
		_fail("ownership", "session_not_started", {})
		return
	var s = director.sessions[0]
	var before := {
		"team_a": a.team, "dmg_a": a.damage, "pass_a": a.is_pass, "target_a": a.pass_target,
		"team_b": b.team, "dmg_b": b.damage, "pass_b": b.is_pass, "target_b": b.pass_target,
	}
	while not s.ended:
		await get_tree().physics_frame
	var after := {
		"team_a": a.team, "dmg_a": a.damage, "pass_a": a.is_pass, "target_a": a.pass_target,
		"team_b": b.team, "dmg_b": b.damage, "pass_b": b.is_pass, "target_b": b.pass_target,
	}
	var same := true
	for k in before:
		if before[k] != after[k]:
			same = false
	_record("ownership", started and same, {"same": same, "before": before, "after": after}, "ownership")


func _scenario_hitstop() -> void:
	_prepare()
	game.hitstop_enabled = true
	game.hitstop_ticks = 4
	var a = game.balls[0]
	var b = game.balls[1]
	_launch(a, Vector3(-0.9, 1.05, 0.0), Vector3(9.0, 0.0, 0.0))
	_launch(b, Vector3(0.9, 1.05, 0.0), Vector3(-9.0, 0.0, 0.0))
	var started := await _wait_session(120)
	if not started:
		_fail("hitstop", "session_not_started", {})
		return
	var s = director.sessions[0]
	await _wait_physics(15)
	var time_before := float(s.time)
	game._start_hitstop(game.hitstop_ticks)
	await _wait_physics(2)
	var time_during := float(s.time)
	await _wait_true(func() -> bool: return int(game._hitstop_ticks) <= 0, 30)
	var time_after := float(s.time)
	var completed := await _wait_true(func() -> bool: return bool(s.ended), 150)
	var paused_ok: bool = absf(time_during - time_before) <= 1.0 / 60.0 + 0.0001
	var resumed_ok: bool = time_after >= time_before and time_after < time_before + 0.2
	_record("hitstop", paused_ok and resumed_ok and completed and int(s.ticks) == 60, {
		"before": time_before,
		"during": time_during,
		"after": time_after,
		"ticks": s.ticks,
		"paused_ok": paused_ok,
		"resumed_ok": resumed_ok,
	}, "hitstop")


func _scenario_hud_camera() -> void:
	_prepare()
	var a = game.balls[0]
	var b = game.balls[1]
	_launch(a, Vector3(-0.9, 1.05, 0.0), Vector3(9.0, 0.0, 0.0))
	_launch(b, Vector3(0.9, 1.05, 0.0), Vector3(-9.0, 0.0, 0.0))
	var started := await _wait_session(120)
	if not started:
		_fail("hud_camera", "session_not_started", {})
		return
	var s = director.sessions[0]
	await _wait_physics(20)
	var hud_start := 0
	var hud_end_before := 0
	if game.hud_events != null:
		for e in game.hud_events.history:
			if e.kind == HudEvent.Kind.CLASH_STARTED:
				hud_start += 1
			elif e.kind == HudEvent.Kind.CLASH_ENDED:
				hud_end_before += 1
	var ctx_ok: bool = not game.hud_controller.context_override.is_empty() and String(game.hud_controller.context_override.get("kind", "")) == "clash"
	var env_ok: bool = float(director.get_camera_envelope()) > 0.5
	var camera_ok: bool = game.camera_engine != null and game.camera_engine.is_enabled() and float(game.camera_engine.get("_composer").get("clash_envelope")) > 0.5
	var camera_offset = game.camera_engine.get("_composer").get("clash_offset")
	var eye_ok: bool = camera_offset is Vector3 and (camera_offset as Vector3).length() > 0.01
	var vfx_ok: bool = s.renderer != null and is_instance_valid(s.renderer) and int(s.renderer.phase) == 1 and int(s.renderer.run_id) == int(s.id)
	while not s.ended:
		await get_tree().physics_frame
	await _wait_physics(25)
	var vfx_cleared: bool = s.visual_done and s.renderer == null
	var hud_end := 0
	if game.hud_events != null:
		for e in game.hud_events.history:
			if e.kind == HudEvent.Kind.CLASH_ENDED:
				hud_end += 1
	var clear_ok: bool = game.hud_controller.context_override.is_empty()
	var env_zero: bool = float(director.get_camera_envelope()) <= 0.001
	var offset_zero: bool = (game.camera_engine.get("_composer").get("clash_offset") as Vector3).length() <= 0.001
	_record("hud_camera", started and hud_start == 1 and ctx_ok and env_ok and camera_ok and eye_ok and vfx_ok and hud_end == hud_end_before + 1 and clear_ok and env_zero and offset_zero and vfx_cleared, {
		"hud_start": hud_start,
		"ctx_ok": ctx_ok,
		"env_ok": env_ok,
		"camera_ok": camera_ok,
		"eye_ok": eye_ok,
		"vfx_ok": vfx_ok,
		"vfx_cleared": vfx_cleared,
		"hud_end": hud_end,
		"clear_ok": clear_ok,
		"env_zero": env_zero,
		"offset_zero": offset_zero,
	}, "hud_camera")


func _scenario_repetition() -> void:
	_prepare()
	var all_ok := true
	var counts: Array = []
	for rep in range(3):
		_prepare()
		var a = game.balls[0]
		var b = game.balls[1]
		_launch(a, Vector3(-0.9, 1.05, 0.0), Vector3(9.0, 0.0, 0.0))
		_launch(b, Vector3(0.9, 1.05, 0.0), Vector3(-9.0, 0.0, 0.0))
		var started := await _wait_session(120)
		if not started:
			all_ok = false
			break
		var s = director.sessions[0]
		await _wait_true(func() -> bool: return bool(s.ended), 150)
		await _wait_physics(30)
		await get_tree().process_frame
		await get_tree().process_frame
		var root = director.get("_root")
		var children: int = root.get_child_count() if root != null and is_instance_valid(root) else -1
		if children > 0 and root != null:
			var names: Array = []
			for c in root.get_children():
				names.append("%s(q=%s)" % [String(c.name), str(c.is_queued_for_deletion())])
			print("CLASH_REPETITION_CHILDREN rep=%d children=%s phase=%d phase_time=%.3f visual_done=%s sessions=%d renderer=%s" % [
				rep, str(names), int(s.phase), float(s.phase_time), str(s.visual_done),
				director.sessions.size(),
				str(s.renderer != null and is_instance_valid(s.renderer))])
		counts.append(children)
		if _session_count() != 0 or children != 0:
			all_ok = false
	_record("repetition", all_ok, {"root_children": counts, "sessions": _session_count()}, "repetition")


func _scenario_axis_variants() -> void:
	var all_ok := true
	var ok = await _run_variant("variant_diagonal",
		Vector3(-0.8, 1.05, -0.8), Vector3(9.0, 0.0, 9.0),
		Vector3(0.8, 1.05, 0.8), Vector3(-9.0, 0.0, -9.0), 0.5)
	all_ok = all_ok and bool(ok)
	ok = await _run_variant("variant_asymmetric",
		Vector3(-0.9, 1.05, 0.0), Vector3(12.0, 0.0, 0.0),
		Vector3(0.9, 1.05, 0.0), Vector3(-7.0, 0.0, 0.0), 0.5)
	all_ok = all_ok and bool(ok)
	var vertical_ok := await _vertical_no_clash("variant_vertical")
	all_ok = all_ok and vertical_ok
	ok = await _run_variant("variant_high_speed",
		Vector3(-1.1, 1.05, 0.0), Vector3(30.0, 0.0, 0.0),
		Vector3(1.1, 1.05, 0.0), Vector3(-30.0, 0.0, 0.0), 0.5)
	all_ok = all_ok and bool(ok)
	_record("axis_variants", all_ok, {"diagonal": true, "vertical_no_clash": true, "asymmetric": true, "high_speed": true}, "axis_variants")

## Duas bolas subindo/descendo na vertical nao podem gerar clash (sem velocidade
## horizontal util). Confirma a regra e que nenhuma sessao nasce.
func _vertical_no_clash(name: String) -> bool:
	_prepare()
	var a = game.balls[0]
	var b = game.balls[1]
	a.gravity_scale = 0.0
	b.gravity_scale = 0.0
	_launch(a, Vector3(0.0, 0.75, 0.0), Vector3(0.0, 9.0, 0.0))
	_launch(b, Vector3(0.0, 2.15, 0.0), Vector3(0.0, -9.0, 0.0))
	var started := await _wait_session(60)
	var ok: bool = not started and _session_count() == 0
	_record(name, ok, {"clash_started": started, "sessions": _session_count()}, name)
	return ok


func _run_variant(name: String, pa: Vector3, va: Vector3, pb: Vector3, vb: Vector3, gravity: float) -> bool:
	_prepare()
	var a = game.balls[0]
	var b = game.balls[1]
	a.gravity_scale = gravity
	b.gravity_scale = gravity
	_launch(a, pa, va)
	_launch(b, pb, vb)
	var started := await _wait_session(120)
	if not started:
		_fail(name, "session_not_started", {})
		return false
	var s = director.sessions[0]
	var ticks := 0
	while not s.ended and ticks < 180:
		await get_tree().physics_frame
		ticks += 1
	var ok: bool = String(s.end_reason) == "natural" and int(s.ticks) == 60 \
		and a.linear_velocity.is_finite() and b.linear_velocity.is_finite()
	print("CLASH_MECH %s ok=%s ticks=%d reason=%s va=%s vb=%s" % [
		name, str(ok), int(s.ticks), String(s.end_reason), str(a.linear_velocity), str(b.linear_velocity)])
	return ok


func _scenario_crossing_trails() -> void:
	_prepare()
	var a = game.balls[0]
	var b = game.balls[1]
	_launch(a, Vector3(-0.9, 1.05, 0.0), Vector3(20.0, 0.0, 0.0))
	_launch(b, Vector3(0.9, 1.05, 0.0), Vector3(-20.0, 0.0, 0.0))
	var started := await _wait_session(120)
	if not started:
		_fail("crossing_trails", "session_not_started", {})
		return
	var s = director.sessions[0]
	var trail_cleared: bool = a._trail_points.is_empty() and a._trail_mesh.get_surface_count() == 0
	while not s.ended:
		await get_tree().physics_frame
	await _wait_physics(12)
	var trail_restored: bool = a._trail_points.size() > 0
	_record("crossing_trails", started and trail_cleared and trail_restored, {
		"trail_cleared": trail_cleared,
		"trail_restored": trail_restored,
		"state": a.state,
		"speed": a.linear_velocity.length(),
		"trail_points": a._trail_points.size(),
		"camera_dist_sq": a._camera_distance_sq(),
	}, "crossing_trails")


func _scenario_player_crossing() -> void:
	_prepare()
	var a = game.balls[0]
	var b = game.balls[1]
	_launch(a, Vector3(-0.9, 1.05, 0.0), Vector3(9.0, 0.0, 0.0))
	_launch(b, Vector3(0.9, 1.05, 0.0), Vector3(-9.0, 0.0, 0.0))
	var started := await _wait_session(120)
	if not started:
		_fail("player_crossing", "session_not_started", {})
		return
	var s = director.sessions[0]
	var h = game.inner_team[0][0]
	for i in range(35):
		await get_tree().physics_frame
		h.global_position = Vector3(-0.7 + 0.04 * float(i), 0.03, 0.0)
		h.velocity = Vector3.ZERO
		h._knockback_vel = Vector3.ZERO
	var no_damage: bool = h.hp == 100.0
	var still_locked: bool = not s.ended and bool(a.get("_clash_active"))
	while not s.ended:
		await get_tree().physics_frame
	_record("player_crossing", started and no_damage and still_locked, {
		"no_damage": no_damage,
		"still_locked": still_locked,
		"hp": h.hp,
	}, "player_crossing")


func _scenario_consume_and_match_end() -> void:
	_prepare()
	var a = game.balls[0]
	var b = game.balls[1]
	_launch(a, Vector3(-0.9, 1.05, 0.0), Vector3(9.0, 0.0, 0.0))
	_launch(b, Vector3(0.9, 1.05, 0.0), Vector3(-9.0, 0.0, 0.0))
	var started := await _wait_session(120)
	if not started:
		_fail("consume_end", "session_not_started", {})
		return
	a.consume()
	await _wait_physics(2)
	var consume_ok: bool = _session_count() == 0 and not bool(b.get("_clash_active")) and a.state == BALL_HELD
	_prepare()
	a = game.balls[0]
	b = game.balls[1]
	_launch(a, Vector3(-0.9, 1.05, 0.0), Vector3(9.0, 0.0, 0.0))
	_launch(b, Vector3(0.9, 1.05, 0.0), Vector3(-9.0, 0.0, 0.0))
	started = await _wait_session(120)
	if not started:
		_fail("consume_end", "second_session_not_started", {})
		return
	game._end_match(0, "clash_test")
	await _wait_physics(2)
	var match_end_ok: bool = _session_count() == 0 and not bool(a.get("_clash_active")) and not bool(b.get("_clash_active"))
	game.start_match()
	await _wait_physics(2)
	_record("consume_end", consume_ok and match_end_ok, {
		"consume_ok": consume_ok,
		"match_end_ok": match_end_ok,
	}, "consume_end")


func _scenario_pause() -> void:
	_prepare()
	var a = game.balls[0]
	var b = game.balls[1]
	_launch(a, Vector3(-0.9, 1.05, 0.0), Vector3(9.0, 0.0, 0.0))
	_launch(b, Vector3(0.9, 1.05, 0.0), Vector3(-9.0, 0.0, 0.0))
	var started := await _wait_session(120)
	if not started:
		_fail("pause", "session_not_started", {})
		return
	var s = director.sessions[0]
	await _wait_physics(10)
	var t0 := float(s.time)
	get_tree().paused = true
	for _i in range(12):
		await get_tree().process_frame
	var t1 := float(s.time)
	get_tree().paused = false
	var paused_ok: bool = absf(t1 - t0) <= 0.0001
	var completed := await _wait_true(func() -> bool: return bool(s.ended), 180)
	_record("pause", started and paused_ok and completed and int(s.ticks) == 60, {
		"t0": t0,
		"t1": t1,
		"paused_ok": paused_ok,
		"ticks": s.ticks,
	}, "pause")


func _scenario_removal() -> void:
	_prepare()
	var a = game.balls[0]
	var b = game.balls[1]
	_launch(a, Vector3(-0.9, 1.05, 0.0), Vector3(9.0, 0.0, 0.0))
	_launch(b, Vector3(0.9, 1.05, 0.0), Vector3(-9.0, 0.0, 0.0))
	var started := await _wait_session(120)
	if not started:
		_fail("removal", "session_not_started", {})
		return
	a.queue_free()
	await _wait_physics(5)
	var ok: bool = _session_count() == 0 and not bool(b.get("_clash_active")) and not bool(b.get("_clash_pending"))
	_record("removal", started and ok, {"sessions": _session_count(), "b_active": bool(b.get("_clash_active"))}, "removal")


# ---------------------------------------------------------------------------
# Helpers
# ---------------------------------------------------------------------------
## O jogo agora nasce com 2 bolas; estes cenarios de clash precisam de ate 4 em voo.
func _ensure_balls(n: int) -> void:
	while game.balls.size() < n:
		var b = game.BallScript.new()
		b.name = "TestBall%d" % game.balls.size()
		game.add_child(b)
		b.setup(game, Vector3(30.0 + float(game.balls.size()), 0.0, 0.0))
		game.balls.append(b)

func _prepare() -> void:
	game.start_match()
	_ensure_balls(4)
	game._autoplay = false
	for entry in _players_home:
		var p = entry["p"]
		if is_instance_valid(p):
			p.global_position = Vector3(16.0 if p.team == 0 else -16.0, 0.03, 10.0)
			p.velocity = Vector3.ZERO
			p._knockback_vel = Vector3.ZERO
			p._ai_timer = 999.0
			p.catch_cd = 999.0
			p.catch_timer = 0.0
			p.parry_cd = 999.0
			p.parry_timer = 0.0
			p.throw_cd = 999.0
			p._throw_phase = 0
			p.has_ball = false
			p.held_ball = null
			p.hp = 100.0
			p.alive = true
			p.collision_layer = int(entry.get("layer", p.collision_layer))
			p.collision_mask = int(entry.get("mask", p.collision_mask))
	for b in game.balls:
		b.reset_to_spawn()
		b.gravity_scale = 0.5
		b.consume()
	await get_tree().physics_frame


func _launch(ball, origin: Vector3, vel: Vector3) -> void:
	var thrower = game.inner_team[0][1]
	ball.launch(origin, vel, thrower, 0, 20.0)


func _wait_session(max_frames: int) -> bool:
	for _i in range(max_frames):
		await get_tree().physics_frame
		if _session_count() > 0:
			return true
	return false


func _wait_true(cond: Callable, max_frames: int) -> bool:
	for _i in range(max_frames):
		await get_tree().physics_frame
		if bool(cond.call()):
			return true
	return false


func _wait_physics(n: int) -> void:
	for _i in range(n):
		await get_tree().physics_frame


func _session_count() -> int:
	if director == null or not is_instance_valid(director):
		return 0
	return director.sessions.size()


func _no_damage() -> bool:
	for p in game.players:
		if p.hp < 100.0:
			return false
	return true


func _record(name: String, ok: bool, metrics: Dictionary, _scenario: String) -> void:
	results.append(name)
	if not ok:
		failures.append(name)
	print("CLASH_MECH %s ok=%s metrics=%s" % [name, str(ok), str(metrics)])


func _fail(name: String, reason: String, metrics: Dictionary) -> void:
	results.append(name)
	failures.append(name)
	print("CLASH_MECH %s ok=false reason=%s metrics=%s" % [name, reason, str(metrics)])
