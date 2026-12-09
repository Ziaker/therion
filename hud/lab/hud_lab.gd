class_name HudLab
extends CanvasLayer

## Functional HUD Lab. Presentation uses controlled synthetic snapshots and the
## exact production theme scenes; Gameplay Integration reads the real match.

signal closed

const HudControllerScript = preload("res://hud/core/hud_controller.gd")

var game: Node = null
var production: HudController = null

var root: Control
var background: ColorRect
var preview_host: Control
var preview: HudController
var panel: PanelContainer
var status_label: Label

var _hp: Array = [[84.0, 100.0, 62.0], [100.0, 76.0, 48.0]]
var _active := 0
var _ia_mode := false
var _held := true
var _charges := 2
var _time := 138.0
var _scenario := "neutral"
var _mode := "presentation"
var _theme := "panel"
var _pass_receiver := -1
var _freeze := false
var _animate_hp := true
var _resolution_index := 1
var _controls_visible := true
var _status_text := "Pronto."

var _hp_sliders: Array = []
var _hp_values: Array = []
var _active_option: OptionButton
var _held_check: CheckBox
var _charges_spin: SpinBox
var _time_slider: HSlider
var _time_value: Label
var _freeze_check: CheckBox
var _animate_check: CheckBox
var _theme_buttons: Dictionary = {}
var _mode_buttons: Dictionary = {}
var _scenario_buttons: Dictionary = {}
var _original_check: CheckBox
var _gameplay_buttons: Array = []
var _presentation_controls: Array = []
var _presentation_box: VBoxContainer
var _preview_ready := false
var _capture_busy := false
var _snapshot_seq := 0


func _ready() -> void:
	layer = 35
	process_mode = Node.PROCESS_MODE_ALWAYS
	_build_ui()
	_preview_ready = true
	_theme = String(production.theme_id) if production != null else "panel"
	preview.begin_preview()
	preview.persist_enabled = false
	preview.handle_hotkeys = false
	preview.apply_theme(_theme, false)
	_preview_ready = false
	_apply_preview(true)
	if game != null and int(game.match_state) == 1:
		_set_mode("gameplay")
	else:
		_set_mode("presentation")
	_update_theme_buttons()


func _build_ui() -> void:
	root = Control.new()
	root.name = "HudLabRoot"
	root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(root)

	background = ColorRect.new()
	background.color = Color("#1a2526")
	background.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	background.mouse_filter = Control.MOUSE_FILTER_STOP
	root.add_child(background)

	preview_host = Control.new()
	preview_host.name = "PreviewHost"
	preview_host.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	preview_host.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(preview_host)

	preview = HudControllerScript.new()
	preview.game = null
	preview_host.add_child(preview)
	preview.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)

	panel = PanelContainer.new()
	panel.position = Vector2(16, 16)
	panel.custom_minimum_size = Vector2(430, 858)
	panel.mouse_filter = Control.MOUSE_FILTER_STOP
	var style := StyleBoxFlat.new()
	style.bg_color = Color(0.055, 0.067, 0.070, 0.96)
	style.border_color = Color("#50584f")
	style.border_width_left = 1
	style.border_width_top = 1
	style.border_width_right = 1
	style.border_width_bottom = 1
	style.content_margin_left = 10
	style.content_margin_top = 10
	style.content_margin_right = 10
	style.content_margin_bottom = 10
	panel.add_theme_stylebox_override("panel", style)
	root.add_child(panel)

	var scroll := ScrollContainer.new()
	scroll.custom_minimum_size = Vector2(408, 836)
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	panel.add_child(scroll)
	var v := VBoxContainer.new()
	v.custom_minimum_size = Vector2(392, 0)
	v.add_theme_constant_override("separation", 6)
	scroll.add_child(v)

	v.add_child(_label("HUD LAB / V2", 20, Color("#f6d94f"), 0))
	v.add_child(_label("Dados sintéticos no Presentation Test. Dados reais no Gameplay Integration.", 11, Color("#a5aaa6"), 0))
	v.add_child(_label("F5 troca tema · F6 abre/fecha o laboratório", 9, Color("#8b9185"), 0))
	v.add_child(_label("Câmera: F1 dinâmica/baseline · F2 perfil · F3 lab", 9, Color("#8b9185"), 0))

	var modes := HBoxContainer.new()
	modes.add_theme_constant_override("separation", 4)
	var group := ButtonGroup.new()
	for spec in [["presentation", "Presentation Test"], ["gameplay", "Gameplay Integration"]]:
		var b := _toggle(spec[1], group, spec[0] == "presentation")
		b.pressed.connect(func(): _set_mode(spec[0]))
		modes.add_child(b)
		_mode_buttons[spec[0]] = b
	v.add_child(modes)

	v.add_child(_label("TEMA", 10, Color("#b2b5a7"), 0))
	var themes := HBoxContainer.new()
	themes.add_theme_constant_override("separation", 4)
	var theme_group := ButtonGroup.new()
	for spec in [["panel", "Panel Break"], ["zine", "Print League"], ["hyper", "Hyper Ink"]]:
		var b := _toggle(spec[1], theme_group, spec[0] == "panel")
		b.pressed.connect(func(): _choose_theme(spec[0]))
		themes.add_child(b)
		_theme_buttons[spec[0]] = b
	v.add_child(themes)

	_presentation_box = VBoxContainer.new()
	_presentation_box.add_theme_constant_override("separation", 6)
	v.add_child(_presentation_box)

	_presentation_box.add_child(_label("ESTADO / EVENTO", 10, Color("#b2b5a7"), 0))
	var grid := GridContainer.new()
	grid.columns = 3
	grid.add_theme_constant_override("h_separation", 4)
	grid.add_theme_constant_override("v_separation", 4)
	var scenario_group := ButtonGroup.new()
	var scenarios := [
		["neutral", "Partida"], ["catch", "Captura"], ["catch4", "Captura 4/4"],
		["throw", "Arremesso"], ["parry", "Tapa"], ["low", "HP crítico"],
		["ko", "KO / troca"], ["urgent", "Tempo crítico"], ["special_held", "Especial + bola"],
		["special_noheld", "Especial sem bola"], ["lethal_throw", "Dano fatal (24→10)"], ["pass", "Passe"],
		["long", "Texto longo"], ["ia", "IA vs IA"],
	]
	for spec in scenarios:
		var b := _toggle(spec[1], scenario_group, spec[0] == "neutral")
		b.pressed.connect(func(): _set_scenario(spec[0]))
		grid.add_child(b)
		_scenario_buttons[spec[0]] = b
		_presentation_controls.append(b)
	_presentation_box.add_child(grid)

	_presentation_box.add_child(_label("HP DOS SEIS INTERNOS", 10, Color("#b2b5a7"), 0))
	var hp_grid := GridContainer.new()
	hp_grid.columns = 3
	hp_grid.add_theme_constant_override("h_separation", 4)
	hp_grid.add_theme_constant_override("v_separation", 2)
	for team in range(2):
		for i in range(3):
			var row := HBoxContainer.new()
			row.add_theme_constant_override("separation", 4)
			var tag := _label(("INT %d" if team == 0 else "RIV %d") % (i + 1), 10, Color("#d1d4c7"), 0)
			tag.custom_minimum_size = Vector2(38, 0)
			row.add_child(tag)
			var slider := HSlider.new()
			slider.min_value = 0
			slider.max_value = 100
			slider.step = 1
			slider.custom_minimum_size = Vector2(72, 16)
			slider.value = _hp[team][i]
			slider.value_changed.connect(func(value: float): _on_hp_changed(team, i, value))
			row.add_child(slider)
			var value_label := _label(str(int(_hp[team][i])), 10, Color("#f6d94f"), 0)
			value_label.custom_minimum_size = Vector2(28, 0)
			row.add_child(value_label)
			hp_grid.add_child(row)
			_hp_sliders.append(slider)
			_hp_values.append(value_label)
			_presentation_controls.append(slider)
	_presentation_box.add_child(hp_grid)

	var active_row := HBoxContainer.new()
	active_row.add_theme_constant_override("separation", 6)
	active_row.add_child(_label("1P", 10, Color("#d1d4c7"), 0))
	_active_option = OptionButton.new()
	_active_option.add_item("INTERNO 01", 0)
	_active_option.add_item("INTERNO 02", 1)
	_active_option.add_item("INTERNO 03", 2)
	_active_option.add_item("IA vs IA", 3)
	_active_option.select(0)
	_active_option.item_selected.connect(func(index: int):
		_ia_mode = index == 3
		_active = 0 if _ia_mode else index
		_apply_preview(true)
	)
	active_row.add_child(_active_option)
	_held_check = CheckBox.new()
	_held_check.text = "Posse"
	_held_check.button_pressed = true
	_held_check.toggled.connect(func(value: bool):
		_held = value
		_apply_preview(true)
	)
	active_row.add_child(_held_check)
	active_row.add_child(_label("Cargas", 10, Color("#d1d4c7"), 0))
	_charges_spin = SpinBox.new()
	_charges_spin.min_value = 0
	_charges_spin.max_value = 4
	_charges_spin.step = 1
	_charges_spin.value = _charges
	_charges_spin.custom_minimum_size = Vector2(62, 0)
	_charges_spin.value_changed.connect(func(value: float):
		_charges = int(value)
		_apply_preview(true)
	)
	active_row.add_child(_charges_spin)
	_presentation_box.add_child(active_row)
	_presentation_controls.append(_active_option)
	_presentation_controls.append(_held_check)
	_presentation_controls.append(_charges_spin)

	var time_row := HBoxContainer.new()
	time_row.add_theme_constant_override("separation", 6)
	time_row.add_child(_label("Tempo", 10, Color("#d1d4c7"), 0))
	_time_slider = HSlider.new()
	_time_slider.min_value = 0
	_time_slider.max_value = 180
	_time_slider.step = 1
	_time_slider.value = _time
	_time_slider.custom_minimum_size = Vector2(250, 16)
	_time_slider.value_changed.connect(func(value: float):
		_time = value
		_time_value.text = _format_time(int(value))
		_apply_preview(true)
	)
	time_row.add_child(_time_slider)
	_time_value = _label(_format_time(int(_time)), 10, Color("#f6d94f"), 0)
	time_row.add_child(_time_value)
	_presentation_box.add_child(time_row)
	_presentation_controls.append(_time_slider)

	var anim_row := HBoxContainer.new()
	anim_row.add_theme_constant_override("separation", 6)
	_freeze_check = CheckBox.new()
	_freeze_check.text = "Congelar animações"
	_freeze_check.toggled.connect(func(value: bool):
		_freeze = value
		preview.set_animation_paused(value)
	)
	anim_row.add_child(_freeze_check)
	_animate_check = CheckBox.new()
	_animate_check.text = "HP 300 ms"
	_animate_check.button_pressed = true
	_animate_check.toggled.connect(func(value: bool): _animate_hp = value)
	anim_row.add_child(_animate_check)
	var replay := Button.new()
	replay.text = "Replay anúncio"
	replay.pressed.connect(_replay_announce)
	anim_row.add_child(replay)
	_presentation_box.add_child(anim_row)
	_presentation_controls.append(_freeze_check)
	_presentation_controls.append(_animate_check)
	_presentation_controls.append(replay)

	var res_row := HBoxContainer.new()
	res_row.add_theme_constant_override("separation", 6)
	res_row.add_child(_label("Resolução", 10, Color("#d1d4c7"), 0))
	var res := OptionButton.new()
	res.add_item("1280 × 720")
	res.add_item("1600 × 900")
	res.add_item("1920 × 1080")
	res.add_item("2560 × 1440")
	res.add_item("1024 × 768 (4:3)")
	res.add_item("2560 × 1080 (21:9)")
	res.select(1)
	res.item_selected.connect(func(index: int): _resolution_index = index)
	res_row.add_child(res)
	var apply := Button.new()
	apply.text = "Aplicar"
	apply.pressed.connect(_apply_resolution)
	res_row.add_child(apply)
	v.add_child(res_row)

	v.add_child(_label("CAPTURA", 10, Color("#b2b5a7"), 0))
	var cap_row := HBoxContainer.new()
	cap_row.add_theme_constant_override("separation", 4)
	for spec in [["png", "PNG"], ["seq", "Sequência"], ["iso", "HUD isolada"], ["arena", "Sobre arena"]]:
		var b := Button.new()
		b.text = spec[1]
		b.pressed.connect(func(): _capture_mode(spec[0]))
		cap_row.add_child(b)
	v.add_child(cap_row)

	v.add_child(_label("GAMEPLAY", 10, Color("#b2b5a7"), 0))
	var game_row := HBoxContainer.new()
	game_row.add_theme_constant_override("separation", 4)
	var start := Button.new()
	start.text = "Iniciar partida real"
	start.pressed.connect(func():
		if game != null and game.has_method("start_match"):
			game.start_match()
			_set_mode("gameplay")
	)
	game_row.add_child(start)
	_original_check = CheckBox.new()
	_original_check.text = "HUD original"
	_original_check.toggled.connect(_toggle_original)
	game_row.add_child(_original_check)
	v.add_child(game_row)
	_gameplay_buttons = [start, _original_check]
	status_label = _label(_status_text, 10, Color("#a5aaa6"), 0)
	status_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	status_label.custom_minimum_size = Vector2(390, 34)
	v.add_child(status_label)

	var bottom := HBoxContainer.new()
	bottom.add_theme_constant_override("separation", 6)
	var hide := CheckBox.new()
	hide.text = "Ocultar controles"
	hide.toggled.connect(func(value: bool): _set_controls_visible(not value))
	bottom.add_child(hide)
	var close := Button.new()
	close.text = "Fechar (F6)"
	close.pressed.connect(_close)
	bottom.add_child(close)
	v.add_child(bottom)

	# A compact always-visible tab if the controls are hidden.
	var tab := Button.new()
	tab.name = "LabTab"
	tab.text = "LAB"
	tab.position = Vector2(16, 16)
	tab.mouse_filter = Control.MOUSE_FILTER_STOP
	tab.pressed.connect(func(): _set_controls_visible(true))
	tab.visible = false
	root.add_child(tab)
	_tab_button = tab


var _tab_button: Button


func _label(text: String, size: int, color: Color, align: int) -> Label:
	var l := Label.new()
	l.text = text
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_color", color)
	l.horizontal_alignment = align
	return l


func _toggle(text: String, group: ButtonGroup, pressed: bool) -> Button:
	var b := Button.new()
	b.text = text
	b.toggle_mode = true
	b.button_group = group
	b.button_pressed = pressed
	b.add_theme_font_size_override("font_size", 10)
	return b


func _process(_delta: float) -> void:
	if production == null or not is_instance_valid(production):
		return
	if _mode == "gameplay" and status_label != null:
		var real_text := "Gameplay Integration: estados e eventos vêm da partida real." if game != null and int(game.match_state) == 1 else "Abra uma partida real para ver a integração."
		if status_label.text != real_text:
			status_label.text = real_text
	if _mode == "presentation" and String(production.theme_id) != String(preview.theme_id):
		preview.apply_theme(String(production.theme_id), false)
		_theme = String(production.theme_id)
		_update_theme_buttons()


func _set_mode(mode: String) -> void:
	_mode = mode
	for key in _mode_buttons.keys():
		_mode_buttons[key].button_pressed = key == mode
	var presentation := mode == "presentation"
	background.visible = presentation
	preview_host.visible = presentation
	if presentation:
		if production != null:
			_theme = String(production.theme_id)
		preview.begin_preview()
		preview.set_animation_paused(_freeze)
		preview.apply_theme(_theme, false)
		_update_theme_buttons()
		_apply_preview(true)
		if production != null:
			production.view_host.visible = false
	else:
		preview.end_preview()
		if production != null:
			production.refresh_now()
			production.apply_visibility_from_state()
		_set_original(false)
		if status_label != null:
			status_label.text = "Gameplay Integration: estados e eventos vêm da partida real." if game != null and game.match_state == 1 else "Abra uma partida real para ver a integração."
	_update_gameplay_enabled()


func _update_gameplay_enabled() -> void:
	for control in _gameplay_buttons:
		if control is Control:
			control.visible = game != null
	var presentation := _mode == "presentation"
	if _presentation_box != null:
		_presentation_box.visible = presentation
	for control in _presentation_controls:
		if control is BaseButton:
			control.disabled = not presentation
		elif control is SpinBox:
			control.editable = presentation
		elif control is Slider:
			control.editable = presentation


func _choose_theme(id: String) -> void:
	_theme = id
	if _mode == "presentation":
		preview.apply_theme(id, false)
	if production != null:
		production.apply_theme(id, true)
	_update_theme_buttons()


func _update_theme_buttons() -> void:
	var current := _theme
	if production != null:
		current = String(production.theme_id)
	for key in _theme_buttons.keys():
		_theme_buttons[key].button_pressed = key == current
	if _theme_buttons.has(current):
		_theme = current


func _on_hp_changed(team: int, index: int, value: float) -> void:
	_hp[team][index] = value
	_hp_values[team * 3 + index].text = str(int(value))
	_apply_preview(false)


func _set_scenario(id: String) -> void:
	if _mode != "presentation":
		return
	_scenario = id
	preview.preview_announce("", "", 0.0, 0.0)
	for key in _scenario_buttons.keys():
		_scenario_buttons[key].button_pressed = key == id
	_hp = [[84.0, 100.0, 62.0], [100.0, 76.0, 48.0]]
	_active = 0
	_ia_mode = false
	_held = true
	_charges = 2
	_time = 138.0
	_pass_receiver = -1
	var announce_text := ""
	var announce_sub := ""
	var force_context := {}
	match id:
		"neutral":
			pass
		"catch":
			_charges = 3
			announce_text = "CATCH!"
			announce_sub = "CAPTURA · ESPECIAL 3/4"
		"catch4":
			_charges = 4
			announce_text = "CATCH!"
			announce_sub = "CAPTURA · ESPECIAL 4/4"
		"throw":
			_held = false
			_hp[1][1] = 76.0 - 24.0
			announce_text = "SMACK!"
			announce_sub = "−24 HP · RIVAL 02"
			force_context = {"label": "ARREMESSO", "big": "BOLA EM VOO", "sub": "MOUSE mira", "notice": "ATAQUE LANÇADO"}
		"parry":
			_held = false
			_charges = 1
			announce_text = "PARRY!"
			announce_sub = "REBATEU · −1 CARGA"
			force_context = {"label": "TAPA / PARRY", "big": "REBATA!", "sub": "F · 1 carga", "notice": "CONTATO CONFIRMADO"}
		"low":
			_hp[0][0] = 19.0
			_held = false
			announce_text = "DANGER!"
			announce_sub = "HP CRÍTICO"
		"ko":
			_hp[0][0] = 0.0
			_active = 1
			_held = false
			_charges = 0
			announce_text = "K.O.!"
			announce_sub = "CONTROLE TRANSFERIDO"
		"urgent":
			_time = 12.0
			announce_text = "FINAL 12!"
			announce_sub = "MAIS HP INTERNO VENCE"
		"special_held":
			_charges = 4
			_held = true
		"special_noheld":
			_charges = 4
			_held = false
		"lethal_throw":
			_hp[1][1] = 0.0
			_held = false
			announce_text = "SMACK!"
			announce_sub = "−10 HP APLICADO · RIVAL 02"
			force_context = {"label": "ARREMESSO", "big": "BOLA EM VOO", "sub": "MOUSE mira", "notice": "ATAQUE LANÇADO"}
		"pass":
			_held = false
			_pass_receiver = 1
			announce_text = "PASSE!"
			announce_sub = "RECEBIDO · INTERNO 02"
		"long":
			_held = false
			announce_text = "AGUARDE!"
			announce_sub = "TESTE DE TEXTO LONGO · NÃO CORTAR"
			force_context = {"label": "SEM POSSE", "big": "PEGUE A BOLA", "sub": "RMB captura · F tapa · aguarde a reposição", "notice": "BOLA EM REPOSIÇÃO · AGUARDE"}
		"ia":
			_ia_mode = true
			_active = 0
			if _active_option != null:
				_active_option.select(3)
			_apply_preview(true)
			return
	if _active_option != null:
		_active_option.select(3 if _ia_mode else clampi(_active, 0, 2))
	if _held_check != null:
		_held_check.set_pressed_no_signal(_held)
	if _charges_spin != null:
		_charges_spin.set_value_no_signal(_charges)
	if _time_slider != null:
		_time_slider.set_value_no_signal(_time)
	if _time_value != null:
		_time_value.text = _format_time(int(_time))
	_sync_hp_controls()
	_apply_preview(true)
	if not force_context.is_empty():
		preview.preview_context(force_context["label"], force_context["big"], force_context["sub"], force_context["notice"], _charges >= 4 and _held)
	else:
		preview.preview_clear_context()
	if announce_text.is_empty():
		preview.preview_announce("", "", 0.0, 0.0)
	else:
		preview.preview_announce(announce_text, announce_sub, 1.0, 999.0 if _freeze else 1.3)
		if _freeze:
			preview.set_animation_paused(true)


func _sync_hp_controls() -> void:
	for team in range(2):
		for i in range(3):
			var idx := team * 3 + i
			if idx < _hp_sliders.size():
				_hp_sliders[idx].set_value_no_signal(_hp[team][i])
				_hp_values[idx].text = str(int(_hp[team][i]))


func _apply_preview(immediate: bool) -> void:
	if _mode != "presentation":
		return
	if not _preview_ready and preview == null:
		return
	var snap := _build_snapshot()
	preview.set_preview_snapshot(snap, immediate or not _animate_hp)
	var balls: Dictionary = snap.get("balls", {})
	status_label.text = "Snapshot sintético (%s) · bolas config %d · livres %d · voo %d · mão %d · consumidas %d." % [
		_scenario, int(balls.get("configured", 6)), int(balls.get("pickable", 0)),
		int(balls.get("flying", 0)), int(balls.get("held", 0)), int(balls.get("consumed", 0)),
	]


func _build_snapshot() -> Dictionary:
	_snapshot_seq += 1
	var players: Array = []
	var teams: Array = [
		{"alive": 0, "count": 3, "hp_total": 0.0, "hp_max_total": 300.0},
		{"alive": 0, "count": 3, "hp_total": 0.0, "hp_max_total": 300.0},
	]
	for team in range(2):
		for i in range(3):
			var hp: float = _hp[team][i]
			var alive := hp > 0.0
			var special := _charges if team == 0 and i == _active and not _ia_mode else (0 if not alive else 2)
			players.append({
				"present": true,
				"id": "inner_%d_%d" % [team, i],
				"team": team,
				"role": "inner",
				"index": i,
				"display_name": ("INTERNO %02d" if team == 0 else "RIVAL %02d") % (i + 1),
				"hp": hp,
				"hp_max": 100.0,
				"hp_ratio": clampf(hp / 100.0, 0.0, 1.0),
				"alive": alive,
				"ko": not alive,
				"has_ball": team == 0 and not _ia_mode and alive and (
					(_held and i == _active) or (_pass_receiver >= 0 and i == _pass_receiver)),
				"special": special,
				"special_max": 4,
				"throw_phase": 0,
				"is_human": team == 0 and i == _active and not _ia_mode and alive,
				"catch_timer": 0.0,
				"parry_timer": 0.0,
				"catch_cd": 0.0,
				"parry_cd": 0.0,
				"throw_cd": 0.0,
			})
			if alive:
				teams[team]["alive"] += 1
				teams[team]["hp_total"] += hp
		for i in range(3):
			players.append({
				"present": true,
				"id": "outer_%d_%d" % [team, i],
				"team": team,
				"role": "outer",
				"index": i,
				"display_name": "APOIO %02d" % (i + 1),
				"hp": 0.0,
				"hp_max": 0.0,
				"hp_ratio": 0.0,
				"alive": true,
				"ko": false,
				"has_ball": false,
				"special": 0,
				"special_max": 4,
				"throw_phase": 0,
				"is_human": false,
				"catch_timer": 0.0,
				"parry_timer": 0.0,
				"catch_cd": 0.0,
				"parry_cd": 0.0,
				"throw_cd": 0.0,
			})
	var controlled := ""
	if not _ia_mode and _active >= 0 and _hp[0][_active] > 0.0:
		controlled = "inner_0_%d" % _active
	var focus := controlled if controlled != "" else "inner_0_0"
	var held_count := 0
	if controlled != "" and _held:
		held_count = 1
	elif _pass_receiver >= 0 and _hp[0][_pass_receiver] > 0.0:
		held_count = 1
	var balls := {
		"configured": 6,
		"pickable": 6 - held_count,
		"flying": 0,
		"held": held_count,
		"consumed": 0,
		"in_world": 6,
	}
	var snap := {
		"match_id": 9000,
		"state": "PLAYING",
		"state_int": 1,
		"time_left": _time,
		"time_ceil": int(ceil(_time)),
		"time_critical": int(ceil(_time)) <= 15,
		"mode": "1P" if controlled != "" else "IA_VS_IA",
		"controlled_id": controlled,
		"camera_focus_id": focus,
		"observed_id": "" if controlled != "" else focus,
		"players": players,
		"teams": teams,
		"balls": balls,
		"parry_ready": false,
		"ball_count_configured": 6,
		"paused": false,
		"state_key": "preview|%d|%s|%s|%d" % [_snapshot_seq, controlled, str(_hp), int(_time)],
	}
	return snap


func _replay_announce() -> void:
	var text: String = String(preview.announce.get("text", ""))
	var sub: String = String(preview.announce.get("sub", ""))
	if text.is_empty():
		text = "CATCH!"
		sub = "CAPTURA · ESPECIAL 3/4"
	preview.set_animation_paused(false)
	preview.preview_announce(text, sub, 0.0, 1.3)


func _apply_resolution() -> void:
	var sizes := [Vector2i(1280, 720), Vector2i(1600, 900), Vector2i(1920, 1080),
		Vector2i(2560, 1440), Vector2i(1024, 768), Vector2i(2560, 1080)]
	var s: Vector2i = sizes[clampi(_resolution_index, 0, sizes.size() - 1)]
	DisplayServer.window_set_size(s)
	var screen := DisplayServer.screen_get_size()
	DisplayServer.window_set_position((screen - s) / 2)
	status_label.text = "Resolução solicitada: %d × %d." % [s.x, s.y]


func _capture_mode(mode: String) -> void:
	if _capture_busy:
		return
	_capture_busy = true
	_set_controls_visible(false)
	if _tab_button != null:
		_tab_button.visible = false
	background.visible = _mode == "presentation"
	await get_tree().process_frame
	match mode:
		"png":
			await _capture_one("hud_%s_%s" % [_theme, _scenario])
		"seq":
			for i in range(8):
				await _capture_one("hud_%s_%s_seq_%02d" % [_theme, _scenario, i])
				await get_tree().create_timer(0.12).timeout
		"iso":
			if _mode == "presentation":
				await _capture_one("hud_%s_%s_iso" % [_theme, _scenario])
			else:
				await _capture_gameplay(true)
		"arena":
			if _mode == "presentation":
				await _capture_one("hud_%s_%s_presentation" % [_theme, _scenario])
			else:
				await _capture_gameplay(false)
	_set_controls_visible(true)
	_capture_busy = false


func _capture_one(tag: String) -> void:
	await RenderingServer.frame_post_draw
	var dir := ProjectSettings.globalize_path("res://captures/hud_lab")
	DirAccess.make_dir_recursive_absolute(dir)
	var path := "res://captures/hud_lab/%s.png" % tag
	var img := get_viewport().get_texture().get_image()
	var err := img.save_png(path)
	print("HUD_LAB_CAPTURE path=%s size=%dx%d err=%d" % [path, img.get_width(), img.get_height(), err])
	if status_label != null:
		status_label.text = "Captura: %s" % path


func _capture_gameplay(isolated: bool) -> void:
	if game == null:
		return
	var arena: Node3D = game.get_node_or_null("BlockoutArena") as Node3D
	var atmo: Node3D = game.get("_atmo") as Node3D
	var reticle: Node3D = game.get("reticle") as Node3D
	var cam: Camera3D = game.get("camera") as Camera3D
	var arena_was := arena.visible if arena != null else false
	var atmo_was := atmo.visible if atmo != null else false
	var reticle_was := reticle.visible if reticle != null else false
	var cull_was := cam.cull_mask if cam != null else 0
	var hidden: Array = []
	if isolated:
		if cam != null: cam.cull_mask = 0
		if arena != null: arena.visible = false
		if atmo != null: atmo.visible = false
		if reticle != null: reticle.visible = false
		for p in game.players:
			if p is Node3D:
				hidden.append([p, p.visible])
				p.visible = false
		for b in game.balls:
			if b is Node3D:
				hidden.append([b, b.visible])
				b.visible = false
		var dash = game.get("_human_dash")
		if dash is Node3D:
			hidden.append([dash, dash.visible])
			dash.visible = false
		RenderingServer.set_default_clear_color(Color("#1a2526"))
		await get_tree().process_frame
	await _capture_one("hud_gameplay_%s_%s" % [_theme, "iso" if isolated else "arena"])
	if arena != null: arena.visible = arena_was
	if atmo != null: atmo.visible = atmo_was
	if reticle != null: reticle.visible = reticle_was
	if cam != null: cam.cull_mask = cull_was
	for entry in hidden:
		var node = entry[0]
		if is_instance_valid(node):
			node.visible = bool(entry[1])
	if isolated:
		RenderingServer.set_default_clear_color(Color("#0a1014"))


func _toggle_original(value: bool) -> void:
	_set_original(value)


func _set_original(value: bool) -> void:
	if _original_check != null and _original_check.button_pressed != value:
		_original_check.set_pressed_no_signal(value)
	if production == null:
		return
	if value:
		production.apply_theme("legacy", false)
	else:
		production.apply_theme(String(production.theme_id), false)


func _set_controls_visible(value: bool) -> void:
	_controls_visible = value
	if panel != null:
		panel.visible = value
	if _tab_button != null:
		_tab_button.visible = not value
	if not value and root != null:
		root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	elif root != null:
		root.mouse_filter = Control.MOUSE_FILTER_IGNORE


func _close() -> void:
	if production != null:
		production.apply_visibility_from_state()
	closed.emit()
	queue_free()


func _format_time(seconds: int) -> String:
	return "%d:%02d" % [seconds / 60, seconds % 60]
