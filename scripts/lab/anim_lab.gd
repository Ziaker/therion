extends CanvasLayer

## LAB DE ANIMACAO / DEBUG — abre com F7 (em jogo ou no menu), botao "LAB" no menu
## ou `--anim-lab`. Roda sobre a partida real (mesmos jogadores, bola, FX e audio),
## com os jogadores congelados para voce disparar tudo na mao.
##
## Abas: PERSONAGEM (clipes, velocidade, scrub), SMEAR/FX, BOLA, DEBUG (tempo, HP, SFX,
## camera, arena, fim de partida...). Mouse: botao direito arrasta = orbitar, roda = zoom.

signal closed

const _SmearFX := preload("res://scripts/fx/smear_fx.gd")
const _GameAudio := preload("res://scripts/audio/game_audio.gd")
const _Overrides := preload("res://scripts/lab/anim_overrides.gd")
const _LabExtras := preload("res://scripts/lab/lab_extras.gd")

const CHARACTERS := ["mummy", "badboon", "ronin", "block"]
const DIRS := {
	"Frente (+X)": Vector3(1, 0, 0),
	"Tras (-X)": Vector3(-1, 0, 0),
	"Esquerda (+Z)": Vector3(0, 0, 1),
	"Direita (-Z)": Vector3(0, 0, -1),
}
## Rotulos conhecidos pelo sufixo do clipe (cm_00_XXXX_NN).
const CLIP_LABELS := {"00": "idle", "01": "corrida", "10": "receber dano", "11": "arremesso", "12": "segurar/bloquear",
	"30": "derrota/KO", "32": "parry", "50": "vitoria"}
const CAM_EVENTS := ["throw", "hit", "catch", "parry", "block", "ko", "special", "jump", "land"]

var game: Node = null

var _subject: Node = null
var _dummy: Node = null
var _ball: Node = null
var _root: Control
var _panel: PanelContainer
var _status: Label
var _clip_list: ItemList
var _loop_check: Button
var _speed_slider: HSlider
var _scrub: HSlider
var _scrub_busy := false
var _scale_slider: HSlider
var _body_r: HSlider
var _body_h: HSlider
var _body_show: Button
var _body_hull_chk: Button
var _body_margin: HSlider
var _body_info: Label
var _body_meas := {}
var _body_vis: MeshInstance3D
var _body_vis_list: Array = []
var _act_pick: OptionButton
var _fx_dir_pick: OptionButton
var _fx_ui := {}
var _clip_pick: OptionButton
var _act_speed: HSlider
var _act_start: HSlider
var _act_end: HSlider
var _act_info: Label
var _act_loading := false
var _act_clips: Array = []
var _test_trim := {}
var _pause_check: Button
var _subject_pick: OptionButton
var _dir_pick: OptionButton
var _fx_strength: HSlider
var _fx_duration: HSlider
var _ball_speed: HSlider
var _ball_height: HSlider
var _time_slider: HSlider
var _god_check: Button
var _freeze_check: Button
var _hud_check: Button
var _sfx_pick: OptionButton
var _free_cam_check: Button
var _auto_check: Button
var _auto_wait := 0.0
var _auto_kind := ""
var _last_kind := ""
var _last_ball_play := Callable()
var _cam: Camera3D
var _orbit_yaw := 0.6
var _orbit_pitch := 0.35
var _orbit_dist := 9.0
var _prev_camera: Camera3D = null
var _prev_time_scale := 1.0
var _dragging := false
var _pan_drag := false
var _cam_target := Vector3(0.5, 1.0, 0.0)
var _was_hud_visible := true
var _opened_match := false
var _frozen_players: Array = []
var _fps_label: Label
var _x = null
var _fx_checks: Array = []


func _ready() -> void:
	layer = 60
	process_mode = Node.PROCESS_MODE_ALWAYS
	_prepare_stage()
	_build_ui()
	_refresh_clips()
	_x.load_state()
	_set_status("LAB aberto. Escolha uma aba. F7 fecha. H esconde o painel.")


# ---------------------------------------------------------------- palco

func _prepare_stage() -> void:
	if game == null:
		return
	if int(game.get("match_state")) == 2: # PAUSED: despausa e usa a partida atual
		game.call("_set_paused", false)
	if int(game.get("match_state")) != 1: # MatchState.PLAYING
		game.set("_autoplay", false)
		game.set("countdown_enabled", false)
		game.call("start_match")
		_opened_match = true
	game.set("time_left", 99999.0)
	var teams: Array = game.get("inner_team")
	_subject = teams[0][0]
	_dummy = teams[1][0]
	var balls: Array = game.get("balls")
	_ball = balls[0] if balls.size() > 0 else null
	_frozen_players = game.get("players").duplicate()
	for p in _frozen_players:
		if is_instance_valid(p):
			p.set_physics_process(false)
	_place(_subject, Vector3(-4.0, 0.0, 0.0), Vector3(1, 0, 0))
	_place(_dummy, Vector3(5.0, 0.0, 0.0), Vector3(-1, 0, 0))
	var park := 0
	for p in _frozen_players:
		if p != _subject and p != _dummy and is_instance_valid(p):
			p.global_position = Vector3(60.0 + park * 3.0, 0.0, 60.0)
			park += 1
	_was_hud_visible = game.hud_root.visible if game.get("hud_root") != null else true
	_prev_camera = game.get("camera")
	_cam = Camera3D.new()
	_cam.fov = 50.0
	add_child(_cam)
	_prev_time_scale = Engine.time_scale


func _place(p: Node, pos: Vector3, face: Vector3) -> void:
	if p == null or not is_instance_valid(p):
		return
	p.global_position = pos
	p.velocity = Vector3.ZERO
	var vis = p.get("visual")
	if vis != null:
		vis.rotation.y = atan2(face.x, face.z)


func _process(delta: float) -> void:
	if game == null:
		return
	# O jogo captura o mouse durante a partida; o lab precisa do cursor livre.
	if Input.mouse_mode != Input.MOUSE_MODE_VISIBLE:
		Input.set_mouse_mode(Input.MOUSE_MODE_VISIBLE)
	if game.get("reticle") != null:
		game.reticle.visible = false
	game.set("time_left", 99999.0)
	if _god_check != null and _god_check.button_pressed:
		for p in _frozen_players:
			if is_instance_valid(p) and bool(p.get("alive")):
				p.hp = maxf(p.hp, 100.0)
	if _free_cam_check != null and _free_cam_check.button_pressed and _cam != null:
		var mv := Vector3.ZERO
		var fwd := -_cam.global_transform.basis.z
		fwd.y = 0.0
		fwd = fwd.normalized() if fwd.length() > 0.01 else Vector3.FORWARD
		var rgt := _cam.global_transform.basis.x
		if Input.is_key_pressed(KEY_W): mv += fwd
		if Input.is_key_pressed(KEY_S): mv -= fwd
		if Input.is_key_pressed(KEY_D): mv += rgt
		if Input.is_key_pressed(KEY_A): mv -= rgt
		if Input.is_key_pressed(KEY_E): mv += Vector3.UP
		if Input.is_key_pressed(KEY_Q): mv -= Vector3.UP
		if mv != Vector3.ZERO:
			_cam_target += mv.normalized() * delta * _orbit_dist * 0.9
	if _free_cam_check != null and _free_cam_check.button_pressed and _subject != null:
		var target: Vector3 = _cam_target
		var off := Vector3(
			cos(_orbit_pitch) * sin(_orbit_yaw),
			sin(_orbit_pitch),
			cos(_orbit_pitch) * cos(_orbit_yaw)
		) * _orbit_dist
		_cam.global_position = target + off
		_cam.look_at(target)
		_cam.current = true
	elif _cam != null and _cam.current and _prev_camera != null:
		_prev_camera.current = true
	if _x != null:
		_x.tick(delta)
	if _subject != null and is_instance_valid(_subject) and _subject.has_method("_update_body_collision"):
		_subject.call("_update_body_collision")  # jogador congelado: mantem as areas girando com o modelo
	_enforce_test_trim()
	_update_scrub()
	_update_fps()
	if _auto_wait > 0.0:
		_auto_wait -= get_process_delta_time()
		if _auto_wait <= 0.0:
			_auto_run()


func _update_fps() -> void:
	if _fps_label == null:
		return
	var s := "FPS %d" % Engine.get_frames_per_second()
	if _subject != null and is_instance_valid(_subject):
		s += "  |  %s HP %d  clip: %s" % [str(_subject.get("_character_id")), int(_subject.hp), _current_clip()]
	_fps_label.text = s


func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and not event.echo and event.keycode == KEY_F7:
		close()
		get_viewport().set_input_as_handled()
		return
	if event is InputEventKey and event.pressed and not event.echo and event.keycode == KEY_P:
		_replay()
		get_viewport().set_input_as_handled()
		return
	if event is InputEventKey and event.pressed and not event.echo and _x != null and _x.handle_key(event):
		get_viewport().set_input_as_handled()
		return
	if _free_cam_check == null or not _free_cam_check.button_pressed:
		return
	if event is InputEventKey and event.pressed and not event.echo and event.keycode == KEY_R:
		_orbit_yaw = 0.6
		_orbit_pitch = 0.35
		_orbit_dist = 9.0
		_cam_target = Vector3(0.5, 1.0, 0.0)
		get_viewport().set_input_as_handled()
		return
	if event is InputEventMouseButton:
		var mb := event as InputEventMouseButton
		if mb.button_index == MOUSE_BUTTON_LEFT or mb.button_index == MOUSE_BUTTON_RIGHT:
			_dragging = mb.pressed
			_pan_drag = mb.pressed and Input.is_key_pressed(KEY_SHIFT)
		elif mb.button_index == MOUSE_BUTTON_MIDDLE:
			_dragging = mb.pressed
			_pan_drag = mb.pressed
		elif mb.pressed and mb.button_index == MOUSE_BUTTON_WHEEL_UP:
			_orbit_dist = maxf(2.0, _orbit_dist * 0.88)
		elif mb.pressed and mb.button_index == MOUSE_BUTTON_WHEEL_DOWN:
			_orbit_dist = minf(60.0, _orbit_dist * 1.14)
	elif event is InputEventMouseMotion and _dragging:
		var mm := event as InputEventMouseMotion
		if _pan_drag:
			var right := _cam.global_transform.basis.x
			var up := _cam.global_transform.basis.y
			_cam_target += (-right * mm.relative.x + up * mm.relative.y) * 0.01 * _orbit_dist * 0.35
		else:
			_orbit_yaw -= mm.relative.x * 0.008
			_orbit_pitch = clampf(_orbit_pitch + mm.relative.y * 0.006, -0.3, 1.5)


func close() -> void:
	if _x != null:
		_x.shutdown()
	Engine.time_scale = _prev_time_scale
	for p in _frozen_players:
		if is_instance_valid(p):
			p.set_physics_process(true)
			p.set("_mummy_audit", false)
	if game != null and game.get("hud_root") != null:
		game.hud_root.visible = _was_hud_visible
	if _prev_camera != null and is_instance_valid(_prev_camera):
		_prev_camera.current = true
	if game != null and int(game.get("match_state")) == 1:
		Input.set_mouse_mode(Input.MOUSE_MODE_CAPTURED)
		if game.get("reticle") != null and game.get("human") != null:
			game.reticle.visible = game.human.is_human and game.human.alive
	closed.emit()
	queue_free()


# ---------------------------------------------------------------- UI

func _build_ui() -> void:
	_x = _LabExtras.new(self)
	_root = Control.new()
	_root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_root)

	_fps_label = Label.new()
	_fps_label.position = Vector2(12, 8)
	_fps_label.add_theme_font_size_override("font_size", 14)
	_fps_label.add_theme_color_override("font_outline_color", Color.BLACK)
	_fps_label.add_theme_constant_override("outline_size", 5)
	_root.add_child(_fps_label)

	_panel = PanelContainer.new()
	_panel.anchor_left = 1.0
	_panel.anchor_right = 1.0
	_panel.anchor_top = 0.0
	_panel.anchor_bottom = 1.0
	_panel.offset_left = -450
	_panel.offset_right = -8
	_panel.offset_top = 8
	_panel.offset_bottom = -8
	_panel.clip_contents = true
	_panel.custom_minimum_size = Vector2(442, 0)
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0.05, 0.08, 0.1, 0.93)
	sb.border_color = Color("#f2c24b")
	sb.set_border_width_all(2)
	sb.set_corner_radius_all(6)
	sb.set_content_margin_all(8)
	_panel.add_theme_stylebox_override("panel", sb)
	_root.add_child(_panel)

	var col := VBoxContainer.new()
	col.add_theme_constant_override("separation", 6)
	_panel.add_child(col)
	var title := Label.new()
	title.text = "LAB   F7 fecha  |  CAMERA: arraste=orbitar  roda=zoom  shift/meio+arraste=mover  WASD/QE=mover  R=resetar"
	title.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	title.add_theme_color_override("font_color", Color("#f2c24b"))
	col.add_child(title)
	var qol := HBoxContainer.new()
	col.add_child(qol)
	_auto_check = _check(qol, "Play automatico a cada mudanca", true)
	var rp := Button.new()
	rp.text = "Repetir (P)"
	rp.focus_mode = Control.FOCUS_NONE
	rp.custom_minimum_size = Vector2(110, 32)
	rp.pressed.connect(_replay)
	qol.add_child(rp)

	var tabs := TabContainer.new()
	tabs.size_flags_vertical = Control.SIZE_EXPAND_FILL
	col.add_child(tabs)
	tabs.add_child(_tab_character())
	tabs.add_child(_tab_actions())
	tabs.add_child(_tab_fx())
	tabs.add_child(_tab_ball())
	tabs.add_child(_tab_debug())
	tabs.add_child(_x.tab_jogo())
	tabs.add_child(_x.tab_medir())
	tabs.add_child(_x.tab_valores())
	tabs.add_child(_x.tab_lab())
	_x.attach_tabs(tabs)
	tabs.set_tab_title(0, "PERS.")
	tabs.add_theme_font_size_override("font_size", 12)
	for sn in ["tab_selected", "tab_unselected", "tab_hovered", "tab_focus", "tab_disabled"]:
		var sbx := tabs.get_theme_stylebox(sn).duplicate() as StyleBox
		sbx.content_margin_left = 4.0
		sbx.content_margin_right = 4.0
		tabs.add_theme_stylebox_override(sn, sbx)

	_status = Label.new()
	_status.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_status.custom_minimum_size = Vector2(0, 38)
	_status.add_theme_font_size_override("font_size", 12)
	col.add_child(_status)


func _scroll_tab(tab_name: String) -> Array:
	var sc := ScrollContainer.new()
	sc.name = tab_name
	sc.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	var m := MarginContainer.new()
	m.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	m.add_theme_constant_override("margin_left", 6)
	m.add_theme_constant_override("margin_right", 10)
	m.add_theme_constant_override("margin_top", 8)
	m.add_theme_constant_override("margin_bottom", 8)
	sc.add_child(m)
	var v := VBoxContainer.new()
	v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	v.add_theme_constant_override("separation", 8)
	m.add_child(v)
	return [sc, v]


func _btn(parent: Control, text: String, cb: Callable) -> Button:
	var b := Button.new()
	b.text = text
	b.focus_mode = Control.FOCUS_NONE
	b.custom_minimum_size = Vector2(0, 32)
	b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	b.pressed.connect(cb)
	parent.add_child(b)
	return b


func _row(parent: Control, cols: int = 2) -> GridContainer:
	var r := GridContainer.new()
	r.columns = cols
	r.add_theme_constant_override("h_separation", 6)
	r.add_theme_constant_override("v_separation", 6)
	r.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	parent.add_child(r)
	return r


## Titulo de secao com separador (agrupa os controles e da respiro entre blocos).
func _section(parent: Control, title: String) -> void:
	var sp := Control.new()
	sp.custom_minimum_size = Vector2(0, 6)
	parent.add_child(sp)
	var l := Label.new()
	l.text = title.to_upper()
	l.add_theme_font_size_override("font_size", 14)
	l.add_theme_color_override("font_color", Color("#f2c24b"))
	parent.add_child(l)
	var sep := HSeparator.new()
	parent.add_child(sep)


func _lbl(parent: Control, text: String) -> void:
	var l := Label.new()
	l.text = text
	l.add_theme_font_size_override("font_size", 12)
	l.add_theme_color_override("font_color", Color("#9fb4bd"))
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	l.custom_minimum_size = Vector2(100, 0)
	parent.add_child(l)


## Slider com nome a esquerda e valor a direita.
func _slider(parent: Control, text: String, lo: float, hi: float, val: float, step: float = 0.01) -> HSlider:
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 2)
	parent.add_child(box)
	var head := HBoxContainer.new()
	box.add_child(head)
	var l := Label.new()
	l.text = text
	l.add_theme_font_size_override("font_size", 13)
	l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	l.custom_minimum_size = Vector2(60, 0)
	head.add_child(l)
	var vl := Label.new()
	vl.add_theme_font_size_override("font_size", 13)
	vl.add_theme_color_override("font_color", Color("#f2c24b"))
	head.add_child(vl)
	var sl := HSlider.new()
	sl.min_value = lo
	sl.max_value = hi
	sl.step = step
	sl.value = val
	sl.custom_minimum_size = Vector2(0, 22)
	sl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	sl.focus_mode = Control.FOCUS_NONE
	box.add_child(sl)
	var upd := func(x: float) -> void: vl.text = "%.2f" % x
	sl.value_changed.connect(upd)
	# set_value_no_signal nao emite: reescreve o numero ao desenhar
	sl.draw.connect(func() -> void: upd.call(sl.value))
	upd.call(val)
	return sl


## Interruptor visivel (botao liga/desliga) - o CheckBox padrao some no fundo escuro.
func _check(parent: Control, text: String, on: bool = false) -> Button:
	var c := Button.new()
	c.toggle_mode = true
	c.focus_mode = Control.FOCUS_NONE
	c.alignment = HORIZONTAL_ALIGNMENT_LEFT
	c.custom_minimum_size = Vector2(0, 32)
	c.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	c.clip_text = true
	var refresh := func() -> void:
		c.text = ("[X]  " if c.button_pressed else "[  ]  ") + text
		c.self_modulate = Color("#f2c24b") if c.button_pressed else Color.WHITE
	c.toggled.connect(func(_on: bool) -> void: refresh.call())
	c.button_pressed = on
	refresh.call()
	# set_pressed_no_signal nao emite: atualiza o texto tambem nesse caso
	c.draw.connect(func() -> void:
		var want := ("[X]  " if c.button_pressed else "[  ]  ") + text
		if c.text != want:
			refresh.call()
	)
	parent.add_child(c)
	return c


## QoL: pede replay da ultima acao apos uma mudanca (debounce 0.2s).
func _auto_request(kind: String) -> void:
	if _auto_check == null or not _auto_check.button_pressed or _act_loading:
		return
	_auto_kind = kind
	_auto_wait = 0.2


func _auto_run() -> void:
	if _auto_kind == "act":
		_test_action()
	elif _auto_kind == "ball" and _last_ball_play.is_valid():
		_last_ball_play.call()


func _replay() -> void:
	if _last_kind == "ball" and _last_ball_play.is_valid():
		_last_ball_play.call()
	else:
		_test_action()


## Botao de bola que lembra a ultima jogada (para repetir/auto-play).
func _btn_play(parent: Control, text: String, cb: Callable) -> Button:
	return _btn(parent, text, func() -> void:
		_last_ball_play = cb
		_last_kind = "ball"
		cb.call()
	)


## Esquiva real do sujeito, pela mesma entrada do jogo. O lab congela os
## jogadores; aqui o sujeito e liberado so durante a esquiva e volta ao ponto de origem.
func _run_dodge() -> void:
	if _subject == null or not is_instance_valid(_subject) or _subject.dodge == null:
		return
	var s: CharacterBody3D = _subject
	if not s.has_meta("lab_home"):
		s.set_meta("lab_home", s.global_position)
	s.dodge.cancel_all(true)
	s.global_position = s.get_meta("lab_home")
	s.velocity = Vector3.ZERO
	var d := _fx_dir()
	var keep_frozen := _freeze_check == null or not _freeze_check.button_pressed
	s.set_physics_process(true)
	var ok := false
	var how := ""
	if bool(s.get("is_human")):
		how = "request_dodge"
		ok = s.request_dodge(d)
	elif s.get("_mummy_ap") != null:
		how = "start_mummy"
		s.dodge.start_mummy(d)
		ok = s.dodge.mummy_active
	else:
		how = "begin_block"
		s.dodge.begin_block(d)
		ok = s.dodge.ai_timer > 0.0
	var p0: Vector3 = s.global_position
	_set_status("Esquiva (%s) %s" % [how, "iniciada" if ok else "RECUSADA pelo runtime de atributos (cooldown/estado)"])
	await get_tree().create_timer(1.2, true, false, true).timeout
	if is_instance_valid(s):
		_set_status("Esquiva (%s) %s: deslocou %.2f m" % [how, "ok" if ok else "recusada", s.global_position.distance_to(p0)])
		if keep_frozen and _freeze_check != null and not _freeze_check.button_pressed:
			s.set_physics_process(false)


func _set_status(t: String) -> void:
	if _status != null:
		_status.text = t


# ---------------------------------------------------------------- aba PERSONAGEM

func _tab_character() -> Control:
	var t := _scroll_tab("PERS.")
	var v: VBoxContainer = t[1]
	_lbl(v, "Sujeito (quem recebe animacao/FX)")
	_subject_pick = OptionButton.new()
	for i in range(6):
		_subject_pick.add_item("Jogador %d (%s)" % [i + 1, "time 0" if i < 3 else "time 1"])
	_subject_pick.item_selected.connect(_on_subject_picked)
	v.add_child(_subject_pick)
	_lbl(v, "Personagem do sujeito")
	var r := _row(v)
	for c in CHARACTERS:
		_btn(r, c.to_upper(), _set_character.bind(c))
	_scale_slider = _slider(v, "Escala do modelo (ao vivo; valor vai no status)", 0.5, 6.0, 1.0, 0.01)
	_scale_slider.value_changed.connect(func(val: float) -> void:
		var m = _subject.get("_mummy_model")
		if m != null and is_instance_valid(m):
			m.scale = Vector3.ONE * val
			var ctrl = _subject.get("_anim_ctrl")
			if ctrl != null and is_instance_valid(ctrl):
				ctrl.character_def.model_scale = val
				ctrl.procedural_layer.bind(m, Vector3.ONE * val, ctrl.character_def.facing_yaw_offset_deg)
				_set_status("Escala %.2f ao vivo. Valor definitivo: model_scale em data/characters/%s.tres (ou me diga)" % [val, ctrl.character_def.id])
			else:
				_set_status("Escala %.2f (personagem sem modulo)" % val)
	)
	_section(v, "Colisao do corpo (por personagem)")
	_body_r = _slider(v, "Raio da capsula (m)", 0.15, 1.5, 0.45, 0.01)
	_body_h = _slider(v, "Altura da capsula (m)", 0.6, 3.0, 1.6, 0.01)
	for sl in [_body_r, _body_h]:
		sl.value_changed.connect(func(_x: float) -> void: _body_live())
	_body_hull_chk = _check(v, "Usar casco do mesh (corpo inteiro)", true)
	_body_hull_chk.toggled.connect(func(on: bool) -> void:
		for p in _same_char_players():
			p.use_hull = on
			p.call("_hull_refresh")
		_body_info.text = "Casco do mesh %s." % ("ligado (gera em ~0,5 s)" if on else "desligado: volta a capsula")
		await get_tree().create_timer(0.7).timeout
		_body_draw()
	)
	_body_margin = _slider(v, "Margem do casco (m)", 0.0, 0.4, 0.03, 0.01)
	_body_margin.value_changed.connect(func(x: float) -> void:
		for p in _same_char_players():
			p.hull_margin = x
			p.call("hull_rebuild")
		_body_draw()
	)
	_body_show = _check(v, "Mostrar: azul=movimento, vermelho=acerto, verde=catch", false)
	_body_show.toggled.connect(func(_on: bool) -> void: _body_draw())
	_body_info = Label.new()
	_body_info.add_theme_font_size_override("font_size", 12)
	_body_info.add_theme_color_override("font_color", Color("#9fb4bd"))
	_body_info.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	v.add_child(_body_info)
	var rb := _row(v)
	_btn(rb, "Medir corpo", _body_measure)
	_btn(rb, "Usar medido (largura/2)", _body_use_measured)
	_btn(rb, "Salvar colisao", _body_save)
	_btn(rb, "Padrao do personagem", _body_reset)
	_lbl(v, "Clipes de animacao (clique para tocar)")
	_clip_list = ItemList.new()
	_clip_list.custom_minimum_size = Vector2(0, 170)
	_clip_list.item_selected.connect(_on_clip_selected)
	v.add_child(_clip_list)
	var r2 := _row(v)
	_loop_check = _check(r2, "Loop", true)
	_pause_check = _check(r2, "Pausar")
	_pause_check.toggled.connect(func(on: bool) -> void:
		var ap := _ap()
		if ap != null:
			ap.speed_scale = 0.0 if on else _speed_slider.value
	)
	_speed_slider = _slider(v, "Velocidade do clipe", 0.05, 3.0, 1.0)
	_speed_slider.value_changed.connect(func(val: float) -> void:
		var ap := _ap()
		if ap != null and not _pause_check.button_pressed:
			ap.speed_scale = val
	)
	_scrub = _slider(v, "Quadro (arraste para escanear)", 0.0, 1.0, 0.0, 0.001)
	_scrub.value_changed.connect(_on_scrub)
	var r3 := _row(v)
	_btn(r3, "Voltar ao automatico", func() -> void:
		_subject.set("_mummy_audit", false)
		_subject.set("_mummy_anim", "")
		_set_status("Sujeito volta a animar pelo estado do jogo.")
	)
	_btn(r3, "Girar 90", func() -> void:
		var vis = _subject.get("visual")
		if vis != null:
			vis.rotation.y += PI * 0.5
	)
	_btn(r3, "Recentrar", func() -> void:
		_place(_subject, Vector3(-4, 0, 0), Vector3(1, 0, 0))
		_place(_dummy, Vector3(5, 0, 0), Vector3(-1, 0, 0))
	)
	_lbl(v, "Estados reais do jogo")
	var r4 := _row(v)
	_btn(r4, "Vitoria", func() -> void: _force_result("victory"))
	_btn(r4, "Derrota", func() -> void: _force_result("defeat"))
	_btn(r4, "Limpar resultado", func() -> void:
		_subject.set("_mummy_result", "")
		_subject.set("_mummy_final_played", false)
	)
	return t[0]


func _ap() -> AnimationPlayer:
	if _subject == null or not is_instance_valid(_subject):
		return null
	return _subject.get("_mummy_ap")


func _current_clip() -> String:
	var ap := _ap()
	if ap == null:
		return "-"
	return String(ap.current_animation).get_slice("|", 2) if ap.current_animation != "" else "-"


func _refresh_body() -> void:
	if _body_r == null or _subject == null:
		return
	_body_r.set_value_no_signal(float(_subject.get("body_radius")))
	_body_h.set_value_no_signal(float(_subject.get("body_height")))
	_body_meas = {}
	get_tree().create_timer(0.8).timeout.connect(_body_draw)
	_body_info.text = "Capsula atual: raio %.2f m, altura %.2f m. 'Medir corpo' le o mesh do personagem." % [_body_r.value, _body_h.value]
	_body_draw()


func _body_live() -> void:
	if _subject == null:
		return
	_subject.call("apply_body_shape", _body_r.value, _body_h.value)
	_body_draw()
	_body_info.text = "Capsula: raio %.2f m, altura %.2f m (ao vivo; 'Salvar colisao' grava no jogo)" % [_body_r.value, _body_h.value]


func _same_char_players() -> Array:
	var out: Array = []
	for p in game.get("players"):
		if is_instance_valid(p) and String(p.get("_character_id")) == _char_id():
			out.append(p)
	return out


func _prism(poly: PackedVector2Array, h: float, col: Color) -> MeshInstance3D:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var tri := Geometry2D.triangulate_polygon(poly)
	for i in range(0, tri.size(), 3):
		for k in range(3):
			var v: Vector2 = poly[tri[i + k]]
			st.add_vertex(Vector3(v.x, h, v.y))
	for i in range(poly.size()):
		var va: Vector2 = poly[i]
		var vb: Vector2 = poly[(i + 1) % poly.size()]
		var q := [Vector3(va.x, 0.0, va.y), Vector3(vb.x, 0.0, vb.y), Vector3(vb.x, h, vb.y), Vector3(va.x, h, va.y)]
		for idx in [0, 1, 2, 0, 2, 3]:
			st.add_vertex(q[idx])
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.albedo_color = col
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	var mi := MeshInstance3D.new()
	mi.mesh = st.commit()
	mi.material_override = mat
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return mi


func _body_draw() -> void:
	for n in _body_vis_list:
		if is_instance_valid(n):
			n.queue_free()
	_body_vis_list.clear()
	_body_vis = null
	if _body_show == null or not _body_show.button_pressed or _subject == null:
		return
	# azul = capsula de MOVIMENTO (tronco); vermelho = area de ACERTO da bola (corpo inteiro);
	# verde = area de CATCH automatico (bola no chao)
	var cm := CapsuleMesh.new()
	cm.radius = float(_subject.get("body_radius"))
	cm.height = float(_subject.get("body_height"))
	var cmat := StandardMaterial3D.new()
	cmat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	cmat.albedo_color = Color(0.25, 0.5, 1.0, 0.4)
	cmat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	var cap := MeshInstance3D.new()
	cap.mesh = cm
	cap.material_override = cmat
	cap.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var colnode: CollisionShape3D = _subject.get("_col_node")
	cap.position = Vector3.ZERO
	colnode.add_child(cap)
	_body_vis_list.append(cap)
	if bool(_subject.get("_hull_active")):
		var hurt: Area3D = _subject.get("_hurtbox")
		var hh: float = float(_subject.get("body_height"))
		var red := _prism(_subject.get("_hull_poly"), hh, Color(1.0, 0.2, 0.2, 0.25))
		hurt.add_child(red)
		_body_vis_list.append(red)
		var pk: Area3D = _subject.get("_pickup_area")
		var green := _prism(_subject.get("_pickup_poly"), 0.12, Color(0.2, 1.0, 0.4, 0.28))
		pk.add_child(green)
		_body_vis_list.append(green)


func _body_measure() -> void:
	var model = _subject.get("_mummy_model")
	if model == null:
		_body_info.text = "Sem modelo para medir (personagem BLOCO)."
		return
	_body_meas = load("res://scripts/body_measure.gd").measure(_subject, model)
	if _body_meas.is_empty():
		_body_info.text = "Nao consegui medir este modelo."
		return
	_body_info.text = "Medido (mesh na pose atual): altura %.2f m | largura %.2f m | profundidade %.2f m. Capsula atual: raio %.2f, altura %.2f." % [
		float(_body_meas["height"]), float(_body_meas["width_x"]), float(_body_meas["depth_z"]), _body_r.value, _body_h.value]


func _body_use_measured() -> void:
	if _body_meas.is_empty():
		_body_measure()
	if _body_meas.is_empty():
		return
	_body_r.set_value_no_signal(clampf(float(_body_meas["width_x"]) * 0.5, _body_r.min_value, _body_r.max_value))
	_body_h.set_value_no_signal(clampf(float(_body_meas["height"]), _body_h.min_value, _body_h.max_value))
	_body_live()


func _body_save() -> void:
	_Overrides.set_body(_char_id(), _body_r.value, _body_h.value)
	_reload_character_players()
	_set_status("Colisao salva para %s: raio %.2f, altura %.2f (vale para todos os jogadores deste personagem)" % [_char_id(), _body_r.value, _body_h.value])


func _body_reset() -> void:
	_Overrides.clear_body(_char_id())
	_reload_character_players()
	_refresh_body()
	_set_status("Colisao de %s voltou ao padrao." % _char_id())


func _refresh_clips() -> void:
	_refresh_body()
	if _scale_slider != null and _subject != null:
		var m = _subject.get("_mummy_model")
		if m != null and is_instance_valid(m):
			_scale_slider.set_value_no_signal(m.scale.x)
	if _clip_list == null:
		return
	_clip_list.clear()
	var ap := _ap()
	if ap == null:
		_clip_list.add_item("(sem clipes: personagem BLOCO)")
		return
	var names: Array = Array(ap.get_animation_list())
	names.sort()
	for n in names:
		var short := String(n).get_slice("|", 2)
		var label := String(CLIP_LABELS.get(short.right(2), ""))
		var idx := _clip_list.add_item(short + ("  - " + label if label != "" else ""))
		_clip_list.set_item_metadata(idx, String(n))
		_clip_list.set_item_tooltip(idx, String(n))


func _on_clip_selected(idx: int) -> void:
	var ap := _ap()
	if ap == null:
		return
	var n := String(_clip_list.get_item_metadata(idx))
	_subject.set("_mummy_audit", true)
	_subject.set("_mummy_anim", "")
	var a := ap.get_animation(n)
	if a:
		a.loop_mode = Animation.LOOP_LINEAR if _loop_check.button_pressed else Animation.LOOP_NONE
	ap.speed_scale = 0.0 if _pause_check.button_pressed else _speed_slider.value
	ap.play(n)
	_set_status("Tocando %s (%.2fs)" % [n.get_slice("|", 2), a.length if a else 0.0])


func _update_scrub() -> void:
	var ap := _ap()
	if ap == null or _scrub == null or ap.current_animation == "":
		return
	if _scrub.has_focus() or Input.is_mouse_button_pressed(MOUSE_BUTTON_LEFT) and _scrub.get_global_rect().has_point(_scrub.get_global_mouse_position()):
		return
	var len := ap.current_animation_length
	if len > 0.0:
		_scrub_busy = true
		_scrub.value = ap.current_animation_position / len
		_scrub_busy = false


func _on_scrub(val: float) -> void:
	if _scrub_busy:
		return
	var ap := _ap()
	if ap == null or ap.current_animation == "":
		return
	ap.pause()
	_pause_check.set_pressed_no_signal(true)
	ap.seek(val * ap.current_animation_length, true)


func _force_result(kind: String) -> void:
	_subject.set("_mummy_audit", false)
	_subject.set("_mummy_final_played", false)
	_subject.set("_mummy_result", kind)


func _on_subject_picked(i: int) -> void:
	var arr: Array = game.get("players")
	if i < 0 or i >= arr.size():
		return
	var p = arr[i]
	if p == _dummy:
		_dummy = _subject
	_subject = p
	_place(_subject, Vector3(-4, 0, 0), Vector3(1, 0, 0))
	if _subject == _dummy:
		_dummy = arr[3]
	_place(_dummy, Vector3(5, 0, 0), Vector3(-1, 0, 0))
	for q in arr:
		if q != _subject and q != _dummy and is_instance_valid(q):
			q.global_position = Vector3(60, 0, 60)
	_refresh_clips()


func _set_character(id: String) -> void:
	_subject.call("set_character_visual", id)
	_subject.set("_mummy_audit", false)
	_refresh_clips()
	_load_action()
	_set_status("Personagem: %s" % id)


# ---------------------------------------------------------------- aba SMEAR / FX

func _fx_dir() -> Vector3:
	var key := _dir_pick.get_item_text(_dir_pick.selected)
	var d: Vector3 = DIRS[key]
	# direcao relativa ao sujeito (frente = para onde ele olha)
	var vis = _subject.get("visual")
	if vis != null:
		return Basis(Vector3.UP, vis.rotation.y - PI * 0.5) * d
	return d


func _fx_meshes() -> Array:
	if _subject == null or _subject.get("dodge") == null:
		return []
	return _subject.dodge.meshes()


func _tab_fx() -> Control:
	var t := _scroll_tab("FX")
	var v: VBoxContainer = t[1]
	_lbl(v, "Direcao do efeito (relativa ao sujeito)")
	_dir_pick = OptionButton.new()
	for k in DIRS:
		_dir_pick.add_item(k)
	v.add_child(_dir_pick)
	_fx_strength = _slider(v, "Forca", 0.2, 2.5, 1.2)
	_fx_duration = _slider(v, "Duracao (s)", 0.1, 1.5, 0.4)
	var r := _row(v)
	_btn(r, "Afterimage origem", func() -> void:
		_SmearFX.play_dodge_afterimage_origin(_fx_meshes(), _fx_dir(), game, _fx_duration.value, _fx_strength.value)
	)
	_btn(r, "Settle chegada", func() -> void:
		_SmearFX.play_dodge_arrival_settle(_fx_meshes(), _fx_dir(), _fx_duration.value * 0.45, _fx_strength.value)
	)
	_btn(r, "Echo partida", func() -> void:
		_SmearFX.play_dodge_echo_departure(_fx_meshes(), _fx_dir(), game, _fx_duration.value, _fx_strength.value)
	)
	_btn(r, "Echo chegada", func() -> void:
		_SmearFX.play_dodge_echo_arrival(_fx_meshes(), _fx_dir(), _fx_duration.value * 0.6, _fx_strength.value)
	)
	_btn(r, "Fita no chao", func() -> void:
		var p: Vector3 = _subject.global_position
		_SmearFX.spawn_ground_wake_ribbon(p, p + _fx_dir() * 3.0, game)
	)
	_lbl(v, "Esquiva real (movimento + efeitos do jogo)")
	var r2 := _row(v)
	_btn_play(r2, "Esquivar (como no jogo)", _run_dodge)
	_btn(r2, "Cancelar esquiva", func() -> void:
		_subject.dodge.cancel_all(true)
		_set_status("Esquiva cancelada")
	)
	return t[0]


# ---------------------------------------------------------------- aba BOLA

func _ball_mesh() -> MeshInstance3D:
	if _ball == null or not is_instance_valid(_ball):
		return null
	var m = _ball.get("_mesh_instance")
	return m if m is MeshInstance3D else null


func _ball_launch(speed_mult: float, curve: Vector3 = Vector3.ZERO, up: float = 0.0) -> void:
	if _ball == null:
		return
	_last_ball_play = _ball_launch.bind(speed_mult, curve, up)
	_last_kind = "ball"
	var from: Vector3 = _subject.global_position + Vector3(0.8, 1.2, 0.0)
	var dir: Vector3 = (_dummy.global_position + Vector3(0, 1.0, 0) - from)
	dir.y += up
	dir = dir.normalized()
	_ball.call("launch", from, dir * _ball_speed.value * speed_mult, _subject, int(_subject.get("team")), 10.0, false, null, -1, curve)
	_set_status("Bola lancada a %.1f m/s" % (_ball_speed.value * speed_mult))


func _tab_ball() -> Control:
	var t := _scroll_tab("BOLA")
	var v: VBoxContainer = t[1]
	_ball_speed = _slider(v, "Velocidade (m/s)", 4.0, 40.0, 18.0, 0.5)
	_ball_height = _slider(v, "Altura do soltar (m)", 0.5, 8.0, 3.0)
	_ball_speed.value_changed.connect(func(_x: float) -> void: _auto_request("ball"))
	_ball_height.value_changed.connect(func(_x: float) -> void: _auto_request("ball"))
	_lbl(v, "Lancamentos (sujeito -> alvo)")
	var r := _row(v)
	_btn(r, "Reta", func() -> void: _ball_launch(1.0))
	_btn(r, "Super (x1.6)", func() -> void: _ball_launch(1.6))
	_btn(r, "Lenta (x0.5)", func() -> void: _ball_launch(0.5))
	_btn(r, "Curva", func() -> void: _ball_launch(1.0, Vector3(0, 0, 14.0)))
	_btn(r, "Lob (arco)", func() -> void: _ball_launch(0.8, Vector3.ZERO, 0.45))
	_lbl(v, "Fisica / estados")
	var r2 := _row(v)
	_btn_play(r2, "Soltar do alto", func() -> void:
		if _ball != null:
			_ball.call("drop_at", _subject.global_position + Vector3(2.0, _ball_height.value, 0.0))
	)
	_btn(r2, "Quicar (hit)", func() -> void:
		if _ball != null:
			_ball.call("bounce_off_hit", _dummy.global_position + Vector3(-0.6, 1.0, 0), Vector3(-12, 0, 0), _dummy)
	)
	_btn(r2, "Bloqueio", func() -> void:
		if _ball != null:
			_ball.call("block_off_hit", _dummy.global_position + Vector3(-0.6, 1.0, 0), Vector3(-12, 0, 0), _dummy)
	)
	_btn(r2, "Deflect (parry)", func() -> void:
		if _ball != null:
			_ball.call("deflect_parry", _dummy, Vector3(14, 3, 0), 8.0)
	)
	_btn(r2, "Entregar ao sujeito", func() -> void:
		if _ball != null:
			_x.give_ball(_subject)
	)
	_btn(r2, "Reset bola", func() -> void:
		if _ball != null:
			_ball.call("reset_to_spawn")
	)
	_btn(r2, "Congelar", func() -> void:
		if _ball != null:
			_ball.linear_velocity = Vector3.ZERO
			_ball.angular_velocity = Vector3.ZERO
			_ball.freeze = not _ball.freeze
	)
	_lbl(v, "Smear / FX da bola")
	var r3 := _row(v)
	_btn(r3, "Burst FX", func() -> void:
		var m := _ball_mesh()
		if m != null:
			_SmearFX.apply_ball_burst_fx(m, Vector3(1, 0, 0), _ball_speed.value, Color(1.0, 0.541, 0.239), Color(1.0, 0.78, 0.35), game)
	)
	_btn(r3, "Afterimage", func() -> void:
		var m := _ball_mesh()
		if m != null:
			_SmearFX.spawn_ball_afterimage(m, Vector3(-1, 0, 0), Color(1.0, 0.541, 0.239), 0.4, 1.3, Color(1.0, 0.78, 0.35), game)
	)
	_lbl(v, "BOLA FX - 15 extras (trail/anel/afterimage valem no proximo arremesso)")
	var fxc = load("res://scripts/fx/ball_fx_config.gd")
	for i in range(1, 16):
		var cb := _check(v, "%d. %s" % [i, str(fxc.NAMES[i])], bool(fxc.enabled(i)))
		_fx_checks.append(cb)
		cb.toggled.connect(func(on: bool) -> void:
			fxc.set_enabled(i, on)
			_auto_request("ball")
		)
	_lbl(v, "Testes dos extras")
	var r5 := _row(v)
	_btn_play(r5, "Inimigo em mim (15)", func() -> void:
		if _ball == null:
			return
		var from: Vector3 = _dummy.global_position + Vector3(-0.8, 1.2, 0.0)
		var dir: Vector3 = (_subject.global_position + Vector3(0, 1.0, 0) - from).normalized()
		_ball.call("launch", from, dir * _ball_speed.value, _dummy, int(_dummy.get("team")), 10.0)
	)
	_btn(r5, "Especial cheio (13)", func() -> void:
		_subject.set("special_points", 4)
		if _ball != null:
			_x.give_ball(_subject)
	)
	_btn_play(r5, "Lob alto (12/14)", func() -> void:
		if _ball != null:
			_ball.call("launch", _subject.global_position + Vector3(0.8, 1.2, 0.0), Vector3(6.0, 9.5, 0.0), _subject, int(_subject.get("team")), 10.0)
	)
	_btn_play(r5, "Quiques (7/10/11)", func() -> void:
		if _ball != null:
			_ball.call("drop_at", _subject.global_position + Vector3(0.0, 5.0, 3.0))
	)
	_lbl(v, "Skin da bola")
	var r4 := _row(v, 3)
	var skins := {"Laranja": Color("#ff8a3d"), "Verde": Color("#52d17a"), "Azul": Color("#4aa8ff"), "Dourada": Color("#f2c24b"), "Rosa": Color("#ff5fa8")}
	for k in skins:
		_btn(r4, k, func() -> void:
			if _ball != null:
				_ball.call("set_ball_skin", skins[k])
		)
	return t[0]


# ---------------------------------------------------------------- aba DEBUG

func _tab_debug() -> Control:
	var t := _scroll_tab("DEBUG")
	var v: VBoxContainer = t[1]
	_time_slider = _slider(v, "Escala de tempo global (slow-mo)", 0.05, 2.0, 1.0)
	_time_slider.value_changed.connect(func(val: float) -> void: Engine.time_scale = val)
	var rt := _row(v, 4)
	for s in [0.1, 0.25, 0.5, 1.0]:
		_btn(rt, "x%s" % str(s), func() -> void: _time_slider.value = s)
	_free_cam_check = _check(v, "Camera livre", true)
	_god_check = _check(v, "Invencivel (HP sempre cheio)", true)
	_freeze_check = _check(v, "Jogadores ativos (IA/fisica ligadas)", false)
	_freeze_check.toggled.connect(func(on: bool) -> void:
		for p in _frozen_players:
			if is_instance_valid(p):
				p.set_physics_process(on)
		game.set("time_left", 99999.0)
		_set_status("IA/fisica dos jogadores: %s" % ("ligadas" if on else "congeladas"))
	)
	_hud_check = _check(v, "Mostrar HUD da partida", false)
	_hud_check.toggled.connect(func(on: bool) -> void:
		if game.get("hud_root") != null:
			game.hud_root.visible = on
	)
	if game.get("hud_root") != null:
		game.hud_root.visible = false

	_lbl(v, "Sujeito")
	var r := _row(v)
	_btn(r, "HP cheio", func() -> void: _subject.hp = 100.0)
	_btn(r, "HP 20%", func() -> void: _subject.hp = 20.0)
	_btn(r, "Dano 25", func() -> void: _subject.call("take_damage", 25.0, _dummy, _ball))
	_btn(r, "KO", func() -> void: _subject.call("knock_out", Vector3(-6, 3, 0)))
	_btn(r, "Reviver", func() -> void:
		_subject.call("reset_for_match", Vector3(-4, 0, 0))
		_subject.set_physics_process(_freeze_check.button_pressed)
		_refresh_clips()
	)
	_btn(r, "Dar bola", func() -> void:
		if _ball != null:
			_x.give_ball(_subject)
	)
	_lbl(v, "Camera / tempo / tela")
	var r2 := _row(v, 3)
	for k in CAM_EVENTS:
		_btn(r2, k, func() -> void:
			game.call("on_camera_event", k, 1.0, {"position": _subject.global_position})
		)
	var r3 := _row(v)
	_btn(r3, "Hitstop 6", func() -> void: game.call("_start_hitstop", 6))
	_btn(r3, "Hitstop 14", func() -> void: game.call("_start_hitstop", 14, 4))
	_btn(r3, "Anunciar", func() -> void: game.call("_announce", "TESTE DO LAB", 1.2))
	_btn(r3, "Num. de dano", func() -> void: game.call("spawn_damage_number", _dummy, 27.0, _ball))
	_btn(r3, "Morte subita", func() -> void: game.call("_begin_sudden_death"))
	_lbl(v, "Audio (SFX)")
	_sfx_pick = OptionButton.new()
	var audio = game.get("audio")
	var names: Array = []
	if audio != null:
		names = audio.get("_variants").keys()
		names.sort()
	for n in names:
		_sfx_pick.add_item(String(n))
	v.add_child(_sfx_pick)
	var r4 := _row(v)
	_btn(r4, "Tocar SFX", func() -> void:
		if _sfx_pick.item_count > 0:
			game.call("play_sfx", _sfx_pick.get_item_text(_sfx_pick.selected), -1.0, _subject.global_position)
	)
	_btn(r4, "Tocar x5 (variantes)", func() -> void:
		if _sfx_pick.item_count > 0:
			for i in range(5):
				game.call("play_sfx", _sfx_pick.get_item_text(_sfx_pick.selected), -1.0, _subject.global_position)
				await get_tree().create_timer(0.35, true, false, true).timeout
	)
	_lbl(v, "Partida")
	var r5 := _row(v)
	_btn(r5, "Vencer (time 0)", func() -> void: game.call("_end_match", 0, "lab"))
	_btn(r5, "Perder (time 1)", func() -> void: game.call("_end_match", 1, "lab"))
	_btn(r5, "Reiniciar partida", func() -> void:
		Engine.time_scale = 1.0
		close()
		game.call("start_match")
	)
	_btn(r5, "Voltar ao menu", func() -> void:
		Engine.time_scale = 1.0
		close()
		if game.has_method("return_to_menu"):
			game.call("return_to_menu")
	)
	return t[0]


# ---------------------------------------------------------------- aba ACOES (mapeamento do jogo)

func _char_id() -> String:
	return String(_subject.get("_character_id"))


func _tab_actions() -> Control:
	var root := VBoxContainer.new()
	root.name = "ACOES"
	root.add_theme_constant_override("separation", 6)
	var t := _scroll_tab("scroll")
	t[0].size_flags_vertical = Control.SIZE_EXPAND_FILL
	root.add_child(t[0])
	var v: VBoxContainer = t[1]
	_lbl(v, "Define o que vale NO JOGO NORMAL para o personagem selecionado (aba PERS. troca o personagem).")

	_section(v, "Acao e clipe")
	_act_pick = OptionButton.new()
	_act_pick.custom_minimum_size = Vector2(0, 32)
	for k in _Overrides.ACTIONS:
		_act_pick.add_item(String(_Overrides.LABELS[k]))
	_act_pick.item_selected.connect(func(_i: int) -> void:
		_load_action()
		_auto_request("act")
	)
	v.add_child(_act_pick)
	_clip_pick = OptionButton.new()
	_clip_pick.custom_minimum_size = Vector2(0, 32)
	_clip_pick.item_selected.connect(func(_i: int) -> void:
		_on_clip_choice()
		_auto_request("act")
	)
	v.add_child(_clip_pick)

	_section(v, "Velocidade e corte")
	_act_speed = _slider(v, "Velocidade de play", 0.1, 6.0, 1.0, 0.05)
	_act_start = _slider(v, "Inicio (s) - corta o comeco", 0.0, 1.0, 0.0, 0.01)
	_act_end = _slider(v, "Fim (s) - corta o final", 0.0, 1.0, 1.0, 0.01)
	_act_info = Label.new()
	_act_info.add_theme_font_size_override("font_size", 12)
	_act_info.add_theme_color_override("font_color", Color("#9fb4bd"))
	_act_info.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	v.add_child(_act_info)
	for sl in [_act_speed, _act_start, _act_end]:
		sl.value_changed.connect(func(_val: float) -> void:
			_refresh_act_info()
			_auto_request("act")
		)

	_section(v, "Efeitos visuais ao iniciar esta acao")
	_lbl(v, "Disparam sozinhos no jogo toda vez que o personagem entra nesta acao.")
	_fx_dir_pick = OptionButton.new()
	_fx_dir_pick.custom_minimum_size = Vector2(0, 32)
	for n in ["Direcao: frente do personagem", "Direcao: tras", "Direcao: lado"]:
		_fx_dir_pick.add_item(n)
	v.add_child(_fx_dir_pick)
	_fx_ui.clear()
	for def in [["echo_out", "Echo de partida (fatias na origem)", 1.2, 0.40], ["echo_in", "Echo de chegada (corpo rematerializa)", 1.15, 0.25]]:
		var key: String = def[0]
		var sp := Control.new()
		sp.custom_minimum_size = Vector2(0, 4)
		v.add_child(sp)
		var cb := _check(v, String(def[1]), false)
		var st := _slider(v, "Forca", 0.2, 2.5, float(def[2]), 0.05)
		var du := _slider(v, "Duracao (s)", 0.1, 1.5, float(def[3]), 0.05)
		_fx_ui[key] = {"on": cb, "str": st, "dur": du}

	_section(v, "Echo da esquiva (global)")
	var echo_on := _check(v, "Esquiva usa echo (partida + chegada)", _Overrides.echo_enabled())
	echo_on.toggled.connect(func(on: bool) -> void: _Overrides.set_echo_enabled(on))
	var echo_dur := _slider(v, "Duracao do echo (multiplicador)", 0.3, 4.0, _Overrides.echo_duration_mult(), 0.05)
	echo_dur.value_changed.connect(func(val: float) -> void: _Overrides.set_echo_duration_mult(val))

	# Botoes fixos embaixo (sempre visiveis, fora da rolagem).
	var bar := _row(root)
	_btn(bar, "Testar", _test_action)
	_btn(bar, "Salvar no jogo", _save_action)
	_btn(bar, "Padrao desta acao", _reset_action)
	_btn(bar, "Padrao do personagem", _reset_character_actions)
	_load_action.call_deferred()
	return root


func _act_key() -> String:
	return String(_Overrides.ACTIONS[maxi(_act_pick.selected, 0)])


func _refresh_action_clips() -> void:
	if _clip_pick == null:
		return
	_clip_pick.clear()
	_act_clips.clear()
	var ap := _ap()
	if ap == null:
		return
	var names: Array = Array(ap.get_animation_list())
	names.sort()
	_clip_pick.add_item("(nenhum)")
	_act_clips.append("")
	for n in names:
		var short := String(n).get_slice("|", 2)
		var label := String(CLIP_LABELS.get(short.right(2), ""))
		_clip_pick.add_item(short + ("  - " + label if label != "" else ""))
		_act_clips.append(String(n))


func _load_action() -> void:
	if _act_pick == null or _subject == null:
		return
	_refresh_action_clips()
	var b: Dictionary = _subject.call("get_anim_binding", _act_key())
	_act_loading = true
	if b.is_empty():
		_act_info.text = "Este personagem nao tem esta acao (use outro personagem ou o Mummy)."
		if _clip_pick.item_count > 0:
			_clip_pick.select(0)
		_act_loading = false
		_load_fx_ui()
		return
	var idx := _act_clips.find(String(b.get("clip", "")))
	if _clip_pick.item_count > 0:
		_clip_pick.select(maxi(idx, 0))
	_act_speed.value = float(b.get("speed", 1.0))
	_set_act_range(String(b.get("clip", "")))
	_act_start.value = float(b.get("start", 0.0))
	var e := float(b.get("end", -1.0))
	_act_end.value = _act_end.max_value if e < 0.0 else e
	_act_loading = false
	_refresh_act_info()
	_load_fx_ui()


func _set_act_range(clip: String) -> void:
	var ap := _ap()
	var length := 1.0
	if ap != null and clip != "" and ap.has_animation(clip):
		length = maxf(ap.get_animation(clip).length, 0.05)
	_act_start.max_value = length
	_act_end.max_value = length


func _on_clip_choice() -> void:
	if _act_loading:
		return
	var clip := _selected_clip()
	_set_act_range(clip)
	_act_start.value = 0.0
	_act_end.value = _act_end.max_value
	_refresh_act_info()


func _selected_clip() -> String:
	var i := _clip_pick.selected
	return String(_act_clips[i]) if i >= 0 and i < _act_clips.size() else ""


func _act_values() -> Dictionary:
	var clip := _selected_clip()
	var full: bool = _act_end.value >= _act_end.max_value - 0.005
	return {"clip": clip, "speed": _act_speed.value, "start": _act_start.value, "end": -1.0 if full else _act_end.value}


func _refresh_act_info() -> void:
	if _act_info == null or _act_loading:
		return
	var v := _act_values()
	var end_t: float = _act_end.max_value if float(v["end"]) < 0.0 else float(v["end"])
	var dur := maxf(end_t - float(v["start"]), 0.0) / maxf(float(v["speed"]), 0.05)
	_act_info.text = "Trecho %.2fs a %.2fs  |  vel %.2fx  |  dura %.2fs no jogo" % [float(v["start"]), end_t, float(v["speed"]), dur]


func _fx_values() -> Dictionary:
	var d := {"dir": maxi(_fx_dir_pick.selected, 0)}
	for key in _fx_ui:
		var u: Dictionary = _fx_ui[key]
		d[key + "_on"] = u["on"].button_pressed
		d[key + "_str"] = u["str"].value
		d[key + "_dur"] = u["dur"].value
	return d


func _load_fx_ui() -> void:
	if _fx_dir_pick == null or _subject == null:
		return
	var fx: Dictionary = _Overrides.get_fx(_char_id(), _act_key())
	_fx_dir_pick.select(int(fx.get("dir", 0)))
	for key in _fx_ui:
		var u: Dictionary = _fx_ui[key]
		u["on"].set_pressed_no_signal(bool(fx.get(key + "_on", false)))
		u["str"].value = float(fx.get(key + "_str", u["str"].value))
		u["dur"].value = float(fx.get(key + "_dur", u["dur"].value))


func _test_action() -> void:
	_last_kind = "act"
	var ap := _ap()
	var v := _act_values()
	var fx := _fx_values()
	if _Overrides.fx_any_on(fx):
		_subject.call("play_action_fx", fx)
	if ap == null or String(v["clip"]) == "" or not ap.has_animation(String(v["clip"])):
		_set_status("Efeitos testados. Escolha um clipe para testar a animacao.")
		return
	_subject.set("_mummy_audit", true)
	_subject.set("_mummy_anim", "")
	var a := ap.get_animation(String(v["clip"]))
	var loop := _act_key() in ["idle", "walk", "run", "sprint"]
	a.loop_mode = Animation.LOOP_LINEAR if loop else Animation.LOOP_NONE
	ap.speed_scale = float(v["speed"])
	ap.play(String(v["clip"]))
	ap.seek(float(v["start"]), true)
	_test_trim = {"clip": String(v["clip"]), "start": float(v["start"]), "end": float(v["end"]), "loop": loop}
	_pause_check.set_pressed_no_signal(false)
	_set_status("Testando: %s" % _act_info.text)


func _enforce_test_trim() -> void:
	if _test_trim.is_empty():
		return
	var ap := _ap()
	if ap == null or ap.current_animation != String(_test_trim["clip"]):
		return
	var e := float(_test_trim["end"])
	if e > 0.0 and ap.current_animation_position >= e:
		if bool(_test_trim["loop"]):
			ap.seek(float(_test_trim["start"]), true)
		elif ap.is_playing():
			ap.pause()


func _reload_character_players() -> void:
	var id := _char_id()
	for p in game.get("players"):
		if is_instance_valid(p) and String(p.get("_character_id")) == id:
			p.call("reload_character_visual")
	_subject.set("_mummy_audit", false)
	_test_trim = {}
	_refresh_clips()
	_load_action()


func _save_action() -> void:
	var v := _act_values()
	var msgs: Array = []
	if String(v["clip"]) != "" and not _subject.call("get_anim_binding", _act_key()).is_empty():
		_Overrides.set_override(_char_id(), _act_key(), String(v["clip"]), float(v["speed"]), float(v["start"]), float(v["end"]))
		msgs.append(_act_info.text)
	var fx := _fx_values()
	if _Overrides.fx_any_on(fx):
		_Overrides.set_fx(_char_id(), _act_key(), fx)
		msgs.append("efeitos salvos")
	else:
		_Overrides.clear_fx(_char_id(), _act_key())
	if msgs.is_empty():
		_set_status("Nada para salvar: escolha um clipe ou ligue um efeito.")
		return
	_reload_character_players()
	_set_status("Salvo em %s / %s: %s" % [_char_id(), _act_pick.get_item_text(_act_pick.selected), "; ".join(msgs)])


func _reset_action() -> void:
	_Overrides.clear_override(_char_id(), _act_key())
	_Overrides.clear_fx(_char_id(), _act_key())
	_reload_character_players()
	_set_status("Acao voltou ao padrao.")


func _reset_character_actions() -> void:
	_Overrides.clear_character(_char_id())
	_reload_character_players()
	_set_status("Todas as acoes de %s voltaram ao padrao." % _char_id())
