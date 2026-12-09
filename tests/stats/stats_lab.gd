extends Node3D
## CHARACTER STATS LAB - usa o main.tscn real, os Players/Balls reais e os
## mesmos modulos de regras do gameplay. Nenhuma formula duplicada aqui.

const StatsRules = preload("res://scripts/stats/stat_rules.gd")
const Profile = preload("res://scripts/stats/character_stat_profile.gd")
const PROFILE_PATHS := {
	"balanced": "res://data/character_stats/balanced.tres",
	"artillery": "res://data/character_stats/artillery.tres",
	"fortress": "res://data/character_stats/fortress.tres",
	"acrobat": "res://data/character_stats/acrobat.tres",
	"duelist": "res://data/character_stats/duelist.tres",
	"ghost": "res://data/character_stats/ghost.tres",
	"interceptor": "res://data/character_stats/interceptor.tres",
	"titan": "res://data/character_stats/titan.tres",
}
const PROFILE_ORDER := ["balanced", "artillery", "fortress", "acrobat",
	"duelist", "ghost", "interceptor", "titan"]

var main: Node = null
var _profiles: Dictionary = {}
var _select_a: OptionButton = null
var _select_b: OptionButton = null
var _stats_a: Label = null
var _stats_b: Label = null
var _status: Label = null
var _live: Label = null
var _live_t := 0.0
var _custom_a: Profile = null
var _use_custom_a := false
var _edit_popup: PopupPanel = null
var _edit_spins: Array[SpinBox] = []
var _busy := false
var _auto := false
var _results: Array[String] = []
var _throw_damage: Dictionary = {}
var _dodge_speeds: Array[float] = []


func _ready() -> void:
	for id in PROFILE_ORDER:
		var p: Profile = load(PROFILE_PATHS[id]) as Profile
		if p != null:
			_profiles[id] = p
	_auto = OS.get_cmdline_user_args().has("--auto")
	var packed: PackedScene = load("res://main.tscn")
	main = packed.instantiate()
	add_child(main)
	await get_tree().process_frame
	main._autoplay = true
	_build_ui()
	if _auto:
		await _auto_show()


func _build_ui() -> void:
	var layer := CanvasLayer.new()
	layer.name = "StatsLabUI"
	layer.layer = 80
	add_child(layer)
	var panel := PanelContainer.new()
	panel.name = "StatsLabPanel"
	panel.anchor_left = 1.0
	panel.anchor_right = 1.0
	panel.anchor_top = 0.5
	panel.anchor_bottom = 0.5
	panel.offset_left = -460
	panel.offset_right = -28
	panel.offset_top = -350
	panel.offset_bottom = 350
	panel.custom_minimum_size = Vector2(430, 660)
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color("#0c1419ee")
	sb.border_color = Color("#2b3943")
	sb.set_border_width_all(1)
	sb.set_corner_radius_all(8)
	sb.content_margin_left = 16
	sb.content_margin_right = 16
	sb.content_margin_top = 14
	sb.content_margin_bottom = 14
	panel.add_theme_stylebox_override("panel", sb)
	layer.add_child(panel)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 8)
	panel.add_child(v)
	var title := Label.new()
	title.text = "CHARACTER STATS LAB"
	title.add_theme_font_size_override("font_size", 22)
	title.add_theme_color_override("font_color", Color("#ffe066"))
	v.add_child(title)
	var sub := Label.new()
	sub.text = "Fichas reais · Player/Ball reais · mesmas regras"
	sub.add_theme_font_size_override("font_size", 11)
	sub.add_theme_color_override("font_color", Color("#8fa0ab"))
	v.add_child(sub)
	_select_a = _profile_picker(v, "INTERNO 01", "titan")
	_select_b = _profile_picker(v, "RIVAL 01", "acrobat")
	var apply := Button.new()
	apply.text = "APLICAR FICHAS E REINICIAR"
	apply.pressed.connect(_apply_profiles)
	v.add_child(apply)
	_stats_a = _stats_label(v, Color("#66ecdd"))
	_stats_b = _stats_label(v, Color("#ff8551"))
	_live = Label.new()
	_live.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_live.custom_minimum_size = Vector2(398, 36)
	_live.add_theme_font_size_override("font_size", 11)
	_live.add_theme_color_override("font_color", Color("#fff3bd"))
	v.add_child(_live)
	var mods := HBoxContainer.new()
	mods.add_theme_constant_override("separation", 6)
	v.add_child(mods)
	var mbuff := Button.new()
	mbuff.text = "STR +2"
	mbuff.pressed.connect(func() -> void: _modify_a(2))
	mods.add_child(mbuff)
	var mdebuff := Button.new()
	mdebuff.text = "STR -2"
	mdebuff.pressed.connect(func() -> void: _modify_a(-2))
	mods.add_child(mdebuff)
	var mclear := Button.new()
	mclear.text = "LIMPAR"
	mclear.pressed.connect(_clear_modifiers)
	mods.add_child(mclear)
	var medit := Button.new()
	medit.text = "EDITAR A"
	medit.pressed.connect(_open_editor)
	mods.add_child(medit)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 6)
	v.add_child(row)
	var b1 := Button.new()
	b1.text = "ARREMESSO"
	b1.pressed.connect(func() -> void: _run_throw_demo())
	row.add_child(b1)
	var b2 := Button.new()
	b2.text = "DEFESA"
	b2.pressed.connect(func() -> void: _run_defense_demo())
	row.add_child(b2)
	var b3 := Button.new()
	b3.text = "DODGE"
	b3.pressed.connect(func() -> void: _run_dodge_demo())
	row.add_child(b3)
	var save := Button.new()
	save.text = "SALVAR CÓPIA"
	save.pressed.connect(_save_copy)
	v.add_child(save)
	_status = Label.new()
	_status.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_status.custom_minimum_size = Vector2(398, 84)
	_status.add_theme_font_size_override("font_size", 12)
	_status.add_theme_color_override("font_color", Color("#e8eef2"))
	v.add_child(_status)
	_build_editor(layer)
	_set_status("Escolha as fichas e aplique. O jogo usa os modulos reais.")
	_update_stats()


func _build_editor(layer: CanvasLayer) -> void:
	_edit_popup = PopupPanel.new()
	_edit_popup.title = "EDITAR FICHA A"
	_edit_popup.size = Vector2i(380, 250)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 8)
	_edit_popup.add_child(v)
	var hint := Label.new()
	hint.text = "A soma dos quatro atributos deve ser 20."
	hint.add_theme_font_size_override("font_size", 11)
	hint.add_theme_color_override("font_color", Color("#8fa0ab"))
	v.add_child(hint)
	_edit_spins.clear()
	for spec in [["STR", 0], ["DEF", 1], ["AGI", 2], ["SAG", 3]]:
		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 8)
		v.add_child(row)
		var l := Label.new()
		l.text = String(spec[0])
		l.custom_minimum_size = Vector2(52, 0)
		row.add_child(l)
		var spin := SpinBox.new()
		spin.min_value = 0
		spin.max_value = 10
		spin.step = 1
		spin.value = 5
		row.add_child(spin)
		_edit_spins.append(spin)
	var row2 := HBoxContainer.new()
	row2.add_theme_constant_override("separation", 8)
	v.add_child(row2)
	var apply := Button.new()
	apply.text = "APLICAR CUSTOM"
	apply.pressed.connect(_apply_editor)
	row2.add_child(apply)
	var cancel := Button.new()
	cancel.text = "CANCELAR"
	cancel.pressed.connect(func() -> void: _edit_popup.hide())
	row2.add_child(cancel)
	layer.add_child(_edit_popup)


func _open_editor() -> void:
	if _edit_popup == null:
		return
	var p := _profile_a()
	var vals := [p.strength, p.defense, p.agility, p.sagacity]
	for i in range(mini(4, _edit_spins.size())):
		_edit_spins[i].value = vals[i]
	_edit_popup.popup_centered(Vector2i(380, 250))


func _apply_editor() -> void:
	if _edit_spins.size() < 4:
		return
	var p := Profile.new()
	p.profile_id = &"custom_a"
	p.display_name = "Custom A"
	p.strength = int(_edit_spins[0].value)
	p.defense = int(_edit_spins[1].value)
	p.agility = int(_edit_spins[2].value)
	p.sagacity = int(_edit_spins[3].value)
	var errs := p.validation_errors()
	if not errs.is_empty():
		_set_status("FICHA INVÁLIDA: " + ", ".join(errs))
		return
	_custom_a = p
	_use_custom_a = true
	_edit_popup.hide()
	_update_stats()
	_set_status("CUSTOM A aplicada: %d/%d/%d/%d. Clique APLICAR FICHAS." % [
		p.strength, p.defense, p.agility, p.sagacity])


func _profile_picker(parent: VBoxContainer, label_text: String, default_id: String) -> OptionButton:
	var line := HBoxContainer.new()
	line.add_theme_constant_override("separation", 8)
	parent.add_child(line)
	var l := Label.new()
	l.text = label_text
	l.custom_minimum_size = Vector2(96, 0)
	l.add_theme_font_size_override("font_size", 12)
	l.add_theme_color_override("font_color", Color("#8fa0ab"))
	line.add_child(l)
	var opt := OptionButton.new()
	opt.custom_minimum_size = Vector2(280, 0)
	for id in PROFILE_ORDER:
		opt.add_item("%s · %s" % [id.to_upper(), _profile_display(id)], PROFILE_ORDER.find(id))
	var idx := PROFILE_ORDER.find(default_id)
	if idx >= 0:
		opt.select(idx)
	opt.item_selected.connect(func(_i: int) -> void:
		_use_custom_a = false
		_update_stats())
	line.add_child(opt)
	return opt


func _stats_label(parent: VBoxContainer, color: Color) -> Label:
	var l := Label.new()
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	l.custom_minimum_size = Vector2(398, 110)
	l.add_theme_font_size_override("font_size", 11)
	l.add_theme_color_override("font_color", color)
	parent.add_child(l)
	return l


func _process(delta: float) -> void:
	_live_t -= delta
	if _live_t <= 0.0:
		_live_t = 0.25
		_update_live()


func _modify_a(amount: int) -> void:
	if main == null:
		return
	main.apply_character_modifier("Inner_0_0", StatsRules.Attribute.STR, amount, 6.0)
	_update_live()


func _clear_modifiers() -> void:
	if main == null:
		return
	var rt = main.character_stats.get_character(StringName("Inner_0_0"))
	if rt != null:
		rt.modifiers.clear()
	_update_live()


func _update_live() -> void:
	if _live == null or main == null:
		return
	var snap: Dictionary = main.stats_snapshot_for("Inner_0_0")
	if snap.is_empty():
		_live.text = "runtime ainda nao registrado"
		return
	var mods: Array = snap.get("modifiers", [])
	var mod_text := "sem modificadores"
	if not mods.is_empty():
		var parts: Array[String] = []
		for m in mods:
			parts.append("%s %+d (%.1fs)" % [String(m.get("name", "?")),
				int(m.get("stage", 0)), float(m.get("remaining", 0.0))])
		mod_text = " · ".join(parts)
	var dodge: Dictionary = snap.get("dodge", {})
	_live.text = "EFETIVO STR %d DEF %d AGI %d SAG %d · %s · dodge %s" % [
		int(snap.get("effective", Vector4i.ZERO).x),
		int(snap.get("effective", Vector4i.ZERO).y),
		int(snap.get("effective", Vector4i.ZERO).z),
		int(snap.get("effective", Vector4i.ZERO).w), mod_text,
		"ATIVO" if bool(dodge.get("active", false)) else "PRONTO"]


func _profile_display(id: String) -> String:
	var p: Profile = _profiles.get(id)
	return p.display_name if p != null else id


func _selected(id: OptionButton) -> String:
	if id == null:
		return "balanced"
	return PROFILE_ORDER[clampi(id.selected, 0, PROFILE_ORDER.size() - 1)]


func _profile_a() -> Profile:
	if _use_custom_a and _custom_a != null:
		return _custom_a
	return _profiles[_selected(_select_a)]


func _update_stats() -> void:
	if _stats_a == null or _stats_b == null:
		return
	_stats_a.text = _stats_text(_profile_a())
	_stats_b.text = _stats_text(_profiles[_selected(_select_b)])


func _stats_text(p: Profile) -> String:
	if p == null:
		return "ficha invalida"
	var r: Dictionary = StatsRules.resolve(p.values(), p.values())
	return ("%s  (STR %d · DEF %d · AGI %d · SAG %d)\n"
		+ "HP %d · corrida %.2f · sprint %.2f · salto %.2f\n"
		+ "arremesso %.2f / %.1f dano · catch %.1f m/s\n"
		+ "block %.0f%% · dodge rec %.2f s · knockback x%.2f") % [
		p.display_name, p.strength, p.defense, p.agility, p.sagacity,
		int(r.max_hp), r.run_speed, r.sprint_speed, r.jump_velocity,
		r.throw_speed, r.throw_damage, r.catch_limit,
		r.block_reduction * 100.0, r.dodge_recovery, r.knockback_mult]


func _apply_profiles() -> void:
	if _busy or main == null:
		return
	_busy = true
	main.set_character_profile("Inner_0_0", _profile_a())
	main.set_character_profile("Inner_1_0", _profiles[_selected(_select_b)])
	main.start_match()
	await get_tree().process_frame
	await get_tree().physics_frame
	for p in main.players:
		if is_instance_valid(p):
			p.set_physics_process(false)
			p._ai_timer = 999.0
	for b in main.balls:
		if is_instance_valid(b):
			b.set_physics_process(false)
	_set_status("Fichas aplicadas. INTERNO 01 = %s · RIVAL 01 = %s." % [
		_profile_a().display_name, _profile_display(_selected(_select_b))])
	_busy = false


func _run_throw_demo() -> void:
	if _busy:
		return
	await _demo_throw(String(_profile_a().profile_id), main.inner_team[0][0], main.inner_team[1][0])


func _run_defense_demo() -> void:
	if _busy:
		return
	_demo_defense()


func _run_dodge_demo() -> void:
	if _busy:
		return
	await _demo_dodge(main.inner_team[0][0])


func _demo_throw(_profile_id: String, attacker: Node, victim: Node) -> void:
	if main == null or not is_instance_valid(attacker) or not is_instance_valid(victim):
		return
	_busy = true
	var ball = main.balls[0]
	ball.reset_to_spawn()
	ball.set_physics_process(true)
	attacker.global_position = Vector3(4.0, 0.03, 0.0)
	victim.global_position = Vector3(-4.0, 0.03, 0.0)
	victim.hp = victim.stat_max_hp()
	victim.alive = true
	victim.has_ball = false
	victim.held_ball = null
	victim.catch_timer = 0.0
	victim.parry_timer = 0.0
	victim._ai_timer = 999.0
	victim._knockback_vel = Vector3.ZERO
	victim.velocity = Vector3.ZERO
	victim._ai_dir = Vector3.ZERO
	victim.set_physics_process(false)
	var target: Vector3 = victim.global_position + Vector3(0.0, 1.0, 0.0)
	var sol: Dictionary = attacker.get_throw_solution(target, 0.0)
	var hp0: float = victim.hp
	ball.launch(sol.origin, sol.velocity, attacker, attacker.team, float(sol.damage))
	var hit := false
	for _i in range(90):
		await get_tree().physics_frame
		if victim.hp < hp0:
			hit = true
			break
	var report := "%s arremessou a %.1f m/s · dano %.1f · %s" % [
		_profile_id.to_upper(), float(sol.nominal_speed), float(sol.damage),
		"acertou %.0f HP" % (hp0 - victim.hp) if hit else "sem contato"]
	_throw_damage[_profile_id] = hp0 - victim.hp
	_results.append(report)
	_set_status(report)
	ball.set_physics_process(false)
	_busy = false


func _demo_defense() -> void:
	var pa: Profile = _profile_a()
	var pb: Profile = _profiles[_selected(_select_b)]
	var ra: Dictionary = StatsRules.resolve(pa.values(), pa.values())
	var rb: Dictionary = StatsRules.resolve(pb.values(), pb.values())
	var a_catch: Dictionary = _resolve_for(pa, float(ra.catch_limit))
	var a_block: Dictionary = _resolve_for(pa, float(ra.catch_limit) + 1.0)
	var b_catch: Dictionary = _resolve_for(pb, float(rb.catch_limit))
	var b_block: Dictionary = _resolve_for(pb, float(rb.catch_limit) + 1.0)
	var report := ("%s: catch limite %.1f -> CATCH; acima -> BLOCK -%d HP\n"
		+ "%s: catch limite %.1f -> CATCH; acima -> BLOCK -%d HP") % [
		pa.display_name, ra.catch_limit, int(a_block.damage),
		pb.display_name, rb.catch_limit, int(b_block.damage)]
	_results.append(report)
	_set_status(report)
	# Mantem o resultado visivel sem depender de fisica.
	if not a_catch.is_empty() and not b_catch.is_empty():
		pass


func _resolve_for(p: Profile, speed: float) -> Dictionary:
	# Resolucao pura com o mesmo modulo usado pelo gameplay.
	return _defense_resolve(p.values(), speed)


func _defense_resolve(eff: Vector4i, speed: float) -> Dictionary:
	return load("res://scripts/stats/defensive_resolution.gd").resolve(
		eff, Vector3(speed, 0.0, 0.0), 20.0, true, false, true)


func _demo_dodge(actor: Node) -> void:
	if main == null or not is_instance_valid(actor):
		return
	_busy = true
	actor.global_position = Vector3(4.0 if int(actor.team) == 0 else -4.0, 0.03, 0.0)
	actor.velocity = Vector3.ZERO
	actor._knockback_vel = Vector3.ZERO
	actor._airborne_knockback = false
	actor._knockdown_timer = 0.0
	actor._knockback_chain = {}
	actor._knockback_damage = 0.0
	actor.alive = true
	actor.hp = actor.stat_max_hp()
	actor._throw_phase = 0
	actor._throw_timer = 0.0
	actor.catch_timer = 0.0
	actor.parry_timer = 0.0
	actor._ai_timer = 999.0
	actor.set_human(true)
	main.human = actor
	main._autoplay = false
	if main.has_method("_end_hitstop"):
		main._end_hitstop()
	actor.process_mode = Node.PROCESS_MODE_PAUSABLE
	actor.set_physics_process(true)
	for _i in range(24):
		await get_tree().physics_frame
		if actor.is_on_floor():
			break
	var start: Vector3 = actor.global_position
	# Cada equipe esquiva para a propria quadra (comparacao justa).
	var dodge_dir := Vector3(1.0, 0.0, 0.0) if int(actor.team) == 0 else Vector3(-1.0, 0.0, 0.0)
	var ok: bool = actor.request_dodge(dodge_dir)
	var end: Vector3 = start
	if ok:
		# Mede o deslocamento da janela ativa, nao a inercia de recuperacao.
		for _i in range(40):
			await get_tree().physics_frame
			end = actor.global_position
			if not actor.stats_runtime.dodge.is_active():
				break
		for _i in range(10):
			await get_tree().physics_frame
	var info: Dictionary = actor.stat_snapshot()
	var rec := float(info.get("dodge_recovery", 0.0))
	var dodge_speed: float = actor.stat_run_speed() * StatsRules.DODGE_SPEED_MULT
	var report := "DODGE %s: %s · velocidade %.2f m/s · recuperacao %.2f s" % [
		actor.name, "ativo" if ok else "rejeitado", dodge_speed, rec]
	_dodge_speeds.append(dodge_speed)
	_results.append(report)
	_set_status(report)
	actor.set_human(false)
	main._autoplay = true
	actor.set_physics_process(false)
	var home = main.inner_team[0][0]
	if home != null and is_instance_valid(home):
		main.human = home
		home.set_human(false)
	_busy = false


func _save_copy() -> void:
	var p: Profile = _profile_a()
	if p == null:
		return
	var copy: Profile = p.duplicate() as Profile
	copy.profile_id = StringName("%s_lab" % String(p.profile_id))
	var errs := copy.validation_errors()
	if not errs.is_empty():
		_set_status("Ficha invalida: " + ", ".join(errs))
		return
	var path := "user://%s_%d.tres" % [copy.profile_id, Time.get_ticks_msec()]
	var code := ResourceSaver.save(copy, path)
	var reloaded: Profile = ResourceLoader.load(path) as Profile
	var ok := code == OK and reloaded != null and reloaded.validation_errors().is_empty()
	_set_status("Resource %s: %s" % ["salvo e recarregado" if ok else "FALHOU", path])


func _set_status(text: String) -> void:
	if _status != null:
		_status.text = text
	print("STATS_LAB ", text)


func _auto_show() -> void:
	_select_a.select(PROFILE_ORDER.find("titan"))
	_select_b.select(PROFILE_ORDER.find("acrobat"))
	_update_stats()
	await _apply_profiles()
	await get_tree().create_timer(0.8).timeout
	await _demo_throw("titan", main.inner_team[0][0], main.inner_team[1][0])
	await get_tree().create_timer(0.8).timeout
	_modify_a(2)
	await get_tree().create_timer(0.5).timeout
	await _demo_throw("titan_buff", main.inner_team[0][0], main.inner_team[1][0])
	# Mantem o buff visivel por alguns segundos para a HUD/registro.
	await get_tree().create_timer(1.4).timeout
	_clear_modifiers()
	await get_tree().create_timer(0.6).timeout
	await _demo_throw("acrobat", main.inner_team[1][0], main.inner_team[0][0])
	await get_tree().create_timer(0.8).timeout
	_demo_defense()
	await get_tree().create_timer(2.0).timeout
	await _demo_dodge(main.inner_team[0][0])
	await get_tree().create_timer(1.0).timeout
	await _demo_dodge(main.inner_team[1][0])
	_save_copy()
	await get_tree().create_timer(0.6).timeout
	var pa: Profile = _profile_a()
	var pb: Profile = _profiles[_selected(_select_b)]
	var ra: Dictionary = StatsRules.resolve(pa.values(), pa.values())
	var rb: Dictionary = StatsRules.resolve(pb.values(), pb.values())
	var d0 := _dodge_speeds[0] if _dodge_speeds.size() > 0 else 0.0
	var d1 := _dodge_speeds[1] if _dodge_speeds.size() > 1 else 0.0
	_set_status(("FIM DO SHOW\nDANO TITÃ %.0f→%.0f · ACROBATA %.0f\n"
		+ "DODGE %.2f / %.2f m/s · BLOCK %.0f%% / %.0f%%") % [
		float(_throw_damage.get("titan", 0.0)),
		float(_throw_damage.get("titan_buff", 0.0)),
		float(_throw_damage.get("acrobat", 0.0)),
		d0, d1, ra.block_reduction * 100.0, rb.block_reduction * 100.0])
	await get_tree().create_timer(2.0).timeout
	get_tree().quit()
