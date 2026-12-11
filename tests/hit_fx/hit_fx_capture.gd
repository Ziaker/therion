extends Node
## Gravacao de evidencia: bolada real no gameplay, camera do jogo.
## godot --path game --write-movie captures/hit_fx_raw.avi --fixed-fps 60 \
##   res://tests/hit_fx/hit_fx_capture.tscn
##
## O video tem: impacto normal, segundo impacto e um replay em camera lenta.

var game: Node
var human: Node
var clean := false


func _ready() -> void:
	seed(20261209)
	for a in OS.get_cmdline_user_args():
		if a == "--clean":
			clean = true
	game = load("res://main.tscn").instantiate()
	add_child(game)
	await get_tree().process_frame
	game._autoplay = false
	game.start_match()
	await get_tree().process_frame
	await get_tree().physics_frame
	human = _use_human(Vector3.ZERO, 1 if clean else 0)
	game._snap_camera()
	if clean:
		await _run_clean()
		get_tree().quit()
		return
	await _wait(0.85)

	var hit1 := await _hit_from(Vector3(3.4, 0.03, 1.2), 26.0)
	print("HIT_FX_CAPTURE normal_1=", hit1, " hp=", human.hp)
	await _wait(1.20)

	_prepare_next_hit()
	var hit2 := await _hit_from(Vector3(-3.6, 0.03, 1.3), 27.0)
	print("HIT_FX_CAPTURE normal_2=", hit2, " hp=", human.hp)
	await _wait(1.10)

	_prepare_next_hit()
	Engine.time_scale = 0.22
	await _wait(0.30)
	var hit3 := await _hit_from(Vector3(2.8, 0.03, 1.0), 24.0)
	print("HIT_FX_CAPTURE slow_3=", hit3, " hp=", human.hp)
	await _wait(2.60, true)
	Engine.time_scale = 1.0
	await _wait(0.35)
	print("HIT_FX_CAPTURE fim bursts=", _count_bursts(game))
	get_tree().quit()


## Take limpo para avaliar o FX: HUD/filtro/outros corpos fora, camera e bolada reais.
func _run_clean() -> void:
	for p in game.players:
		p.visible = p == human
	if game.hud_root:
		game.hud_root.visible = false
	if game.legacy_hud_root:
		game.legacy_hud_root.visible = false
	if game.filter_fx and game.filter_fx.has_method("set_bypass"):
		game.filter_fx.set_bypass(true)
	game._snap_camera()
	await _wait(0.80, true)

	var hit1 := await _hit_from(Vector3(3.2, 0.03, 1.4), 26.0, true)
	_clear_puffs(game)
	game._announce_timer = 0.0
	if game.announce_label:
		game.announce_label.visible = false
	print("HIT_FX_CLEAN normal_1=", hit1, " hp=", human.hp)
	await _wait(1.30, true)

	_prepare_next_hit()
	human.visible = true
	Engine.time_scale = 0.22
	await _wait(0.25, true)
	var hit2 := await _hit_from(Vector3(3.2, 0.03, 1.4), 25.0, true)
	_clear_puffs(game)
	game._announce_timer = 0.0
	if game.announce_label:
		game.announce_label.visible = false
	print("HIT_FX_CLEAN slow_2=", hit2, " hp=", human.hp)
	await _wait(2.10, true)
	Engine.time_scale = 1.0
	await _wait(0.20, true)
	print("HIT_FX_CLEAN fim bursts=", _count_bursts(game))


func _use_human(pos: Vector3, team: int = 0) -> Node:
	var h = game.inner_team[team][0]
	game.human = h
	for p in game.players:
		p.set_human(false)
		p.set_physics_process(true)
	h.set_human(true)
	h.set_physics_process(true)
	h.global_position = pos
	h.velocity = Vector3.ZERO
	h.hp = 100.0
	h.alive = true
	h.catch_cd = 999.0
	h.catch_timer = 0.0
	h.parry_cd = 999.0
	h.parry_timer = 0.0
	h.throw_cd = 999.0
	h._throw_phase = 0
	h.has_ball = false
	h.held_ball = null
	h.special_points = 0
	h._ai_timer = 999.0
	h._ai_dir = Vector3.ZERO
	h._ai_jump_want = false
	h._knockback_vel = Vector3.ZERO
	h._airborne_knockback = false
	h._knockdown_timer = 0.0
	for p in game.players:
		if p != h:
			_place_far(p)
	return h


func _place_far(p: Node) -> void:
	var side := 1.0 if int(p.team) == 1 else -1.0
	p.global_position = Vector3(14.0 * side, 0.03, 8.0)
	p.velocity = Vector3.ZERO
	p._ai_timer = 999.0
	p._ai_dir = Vector3.ZERO
	p._ai_jump_want = false
	p._ai_jump_cd = 999.0
	p.catch_cd = 999.0
	p.catch_timer = 0.0
	p.parry_cd = 999.0
	p.parry_timer = 0.0
	p.special_points = 0
	p.throw_cd = 999.0
	p._throw_phase = 0
	p.has_ball = false
	p.held_ball = null
	p._knockback_vel = Vector3.ZERO


func _prepare_next_hit() -> void:
	human.global_position = Vector3.ZERO
	human.velocity = Vector3.ZERO
	human.hp = 100.0
	human.alive = true
	human.has_ball = false
	human.held_ball = null
	human.catch_timer = 0.0
	human.parry_timer = 0.0
	human._throw_phase = 0
	human._knockback_vel = Vector3.ZERO
	human._airborne_knockback = false
	human._knockdown_timer = 0.0
	human._knockback_chain = {}
	game._snap_camera()


func _hit_from(origin_xz: Vector3, speed: float, hide_attacker := false) -> bool:
	var attacker = game.inner_team[0 if int(human.team) == 1 else 1][0]
	_place_far(attacker)
	attacker.global_position = origin_xz
	for b in game.balls:
		if is_instance_valid(b):
			b.reset_to_spawn()
	var ball = game.balls[0]
	var origin: Vector3 = attacker.global_position + Vector3(0.0, 1.05, 0.0)
	var target: Vector3 = human.global_position + Vector3(0.0, 1.05, 0.0)
	var dir: Vector3 = (target - origin).normalized()
	ball.launch(origin, dir * speed, attacker, int(attacker.team), 20.0)
	if hide_attacker:
		attacker.visible = false
	var hp0: float = human.hp
	var t0 := Time.get_ticks_msec()
	var timeout := 4000 if Engine.time_scale < 1.0 else 1600
	while human.hp >= hp0 and Time.get_ticks_msec() - t0 < timeout:
		await get_tree().physics_frame
	return human.hp < hp0


func _wait(seconds: float, ignore_time_scale := false) -> void:
	await get_tree().create_timer(seconds, true, false, ignore_time_scale).timeout


func _count_bursts(parent: Node) -> int:
	var n := 0
	for child in parent.get_children():
		if String(child.name).begins_with("HitBurst"):
			n += 1
		n += _count_bursts(child)
	return n


func _clear_puffs(parent: Node) -> void:
	for child in parent.get_children():
		if String(child.name).begins_with("ImpactPuff"):
			if is_instance_valid(child):
				child.free()
		else:
			_clear_puffs(child)


func _exit_tree() -> void:
	Engine.time_scale = 1.0
