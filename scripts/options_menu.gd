extends CanvasLayer

## Options screen for Dodgeball 3v3.
## All UI, persistence, preview and ball palette application live in this file.
## It only reads/writes existing game nodes and materials; it does not change gameplay rules.

const SAVE_PATH := "user://dodgeball_options.cfg"
const BALL_SCENE: PackedScene = preload("res://assets/models/ball.glb")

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
	{"key": "contact_shadow", "label": "Sombra de contato", "group": "impact", "uniform": "color", "default": Color(0.96, 0.97, 0.98), "preview": "shadow"},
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
var _ball_group_buttons: Dictionary = {}
var _ball_group_bodies: Dictionary = {}
var _ball_outer_scroll: ScrollContainer = null

var _colors: Dictionary = {}
var _color_pickers: Dictionary = {}
var _color_previews: Dictionary = {}
var _color_hex_labels: Dictionary = {}

var _master := 1.0
var _sfx := 1.0
var _muted := false
var _fullscreen := false
var _vsync := true
var _resolution := Vector2i(1600, 900)
var _fps_limit := 0
var _ui_scale := 1.0
var _camera_dynamic := true
var _camera_profile := "ACTION"
var _shake_scale := 1.0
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
var _resolution_option: OptionButton
var _fps_option: OptionButton
var _profile_option: OptionButton
var _hud_option: OptionButton

var _preview_viewport: SubViewport
var _preview_ball: MeshInstance3D
var _preview_mat: ShaderMaterial
var _preview_label: Label
var _preview_time := 0.0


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
	_apply_hud()
	_apply_ball_palette()
	get_tree().node_added.connect(_on_node_added)
	set_process(true)


func _init_defaults() -> void:
	for def in BALL_COLORS:
		_colors[String(def.key)] = def.default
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
	_root.visible = true
	if _preview_viewport != null:
		_preview_viewport.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	Input.set_mouse_mode(Input.MOUSE_MODE_VISIBLE)
	_update_all_controls()
	_apply_ball_palette()
	_play_ui_sfx("pickup")


func close(save_config: bool = true) -> void:
	if _root == null:
		return
	if save_config:
		_save_config()
	_open = false
	_root.visible = false
	if _preview_viewport != null:
		_preview_viewport.render_target_update_mode = SubViewport.UPDATE_DISABLED
	Input.set_mouse_mode(Input.MOUSE_MODE_VISIBLE)


func is_open() -> bool:
	return _open


func _unhandled_input(event: InputEvent) -> void:
	if not _open:
		return
	if event is InputEventKey:
		var k := event as InputEventKey
		if k.pressed and not k.echo and k.keycode == KEY_ESCAPE:
			close()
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
			_preview_mat.set_shader_parameter("charge_level", 0.0)
			_preview_mat.set_shader_parameter("pickable_pulse", 0.0)
			_preview_mat.set_shader_parameter("hit_flash", 0.0)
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
	for tab_def in [["JOGO", "game"], ["ÁUDIO", "audio"], ["VÍDEO", "video"], ["BOLA", "ball"]]:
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
	for tab_def in [["JOGO", "game"], ["ÁUDIO", "audio"], ["VÍDEO", "video"], ["BOLA", "ball"]]:
		var id := String(tab_def[1])
		var body_node := _make_scroll()
		body_node.visible = false
		body_node.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		content_host.add_child(body_node)
		_tab_bodies[id] = body_node
	_build_game_tab(_tab_bodies["game"])
	_build_audio_tab(_tab_bodies["audio"])
	_build_video_tab(_tab_bodies["video"])
	_build_ball_tab(_tab_bodies["ball"])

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

	v.add_child(_section("HUD"))
	_hud_option = _option_row(v, "Tema da HUD", ["PANEL BREAK", "PRINT LEAGUE", "HYPER INK"], [_hud_theme_name(_hud_theme)])
	_hud_option.item_selected.connect(func(idx: int) -> void:
		_hud_theme = ["panel", "zine", "hyper"][idx]
		_dirty = true
		_apply_hud()
	)
	v.add_child(_note("A troca de HUD também pode ser feita com F5. As opções não alteram a partida nem o balanceamento."))

	v.add_child(_section("ATALHOS"))
	var help := _label("WASD mover  ·  SHIFT correr  ·  MOUSE mirar  ·  LMB arremessar  ·  RMB pegar\nQ passar  ·  E especial  ·  F tapa/parry  ·  TAB trocar  ·  T smear  ·  ESC pausa\nF1 câmera dinâmica  ·  F2 perfil  ·  F3 lab da câmera  ·  F5 HUD  ·  F6 HUD Lab", 11, TEXT, HORIZONTAL_ALIGNMENT_LEFT, _body_font)
	help.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	v.add_child(help)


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
	_mute_toggle = _toggle_row(v, "Silenciar tudo", _muted)
	_mute_toggle.toggled.connect(func(on: bool) -> void:
		_muted = on
		_dirty = true
		_apply_audio()
		_update_toggle_text(_mute_toggle, on)
	)
	v.add_child(_note("O jogo usa áudio sintetizado em Master. Os efeitos são roteados para um bus SFX exclusivo; a música não existe neste protótipo."))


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
	_ball_outer_scroll = parent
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
	info.add_child(_note("As mudanças são aplicadas imediatamente em todas as 6 bolas, na bola carregada e nos efeitos já existentes."))

	var groups := HBoxContainer.new()
	groups.add_theme_constant_override("separation", 6)
	info.add_child(groups)
	for group_def in [["SUPERFÍCIE", "surface"], ["SHADER", "shader"], ["RASTRO", "trail"], ["IMPACTO", "impact"]]:
		var b := _small_tab(String(group_def[0]), String(group_def[1]))
		groups.add_child(b)
	var group_host := VBoxContainer.new()
	group_host.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	group_host.add_theme_constant_override("separation", 0)
	v.add_child(group_host)
	for group_def in [["surface", "SUPERFÍCIE"], ["shader", "SHADER"], ["trail", "RASTRO"], ["impact", "IMPACTO"]]:
		var gid := String(group_def[0])
		var gv := VBoxContainer.new()
		gv.visible = false
		gv.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		group_host.add_child(gv)
		_ball_group_bodies[gid] = gv
		var grid := GridContainer.new()
		grid.columns = 2
		grid.add_theme_constant_override("h_separation", 10)
		grid.add_theme_constant_override("v_separation", 8)
		grid.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		gv.add_child(grid)
		for def in BALL_COLORS:
			if String(def.group) != gid:
				continue
			grid.add_child(_make_color_card(def))
	_set_ball_group("surface")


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
		var trail: ShaderMaterial = b.get("_trail_mat")
		if trail != null:
			trail.set_shader_parameter("core_color", _with_alpha(_colors.trail_core, 0.84))
			trail.set_shader_parameter("edge_color", _with_alpha(_colors.trail_edge, 0.32))
		var sparks: ShaderMaterial = b.get("_sparks_mat")
		if sparks != null:
			sparks.set_shader_parameter("tint", _with_alpha(_colors.sparks, 0.88))
		var shadow = b.get("_shadow_node")
		if shadow != null and shadow is Node:
			var smat = shadow.get("_mat")
			if smat is ShaderMaterial:
				smat.set_shader_parameter("color", _with_alpha(_colors.contact_shadow, 0.32))
	for p in game.get("players"):
		if not is_instance_valid(p):
			continue
		var held: ShaderMaterial = p.get("_held_ball_mat")
		if held != null:
			_apply_ball_material(held)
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
	_preview_mat.set_shader_parameter("charge_level", 0.0)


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
	if cfg.load(SAVE_PATH) != OK:
		return
	_master = float(cfg.get_value("audio", "master", _master))
	_sfx = float(cfg.get_value("audio", "sfx", _sfx))
	_muted = bool(cfg.get_value("audio", "muted", _muted))
	_fullscreen = bool(cfg.get_value("video", "fullscreen", _fullscreen))
	_vsync = bool(cfg.get_value("video", "vsync", _vsync))
	_resolution = cfg.get_value("video", "resolution", _resolution)
	_fps_limit = int(cfg.get_value("video", "fps", _fps_limit))
	_ui_scale = float(cfg.get_value("video", "ui_scale", _ui_scale))
	_camera_dynamic = bool(cfg.get_value("camera", "dynamic", _camera_dynamic))
	_camera_profile = String(cfg.get_value("camera", "profile", _camera_profile))
	_shake_scale = float(cfg.get_value("camera", "shake_scale", _shake_scale))
	_hud_theme = String(cfg.get_value("hud", "theme", _hud_theme))
	for def in BALL_COLORS:
		var key := String(def.key)
		var html := String(cfg.get_value("ball_colors", key, (def.default as Color).to_html(true)))
		var c: Color = Color.from_string(html, def.default)
		c.a = 1.0
		_colors[key] = c


func _save_config() -> void:
	if not _dirty:
		return
	var cfg := ConfigFile.new()
	cfg.set_value("audio", "master", _master)
	cfg.set_value("audio", "sfx", _sfx)
	cfg.set_value("audio", "muted", _muted)
	cfg.set_value("video", "fullscreen", _fullscreen)
	cfg.set_value("video", "vsync", _vsync)
	cfg.set_value("video", "resolution", _resolution)
	cfg.set_value("video", "fps", _fps_limit)
	cfg.set_value("video", "ui_scale", _ui_scale)
	cfg.set_value("camera", "dynamic", _camera_dynamic)
	cfg.set_value("camera", "profile", _camera_profile)
	cfg.set_value("camera", "shake_scale", _shake_scale)
	cfg.set_value("hud", "theme", _hud_theme)
	for def in BALL_COLORS:
		var key := String(def.key)
		cfg.set_value("ball_colors", key, (_colors[key] as Color).to_html(true))
	cfg.save(SAVE_PATH)
	_dirty = false


func _reset_defaults() -> void:
	_master = 0.85
	_sfx = 0.9
	_muted = false
	_fullscreen = false
	_vsync = true
	_resolution = Vector2i(1600, 900)
	_fps_limit = 0
	_ui_scale = 1.0
	_camera_dynamic = true
	_camera_profile = "ACTION"
	_shake_scale = 1.0
	_hud_theme = "panel"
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
	_apply_audio()
	_apply_video()
	_apply_camera()
	_apply_hud()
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
	await _scroll_ball_group("surface", true)
	await _game_capture("options_ball_surface_bottom")
	await _scroll_ball_group("surface", false)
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
	await _scroll_ball_group("trail", true)
	await _game_capture("options_ball_trail_bottom")
	await _scroll_ball_group("trail", false)
	_set_ball_group("impact")
	_set_ball_color("impact_ring", Color(1.0, 0.72, 0.25))
	_set_ball_color("impact_dust", Color(0.92, 0.9, 0.78))
	_set_ball_color("sonic_core", Color(1.0, 0.6, 0.18))
	_set_ball_color("sonic_edge", Color(1.0, 0.9, 0.55))
	await get_tree().create_timer(0.3).timeout
	await _game_capture("options_ball_impact")
	await _scroll_ball_group("impact", true)
	await _game_capture("options_ball_impact_bottom")
	await _scroll_ball_group("impact", false)
	_set_ball_group("shader")
	await get_tree().create_timer(0.2).timeout
	await _game_capture("options_ball_shader")
	await _scroll_ball_group("shader", true)
	await _game_capture("options_ball_shader_bottom")
	await _scroll_ball_group("shader", false)
	await get_tree().create_timer(0.2).timeout
	close(false)
	game.start_match()
	await get_tree().create_timer(0.8).timeout
	await _game_capture("options_in_game")
	await get_tree().create_timer(1.0).timeout
	await _game_capture("options_in_game_2")
	await get_tree().create_timer(0.2).timeout


func _scroll_ball_group(_group: String, bottom: bool) -> void:
	if _ball_outer_scroll == null:
		return
	await get_tree().process_frame
	await get_tree().process_frame
	var bar := _ball_outer_scroll.get_v_scroll_bar()
	_ball_outer_scroll.scroll_vertical = int(bar.max_value) if bottom else 0
	await get_tree().process_frame
	await get_tree().create_timer(0.08).timeout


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
