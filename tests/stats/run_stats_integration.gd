extends SceneTree
## Integracao real: main.tscn + Players + Ball + CharacterStats V1.
## Roda headless: godot --headless --path game --script res://tests/stats/run_stats_integration.gd

const Rules = preload("res://scripts/stats/stat_rules.gd")
const Defense = preload("res://scripts/stats/defensive_resolution.gd")

var _checks := 0
var _failures: Array[String] = []
var game: Node = null


func _initialize() -> void:
	call_deferred("_run")


func _check(ok: bool, name: String) -> void:
	_checks += 1
	if not ok:
		_failures.append(name)
		printerr("STATS_INTEGRATION_FAIL ", name)


func _near(actual: float, expected: float, name: String, tol := 0.0001) -> void:
	_check(absf(actual - expected) <= tol, "%s actual=%.8f expected=%.8f" % [name, actual, expected])


func _run() -> void:
	var packed: PackedScene = load("res://main.tscn")
	game = packed.instantiate()
	root.add_child(game)
	await process_frame
	await physics_frame
	game._autoplay = true
	game.set_character_profile("Inner_0_0", "titan")
	game.set_character_profile("Inner_1_0", "acrobat")
	game.start_match()
	await physics_frame
	await physics_frame
	for p in game.players:
		if is_instance_valid(p):
			p.set_physics_process(false)
	for b in game.balls:
		if is_instance_valid(b):
			b.set_physics_process(false)

	var titan = game.inner_team[0][0]
	var acrobat = game.inner_team[1][0]
	var titan_rt = game.character_stats.get_character(StringName(titan.name))
	var acro_rt = game.character_stats.get_character(StringName(acrobat.name))
	_check(titan_rt != null and acro_rt != null, "runtimes registered")
	if titan_rt == null or acro_rt == null:
		_finish()
		return
	_check(String(titan_rt.snapshot().profile_id) == "titan", "titan profile id")
	_check(String(acro_rt.snapshot().profile_id) == "acrobat", "acrobat profile id")
	_near(float(titan.hp), float(titan_rt.max_hp()), "titan hp equals max")
	_near(float(acrobat.hp), float(acro_rt.max_hp()), "acrobat hp equals max")
	_check(titan_rt.max_hp() == 112, "titan max 112")
	_check(acro_rt.max_hp() == 92, "acrobat max 92")
	_near(titan.stat_run_speed(), Rules.run_speed(2), "titan run speed")
	_near(acrobat.stat_run_speed(), Rules.run_speed(9), "acrobat run speed")
	_near(titan.stat_sprint_speed(), Rules.sprint_speed(2), "titan sprint speed")
	_near(acrobat.stat_sprint_speed(), Rules.sprint_speed(9), "acrobat sprint speed")
	_near(titan.stat_jump_velocity(), Rules.jump_velocity(2), "titan jump")
	_near(acrobat.stat_jump_velocity(), Rules.jump_velocity(9), "acrobat jump")

	var target: Vector3 = acrobat.global_position + Vector3(0.0, 1.0, 0.0)
	var titan_sol: Dictionary = titan.get_throw_solution(target, 0.0)
	var acro_sol: Dictionary = acrobat.get_throw_solution(target, 0.0)
	var titan_attack: int = Rules.Attack.AIR if bool(titan_sol.get("airborne", false)) else Rules.Attack.NORMAL
	var acro_attack: int = Rules.Attack.AIR if bool(acro_sol.get("airborne", false)) else Rules.Attack.NORMAL
	var titan_base: float = 25.0 if titan_attack == Rules.Attack.AIR else 20.0
	var acro_base: float = 25.0 if acro_attack == Rules.Attack.AIR else 20.0
	var titan_payload: Dictionary = titan.stat_throw_payload(titan_attack, 22.0, titan_base)
	var acro_payload: Dictionary = acrobat.stat_throw_payload(acro_attack, 22.0, acro_base)
	_near(float(titan_payload.damage), Rules.attack_damage(titan_attack, 8), "titan damage")
	_near(float(acro_payload.damage), Rules.attack_damage(acro_attack, 4), "acrobat damage")
	_near(float(titan_sol.nominal_speed), Rules.nominal_speed(titan_attack, 8), "titan throw speed")
	_near(float(acro_sol.nominal_speed), Rules.nominal_speed(acro_attack, 4), "acrobat throw speed")

	var titan_catch: Dictionary = game.character_stats.resolve_defense(StringName(titan.name),
		Vector3(Rules.catch_limit(8), 0, 0), 20.0, true, false, true)
	var titan_block: Dictionary = game.character_stats.resolve_defense(StringName(titan.name),
		Vector3(Rules.catch_limit(8) + 0.1, 0, 0), 20.0, true, false, true)
	_check(int(titan_catch.outcome) == Defense.Outcome.CATCH, "titan catch at limit")
	_check(int(titan_block.outcome) == Defense.Outcome.BLOCK, "titan block above limit")
	_near(float(titan_block.damage), float(Rules.final_damage(20.0, 1.0 - Rules.block_reduction(8))), "titan block damage")
	_near(float(titan_block.knockback_mult), Rules.BLOCK_KNOCKBACK_MULT * Rules.knockback_mult(2), "titan block knockback")

	# Troca de controle: o runtime pertence ao personagem.
	var titan_runtime_id: int = titan_rt.get_instance_id()
	game._switch_controlled()
	await physics_frame
	_check(game.human != titan, "control switched")
	_check(titan.stats_runtime != null and titan.stats_runtime.get_instance_id() == titan_runtime_id, "runtime stays with character")
	_check(game.human.stats_runtime != null, "new controlled has runtime")

	# Dodge: 15 ticks ativos, recuperacao integral pela SAG do perfil.
	var dir := Vector3.RIGHT
	_check(titan_rt.request_dodge(dir, true, true, false, false), "titan dodge start")
	_near(titan_rt.dodge.movement_intent().length(), Rules.run_speed(2) * Rules.DODGE_SPEED_MULT, "titan dodge speed")
	for i in range(14):
		titan_rt.advance(1.0 / 60.0)
	_check(titan_rt.dodge.is_active(), "dodge active before tick 15")
	titan_rt.advance(1.0 / 60.0)
	_check(not titan_rt.dodge.is_active(), "dodge recovery at tick 15")
	_near(float(titan_rt.dodge.snapshot().remaining), Rules.dodge_recovery(2), "titan dodge recovery")

	# Modificador: efetivo no runtime e HP maximo continua na DEF permanente.
	_check(titan_rt.apply_modifier(Rules.Attribute.STR, 2, 1.0), "modifier applied")
	_check(titan_rt.effective_values().x == 10, "modifier clamp")
	_check(titan_rt.max_hp() == 112, "modifier does not change max hp")
	var mod_before := float(titan_rt.modifiers.snapshot()[0].remaining)
	game._set_paused(true)
	for _i in range(8):
		await physics_frame
	var mod_paused := float(titan_rt.modifiers.snapshot()[0].remaining)
	_check(is_equal_approx(mod_paused, mod_before), "pause does not consume modifier")
	game._set_paused(false)
	game._start_hitstop(8)
	for _i in range(8):
		await physics_frame
	var mod_hitstop := float(titan_rt.modifiers.snapshot()[0].remaining)
	_check(is_equal_approx(mod_hitstop, mod_before), "hitstop does not consume modifier")
	while game._hitstop_ticks > 0:
		await physics_frame
	titan_rt.reset()

	# KO marca o runtime; a nova partida cria um runtime vivo.
	titan.hp = 1.0
	titan.take_damage(5.0)
	_check(not titan_rt.is_alive(), "KO marks runtime")

	# Re-registro por nova partida: perfil e vida voltam ao maximo.
	game.set_character_profile("Inner_0_0", "fortress")
	game.start_match()
	await physics_frame
	await physics_frame
	var fortress = game.inner_team[0][0]
	var fort_rt = game.character_stats.get_character(StringName(fortress.name))
	_check(fort_rt != null, "fortress registered after new match")
	if fort_rt != null:
		_check(fort_rt.max_hp() == 116, "fortress max 116")
		_near(float(fortress.hp), 116.0, "fortress hp max")
	_near(float(fortress.stat_run_speed()), Rules.run_speed(2), "fortress run")

	game.return_to_menu()
	await process_frame
	_check(game.character_stats.get_character(StringName(fortress.name)) == null, "end match clears runtimes")
	_finish()


func _finish() -> void:
	print("STATS_INTEGRATION_RESULT ", JSON.stringify({
		"ok": _failures.is_empty(), "checks": _checks, "failed": _failures.size(),
		"failures": _failures,
	}))
	quit(0 if _failures.is_empty() else 1)
