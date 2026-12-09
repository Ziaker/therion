extends SceneTree
## Combate real: bola fisica -> ball._check_hits -> main.on_ball_hit ->
## CharacterStats.resolve_defense -> Catch/Block/Hit/Parry.
## godot --headless --path game --script res://tests/stats/run_stats_combat_integration.gd

const Rules = preload("res://scripts/stats/stat_rules.gd")

var _checks := 0
var _failures: Array[String] = []
var game: Node = null


func _initialize() -> void:
	call_deferred("_run")


func _check(ok: bool, name: String) -> void:
	_checks += 1
	if not ok:
		_failures.append(name)
		printerr("STATS_COMBAT_FAIL ", name)


func _run() -> void:
	var packed: PackedScene = load("res://main.tscn")
	game = packed.instantiate()
	root.add_child(game)
	await process_frame
	await physics_frame
	game._autoplay = true
	game.start_match()
	await physics_frame
	await physics_frame
	for p in game.players:
		if is_instance_valid(p):
			p.set_physics_process(false)
	for b in game.balls:
		if is_instance_valid(b):
			b.set_physics_process(false)

	var victim = game.inner_team[0][0]
	var attacker = game.inner_team[1][0]
	var ball = game.balls[0]
	_reset_duel(victim, attacker, ball)

	# CATCH: janela aberta e velocidade abaixo do limite do STR neutro (30).
	victim.catch_timer = 0.3
	victim.set_physics_process(true)
	_launch_at(ball, attacker, victim, 20.0)
	var caught := await _wait_until(func() -> bool: return victim.has_ball, 90)
	_check(caught, "catch below limit")
	_check(is_equal_approx(victim.hp, 100.0), "catch no damage")
	_check(victim.special_points == 1, "catch +1 charge")

	# BLOCK fisico: janela aberta, bola real acima do limite de captura.
	_reset_duel(victim, attacker, ball)
	if game.has_method("_end_hitstop"):
		game._end_hitstop()
	victim.catch_timer = 1.0
	victim.set_physics_process(true)
	_launch_at(ball, attacker, victim, 40.0, 2.5)
	var physical_block := await _wait_until(func() -> bool:
		return ball.team == -1 and victim.hp < 100.0, 90)
	_check(physical_block, "physical block resolved")
	_check(ball.state == 0, "physical block neutralized")

	# BLOCK direto: mesma decisao, sem depender de tempo de voo.
	_reset_duel(victim, attacker, ball)
	victim.catch_timer = 0.3
	_direct_hit(victim, ball, 40.0)
	_check(not victim.has_ball, "block no capture")
	_check(is_equal_approx(victim.hp, 100.0 - float(Rules.final_damage(20.0, 1.0 - Rules.block_reduction(5)))), "block damage 50%")
	_check(ball.state == 0, "block ball neutralized")
	_check(ball.team == -1, "block ball neutral owner")

	# HIT: sem janela defensiva, dano bruto integral.
	_reset_duel(victim, attacker, ball)
	_direct_hit(victim, ball, 20.0)
	_check(is_equal_approx(victim.hp, 80.0), "hit 20 raw damage")

	# PARRY: tapa pago rebate a bola, sem dano na vitima.
	_reset_duel(victim, attacker, ball)
	victim.parry_timer = 0.24
	victim.special_points = 1
	game.aim_point = attacker.global_position + Vector3(0.0, 1.0, 0.0)
	victim.aim_target = game.aim_point
	_direct_hit(victim, ball, 20.0)
	_check(victim.hp == 100.0, "parry no damage")
	_check(ball.team == victim.team, "parry flips team")
	_check(ball.attack_profile == 3, "parry profile")

	# DODGE nao concede i-frame: contato real ainda acerta.
	_reset_duel(victim, attacker, ball)
	var victim_rt = game.character_stats.get_character(StringName(victim.name))
	_check(victim_rt != null, "runtime present")
	if victim_rt != null:
		_check(victim_rt.request_dodge(Vector3.RIGHT, true, true, false, false), "dodge request")
		_check(victim.stat_dodge_active(), "dodge active mirrored")
		_check(not victim.is_invulnerable(), "dodge has no i-frames")
		_direct_hit(victim, ball, 20.0)
		_check(victim.hp < 100.0, "dodge does not cancel real hit")

	# DODGE interrompido por parede: a janela ativa termina e entra RECOVERY.
	_reset_duel(victim, attacker, ball)
	var wall := StaticBody3D.new()
	var wall_shape := BoxShape3D.new()
	wall_shape.size = Vector3(0.2, 2.0, 4.0)
	var wall_col := CollisionShape3D.new()
	wall_col.shape = wall_shape
	wall.add_child(wall_col)
	wall.position = Vector3(1.5, 1.0, 0.0)
	game.add_child(wall)
	victim.global_position = Vector3(0.0, 0.03, 0.0)
	victim.set_human(true)
	game.human = victim
	game._autoplay = false
	victim.set_physics_process(true)
	for _i in range(12):
		await physics_frame
		if victim.is_on_floor():
			break
	var wall_rt = game.character_stats.get_character(StringName(victim.name))
	var wall_dodge := false
	if wall_rt != null:
		wall_rt.reset()
		wall_dodge = wall_rt.request_dodge(Vector3(1.0, 0.0, 0.0), victim.is_on_floor(), true, false, false)
	for _i in range(24):
		await physics_frame
	var wall_recovery := false
	if wall_rt != null:
		wall_recovery = not wall_rt.dodge.is_active() and int(wall_rt.dodge.snapshot().state) == 2
	_check(wall_dodge and wall_recovery, "wall interrupts dodge into recovery")
	wall.queue_free()
	victim.set_human(false)
	game._autoplay = true

	_finish()


func _reset_duel(victim: Node, attacker: Node, ball: Node) -> void:
	if game.has_method("_end_hitstop"):
		game._end_hitstop()
	victim.global_position = Vector3(0.0, 0.03, 0.0)
	victim.velocity = Vector3.ZERO
	victim.hp = 100.0
	victim.alive = true
	victim.has_ball = false
	victim.held_ball = null
	victim.catch_timer = 0.0
	victim.catch_cd = 0.0
	victim.parry_timer = 0.0
	victim.parry_cd = 0.0
	victim.special_points = 0
	victim._ai_timer = 999.0
	victim._ai_dir = Vector3.ZERO
	victim._ai_jump_want = false
	victim._knockback_vel = Vector3.ZERO
	victim._airborne_knockback = false
	victim._knockdown_timer = 0.0
	victim._knockback_chain = {}
	victim._knockback_damage = 0.0
	victim.set_human(false)
	var rt = game.character_stats.get_character(StringName(victim.name))
	if rt != null:
		rt.reset()
	attacker.global_position = Vector3(8.0, 0.03, 0.0)
	if ball != null:
		ball.reset_to_spawn()
		ball.set_physics_process(true)


func _launch_at(ball: Node, attacker: Node, victim: Node, speed: float, origin_x := 6.0) -> void:
	var origin := Vector3(origin_x, 1.0, 0.0)
	var target: Vector3 = victim.global_position + Vector3(0.0, 1.0, 0.0)
	var dir := (target - origin).normalized()
	ball.launch(origin, dir * speed, attacker, 1, 20.0)


func _direct_hit(victim: Node, ball: Node, speed: float) -> void:
	ball.state = 1
	ball.team = 1
	ball.damage = 20.0
	ball.is_pass = false
	ball.pass_target = null
	ball.global_position = victim.global_position + Vector3(1.0, 1.0, 0.0)
	ball.linear_velocity = Vector3(-speed, 0.0, 0.0)
	game.on_ball_hit(victim, ball, ball.global_position)


func _wait_until(predicate: Callable, frames: int) -> bool:
	for _i in range(frames):
		if bool(predicate.call()):
			return true
		await physics_frame
	return bool(predicate.call())


func _finish() -> void:
	print("STATS_COMBAT_RESULT ", JSON.stringify({
		"ok": _failures.is_empty(), "checks": _checks, "failed": _failures.size(),
		"failures": _failures,
	}))
	quit(0 if _failures.is_empty() else 1)
