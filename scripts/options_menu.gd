extends CanvasLayer
const _UserPaths = preload("res://scripts/core/user_paths.gd")

## Options screen for Dodgeball 3v3.
## All UI, persistence, preview and ball palette application live in this file.
## It only reads/writes existing game nodes and materials; it does not change gameplay rules.

const SAVE_PATH := "user://dodgeball_options.cfg"
const BALL_SCENE: PackedScene = preload("res://assets/models/ball.glb")
const FilterCatalog = preload("res://scripts/filters/filter_catalog.gd")
const FilterPreviewScript = preload("res://scripts/filters/filter_preview.gd")
const InputActionsScript = preload("res://scripts/input/input_actions.gd")

const INK := Color("#0c1216")
const PANEL := Color("#131b21")
const PANEL_LINE := Color("#2b3943")
const TEXT := Color("#e8eef2")
const MUTED := Color("#8fa0ab")
const TEAL := Color("#2f8f83")
const TEAL_LIGHT := Color("#62c4b5")
const TERRA := Color("#c65f3e")
const TERRA_LIGHT := Color("#ef9a78")
const YELLOW := Color("#ffe066")
const CREAM := Color("#f4f1de")

const BallPresets = preload("res://scripts/match/ball_presets.gd")

const BALL_COLORS := [
	{"key": "base_color", "label": "Cor base", "group": "surface", "uniform": "base_color", "default": Color(1.0, 0.541, 0.239), "preview": "ball"},
	{"key": "stripe_color", "label": "Listras", "group": "surface", "uniform": "stripe_color", "default": Color(0.957, 0.945, 0.871), "preview": "stripe"},
	{"key": "stripe_outline_color", "label": "Contorno das listras", "group": "surface", "uniform": "stripe_outline_color", "default": Color(0.12, 0.07, 0.05), "preview": "stripe_outline"},
	{"key": "ink_outline_color", "label": "Contorno da bola", "group": "surface", "uniform": "ink_outline_color", "default": Color(0.06, 0.05, 0.05), "preview": "outline"},
	{"key": "rim_color", "label": "Brilho da borda", "group": "surface", "uniform": "rim_color", "default": Color(1.0, 0.96, 0.86), "preview": "rim"},
	{"key": "charge_color", "label": "Carga", "group": "surface", "uniform": "charge_color", "default": Color(1.0, 0.98, 0.92), "preview": "charge"},
	{"key": "charge_core_color", "label": "Núcleo da carga", "group": "surface", "uniform": "charge_core_color", "default": Color(1.0, 1.0, 0.98), "preview": "charge_core"},
	{"key": "hit_flash_color", "label": "Flash de impacto", "group": "surface", "uniform": "hit_flash_color", "default": Color(1.0, 1.0, 1.0), "preview": "flash"},

	{"key": "smear_light", "label": "Smear claro", "group": "shader", "uniform": "smear_light", "default": Color(1.0, 0.541, 0.239), "preview": "smear"},
	{"key": "smear_dark", "label": "Smear escuro", "group": "shader", "uniform": "smear_dark", "default": Color(0.02, 0.018, 0.016), "preview": "smear_dark"},
	{"key": "smear_accent_color", "label": "Acento do smear", "group": "shader", "uniform": "smear_accent_color", "default": Color(1.0, 0.541, 0.239), "preview": "smear_accent"},
	{"key": "shadow_tint", "label": "Sombra do shader", "group": "shader", "uniform": "shadow_tint", "default": Color(0.52, 0.45, 0.40), "preview": "shadow_tint"},

	{"key": "trail_core", "label": "Núcleo do rastro", "group": "trail", "uniform": "core_color", "default": Color(1.0, 0.541, 0.239), "preview": "trail"},
	{"key": "trail_edge", "label": "Borda do rastro", "group": "trail", "uniform": "edge_color", "default": Color(0.02, 0.018, 0.016), "preview": "trail_edge"},
	{"key": "sparks", "label": "Faíscas", "group": "trail", "uniform": "tint", "default": Color(1.0, 0.541, 0.239), "preview": "sparks"},

	{"key": "impact_ring", "label": "Anel de impacto", "group": "impact", "uniform": "color", "default": Color(1.0, 0.985, 0.95), "preview": "ring"},
	{"key": "impact_dust", "label": "Poeira", "group": "impact", "uniform": "color", "default": Color(0.97, 0.97, 0.96), "preview": "dust"},
	{"key": "impact_grains", "label": "Grãos", "group": "impact", "uniform": "color", "default": Color(0.98, 0.98, 0.97), "preview": "grains"},
	{"key": "impact_shards", "label": "Estilhaços", "group": "impact", "uniform": "", "default": Color(0.98, 0.98, 0.97), "preview": "shards"},
	{"key": "impact_smear", "label": "Smear do impacto", "group": "impact", "uniform": "color", "default": Color(1.0, 0.99, 0.96), "preview": "impact_smear"},
	{"key": "capture_flash", "label": "Flash de captura", "group": "impact", "uniform": "color", "default": Color(1.0, 0.99, 0.95), "preview": "capture_flash"},
	{"key": "sonic_core", "label": "Núcleo sônico", "group": "impact", "uniform": "core_color", "default": Color(1.0, 0.541, 0.239), "preview": "sonic"},
	{"key": "sonic_edge", "label": "Borda sônica", "group": "impact", "uniform": "edge_color", "default": Color(0.98, 0.98, 0.97), "preview": "sonic_edge"},
	{"key": "contact_shadow", "label": "Sombra de contato", "group": "impact", "uniform": "color", "default": Color(0.02, 0.03, 0.04), "preview": "shadow"},
]

var game: Node = null
var _root: Control = null
var _open := false
var _dirty := false
var _palette_tick := 0.0
var _tab_id := "game"
var _ball_group := "surface"

var _title_font: Font
var _body_font: Font
var _tab_buttons: Dictionary = {}
var _tab_bodies: Dictionary = {}
var _rebind_buttons: Dictionary = {}
var _awaiting_rebind_action: StringName = &""
var _ball_group_buttons: Dictionary = {}
var _ball_group_bodies: Dictionary = {}

var _colors: Dictionary = {}
## Paleta escolhida pelo jogador; guardada a parte quando a paleta aleatoria por partida esta ligada.
var _manual_colors: Dictionary = {}
var _random_each_match := false
var _random_toggle: Button = null
var _rng := RandomNumberGenerator.new()
var _color_pickers: Dictionary = {}
var _color_previews: Dictionary = {}
var _color_hex_labels: Dictionary = {}

var _master := 1.0
var _sfx := 1.0
var _music := 0.55
var _music_slider: HSlider
var _music_value: Label
var _muted := false
var _fullscreen := false
var _vsync := true
var _resolution := Vector2i(1600, 900)
var _fps_limit := 0
var _ui_scale := 1.0
var _camera_dynamic := true
var _camera_profile := "ACTION"
var _shake_scale := 1.0
var _distant_shake := true
var _energy_conservation := true
var _hitstop_enabled := true
var _helix_enabled := true
var _helix_toggle: Button
var _aim_assist := true
var _aim_toggle: Button
## Correr com dois toques (criador, 2026-12-11): ligado por padrao.
var _double_tap_sprint := true
var _double_tap_toggle: Button
## Tempo para o bonus progressivo do sprint decair a zero (criador: padrao 0,7 s, 0,3 a 2 s).
var _sprint_decay_time := 0.7
var _sprint_decay_slider: HSlider
var _sprint_decay_value: Label
var _hitstop_ticks := 4
var _hud_theme := "panel"

var _master_slider: HSlider
var _sfx_slider: HSlider
var _ui_scale_slider: HSlider
var _shake_slider: HSlider
var _master_value: Label
var _sfx_value: Label
var _ui_scale_value: Label
var _shake_value: Label
var _mute_toggle: Button
var _fullscreen_toggle: Button
var _vsync_toggle: Button
var _camera_toggle: Button
var _distant_toggle: Button
var _energy_toggle: Button
var _hitstop_toggle: Button
var _hitstop_slider: HSlider
var _hitstop_value: Label
var _resolution_option: OptionButton
var _fps_option: OptionButton
var _profile_option: OptionButton
var _hud_option: OptionButton

var _preview_viewport: SubViewport
var _preview_ball: MeshInstance3D
var _preview_mat: ShaderMaterial
var _preview_label: Label
var _preview_time := 0.0

var _filter_active_id := ""
var _filter_focus_id := "print"
var _filter_params: Dictionary = {}
var _filter_bypass := false
var _filter_compare := false
var _filter_split := 0.5
var _filter_selector: OptionButton
var _filter_description: Label
var _filter_param_holder: VBoxContainer
var _filter_sliders: Dictionary = {}
var _filter_value_labels: Dictionary = {}
var _filter_restore_btn: Button
var _filter_bypass_btn: Button
var _filter_compare_btn: Button
var _filter_split_row: HBoxContainer
var _filter_split_slider: HSlider
var _filter_split_value: Label
var _filter_status: Label
var _filter_preview = null
var _filter_fullscreen: Control
var _filter_fullscreen_texture: TextureRect
var _filter_fullscreen_title: Label


func _ready() -> void:
	layer = 30
	process_mode = Node.PROCESS_MODE_ALWAYS


func setup(p_game: Node) -> void:
	game = p_game
	_title_font = game.get("title_font")
	_body_font = game.get("body_font")
	if _title_font == null:
		_title_font = ThemeDB.fallback_font
	if _body_font == null:
		_body_font = ThemeDB.fallback_font
	_init_defaults()
	_load_config()
	_build_ui()
	_ensure_sfx_bus()
	_apply_audio()
	_apply_video()
	_apply_camera()
	_apply_gameplay()
	_apply_hud()
	_apply_filters()
	_apply_ball_palette()
	get_tree().node_added.connect(_on_node_added)
	set_process(true)


func _init_defaults() -> void:
	for def in BALL_COLORS:
		_colors[String(def.key)] = def.default
	_filter_active_id = ""
	_filter_focus_id = FilterCatalog.PRINT
	_filter_params.clear()
	for id in FilterCatalog.ORDER:
		_filter_params[id] = FilterCatalog.default_params(id)
	if game != null:
		var hc = game.get("hud_controller")
		if hc != null and hc.get("theme_id") != null:
			_hud_theme = String(hc.get("theme_id"))
		var cam = game.get("camera_engine")
		if cam != null:
			_camera_dynamic = bool(cam.is_enabled())
			_camera_profile = String(cam.get_profile_name())
		var win := get_window()
		_resolution = win.size
		_fullscreen = DisplayServer.window_get_mode() == DisplayServer.WINDOW_MODE_FULLSCREEN
		_vsync = DisplayServer.window_get_vsync_mode() != DisplayServer.VSYNC_DISABLED
		_ui_scale = win.content_scale_factor
		_fps_limit = Engine.max_fps
		_master = db_to_linear(AudioServer.get_bus_volume_db(0))
		_muted = AudioServer.is_bus_mute(0)
		var sfx_idx := AudioServer.get_bus_index("SFX")
		if sfx_idx >= 0:
			_sfx = db_to_linear(AudioServer.get_bus_volume_db(sfx_idx))


func open() -> void:
	if _root == null:
		return
	_open = true
	_filter_bypass = false
	_filter_compare = false
	_root.visible = true
	if _preview_viewport != null:
		_preview_viewport.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	if _filter_preview != null:
		_filter_preview.set_active(_tab_id == "filter")
	Input.set_mouse_mode(Input.MOUSE_MODE_VISIBLE)
	_update_all_controls()
	_apply_filters()
	_apply_ball_palette()
	_play_ui_sfx("pickup")


func close(save_config: bool = true) -> void:
	if _root == null:
		return
	if _filter_fullscreen != null and _filter_fullscreen.visible:
		_set_filter_fullscreen(false)
		return
	if save_config and not _save_config():
		if _filter_status != null:
			_filter_status.text = "ERRO AO SALVAR user://dodgeball_options.cfg — menu mantido aberto."
			_filter_status.add_theme_color_override("font_color", TERRA_LIGHT)
		return
	_filter_bypass = false
	_filter_compare = false
	_apply_filters()
	_open = false
	_root.visible = false
	if _preview_viewport != null:
		_preview_viewport.render_target_update_mode = SubViewport.UPDATE_DISABLED
	if _filter_preview != null:
		_filter_preview.set_active(false)
	Input.set_mouse_mode(Input.MOUSE_MODE_VISIBLE)


func is_open() -> bool:
	return _open


func handle_escape() -> void:
	if _filter_fullscreen != null and _filter_fullscreen.visible:
		_set_filter_fullscreen(false)
	else:
		close()


func _unhandled_input(event: InputEvent) -> void:
	if not _open:
		return
	if event is InputEventKey:
		var k := event as InputEventKey
		if not k.pressed or k.echo:
			return
		if _awaiting_rebind_action != &"":
			if k.keycode != KEY_ESCAPE:
				InputActionsScript.rebind_key(_awaiting_rebind_action, k.keycode, true)
			_awaiting_rebind_action = &""
			_refresh_rebind_labels()
			get_viewport().set_input_as_handled()
			return
		if k.keycode == KEY_ESCAPE:
			handle_escape()
			get_viewport().set_input_as_handled()


func _process(delta: float) -> void:
	if _root == null:
		return
	if _open and _preview_viewport != null:
		_preview_time += delta
		if _preview_ball != null:
			_preview_ball.rotation.y += delta * 1.25
			_preview_ball.rotation.x = sin(_preview_time * 0.8) * 0.12
			_preview_ball.position.y = sin(_preview_time * 1.7) * 0.035
		if _preview_mat != null:
			_preview_mat.set_shader_parameter("spin_twist", fmod(_preview_time * 0.7, TAU))
			_preview_mat.set_shader_parameter("charge_level", 0.35 + 0.25 * (0.5 + 0.5 * sin(_preview_time * 2.0)))
			_preview_mat.set_shader_parameter("pickable_pulse", 0.55 + 0.45 * (0.5 + 0.5 * sin(_preview_time * 2.6)))
			_preview_mat.set_shader_parameter("hit_flash", maxf(0.0, sin(_preview_time * 3.2) - 0.75) * 2.0)
	_palette_tick += delta
	if _palette_tick >= 0.18:
		_palette_tick = 0.0
		_apply_ball_palette()


# ============================================================
# UI construction
# ============================================================
func _build_ui() -> void:
	_root = Control.new()
	_root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_root.mouse_filter = Control.MOUSE_FILTER_STOP
	_root.process_mode = Node.PROCESS_MODE_ALWAYS
	_root.visible = false
	add_child(_root)

	var dim := ColorRect.new()
	dim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	dim.color = Color(0.02, 0.035, 0.045, 0.82)
	dim.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_root.add_child(dim)

	var center := CenterContainer.new()
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_root.add_child(center)
	var panel := _panel(PANEL, TEAL, 2, 6)
	panel.custom_minimum_size = Vector2(1160, 660)
	center.add_child(panel)
	var margin := _margin(VBoxContainer.new(), 24)
	panel.add_child(margin)
	var outer := margin.get_child(0) as VBoxContainer
	outer.add_theme_constant_override("separation", 10)

	var header := HBoxContainer.new()
	header.add_theme_constant_override("separation", 14)
	outer.add_child(header)
	var title_box := VBoxContainer.new()
	title_box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	title_box.add_theme_constant_override("separation", 0)
	header.add_child(title_box)
	title_box.add_child(_label("DODGEBALL // CONFIGURAÇÕES", 11, TEAL_LIGHT, HORIZONTAL_ALIGNMENT_LEFT, _title_font))
	title_box.add_child(_label("OPÇÕES", 42, YELLOW, HORIZONTAL_ALIGNMENT_LEFT, _title_font))
	title_box.add_child(_label("Ajustes aplicados em tempo real. A cor da bola vale para textura, shader, rastro e efeitos.", 11, MUTED, HORIZONTAL_ALIGNMENT_LEFT, _body_font))
	var close_top := _button("VOLTAR  [ESC]", false)
	close_top.custom_minimum_size = Vector2(150, 42)
	close_top.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	close_top.pressed.connect(close)
	header.add_child(close_top)

	var line := ColorRect.new()
	line.custom_minimum_size = Vector2(0, 2)
	line.color = PANEL_LINE
	outer.add_child(line)

	var body := HBoxContainer.new()
	body.size_flags_vertical = Control.SIZE_EXPAND_FILL
	body.add_theme_constant_override("separation", 18)
	outer.add_child(body)

	var rail := VBoxContainer.new()
	rail.custom_minimum_size = Vector2(208, 0)
	rail.add_theme_constant_override("separation", 7)
	body.add_child(rail)
	rail.add_child(_label("SEÇÕES", 10, MUTED, HORIZONTAL_ALIGNMENT_LEFT, _title_font))
	for tab_def in [["JOGO", "game"], ["CONTROLES", "controls"], ["ÁUDIO", "audio"], ["VÍDEO", "video"], ["BOLA", "ball"], ["FILTROS", "filter"]]:
		var b := _tab_button(String(tab_def[0]), String(tab_def[1]))
		rail.add_child(b)
	var spacer := Control.new()
	spacer.size_flags_vertical = Control.SIZE_EXPAND_FILL
	rail.add_child(spacer)
	rail.add_child(_label("F1 câmera\nF2 perfil\nF3 lab da câmera", 10, MUTED, HORIZONTAL_ALIGNMENT_LEFT, _body_font))

	var content_panel := _panel(Color("#0e171d"), PANEL_LINE, 1, 5)
	content_panel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	content_panel.size_flags_vertical = Control.SIZE_EXPAND_FILL
	body.add_child(content_panel)
	var content_margin := _margin(Control.new(), 16)
	content_panel.add_child(content_margin)
	var content_host := content_margin.get_child(0) as Control
	content_host.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	content_host.mouse_filter = Control.MOUSE_FILTER_PASS
	for tab_def in [["JOGO", "game"], ["CONTROLES", "controls"], ["ÁUDIO", "audio"], ["VÍDEO", "video"], ["BOLA", "ball"], ["FILTROS", "filter"]]:
		var id := String(tab_def[1])
		var body_node := _make_scroll()
		body_node.visible = false
		body_node.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		content_host.add_child(body_node)
		_tab_bodies[id] = body_node
	_build_game_tab(_tab_bodies["game"])
	_build_controls_tab(_tab_bodies["controls"])
	_build_audio_tab(_tab_bodies["audio"])
	_build_video_tab(_tab_bodies["video"])
	_build_ball_tab(_tab_bodies["ball"])
	_build_filter_tab(_tab_bodies["filter"])

	var footer := HBoxContainer.new()
	footer.add_theme_constant_override("separation", 10)
	outer.add_child(footer)
	var footer_note := _label("As alterações são salvas ao voltar. Use PADRÕES para restaurar tudo.", 10, MUTED, HORIZONTAL_ALIGNMENT_LEFT, _body_font)
	footer_note.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	footer.add_child(footer_note)
	var reset := _button("PADRÕES", false)
	reset.custom_minimum_size = Vector2(140, 42)
	reset.pressed.connect(_reset_defaults)
	footer.add_child(reset)
	var save := _button("SALVAR E VOLTAR", true)
	save.custom_minimum_size = Vector2(210, 42)
	save.pressed.connect(close)
	footer.add_child(save)

	_build_filter_fullscreen()
	_set_tab("game")


func _build_game_tab(parent: ScrollContainer) -> void:
	var v := _scroll_body(parent)
	v.add_child(_section("CÂMERA"))
	_camera_toggle = _toggle_row(v, "Câmera dinâmica", _camera_dynamic)
	_camera_toggle.toggled.connect(func(on: bool) -> void:
		_camera_dynamic = on
		_dirty = true
		_apply_camera()
		_update_toggle_text(_camera_toggle, on)
	)
	_profile_option = _option_row(v, "Perfil de câmera", ["ACTION", "TACTICAL", "CINEMATIC"], [_camera_profile])
	_profile_option.item_selected.connect(func(idx: int) -> void:
		_camera_profile = _profile_option.get_item_text(idx)
		_dirty = true
		_apply_camera()
	)
	_shake_slider = _slider_row(v, "Intensidade do screen shake", 0.0, 1.5, 0.05, _shake_scale, "%d%%", func(value: float) -> void:
		_shake_scale = value
		_shake_value.text = "%d%%" % int(round(value * 100.0))
		_dirty = true
		_apply_camera()
	)
	_shake_value = _slider_value_label(_shake_slider.get_parent(), _shake_slider.value, "%d%%")
	_distant_toggle = _toggle_row(v, "Shake em KO/cadeia distantes", _distant_shake)
	_distant_toggle.toggled.connect(func(on: bool) -> void:
		_distant_shake = on
		_dirty = true
		_apply_camera()
		_update_toggle_text(_distant_toggle, on)
	)
	_energy_toggle = _toggle_row(v, "Cadeia conserva energia", _energy_conservation)
	_energy_toggle.toggled.connect(func(on: bool) -> void:
		_energy_conservation = on
		_dirty = true
		_apply_camera()
		_update_toggle_text(_energy_toggle, on)
	)
	_update_toggle_text(_distant_toggle, _distant_shake)
	_update_toggle_text(_energy_toggle, _energy_conservation)

	v.add_child(_section("IMPACTO"))
	_hitstop_toggle = _toggle_row(v, "Hitstop no impacto", _hitstop_enabled)
	_hitstop_toggle.toggled.connect(func(on: bool) -> void:
		_hitstop_enabled = on
		_dirty = true
		_apply_gameplay()
		_update_toggle_text(_hitstop_toggle, on)
	)
	_hitstop_slider = _slider_row(v, "Duração do hitstop", 0.0, 24.0, 1.0, float(_hitstop_ticks), "ticks", func(value: float) -> void:
		_hitstop_ticks = int(round(value))
		if _hitstop_value != null:
			_hitstop_value.text = "%d ticks" % _hitstop_ticks
		_dirty = true
		_apply_gameplay()
	)
	_hitstop_value = _slider_value_label(_hitstop_slider.get_parent(), _hitstop_slider.value, "ticks")
	if _hitstop_value != null:
		_hitstop_value.text = "%d ticks" % _hitstop_ticks
	_update_toggle_text(_hitstop_toggle, _hitstop_enabled)

	_helix_toggle = _toggle_row(v, "Fita helicoidal no disparo (bola a 30+ m/s)", _helix_enabled)
	_helix_toggle.toggled.connect(func(on: bool) -> void:
		_helix_enabled = on
		_dirty = true
		_apply_gameplay()
		_update_toggle_text(_helix_toggle, on)
	)
	_update_toggle_text(_helix_toggle, _helix_enabled)

	v.add_child(_section("CONTROLES"))
	_aim_toggle = _toggle_row(v, "Assistência de mira (puxa para o rival próximo)", _aim_assist)
	_aim_toggle.toggled.connect(func(on: bool) -> void:
		_aim_assist = on
		_dirty = true
		_apply_gameplay()
		_update_toggle_text(_aim_toggle, on)
	)
	_update_toggle_text(_aim_toggle, _aim_assist)
	_double_tap_toggle = _toggle_row(v, "Correr com dois toques (WASD)", _double_tap_sprint)
	_double_tap_toggle.toggled.connect(func(on: bool) -> void:
		_double_tap_sprint = on
		_dirty = true
		_apply_gameplay()
		_update_toggle_text(_double_tap_toggle, on)
	)
	_update_toggle_text(_double_tap_toggle, _double_tap_sprint)
	_sprint_decay_slider = _slider_row(v, "Queda do embalo da corrida", 0.3, 2.0, 0.05, _sprint_decay_time, "s", func(value: float) -> void:
		_sprint_decay_time = clampf(value, 0.3, 2.0)
		if _sprint_decay_value != null:
			_sprint_decay_value.text = "%.2f s" % _sprint_decay_time
		_dirty = true
		_apply_gameplay()
	)
	_sprint_decay_value = _slider_value_label(_sprint_decay_slider.get_parent(), _sprint_decay_slider.value, "s")
	if _sprint_decay_value != null:
		_sprint_decay_value.text = "%.2f s" % _sprint_decay_time

	v.add_child(_section("HUD"))
	_hud_option = _option_row(v, "Tema da HUD", ["PANEL BREAK", "PRINT LEAGUE", "HYPER INK"], [_hud_theme_name(_hud_theme)])
	_hud_option.item_selected.connect(func(idx: int) -> void:
		_hud_theme = ["panel", "zine", "hyper"][idx]
		_dirty = true
		_apply_hud()
	)
	v.add_child(_note("A troca de HUD também pode ser feita com F5. As opções não alteram a partida nem o balanceamento."))

	v.add_child(_section("ATALHOS"))
	var help := _label("WASD mover  ·  SHIFT correr  ·  MOUSE câmera  ·  mira automática  ·  LMB arremessar  ·  RMB pegar\nQ passar  ·  E especial  ·  F tapa/parry  ·  TAB alternar alvo  ·  R trocar interno  ·  T smear  ·  ESC pausa\nF1 câmera dinâmica  ·  F2 perfil  ·  F3 lab da câmera  ·  F5 HUD  ·  F6 HUD Lab", 11, TEXT, HORIZONTAL_ALIGNMENT_LEFT, _body_font)
	help.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	v.add_child(help)


func _build_controls_tab(parent: ScrollContainer) -> void:
	InputActionsScript.ensure_registered(false)
	var v := _scroll_body(parent)
	v.add_child(_section("REMAPEAMENTO DE TECLADO"))
	var defs := [
		[&"move_up", "Mover para cima"],
		[&"move_down", "Mover para baixo"],
		[&"move_left", "Mover para esquerda"],
		[&"move_right", "Mover para direita"],
		[&"jump", "Salto / Sky Counter"],
		[&"dodge", "Esquiva / Dash"],
		[&"pass_ball", "Passe"],
		[&"parry_ball", "Tapa / Parry"],
		[&"special", "Especial"],
		[&"switch_char", "Trocar jogador"],
		[&"cycle_target", "Trocar alvo"],
	]
	for d in defs:
		var act: StringName = d[0]
		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 10)
		var lbl := _label(String(d[1]), 13, TEXT, HORIZONTAL_ALIGNMENT_LEFT, _body_font)
		lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		row.add_child(lbl)
		var btn := _button(_action_key_label(act), false)
		btn.custom_minimum_size = Vector2(180, 34)
		btn.pressed.connect(func() -> void:
			_awaiting_rebind_action = act
			_refresh_rebind_labels()
		)
		row.add_child(btn)
		_rebind_buttons[act] = btn
		v.add_child(row)
	var reset_btn := _button("RESTAURAR TECLAS PADRÃO", false)
	reset_btn.custom_minimum_size = Vector2(240, 36)
	reset_btn.pressed.connect(func() -> void:
		_awaiting_rebind_action = &""
		InputActionsScript.reset_to_defaults()
		_refresh_rebind_labels()
	)
	v.add_child(reset_btn)
	v.add_child(_note("Clique em uma ação e pressione a nova tecla (ESC cancela)."))


func _action_key_label(action: StringName) -> String:
	if _awaiting_rebind_action == action:
		return "Pressione tecla..."
	for ev in InputMap.action_get_events(action):
		if ev is InputEventKey:
			var k := ev as InputEventKey
			var code := k.keycode if k.keycode != KEY_NONE else k.physical_keycode
			return OS.get_keycode_string(code)
	return "—"


func _refresh_rebind_labels() -> void:
	for act in _rebind_buttons.keys():
		var btn = _rebind_buttons[act]
		if is_instance_valid(btn):
			(btn as Button).text = _action_key_label(act)


func _build_audio_tab(parent: ScrollContainer) -> void:
	var v := _scroll_body(parent)
	v.add_child(_section("MIXAGEM"))
	_master_slider = _slider_row(v, "Volume geral", 0.0, 1.0, 0.01, _master, "%d%%", func(value: float) -> void:
		_master = value
		_master_value.text = "%d%%" % int(round(value * 100.0))
		_dirty = true
		_apply_audio()
	)
	_master_value = _slider_value_label(_master_slider.get_parent(), _master_slider.value, "%d%%")
	_sfx_slider = _slider_row(v, "Volume dos efeitos", 0.0, 1.0, 0.01, _sfx, "%d%%", func(value: float) -> void:
		_sfx = value
		_sfx_value.text = "%d%%" % int(round(value * 100.0))
		_dirty = true
		_apply_audio()
	)
	_sfx_value = _slider_value_label(_sfx_slider.get_parent(), _sfx_slider.value, "%d%%")
	_music_slider = _slider_row(v, "Volume da música", 0.0, 1.0, 0.01, _music, "%d%%", func(value: float) -> void:
		_music = value
		_music_value.text = "%d%%" % int(round(value * 100.0))
		_dirty = true
		_apply_audio()
	)
	_music_value = _slider_value_label(_music_slider.get_parent(), _music_slider.value, "%d%%")
	_mute_toggle = _toggle_row(v, "Silenciar tudo", _muted)
	_mute_toggle.toggled.connect(func(on: bool) -> void:
		_muted = on
		_dirty = true
		_apply_audio()
		_update_toggle_text(_mute_toggle, on)
	)
	v.add_child(_note("Todo o áudio é sintetizado por código. Efeitos, música e torcida têm barramentos próprios (SFX, Music, Ambience)."))


func _build_video_tab(parent: ScrollContainer) -> void:
	var v := _scroll_body(parent)
	v.add_child(_section("JANELA"))
	_fullscreen_toggle = _toggle_row(v, "Tela cheia", _fullscreen)
	_fullscreen_toggle.toggled.connect(func(on: bool) -> void:
		_fullscreen = on
		_dirty = true
		_apply_video()
		_update_toggle_text(_fullscreen_toggle, on)
	)
	_vsync_toggle = _toggle_row(v, "V-Sync", _vsync)
	_vsync_toggle.toggled.connect(func(on: bool) -> void:
		_vsync = on
		_dirty = true
		_apply_video()
		_update_toggle_text(_vsync_toggle, on)
	)
	_resolution_option = _option_row(v, "Resolução", ["1280 × 720", "1600 × 900", "1920 × 1080"], [_resolution_label()])
	_resolution_option.item_selected.connect(func(idx: int) -> void:
		_resolution = [Vector2i(1280, 720), Vector2i(1600, 900), Vector2i(1920, 1080)][idx]
		_dirty = true
		_apply_video()
	)
	_fps_option = _option_row(v, "Limite de FPS", ["SEM LIMITE", "30 FPS", "60 FPS", "120 FPS", "144 FPS"], [_fps_label()])
	_fps_option.item_selected.connect(func(idx: int) -> void:
		_fps_limit = [0, 30, 60, 120, 144][idx]
		_dirty = true
		_apply_video()
	)
	_ui_scale_slider = _slider_row(v, "Escala da interface", 0.9, 1.25, 0.05, _ui_scale, "%d%%", func(value: float) -> void:
		_ui_scale = value
		_ui_scale_value.text = "%d%%" % int(round(value * 100.0))
		_dirty = true
		_apply_video()
	)
	_ui_scale_value = _slider_value_label(_ui_scale_slider.get_parent(), _ui_scale_slider.value, "%d%%")
	v.add_child(_note("A resolução é aplicada no modo janela. Em tela cheia, o Windows usa a resolução do monitor."))


func _build_ball_tab(parent: ScrollContainer) -> void:
	var v := _scroll_body(parent)
	var top := HBoxContainer.new()
	top.add_theme_constant_override("separation", 18)
	v.add_child(top)
	var preview_panel := _panel(Color("#081015"), PANEL_LINE, 1, 5)
	preview_panel.custom_minimum_size = Vector2(430, 238)
	top.add_child(preview_panel)
	var pm := _margin(VBoxContainer.new(), 8)
	preview_panel.add_child(pm)
	var pv := pm.get_child(0) as VBoxContainer
	var viewport_container := SubViewportContainer.new()
	viewport_container.custom_minimum_size = Vector2(414, 196)
	viewport_container.stretch = true
	viewport_container.mouse_filter = Control.MOUSE_FILTER_IGNORE
	pv.add_child(viewport_container)
	_preview_viewport = SubViewport.new()
	_preview_viewport.size = Vector2i(414, 196)
	_preview_viewport.transparent_bg = false
	_preview_viewport.own_world_3d = true
	_preview_viewport.render_target_update_mode = SubViewport.UPDATE_DISABLED
	viewport_container.add_child(_preview_viewport)
	_build_ball_preview_scene()
	_preview_label = _label("PREVIEW 3D — MATERIAIS DA BOLA", 10, TEAL_LIGHT, HORIZONTAL_ALIGNMENT_CENTER, _body_font)
	pv.add_child(_preview_label)

	var info := VBoxContainer.new()
	info.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	info.add_theme_constant_override("separation", 7)
	top.add_child(info)
	info.add_child(_label("PALETA DA BOLA", 12, YELLOW, HORIZONTAL_ALIGNMENT_LEFT, _title_font))
	var desc := _label("O preview 3D usa o mesmo shader e material da bola em jogo. Cada cor abaixo tem um preview animado do elemento correspondente.", 11, MUTED, HORIZONTAL_ALIGNMENT_LEFT, _body_font)
	desc.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	info.add_child(desc)
	info.add_child(_note("As mudanças são aplicadas imediatamente em todas as bolas, na bola carregada e nos efeitos já existentes."))
	var rand_btn := _button("RANDOMIZAR CORES", true)
	rand_btn.custom_minimum_size = Vector2(0, 36)
	rand_btn.pressed.connect(randomize_ball_colors)
	info.add_child(rand_btn)
	_random_toggle = _toggle_row(info, "Nova paleta aleatória a cada partida", _random_each_match)
	_random_toggle.toggled.connect(func(on: bool) -> void:
		_set_random_each_match(on)
		_update_toggle_text(_random_toggle, on)
	)
	_update_toggle_text(_random_toggle, _random_each_match)

	var groups := HBoxContainer.new()
	groups.add_theme_constant_override("separation", 6)
	info.add_child(groups)
	for group_def in [["SUPERFÍCIE", "surface"], ["SHADER", "shader"], ["RASTRO", "trail"], ["IMPACTO", "impact"]]:
		var b := _small_tab(String(group_def[0]), String(group_def[1]))
		groups.add_child(b)
	var group_host := Control.new()
	group_host.custom_minimum_size = Vector2(0, 380)
	group_host.size_flags_vertical = Control.SIZE_EXPAND_FILL
	v.add_child(group_host)
	for group_def in [["surface", "SUPERFÍCIE"], ["shader", "SHADER"], ["trail", "RASTRO"], ["impact", "IMPACTO"]]:
		var gid := String(group_def[0])
		var sc := _make_scroll()
		sc.visible = false
		sc.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		group_host.add_child(sc)
		_ball_group_bodies[gid] = sc
		var grid := GridContainer.new()
		grid.columns = 2
		grid.add_theme_constant_override("h_separation", 10)
		grid.add_theme_constant_override("v_separation", 8)
		grid.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		var sb := _scroll_body(sc)
		sb.add_child(grid)
		for def in BALL_COLORS:
			if String(def.group) != gid:
				continue
			grid.add_child(_make_color_card(def))
	_set_ball_group("surface")


func _build_filter_tab(parent: ScrollContainer) -> void:
	var v := _scroll_body(parent)
	var top := HBoxContainer.new()
	top.add_theme_constant_override("separation", 16)
	v.add_child(top)

	var left := VBoxContainer.new()
	left.custom_minimum_size = Vector2(460, 0)
	left.add_theme_constant_override("separation", 6)
	top.add_child(left)
	var preview_panel := _panel(Color("#081015"), PANEL_LINE, 1, 5)
	preview_panel.custom_minimum_size = Vector2(460, 266)
	left.add_child(preview_panel)
	var preview_margin := _margin(Control.new(), 5)
	preview_panel.add_child(preview_margin)
	var preview_host := preview_margin.get_child(0) as Control
	preview_host.custom_minimum_size = Vector2(450, 253)
	_filter_preview = FilterPreviewScript.new()
	_filter_preview.custom_minimum_size = Vector2(450, 253)
	preview_host.add_child(_filter_preview)
	_filter_preview.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	left.add_child(_label("PREVIEW 3D ISOLADO · SUBVIEWPORT 960×540", 9, TEAL_LIGHT, HORIZONTAL_ALIGNMENT_CENTER, _body_font))

	var preview_controls := HBoxContainer.new()
	preview_controls.add_theme_constant_override("separation", 5)
	left.add_child(preview_controls)
	var pause_btn := _small_filter_button("PAUSAR")
	pause_btn.toggle_mode = true
	pause_btn.toggled.connect(func(on: bool) -> void:
		if _filter_preview != null:
			_filter_preview.pause_preview(on)
		pause_btn.text = "RETOMAR" if on else "PAUSAR"
	)
	preview_controls.add_child(pause_btn)
	var replay_btn := _small_filter_button("REPLAY")
	replay_btn.pressed.connect(func() -> void:
		if _filter_preview != null:
			_filter_preview.replay()
	)
	preview_controls.add_child(replay_btn)
	var noise_btn := _small_filter_button("CONGELAR RUÍDO")
	noise_btn.toggle_mode = true
	noise_btn.toggled.connect(func(on: bool) -> void:
		if _filter_preview != null:
			_filter_preview.set_noise_frozen(on)
		noise_btn.text = "RUÍDO CONGELADO" if on else "CONGELAR RUÍDO"
	)
	preview_controls.add_child(noise_btn)
	var full_btn := _small_filter_button("TELA CHEIA")
	full_btn.pressed.connect(func() -> void: _set_filter_fullscreen(true))
	preview_controls.add_child(full_btn)

	var right := VBoxContainer.new()
	right.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	right.add_theme_constant_override("separation", 7)
	top.add_child(right)

	right.add_child(_section("FILTRO DE IMAGEM"))
	_filter_selector = _option_row(right, "Ativo", ["DESATIVADO", "PRINT / INK", "RGB / SIGNAL", "CRT / SCANLINES"], [FilterCatalog.display_name(_filter_active_id)])
	_filter_selector.item_selected.connect(_on_filter_selected)
	_filter_description = _note(FilterCatalog.description_for(_filter_active_id))
	_filter_description.custom_minimum_size = Vector2(0, 46)
	right.add_child(_filter_description)

	var params_panel := _panel(Color("#0b1218"), PANEL_LINE, 1, 4)
	params_panel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	right.add_child(params_panel)
	var params_margin := _margin(VBoxContainer.new(), 8)
	params_panel.add_child(params_margin)
	_filter_param_holder = params_margin.get_child(0) as VBoxContainer
	_filter_param_holder.add_theme_constant_override("separation", 3)

	var action_row := HBoxContainer.new()
	action_row.add_theme_constant_override("separation", 6)
	right.add_child(action_row)
	_filter_restore_btn = _small_filter_button("RESTAURAR PRESET")
	_filter_restore_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_filter_restore_btn.pressed.connect(_restore_filter_preset)
	action_row.add_child(_filter_restore_btn)
	_filter_bypass_btn = _small_filter_button("BYPASS")
	_filter_bypass_btn.toggle_mode = true
	_filter_bypass_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_filter_bypass_btn.toggled.connect(_on_filter_bypass)
	action_row.add_child(_filter_bypass_btn)
	_filter_compare_btn = _small_filter_button("COMPARAR A/B")
	_filter_compare_btn.toggle_mode = true
	_filter_compare_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_filter_compare_btn.toggled.connect(_on_filter_compare)
	action_row.add_child(_filter_compare_btn)

	_filter_split_row = HBoxContainer.new()
	_filter_split_row.add_theme_constant_override("separation", 8)
	_filter_split_row.visible = false
	right.add_child(_filter_split_row)
	var split_label := _label("DIVISOR A/B", 10, MUTED, HORIZONTAL_ALIGNMENT_LEFT, _body_font)
	split_label.custom_minimum_size = Vector2(92, 0)
	_filter_split_row.add_child(split_label)
	_filter_split_slider = HSlider.new()
	_filter_split_slider.min_value = 0.0
	_filter_split_slider.max_value = 1.0
	_filter_split_slider.step = 0.01
	_filter_split_slider.value = _filter_split
	_filter_split_slider.custom_minimum_size = Vector2(120, 28)
	_filter_split_slider.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_filter_split_slider.value_changed.connect(_on_filter_split_changed)
	_filter_split_row.add_child(_filter_split_slider)
	_filter_split_value = _label("%d%%" % int(round(_filter_split * 100.0)), 10, YELLOW, HORIZONTAL_ALIGNMENT_RIGHT, _body_font)
	_filter_split_value.custom_minimum_size = Vector2(46, 0)
	_filter_split_row.add_child(_filter_split_value)

	_filter_status = _note("")
	right.add_child(_filter_status)
	right.add_child(_note("A HUD, os menus e o retículo não entram no filtro. O ColorRect do passe é MOUSE_FILTER_IGNORE; a captura fica na CanvasLayer 5, abaixo da HUD (10) e das opções (30)."))
	_update_filter_controls()


func _build_filter_fullscreen() -> void:
	_filter_fullscreen = Control.new()
	_filter_fullscreen.name = "FilterFullscreen"
	_filter_fullscreen.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_filter_fullscreen.mouse_filter = Control.MOUSE_FILTER_STOP
	_filter_fullscreen.visible = false
	_root.add_child(_filter_fullscreen)
	var bg := ColorRect.new()
	bg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	bg.color = Color(0.005, 0.008, 0.010, 0.97)
	bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_filter_fullscreen.add_child(bg)
	var margin := _margin(VBoxContainer.new(), 22)
	margin.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_filter_fullscreen.add_child(margin)
	var col := margin.get_child(0) as VBoxContainer
	col.add_theme_constant_override("separation", 10)
	var header := HBoxContainer.new()
	header.add_theme_constant_override("separation", 12)
	col.add_child(header)
	_filter_fullscreen_title = _label("FILTRO — INSPEÇÃO EM TELA CHEIA", 12, TEAL_LIGHT, HORIZONTAL_ALIGNMENT_LEFT, _title_font)
	_filter_fullscreen_title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	header.add_child(_filter_fullscreen_title)
	var close_btn := _button("FECHAR [ESC]", true)
	close_btn.custom_minimum_size = Vector2(170, 38)
	close_btn.pressed.connect(func() -> void: _set_filter_fullscreen(false))
	header.add_child(close_btn)
	_filter_fullscreen_texture = TextureRect.new()
	_filter_fullscreen_texture.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_filter_fullscreen_texture.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_filter_fullscreen_texture.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_filter_fullscreen_texture.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	_filter_fullscreen_texture.mouse_filter = Control.MOUSE_FILTER_IGNORE
	col.add_child(_filter_fullscreen_texture)


func _small_filter_button(text: String) -> Button:
	var b := _button(text, false)
	b.custom_minimum_size = Vector2(96, 30)
	b.add_theme_font_size_override("font_size", 9)
	return b


func _set_filter_fullscreen(on: bool) -> void:
	if _filter_fullscreen == null:
		return
	if on and _filter_preview != null:
		_filter_fullscreen_texture.texture = _filter_preview.get_texture()
		_filter_fullscreen_title.text = "FILTRO %s — INSPEÇÃO EM TELA CHEIA" % FilterCatalog.display_name(_filter_active_id)
	_filter_fullscreen.visible = on
	if on and _filter_preview != null:
		_filter_preview.set_active(true)


func _on_filter_selected(idx: int) -> void:
	var ids := ["", FilterCatalog.PRINT, FilterCatalog.SIGNAL, FilterCatalog.SCAN]
	_filter_active_id = String(ids[clampi(idx, 0, ids.size() - 1)])
	if _filter_active_id != "":
		_filter_focus_id = _filter_active_id
	_filter_bypass = false
	_filter_compare = false
	_dirty = true
	_apply_filters()
	_update_filter_controls()
	_play_ui_sfx("pickup")


func _on_filter_param_changed(id: String, key: String, value: float) -> void:
	if not FilterCatalog.has_filter(id):
		return
	var clean := FilterCatalog.sanitize_param(id, key, value)
	_filter_params[id][key] = clean
	var label_key := "%s:%s" % [id, key]
	if _filter_value_labels.has(label_key):
		(_filter_value_labels[label_key] as Label).text = FilterCatalog.format_value(id, key, clean)
	_dirty = true
	_apply_filters()


func _restore_filter_preset() -> void:
	if _filter_active_id == "":
		return
	_filter_params[_filter_active_id] = FilterCatalog.default_params(_filter_active_id)
	_dirty = true
	_apply_filters()
	_update_filter_controls()
	_play_ui_sfx("pickup")


func _on_filter_bypass(on: bool) -> void:
	if _filter_active_id == "":
		_filter_bypass = false
	else:
		_filter_bypass = on
	_apply_filters()
	_update_filter_controls()


func _on_filter_compare(on: bool) -> void:
	if _filter_active_id == "":
		_filter_compare = false
	else:
		_filter_compare = on
		_filter_bypass = false
		_dirty = true
	_apply_filters()
	_update_filter_controls()


func _on_filter_split_changed(value: float) -> void:
	_filter_split = clampf(value, 0.0, 1.0)
	if _filter_split_value != null:
		_filter_split_value.text = "%d%%" % int(round(_filter_split * 100.0))
	_apply_filters()


func _update_filter_controls() -> void:
	if _filter_selector == null:
		return
	var ids := ["", FilterCatalog.PRINT, FilterCatalog.SIGNAL, FilterCatalog.SCAN]
	var idx := ids.find(_filter_active_id)
	_filter_selector.select(maxi(idx, 0))
	_filter_description.text = FilterCatalog.description_for(_filter_active_id)
	var active := _filter_active_id != ""
	_filter_restore_btn.disabled = not active
	_filter_bypass_btn.disabled = not active
	_filter_compare_btn.disabled = not active
	_filter_bypass_btn.set_pressed_no_signal(_filter_bypass)
	_filter_bypass_btn.text = "BYPASS ON" if _filter_bypass else "BYPASS"
	_filter_compare_btn.set_pressed_no_signal(_filter_compare)
	_filter_compare_btn.text = "A/B ON" if _filter_compare else "COMPARAR A/B"
	_filter_split_row.visible = _filter_compare
	_filter_split_slider.set_value_no_signal(_filter_split)
	_filter_split_value.text = "%d%%" % int(round(_filter_split * 100.0))
	if _filter_status != null:
		_filter_status.remove_theme_color_override("font_color")
		if not active:
			_filter_status.text = "DESATIVADO · sem passe e sem BackBufferCopy. A tela segue direta."
		elif _filter_bypass:
			_filter_status.text = "BYPASS · framebuffer original, sem passe."
		else:
			_filter_status.text = "ATIVO · %s · CanvasLayer 5 · ruído temporal 24 Hz · referência 960×540." % FilterCatalog.display_name(_filter_active_id)
			_filter_status.add_theme_color_override("font_color", TEAL_LIGHT)
	_rebuild_filter_params()
	if _filter_preview != null:
		_filter_preview.apply_state(_filter_active_id, _filter_params.get(_filter_active_id, {}), _filter_compare, _filter_split, _filter_bypass)


func _rebuild_filter_params() -> void:
	if _filter_param_holder == null:
		return
	for child in _filter_param_holder.get_children():
		_filter_param_holder.remove_child(child)
		child.queue_free()
	_filter_sliders.clear()
	_filter_value_labels.clear()
	var focus := _filter_focus_id
	if not FilterCatalog.has_filter(focus):
		focus = FilterCatalog.PRINT
	var enabled := _filter_active_id != ""
	for key in FilterCatalog.param_keys(focus):
		var p := FilterCatalog.param_def(focus, key)
		if p.is_empty():
			continue
		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 8)
		_filter_param_holder.add_child(row)
		var label := _label(String(p["label"]), 10, TEXT, HORIZONTAL_ALIGNMENT_LEFT, _body_font)
		label.custom_minimum_size = Vector2(142, 0)
		row.add_child(label)
		var slider := HSlider.new()
		slider.min_value = float(p["min"])
		slider.max_value = float(p["max"])
		slider.step = float(p["step"])
		slider.value = float(_filter_params[focus][key])
		slider.custom_minimum_size = Vector2(80, 28)
		slider.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		slider.editable = enabled
		slider.value_changed.connect(func(value: float) -> void: _on_filter_param_changed(focus, key, value))
		row.add_child(slider)
		var value_label := _label(FilterCatalog.format_value(focus, key, float(_filter_params[focus][key])), 10, YELLOW, HORIZONTAL_ALIGNMENT_RIGHT, _body_font)
		value_label.custom_minimum_size = Vector2(64, 0)
		row.add_child(value_label)
		_filter_sliders["%s:%s" % [focus, key]] = slider
		_filter_value_labels["%s:%s" % [focus, key]] = value_label


func _apply_filters() -> void:
	if game != null:
		var fx = game.get("filter_fx")
		if fx != null:
			var values: Dictionary = _filter_params.get(_filter_active_id, {}) if _filter_active_id != "" else {}
			fx.load_state(_filter_active_id, values)
			fx.set_compare(_filter_compare, _filter_split)
			fx.set_bypass(_filter_bypass)
	if _filter_preview != null:
		_filter_preview.apply_state(_filter_active_id, _filter_params.get(_filter_active_id, {}), _filter_compare, _filter_split, _filter_bypass)


func debug_apply_filter(id: String, values: Dictionary = {}) -> void:
	_filter_active_id = id if FilterCatalog.has_filter(id) else ""
	if _filter_active_id != "":
		_filter_focus_id = _filter_active_id
		var base: Dictionary = _filter_params.get(_filter_active_id, FilterCatalog.default_params(_filter_active_id))
		_filter_params[_filter_active_id] = FilterCatalog.sanitize_params(_filter_active_id, values if not values.is_empty() else base)
	_filter_bypass = false
	_filter_compare = false
	_apply_filters()
	_update_filter_controls()


func debug_set_param(id: String, key: String, value: float) -> void:
	if not FilterCatalog.has_filter(id):
		return
	if _filter_active_id != id:
		debug_apply_filter(id)
	_filter_params[id][key] = FilterCatalog.sanitize_param(id, key, value)
	_apply_filters()
	var label_key := "%s:%s" % [id, key]
	if _filter_value_labels.has(label_key):
		(_filter_value_labels[label_key] as Label).text = FilterCatalog.format_value(id, key, float(_filter_params[id][key]))


func debug_set_compare(on: bool, split_value: float = 0.5) -> void:
	_filter_compare = on
	_filter_split = clampf(split_value, 0.0, 1.0)
	_apply_filters()
	_update_filter_controls()


func debug_set_bypass(on: bool) -> void:
	_filter_bypass = on
	_apply_filters()
	_update_filter_controls()


func debug_get_filter_state() -> Dictionary:
	return {
		"active": _filter_active_id,
		"focus": _filter_focus_id,
		"params": _filter_params.duplicate(true),
		"compare": _filter_compare,
		"split": _filter_split,
		"bypass": _filter_bypass,
		"selector_index": _filter_selector.selected if _filter_selector != null else -1,
		"preview": _filter_preview != null,
		"fullscreen": _filter_fullscreen != null and _filter_fullscreen.visible,
	}


func _build_ball_preview_scene() -> void:
	var cam := Camera3D.new()
	cam.projection = Camera3D.PROJECTION_PERSPECTIVE
	cam.fov = 32.0
	cam.near = 0.05
	cam.far = 20.0
	cam.position = Vector3(0.0, 0.10, 2.05)
	cam.current = true
	_preview_viewport.add_child(cam)
	cam.look_at(Vector3(0, -0.02, 0), Vector3.UP)

	_preview_ball = MeshInstance3D.new()
	var mesh := MeshUtils.first_mesh(BALL_SCENE)
	if mesh == null:
		_preview_label = _label("MALHA DA BOLA INDISPONÍVEL", 10, TERRA_LIGHT, HORIZONTAL_ALIGNMENT_CENTER, _body_font)
		return
	_preview_ball.mesh = mesh
	_preview_ball.scale = Vector3(1.45, 1.45, 1.45)
	_preview_ball.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_preview_mat = MeshUtils.ball_mat()
	_preview_ball.material_override = _preview_mat
	_preview_viewport.add_child(_preview_ball)

	var env := Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color(0.012, 0.022, 0.03)
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color(0.55, 0.65, 0.7)
	env.ambient_light_energy = 0.6
	var we := WorldEnvironment.new()
	we.environment = env
	_preview_viewport.add_child(we)


# ============================================================
# UI helpers
# ============================================================
func _style(bg: Color, border: Color = PANEL_LINE, width: int = 1, radius: int = 4) -> StyleBoxFlat:
	var s := StyleBoxFlat.new()
	s.bg_color = bg
	s.border_color = border
	s.border_width_left = width
	s.border_width_top = width
	s.border_width_right = width
	s.border_width_bottom = width
	s.corner_radius_top_left = radius
	s.corner_radius_top_right = radius
	s.corner_radius_bottom_left = radius
	s.corner_radius_bottom_right = radius
	s.content_margin_left = 10
	s.content_margin_right = 10
	s.content_margin_top = 6
	s.content_margin_bottom = 6
	return s


func _label(text: String, size: int, color: Color, align: int = HORIZONTAL_ALIGNMENT_LEFT, font: Font = null) -> Label:
	var l := Label.new()
	l.text = text
	l.horizontal_alignment = align
	l.add_theme_color_override("font_color", color)
	l.add_theme_font_size_override("font_size", size)
	if font != null:
		l.add_theme_font_override("font", font)
	return l


func _button(text: String, primary: bool = false) -> Button:
	var b := Button.new()
	b.text = text
	b.custom_minimum_size = Vector2(180, 42)
	b.add_theme_font_override("font", _title_font)
	b.add_theme_font_size_override("font_size", 15)
	b.add_theme_color_override("font_color", CREAM)
	b.add_theme_color_override("font_hover_color", CREAM)
	b.add_theme_color_override("font_pressed_color", CREAM)
	b.add_theme_color_override("font_focus_color", CREAM)
	var bg := TEAL if primary else PANEL
	var hover := TEAL_LIGHT if primary else Color("#23313a")
	b.add_theme_stylebox_override("normal", _style(bg, PANEL_LINE, 1, 4))
	b.add_theme_stylebox_override("hover", _style(hover, TEAL_LIGHT if primary else PANEL_LINE, 1, 4))
	b.add_theme_stylebox_override("pressed", _style(Color("#1c3b39") if primary else Color("#1a252c"), PANEL_LINE, 1, 4))
	b.add_theme_stylebox_override("focus", _style(hover, YELLOW, 2, 4))
	return b


func _panel(bg: Color = PANEL, border: Color = PANEL_LINE, width: int = 1, radius: int = 5) -> PanelContainer:
	var p := PanelContainer.new()
	p.add_theme_stylebox_override("panel", _style(bg, border, width, radius))
	return p


func _margin(content: Control, m: int) -> MarginContainer:
	var mc := MarginContainer.new()
	mc.add_theme_constant_override("margin_left", m)
	mc.add_theme_constant_override("margin_top", m)
	mc.add_theme_constant_override("margin_right", m)
	mc.add_theme_constant_override("margin_bottom", m)
	mc.add_child(content)
	return mc


func _make_scroll() -> ScrollContainer:
	var sc := ScrollContainer.new()
	sc.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	sc.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_AUTO
	sc.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	sc.size_flags_vertical = Control.SIZE_EXPAND_FILL
	return sc


func _scroll_body(sc: ScrollContainer) -> VBoxContainer:
	var v := VBoxContainer.new()
	v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	v.add_theme_constant_override("separation", 10)
	sc.add_child(v)
	return v


func _section(text: String) -> Label:
	var l := _label(text, 12, TEAL_LIGHT, HORIZONTAL_ALIGNMENT_LEFT, _title_font)
	l.custom_minimum_size = Vector2(0, 30)
	return l


func _note(text: String) -> Label:
	var l := _label(text, 10, MUTED, HORIZONTAL_ALIGNMENT_LEFT, _body_font)
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	return l


func _tab_button(text: String, id: String) -> Button:
	var b := _button(text, false)
	b.custom_minimum_size = Vector2(200, 48)
	b.alignment = HORIZONTAL_ALIGNMENT_LEFT
	b.toggle_mode = false
	b.pressed.connect(func() -> void: _set_tab(id))
	_tab_buttons[id] = b
	return b


func _small_tab(text: String, id: String) -> Button:
	var b := _button(text, false)
	b.custom_minimum_size = Vector2(92, 32)
	b.add_theme_font_size_override("font_size", 10)
	b.pressed.connect(func() -> void: _set_ball_group(id))
	_ball_group_buttons[id] = b
	return b


func _set_tab(id: String) -> void:
	_tab_id = id
	for key in _tab_buttons.keys():
		var b: Button = _tab_buttons[key]
		var on := String(key) == id
		b.add_theme_stylebox_override("normal", _style(TEAL if on else PANEL, TEAL_LIGHT if on else PANEL_LINE, 2 if on else 1, 4))
		b.add_theme_stylebox_override("hover", _style(TEAL_LIGHT if on else Color("#23313a"), YELLOW if on else PANEL_LINE, 2 if on else 1, 4))
		b.add_theme_color_override("font_color", CREAM if on else TEXT)
	for key in _tab_bodies.keys():
		(_tab_bodies[key] as Control).visible = String(key) == id
	if _filter_preview != null:
		_filter_preview.set_active(id == "filter" and _open)


func _set_ball_group(id: String) -> void:
	_ball_group = id
	for key in _ball_group_buttons.keys():
		var b: Button = _ball_group_buttons[key]
		var on := String(key) == id
		b.add_theme_stylebox_override("normal", _style(TEAL if on else PANEL, TEAL_LIGHT if on else PANEL_LINE, 2 if on else 1, 3))
		b.add_theme_color_override("font_color", CREAM if on else TEXT)
	for key in _ball_group_bodies.keys():
		(_ball_group_bodies[key] as Control).visible = String(key) == id


func _toggle_row(parent: VBoxContainer, label_text: String, value: bool) -> Button:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 12)
	parent.add_child(row)
	var l := _label(label_text, 12, TEXT, HORIZONTAL_ALIGNMENT_LEFT, _body_font)
	l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(l)
	var b := _button("", false)
	b.toggle_mode = true
	b.custom_minimum_size = Vector2(150, 38)
	b.button_pressed = value
	b.text = "ATIVADO" if value else "DESATIVADO"
	b.toggled.connect(func(on: bool) -> void: _update_toggle_text(b, on))
	row.add_child(b)
	return b


func _update_toggle_text(b: Button, on: bool) -> void:
	b.text = "ATIVADO" if on else "DESATIVADO"
	b.add_theme_stylebox_override("normal", _style(TEAL if on else PANEL, TEAL_LIGHT if on else PANEL_LINE, 2 if on else 1, 4))


func _option_row(parent: VBoxContainer, label_text: String, items: Array, selected: Array) -> OptionButton:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 12)
	parent.add_child(row)
	var l := _label(label_text, 12, TEXT, HORIZONTAL_ALIGNMENT_LEFT, _body_font)
	l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(l)
	var opt := OptionButton.new()
	opt.custom_minimum_size = Vector2(230, 38)
	opt.add_theme_font_override("font", _body_font)
	opt.add_theme_font_size_override("font_size", 12)
	opt.add_theme_color_override("font_color", CREAM)
	opt.add_theme_stylebox_override("normal", _style(PANEL, PANEL_LINE, 1, 4))
	opt.add_theme_stylebox_override("hover", _style(Color("#23313a"), TEAL_LIGHT, 1, 4))
	opt.add_theme_stylebox_override("focus", _style(Color("#23313a"), YELLOW, 2, 4))
	opt.add_theme_stylebox_override("pressed", _style(Color("#1a252c"), PANEL_LINE, 1, 4))
	for item in items:
		opt.add_item(String(item))
	var selected_text := String(selected[0]) if not selected.is_empty() else ""
	for i in range(items.size()):
		if String(items[i]) == selected_text:
			opt.select(i)
			break
	row.add_child(opt)
	return opt


func _slider_row(parent: VBoxContainer, label_text: String, min_v: float, max_v: float, step: float, value: float, _fmt: String, on_change: Callable) -> HSlider:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 12)
	parent.add_child(row)
	var l := _label(label_text, 12, TEXT, HORIZONTAL_ALIGNMENT_LEFT, _body_font)
	l.custom_minimum_size = Vector2(290, 0)
	row.add_child(l)
	var s := HSlider.new()
	s.min_value = min_v
	s.max_value = max_v
	s.step = step
	s.value = value
	s.custom_minimum_size = Vector2(320, 34)
	s.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	s.add_theme_stylebox_override("slider", _style(Color("#1a252c"), PANEL_LINE, 1, 3))
	s.add_theme_stylebox_override("grabber_area", _style(TEAL, TEAL_LIGHT, 1, 3))
	s.add_theme_stylebox_override("grabber_area_highlight", _style(TEAL_LIGHT, YELLOW, 1, 3))
	s.value_changed.connect(on_change)
	row.add_child(s)
	var val := _label("", 11, YELLOW, HORIZONTAL_ALIGNMENT_RIGHT, _body_font)
	val.custom_minimum_size = Vector2(66, 0)
	val.text = _fmt % int(round(value * 100.0)) if _fmt.find("%d") >= 0 else _fmt
	row.add_child(val)
	return s


func _slider_value_label(_parent: Node, _value: float, _fmt: String) -> Label:
	# The value label is the last child of the slider row; recover it for live updates.
	var row := _parent as HBoxContainer
	if row == null:
		return null
	for child in row.get_children():
		if child is Label and (child as Label).custom_minimum_size.x == 66:
			return child as Label
	return null


func _make_color_card(def: Dictionary) -> Control:
	var key := String(def.key)
	var card := _panel(Color("#0b1218"), PANEL_LINE, 1, 4)
	card.custom_minimum_size = Vector2(380, 86)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 10)
	var margin := _margin(row, 7)
	card.add_child(margin)
	var prev := ColorPreview.new()
	prev.kind = String(def.preview)
	prev.tint = _colors.get(key, def.default)
	prev.custom_minimum_size = Vector2(92, 60)
	prev.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.add_child(prev)
	var info := VBoxContainer.new()
	info.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	info.add_theme_constant_override("separation", 2)
	row.add_child(info)
	info.add_child(_label(String(def.label), 12, TEXT, HORIZONTAL_ALIGNMENT_LEFT, _body_font))
	var hex := _label(_color_hex(_colors.get(key, def.default)), 10, MUTED, HORIZONTAL_ALIGNMENT_LEFT, _body_font)
	info.add_child(hex)
	var picker := ColorPickerButton.new()
	picker.color = _colors.get(key, def.default)
	picker.edit_alpha = false
	picker.custom_minimum_size = Vector2(62, 38)
	picker.add_theme_color_override("font_color", CREAM)
	picker.color_changed.connect(func(c: Color) -> void:
		_set_ball_color(key, c)
	)
	row.add_child(picker)
	_color_pickers[key] = picker
	_color_previews[key] = prev
	_color_hex_labels[key] = hex
	return card


func _color_hex(c: Color) -> String:
	return "#" + c.to_html(false).to_upper()


## Aplica um estilo de bola: volta tudo ao padrao e sobrescreve as cores do preset.
## Sorteia uma paleta coerente (todos os componentes derivados da mesma cor base) e a adota.
func randomize_ball_colors() -> void:
	_rng.randomize()
	apply_ball_preset(BallPresets.random_palette(_rng))


func _set_random_each_match(on: bool) -> void:
	if on == _random_each_match:
		return
	_random_each_match = on
	if on:
		_manual_colors = _colors.duplicate()
	else:
		# volta a paleta que o jogador tinha escolhido
		if not _manual_colors.is_empty():
			_show_colors(_manual_colors)
		_manual_colors = {}
	_dirty = true
	_save_config()


## Chamado por main.start_match: com a opcao ligada, cada partida usa uma paleta nova.
func on_match_start() -> void:
	if not _random_each_match:
		return
	_rng.randomize()
	var pal: Dictionary = BallPresets.random_palette(_rng)
	_show_colors(pal)
	# a bola de cor propria acompanha a paleta (complementar), em vez de ficar na cor antiga
	var base: Color = pal.get("base_color", Color.WHITE)
	var comp := Color.from_hsv(fposmod(base.h + 0.5, 1.0), base.s, base.v)
	if game != null:
		for b in game.get("balls"):
			if is_instance_valid(b) and bool(b.get("custom_skin")):
				b.call("set_ball_skin", comp)


## Mostra/aplica cores sem tocar no que sera gravado em disco.
func _show_colors(colors: Dictionary) -> void:
	for def in BALL_COLORS:
		var k := String(def.key)
		var c: Color = colors.get(k, def.default)
		c.a = 1.0
		_colors[k] = c
		if _color_previews.has(k):
			(_color_previews[k] as ColorPreview).tint = c
		if _color_hex_labels.has(k):
			(_color_hex_labels[k] as Label).text = _color_hex(c)
		if _color_pickers.has(k):
			var picker: ColorPickerButton = _color_pickers[k]
			picker.set_block_signals(true)
			picker.color = c
			picker.set_block_signals(false)
	_apply_ball_palette()


func apply_ball_preset(colors: Dictionary) -> void:
	for def in BALL_COLORS:
		var k := String(def.key)
		var c: Color = colors.get(k, def.default)
		_colors[k] = c
		if _color_previews.has(k):
			(_color_previews[k] as ColorPreview).tint = c
		if _color_hex_labels.has(k):
			(_color_hex_labels[k] as Label).text = _color_hex(c)
		if _color_pickers.has(k):
			var picker: ColorPickerButton = _color_pickers[k]
			picker.set_block_signals(true)
			picker.color = c
			picker.set_block_signals(false)
	if _random_each_match:
		_manual_colors = _colors.duplicate()
	_dirty = true
	_apply_ball_palette()
	_save_config()


func _set_ball_color(key: String, c: Color) -> void:
	c.a = 1.0
	_colors[key] = c
	_dirty = true
	if _color_previews.has(key):
		(_color_previews[key] as ColorPreview).tint = c
	if _color_hex_labels.has(key):
		(_color_hex_labels[key] as Label).text = _color_hex(c)
	if _color_pickers.has(key):
		var picker: ColorPickerButton = _color_pickers[key]
		if picker.color != c:
			picker.set_block_signals(true)
			picker.color = c
			picker.set_block_signals(false)
	if _random_each_match:
		_manual_colors[key] = c
	_apply_ball_palette()


func _update_all_controls() -> void:
	if _camera_toggle != null:
		_camera_toggle.set_pressed_no_signal(_camera_dynamic)
		_update_toggle_text(_camera_toggle, _camera_dynamic)
	if _mute_toggle != null:
		_mute_toggle.set_pressed_no_signal(_muted)
		_update_toggle_text(_mute_toggle, _muted)
	if _fullscreen_toggle != null:
		_fullscreen_toggle.set_pressed_no_signal(_fullscreen)
		_update_toggle_text(_fullscreen_toggle, _fullscreen)
	if _vsync_toggle != null:
		_vsync_toggle.set_pressed_no_signal(_vsync)
		_update_toggle_text(_vsync_toggle, _vsync)
	if _distant_toggle != null:
		_distant_toggle.set_pressed_no_signal(_distant_shake)
		_update_toggle_text(_distant_toggle, _distant_shake)
	if _energy_toggle != null:
		_energy_toggle.set_pressed_no_signal(_energy_conservation)
		_update_toggle_text(_energy_toggle, _energy_conservation)
	if _hitstop_toggle != null:
		_hitstop_toggle.set_pressed_no_signal(_hitstop_enabled)
		_update_toggle_text(_hitstop_toggle, _hitstop_enabled)
	if _helix_toggle != null:
		_helix_toggle.set_pressed_no_signal(_helix_enabled)
		_update_toggle_text(_helix_toggle, _helix_enabled)
	if _aim_toggle != null:
		_aim_toggle.set_pressed_no_signal(_aim_assist)
		_update_toggle_text(_aim_toggle, _aim_assist)
	if _double_tap_toggle != null:
		_double_tap_toggle.set_pressed_no_signal(_double_tap_sprint)
		_update_toggle_text(_double_tap_toggle, _double_tap_sprint)
	if _sprint_decay_slider != null:
		_sprint_decay_slider.set_value_no_signal(_sprint_decay_time)
	if _sprint_decay_value != null:
		_sprint_decay_value.text = "%.2f s" % _sprint_decay_time
	if _random_toggle != null:
		_random_toggle.set_pressed_no_signal(_random_each_match)
		_update_toggle_text(_random_toggle, _random_each_match)
	if _hitstop_slider != null:
		_hitstop_slider.set_value_no_signal(float(_hitstop_ticks))
	if _hitstop_value != null:
		_hitstop_value.text = "%d ticks" % _hitstop_ticks
	if _profile_option != null:
		for i in range(_profile_option.item_count):
			if _profile_option.get_item_text(i) == _camera_profile:
				_profile_option.select(i)
	if _resolution_option != null:
		for i in range(_resolution_option.item_count):
			if _resolution_option.get_item_text(i) == _resolution_label():
				_resolution_option.select(i)
	if _fps_option != null:
		for i in range(_fps_option.item_count):
			if _fps_option.get_item_text(i) == _fps_label():
				_fps_option.select(i)
	if _hud_option != null:
		_hud_option.select(["panel", "zine", "hyper"].find(_hud_theme))
	_update_filter_controls()


# ============================================================
# Settings application
# ============================================================
func _ensure_sfx_bus() -> void:
	if game == null:
		return
	var idx := AudioServer.get_bus_index("SFX")
	if idx < 0:
		AudioServer.add_bus()
		idx = AudioServer.bus_count - 1
		AudioServer.set_bus_name(idx, "SFX")
		AudioServer.set_bus_send(idx, "Master")
	for p in game.find_children("*", "AudioStreamPlayer", true, false):
		if p is AudioStreamPlayer:
			p.bus = "SFX"


func _apply_audio() -> void:
	if AudioServer.get_bus_index("SFX") < 0:
		_ensure_sfx_bus()
	AudioServer.set_bus_mute(0, _muted)
	AudioServer.set_bus_volume_db(0, linear_to_db(clampf(_master, 0.0001, 1.0)))
	var sfx_idx := AudioServer.get_bus_index("SFX")
	if sfx_idx >= 0:
		AudioServer.set_bus_volume_db(sfx_idx, linear_to_db(clampf(_sfx, 0.0001, 1.0)))
	var music_idx := AudioServer.get_bus_index("Music")
	if music_idx >= 0:
		AudioServer.set_bus_volume_db(music_idx, linear_to_db(clampf(_music, 0.0001, 1.0)))


func _apply_video() -> void:
	if _fullscreen:
		DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_FULLSCREEN)
	else:
		DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_WINDOWED)
		DisplayServer.window_set_size(_resolution)
		var screen := DisplayServer.screen_get_size()
		DisplayServer.window_set_position((screen - _resolution) / 2)
	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_ENABLED if _vsync else DisplayServer.VSYNC_DISABLED)
	Engine.max_fps = _fps_limit
	get_window().content_scale_factor = clampf(_ui_scale, 0.75, 1.5)


func _apply_camera() -> void:
	if game == null:
		return
	var cam = game.get("camera_engine")
	if cam != null:
		cam.set_enabled(_camera_dynamic)
		cam.set_profile(_camera_profile)
		if _camera_dynamic:
			cam.snap()
		else:
			game._snap_camera_baseline()
	game.set("camera_shake_scale", _shake_scale)
	game.set("distant_camera_events", _distant_shake)
	game.set("knockback_energy_conservation", _energy_conservation)


func _apply_gameplay() -> void:
	# a fita helicoidal e lida direto pela bola (nao depende do jogo estar carregado)
	load("res://scripts/fx/ball_fx_config.gd").helix_on = _helix_enabled
	if game == null:
		return
	game.set("hitstop_enabled", _hitstop_enabled)
	game.set("hitstop_ticks", _hitstop_ticks)
	game.set("aim_assist", _aim_assist)
	game.set("double_tap_sprint", _double_tap_sprint)
	game.set("sprint_decay_time", _sprint_decay_time)


func _apply_hud() -> void:
	if game == null:
		return
	var hc = game.get("hud_controller")
	if hc != null and hc.has_method("apply_theme"):
		hc.apply_theme(_hud_theme)


func _hud_theme_name(id: String) -> String:
	match id:
		"zine":
			return "PRINT LEAGUE"
		"hyper":
			return "HYPER INK"
		_:
			return "PANEL BREAK"


func _resolution_label() -> String:
	if _resolution == Vector2i(1280, 720):
		return "1280 × 720"
	if _resolution == Vector2i(1920, 1080):
		return "1920 × 1080"
	return "1600 × 900"


func _fps_label() -> String:
	match _fps_limit:
		30:
			return "30 FPS"
		60:
			return "60 FPS"
		120:
			return "120 FPS"
		144:
			return "144 FPS"
		_:
			return "SEM LIMITE"


func _play_ui_sfx(name: String) -> void:
	if game != null and game.has_method("play_sfx"):
		game.play_sfx(name)


# ============================================================
# Ball palette
# ============================================================
func _apply_ball_palette() -> void:
	if game == null:
		return
	for b in game.get("balls"):
		if not is_instance_valid(b):
			continue
		var mat: ShaderMaterial = b.get("_ball_mat")
		if mat != null:
			_apply_ball_material(mat)
			if b.has_method("apply_skin_override"):
				b.call("apply_skin_override", mat)
		var trail: ShaderMaterial = b.get("_trail_mat")
		if trail != null:
			trail.set_shader_parameter("core_color", _with_alpha(_colors.trail_core, 0.84))
			trail.set_shader_parameter("edge_color", _with_alpha(_colors.trail_edge, 0.32))
		var sparks: ShaderMaterial = b.get("_sparks_mat")
		if sparks != null:
			sparks.set_shader_parameter("tint", _with_alpha(_colors.sparks, 0.88))
		# Sombra da bola: disco escuro fixo (nao recolorida pelas opcoes).
	for p in game.get("players"):
		if not is_instance_valid(p):
			continue
		var held: ShaderMaterial = p.get("_held_ball_mat")
		if held != null:
			_apply_ball_material(held)
			var hb = p.get("held_ball")
			if hb != null and is_instance_valid(hb) and hb.has_method("apply_skin_override"):
				hb.call("apply_skin_override", held)
	if _preview_mat != null:
		_apply_ball_material(_preview_mat)
	_scan_dynamic_fx()
	_update_preview_colors()


func _apply_ball_material(mat: ShaderMaterial) -> void:
	for def in BALL_COLORS:
		if String(def.group) not in ["surface", "shader"]:
			continue
		var uniform := String(def.uniform)
		if uniform == "shadow_tint":
			mat.set_shader_parameter(uniform, _colors[String(def.key)])
		else:
			mat.set_shader_parameter(uniform, _colors[String(def.key)])


func _with_alpha(c: Color, a: float) -> Color:
	return Color(c.r, c.g, c.b, a)


func _update_preview_colors() -> void:
	if _preview_mat == null:
		return
	_preview_mat.set_shader_parameter("smear_strength", 0.0)
	_preview_mat.set_shader_parameter("impact_frame", 0.0)
	_preview_mat.set_shader_parameter("charge_level", 0.45)


func _on_node_added(node: Node) -> void:
	if not is_inside_tree() or game == null:
		return
	if node is MeshInstance3D or node is GPUParticles3D or node is MultiMeshInstance3D:
		call_deferred("_scan_dynamic_fx")


func _scan_dynamic_fx() -> void:
	if game == null:
		return
	for child in game.get_children():
		_scan_node(child, 0)
	for b in game.get("balls"):
		if not is_instance_valid(b):
			continue
		var fx = b.get("_fx")
		if fx != null and is_instance_valid(fx):
			_scan_node(fx, 0)


func _scan_node(node: Node, depth: int) -> void:
	if depth > 3 or node == null or not is_instance_valid(node):
		return
	var shader_path := ""
	var mat: Material = null
	if node is MeshInstance3D:
		var mi := node as MeshInstance3D
		mat = mi.material_override
		if mat == null and mi.mesh != null and mi.mesh.get_surface_count() > 0:
			mat = mi.get_surface_override_material(0)
	elif node is GPUParticles3D:
		var gp := node as GPUParticles3D
		if gp.draw_pass_1 is QuadMesh:
			mat = (gp.draw_pass_1 as QuadMesh).material
	elif node is MultiMeshInstance3D:
		mat = (node as MultiMeshInstance3D).material_override
		if mat is StandardMaterial3D and _near_ball((node as Node3D).global_position):
			(mat as StandardMaterial3D).albedo_color = _with_alpha(_colors.impact_shards, 0.92)
	if mat is ShaderMaterial:
		var sm := mat as ShaderMaterial
		if sm.shader != null:
			shader_path = sm.shader.resource_path
			_tint_ball_shader(node, sm, shader_path)
	for child in node.get_children():
		_scan_node(child, depth + 1)


func _near_ball(pos: Vector3) -> bool:
	if game == null:
		return false
	for b in game.get("balls"):
		if is_instance_valid(b) and (b as Node3D).global_position.distance_squared_to(pos) < 4.0:
			return true
	return false


func _tint_ball_shader(node: Node, mat: ShaderMaterial, path: String) -> void:
	match path:
		"res://shaders/ball_sonic_ring.gdshader":
			mat.set_shader_parameter("core_color", _with_alpha(_colors.sonic_core, 0.90))
			mat.set_shader_parameter("edge_color", _with_alpha(_colors.sonic_edge, 0.85))
		"res://shaders/ball_shock_ring.gdshader":
			mat.set_shader_parameter("color", _with_alpha(_colors.impact_ring, _alpha_of(mat, "color", 0.9)))
		"res://shaders/ball_smear.gdshader":
			mat.set_shader_parameter("color", _with_alpha(_colors.impact_smear, _alpha_of(mat, "color", 0.5)))
		"res://shaders/ball_contact_shadow.gdshader":
			mat.set_shader_parameter("color", _with_alpha(_colors.contact_shadow, _alpha_of(mat, "color", 0.32)))
		"res://shaders/ball_soft_dot.gdshader":
			var key := "impact_dust"
			if node.name == "BallGrains":
				key = "impact_grains"
			elif node.name == "BallCaptureFlash":
				key = "capture_flash"
			mat.set_shader_parameter("color", _with_alpha(_colors[key], _alpha_of(mat, "color", 0.8)))
		"res://shaders/blink_material_unshaded.gdshader", "res://shaders/blink_material.gdshader":
			if node is MeshInstance3D and (node as MeshInstance3D).mesh != null and String((node as MeshInstance3D).mesh.resource_path).contains("ball"):
				mat.set_shader_parameter("base_albedo", _with_alpha(_colors.base_color, 1.0))
				mat.set_shader_parameter("energy_rim_color", _colors.smear_accent_color)
		"res://shaders/ball_trail_ribbon.gdshader":
			mat.set_shader_parameter("core_color", _with_alpha(_colors.trail_core, 0.84))
			mat.set_shader_parameter("edge_color", _with_alpha(_colors.trail_edge, 0.32))


func _alpha_of(mat: ShaderMaterial, param: String, fallback: float) -> float:
	var v = mat.get_shader_parameter(param)
	if v is Color:
		return (v as Color).a
	return fallback


# ============================================================
# Config
# ============================================================
func _load_config() -> void:
	var cfg := ConfigFile.new()
	var load_err := cfg.load(_UserPaths.resolve(SAVE_PATH))
	if load_err != OK:
		for id in FilterCatalog.ORDER:
			_filter_params[id] = FilterCatalog.default_params(id)
		_filter_active_id = ""
		_filter_focus_id = FilterCatalog.PRINT
		return
	_master = float(cfg.get_value("audio", "master", _master))
	_sfx = float(cfg.get_value("audio", "sfx", _sfx))
	_music = float(cfg.get_value("audio", "music", _music))
	_muted = bool(cfg.get_value("audio", "muted", _muted))
	_fullscreen = bool(cfg.get_value("video", "fullscreen", _fullscreen))
	_vsync = bool(cfg.get_value("video", "vsync", _vsync))
	_resolution = cfg.get_value("video", "resolution", _resolution)
	_fps_limit = int(cfg.get_value("video", "fps", _fps_limit))
	_ui_scale = float(cfg.get_value("video", "ui_scale", _ui_scale))
	_camera_dynamic = bool(cfg.get_value("camera", "dynamic", _camera_dynamic))
	_camera_profile = String(cfg.get_value("camera", "profile", _camera_profile))
	_shake_scale = float(cfg.get_value("camera", "shake_scale", _shake_scale))
	_distant_shake = bool(cfg.get_value("camera", "distant_shake", _distant_shake))
	_energy_conservation = bool(cfg.get_value("camera", "energy_conservation", _energy_conservation))
	_hitstop_enabled = bool(cfg.get_value("gameplay", "hitstop_enabled", _hitstop_enabled))
	_aim_assist = bool(cfg.get_value("gameplay", "aim_assist", _aim_assist))
	_double_tap_sprint = bool(cfg.get_value("gameplay", "double_tap_sprint", _double_tap_sprint))
	_sprint_decay_time = clampf(float(cfg.get_value("gameplay", "sprint_decay_time", _sprint_decay_time)), 0.3, 2.0)
	_helix_enabled = bool(cfg.get_value("gameplay", "helix_enabled", _helix_enabled))
	_hitstop_ticks = clampi(int(cfg.get_value("gameplay", "hitstop_ticks", _hitstop_ticks)), 0, 24)
	_hud_theme = String(cfg.get_value("hud", "theme", _hud_theme))
	for def in BALL_COLORS:
		var key := String(def.key)
		var html := String(cfg.get_value("ball_colors", key, (def.default as Color).to_html(true)))
		var c: Color = Color.from_string(html, def.default)
		c.a = 1.0
		_colors[key] = c
	_random_each_match = bool(cfg.get_value("ball", "random_each_match", false))
	if _random_each_match:
		_manual_colors = _colors.duplicate()
	var active_value = cfg.get_value("filters", "active", "")
	if typeof(active_value) == TYPE_STRING and FilterCatalog.has_filter(String(active_value)):
		_filter_active_id = String(active_value)
	else:
		_filter_active_id = ""
	if _filter_active_id != "":
		_filter_focus_id = _filter_active_id
	for id in FilterCatalog.ORDER:
		var defaults := FilterCatalog.default_params(id)
		var values := {}
		for key in FilterCatalog.param_keys(id):
			var raw = cfg.get_value("filter_" + id, key, defaults[key])
			values[key] = FilterCatalog.sanitize_param(id, key, raw)
		_filter_params[id] = values


func _save_config() -> bool:
	if not _dirty:
		return true
	var cfg := ConfigFile.new()
	var load_err := cfg.load(_UserPaths.resolve(SAVE_PATH))
	if load_err != OK and load_err != ERR_FILE_NOT_FOUND:
		push_warning("Nao foi possivel ler %s antes de salvar (%s); gravando somente as chaves conhecidas." % [_UserPaths.resolve(SAVE_PATH), error_string(load_err)])
	cfg.set_value("audio", "master", _master)
	cfg.set_value("audio", "sfx", _sfx)
	cfg.set_value("audio", "music", _music)
	cfg.set_value("audio", "muted", _muted)
	cfg.set_value("video", "fullscreen", _fullscreen)
	cfg.set_value("video", "vsync", _vsync)
	cfg.set_value("video", "resolution", _resolution)
	cfg.set_value("video", "fps", _fps_limit)
	cfg.set_value("video", "ui_scale", _ui_scale)
	cfg.set_value("camera", "dynamic", _camera_dynamic)
	cfg.set_value("camera", "profile", _camera_profile)
	cfg.set_value("camera", "shake_scale", _shake_scale)
	cfg.set_value("camera", "distant_shake", _distant_shake)
	cfg.set_value("camera", "energy_conservation", _energy_conservation)
	cfg.set_value("gameplay", "hitstop_enabled", _hitstop_enabled)
	cfg.set_value("gameplay", "aim_assist", _aim_assist)
	cfg.set_value("gameplay", "double_tap_sprint", _double_tap_sprint)
	cfg.set_value("gameplay", "sprint_decay_time", _sprint_decay_time)
	cfg.set_value("gameplay", "helix_enabled", _helix_enabled)
	cfg.set_value("gameplay", "hitstop_ticks", _hitstop_ticks)
	cfg.set_value("hud", "theme", _hud_theme)
	var save_colors: Dictionary = _manual_colors if (_random_each_match and not _manual_colors.is_empty()) else _colors
	for def in BALL_COLORS:
		var key := String(def.key)
		cfg.set_value("ball_colors", key, (save_colors[key] as Color).to_html(true))
	cfg.set_value("ball", "random_each_match", _random_each_match)
	cfg.set_value("filters", "active", _filter_active_id)
	for id in FilterCatalog.ORDER:
		for key in FilterCatalog.param_keys(id):
			cfg.set_value("filter_" + id, key, float(_filter_params[id][key]))
	var save_err := cfg.save(_UserPaths.resolve(SAVE_PATH))
	if save_err != OK:
		push_error("Falha ao salvar %s: %s" % [_UserPaths.resolve(SAVE_PATH), error_string(save_err)])
		return false
	_dirty = false
	return true


func _reset_defaults() -> void:
	_master = 0.85
	_sfx = 0.9
	_music = 0.55
	_muted = false
	_fullscreen = false
	_vsync = true
	_resolution = Vector2i(1600, 900)
	_fps_limit = 0
	_ui_scale = 1.0
	_camera_dynamic = true
	_camera_profile = "ACTION"
	_shake_scale = 1.0
	_distant_shake = true
	_energy_conservation = true
	_hitstop_enabled = true
	_helix_enabled = true
	_aim_assist = true
	_double_tap_sprint = true
	_sprint_decay_time = 0.7
	_hitstop_ticks = 4
	_hud_theme = "panel"
	_random_each_match = false
	_manual_colors = {}
	_filter_active_id = ""
	_filter_focus_id = FilterCatalog.PRINT
	for id in FilterCatalog.ORDER:
		_filter_params[id] = FilterCatalog.default_params(id)
	_filter_bypass = false
	_filter_compare = false
	_filter_split = 0.5
	for def in BALL_COLORS:
		_colors[String(def.key)] = def.default
		if _color_previews.has(String(def.key)):
			(_color_previews[String(def.key)] as ColorPreview).tint = def.default
		if _color_hex_labels.has(String(def.key)):
			(_color_hex_labels[String(def.key)] as Label).text = _color_hex(def.default)
		if _color_pickers.has(String(def.key)):
			(_color_pickers[String(def.key)] as ColorPickerButton).color = def.default
	_dirty = true
	if _master_slider != null:
		_master_slider.set_value_no_signal(_master)
	if _sfx_slider != null:
		_sfx_slider.set_value_no_signal(_sfx)
	if _music_slider != null:
		_music_slider.set_value_no_signal(_music)
	if _music_value != null:
		_music_value.text = "%d%%" % int(round(_music * 100.0))
	if _ui_scale_slider != null:
		_ui_scale_slider.set_value_no_signal(_ui_scale)
	if _shake_slider != null:
		_shake_slider.set_value_no_signal(_shake_scale)
	if _master_value != null:
		_master_value.text = "%d%%" % int(round(_master * 100.0))
	if _sfx_value != null:
		_sfx_value.text = "%d%%" % int(round(_sfx * 100.0))
	if _ui_scale_value != null:
		_ui_scale_value.text = "%d%%" % int(round(_ui_scale * 100.0))
	if _shake_value != null:
		_shake_value.text = "%d%%" % int(round(_shake_scale * 100.0))
	if _hitstop_slider != null:
		_hitstop_slider.set_value_no_signal(float(_hitstop_ticks))
	if _hitstop_value != null:
		_hitstop_value.text = "%d ticks" % _hitstop_ticks
	_apply_audio()
	_apply_video()
	_apply_camera()
	_apply_gameplay()
	_apply_hud()
	_apply_filters()
	_apply_ball_palette()
	_update_all_controls()
	_play_ui_sfx("pickup")


# ============================================================
# Debug capture
# ============================================================
func debug_capture() -> void:
	open()
	await get_tree().create_timer(0.5).timeout
	await _game_capture("options_root")
	_set_tab("game")
	await get_tree().create_timer(0.25).timeout
	await _game_capture("options_game")
	_set_tab("audio")
	await get_tree().create_timer(0.2).timeout
	await _game_capture("options_audio")
	_set_tab("video")
	await get_tree().create_timer(0.2).timeout
	await _game_capture("options_video")
	_set_tab("ball")
	_set_ball_group("surface")
	await get_tree().create_timer(0.2).timeout
	await _game_capture("options_ball_surface")
	_set_ball_color("base_color", Color(0.94, 0.28, 0.18))
	_set_ball_color("stripe_color", Color(1.0, 0.9, 0.32))
	_set_ball_color("rim_color", Color(0.95, 1.0, 0.95))
	await get_tree().create_timer(0.4).timeout
	await _game_capture("options_ball_surface_changed")
	_set_ball_group("trail")
	_set_ball_color("trail_core", Color(1.0, 0.42, 0.12))
	_set_ball_color("trail_edge", Color(0.12, 0.04, 0.02))
	_set_ball_color("sparks", Color(1.0, 0.82, 0.3))
	await get_tree().create_timer(0.3).timeout
	await _game_capture("options_ball_trail")
	_set_ball_group("impact")
	_set_ball_color("impact_ring", Color(1.0, 0.72, 0.25))
	_set_ball_color("impact_dust", Color(0.92, 0.9, 0.78))
	_set_ball_color("sonic_core", Color(1.0, 0.6, 0.18))
	_set_ball_color("sonic_edge", Color(1.0, 0.9, 0.55))
	await get_tree().create_timer(0.3).timeout
	await _game_capture("options_ball_impact")
	_set_ball_group("shader")
	await get_tree().create_timer(0.2).timeout
	await _game_capture("options_ball_shader")
	_set_tab("filter")
	debug_apply_filter("")
	await get_tree().create_timer(0.6).timeout
	await _game_capture("options_filter_raw")
	debug_apply_filter("print")
	await get_tree().create_timer(0.4).timeout
	await _game_capture("options_filter")
	debug_set_compare(true, 0.5)
	await get_tree().create_timer(0.4).timeout
	await _game_capture("options_filter_ab")
	debug_set_compare(false)
	debug_set_bypass(true)
	await get_tree().create_timer(0.3).timeout
	await _game_capture("options_filter_bypass")
	debug_set_bypass(false)
	_set_filter_fullscreen(true)
	await get_tree().create_timer(0.4).timeout
	await _game_capture("options_filter_fullscreen")
	_set_filter_fullscreen(false)
	debug_apply_filter("")
	await get_tree().create_timer(0.2).timeout
	close(false)
	game.start_match()
	await get_tree().create_timer(0.8).timeout
	await _game_capture("options_in_game")
	await get_tree().create_timer(1.0).timeout
	await _game_capture("options_in_game_2")
	await get_tree().create_timer(0.2).timeout


func _game_capture(tag: String) -> void:
	if game != null and game.has_method("_capture"):
		await game._capture(tag)


# ============================================================
# Animated color preview
# ============================================================
class ColorPreview:
	extends Control

	var kind := "ball"
	var tint := Color.WHITE
	var phase := 0.0

	func _ready() -> void:
		mouse_filter = Control.MOUSE_FILTER_IGNORE
		custom_minimum_size = Vector2(92, 60)
		set_process(true)
		queue_redraw()

	func _process(delta: float) -> void:
		if not is_visible_in_tree():
			return
		phase = fmod(phase + delta, 10.0)
		queue_redraw()

	func _draw() -> void:
		var s := size
		var c := Vector2(s.x * 0.5, s.y * 0.5)
		var r := minf(s.x, s.y) * 0.31
		draw_rect(Rect2(Vector2.ZERO, s), Color(0.02, 0.035, 0.045, 0.8), true)
		draw_rect(Rect2(Vector2.ZERO, s), Color(0.12, 0.18, 0.22, 1.0), false, 1.0)
		var pulse := 0.5 + 0.5 * sin(phase * 3.0)
		match kind:
			"ball":
				draw_circle(c, r, tint)
				draw_arc(c, r, -1.2, 0.8, 20, Color(0.96, 0.94, 0.87), 3.0, true)
				draw_arc(c, r, 0.8, 2.2, 16, Color(0.96, 0.94, 0.87, 0.8), 2.0, true)
			"stripe":
				draw_circle(c, r, Color(0.12, 0.07, 0.05))
				draw_line(c + Vector2(-r * 0.55, -r), c + Vector2(r * 0.2, r), tint, 5.0, true)
				draw_line(c + Vector2(-r * 0.2, -r), c + Vector2(r * 0.55, r), Color(tint, 0.8), 2.0, true)
			"stripe_outline":
				draw_circle(c, r, Color(0.8, 0.78, 0.7))
				draw_line(c + Vector2(-r * 0.55, -r), c + Vector2(r * 0.2, r), Color(0.15, 0.08, 0.05), 7.0, true)
				draw_line(c + Vector2(-r * 0.55, -r), c + Vector2(r * 0.2, r), tint, 2.0, true)
			"outline":
				draw_circle(c, r, Color(0.85, 0.5, 0.25))
				draw_arc(c, r - 1.0, 0, TAU, 32, tint, 3.0, true)
			"rim":
				draw_circle(c, r, Color(0.35, 0.2, 0.12))
				draw_arc(c, r - 2.0, -1.4, 1.2, 24, Color(tint, 0.9), 3.5, true)
				draw_arc(c, r - 5.0, -1.4, 1.2, 24, Color(tint, 0.35), 2.0, true)
			"charge", "charge_core":
				draw_circle(c, r + 4.0, Color(tint, 0.18 + 0.15 * pulse))
				draw_circle(c, r, Color(0.95, 0.52, 0.2) if kind == "charge" else Color(1.0, 0.98, 0.9))
				draw_arc(c, r + 2.0, 0, TAU, 32, Color(tint, 0.9), 2.0, true)
			"flash":
				draw_circle(c, r, Color(0.96, 0.5, 0.18))
				var n := 10
				var pts := PackedVector2Array()
				for i in range(n * 2):
					var a := TAU * float(i) / float(n * 2) + phase
					var rr := r * (1.9 if i % 2 == 0 else 1.1)
					pts.append(c + Vector2(cos(a), sin(a)) * rr)
				draw_colored_polygon(pts, Color(tint, 0.85))
				draw_circle(c, r * 0.5, tint)
			"smear", "smear_accent", "impact_smear":
				var dir := Vector2(cos(phase * 1.5), sin(phase * 1.5)) * 1.4
				var p0 := c - dir * r * 2.2
				var p1 := c + dir * r * 0.5
				draw_line(p0, p1, Color(tint, 0.25), 10.0, true)
				draw_line(p0, p1, tint, 4.0, true)
				draw_circle(c, r * 0.55, Color(tint, 0.95))
			"smear_dark":
				draw_rect(Rect2(c - Vector2(r * 2.0, r * 0.5), Vector2(r * 4.0, r * 1.0)), Color(tint, 0.55), true)
				draw_circle(c, r * 0.55, tint)
			"shadow_tint":
				draw_circle(c + Vector2(r * 0.4, r * 0.3), r * 1.25, Color(0.02, 0.02, 0.02, 0.55))
				draw_circle(c, r, Color(0.55, 0.38, 0.25))
			"trail", "trail_edge":
				var pts := PackedVector2Array()
				for i in range(18):
					var t := float(i) / 17.0
					pts.append(Vector2(8.0 + t * (s.x - 16.0), c.y + sin(t * 8.0 + phase * 2.0) * (7.0 if kind == "trail" else 4.0)))
				draw_polyline(pts, Color(tint, 0.9) if kind == "trail" else Color(tint, 0.7), 5.0 if kind == "trail" else 2.0, true)
			"sparks", "grains":
				for i in range(9):
					var a := phase * (1.0 + i * 0.05) + float(i) * 1.7
					var rr := r * (0.4 + 0.9 * fmod(float(i) * 0.37 + phase * 0.4, 1.0))
					var rad := 2.2 if kind == "sparks" else 1.6
					draw_circle(c + Vector2(cos(a), sin(a)) * rr, rad, tint)
			"shards":
				for i in range(7):
					var a := phase * 1.2 + float(i) * 0.9
					var rr := r * (0.5 + 0.8 * fmod(float(i) * 0.31 + phase * 0.35, 1.0))
					var p := c + Vector2(cos(a), sin(a)) * rr
					var dir := (p - c).normalized().rotated(0.8)
					draw_colored_polygon(PackedVector2Array([p, p + dir * 6.0, p + Vector2(-dir.y, dir.x) * 3.0]), tint)
			"ring":
				var rr := r * (0.5 + 0.9 * pulse)
				draw_arc(c, rr, 0, TAU, 40, Color(tint, 0.95 - pulse * 0.5), 2.0, true)
				draw_arc(c, rr * 0.7, 0, TAU, 40, Color(tint, 0.45), 1.0, true)
			"dust":
				for i in range(5):
					var a := phase * 0.6 + float(i) * 1.3
					var rr := r * (0.2 + 0.9 * fmod(float(i) * 0.23 + phase * 0.3, 1.0))
					draw_circle(c + Vector2(cos(a), sin(a)) * rr, r * 0.3, Color(tint, 0.38))
			"capture_flash":
				draw_circle(c, r * (1.0 + 0.25 * pulse), Color(tint, 0.25))
				draw_circle(c, r * 0.55, Color(tint, 0.9))
				draw_arc(c, r * 1.2, 0, TAU, 24, Color(tint, 0.5), 1.0, true)
			"sonic", "sonic_edge":
				draw_arc(c, r * (0.8 + 0.45 * pulse), 0, TAU, 30, Color(tint, 0.9), 2.5, true)
				draw_arc(c, r * (1.25 - 0.2 * pulse), 0, TAU, 30, Color(tint, 0.4), 1.0, true)
			"shadow":
				var pts := PackedVector2Array()
				for i in range(24):
					var a := TAU * float(i) / 24.0
					pts.append(c + Vector2(cos(a) * r * 1.7, sin(a) * r * 0.55))
				draw_colored_polygon(pts, Color(tint, 0.32))
				draw_arc(c, r * 0.7, 0, TAU, 24, Color(tint, 0.5), 1.0, true)
			_:
				draw_circle(c, r, tint)
