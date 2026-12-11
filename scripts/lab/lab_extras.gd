extends RefCounted
const _UserPaths = preload("res://scripts/core/user_paths.gd")
## Extras do lab (F7): acoes reais do jogador, medicao, valores ajustaveis e utilidades.
## Ligado por anim_lab.gd (abas JOGO, MEDIR, VALORES, LAB). Nao muda regra do jogo:
## so aciona as mesmas funcoes que o jogo usa e mostra o resultado.

const FXC := preload("res://scripts/fx/ball_fx_config.gd")
const ArenaThemes := preload("res://scripts/arena/arena_themes.gd")
const STATE_PATH := "user://lab_state.cfg"
const CHARS := ["mummy", "badboon", "ronin", "block"]
const SUBJECT_HOME := Vector3(-4.0, 0.0, 0.0)
const DUMMY_HOME := Vector3(5.0, 0.0, 0.0)

var L: Node = null
var _tabs: TabContainer = null
var _busy := false
var _busy_since := 0
var _init_chars := {}
var _hitstun_slider: HSlider = null

# JOGO
var _state_lbl: Label
var _trig: HSlider
var _hold: HSlider
var _t_who: OptionButton
var _t_react: Button
var _dummy_prev := Vector3.ZERO
var _t_yaw: HSlider
var _t_height: HSlider
var _t_dist: HSlider
var _t_dmg: HSlider

# MEDIR
var _ruler: Node3D = null
var _ruler_check: Button
var _live_check: Button
var _live_lbl: Label
var _live_acc := 0.0
var _gpause: Button
var _orig_chars := {}
var _orig_pos := {}

# VALORES
var _val_sliders := {}
var _val_pickers := {}

# LAB
var _arena_pick: OptionButton
var _player_checks: Array = []
var _sync_acc := 0.0
var _rec := false
var _rec_n := 0
var _rec_t0 := 0.0
var _rec_next := 0.0
var _rec_dir := ""
var _rec_btn: Button = null


func _init(lab: Node) -> void:
	L = lab


# ---------------------------------------------------------------- comuns

func _say(t: String) -> void:
	L._set_status(t)


func _s() -> Node:
	return L._subject


func _d() -> Node:
	return L._dummy


func _wait(t: float) -> void:
	await L.get_tree().create_timer(t, true, false, true).timeout


func _begin() -> bool:
	# watchdog: um teste que travou (lab fechado no meio, erro) nao bloqueia os botoes para sempre
	if _busy and Time.get_ticks_msec() - _busy_since > 12000:
		_busy = false
	if _busy:
		_say("Teste anterior ainda rodando. Aguarde.")
		return false
	_busy = true
	_busy_since = Time.get_ticks_msec()
	return true


func _alive() -> bool:
	return L != null and is_instance_valid(L) and L.is_inside_tree()


func _ffmpeg() -> String:
	var out: Array = []
	if OS.execute("where", ["ffmpeg"], out, true) == 0 and out.size() > 0:
		var first := String(out[0]).split("\n")[0].strip_edges()
		if first != "":
			return first
	for c in [OS.get_environment("FFMPEG"), OS.get_environment("USERPROFILE") + "/go/bin/ffmpeg.exe"]:
		if c != "" and FileAccess.file_exists(c):
			return c
	return ""


func _need_human() -> bool:
	var s := _s()
	if s == null or not is_instance_valid(s) or not bool(s.get("is_human")):
		_say("O sujeito nao e o humano: escolha Jogador 1 na aba PERS. (so o humano recebe comandos de acao).")
		return false
	return true


func _freeze_back(p: Node) -> void:
	if p != null and is_instance_valid(p) and not L._freeze_check.button_pressed:
		p.set_physics_process(false)


func _god(off: bool) -> bool:
	var prev: bool = L._god_check.button_pressed
	if off:
		L._god_check.set_pressed_no_signal(false)
	return prev


func _god_restore(prev: bool) -> void:
	L._god_check.set_pressed_no_signal(prev)


func _revive(p: Node, pos: Vector3, face: Vector3) -> void:
	if p == null or not is_instance_valid(p):
		return
	if not bool(p.alive) or p.is_knocked():
		p.call("reset_for_match", pos)
	p.hp = 100.0
	L._place(p, pos, face)


func _drop_holders() -> void:
	var arr: Array = L.game.get("players")
	for q in arr:
		if is_instance_valid(q) and q.held_ball != null:
			q.has_ball = false
			q.held_ball = null
			var hm = q.get("_held_mesh")
			if hm != null:
				hm.visible = false


## Entrega a bola ao jogador do mesmo jeito que o jogo (receive_pass), setando has_ball/held_ball.
func give_ball(p: Node) -> bool:
	var b = L._ball
	if b == null or not is_instance_valid(b) or p == null or not is_instance_valid(p):
		return false
	if bool(p.has_ball) and p.held_ball == b:
		return true
	_drop_holders()
	b.freeze = false
	var ok: bool = bool(p.call("receive_pass", b))
	if not ok and bool(b.call("pick_up", p)):
		p.has_ball = true
		p.held_ball = b
		var hm = p.get("_held_mesh")
		if hm != null:
			hm.visible = true
		ok = true
	return ok


func _drop_ball_to_spawn() -> void:
	_drop_holders()
	if L._ball != null:
		L._ball.call("reset_to_spawn")


## Lanca a bola contra `target`. yaw 0 = de frente (lado de onde vem o adversario).
func fire_at(target: Node, speed: float, yaw_deg: float, height: float, dist: float, dmg: float) -> void:
	var b = L._ball
	if b == null or not is_instance_valid(b):
		return
	_drop_holders()
	b.freeze = false
	var attacker: Node = _d() if target == _s() else _s()
	var vis = target.get("visual")
	var facing := Vector3(sin(vis.rotation.y), 0.0, cos(vis.rotation.y)) if vis != null else Vector3(1, 0, 0)
	var dir := facing.rotated(Vector3.UP, deg_to_rad(yaw_deg)).normalized()
	var origin: Vector3 = target.global_position + dir * dist + Vector3(0.0, height, 0.0)
	# a origem precisa ficar dentro da quadra (parede bloquearia a bola)
	origin.x = clampf(origin.x, -float(L.game.COURT_HX) + 0.8, float(L.game.COURT_HX) - 0.8)
	origin.z = clampf(origin.z, -float(L.game.COURT_HZ) + 0.8, float(L.game.COURT_HZ) - 0.8)
	var aim: Vector3 = target.global_position + Vector3(0.0, 1.0, 0.0)
	# compensa a queda (gravidade da bola) para a bola chegar ao peito, nao ao chao
	var g: float = float(ProjectSettings.get_setting("physics/3d/default_gravity", 9.8)) * float(b.gravity_scale)
	var flat := Vector2(aim.x - origin.x, aim.z - origin.z).length()
	var tt := flat / maxf(speed * 0.9, 1.0)
	aim.y += 0.5 * g * tt * tt
	var vel: Vector3 = (aim - origin).normalized() * speed
	b.call("launch", origin, vel, attacker, int(attacker.get("team")), _t_dmg.value)


func _ball_dist(s: Node) -> float:
	var b = L._ball
	if b == null or not is_instance_valid(b):
		return 999.0
	return b.global_position.distance_to(s.global_position + Vector3(0, 1.0, 0))


## Espera a bola chegar a `d` metros do sujeito (ou 4 s).
func _wait_ball_within(s: Node, d: float) -> bool:
	var t0 := Time.get_ticks_msec()
	while Time.get_ticks_msec() - t0 < 4000:
		if _ball_dist(s) <= d:
			return true
		await L.get_tree().physics_frame
	return false


func _mouse(pressed: bool) -> void:
	var ev := InputEventMouseButton.new()
	ev.button_index = MOUSE_BUTTON_LEFT
	ev.pressed = pressed
	ev.position = Vector2(3, 3)
	ev.global_position = ev.position
	ev.button_mask = MOUSE_BUTTON_MASK_LEFT if pressed else 0
	Input.parse_input_event(ev)


func _prep_subject() -> void:
	var s := _s()
	s.dodge.cancel_all(true)
	_revive(s, SUBJECT_HOME, Vector3(1, 0, 0))
	s.velocity = Vector3.ZERO
	s.set_physics_process(true)
	s.catch_cd = 0.0
	s.parry_cd = 0.0
	s.throw_cd = 0.0


func _end_test(s: Node) -> void:
	_drop_ball_to_spawn()
	L.game.set("_lock_aim", false)
	_freeze_back(s)
	_busy = false


# ---------------------------------------------------------------- aba JOGO

func tab_jogo() -> Control:
	var t: Array = L._scroll_tab("JOGO")
	var v: VBoxContainer = t[1]
	L._section(v, "Estado do sujeito (ao vivo)")
	_state_lbl = Label.new()
	_state_lbl.add_theme_font_size_override("font_size", 12)
	_state_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_state_lbl.custom_minimum_size = Vector2(0, 52)
	v.add_child(_state_lbl)

	L._section(v, "Acoes reais do humano (Jogador 1)")
	L._lbl(v, "Velocidade da bola = slider da aba BOLA. Esta distancia e o momento em que o comando e pedido.")
	_trig = L._slider(v, "Pedir o comando com a bola a (m)", 1.5, 14.0, 5.0, 0.1)
	_hold = L._slider(v, "Segurar a carga do arremesso (s; o jogo solta sozinho em ~0.95)", 0.0, 1.2, 0.6, 0.05)
	var r = L._row(v)
	L._btn_play(r, "Capturar (catch)", act_catch)
	L._btn_play(r, "Tapa (parry)", act_parry)
	L._btn_play(r, "Finta", act_feint)
	L._btn_play(r, "Passe", act_pass)
	L._btn_play(r, "Arremesso carregado", act_throw)
	L._btn_play(r, "Especial", act_special)
	L._btn_play(r, "Pulo (sky jump)", func() -> void: act_sky(false))
	L._btn_play(r, "Smash (sky strike)", func() -> void: act_sky(true))

	L._section(v, "Esquiva com bola vindo")
	var r2 = L._row(v)
	L._btn_play(r2, "Esquivar da bola", func() -> void: act_dodge_vs_ball(true))
	L._btn_play(r2, "Controle (sem esquivar)", func() -> void: act_dodge_vs_ball(false))

	L._section(v, "Acerto real (bola em quem voce escolher)")
	_t_who = OptionButton.new()
	_t_who.add_item("Alvo: sujeito")
	_t_who.add_item("Alvo: oponente")
	v.add_child(_t_who)
	_t_react = L._check(v, "Oponente reage (IA ligada: pode esquivar/capturar)", false)
	_t_yaw = L._slider(v, "Direcao (graus, 0 = de frente)", 0.0, 359.0, 0.0, 1.0)
	_t_height = L._slider(v, "Altura de origem (m)", 0.2, 5.0, 1.2, 0.1)
	_t_dist = L._slider(v, "Distancia de origem (m)", 4.0, 26.0, 14.0, 0.5)
	_t_dmg = L._slider(v, "Dano", 1.0, 60.0, 10.0, 1.0)
	var r3 = L._row(v)
	L._btn_play(r3, "Acertar agora", act_hit)

	L._section(v, "Utilidades")
	var r4 = L._row(v)
	L._btn(r4, "Dar bola ao sujeito", func() -> void:
		_say("Bola entregue ao sujeito (has_ball)." if give_ball(_s()) else "Nao foi possivel entregar a bola.")
	)
	L._btn(r4, "Dar bola ao oponente", func() -> void:
		_say("Bola entregue ao oponente." if give_ball(_d()) else "Nao foi possivel entregar a bola.")
	)
	L._btn(r4, "Soltar bola", func() -> void:
		_drop_ball_to_spawn()
		_say("Bola solta e devolvida ao ponto inicial.")
	)
	L._btn(r4, "Reviver os dois", func() -> void:
		_revive(_s(), SUBJECT_HOME, Vector3(1, 0, 0))
		_revive(_d(), DUMMY_HOME, Vector3(-1, 0, 0))
		_say("Sujeito e oponente revividos e recentrados.")
	)
	return t[0]


func act_catch() -> void:
	if not _need_human() or not _begin():
		return
	var s := _s()
	_drop_holders()
	_prep_subject()
	fire_at(s, L._ball_speed.value, 0.0, 1.3, _t_dist.value, _t_dmg.value)
	var reached: bool = await _wait_ball_within(s, _trig.value)
	var d_at := _ball_dist(s)
	s.request_catch()
	await _wait(1.3)
	_say("Catch pedido com a bola a %.1f m (%s): %s | cooldown de catch %.2fs | especial %d/4" % [
		d_at, "chegou" if reached else "bola nao chegou", "CAPTUROU" if s.has_ball else "NAO capturou", s.catch_cd, s.special_points])
	_end_test(s)


func act_parry() -> void:
	if not _need_human() or not _begin():
		return
	var s := _s()
	_drop_holders()
	_prep_subject()
	s.special_points = s.SPECIAL_MAX
	var before: int = s.special_points
	fire_at(s, L._ball_speed.value, 0.0, 1.3, _t_dist.value, _t_dmg.value)
	var reached: bool = await _wait_ball_within(s, _trig.value)
	var d_at := _ball_dist(s)
	var ok: bool = s.request_parry()
	await _wait(1.3)
	var b = L._ball
	var team_now := int(b.get("team")) if b != null else -1
	_say("Parry pedido com a bola a %.1f m (%s): %s | bola agora do time %d (sujeito = %d) | especial %d -> %d | HP %d" % [
		d_at, "chegou" if reached else "nao chegou", "ACEITO" if ok else "RECUSADO", team_now, int(s.team), before, s.special_points, int(s.hp)])
	_end_test(s)


func act_feint() -> void:
	if not _need_human() or not _begin():
		return
	var s := _s()
	_prep_subject()
	give_ball(s)
	L.game.set("_lock_aim", true)
	L.game.aim_point = Vector3(_d().global_position.x, 0.0, _d().global_position.z)
	s.aim_target = L.game.aim_point
	s.request_throw()
	var phase_before := int(s.get("_throw_phase"))
	await _wait(0.1)
	var ok: bool = s.request_feint()
	await _wait(0.6)
	_say("Finta: arremesso iniciado (fase %d), finta %s | fase agora %d | ainda com a bola: %s" % [
		phase_before, "ACEITA" if ok else "RECUSADA", int(s.get("_throw_phase")), str(s.has_ball)])
	_end_test(s)


func act_pass() -> void:
	if not _need_human() or not _begin():
		return
	var s := _s()
	var mates: Array = L.game.inner_team[int(s.team)]
	var mate: Node = null
	for m in mates:
		if m != s and is_instance_valid(m):
			mate = m
			break
	if mate == null:
		_say("Sem companheiro para receber o passe.")
		_busy = false
		return
	var mate_prev: Vector3 = mate.global_position
	_prep_subject()
	L._place(mate, Vector3(-7.5, 0.0, 4.5), Vector3(1, 0, 0))
	give_ball(s)
	L.game.set("_lock_aim", true)
	L.game.aim_point = mate.global_position
	s.aim_target = mate.global_position
	s.request_pass()
	await _wait(2.0)
	_say("Passe: companheiro %s a bola | sujeito %s" % ["RECEBEU" if mate.has_ball else "NAO recebeu", "ainda com ela" if s.has_ball else "sem a bola"])
	L._place(mate, mate_prev, Vector3(1, 0, 0))
	_drop_holders()
	_end_test(s)


func act_throw() -> void:
	if not _need_human() or not _begin():
		return
	var s := _s()
	_prep_subject()
	give_ball(s)
	L.game.set("_lock_aim", true)
	L.game.aim_point = Vector3(_d().global_position.x, 0.0, _d().global_position.z)
	s.aim_target = L.game.aim_point
	_mouse(true) # botao esquerdo de verdade: o jogo inicia o arremesso e acumula carga
	var charge := 0.0
	var th := Time.get_ticks_msec()
	while float(Time.get_ticks_msec() - th) / 1000.0 < 0.25 + _hold.value:
		await L.get_tree().physics_frame
		charge = maxf(charge, float(s.get_throw_charge()))
	_mouse(false)
	var b = L._ball
	var vmax := 0.0
	var t0 := Time.get_ticks_msec()
	while Time.get_ticks_msec() - t0 < 900:
		await L.get_tree().physics_frame
		if b != null and is_instance_valid(b):
			vmax = maxf(vmax, b.linear_velocity.length())
	_say("Arremesso: segurou %.2fs, carga maxima %.2f -> bola a %.1f m/s (pico)" % [_hold.value, charge, vmax])
	await _wait(0.6)
	_end_test(s)


func act_special() -> void:
	if not _need_human() or not _begin():
		return
	var s := _s()
	_prep_subject()
	s.special_points = s.SPECIAL_MAX
	give_ball(s)
	L.game.set("_lock_aim", true)
	L.game.aim_point = Vector3(_d().global_position.x, 0.0, _d().global_position.z)
	s.aim_target = L.game.aim_point
	s.request_special()
	var t0 := Time.get_ticks_msec()
	while Time.get_ticks_msec() - t0 < 8000 and s.has_ball:
		await L.get_tree().physics_frame
	var took := float(Time.get_ticks_msec() - t0) / 1000.0
	await _wait(1.0)
	_say("Especial: especial %d/4 | sujeito %s a bola apos %.1f s" % [s.special_points, "ainda com" if s.has_ball else "sem", took])
	_end_test(s)


func act_sky(strike: bool) -> void:
	if not _need_human() or not _begin():
		return
	var s := _s()
	_drop_holders()
	_prep_subject()
	s.special_points = s.SPECIAL_MAX
	L.game.set("_lock_aim", true)
	fire_at(s, L._ball_speed.value, 0.0, 1.3, _t_dist.value, _t_dmg.value)
	await _wait_ball_within(s, _trig.value)
	var parry: bool = s.request_parry()
	var sky = s.sky_counter
	# a bola precisa tocar na mao (estado LIFT) e passar da janela minima de pulo
	var tl := Time.get_ticks_msec()
	while Time.get_ticks_msec() - tl < 2500 and not (int(sky.get("state")) == 2 and float(sky.get("lift_elapsed")) >= 0.27):
		await L.get_tree().physics_frame
	var jump: bool = s.request_sky_jump()
	var smash := false
	if strike and jump:
		var t0 := Time.get_ticks_msec()
		while Time.get_ticks_msec() - t0 < 1800 and not bool(sky.call("is_air_lock")):
			await L.get_tree().physics_frame
		sky.call("set_aim_point", Vector3(_d().global_position.x, 1.05, _d().global_position.z))
		await _wait(0.4)
		smash = s.request_sky_strike()
	await _wait(1.6)
	_say("Sky Counter: tapa %s | pulo %s%s | ultimo erro: %s" % [
		"ACEITO" if parry else "RECUSADO", "ACEITO" if jump else "RECUSADO",
		(" | smash " + ("ACEITO" if smash else "RECUSADO")) if strike else "", str(sky.get("last_error"))])
	_end_test(s)


func act_dodge_vs_ball(do_dodge: bool) -> void:
	if not _need_human() or not _begin():
		return
	var s := _s()
	var god := _god(true)
	_drop_holders()
	_prep_subject()
	var hp0: float = s.hp
	fire_at(s, L._ball_speed.value, 0.0, 1.3, _t_dist.value, _t_dmg.value)
	var reached: bool = await _wait_ball_within(s, _trig.value)
	var d_at := _ball_dist(s)
	var ok := false
	var p0: Vector3 = s.global_position
	if do_dodge:
		var vb: Vector3 = L._ball.linear_velocity
		var side := Vector3(-vb.z, 0.0, vb.x)
		if side.length_squared() < 0.01:
			side = Vector3(0, 0, 1)
		ok = s.request_dodge(side.normalized())
	await _wait(1.6)
	var snap: Dictionary = s.stats_runtime.dodge.snapshot() if s.stats_runtime != null and s.stats_runtime.is_valid() else {}
	var lost := hp0 - float(s.hp)
	_say("%s | bola %.0f m/s, comando a %.1f m (%s) | %s | deslocou %.2f m | esquiva: %s" % [
		"Esquiva pedida: " + ("ACEITA" if ok else "RECUSADA") if do_dodge else "Controle (sem esquivar)",
		L._ball_speed.value, d_at, "chegou" if reached else "nao chegou",
		"ACERTOU (-%d HP)" % int(lost) if lost > 0.5 else "NAO acertou",
		s.global_position.distance_to(p0), str(["PRONTA", "ATIVA", "RECUPERANDO"][int(snap.get("state", 0))])])
	_god_restore(god)
	_revive(s, SUBJECT_HOME, Vector3(1, 0, 0))
	_end_test(s)


func act_hit() -> void:
	if not _begin():
		return
	var tgt: Node = _s() if _t_who.selected == 0 else _d()
	var home: Vector3 = SUBJECT_HOME if tgt == _s() else DUMMY_HOME
	var face: Vector3 = Vector3(1, 0, 0) if tgt == _s() else Vector3(-1, 0, 0)
	var god := _god(true)
	_revive(tgt, home, face)
	tgt.set_physics_process(tgt == _s() or _t_react.button_pressed)
	var hp0: float = tgt.hp
	var dist: float = _t_dist.value
	var speed: float = L._ball_speed.value
	fire_at(tgt, speed, _t_yaw.value, _t_height.value, dist, _t_dmg.value)
	await _wait(dist / maxf(speed, 1.0) + 0.9)
	var lost := hp0 - float(tgt.hp)
	_say("Acerto em %s: bola %.0f m/s vinda de %d graus, %.1f m, altura %.1f -> %s" % [
		"sujeito" if tgt == _s() else "oponente", speed, int(_t_yaw.value), dist, _t_height.value,
		"ACERTOU (-%d HP, dano pedido %d)" % [int(lost), int(_t_dmg.value)] if lost > 0.5 else "NAO acertou"])
	await _wait(0.8)
	_god_restore(god)
	_revive(tgt, home, face)
	_freeze_back(tgt)
	_drop_ball_to_spawn()
	_busy = false


# ---------------------------------------------------------------- aba MEDIR

func tab_medir() -> Control:
	var t: Array = L._scroll_tab("MEDIR")
	var v: VBoxContainer = t[1]
	L._section(v, "Regua e altura")
	_ruler_check = L._check(v, "Regua de 1 m ao lado do sujeito", false)
	_ruler_check.toggled.connect(func(on: bool) -> void:
		if on and _ruler == null:
			_ruler = _build_ruler()
			L.game.add_child(_ruler)
		if _ruler != null:
			_ruler.visible = on
	)
	_live_check = L._check(v, "Altura do sujeito ao vivo (1 s)", false)
	_live_lbl = Label.new()
	_live_lbl.add_theme_font_size_override("font_size", 12)
	_live_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_live_lbl.custom_minimum_size = Vector2(0, 44)
	v.add_child(_live_lbl)
	var r = L._row(v)
	L._btn(r, "Medir sujeito", func() -> void: _say(_measure_text(_s(), "Sujeito")))
	L._btn(r, "Medir oponente", func() -> void: _say(_measure_text(_d(), "Oponente")))

	L._section(v, "Comparar os 3 personagens")
	L._lbl(v, "Troca Jogador 1/2/3 para mummy, badboon e ronin, lado a lado, e mede cada um.")
	var r2 = L._row(v)
	L._btn(r2, "Alinhar lado a lado", align_side_by_side)
	L._btn(r2, "Desfazer alinhamento", undo_align)

	L._section(v, "Escala do modelo")
	L._lbl(v, "Ajuste o slider de escala na aba PERS. e grave aqui o valor atual no .tres do personagem.")
	var r3 = L._row(v)
	L._btn(r3, "Salvar escala atual", save_scale)

	L._section(v, "Oponente (alvo dos testes)")
	var r4 = L._row(v)
	for c in CHARS:
		L._btn(r4, String(c).to_upper(), set_dummy_character.bind(c))

	L._section(v, "Tempo")
	_gpause = L._check(v, "Pausar o jogo inteiro", false)
	_gpause.toggled.connect(func(on: bool) -> void:
		Engine.time_scale = 0.0 if on else float(L._time_slider.value)
	)
	var r5 = L._row(v, 3)
	L._btn(r5, "Passo 1", func() -> void: step_frames(1))
	L._btn(r5, "Passo 5", func() -> void: step_frames(5))
	L._btn(r5, "Passo 15", func() -> void: step_frames(15))
	return t[0]


func _build_ruler() -> Node3D:
	var root := Node3D.new()
	root.name = "LabRuler"
	var ma := StandardMaterial3D.new()
	ma.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	ma.albedo_color = Color(1, 1, 1)
	var mb := StandardMaterial3D.new()
	mb.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mb.albedo_color = Color(0.95, 0.76, 0.2)
	for i in range(8):
		var mi := MeshInstance3D.new()
		var bm := BoxMesh.new()
		bm.size = Vector3(0.06, 0.25, 0.06)
		mi.mesh = bm
		mi.position = Vector3(0.0, 0.125 + 0.25 * i, 0.0)
		mi.material_override = ma if i % 2 == 0 else mb
		root.add_child(mi)
	for m in range(1, 3):
		var bar := MeshInstance3D.new()
		var bm2 := BoxMesh.new()
		bm2.size = Vector3(0.5, 0.025, 0.025)
		bar.mesh = bm2
		bar.position = Vector3(0.0, float(m), 0.0)
		bar.material_override = mb
		root.add_child(bar)
		var lb := Label3D.new()
		lb.text = "%d m" % m
		lb.billboard = BaseMaterial3D.BILLBOARD_ENABLED
		lb.no_depth_test = true
		lb.pixel_size = 0.004
		lb.font_size = 48
		lb.outline_size = 12
		lb.position = Vector3(0.0, float(m) + 0.12, 0.0)
		root.add_child(lb)
	return root


func _meshes_under(n: Node, out: Array) -> void:
	if n is MeshInstance3D and (n as MeshInstance3D).visible and (n as MeshInstance3D).mesh != null:
		out.append(n)
	for c in n.get_children():
		_meshes_under(c, out)


func _skeletons_under(n: Node, out: Array) -> void:
	if n is Skeleton3D:
		out.append(n)
	for c in n.get_children():
		_skeletons_under(c, out)


var _vcache := {}


func _surface_data(mi: MeshInstance3D) -> Array:
	var key := mi.mesh.get_rid()
	if _vcache.has(key):
		return _vcache[key]
	var out: Array = []
	for si in range(mi.mesh.get_surface_count()):
		var arr: Array = mi.mesh.surface_get_arrays(si)
		if arr.size() > Mesh.ARRAY_VERTEX and arr[Mesh.ARRAY_VERTEX] != null:
			out.append([arr[Mesh.ARRAY_VERTEX], arr[Mesh.ARRAY_BONES], arr[Mesh.ARRAY_WEIGHTS]])
	_vcache[key] = out
	return out


## Altura REAL na pose atual: aplica o skinning aos vertices (e amostra os ossos).
## `stride` > 1 pula vertices (medicao ao vivo mais leve).
func measure(p: Node, stride: int = 1) -> Dictionary:
	var res := {"ok": false}
	if p == null or not is_instance_valid(p):
		return res
	var root: Node = p.get("_mummy_model")
	if root == null:
		root = p.get("visual")
	if root == null:
		return res
	var meshes: Array = []
	_meshes_under(root, meshes)
	var ymin := INF
	var ymax := -INF
	var xmin := INF
	var xmax := -INF
	var zmin := INF
	var zmax := -INF
	var nverts := 0
	for mi in meshes:
		var sk: Skeleton3D = null
		if not mi.skeleton.is_empty():
			sk = mi.get_node_or_null(mi.skeleton) as Skeleton3D
		var skin: Skin = mi.skin
		if sk != null and skin == null:
			skin = sk.create_skin_from_rest_transforms()
		var mats: Array = []
		if sk != null and skin != null:
			for bi in range(skin.get_bind_count()):
				var bone := skin.get_bind_bone(bi)
				if bone < 0:
					bone = sk.find_bone(skin.get_bind_name(bi))
				if bone < 0:
					mats.append(Transform3D.IDENTITY)
				else:
					mats.append(sk.global_transform * sk.get_bone_global_pose(bone) * skin.get_bind_pose(bi))
		for sd in _surface_data(mi):
			var verts: PackedVector3Array = sd[0]
			var bones = sd[1]
			var weights = sd[2]
			var stride_w := 4
			if weights != null and verts.size() > 0:
				stride_w = maxi(1, weights.size() / verts.size())
			var i := 0
			while i < verts.size():
				var w: Vector3
				if mats.is_empty() or bones == null or weights == null:
					w = mi.global_transform * verts[i]
				else:
					var acc := Vector3.ZERO
					var wsum := 0.0
					for k in range(stride_w):
						var wt: float = weights[i * stride_w + k]
						if wt <= 0.0:
							continue
						var bi: int = bones[i * stride_w + k]
						if bi < mats.size():
							acc += (mats[bi] as Transform3D) * verts[i] * wt
							wsum += wt
					w = acc / wsum if wsum > 0.0 else mi.global_transform * verts[i]
				ymin = minf(ymin, w.y)
				ymax = maxf(ymax, w.y)
				xmin = minf(xmin, w.x)
				xmax = maxf(xmax, w.x)
				zmin = minf(zmin, w.z)
				zmax = maxf(zmax, w.z)
				nverts += 1
				i += stride
	if nverts == 0:
		return res
	res["ok"] = true
	res["h"] = ymax - ymin
	res["base"] = ymin - p.global_position.y
	res["w"] = maxf(xmax - xmin, zmax - zmin)
	res["verts"] = nverts
	return res


func _measure_text(p: Node, label: String, stride: int = 1) -> String:
	var m := measure(p, stride)
	if not bool(m["ok"]):
		return "%s: sem malha para medir." % label
	var cid := String(p.get("_character_id"))
	return "%s (%s): altura %.2f m, largura %.2f m, pe a %.2f m do chao (%d vertices, pose atual)" % [label, cid, m["h"], m["w"], m["base"], m["verts"]]


func align_side_by_side() -> void:
	var arr: Array = L.game.inner_team[0]
	if arr.size() < 3:
		_say("Time 0 tem menos de 3 jogadores.")
		return
	if _orig_chars.is_empty():
		for p in arr:
			_orig_chars[p] = String(p.get("_character_id"))
			_orig_pos[p] = p.global_position
	_dummy_prev = _d().global_position
	L._place(_d(), Vector3(40.0, 0.0, -12.0), Vector3(-1, 0, 0))
	var ids := ["mummy", "badboon", "ronin"]
	var zs := [-3.2, 0.0, 3.2]
	var lines: Array = []
	for i in range(3):
		var p: Node = arr[i]
		p.call("set_character_visual", ids[i])
		p.set("_mummy_audit", false)
		L._place(p, Vector3(-4.0, 0.0, zs[i]), Vector3(1, 0, 0))
		p.set_physics_process(false)
	L._cam_target = Vector3(-4.0, 1.0, 0.0)
	L._orbit_yaw = 1.5708
	L._orbit_pitch = 0.12
	L._orbit_dist = 13.0
	await L.get_tree().process_frame
	await L.get_tree().process_frame
	for i in range(3):
		var m := measure(arr[i])
		if bool(m["ok"]):
			lines.append("%s %.2f m" % [ids[i], m["h"]])
	L._refresh_clips()
	_say("Lado a lado (mummy | badboon | ronin) - altura da malha: " + ", ".join(lines))


func undo_align() -> void:
	if _orig_chars.is_empty():
		_say("Nada para desfazer.")
		return
	for p in _orig_chars:
		if is_instance_valid(p):
			p.call("set_character_visual", _orig_chars[p])
			p.global_position = _orig_pos[p]
	_orig_chars.clear()
	_orig_pos.clear()
	L._place(_s(), SUBJECT_HOME, Vector3(1, 0, 0))
	L._place(_d(), _dummy_prev if _dummy_prev != Vector3.ZERO else DUMMY_HOME, Vector3(-1, 0, 0))
	L._cam_target = Vector3(0.5, 1.0, 0.0)
	L._orbit_yaw = 0.6
	L._orbit_pitch = 0.35
	L._orbit_dist = 9.0
	L._refresh_clips()
	_say("Alinhamento desfeito.")


func save_scale() -> void:
	var s := _s()
	var id := String(s.get("_character_id"))
	var path := "res://data/characters/%s.tres" % id
	if not FileAccess.file_exists(path):
		_say("Sem arquivo %s: este personagem nao tem .tres de definicao (escala embutida)." % path)
		return
	var val: float = snappedf(L._scale_slider.value, 0.01)
	var f := FileAccess.open(path, FileAccess.READ)
	var txt := f.get_as_text()
	f.close()
	var re := RegEx.create_from_string("(?m)^model_scale = [-0-9.eE+]+")
	var out := txt
	if re.search(txt) != null:
		out = re.sub(txt, "model_scale = %s" % str(val), false)
	else:
		var idx := txt.find("[resource]")
		var nl := txt.find("\n", txt.find("script = ", idx))
		out = txt.substr(0, nl + 1) + "model_scale = %s\n" % str(val) + txt.substr(nl + 1)
	var w := FileAccess.open(path, FileAccess.WRITE)
	w.store_string(out)
	w.close()
	_say("Salvo: model_scale = %s em %s" % [str(val), path])


func set_dummy_character(id: String) -> void:
	var d := _d()
	d.call("set_character_visual", id)
	d.set("_mummy_audit", false)
	L._place(d, d.global_position, Vector3(-1, 0, 0))
	_say("Oponente agora e %s." % id)


func step_frames(n: int) -> void:
	if not _gpause.button_pressed:
		_gpause.set_pressed_no_signal(true)
	for i in range(n):
		Engine.time_scale = 1.0
		await L.get_tree().physics_frame
		Engine.time_scale = 0.0
		await L.get_tree().process_frame
	Engine.time_scale = 0.0
	_say("Avancou %d passo(s) de fisica (1/60 s cada)." % n)


# ---------------------------------------------------------------- aba VALORES

func tab_valores() -> Control:
	var t: Array = L._scroll_tab("VALORES")
	var v: VBoxContainer = t[1]
	L._lbl(v, "Estes numeros e cores iniciais sao palpite do assistente. Quem decide e o criador: ajuste ao vivo e use 'Copiar valores' para me dizer os escolhidos.")
	L._section(v, "Numeros")
	for key in FXC.NUM_DEFS:
		var d: Array = FXC.NUM_DEFS[key]
		var sl: HSlider = L._slider(v, String(d[4]), float(d[1]), float(d[2]), FXC.n(key), float(d[3]))
		sl.value_changed.connect(func(x: float) -> void:
			FXC.set_n(key, x)
			if key == "gravity_scale":
				for b in L.game.get("balls"):
					if is_instance_valid(b):
						b.gravity_scale = x
			L._auto_request("ball")
		)
		_val_sliders[key] = sl
	L._section(v, "Hitstun (regra do jogo)")
	_hitstun_slider = L._slider(v, "Duracao do hitstun (s). Decisao do criador: 0.5", 0.0, 2.0, 0.5, 0.05)
	_hitstun_slider.value_changed.connect(func(x: float) -> void:
		for p in L.game.get("players"):
			if is_instance_valid(p):
				p.hitstun_time = x
	)
	L._section(v, "Cores")
	for key in FXC.COLOR_DEFS:
		var cd: Array = FXC.COLOR_DEFS[key]
		var row := HBoxContainer.new()
		v.add_child(row)
		var lb := Label.new()
		lb.text = String(cd[1])
		lb.add_theme_font_size_override("font_size", 13)
		lb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		lb.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		row.add_child(lb)
		var cp := ColorPickerButton.new()
		cp.color = FXC.c(key)
		cp.custom_minimum_size = Vector2(90, 28)
		cp.edit_alpha = false
		cp.focus_mode = Control.FOCUS_NONE
		cp.color_changed.connect(func(c: Color) -> void:
			FXC.set_c(key, c)
			L._auto_request("ball")
		)
		row.add_child(cp)
		_val_pickers[key] = cp
	L._section(v, "Acoes")
	var r = L._row(v)
	L._btn(r, "Restaurar valores", restore_values)
	L._btn(r, "Copiar valores", copy_values)
	return t[0]


func refresh_values_ui() -> void:
	for key in _val_sliders:
		_val_sliders[key].set_value_no_signal(FXC.n(key))
	for key in _val_pickers:
		_val_pickers[key].color = FXC.c(key)
	for i in range(L._fx_checks.size()):
		L._fx_checks[i].set_pressed_no_signal(FXC.enabled(i + 1))
	for b in L.game.get("balls"):
		if is_instance_valid(b):
			b.gravity_scale = FXC.n("gravity_scale")


func restore_values() -> void:
	FXC.reset_defaults()
	if _hitstun_slider != null:
		_hitstun_slider.value = 0.5
	refresh_values_ui()
	_say("Valores e interruptores dos FX voltaram aos padroes iniciais.")


func copy_values() -> void:
	var lines: Array = []
	for key in FXC.NUM_DEFS:
		lines.append("%s = %s" % [key, str(snappedf(FXC.n(key), 0.001))])
	for key in FXC.COLOR_DEFS:
		lines.append("%s = #%s" % [key, FXC.c(key).to_html(false)])
	for i in range(1, 16):
		lines.append("fx_%d = %s" % [i, "on" if FXC.enabled(i) else "off"])
	DisplayServer.clipboard_set("\n".join(lines))
	_say("Valores copiados para a area de transferencia (%d linhas)." % lines.size())


# ---------------------------------------------------------------- aba LAB

func tab_lab() -> Control:
	var t: Array = L._scroll_tab("LAB")
	var v: VBoxContainer = t[1]
	L._section(v, "Atalhos")
	L._lbl(v, "H esconde/mostra o painel | F8 inicia/para a gravacao | P repete a ultima acao | F7 fecha")

	L._section(v, "Captura")
	var r = L._row(v)
	L._btn(r, "Screenshot (sem painel)", screenshot)
	_rec_btn = L._btn(r, "Gravar video (F8)", toggle_record)

	L._section(v, "Arena")
	_arena_pick = OptionButton.new()
	var names: Array = ArenaThemes.names()
	for n in names:
		_arena_pick.add_item(String(n))
	_arena_pick.selected = clampi(ArenaThemes.current_index, 0, names.size() - 1)
	v.add_child(_arena_pick)
	L._btn(v, "Aplicar arena", func() -> void: set_arena(_arena_pick.selected))

	L._section(v, "Jogadores")
	var arr: Array = L.game.get("players")
	for i in range(arr.size()):
		var cb: Button = L._check(v, "J%d (time %d): IA/fisica ativa" % [i + 1, int(arr[i].team)], false)
		cb.set_pressed_no_signal(arr[i].is_physics_processing())
		var idx := i
		cb.toggled.connect(func(on: bool) -> void:
			var q = L.game.get("players")[idx]
			if is_instance_valid(q):
				q.set_physics_process(on)
		)
		_player_checks.append(cb)
	var r2 = L._row(v)
	L._btn(r2, "Trazer todos a quadra", bring_all)
	L._btn(r2, "Estacionar os outros", park_others)

	L._section(v, "Lab")
	var r3 = L._row(v)
	L._btn(r3, "Restaurar padroes do lab", restore_lab)
	return t[0]


func _cap_dir() -> String:
	var d := ProjectSettings.globalize_path("res://captures/lab")
	DirAccess.make_dir_recursive_absolute(d)
	return d


func _stamp() -> String:
	return Time.get_datetime_string_from_system().replace(":", "-").replace("T", "_")


func screenshot() -> void:
	var was: bool = L._panel.visible
	L._panel.visible = false
	await L.get_tree().process_frame
	await L.get_tree().process_frame
	var img: Image = L.get_viewport().get_texture().get_image()
	L._panel.visible = was
	if img == null:
		_say("Sem imagem (renderizador desligado/headless).")
		return
	var path := _cap_dir() + "/lab_%s.png" % _stamp()
	var err := img.save_png(path)
	_say("Screenshot salvo: %s" % path if err == OK else "Falha ao salvar screenshot (erro %d)" % err)


func toggle_record() -> void:
	if not _rec:
		_rec_dir = _cap_dir() + "/frames_%s" % _stamp()
		DirAccess.make_dir_recursive_absolute(_rec_dir)
		_rec = true
		_rec_n = 0
		_rec_t0 = float(Time.get_ticks_msec()) * 0.001
		_rec_next = 0.0
		if _rec_btn != null:
			_rec_btn.text = "PARAR gravacao (F8)"
		_say("Gravando... (F8 ou o botao para parar)")
		return
	_rec = false
	if _rec_btn != null:
		_rec_btn.text = "Gravar video (F8)"
	var dur := maxf(float(Time.get_ticks_msec()) * 0.001 - _rec_t0, 0.1)
	var fps := clampf(float(_rec_n) / dur, 5.0, 60.0)
	var out := _rec_dir.get_base_dir() + "/lab_%s.mp4" % _stamp()
	_say("Codificando %d quadros (%.1f fps)..." % [_rec_n, fps])
	await L.get_tree().process_frame
	var log: Array = []
	var ff := _ffmpeg()
	if ff == "":
		_say("ffmpeg nao encontrado (PATH ou variavel FFMPEG). Quadros mantidos em %s" % _rec_dir)
		return
	var code := OS.execute(ff, ["-y", "-loglevel", "error", "-framerate", "%.2f" % fps, "-i", _rec_dir + "/f%05d.jpg",
		"-c:v", "libx264", "-pix_fmt", "yuv420p", "-crf", "20", out], log, true)
	if code == 0 and FileAccess.file_exists(out):
		var da := DirAccess.open(_rec_dir)
		if da != null:
			for f in da.get_files():
				da.remove(f)
			DirAccess.remove_absolute(_rec_dir)
		_say("Video salvo: %s (%d quadros, %.1f s)" % [out, _rec_n, dur])
	else:
		_say("ffmpeg falhou (codigo %d). Quadros mantidos em %s" % [code, _rec_dir])


func set_arena(i: int) -> void:
	var g: Node = L.game
	var prev := int(g.get("match_state"))
	g.set("match_state", 0) # MENU: unico estado em que set_arena e aceito
	g.call("set_arena", i)
	g.set("match_state", prev)
	_say("Arena: %s" % String(ArenaThemes.names()[clampi(i, 0, ArenaThemes.names().size() - 1)]))


func bring_all() -> void:
	var s := _s()
	var d := _d()
	var spots_a := [Vector3(-7.0, 0, -3.5), Vector3(-7.0, 0, 3.5), Vector3(-10.0, 0, 0)]
	var spots_b := [Vector3(8.0, 0, -3.5), Vector3(8.0, 0, 3.5), Vector3(11.0, 0, 0)]
	var ia := 0
	var ib := 0
	var inner: Array = L.game.inner_team[0] + L.game.inner_team[1]
	for p in inner:
		if not is_instance_valid(p) or p == s or p == d:
			continue
		if int(p.team) == int(s.team):
			L._place(p, spots_a[ia % 3], Vector3(1, 0, 0))
			ia += 1
		else:
			L._place(p, spots_b[ib % 3], Vector3(-1, 0, 0))
			ib += 1
	_say("Todos os jogadores na quadra (parados; ligue IA/fisica na aba DEBUG ou abaixo).")


func park_others() -> void:
	var k := 0
	for p in L.game.get("players"):
		if is_instance_valid(p) and p != _s() and p != _d():
			p.global_position = Vector3(60.0 + k * 3.0, 0.0, 60.0)
			k += 1
	_say("Os outros jogadores foram estacionados fora da quadra.")


func restore_lab() -> void:
	for p in _init_chars:
		if is_instance_valid(p) and String(p.get("_character_id")) != _init_chars[p]:
			p.call("set_character_visual", _init_chars[p])
	L._refresh_clips()
	FXC.reset_defaults()
	refresh_values_ui()
	_gpause.set_pressed_no_signal(false)
	L._time_slider.value = 1.0
	Engine.time_scale = 1.0
	L._orbit_yaw = 0.6
	L._orbit_pitch = 0.35
	L._orbit_dist = 9.0
	L._cam_target = Vector3(0.5, 1.0, 0.0)
	L._place(_s(), SUBJECT_HOME, Vector3(1, 0, 0))
	L._place(_d(), DUMMY_HOME, Vector3(-1, 0, 0))
	_say("Lab restaurado: valores de FX, tempo x1, camera e posicoes.")


# ---------------------------------------------------------------- ciclo de vida

func attach_tabs(tabs: TabContainer) -> void:
	_tabs = tabs
	for p in L.game.get("players"):
		if is_instance_valid(p):
			_init_chars[p] = String(p.get("_character_id"))


func tick(_delta: float) -> void:
	var s := _s()
	if s == null or not is_instance_valid(s):
		return
	if _state_lbl != null:
		var snap := {}
		if s.get("stats_runtime") != null and s.stats_runtime.is_valid():
			snap = s.stats_runtime.dodge.snapshot()
		var st := ["PRONTA", "ATIVA", "RECUPERANDO"]
		_state_lbl.text = "Esquiva: %s %.2fs | catch_cd %.2f | parry_cd %.2f | throw_cd %.2f\nespecial %d/4 | bola: %s | HP %d | hitstun %s | %s" % [
			st[clampi(int(snap.get("state", 0)), 0, 2)], float(snap.get("remaining", 0.0)),
			s.catch_cd, s.parry_cd, s.throw_cd, int(s.special_points),
			"sim" if s.has_ball else "nao", int(s.hp), "ATIVO" if s.is_hitstunned() else "-", "HUMANO" if bool(s.is_human) else "IA (sem comandos)"]
	if _ruler != null and is_instance_valid(_ruler) and _ruler.visible:
		_ruler.global_position = s.global_position + Vector3(0.0, 0.0, 1.4)
	_live_acc += _delta
	if _live_acc > 1.0:
		_live_acc = 0.0
		if _live_check != null and _live_check.button_pressed and _live_lbl != null:
			_live_lbl.text = _measure_text(s, "Sujeito", 6)
	_sync_acc += _delta
	if _sync_acc > 0.5:
		_sync_acc = 0.0
		var arr: Array = L.game.get("players")
		for i in range(mini(_player_checks.size(), arr.size())):
			if is_instance_valid(arr[i]):
				_player_checks[i].set_pressed_no_signal(arr[i].is_physics_processing())
	if _rec:
		var now := float(Time.get_ticks_msec()) * 0.001
		if now >= _rec_next:
			_rec_next = now + 1.0 / 30.0
			var img: Image = L.get_viewport().get_texture().get_image()
			if img == null:
				_rec = false
				return
			img.save_jpg(_rec_dir + "/f%05d.jpg" % _rec_n, 0.9)
			_rec_n += 1


func handle_key(event: InputEventKey) -> bool:
	if event.keycode == KEY_H:
		L._panel.visible = not L._panel.visible
		return true
	if event.keycode == KEY_F8:
		toggle_record()
		return true
	return false


func save_state() -> void:
	var cf := ConfigFile.new()
	if _tabs != null:
		cf.set_value("lab", "tab", _tabs.current_tab)
	var s := _s()
	if s != null and is_instance_valid(s):
		cf.set_value("lab", "subject_char", String(s.get("_character_id")))
	var d := _d()
	if d != null and is_instance_valid(d):
		cf.set_value("lab", "dummy_char", String(d.get("_character_id")))
	cf.set_value("lab", "auto_play", L._auto_check.button_pressed)
	cf.set_value("lab", "ball_speed", L._ball_speed.value)
	cf.save(_UserPaths.resolve(STATE_PATH))


func load_state() -> void:
	var cf := ConfigFile.new()
	if cf.load(_UserPaths.resolve(STATE_PATH)) != OK:
		return
	var sc := String(cf.get_value("lab", "subject_char", ""))
	if sc != "" and CHARS.has(sc) and sc != String(_s().get("_character_id")):
		L._set_character(sc)
	var dc := String(cf.get_value("lab", "dummy_char", ""))
	if dc != "" and CHARS.has(dc) and dc != String(_d().get("_character_id")):
		set_dummy_character(dc)
	L._auto_check.set_pressed_no_signal(bool(cf.get_value("lab", "auto_play", true)))
	L._ball_speed.set_value_no_signal(float(cf.get_value("lab", "ball_speed", 18.0)))
	if _tabs != null:
		_tabs.current_tab = clampi(int(cf.get_value("lab", "tab", 0)), 0, _tabs.get_tab_count() - 1)


func shutdown() -> void:
	save_state()
	if _rec:
		_rec = false
	if _ruler != null and is_instance_valid(_ruler):
		_ruler.queue_free()
	if not _orig_chars.is_empty():
		undo_align()
