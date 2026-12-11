extends SceneTree
## Testa modos (amistoso/torneio), dificuldade, morte subita e estatisticas.
## Run: godot --headless --path game --script res://scripts/tests/modes_test.gd

const MatchSettingsScript = preload("res://scripts/match/match_settings.gd")

var main = null
var failures: Array[String] = []
var checks := 0


func _init() -> void:
	_run.call_deferred()


func _check(cond: bool, label: String) -> void:
	checks += 1
	if not cond:
		failures.append(label)


func _run() -> void:
	var s = MatchSettingsScript.new()
	s.persist = false
	_check(is_equal_approx(float(s.DIFFICULTIES[0].skill), 0.72), "skill_facil")
	_check(is_equal_approx(s.rival_skill(), 1.0), "skill_normal_amistoso")
	s.mode = MatchSettingsScript.MODE_TOURNAMENT
	_check(is_equal_approx(s.rival_skill(), 0.9), "skill_torneio_rodada1")
	for i in range(4):
		var res: Dictionary = s.report_result(true, 100.0)
		_check(bool(res.advance) and not bool(res.champion), "avanca_%d" % i)
	_check(s.tournament_stage == 4, "stage_4")
	_check(s.rival_skill() > 1.2, "skill_final_alta")
	var lost: Dictionary = s.report_result(false, 0.0)
	_check(bool(lost.retry) and s.tournament_stage == 4, "derrota_repete_rodada")
	var champ: Dictionary = s.report_result(true, 80.0)
	_check(bool(champ.champion) and s.tournament_finished(), "campeao")
	_check(int(s.records["champion"]) == 1 and int(s.records["best_streak"]) == 4, "records")

	var packed = load("res://main.tscn")
	main = packed.instantiate()
	root.add_child(main)
	await process_frame
	await physics_frame
	main.settings.persist = false
	main.settings.mode = MatchSettingsScript.MODE_TOURNAMENT
	main.settings.tournament_stage = 3
	main.settings.difficulty_index = 2
	main.start_match()
	await physics_frame
	await physics_frame
	var expect: float = main.settings.rival_skill()
	_check(is_equal_approx(float(main.inner_team[1][0].ai_skill), expect), "ai_skill_rival")
	_check(is_equal_approx(float(main.inner_team[0][1].ai_skill), 1.0), "ai_skill_aliado")
	_check(is_equal_approx(main.time_left, main.settings.match_time()) or main.time_left < main.settings.match_time(), "tempo_config")
	_check(String(main.character_profile_overrides.get("Inner_1_1", "")) == "titan", "perfil_rival_torneio")
	_check(main.rival_label() == "MUR", "rotulo_rival")

	# Morte subita: empate no tempo nao decide a partida.
	main.settings.mode = MatchSettingsScript.MODE_EXHIBITION
	main.start_match()
	await physics_frame
	for tm in range(2):
		for ip in main.inner_team[tm]:
			ip.hp = 50.0
	main.time_left = 0.0
	for _i in range(4):
		await process_frame
	_check(main.match_state == main.MatchState.PLAYING, "empate_continua")
	_check(main.sudden_death, "morte_subita_ativa")
	_check(main.time_left > 20.0, "morte_subita_30s")
	var victim = main.inner_team[0][0]
	victim.take_damage(10.0, main.inner_team[1][0], null, Vector3.ZERO)
	for _i in range(4):
		await process_frame
	_check(main.match_state == main.MatchState.RESULT, "morte_subita_decide")
	_check(main.result_title.text == "DERROTA", "morte_subita_derrota")
	_check(main.result_stats.text.find("DANO") >= 0, "stats_na_tela")

	# Contagem regressiva 3-2-1: congela o jogo ate o VAI.
	main.countdown_enabled = true
	main.start_match()
	await physics_frame
	_check(main.match_state == main.MatchState.PLAYING and not main.is_playing(), "contagem_congela")
	var t_before: float = main.time_left
	main._update_countdown(1.2)
	_check(not main.is_playing() and is_equal_approx(main.time_left, t_before), "contagem_parcial_sem_relogio")
	main._update_countdown(2.0)
	_check(main.is_playing(), "contagem_termina_libera")
	main.countdown_enabled = false

	# Estatisticas.
	main.match_stats.reset()
	main.match_stats.add_hit(main.inner_team[0][1], 22.0, false)
	main.match_stats.add_hit(main.inner_team[0][1], 30.0, true)
	main.match_stats.add_catch(main.inner_team[1][0])
	_check(int(main.match_stats.damage[0]) == 52 and main.match_stats.hits[0] == 2, "stats_dano")
	_check(main.match_stats.kos[0] == 1 and main.match_stats.catches[1] == 1, "stats_ko_catch")
	_check(main.match_stats.mvp(0) == "Inner_0_1", "stats_mvp")

	print("MODES_TEST checks=%d failures=%s" % [checks, failures])
	quit(0 if failures.is_empty() else 1)
