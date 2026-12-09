extends Node3D

const SupportTerritory = preload("res://scripts/support_territory.gd")
const PlayerScript = preload("res://scripts/player.gd")
const BallScript = preload("res://scripts/ball.gd")
const CameraEngine = preload("res://scripts/camera/camera_engine.gd")
const CameraNoise = preload("res://scripts/camera/camera_noise.gd")
const OptionsMenuScript = preload("res://scripts/options_menu.gd")
const FilterControllerScript = preload("res://scripts/filters/filter_controller.gd")
const FilterCatalog = preload("res://scripts/filters/filter_catalog.gd")
const HudEventsScript = preload("res://hud/core/hud_event_bus.gd")
const HudControllerScript = preload("res://hud/core/hud_controller.gd")
const HudLabScene: PackedScene = preload("res://hud/lab/hud_lab.tscn")
const ATMO_SCENE: PackedScene = preload("res://vfx/game_vfx/court_atmosphere.tscn")
const GUARDIAN_SCENE: PackedScene = preload("res://assets/models/therion_arena_guardian.glb")
const RockArena = preload("res://scripts/arena/rock_arena.gd")
const DASH_SCENE: PackedScene = preload("res://vfx/game_vfx/dash_trail.tscn")
const IMPACT_PUFF_SCENE: PackedScene = preload("res://vfx/game_vfx/impact_puff.tscn")
const PowerClashDirectorScript = preload("res://scripts/fx/power_clash_director.gd")
const SkyCounterFXScript = preload("res://scripts/fx/sky_counter_fx.gd")
const StatsSystemScript = preload("res://scripts/stats/character_stats_system.gd")
const StatsRules = preload("res://scripts/stats/stat_rules.gd")
const StatsDefense = preload("res://scripts/stats/defensive_resolution.gd")
const PROFILE_BALANCED = preload("res://data/character_stats/balanced.tres")
const PROFILE_ARTILLERY = preload("res://data/character_stats/artillery.tres")
const PROFILE_FORTRESS = preload("res://data/character_stats/fortress.tres")
const PROFILE_ACROBAT = preload("res://data/character_stats/acrobat.tres")
const PROFILE_DUELIST = preload("res://data/character_stats/duelist.tres")
const PROFILE_GHOST = preload("res://data/character_stats/ghost.tres")
const PROFILE_INTERCEPTOR = preload("res://data/character_stats/interceptor.tres")
const PROFILE_TITAN = preload("res://data/character_stats/titan.tres")
const STATS_PROFILES := {
	"balanced": PROFILE_BALANCED,
	"artillery": PROFILE_ARTILLERY,
	"fortress": PROFILE_FORTRESS,
	"acrobat": PROFILE_ACROBAT,
	"duelist": PROFILE_DUELIST,
	"ghost": PROFILE_GHOST,
	"interceptor": PROFILE_INTERCEPTOR,
	"titan": PROFILE_TITAN,
}

enum MatchState { MENU, PLAYING, PAUSED, RESULT }

const COURT_HX := SupportTerritory.COURT_HX
const COURT_HZ := SupportTerritory.COURT_HZ
const OUTER_Z := SupportTerritory.OUTER_Z
const OUTER_X := SupportTerritory.OUTER_X
const FLOOR_HX := 22.0
const FLOOR_HZ := 13.0
const MATCH_TIME := 180.0
const BALL_COUNT := 6
const SFX_POOL_SIZE := 3

## Propriedades fisicas da bola (ver scripts/ball.gd em _ready).
## O damping do corpo combina com o default do projeto; por isso o solver soma
## os dois. Mantidos aqui para o calculo balistico e os testes.
const BALL_LINEAR_DAMP := 0.25
const BALL_GRAVITY_SCALE := 0.5
const THROW_MOMENTUM_TRANSFER := 0.35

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

var match_state: int = MatchState.MENU
var time_left := MATCH_TIME
var _match_id := 0
var _result_show_token := 0
## Shake de camera em KO/cadeia distantes do humano (opcao nas configuracoes).
var distant_camera_events := true
## Cadeia conserva energia por padrao; o modo explosivo fica como alternativa.
var knockback_energy_conservation := true
var _autoplay := false
var _lock_aim := false
var _last_aim := Vector3.ZERO
var _cam_shake := 0.0
var camera_shake_scale := 1.0
var _hitstop_ticks := 0
var _hitstop_nodes: Array = []
var _capture_focus: Node3D = null

# SKY COUNTER — aquisição centralizada de tempo (escala anterior preservada).
var _slow_motion_active := false
var _slow_motion_owner: Object = null
var _slow_motion_saved_scale := 1.0
var _slow_motion_saved_ticks := 60
var _sky_shot_active := false
var _sky_shot_owner: Object = null
var _sky_shot_session := 0
var _sky_shot_saved_ticks := 60
var _sky_shot_deadline := 0

var players: Array = []
var inner_team: Array = [[], []]
var outer_team: Array = [[], []]
var balls: Array = []
var human: Node = null
var power_clash_director: Node = null
var _human_dash: Node3D = null
## Character Stats V1: uma fachada por partida, um runtime por personagem.
var character_stats = StatsSystemScript.new()
## Overrides de ficha por nome de no (String -> Resource ou id). Vazio = balanced.
var character_profile_overrides: Dictionary = {}

var inner_spawns: Array = []
var outer_spawns: Array = []

var camera: Camera3D
var camera_engine = null
var options_menu = null
var filter_fx = null
var reticle: Node3D
var aim_point := Vector3.ZERO
var _camera_lab_root: Control = null
var _camera_lab_bg: ColorRect = null
var _camera_lab_label: Label = null
var _camera_lab_visible := false
var _camera_event_last: Dictionary = {}
var _baseline_noise = CameraNoise.new(0x51A7C0DE)
var _baseline_noise_time := 0.0
const CAMERA_EVENT_MAX_DIST := 9.0
const CAMERA_EVENT_DEDUPE_S := 0.085

var title_font: SystemFont
var body_font: SystemFont

var hud_root: Control
var legacy_hud_root: Control
var hud_events: Node
var hud_controller: Control
var hud_lab: Node
var stats_status_label: Label
var name_labels: Array = [[], []]
var hp_bars: Array = [[], []]
var hp_texts: Array = [[], []]
var timer_label: Label
var special_pips: Array = []
var special_hint: Label
var ball_hint: Label
var announce_label: Label
var _announce_timer := 0.0

var menu_root: Control
var result_root: Control
var pause_root: Control
var result_title: Label
var result_sub: Label
var menu_play_button: Button

var _audio_pools: Dictionary = {}
var _audio_idx: Dictionary = {}
var _atmo: Node = null

func _ready() -> void:
	randomize()
	process_mode = Node.PROCESS_MODE_ALWAYS
	RenderingServer.set_default_clear_color(Color("#0a1014"))
	get_window().title = "Dodgeball 3v3 — protótipo Battle Dodgeball"
	title_font = SystemFont.new()
	title_font.font_names = PackedStringArray(["Arial Black", "Impact", "Segoe UI", "Noto Sans"])
	body_font = SystemFont.new()
	body_font.font_names = PackedStringArray(["Segoe UI", "Noto Sans", "Arial"])

	_build_world()
	var atmo := ATMO_SCENE.instantiate()
	add_child(atmo)
	_atmo = atmo
	_build_camera()
	hud_events = HudEventsScript.new()
	hud_events.name = "HudEvents"
	hud_events.process_mode = Node.PROCESS_MODE_ALWAYS
	add_child(hud_events)
	_build_players()
	_build_balls()
	_build_power_clash()
	_build_reticle()
	_build_ui()
	_build_camera_lab()
	_build_audio()
	_build_filter_fx()
	_build_options_menu()
	show_menu()
	_snap_camera()
	_handle_cmdline.call_deferred()

func _process(delta: float) -> void:
	if _sky_shot_active and Time.get_ticks_msec() > _sky_shot_deadline:
		release_sky_shot_boost()
	var sky_cam := false
	for p in players:
		if is_instance_valid(p):
			var sc = p.get("sky_counter")
			if sc != null and bool(sc.call("is_camera_active")):
				sky_cam = true
				break
	if not sky_cam:
		_update_camera(delta)
	if match_state == MatchState.PLAYING:
		if _hitstop_ticks <= 0:
			time_left -= delta
			if time_left <= 0.0:
				time_left = 0.0
				_end_by_time()
		_update_time_label()
		_update_ball_hint()
		var sky = human.get("sky_counter") if human != null and is_instance_valid(human) else null
		if sky != null and bool(sky.call("is_air_lock")):
			if not _lock_aim:
				var sp := _mouse_height_point(1.05)
				sky.call("set_aim_point", sp)
			if reticle:
				reticle.visible = false
		elif human and human.is_human and human.alive and not _lock_aim:
			var p := _mouse_court_point()
			aim_point = p
			if reticle:
				reticle.visible = true
				reticle.global_position = Vector3(p.x, 0.045, p.z)
				var charge_now: float = float(human.get_throw_charge()) if human.has_method("get_throw_charge") else 0.0
				reticle.rotation.y += delta * (2.6 + charge_now * 9.0 if human.has_ball else 0.8)
				var s := (1.0 + charge_now * 0.35) + (0.08 * sin(Time.get_ticks_msec() * (0.01 + charge_now * 0.02)) if human.has_ball else 0.0)
				reticle.scale = Vector3(s, 1.0, s)
		else:
			if reticle:
				reticle.visible = false
	else:
		if reticle:
			reticle.visible = false

	_update_stats_status_label()
	if _announce_timer > 0.0:
		_announce_timer -= delta
		if announce_label:
			announce_label.modulate.a = clampf(_announce_timer * 2.0, 0.0, 1.0)
			if _announce_timer <= 0.0:
				announce_label.visible = false

# Hitstop em ticks de física (60 Hz por padrão): 12 ticks = 0,2 s.
# Congela jogadores e bolas diretamente, sem pausar a árvore:
# câmera, HUD, timers e menu de pausa continuam funcionando.
func _start_hitstop(ticks: int) -> void:
	if match_state != MatchState.PLAYING:
		return
	if _hitstop_ticks <= 0:
		_hitstop_nodes.clear()
		for p in players:
			if is_instance_valid(p):
				_hitstop_nodes.append({"node": p, "mode": p.process_mode})
				p.process_mode = Node.PROCESS_MODE_DISABLED
		for b in balls:
			if is_instance_valid(b):
				_hitstop_nodes.append({"node": b, "mode": b.process_mode, "freeze": b.freeze, "lin": b.linear_velocity, "ang": b.angular_velocity})
				b.process_mode = Node.PROCESS_MODE_DISABLED
				b.freeze = true
	_hitstop_ticks = maxi(_hitstop_ticks, ticks)

func _end_hitstop() -> void:
	_hitstop_ticks = 0
	for entry in _hitstop_nodes:
		var node = entry.get("node")
		if is_instance_valid(node):
			node.process_mode = int(entry.get("mode", Node.PROCESS_MODE_PAUSABLE))
			if entry.has("freeze") and node is RigidBody3D:
				var was_frozen := bool(entry["freeze"])
				node.freeze = was_frozen
				if not was_frozen:
					node.linear_velocity = entry.get("lin", Vector3.ZERO)
					node.angular_velocity = entry.get("ang", Vector3.ZERO)
	_hitstop_nodes.clear()

func _physics_process(delta: float) -> void:
	# Relogio autoritativo do Character Stats: roda antes do retorno de hitstop.
	character_stats.advance_physics(_match_id, Engine.get_physics_frames(), delta,
		match_state == MatchState.PLAYING, _hitstop_ticks > 0)
	if _hitstop_ticks <= 0:
		return
	if match_state != MatchState.PLAYING:
		_end_hitstop()
		return
	_hitstop_ticks -= 1
	if _hitstop_ticks <= 0:
		_end_hitstop()

func _unhandled_input(event: InputEvent) -> void:
	if options_menu != null and options_menu.is_open():
		if event is InputEventKey:
			var ok := event as InputEventKey
			if ok.pressed and not ok.echo and ok.keycode == KEY_ESCAPE:
				if options_menu.has_method("handle_escape"):
					options_menu.handle_escape()
				else:
					options_menu.close()
				get_viewport().set_input_as_handled()
		return
	if event is InputEventMouseButton:
		var mb := event as InputEventMouseButton
		if mb.pressed:
			if mb.button_index == MOUSE_BUTTON_LEFT and match_state == MatchState.PLAYING and human and human.is_human:
				var sky = human.get("sky_counter")
				if sky != null and bool(sky.call("is_air_lock")):
					human.request_sky_strike()
					get_viewport().set_input_as_handled()
					return
				human.request_throw()
				get_viewport().set_input_as_handled()
			elif mb.button_index == MOUSE_BUTTON_RIGHT and match_state == MatchState.PLAYING and human and human.is_human:
				if human.has_ball and int(human.get("_throw_phase")) == 1 and human.has_method("request_feint"):
					human.request_feint()
				else:
					human.request_catch()
				get_viewport().set_input_as_handled()
		else:
			if mb.button_index == MOUSE_BUTTON_LEFT and match_state == MatchState.PLAYING and human and human.is_human:
				if human.has_method("release_throw_input"):
					human.release_throw_input()
		return
	if event is InputEventKey:
		var k := event as InputEventKey
		if not k.pressed or k.echo:
			return
		if k.keycode == KEY_F1:
			_toggle_camera_engine()
			get_viewport().set_input_as_handled()
			return
		elif k.keycode == KEY_F2:
			_cycle_camera_profile()
			get_viewport().set_input_as_handled()
			return
		elif k.keycode == KEY_F3:
			_toggle_camera_lab()
			get_viewport().set_input_as_handled()
			return
		elif k.keycode == KEY_F9:
			if _camera_lab_visible:
				_set_camera_profile("KINETIC")
				get_viewport().set_input_as_handled()
			return
		elif k.keycode == KEY_F10:
			if _camera_lab_visible:
				_set_camera_profile("TACTICAL+")
				get_viewport().set_input_as_handled()
			return
		elif k.keycode == KEY_F11:
			if _camera_lab_visible:
				_save_camera_profile()
				get_viewport().set_input_as_handled()
			return
		elif camera_engine != null and camera_engine.is_enabled() and k.keycode == KEY_BRACKETLEFT:
			_adjust_camera("fov_speed_gain", -0.25)
			get_viewport().set_input_as_handled()
			return
		elif camera_engine != null and camera_engine.is_enabled() and k.keycode == KEY_BRACKETRIGHT:
			_adjust_camera("fov_speed_gain", 0.25)
			get_viewport().set_input_as_handled()
			return
		elif camera_engine != null and camera_engine.is_enabled() and k.keycode == KEY_MINUS:
			_adjust_camera("distance_gain", -0.005)
			get_viewport().set_input_as_handled()
			return
		elif camera_engine != null and camera_engine.is_enabled() and k.keycode == KEY_EQUAL:
			_adjust_camera("distance_gain", 0.005)
			get_viewport().set_input_as_handled()
			return
		elif camera_engine != null and camera_engine.is_enabled() and k.keycode == KEY_COMMA:
			_adjust_camera("anticipation_gain", -0.05)
			get_viewport().set_input_as_handled()
			return
		elif camera_engine != null and camera_engine.is_enabled() and k.keycode == KEY_PERIOD:
			_adjust_camera("anticipation_gain", 0.05)
			get_viewport().set_input_as_handled()
			return
		elif camera_engine != null and camera_engine.is_enabled() and k.keycode == KEY_SEMICOLON:
			_adjust_camera("yaw_gain", -0.25)
			get_viewport().set_input_as_handled()
			return
		elif camera_engine != null and camera_engine.is_enabled() and k.keycode == KEY_APOSTROPHE:
			_adjust_camera("yaw_gain", 0.25)
			get_viewport().set_input_as_handled()
			return
		elif camera_engine != null and camera_engine.is_enabled() and k.keycode == KEY_SLASH:
			_adjust_camera("roll_gain", -0.05 if k.shift_pressed else 0.05)
			get_viewport().set_input_as_handled()
			return
		if k.keycode == KEY_ESCAPE:
			if match_state == MatchState.PLAYING:
				_set_paused(true)
				get_viewport().set_input_as_handled()
			elif match_state == MatchState.PAUSED:
				_set_paused(false)
				get_viewport().set_input_as_handled()
		elif k.keycode == KEY_F6:
			_toggle_hud_lab()
			get_viewport().set_input_as_handled()
		elif k.keycode == KEY_TAB and match_state == MatchState.PLAYING:
			if not _autoplay:
				_switch_controlled()
			get_viewport().set_input_as_handled()
		elif k.keycode == KEY_Q and match_state == MatchState.PLAYING and human and human.is_human:
			human.request_pass()
			get_viewport().set_input_as_handled()
		elif k.keycode == KEY_E and match_state == MatchState.PLAYING and human and human.is_human:
			human.request_special()
			get_viewport().set_input_as_handled()
		elif k.keycode == KEY_SPACE and match_state == MatchState.PLAYING and human and human.is_human:
			if human.has_method("request_sky_jump") and human.request_sky_jump():
				get_viewport().set_input_as_handled()
				return
		elif k.keycode == KEY_F and match_state == MatchState.PLAYING and human and human.is_human:
			if human.request_parry():
				_announce("TAPA PRONTO", 0.35)
			get_viewport().set_input_as_handled()
		elif k.keycode == KEY_C and match_state == MatchState.PLAYING and human and human.is_human:
			var d_dir: Vector3 = human.get_move_intent()
			if human.request_dodge(d_dir):
				_announce("ESQUIVA!", 0.35)
			get_viewport().set_input_as_handled()
		elif k.keycode == KEY_V and match_state == MatchState.PLAYING:
			_toggle_dodge_vfx_style()
			get_viewport().set_input_as_handled()
		elif k.keycode == KEY_T and match_state == MatchState.PLAYING:
			trigger_smear_all()
			get_viewport().set_input_as_handled()
		elif k.keycode == KEY_F12:
			_capture("user")
			get_viewport().set_input_as_handled()

func is_playing() -> bool:
	return match_state == MatchState.PLAYING

func is_clash_clock_running() -> bool:
	return match_state == MatchState.PLAYING and _hitstop_ticks <= 0


# ============================================================
# SKY COUNTER — relógios reais
# ============================================================
func acquire_slow_motion(owner: Object, scale: float = 0.16, ticks: int = 360) -> bool:
	if owner == null:
		return false
	if _slow_motion_active:
		return _slow_motion_owner == owner
	_slow_motion_saved_scale = Engine.time_scale
	_slow_motion_saved_ticks = Engine.physics_ticks_per_second
	_slow_motion_owner = owner
	_slow_motion_active = true
	Engine.time_scale = maxf(scale, 0.01)
	Engine.physics_ticks_per_second = clampi(ticks, 60, 480)
	return true


func release_slow_motion(owner: Object) -> void:
	if not _slow_motion_active or _slow_motion_owner != owner:
		return
	Engine.time_scale = _slow_motion_saved_scale
	Engine.physics_ticks_per_second = _slow_motion_saved_ticks
	_slow_motion_active = false
	_slow_motion_owner = null


func begin_sky_shot_boost(owner: Object, session: int, ticks: int = 240) -> bool:
	if owner == null:
		return false
	if _sky_shot_active:
		return _sky_shot_owner == owner and _sky_shot_session == session
	_sky_shot_saved_ticks = Engine.physics_ticks_per_second
	_sky_shot_owner = owner
	_sky_shot_session = session
	_sky_shot_active = true
	Engine.physics_ticks_per_second = clampi(ticks, 60, 480)
	_sky_shot_deadline = Time.get_ticks_msec() + 4000
	return true


func release_sky_shot_boost(owner: Object = null, session: int = 0) -> void:
	if not _sky_shot_active:
		return
	if owner != null and owner != _sky_shot_owner:
		return
	if session != 0 and session != _sky_shot_session:
		return
	Engine.physics_ticks_per_second = _sky_shot_saved_ticks
	_sky_shot_active = false
	_sky_shot_owner = null
	_sky_shot_session = 0


func force_release_sky_time() -> void:
	if _slow_motion_active:
		Engine.time_scale = _slow_motion_saved_scale
		Engine.physics_ticks_per_second = _slow_motion_saved_ticks
		_slow_motion_active = false
		_slow_motion_owner = null
	if _sky_shot_active:
		Engine.physics_ticks_per_second = _sky_shot_saved_ticks
		_sky_shot_active = false
		_sky_shot_owner = null
		_sky_shot_session = 0


func _cancel_sky_for_ball(ball: Node, reason: String) -> void:
	for p in players:
		if not is_instance_valid(p):
			continue
		var sky = p.get("sky_counter")
		if sky != null and sky.has_method("on_ball_interfered"):
			sky.call("on_ball_interfered", ball, reason)

func get_power_clash_director() -> Node:
	return power_clash_director

func set_clash_camera_envelope(value: float, contact: Vector3 = Vector3.ZERO) -> void:
	if camera_engine != null and camera_engine.has_method("set_clash_context"):
		camera_engine.set_clash_context(contact, clampf(value, 0.0, 1.0))

func _build_power_clash() -> void:
	if power_clash_director != null and is_instance_valid(power_clash_director):
		return
	power_clash_director = PowerClashDirectorScript.new()
	power_clash_director.name = "PowerClashDirector"
	add_child(power_clash_director)
	power_clash_director.setup(self)

func add_camera_shake(amount: float) -> void:
	amount *= camera_shake_scale
	if amount <= 0.0:
		return
	if camera_engine != null and camera_engine.is_enabled():
		camera_engine.add_impulse("shake", clampf(amount * 2.0, 0.0, 2.0))
		return
	_cam_shake = minf(_cam_shake + amount, 0.65)

func get_camera_movement_basis() -> Basis:
	if camera_engine != null and camera_engine.is_enabled():
		return camera_engine.get_movement_basis()
	if camera != null and is_instance_valid(camera):
		return camera.global_basis
	return Basis.IDENTITY

func on_camera_event(kind: String, strength: float = 1.0, data: Dictionary = {}) -> void:
	if camera_engine == null or not camera_engine.is_enabled():
		return
	var key := kind.to_lower()
	var pos_v = data.get("position", null)
	var has_pos := pos_v is Vector3
	var pos := Vector3.ZERO
	if has_pos:
		pos = pos_v
		if not pos.is_finite():
			has_pos = false
	# Não dispara efeito intenso para acontecimento distante/irrelevante.
	if has_pos:
		var ref: Node = human if human != null and is_instance_valid(human) else _camera_focus()
		if ref is Node3D and is_instance_valid(ref):
			if pos.distance_to((ref as Node3D).global_position) > CAMERA_EVENT_MAX_DIST:
				return
	# Dedupe de impulsos duplicados do mesmo acontecimento (ex.: parry/catch emitidos
	# por main.gd e player.gd no mesmo frame).
	var now := Time.get_ticks_msec() / 1000.0
	var last: Dictionary = _camera_event_last.get(key, {})
	if not last.is_empty():
		var dt_event := now - float(last.get("time", -10.0))
		if dt_event < CAMERA_EVENT_DEDUPE_S:
			var last_pos_v = last.get("pos", null)
			if not has_pos or not (last_pos_v is Vector3) or pos.distance_to(last_pos_v) < 1.6:
				return
	_camera_event_last[key] = {"time": now, "pos": pos if has_pos else Vector3.ZERO}
	camera_engine.add_impulse(kind, strength, data)

func on_player_ball_changed(player: Node) -> void:
	if player == human:
		_update_special()
		_update_ball_hint()

# ============================================================
# mundo
# ============================================================
func _flat(color: Color) -> StandardMaterial3D:
	return MeshUtils.mat(color, {"unshaded": true})

func _box_mesh(size: Vector3, pos: Vector3, color: Color, parent: Node = null, shadows: bool = false) -> MeshInstance3D:
	var m := MeshInstance3D.new()
	var box := BoxMesh.new()
	box.size = size
	m.mesh = box
	m.material_override = _flat(color)
	m.position = pos
	if not shadows:
		m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	if parent:
		parent.add_child(m)
	else:
		add_child(m)
	return m

func _surface(size: Vector3, pos: Vector3, color: Color, parent: Node, roughness: float = 0.78) -> MeshInstance3D:
	var mesh := _box_mesh(size, pos, color, parent, true)
	var mat := StandardMaterial3D.new()
	mat.albedo_color = color
	mat.roughness = roughness
	mesh.material_override = mat
	return mesh


func _build_world() -> void:
	var world := Node3D.new()
	world.name = "CourtArena"
	add_child(world)
	var env_node := WorldEnvironment.new()
	var env := Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color("#0a1014")
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color("#becbd4")
	env.ambient_light_energy = 0.65
	env_node.environment = env
	world.add_child(env_node)
	var key := DirectionalLight3D.new()
	key.rotation_degrees = Vector3(-58.0, -35.0, 0.0)
	key.light_color = Color("#fff1db")
	key.light_energy = 1.05
	key.shadow_enabled = true
	world.add_child(key)

	# piso grande
	var floor_body := StaticBody3D.new()
	floor_body.collision_layer = 1
	floor_body.collision_mask = 0
	var col := CollisionShape3D.new()
	var fshape := BoxShape3D.new()
	fshape.size = Vector3(FLOOR_HX * 2.0, 0.4, FLOOR_HZ * 2.0)
	col.shape = fshape
	col.position.y = -0.2
	floor_body.add_child(col)
	world.add_child(floor_body)

	_surface(Vector3(FLOOR_HX * 2.0, 0.4, FLOOR_HZ * 2.0), Vector3(0, -0.2, 0), Color("#17222a"), world)
	# Court floor, both side corridors and both back corridors, with team ownership.
	_surface(Vector3(COURT_HX, 0.02, COURT_HZ * 2.0), Vector3(COURT_HX * 0.5, 0.001, 0), Color("#2b5050"), world)
	_surface(Vector3(COURT_HX, 0.02, COURT_HZ * 2.0), Vector3(-COURT_HX * 0.5, 0.001, 0), Color("#3d3531"), world)
	var lane_depth := OUTER_Z + 0.7 - COURT_HZ + 0.35
	var rear_depth := OUTER_X + 0.7 - COURT_HX + 0.35
	for team in range(2):
		var side := SupportTerritory.side(team)
		var color := Color("#30534f") if team == 0 else Color("#68463a")
		var accent := TEAL_LIGHT if team == 0 else TERRA_LIGHT
		for z_sign in [-1.0, 1.0]:
			_surface(Vector3(COURT_HX, 0.02, lane_depth), Vector3(side * COURT_HX * 0.5, 0.001, z_sign * (COURT_HZ + lane_depth * 0.5)), color, world)
			_box_mesh(Vector3(COURT_HX, 0.012, 0.09), Vector3(side * COURT_HX * 0.5, 0.025, z_sign * (COURT_HZ + lane_depth)), accent, world)
		_surface(Vector3(rear_depth, 0.02, (COURT_HZ + lane_depth) * 2.0), Vector3(side * (COURT_HX + rear_depth * 0.5), 0.001, 0), color, world)
		_box_mesh(Vector3(0.09, 0.012, (COURT_HZ + lane_depth) * 2.0), Vector3(side * (COURT_HX + rear_depth), 0.025, 0), accent, world)
		# Three clearly visible, matching formation marks, flush with the floor.
		for index in range(3):
			var mark := SupportTerritory.spawn(team, index)
			for offset in [-0.55, 0.55]:
				_box_mesh(Vector3(1.1, 0.012, 0.07), Vector3(mark.x, 0.025, mark.z + offset), accent, world)
				_box_mesh(Vector3(0.07, 0.012, 1.1), Vector3(mark.x + offset, 0.025, mark.z), accent, world)

	# linhas
	var line_color := Color("#e9edd8")
	_box_mesh(Vector3(COURT_HX * 2.0, 0.015, 0.08), Vector3(0, 0.025, COURT_HZ), line_color, world)
	_box_mesh(Vector3(COURT_HX * 2.0, 0.015, 0.08), Vector3(0, 0.025, -COURT_HZ), line_color, world)
	_box_mesh(Vector3(0.08, 0.015, COURT_HZ * 2.0), Vector3(COURT_HX, 0.025, 0), line_color, world)
	_box_mesh(Vector3(0.08, 0.015, COURT_HZ * 2.0), Vector3(-COURT_HX, 0.025, 0), line_color, world)
	_box_mesh(Vector3(0.08, 0.015, COURT_HZ * 2.0), Vector3(0, 0.025, 0), line_color, world)
	# quadrado central
	for zz in [-2.4, 2.4]:
		_box_mesh(Vector3(4.8, 0.015, 0.07), Vector3(0, 0.025, zz), line_color, world)
	for xx in [-2.4, 2.4]:
		_box_mesh(Vector3(0.07, 0.015, 4.8), Vector3(xx, 0.025, 0), line_color, world)

	# Colisao invisivel das muralhas. A parede visivel e feita de rochas 3D em
	# RockArena; a face da colisao continua exatamente onde era (bolas quicam
	# antes de entrar nas pedras).
	var wall_defs := [
		[Vector3(FLOOR_HX * 2.0, 2.4, 0.5), Vector3(0, 0.7, FLOOR_HZ)],
		[Vector3(FLOOR_HX * 2.0, 2.4, 0.5), Vector3(0, 0.7, -FLOOR_HZ)],
		[Vector3(0.5, 2.4, FLOOR_HZ * 2.0), Vector3(FLOOR_HX, 0.7, 0)],
		[Vector3(0.5, 2.4, FLOOR_HZ * 2.0), Vector3(-FLOOR_HX, 0.7, 0)],
	]
	for wd in wall_defs:
		var wsize: Vector3 = wd[0]
		var wpos: Vector3 = wd[1]
		wpos.y = wsize.y * 0.5
		var wb := StaticBody3D.new()
		wb.collision_layer = 1
		wb.collision_mask = 0
		var wc := CollisionShape3D.new()
		var ws := BoxShape3D.new()
		ws.size = wsize
		wc.shape = ws
		wc.position = wpos
		wb.add_child(wc)
		world.add_child(wb)

	_build_arena_guardians(world)
	RockArena.build(world)


## Sentinel statues behind both end walls. Decorative only: they sit outside
## the playable floor and carry no collision.
func _build_arena_guardians(world: Node3D) -> void:
	var guardians := Node3D.new()
	guardians.name = "ArenaGuardians"
	world.add_child(guardians)
	for team in range(2):
		# Inner teams own +X (team 0) and -X (team 1); the support territory
		# uses the opposite side, so the statues follow the court halves here.
		var side := 1.0 if team == 0 else -1.0
		var stone := Color("#63b8aa") if team == 0 else Color("#d4947c")
		var center_x := side * (FLOOR_HX + 2.3)
		# Plinth: the wall hides the base, so only the upper body reads in-game.
		_surface(Vector3(4.4, 1.1, 3.0), Vector3(center_x, 0.55, 0.0), Color("#2f3a3e"), guardians, 0.94)
		var statue: Node3D = GUARDIAN_SCENE.instantiate()
		statue.name = "Guardian_%d" % team
		statue.position = Vector3(center_x, 1.1, 0.0)
		statue.rotation.y = PI if team == 0 else 0.0
		statue.scale = Vector3.ONE * 5.5
		var stone_mat := StandardMaterial3D.new()
		stone_mat.albedo_color = stone
		stone_mat.roughness = 0.92
		stone_mat.metallic = 0.0
		# A small emissive lift keeps the sentinel readable against the dark
		# backdrop and through the print/CRT filters without becoming a lamp.
		stone_mat.emission_enabled = true
		stone_mat.emission = stone * 0.34
		for mesh in statue.find_children("*", "MeshInstance3D", true, false):
			(mesh as MeshInstance3D).material_override = stone_mat
		guardians.add_child(statue)

func _build_camera() -> void:
	camera = Camera3D.new()
	camera.projection = Camera3D.PROJECTION_PERSPECTIVE
	camera.fov = 72.0
	camera.near = 0.05
	camera.far = 160.0
	camera.position = Vector3(12, 3, 1)
	add_child(camera)
	camera.current = true
	camera_engine = CameraEngine.new()
	camera_engine.setup(self, camera)

func _build_reticle() -> void:
	reticle = Node3D.new()
	var mat := _flat(YELLOW)
	for i in range(4):
		var m := MeshInstance3D.new()
		var b := BoxMesh.new()
		if i < 2:
			b.size = Vector3(0.7, 0.015, 0.06)
		else:
			b.size = Vector3(0.06, 0.015, 0.7)
		m.mesh = b
		m.material_override = mat
		m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		if i == 0: m.position = Vector3(0, 0, 0.32)
		if i == 1: m.position = Vector3(0, 0, -0.32)
		if i == 2: m.position = Vector3(0.32, 0, 0)
		if i == 3: m.position = Vector3(-0.32, 0, 0)
		reticle.add_child(m)
	add_child(reticle)
	reticle.visible = false

# ============================================================
# elenco
# ============================================================
func _build_players() -> void:
	inner_spawns = [
		[Vector3(8, 0.03, 0), Vector3(14, 0.03, -5), Vector3(14, 0.03, 5)],
		[Vector3(-8, 0.03, 0), Vector3(-14, 0.03, 5), Vector3(-14, 0.03, -5)]
	]
	outer_spawns = [[], []]
	for team in range(2):
		for index in range(3):
			outer_spawns[team].append(SupportTerritory.spawn(team, index))
	for team in range(2):
		for i in range(3):
			var p = PlayerScript.new()
			p.name = "Inner_%d_%d" % [team, i]
			add_child(p)
			p.configure(self, team, 0, i, inner_spawns[team][i], team == 0 and i == 0)
			inner_team[team].append(p)
			players.append(p)
	for team in range(2):
		for i in range(3):
			var p = PlayerScript.new()
			p.name = "Outer_%d_%d" % [team, i]
			add_child(p)
			p.configure(self, team, 1, i, outer_spawns[team][i], false)
			outer_team[team].append(p)
			players.append(p)
	human = inner_team[0][0]
	_human_dash = DASH_SCENE.instantiate() as Node3D
	_attach_human_dash(human)

# ============================================================
# Character Stats V1
# ============================================================
func _profile_for_player(p: Node) -> Resource:
	if p == null:
		return PROFILE_BALANCED
	var override = character_profile_overrides.get(String(p.name), null)
	if override is String or override is StringName:
		return STATS_PROFILES.get(String(override), PROFILE_BALANCED)
	if override is Resource:
		return override
	return PROFILE_BALANCED


func set_character_profile(character_name: String, profile) -> void:
	if profile == null:
		character_profile_overrides.erase(character_name)
	else:
		character_profile_overrides[character_name] = profile


func stats_snapshot_for(character_name: String) -> Dictionary:
	return character_stats.snapshot(StringName(character_name))


func apply_character_modifier(character_name: String, attribute: int, amount: int,
		duration: float = StatsRules.MODIFIER_DURATION) -> bool:
	var rt = character_stats.get_character(StringName(character_name))
	if rt == null:
		return false
	var applied: bool = rt.apply_modifier(attribute, amount, duration)
	if applied and hud_controller != null and hud_controller.has_method("refresh_now"):
		hud_controller.refresh_now()
	return applied


func _finish_stats_lifecycle() -> void:
	for p in players:
		if is_instance_valid(p) and p.has_method("cancel_stats_dodge"):
			p.cancel_stats_dodge()
	character_stats.end_match()


func _register_stats_for_match() -> bool:
	character_stats.begin_match(_match_id)
	for p in players:
		if not is_instance_valid(p):
			continue
		var rt = character_stats.register_character(StringName(p.name), _profile_for_player(p))
		if rt == null:
			push_error("Ficha invalida ou ID duplicado: " + String(p.name))
			character_stats.end_match()
			return false
		p.stats_runtime = rt
	return true


func _attach_human_dash(target: Node3D) -> void:
	if _human_dash == null or not is_instance_valid(_human_dash) or target == null or not is_instance_valid(target):
		return
	var cur_parent := _human_dash.get_parent()
	if cur_parent != target:
		if cur_parent != null:
			cur_parent.remove_child(_human_dash)
		target.add_child(_human_dash)
		_human_dash.position = Vector3.ZERO
	if _human_dash.has_method("reset_vfx"):
		_human_dash.reset_vfx()

func _build_balls() -> void:
	var spawn_positions := [
		Vector3(2, 0, 0), Vector3(6, 0, -5), Vector3(6, 0, 5),
		Vector3(-2, 0, 0), Vector3(-6, 0, 5), Vector3(-6, 0, -5)
	]
	for i in range(spawn_positions.size()):
		var b = BallScript.new()
		b.name = "Ball%d" % i
		add_child(b)
		b.setup(self, spawn_positions[i])
		balls.append(b)
		# quique (sinal opcional adicionado em ball.gd)
		if b.has_signal("bounced"):
			var cb := Callable(self, "_on_ball_bounced")
			if not b.is_connected("bounced", cb):
				b.connect("bounced", cb)

func spawn_impact_vfx(pos: Vector3, power: float) -> void:
	var puff := IMPACT_PUFF_SCENE.instantiate()
	puff.process_mode = Node.PROCESS_MODE_PAUSABLE
	puff.position = pos
	if puff.has_method("configure"):
		puff.configure(power)
	add_child(puff)

func _set_dodge_vfx_style(style: int) -> void:
	for p in players:
		if is_instance_valid(p) and p.has_method("set_dodge_vfx_style"):
			p.set_dodge_vfx_style(style)

func _toggle_dodge_vfx_style() -> void:
	var cur := 0
	if human != null and is_instance_valid(human) and human.has_method("get_dodge_vfx_style"):
		cur = int(human.get_dodge_vfx_style())
	var next := 1 if cur == 0 else 0
	_set_dodge_vfx_style(next)
	_announce("ESQUIVA VFX: ECHO PHASE (VÍDEO 2)" if next == 1 else "ESQUIVA VFX: AFTERIMAGE BLINK (VÍDEO 1)", 1.0)

func trigger_smear_all(dir: Vector3 = Vector3.ZERO) -> void:
	if dir.length_squared() < 0.001 and camera:
		dir = -camera.global_basis.z
		dir.y = 0.0
		dir = dir.normalized()
	for p in players:
		if is_instance_valid(p) and p.block_mesh:
			SmearFX.apply_character_smear(p.block_mesh, dir, 0.32, 1.6)
	_announce("SMEAR + RASURAS · TODOS", 0.8)

func get_nearest_ricochet_target(pos: Vector3, attacker_team: int, immune_ids: Dictionary, max_dist: float = 7.5) -> Node:
	var best: Node = null
	var best_d := max_dist * max_dist
	var enemy_team := 1 if attacker_team == 0 else 0
	for p in inner_team[enemy_team]:
		if not is_instance_valid(p) or not p.alive:
			continue
		if immune_ids.has(p.get_instance_id()):
			continue
		var d: float = pos.distance_squared_to(p.global_position)
		if d < best_d:
			best_d = d
			best = p
	return best

func on_volley_executed(_player: Node, _ball: Node) -> void:
	add_camera_shake(0.18)
	_announce("VOLEIO!", 0.55)

func on_player_feint(feinter: Node) -> void:
	if feinter == null or not is_instance_valid(feinter):
		return
	_announce("FINTA!", 0.40)
	var enemy_team := 1 if feinter.team == 0 else 0
	for enemy in inner_team[enemy_team]:
		if is_instance_valid(enemy) and enemy.alive and enemy.has_method("on_enemy_feint"):
			enemy.on_enemy_feint(feinter)

func get_nearest_enemy(player: Node) -> Node:
	var best: Node = null
	var best_d := 1e9
	if player == null or not is_instance_valid(player):
		return null
	for p in inner_team[1 if player.team == 0 else 0]:
		if not is_instance_valid(p) or not p.alive:
			continue
		var d: float = player.global_position.distance_squared_to(p.global_position)
		if d < best_d:
			best_d = d
			best = p
	return best

func get_nearest_inner_ally(player: Node) -> Node:
	var best: Node = null
	var best_free: Node = null
	var best_d := 1e9
	var best_free_d := 1e9
	for p in inner_team[player.team]:
		if p == player or not is_instance_valid(p) or not p.alive:
			continue
		var d: float = player.global_position.distance_squared_to(p.global_position)
		if not p.has_ball and d < best_free_d:
			best_free_d = d
			best_free = p
		if d < best_d:
			best_d = d
			best = p
	return best_free if best_free != null else best

## Passe para qualquer companheiro livre (interno ou externo).
## Não devolve companheiro ocupado: evita passe que já nasce rejeitado.
func get_nearest_teammate(player: Node) -> Node:
	var best: Node = null
	var best_d := 1e9
	var groups: Array = [inner_team[player.team], outer_team[player.team]]
	for group in groups:
		for p in group:
			if p == player or not is_instance_valid(p) or not p.alive:
				continue
			if p.has_ball or (p.held_ball != null and is_instance_valid(p.held_ball)):
				continue
			var d: float = player.global_position.distance_squared_to(p.global_position)
			if d < best_d:
				best_d = d
				best = p
	return best

func get_nearest_pickable_ball(pos: Vector3, asker: Node = null, assign_support: bool = false) -> Node:
	var best: Node = null
	var best_d := INF
	for b in balls:
		if not is_instance_valid(b) or not b.can_pickup():
			continue
		var target: Vector3 = b.global_position
		var d := pos.distance_to(target)
		if asker != null and is_instance_valid(asker):
			if asker.role == 0:
				if (asker.team == 0 and target.x < -0.4) or (asker.team == 1 and target.x > 0.4):
					continue
				var reach := inner_pickup_point(target, asker.team)
				if reach.distance_to(target) > SupportTerritory.PICKUP_REACH:
					continue
			else:
				if not SupportTerritory.can_reach_ball(target, asker.team):
					continue
				if assign_support:
					if not support_should_pursue(asker, b):
						continue
					d = SupportTerritory.distance(pos, target, asker.team)
		if d < best_d:
			best_d = d
			best = b
	return best

func inner_pickup_point(target: Vector3, team: int) -> Vector3:
	var min_x := 0.7 if team == 0 else -COURT_HX + 0.7
	var max_x := COURT_HX - 0.7 if team == 0 else -0.7
	return Vector3(clampf(target.x, min_x, max_x), 0.03, clampf(target.z, -COURT_HZ + 0.7, COURT_HZ - 0.7))

## Geometry used by both AI and dead-ball recovery; does not require a player nearby.
func is_ball_in_reach(target: Vector3) -> bool:
	for team in range(2):
		if inner_pickup_point(target, team).distance_to(target) <= SupportTerritory.PICKUP_REACH or SupportTerritory.can_reach_ball(target, team):
			return true
	return false

## The nearest available support by legal path is assigned pursuit, others cover home.
func support_should_pursue(asker: Node, ball: Node) -> bool:
	var target: Vector3 = ball.global_position
	var own := SupportTerritory.distance(asker.global_position, target, asker.team)
	for ally in outer_team[asker.team]:
		if ally == asker or not is_instance_valid(ally) or not ally.alive or ally.has_ball:
			continue
		var other := SupportTerritory.distance(ally.global_position, target, asker.team)
		if other < own - 0.05 or (absf(other - own) <= 0.05 and ally.index < asker.index):
			return false
	return true

## Apenas o interno mais proximo (por distancia direta, quadra aberta) persegue
## a bola solta. Os demais cobrem/patrulham para nao empilhar na mesma bola.
func inner_should_pursue(asker: Node, ball: Node) -> bool:
	if asker == null or not is_instance_valid(asker):
		return true
	if ball == null or not is_instance_valid(ball):
		return true
	var target: Vector3 = ball.global_position
	var own: float = asker.global_position.distance_to(target)
	for ally in inner_team[asker.team]:
		if ally == asker or not is_instance_valid(ally) or not ally.alive or ally.has_ball:
			continue
		var other: float = ally.global_position.distance_to(target)
		if other < own - 0.05 or (absf(other - own) <= 0.05 and ally.index < asker.index):
			return false
	return true

## Solucao balistica exata para o RigidBody da bola.
## A bola usa gravity_scale=0.5 e linear_damp=0.25; o damping do corpo COMBINA
## com physics/3d/default_linear_damp (0.1 por padrao), entao o amortecimento
## efetivo e 0.35. A solucao antiga usava 0.25 e ignorava a damp da gravidade.
##
## Com amortecimento linear d e gravidade g, a posicao no tempo T e:
##   horizontal: p = p0 + v0 * K,           K = (1 - exp(-d*T)) / d
##   vertical:   y = y0 + (v0y + g/d)*K - (g/d)*T
## Resolvendo para v0 que passa exatamente pelo alvo em T.
##
## `momentum` e a velocidade horizontal do arremessador. A componente na
## direcao da mira altera a velocidade efetiva (correr para frente acelera,
## para tras freia); a componente lateral e descartada para a bola nao desviar
## da mira. O tempo T e recalculado com a velocidade efetiva.
func compute_launch_velocity(origin: Vector3, target: Vector3, speed: float, momentum: Vector3 = Vector3.ZERO) -> Vector3:
	var flat := Vector3(target.x - origin.x, 0, target.z - origin.z)
	var dist := flat.length()
	if dist < 0.15:
		# Point-blank: solucao balistica fica instavel (T quase zero). Vai direto.
		var direct := target - origin
		if direct.length_squared() < 0.0001:
			return Vector3(0.0, 1.0, 0.0) * speed
		return direct.normalized() * speed
	var dir := flat / dist
	var damp := BALL_LINEAR_DAMP + float(ProjectSettings.get_setting("physics/3d/default_linear_damp", 0.1))
	damp = maxf(damp, 0.001)
	var g := float(ProjectSettings.get_setting("physics/3d/default_gravity", 9.8)) * BALL_GRAVITY_SCALE
	var along := momentum.dot(dir)
	var effective := clampf(speed + along * THROW_MOMENTUM_TRANSFER, speed * 0.55, speed * 1.45)
	var t := maxf(dist / maxf(effective, 1.0), 0.06)
	var k := (1.0 - exp(-damp * t)) / damp
	k = maxf(k, 0.02)
	var horiz := dist / k
	var vy := (target.y - origin.y + (g / damp) * t) / k - g / damp
	return Vector3(dir.x * horiz, vy, dir.z * horiz)

## Solucao com lead de alvo movel: itera a posicao futura usando o tempo
## horizontal real devolvido pelo solver, em vez de distancia/velocidade nominal.
func compute_launch_velocity_lead(origin: Vector3, target: Vector3, speed: float, momentum: Vector3 = Vector3.ZERO, target_velocity: Vector3 = Vector3.ZERO, iterations: int = 2) -> Vector3:
	var aim := target
	var vel := compute_launch_velocity(origin, aim, speed, momentum)
	if target_velocity.length_squared() < 0.0001:
		return vel
	for _i in range(maxi(iterations, 0)):
		var flat := Vector3(vel.x, 0.0, vel.z)
		var hs := flat.length()
		if hs < 0.1:
			break
		var dist := Vector2(aim.x - origin.x, aim.z - origin.z).length()
		var t := dist / hs
		aim = target + target_velocity * t
		vel = compute_launch_velocity(origin, aim, speed, momentum)
	return vel

# ============================================================
# fluxo
# ============================================================
func show_menu() -> void:
	_result_show_token += 1
	_match_id += 1
	if hud_events: hud_events.begin_match(_match_id)
	_end_hitstop()
	if power_clash_director != null and power_clash_director.has_method("end_all"):
		power_clash_director.end_all("menu")
	match_state = MatchState.MENU
	get_tree().paused = false
	Input.set_mouse_mode(Input.MOUSE_MODE_VISIBLE)
	_reset_all()
	if hud_root: hud_root.visible = false
	if result_root: result_root.visible = false
	if pause_root: pause_root.visible = false
	if menu_root: menu_root.visible = true
	if reticle: reticle.visible = false
	if announce_label: announce_label.visible = false
	if menu_play_button: menu_play_button.grab_focus()
	_snap_camera()

func _reset_all() -> void:
	_cam_shake = 0.0
	force_release_sky_time()
	SkyCounterFXScript.clear_all(self)
	_end_hitstop()
	for t in range(2):
		for i in range(3):
			inner_team[t][i].reset_for_match(inner_spawns[t][i])
			outer_team[t][i].reset_for_match(outer_spawns[t][i])
	for b in balls:
		b.reset_to_spawn()
	for p in inner_team[0]:
		p.set_human(false)
	human = inner_team[0][0]
	human.set_human(not _autoplay)
	_attach_human_dash(human)
	for p in inner_team[1]:
		p.set_human(false)
	for p in outer_team[0]:
		p.set_human(false)
	for p in outer_team[1]:
		p.set_human(false)
	if timer_label:
		_update_time_label()

func start_match() -> void:
	_result_show_token += 1
	_match_id += 1
	if hud_events: hud_events.begin_match(_match_id)
	# Ordem segura (igual a _end_match): devolve hitstop antes de liberar clash.
	_end_hitstop()
	if power_clash_director != null and power_clash_director.has_method("end_all"):
		power_clash_director.end_all("match_start")
	get_tree().paused = false
	_lock_aim = false
	time_left = MATCH_TIME
	if not _register_stats_for_match():
		match_state = MatchState.MENU
		return
	_reset_all()
	match_state = MatchState.PLAYING
	if menu_root: menu_root.visible = false
	if result_root: result_root.visible = false
	if pause_root: pause_root.visible = false
	if hud_root: hud_root.visible = true
	Input.set_mouse_mode(Input.MOUSE_MODE_HIDDEN)
	if reticle: reticle.visible = true
	_snap_camera()
	_update_hud()
	_update_time_label()
	play_sfx("start")
	_announce("3 INTERNOS + 3 EXTERNOS · HP — VAI!", 1.2)
	if hud_events: hud_events.match_started()
	if hud_controller and hud_controller.has_method("refresh_now"): hud_controller.refresh_now()

func _set_paused(value: bool) -> void:
	if value and match_state == MatchState.PLAYING:
		_end_hitstop()
		match_state = MatchState.PAUSED
		get_tree().paused = true
		Input.set_mouse_mode(Input.MOUSE_MODE_VISIBLE)
		if pause_root: pause_root.visible = true
		if reticle: reticle.visible = false
		if hud_controller and hud_controller.has_method("refresh_now"): hud_controller.refresh_now()
	elif not value and match_state == MatchState.PAUSED:
		match_state = MatchState.PLAYING
		_end_hitstop()
		get_tree().paused = false
		Input.set_mouse_mode(Input.MOUSE_MODE_HIDDEN)
		if pause_root: pause_root.visible = false
		if reticle: reticle.visible = human != null and human.is_human and human.alive
		if hud_controller and hud_controller.has_method("refresh_now"): hud_controller.refresh_now()

func return_to_menu() -> void:
	_finish_stats_lifecycle()
	match_state = MatchState.MENU
	get_tree().paused = false
	show_menu()

func _switch_controlled() -> void:
	if match_state != MatchState.PLAYING or human == null:
		return
	var order: Array = inner_team[0]
	var start := order.find(human)
	if start < 0: start = 0
	for k in range(1, 4):
		var cand = order[(start + k) % 3]
		if cand != human and is_instance_valid(cand) and cand.alive:
			var previous := human
			for p in order:
				p.set_human(false)
			human = cand
			if not _autoplay:
				cand.set_human(true)
			_attach_human_dash(human)
			_update_hud()
			if reticle:
				reticle.visible = human.is_human
			if camera_engine != null and camera_engine.is_enabled():
				camera_engine.snap()
			_announce("TROCA DE INTERNO", 0.7)
			if hud_events: hud_events.control_changed(previous, human, "manual")
			return

func _switch_camera_focus() -> void:
	if human and is_instance_valid(human) and human.alive:
		return
	for p in inner_team[0]:
		if is_instance_valid(p) and p.alive:
			var previous := human
			human = p
			for q in inner_team[0]:
				q.set_human(false)
			if not _autoplay:
				p.set_human(true)
			_attach_human_dash(human)
			_update_hud()
			if reticle:
				reticle.visible = human.is_human
			if camera_engine != null and camera_engine.is_enabled():
				camera_engine.snap()
			if hud_events: hud_events.control_changed(previous, human, "ko")
			return

func on_inner_knocked_out(player: Node) -> void:
	if match_state != MatchState.PLAYING:
		return
	var rt = character_stats.get_character(StringName(player.name))
	if rt != null:
		rt.mark_ko()
	play_sfx("ko")
	if player == human or (distant_camera_events and human != null and is_instance_valid(human) and player.global_position.distance_to(human.global_position) < 6.0):
		on_camera_event("ko", 0.9, {"position": player.global_position})
	_update_hud()
	var alive0 := _alive_inner(0)
	var alive1 := _alive_inner(1)
	if alive0 <= 0:
		_end_match(1, "KO")
		return
	if alive1 <= 0:
		_end_match(0, "KO")
		return
	if player == human:
		_switch_camera_focus()
		_announce("INTERNO NOCAUTEADO — TROCA AUTOMÁTICA", 1.0)

func _ball_impact_impulse(incoming: Vector3, damage: float, victim: Node = null, source: Node = null) -> Vector3:
	var horizontal := Vector3(incoming.x, 0.0, incoming.z)
	var strength := clampf(incoming.length() * 0.52 * sqrt(damage / 20.0), 0.0, 24.0)
	if strength <= 0.01:
		return Vector3.ZERO
	var dir := Vector3.ZERO
	if horizontal.length_squared() > 0.36:
		dir = horizontal.normalized()
	elif victim != null and source != null and is_instance_valid(victim) and is_instance_valid(source):
		dir = Vector3(victim.global_position.x - source.global_position.x, 0.0, victim.global_position.z - source.global_position.z)
		if dir.length_squared() > 0.0001:
			dir = dir.normalized()
	if dir.length_squared() < 0.0001:
		dir = Vector3.FORWARD
	return dir * strength

func on_ball_hit(victim: Node, ball: Node, hit_pos: Vector3) -> void:
	if match_state != MatchState.PLAYING:
		return
	if victim == null or not is_instance_valid(victim) or not victim.alive or not victim.is_inner():
		return
	if ball.team == victim.team:
		return
	if victim.has_method("is_invulnerable") and bool(victim.is_invulnerable()):
		return
	var sky_prep := bool(ball.get("sky_prep_active"))
	if sky_prep and victim.parry_timer <= 0.0 and victim.catch_timer <= 0.0:
		return
	var rt = character_stats.get_character(StringName(victim.name))
	if rt == null:
		if sky_prep:
			_cancel_sky_for_ball(ball, "interfered")
		_on_ball_hit_legacy(victim, ball, hit_pos)
		return
	var dodge_active: bool = victim.has_method("stat_dodge_active") and bool(victim.stat_dodge_active())
	var parry_ok: bool = victim.parry_timer > 0.0 and not victim.has_ball and not dodge_active
	var catch_ok: bool = victim.catch_timer > 0.0 and not victim.has_ball and not dodge_active
	var pre_vel: Vector3 = ball.linear_velocity
	var eligible: bool = ball.has_method("is_flying") and bool(ball.is_flying()) \
		and not bool(ball.get("is_pass")) \
		and ball.get("_clash_active") != true and ball.get("_clash_pending") != true \
		and int(ball.team) != int(victim.team)
	var result: Dictionary = character_stats.resolve_defense(StringName(victim.name),
		pre_vel, float(ball.damage), eligible, parry_ok, catch_ok)
	if sky_prep:
		if int(result.outcome) == StatsDefense.Outcome.PARRY or int(result.outcome) == StatsDefense.Outcome.CATCH:
			_cancel_sky_for_ball(ball, "interfered")
		else:
			return
	match int(result.outcome):
		StatsDefense.Outcome.PARRY:
			victim.execute_parry(ball)
			_update_hud()
			_announce("PARRY!", 0.65)
			_start_hitstop(12)
		StatsDefense.Outcome.CATCH:
			if victim.catch_ball(ball):
				if _is_camera_near(victim):
					on_camera_event("catch", 0.7, {"position": victim.global_position})
				_update_hud()
				_announce("CATCH! +1 ESPECIAL", 0.6)
				_start_hitstop(12)
			# Captura recusada: a bola continua no ar, sem dano ficticio.
		StatsDefense.Outcome.BLOCK:
			var block_damage: float = float(result.damage)
			var block_impulse: Vector3 = StatsDefense.knockback_vector(pre_vel, float(result.knockback_mult))
			if ball.has_method("block_off_hit"):
				ball.block_off_hit(hit_pos, pre_vel, victim)
			if victim.has_method("apply_knockback") and block_impulse.length_squared() > 0.01:
				victim.apply_knockback(block_impulse, {}, block_damage, pre_vel.length())
			victim.take_damage(block_damage, ball.thrown_by, ball, block_impulse)
			if hud_events and hud_events.has_method("block_confirmed"):
				hud_events.block_confirmed(victim, ball, block_damage)
			if _is_camera_near(victim):
				on_camera_event("block", 0.8, {"position": hit_pos})
			_update_hud()
			play_sfx("parry")
			if victim.alive:
				_announce("BLOCK! -%d HP" % int(block_damage), 0.6)
			if match_state == MatchState.PLAYING:
				_start_hitstop(10)
		StatsDefense.Outcome.HIT:
			var dmg: float = float(result.damage)
			var impulse: Vector3 = StatsDefense.knockback_vector(pre_vel, float(result.knockback_mult))
			ball.bounce_off_hit(hit_pos, pre_vel, victim)
			if victim.has_method("apply_knockback") and impulse.length_squared() > 0.01:
				victim.apply_knockback(impulse, {}, dmg, pre_vel.length())
			victim.take_damage(dmg, ball.thrown_by, ball, impulse)
			if _is_camera_near(victim):
				on_camera_event("hit", clampf(pre_vel.length() / 28.0, 0.4, 1.3), {"position": hit_pos})
			_update_hud()
			play_sfx("hit")
			if victim.alive:
				_announce("-%d HP" % int(dmg), 0.5)
			if match_state == MatchState.PLAYING:
				_start_hitstop(12)
		_:
			pass


func _is_camera_near(victim: Node) -> bool:
	return victim == human or (distant_camera_events and human != null and is_instance_valid(human)
		and victim.global_position.distance_to(human.global_position) < 6.0)


func _on_ball_hit_legacy(victim: Node, ball: Node, hit_pos: Vector3) -> void:
	if victim.parry_timer > 0.0 and not victim.has_ball:
		victim.execute_parry(ball)
		_update_hud()
		_announce("PARRY!", 0.65)
		_start_hitstop(12)
		return
	if victim.catch_timer > 0.0 and not victim.has_ball:
		if victim.catch_ball(ball):
			if _is_camera_near(victim):
				on_camera_event("catch", 0.7, {"position": victim.global_position})
			_update_hud()
			_announce("CATCH! +1 ESPECIAL", 0.6)
			_start_hitstop(12)
			return
		return
	var hit_vel: Vector3 = ball.linear_velocity
	var dmg: float = ball.damage
	var impulse: Vector3 = _ball_impact_impulse(hit_vel, dmg, victim, ball.thrown_by)
	ball.bounce_off_hit(hit_pos, hit_vel, victim)
	if victim.has_method("apply_knockback") and impulse.length_squared() > 0.01:
		victim.apply_knockback(impulse, {}, dmg, hit_vel.length())
	victim.take_damage(dmg, ball.thrown_by, ball, impulse)
	if _is_camera_near(victim):
		on_camera_event("hit", clampf(hit_vel.length() / 28.0, 0.4, 1.3), {"position": hit_pos})
	_update_hud()
	play_sfx("hit")
	if victim.alive:
		_announce("-%d HP" % int(dmg), 0.5)
	if match_state == MatchState.PLAYING:
		_start_hitstop(12)

func _on_ball_bounced(_pos: Vector3, speed: float, _is_floor: bool) -> void:
	if match_state != MatchState.PLAYING:
		return
	play_sfx("bounce", clampf(0.82 + speed * 0.035, 0.85, 1.55))

func on_pass_received(receiver: Node, ball: Node) -> bool:
	if receiver == null or not is_instance_valid(receiver) or not receiver.alive:
		return false
	if receiver.receive_pass(ball):
		play_sfx("pass")
		if receiver == human:
			on_camera_event("catch", 0.5, {"position": receiver.global_position})
		_update_hud()
		return true
	# Receptor ocupado/inválido: a bola continua física no ar.
	return false

func try_special(player: Node) -> void:
	if match_state != MatchState.PLAYING:
		return
	if player == null or not is_instance_valid(player) or not player.alive:
		return
	if player.has_method("is_knocked") and bool(player.call("is_knocked")):
		return
	if player.has_method("stat_dodge_active") and bool(player.stat_dodge_active()):
		return
	if not player.is_inner() or player.special_points < 4 or not player.has_ball:
		return
	var ball = player.held_ball
	if ball == null or not is_instance_valid(ball):
		return
	player.special_points = 0
	player.has_ball = false
	player.held_ball = null
	if player._held_mesh:
		player._held_mesh.visible = false
	ball.consume()
	var special_targets := 0
	var special_team := 1 if player.team == 0 else 0
	for target in inner_team[special_team]:
		if is_instance_valid(target) and target.alive:
			special_targets += 1
	if hud_events:
		hud_events.special_used(player, 4, special_targets)
	play_sfx("special")
	if player == human or (distant_camera_events and human != null and is_instance_valid(human) and player.global_position.distance_to(human.global_position) < 6.0):
		on_camera_event("special", 1.0, {"position": player.global_position})
	_announce("SUPER BALL STRIKE!", 1.0)
	var enemy_team := 1 if player.team == 0 else 0
	for target in inner_team[enemy_team]:
		if not is_instance_valid(target) or not target.alive:
			continue
		_special_flash(target.global_position)
		var away: Vector3 = target.global_position - player.global_position
		away.y = 0.0
		if away.length_squared() < 0.0001:
			away = Vector3.RIGHT
		var special_impulse: Vector3 = _ball_impact_impulse(away.normalized() * 20.0, 25.0, target, player)
		target.take_damage(25.0, player, null, special_impulse)
		if match_state != MatchState.PLAYING:
			break
	_update_hud()
	_respawn_ball_later(ball, _match_id)

func _special_flash(pos: Vector3) -> void:
	var m := MeshInstance3D.new()
	var b := BoxMesh.new()
	b.size = Vector3(0.9, 0.9, 0.9)
	m.mesh = b
	m.material_override = _flat(YELLOW)
	m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	m.process_mode = Node.PROCESS_MODE_PAUSABLE
	add_child(m)
	m.global_position = pos + Vector3(0, 1.1, 0)
	var tw := create_tween()
	tw.bind_node(m)
	tw.tween_property(m, "scale", Vector3.ZERO, 0.25)
	tw.tween_callback(m.queue_free)

func _respawn_ball_later(ball: Node, expected_match_id: int) -> void:
	if not is_inside_tree():
		return
	await get_tree().create_timer(1.2).timeout
	if not is_instance_valid(self) or _match_id != expected_match_id:
		return
	if is_instance_valid(ball) and match_state == MatchState.PLAYING:
		ball.reset_to_spawn()

func _exit_tree() -> void:
	_end_hitstop()
	if camera_engine != null and camera_engine.has_method("destroy"):
		camera_engine.destroy()

func _end_by_time() -> void:
	if match_state != MatchState.PLAYING:
		return
	var h0 := _team_hp(0)
	var h1 := _team_hp(1)
	# empate no tempo: derrota do jogador, como no modo de 1P do original
	var winner := 0 if h0 > h1 else 1
	_end_match(winner, "TEMPO")

func _end_match(winner_team: int, reason: String) -> void:
	if match_state == MatchState.RESULT:
		return
	match_state = MatchState.RESULT
	# Primeiro devolve o estado congelado do hitstop; depois libera o clash.
	# A ordem inversa re-freezava bolas que o clash acabou de soltar.
	_end_hitstop()
	force_release_sky_time()
	SkyCounterFXScript.clear_all(self)
	if power_clash_director != null and power_clash_director.has_method("end_all"):
		power_clash_director.end_all("match_end")
	_finish_stats_lifecycle()
	get_tree().paused = false
	for _t in [0, 1]:
		for _p in inner_team[_t]:
			if is_instance_valid(_p) and _p.has_method("on_match_result"):
				_p.on_match_result(winner_team)
	Input.set_mouse_mode(Input.MOUSE_MODE_VISIBLE)
	var final_h0 := _team_hp(0)
	var final_h1 := _team_hp(1)
	if hud_events:
		hud_events.match_ended(winner_team, reason, final_h0, final_h1)
	if hud_root: hud_root.visible = false
	if menu_root: menu_root.visible = false
	if pause_root: pause_root.visible = false
	if reticle: reticle.visible = false
	play_sfx("win" if winner_team == 0 else "lose")
	if result_root:
		# Apresentacao atrasada: a vitoria ja esta decidida, mas o Blast KO
		# final precisa de ~1 s antes do overlay cobrir o corpo.
		result_root.visible = false
	_result_show_token += 1
	var result_token := _result_show_token
	var result_tw := create_tween()
	result_tw.tween_interval(0.9)
	result_tw.tween_callback(func() -> void:
		if result_token == _result_show_token and match_state == MatchState.RESULT and result_root:
			result_root.visible = true
	)
	if result_title:
		result_title.text = "VITÓRIA!" if winner_team == 0 else "DERROTA"
		result_title.add_theme_color_override("font_color", TEAL_LIGHT if winner_team == 0 else TERRA_LIGHT)
	if result_sub:
		var h0 := _team_hp(0)
		var h1 := _team_hp(1)
		var detail := "OS 3 INTERNOS RIVAIS CAÍRAM" if winner_team == 0 else "SEUS 3 INTERNOS CAÍRAM"
		if reason == "TEMPO":
			detail = "TEMPO ESGOTADO"
		result_sub.text = "%s\nHP INTERNO  %d × %d" % [detail, int(h0), int(h1)]

func _alive_inner(team: int) -> int:
	var n := 0
	for p in inner_team[team]:
		if is_instance_valid(p) and p.alive:
			n += 1
	return n

func _team_hp(team: int) -> float:
	var total := 0.0
	for p in inner_team[team]:
		if is_instance_valid(p) and p.alive:
			total += p.hp
	return total

# ============================================================
# câmera / mira
# ============================================================
func _camera_focus() -> Node:
	if _capture_focus != null and is_instance_valid(_capture_focus):
		return _capture_focus
	if human and is_instance_valid(human) and human.alive:
		return human
	for p in inner_team[0]:
		if is_instance_valid(p) and p.alive:
			return p
	return human

func _camera_goal() -> Dictionary:
	var focus := _camera_focus()
	var base := Vector3(0, 1.1, 0)
	if focus != null and is_instance_valid(focus):
		base = focus.global_position + Vector3(0, 1.05, 0)
	var pos: Vector3 = base + Vector3(4.0, 2.0, 1.0)
	var look: Vector3 = base + Vector3(-1.8, -0.45, 0)
	return {"pos": pos, "look": look}

func _snap_camera() -> void:
	if camera == null:
		return
	if camera_engine != null and camera_engine.is_enabled():
		camera_engine.snap()
		_cam_shake = 0.0
		return
	_snap_camera_baseline()

func _snap_camera_baseline() -> void:
	if camera == null:
		return
	_baseline_noise_time = 0.0
	var goal := _camera_goal()
	camera.global_position = goal["pos"]
	camera.look_at(goal["look"], Vector3.UP)

func _update_camera(delta: float) -> void:
	if camera == null:
		return
	if camera_engine != null and camera_engine.is_enabled():
		camera_engine.update(delta)
		_update_camera_lab()
		return
	_update_camera_baseline(delta)
	_update_camera_lab()

func _update_camera_baseline(delta: float) -> void:
	if camera == null:
		return
	var goal := _camera_goal()
	var desired: Vector3 = goal["pos"]
	var look: Vector3 = goal["look"]
	var k := 1.0 - exp(-7.0 * delta)
	camera.global_position = camera.global_position.lerp(desired, k)
	if _cam_shake > 0.001:
		_baseline_noise_time += delta
		var noise_sample: Vector3 = _baseline_noise.vector_at(_baseline_noise_time * 24.0, _cam_shake)
		camera.global_position += Vector3(noise_sample.x, noise_sample.y * 0.7, noise_sample.z)
		_cam_shake = maxf(0.0, _cam_shake - delta * 2.2)
	camera.look_at(look, Vector3.UP)

func _mouse_court_point() -> Vector3:
	var mp := get_viewport().get_mouse_position()
	var aim_cam: Camera3D = camera
	if camera_engine != null and camera_engine.is_enabled():
		var helper = camera_engine.get_aim_camera()
		if helper is Camera3D and is_instance_valid(helper):
			aim_cam = helper
	if aim_cam == null:
		return _last_aim
	var from := aim_cam.project_ray_origin(mp)
	var dir := aim_cam.project_ray_normal(mp)
	var plane := Plane(Vector3.UP, 0.0)
	var hit = plane.intersects_ray(from, dir)
	if hit == null:
		return _last_aim
	var p: Vector3 = hit
	p.x = clampf(p.x, -COURT_HX + 0.8, COURT_HX - 0.8)
	p.z = clampf(p.z, -COURT_HZ + 0.8, COURT_HZ - 0.8)
	p.y = 0.0
	_last_aim = p
	return p


func _mouse_height_point(height: float) -> Vector3:
	var mp := get_viewport().get_mouse_position()
	var aim_cam: Camera3D = camera
	if aim_cam == null:
		return Vector3(_last_aim.x, height, _last_aim.z)
	var from := aim_cam.project_ray_origin(mp)
	var dir := aim_cam.project_ray_normal(mp)
	var plane := Plane(Vector3.UP, height)
	var hit = plane.intersects_ray(from, dir)
	if hit == null:
		return Vector3(_last_aim.x, height, _last_aim.z)
	var p: Vector3 = hit
	p.x = clampf(p.x, -COURT_HX + 0.8, COURT_HX - 0.8)
	p.z = clampf(p.z, -COURT_HZ + 0.8, COURT_HZ - 0.8)
	p.y = height
	_last_aim = Vector3(p.x, 0.0, p.z)
	return p

# ============================================================
# camera lab (debug)
# ============================================================
func _build_camera_lab() -> void:
	_camera_lab_root = _make_root(20)
	_camera_lab_bg = ColorRect.new()
	_camera_lab_bg.color = Color(0.02, 0.03, 0.04, 0.78)
	_camera_lab_bg.position = Vector2(16, 150)
	_camera_lab_bg.size = Vector2(560, 246)
	_camera_lab_bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_camera_lab_bg.visible = false
	_camera_lab_root.add_child(_camera_lab_bg)
	_camera_lab_label = _label("", 12, TEXT, HORIZONTAL_ALIGNMENT_LEFT, body_font)
	_camera_lab_label.position = Vector2(28, 160)
	_camera_lab_label.size = Vector2(536, 228)
	_camera_lab_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_camera_lab_label.visible = false
	_camera_lab_root.add_child(_camera_lab_label)

func _toggle_camera_lab() -> void:
	_camera_lab_visible = not _camera_lab_visible
	if _camera_lab_bg:
		_camera_lab_bg.visible = _camera_lab_visible
	if _camera_lab_label:
		_camera_lab_label.visible = _camera_lab_visible
	if _camera_lab_visible:
		_update_camera_lab()

func _toggle_camera_engine() -> void:
	if camera_engine == null:
		return
	var enable: bool = not camera_engine.is_enabled()
	camera_engine.set_enabled(enable)
	_cam_shake = 0.0
	if enable:
		camera_engine.snap()
		_announce("CAMERA DINAMICA · %s" % camera_engine.get_profile_name(), 0.9)
	else:
		_snap_camera_baseline()
		_announce("CAMERA BASELINE", 0.9)
	_update_camera_lab()

func _cycle_camera_profile() -> void:
	if camera_engine == null:
		return
	var next_name: String = camera_engine.cycle_profile()
	_announce("PERFIL %s" % next_name, 0.7)
	_update_camera_lab()

func _adjust_camera(param: String, amount: float) -> void:
	if camera_engine == null:
		return
	camera_engine.adjust(param, amount)
	_update_camera_lab()


func _set_camera_profile(name: String) -> void:
	if camera_engine == null:
		return
	if camera_engine.set_profile(name):
		camera_engine.snap()
		_camera_event_last.clear()
		_announce("PERFIL LAB · %s" % name, 0.8)
		print("CAMERA_PROFILE %s" % name)
		_update_camera_lab()


func _save_camera_profile() -> void:
	if camera_engine == null:
		return
	var name: String = camera_engine.get_profile_name()
	var safe := name.to_lower().replace("+", "plus").replace(" ", "_")
	var path := "user://camera_profile_%s.tres" % safe
	var saved: String = camera_engine.save_profile(path)
	if saved.is_empty():
		_announce("FALHA AO SALVAR PERFIL", 0.9)
		print("CAMERA_PROFILE_SAVE_FAILED profile=%s" % name)
	else:
		_announce("PERFIL SALVO · %s" % saved, 1.0)
		print("CAMERA_PROFILE_SAVED profile=%s path=%s" % [name, saved])

func _update_camera_lab() -> void:
	if not _camera_lab_visible or _camera_lab_label == null or camera_engine == null:
		return
	if not camera_engine.is_enabled():
		_camera_lab_label.text = "CAMERA LAB — BASELINE\nF1 alterna baseline/dinamica   F2 perfil   F3 ocultar\nA camera original esta ativa."
		return
	var m: Dictionary = camera_engine.get_metrics()
	var fs: Vector2 = m.get("focus_screen", Vector2(0.5, 0.5))
	_camera_lab_label.text = (
		"CAMERA LAB — %s\n" % String(m.get("profile", "?"))
		+ "F1 baseline/dinamica   F2 perfil   F3 ocultar\n"
		+ "[ ] FOV gain   - = distancia   , . antecipacao   ; ' yaw   / roll\n"
		+ "FOV %.1f (alvo %.1f)   speed %.2f (%.2f)\n" % [
			float(m.get("fov", 72.0)), float(m.get("fov_target", 72.0)),
			float(m.get("speed", 0.0)), float(m.get("speed_norm", 0.0))
		]
		+ "yaw %.2f  pitch %.2f  roll %.2f  shake %.3f\n" % [
			float(m.get("yaw_deg", 0.0)), float(m.get("pitch_deg", 0.0)),
			float(m.get("roll_deg", 0.0)), float(m.get("shake", 0.0))
		]
		+ "focus tela %.2f, %.2f  on=%s  colisao=%s\n" % [
			fs.x, fs.y, str(m.get("focus_on_screen", true)), str(m.get("collision", false))
		]
		+ "ameacas %d  drift %.3f m" % [int(m.get("threat_count", 0)), float(m.get("drift", 0.0))]
	)

func _build_filter_fx() -> void:
	filter_fx = FilterControllerScript.new()
	filter_fx.name = "FilterFX"
	add_child(filter_fx)

func _build_options_menu() -> void:
	options_menu = OptionsMenuScript.new()
	options_menu.name = "OptionsMenu"
	add_child(options_menu)
	options_menu.setup(self)

func open_options() -> void:
	if options_menu != null:
		options_menu.open()


# ============================================================
# UI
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
	return s

func _label(text: String, size: int, color: Color, align: int = HORIZONTAL_ALIGNMENT_LEFT, font: Font = null) -> Label:
	var l := Label.new()
	l.text = text
	l.horizontal_alignment = align
	l.add_theme_color_override("font_color", color)
	l.add_theme_font_size_override("font_size", size)
	if font:
		l.add_theme_font_override("font", font)
	return l

func _button(text: String, primary: bool = false) -> Button:
	var b := Button.new()
	b.text = text
	b.custom_minimum_size = Vector2(180, 48)
	b.add_theme_font_override("font", title_font)
	b.add_theme_font_size_override("font_size", 18)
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

func _make_root(layer_num: int) -> Control:
	var layer := CanvasLayer.new()
	layer.layer = layer_num
	layer.process_mode = Node.PROCESS_MODE_ALWAYS
	add_child(layer)
	var root := Control.new()
	root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	layer.add_child(root)
	return root

func _build_ui() -> void:
	_build_hud()
	_build_hud_engine()
	_build_menu()
	_build_result()
	_build_pause()


func _build_hud_engine() -> void:
	if hud_root == null:
		return
	hud_controller = HudControllerScript.new()
	hud_controller.name = "HudController"
	hud_controller.game = self
	hud_root.add_child(hud_controller)
	hud_controller.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	stats_status_label = _label("", 12, CREAM, HORIZONTAL_ALIGNMENT_LEFT, body_font)
	stats_status_label.name = "StatsStatus"
	stats_status_label.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_LEFT)
	stats_status_label.offset_left = 20
	stats_status_label.offset_top = -178
	stats_status_label.offset_right = 560
	stats_status_label.offset_bottom = -154
	stats_status_label.visible = false
	hud_root.add_child(stats_status_label)


func _toggle_hud_lab() -> void:
	if hud_lab != null and is_instance_valid(hud_lab):
		if hud_lab.has_method("_close"):
			hud_lab._close()
		else:
			hud_lab.queue_free()
		hud_lab = null
		return
	hud_lab = HudLabScene.instantiate()
	hud_lab.game = self
	hud_lab.production = hud_controller
	hud_lab.connect("closed", _on_hud_lab_closed)
	add_child(hud_lab)


func _on_hud_lab_closed() -> void:
	hud_lab = null

func _build_hud() -> void:
	hud_root = _make_root(10)
	var top := CenterContainer.new()
	top.set_anchors_and_offsets_preset(Control.PRESET_TOP_WIDE)
	top.offset_top = 12
	top.offset_bottom = 138
	hud_root.add_child(top)
	var panel := _panel()
	top.add_child(panel)
	var margin := _margin(HBoxContainer.new(), 12)
	panel.add_child(margin)
	var hbox := margin.get_child(0) as HBoxContainer
	hbox.add_theme_constant_override("separation", 30)
	hbox.alignment = BoxContainer.ALIGNMENT_CENTER

	var team0 := _make_team_box(0, "SEU TIME", TEAL_LIGHT)
	hbox.add_child(team0)
	var mid := VBoxContainer.new()
	mid.alignment = BoxContainer.ALIGNMENT_CENTER
	mid.add_theme_constant_override("separation", 2)
	timer_label = _label("3:00", 30, TEXT, HORIZONTAL_ALIGNMENT_CENTER, title_font)
	mid.add_child(timer_label)
	mid.add_child(_label("3 INTERNOS · 6 BOLAS", 10, MUTED, HORIZONTAL_ALIGNMENT_CENTER, body_font))
	hbox.add_child(mid)
	var team1 := _make_team_box(1, "RIVAIS", TERRA_LIGHT)
	hbox.add_child(team1)

	var sp_panel := _panel(PANEL, PANEL_LINE, 1, 4)
	sp_panel.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_LEFT)
	sp_panel.offset_left = 18
	sp_panel.offset_top = -92
	sp_panel.offset_right = 340
	sp_panel.offset_bottom = -18
	hud_root.add_child(sp_panel)
	var sp_margin := _margin(HBoxContainer.new(), 10)
	sp_panel.add_child(sp_margin)
	var sp_h = sp_margin.get_child(0) as HBoxContainer
	sp_h.add_theme_constant_override("separation", 8)
	sp_h.add_child(_label("ESPECIAL", 12, YELLOW, HORIZONTAL_ALIGNMENT_LEFT, title_font))
	for i in range(4):
		var pip := ColorRect.new()
		pip.custom_minimum_size = Vector2(18, 18)
		pip.color = Color("#25323b")
		sp_h.add_child(pip)
		special_pips.append(pip)
	special_hint = _label("RMB pega carrega", 10, MUTED, HORIZONTAL_ALIGNMENT_LEFT, body_font)
	sp_h.add_child(special_hint)

	var hint_center := CenterContainer.new()
	hint_center.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_WIDE)
	hint_center.offset_top = -146
	hint_center.offset_bottom = -108
	hud_root.add_child(hint_center)
	ball_hint = _label("PEGUE UMA BOLA", 18, YELLOW, HORIZONTAL_ALIGNMENT_CENTER, title_font)
	hint_center.add_child(ball_hint)

	var controls_center := CenterContainer.new()
	controls_center.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_WIDE)
	controls_center.offset_top = -100
	controls_center.offset_bottom = -18
	hud_root.add_child(controls_center)
	var cpanel := _panel(Color("#0f161b"), PANEL_LINE, 1, 4)
	controls_center.add_child(cpanel)
	var cm := _margin(VBoxContainer.new(), 8)
	cpanel.add_child(cm)
	var cv := cm.get_child(0) as VBoxContainer
	cv.add_child(_label("WASD mover   ·   SHIFT correr   ·   MOUSE mirar   ·   LMB toque=arremesso / segurar=Força   ·   RMB pegar / finta (na carga)", 11, TEXT, HORIZONTAL_ALIGNMENT_CENTER, body_font))
	cv.add_child(_label("ESPAÇO pular · C esquiva · V estilo smear (Blink/Echo) · F tapa (1 MP) · Q passar · E especial · TAB trocar", 11, MUTED, HORIZONTAL_ALIGNMENT_CENTER, body_font))

	var ann_center := CenterContainer.new()
	ann_center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	ann_center.offset_top = -130
	ann_center.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hud_root.add_child(ann_center)
	announce_label = _label("", 30, YELLOW, HORIZONTAL_ALIGNMENT_CENTER, title_font)
	announce_label.visible = false
	ann_center.add_child(announce_label)

	# Preserve the original HUD as a comparison view for the HUD Lab. It lives
	# under its own full-rect root and stays hidden during normal play.
	legacy_hud_root = Control.new()
	legacy_hud_root.name = "LegacyHud"
	legacy_hud_root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	legacy_hud_root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	hud_root.add_child(legacy_hud_root)
	for child in hud_root.get_children():
		if child != legacy_hud_root:
			child.reparent(legacy_hud_root)
	legacy_hud_root.visible = false

	hud_root.visible = false
	_set_ignore_mouse(hud_root)
	_update_hud()

func _make_team_box(team: int, title: String, color: Color) -> VBoxContainer:
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 3)
	v.add_child(_label(title, 12, color, HORIZONTAL_ALIGNMENT_LEFT, title_font))
	for i in range(3):
		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 6)
		var nl := _label(("INTERNO %d" if team == 0 else "RIVAL %d") % (i + 1), 11, TEXT, HORIZONTAL_ALIGNMENT_LEFT, body_font)
		nl.custom_minimum_size = Vector2(92, 0)
		row.add_child(nl)
		var bar := ProgressBar.new()
		bar.custom_minimum_size = Vector2(132, 10)
		bar.max_value = 100
		bar.value = 100
		bar.show_percentage = false
		bar.add_theme_stylebox_override("background", _style(Color("#202c34"), PANEL_LINE, 1, 2))
		bar.add_theme_stylebox_override("fill", _style(TEAL if team == 0 else TERRA, TEAL if team == 0 else TERRA, 0, 2))
		row.add_child(bar)
		var ht := _label("100/100", 11, TEXT, HORIZONTAL_ALIGNMENT_RIGHT, body_font)
		ht.custom_minimum_size = Vector2(54, 0)
		row.add_child(ht)
		v.add_child(row)
		name_labels[team].append(nl)
		hp_bars[team].append(bar)
		hp_texts[team].append(ht)
	return v

func _update_stats_status_label() -> void:
	if stats_status_label == null:
		return
	if match_state != MatchState.PLAYING or human == null or not is_instance_valid(human):
		stats_status_label.visible = false
		return
	var rt = character_stats.get_character(StringName(human.name))
	if rt == null or not rt.is_valid():
		stats_status_label.visible = false
		return
	var parts: Array[String] = []
	for m in rt.modifiers.snapshot():
		var nm := String(m.get("name", "?"))
		nm = nm.substr(0, mini(3, nm.length())).to_upper()
		parts.append("%s%+d %.1fs" % [nm, int(m.get("stage", 0)), float(m.get("remaining", 0.0))])
	var dodge: Dictionary = rt.dodge.snapshot()
	if bool(dodge.get("active", false)):
		parts.append("DODGE")
	elif int(dodge.get("state", 0)) == 2:
		parts.append("DODGE REC %.1fs" % float(dodge.get("remaining", 0.0)))
	stats_status_label.text = " · ".join(parts)
	stats_status_label.visible = not parts.is_empty()


func _update_hud() -> void:
	if timer_label == null:
		return
	for t in range(2):
		for i in range(3):
			var p = inner_team[t][i]
			var alive: bool = p.alive
			var max_hp: float = p.stat_max_hp() if p.has_method("stat_max_hp") else 100.0
			hp_bars[t][i].max_value = max_hp
			hp_bars[t][i].value = p.hp if alive else 0
			hp_texts[t][i].text = "%d/%d" % [int(p.hp), int(max_hp)] if alive else "KO"
			var prefix := "▶ " if t == 0 and p == human else "  "
			name_labels[t][i].text = prefix + (("INTERNO %d" if t == 0 else "RIVAL %d") % (i + 1))
			name_labels[t][i].add_theme_color_override("font_color",
				(YELLOW if t == 0 and p == human else (TEXT if alive else Color("#59656e"))))
	_update_time_label()
	_update_special()
	_update_ball_hint()

func _update_time_label() -> void:
	if timer_label == null:
		return
	var secs := int(ceil(maxf(0.0, time_left)))
	timer_label.text = "%d:%02d" % [secs / 60, secs % 60]

func _update_special() -> void:
	if special_hint == null or human == null:
		return
	var pts: int = human.special_points if human and is_instance_valid(human) else 0
	for i in range(special_pips.size()):
		special_pips[i].color = YELLOW if i < pts else Color("#25323b")
	if pts >= 4:
		special_hint.text = "E PRONTO" if human.has_ball else "E: PEGUE BOLA"
	else:
		special_hint.text = "CATCH %d/4" % pts

func _update_ball_hint() -> void:
	if ball_hint == null:
		return
	ball_hint.visible = match_state == MatchState.PLAYING and human != null and human.is_human and human.alive and not human.has_ball

func _announce(text: String, duration: float) -> void:
	if announce_label == null:
		return
	announce_label.text = text
	announce_label.visible = true
	announce_label.modulate.a = 1.0
	_announce_timer = duration

func _build_menu() -> void:
	menu_root = _make_root(20)
	menu_root.mouse_filter = Control.MOUSE_FILTER_STOP
	var dim := ColorRect.new()
	dim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	dim.color = Color(0.02, 0.035, 0.045, 0.62)
	dim.mouse_filter = Control.MOUSE_FILTER_IGNORE
	menu_root.add_child(dim)
	var center := CenterContainer.new()
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	menu_root.add_child(center)
	var panel := _panel(PANEL, PANEL_LINE, 2, 6)
	panel.custom_minimum_size = Vector2(790, 600)
	center.add_child(panel)
	var margin := _margin(VBoxContainer.new(), 30)
	panel.add_child(margin)
	var v := margin.get_child(0) as VBoxContainer
	v.add_theme_constant_override("separation", 9)

	v.add_child(_label("PROTÓTIPO DE MECÂNICAS", 11, TEAL_LIGHT, HORIZONTAL_ALIGNMENT_CENTER, title_font))
	var title := _label("DODGEBALL", 62, TEAL_LIGHT, HORIZONTAL_ALIGNMENT_CENTER, title_font)
	v.add_child(title)
	v.add_child(_label("3 INTERNOS + 3 EXTERNOS  ·  HP  ·  CATCH  ·  ESPECIAL", 13, YELLOW, HORIZONTAL_ALIGNMENT_CENTER, title_font))
	v.add_child(_label("Mecânicas baseadas em Battle Dodgeball (SNES)", 11, MUTED, HORIZONTAL_ALIGNMENT_CENTER, body_font))

	var rules := VBoxContainer.new()
	rules.add_theme_constant_override("separation", 3)
	var rule_lines := [
		"Cada time tem 3 internos (com HP) e 3 externos de apoio nas laterais.",
		"Zere o HP dos 3 internos rivais. Se o tempo acabar, vence quem tiver mais HP interno.",
		"RMB no timing certo = CATCH: anula o dano, pega a bola e ganha 1 carga de especial.",
		"Com 4 cargas e a bola na mão, E dispara o SUPER BALL STRIKE nos 3 internos rivais.",
		"TAB troca o interno controlado. Os externos recolhem bolas e passam ou atacam.",
		"6 bolas em jogo. Partida de 3:00."
	]
	for line in rule_lines:
		var l := _label("• " + line, 13, TEXT, HORIZONTAL_ALIGNMENT_LEFT, body_font)
		l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		rules.add_child(l)
	v.add_child(rules)
	v.add_child(_label("WASD mover · SHIFT correr · C esquiva · LMB toque/segurar=Força · RMB pegar / finta · Q passar · E especial · TAB trocar · T smear · ESC pausa", 11, MUTED, HORIZONTAL_ALIGNMENT_CENTER, body_font))

	var buttons := HBoxContainer.new()
	buttons.alignment = BoxContainer.ALIGNMENT_CENTER
	buttons.add_theme_constant_override("separation", 14)
	v.add_child(buttons)
	menu_play_button = _button("JOGAR", true)
	menu_play_button.pressed.connect(start_match)
	buttons.add_child(menu_play_button)
	var options_btn := _button("OPÇÕES", false)
	options_btn.pressed.connect(open_options)
	buttons.add_child(options_btn)
	var quit := _button("SAIR", false)
	quit.pressed.connect(func(): get_tree().quit())
	buttons.add_child(quit)

func _build_result() -> void:
	result_root = _make_root(21)
	result_root.visible = false
	var dim := ColorRect.new()
	dim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	dim.color = Color(0.02, 0.035, 0.045, 0.7)
	dim.mouse_filter = Control.MOUSE_FILTER_IGNORE
	result_root.add_child(dim)
	var center := CenterContainer.new()
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	result_root.add_child(center)
	var panel := _panel(PANEL, PANEL_LINE, 2, 6)
	panel.custom_minimum_size = Vector2(600, 360)
	center.add_child(panel)
	var m := _margin(VBoxContainer.new(), 30)
	panel.add_child(m)
	var v := m.get_child(0) as VBoxContainer
	v.add_theme_constant_override("separation", 14)
	v.alignment = BoxContainer.ALIGNMENT_CENTER
	result_title = _label("VITÓRIA!", 54, TEAL_LIGHT, HORIZONTAL_ALIGNMENT_CENTER, title_font)
	v.add_child(result_title)
	result_sub = _label("", 15, TEXT, HORIZONTAL_ALIGNMENT_CENTER, body_font)
	v.add_child(result_sub)
	var buttons := HBoxContainer.new()
	buttons.alignment = BoxContainer.ALIGNMENT_CENTER
	buttons.add_theme_constant_override("separation", 12)
	v.add_child(buttons)
	var again := _button("JOGAR DE NOVO", true)
	again.pressed.connect(start_match)
	buttons.add_child(again)
	var menu := _button("MENU", false)
	menu.pressed.connect(return_to_menu)
	buttons.add_child(menu)

func _build_pause() -> void:
	pause_root = _make_root(22)
	pause_root.visible = false
	var dim := ColorRect.new()
	dim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	dim.color = Color(0.02, 0.035, 0.045, 0.62)
	dim.mouse_filter = Control.MOUSE_FILTER_IGNORE
	pause_root.add_child(dim)
	var center := CenterContainer.new()
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	pause_root.add_child(center)
	var panel := _panel(PANEL, PANEL_LINE, 2, 6)
	panel.custom_minimum_size = Vector2(700, 270)
	center.add_child(panel)
	var m := _margin(VBoxContainer.new(), 26)
	panel.add_child(m)
	var v := m.get_child(0) as VBoxContainer
	v.add_theme_constant_override("separation", 14)
	v.alignment = BoxContainer.ALIGNMENT_CENTER
	v.add_child(_label("PAUSADO", 44, TEAL_LIGHT, HORIZONTAL_ALIGNMENT_CENTER, title_font))
	var buttons := HBoxContainer.new()
	buttons.alignment = BoxContainer.ALIGNMENT_CENTER
	buttons.add_theme_constant_override("separation", 12)
	v.add_child(buttons)
	var cont := _button("CONTINUAR", true)
	cont.pressed.connect(func(): _set_paused(false))
	buttons.add_child(cont)
	var options_btn := _button("OPÇÕES", false)
	options_btn.pressed.connect(open_options)
	buttons.add_child(options_btn)
	var menu := _button("MENU", false)
	menu.pressed.connect(return_to_menu)
	buttons.add_child(menu)

func _set_ignore_mouse(node: Node) -> void:
	if node is Control:
		node.mouse_filter = Control.MOUSE_FILTER_IGNORE
	for child in node.get_children():
		_set_ignore_mouse(child)

# ============================================================
# áudio sintetizado (com pool de canais para não cortar sons simultâneos)
# ============================================================
func _build_audio() -> void:
	_add_sfx("throw", 0.14, func(t: float) -> float:
		return (sin(TAU * (700.0 - 400.0 * t) * t) * 0.2 + randf_range(-1, 1) * 0.12) * exp(-t * 24.0)
	)
	_add_sfx("hit", 0.22, func(t: float) -> float:
		return (sin(TAU * 105.0 * t) * 0.5 + randf_range(-1, 1) * 0.25) * exp(-t * 18.0)
	)
	_add_sfx("bounce", 0.16, func(t: float) -> float:
		var thump := sin(TAU * (118.0 - 50.0 * t) * t) * 0.42
		var noise := randf_range(-1, 1) * 0.16 * exp(-t * 55.0)
		return (thump + noise) * exp(-t * 24.0)
	)
	_add_sfx("catch", 0.12, func(t: float) -> float:
		return (sin(TAU * 560.0 * t) * 0.22 + sin(TAU * 840.0 * t) * 0.12) * exp(-t * 25.0)
	)
	_add_sfx("pass", 0.1, func(t: float) -> float:
		return sin(TAU * 420.0 * t) * 0.16 * exp(-t * 22.0)
	)
	_add_sfx("pickup", 0.1, func(t: float) -> float:
		return sin(TAU * 720.0 * t) * 0.16 * exp(-t * 28.0)
	)
	_add_sfx("special", 0.55, func(t: float) -> float:
		var env := exp(-t * 4.0)
		return (sin(TAU * (220.0 + 660.0 * t) * t) * 0.3 + randf_range(-1, 1) * 0.06) * env
	)
	_add_sfx("start", 0.3, func(t: float) -> float:
		return sin(TAU * (440.0 + 380.0 * t) * t) * 0.2 * minf(t * 30.0, 1.0) * exp(-t * 6.0)
	)
	_add_sfx("win", 0.5, func(t: float) -> float:
		var notes: Array[float] = [523.25, 659.25, 783.99, 1046.5]
		var idx := mini(int(t / 0.12), notes.size() - 1)
		return sin(TAU * notes[idx] * t) * 0.2 * exp(-t * 5.0)
	)
	_add_sfx("lose", 0.5, func(t: float) -> float:
		var notes: Array[float] = [392.0, 329.63, 261.63, 196.0]
		var idx := mini(int(t / 0.13), notes.size() - 1)
		return sin(TAU * notes[idx] * t) * 0.2 * exp(-t * 5.0)
	)
	_add_sfx("dodge", 0.16, func(t: float) -> float:
		var air := randf_range(-1, 1) * 0.26 * sin(minf(t / 0.16, 1.0) * PI)
		var sweep := sin(TAU * (320.0 + 480.0 * t) * t) * 0.14 * exp(-t * 16.0)
		return air + sweep
	)
	_add_sfx("parry", 0.24, func(t: float) -> float:
		var clang := (sin(TAU * 980.0 * t) * 0.28 + sin(TAU * 1470.0 * t) * 0.20 + sin(TAU * 2210.0 * t) * 0.12) * exp(-t * 18.0)
		var punch := sin(TAU * (150.0 - 90.0 * t) * t) * 0.45 * exp(-t * 24.0)
		return clang + punch
	)
	_add_sfx("volley", 0.18, func(t: float) -> float:
		var snap := (sin(TAU * (1100.0 - 750.0 * t) * t) * 0.28 + randf_range(-1, 1) * 0.22 * exp(-t * 45.0)) * exp(-t * 22.0)
		var sub := sin(TAU * (180.0 - 110.0 * t) * t) * 0.36 * exp(-t * 20.0)
		return snap + sub
	)
	_add_sfx("power_throw", 0.26, func(t: float) -> float:
		var boom := sin(TAU * (165.0 - 115.0 * t) * t) * 0.52 * exp(-t * 14.0)
		var whoosh := (sin(TAU * (520.0 - 320.0 * t) * t) * 0.22 + randf_range(-1, 1) * 0.20) * exp(-t * 18.0)
		return boom + whoosh
	)
	_add_sfx("feint", 0.09, func(t: float) -> float:
		return sin(TAU * (640.0 - 280.0 * t) * t) * 0.22 * exp(-t * 36.0)
	)
	_add_sfx("ko", 0.48, func(t: float) -> float:
		var sub_drop := sin(TAU * (135.0 * exp(-t * 3.8)) * t) * 0.58 * exp(-t * 5.2)
		var crack := randf_range(-1, 1) * 0.35 * exp(-t * 38.0)
		return sub_drop + crack
	)

func _add_sfx(sfx_name: String, duration: float, gen: Callable) -> void:
	var rate := 22050
	var count := int(duration * rate)
	var bytes := PackedByteArray()
	bytes.resize(count * 2)
	for i in range(count):
		var t := float(i) / float(rate)
		var s: float = clampf(gen.call(t), -0.95, 0.95)
		bytes.encode_s16(i * 2, int(s * 32767.0))
	var stream := AudioStreamWAV.new()
	stream.format = AudioStreamWAV.FORMAT_16_BITS
	stream.mix_rate = rate
	stream.stereo = false
	stream.data = bytes
	var pool: Array[AudioStreamPlayer] = []
	for _k in range(SFX_POOL_SIZE):
		var player := AudioStreamPlayer.new()
		player.stream = stream
		player.volume_db = -10.0
		add_child(player)
		pool.append(player)
	_audio_pools[sfx_name] = pool
	_audio_idx[sfx_name] = 0

func play_sfx(sfx_name: String, pitch: float = -1.0) -> void:
	if not _audio_pools.has(sfx_name):
		return
	var pool: Array = _audio_pools[sfx_name]
	var idx: int = _audio_idx[sfx_name]
	var p: AudioStreamPlayer = pool[idx]
	_audio_idx[sfx_name] = (idx + 1) % pool.size()
	if p:
		if pitch >= 0.0:
			p.pitch_scale = pitch
		else:
			p.pitch_scale = randf_range(0.96, 1.05) if sfx_name in ["throw", "hit", "pickup", "pass"] else 1.0
		p.play()

# ============================================================
# captura / testes
# ============================================================
func _capture(tag: String) -> void:
	await RenderingServer.frame_post_draw
	var dir := ProjectSettings.globalize_path("res://captures")
	DirAccess.make_dir_recursive_absolute(dir)
	var stamp := Time.get_datetime_string_from_system().replace(":", "-").replace(" ", "_")
	var path := "res://captures/%s_%s.png" % [tag, stamp]
	var img := get_viewport().get_texture().get_image()
	var err := img.save_png(path)
	print("CAPTURE ", path, " err=", err)

func _capture_to(path: String) -> void:
	await RenderingServer.frame_post_draw
	var img := get_viewport().get_texture().get_image()
	var global := ProjectSettings.globalize_path(path)
	DirAccess.make_dir_recursive_absolute(global.get_base_dir())
	var err := img.save_png(global)
	print("CAPTURE ", path, " err=", err, " size=%dx%d" % [img.get_width(), img.get_height()])


func _cmd_arg(prefix: String, fallback: String = "") -> String:
	for a in OS.get_cmdline_user_args():
		if String(a).begins_with(prefix):
			return String(a).substr(prefix.length())
	return fallback


func _filter_id_name(id: String) -> String:
	return id if id != "" else "off"


func _prepare_filter_reference() -> TextureRect:
	DisplayServer.window_set_size(Vector2i(960, 540))
	await get_tree().process_frame
	await get_tree().process_frame
	var layer := CanvasLayer.new()
	layer.name = "FilterReferenceLayer"
	layer.layer = 3
	add_child(layer)
	var tr := TextureRect.new()
	tr.name = "FilterReferenceImage"
	tr.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var ref_img := Image.load_from_file(ProjectSettings.globalize_path("res://captures/filter_ref_source.png"))
	if ref_img != null:
		tr.texture = ImageTexture.create_from_image(ref_img)
	tr.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	tr.stretch_mode = TextureRect.STRETCH_SCALE
	tr.mouse_filter = Control.MOUSE_FILTER_IGNORE
	layer.add_child(tr)
	if hud_root:
		hud_root.visible = false
	if reticle:
		reticle.visible = false
	if menu_root:
		menu_root.visible = false
	if result_root:
		result_root.visible = false
	if pause_root:
		pause_root.visible = false
	if options_menu != null and options_menu.is_open():
		options_menu.close(false)
	options_menu.debug_apply_filter("")
	filter_fx.freeze_noise_at(0)
	return tr


func _test_filters() -> void:
	var failures: Array[String] = []
	var checks := [0]
	var check := func(cond: bool, label: String) -> void:
		checks[0] += 1
		if not cond:
			failures.append(label)
	check.call(filter_fx != null, "filter_fx_existe")
	check.call(options_menu != null, "options_existe")
	if filter_fx == null or options_menu == null:
		print("FILTER_TEST ok=false checks=%d failures=%s" % [checks[0], failures])
		get_tree().quit(1)
		return
	check.call(filter_fx.get_layer_number() == 5, "layer_5")
	var mat: ShaderMaterial = filter_fx.get_material()
	check.call(mat != null and mat.shader != null, "shader_material")
	if filter_fx.has_method("get_children"):
		var has_backbuffer := false
		var has_rect := false
		for node in filter_fx.find_children("*", "BackBufferCopy", true, false):
			has_backbuffer = true
		for node in filter_fx.find_children("*", "ColorRect", true, false):
			var cr := node as ColorRect
			if cr != null and cr.name == "FilterPass":
				has_rect = true
				check.call(cr.mouse_filter == Control.MOUSE_FILTER_IGNORE, "pass_mouse_ignore")
		check.call(has_backbuffer, "backbuffer_existe")
		check.call(has_rect, "filter_rect_existe")
	options_menu.open()
	options_menu._set_tab("filter")
	await get_tree().process_frame
	var preview = options_menu._filter_preview
	check.call(preview != null, "preview_existe")
	if preview != null:
		check.call(preview.get_preview_viewport() != null, "preview_viewport")
		check.call(preview.get_preview_viewport().size == Vector2i(960, 540), "preview_960x540")
		check.call(preview.get_preview_viewport().render_target_update_mode == SubViewport.UPDATE_ALWAYS, "preview_render_ativo")
		preview.pause_preview(true)
		check.call(preview.is_paused(), "preview_pausa")
		preview.pause_preview(false)
		preview.set_noise_frozen(true)
		check.call(preview.is_noise_frozen(), "preview_ruido_congela")
		preview.set_noise_frozen(false)
		preview.replay()
	options_menu._set_tab("game")
	await get_tree().process_frame
	if preview != null:
		check.call(preview.get_preview_viewport().render_target_update_mode == SubViewport.UPDATE_DISABLED, "preview_suspende_oculto")
	var expected_modes := {"print": 0, "signal": 4, "scan": 5}
	var expected_strength := {"print": 0.90, "signal": 0.85, "scan": 1.0}
	for id in FilterCatalog.ORDER:
		options_menu.debug_apply_filter(id)
		check.call(filter_fx.get_style_id() == id, "active_" + id)
		check.call(filter_fx.is_pass_enabled(), "pass_on_" + id)
		check.call(int(mat.get_shader_parameter("mode")) == int(expected_modes[id]), "mode_" + id)
		check.call(is_equal_approx(float(mat.get_shader_parameter("strength")), float(expected_strength[id])), "default_strength_" + id)
		for key in FilterCatalog.param_keys(id):
			var value: float = filter_fx.get_param(key)
			var p := FilterCatalog.param_def(id, key)
			check.call(is_equal_approx(value, float(p["default"])), "default_%s_%s" % [id, key])
		var s_key := "%s:strength" % id
		if options_menu._filter_sliders.has(s_key):
			var slider: HSlider = options_menu._filter_sliders[s_key]
			check.call(is_equal_approx(slider.value, float(expected_strength[id])), "slider_default_" + id)
	options_menu.debug_apply_filter("print")
	options_menu.debug_set_param("print", "strength", 0.0)
	check.call(not filter_fx.is_pass_enabled(), "strength_zero_sem_passe")
	options_menu.debug_set_param("print", "strength", 0.90)
	check.call(filter_fx.is_pass_enabled(), "strength_restaura_passe")
	options_menu.debug_set_bypass(true)
	check.call(not filter_fx.is_pass_enabled(), "bypass_sem_passe")
	options_menu.debug_set_bypass(false)
	check.call(filter_fx.is_pass_enabled(), "bypass_restaura")
	options_menu.debug_set_compare(true, 0.37)
	check.call(is_equal_approx(float(mat.get_shader_parameter("split")), 0.37), "split_uniform")
	check.call(bool(mat.get_shader_parameter("compare")), "compare_uniform")
	options_menu.debug_set_compare(false)
	check.call(FilterCatalog.has_filter("print") and FilterCatalog.has_filter("signal") and FilterCatalog.has_filter("scan"), "ids")
	options_menu.debug_apply_filter("print")
	options_menu.debug_set_param("print", "detail", 9.0)
	options_menu._restore_filter_preset()
	check.call(is_equal_approx(filter_fx.get_param("detail"), 5.2), "restaura_preset")
	check.call(not FilterCatalog.has_filter("cel") and not FilterCatalog.has_filter("ps1") and not FilterCatalog.has_filter("film"), "apenas_3_filtros")
	check.call(is_equal_approx(FilterCatalog.sanitize_param("print", "detail", 999.0), 12.0), "sanitize_max")
	check.call(is_equal_approx(FilterCatalog.sanitize_param("print", "detail", -5.0), 2.0), "sanitize_min")
	check.call(is_equal_approx(FilterCatalog.sanitize_param("signal", "strength", 2.0), 1.0), "sanitize_strength")
	check.call(is_equal_approx(FilterCatalog.sanitize_param("scan", "detail", 3.13), 3.25), "sanitize_step")
	# Persistencia: preserva uma chave desconhecida e restaura o arquivo original.
	var original := PackedByteArray()
	var had_file := FileAccess.file_exists("user://dodgeball_options.cfg")
	if had_file:
		original = FileAccess.get_file_as_bytes("user://dodgeball_options.cfg")
	var seed_cfg := ConfigFile.new()
	seed_cfg.load("user://dodgeball_options.cfg")
	seed_cfg.set_value("concurrent_test", "sentinel", "preservar")
	seed_cfg.save("user://dodgeball_options.cfg")
	options_menu.debug_apply_filter("signal", {"strength": 0.42, "detail": 7.25, "grain": 0.11, "tone": 0.87})
	options_menu._dirty = true
	var saved: bool = options_menu._save_config()
	check.call(saved, "save_ok")
	var reread := ConfigFile.new()
	check.call(reread.load("user://dodgeball_options.cfg") == OK, "reload_ok")
	check.call(String(reread.get_value("concurrent_test", "sentinel", "")) == "preservar", "preserva_chave_concorrente")
	check.call(String(reread.get_value("filters", "active", "")) == "signal", "persiste_ativo")
	check.call(is_equal_approx(float(reread.get_value("filter_signal", "detail", 0.0)), 7.25), "persiste_detail")
	check.call(is_equal_approx(float(reread.get_value("filter_signal", "tone", 0.0)), 0.87), "persiste_tone")
	check.call(is_equal_approx(float(reread.get_value("filter_print", "detail", 0.0)), 5.2), "persiste_print_default")
	options_menu._filter_active_id = ""
	options_menu._filter_params["signal"]["grain"] = 0.0
	options_menu._load_config()
	check.call(options_menu._filter_active_id == "signal", "load_restaura_ativo")
	check.call(is_equal_approx(float(options_menu._filter_params["signal"]["grain"]), 0.11), "load_restaura_grain")
	check.call(is_equal_approx(float(options_menu._filter_params["signal"]["detail"]), 7.25), "load_restaura_detail")
	var bad_cfg := ConfigFile.new()
	bad_cfg.load("user://dodgeball_options.cfg")
	bad_cfg.set_value("filters", "active", "cel")
	bad_cfg.set_value("filter_print", "detail", "abc")
	bad_cfg.set_value("filter_signal", "strength", 99.0)
	bad_cfg.save("user://dodgeball_options.cfg")
	options_menu._load_config()
	check.call(options_menu._filter_active_id == "", "load_id_invalido_desativa")
	check.call(is_equal_approx(float(options_menu._filter_params["print"]["detail"]), 5.2), "load_tipo_invalido_default")
	check.call(is_equal_approx(float(options_menu._filter_params["signal"]["strength"]), 1.0), "load_limite_clamp")
	options_menu.debug_apply_filter("scan")
	options_menu._dirty = true
	options_menu.close(true)
	var close_cfg := ConfigFile.new()
	check.call(close_cfg.load("user://dodgeball_options.cfg") == OK, "close_salva_cfg")
	check.call(String(close_cfg.get_value("filters", "active", "")) == "scan", "close_persiste_ativo")
	if had_file:
		var f := FileAccess.open("user://dodgeball_options.cfg", FileAccess.WRITE)
		if f != null:
			f.store_buffer(original)
			f.close()
	else:
		DirAccess.remove_absolute(ProjectSettings.globalize_path("user://dodgeball_options.cfg"))
	options_menu.debug_apply_filter("")
	options_menu.close(false)
	var ok := failures.is_empty()
	print("FILTER_TEST ok=%s checks=%d failures=%s active=%s" % [ok, checks[0], failures, filter_fx.get_style_id()])
	await get_tree().process_frame
	get_tree().quit(0 if ok else 1)


func _capture_filter_stills() -> void:
	_autoplay = true
	start_match()
	await get_tree().create_timer(2.4).timeout
	get_tree().paused = true
	filter_fx.freeze_noise_at(0)
	options_menu.debug_apply_filter("")
	await get_tree().process_frame
	await _capture_to("res://captures/filter_still_off_hud.png")
	for id in FilterCatalog.ORDER:
		options_menu.debug_apply_filter(id)
		filter_fx.freeze_noise_at(0)
		await get_tree().process_frame
		await get_tree().process_frame
		await _capture_to("res://captures/filter_still_%s_hud.png" % id)
	if hud_root:
		hud_root.visible = false
	if reticle:
		reticle.visible = false
	for id in FilterCatalog.ORDER:
		options_menu.debug_apply_filter(id)
		filter_fx.freeze_noise_at(0)
		await get_tree().process_frame
		await get_tree().process_frame
		await _capture_to("res://captures/filter_still_%s_clean.png" % id)
	if hud_root:
		hud_root.visible = true
	options_menu.debug_apply_filter("signal")
	options_menu.debug_set_compare(true, 0.5)
	filter_fx.freeze_noise_at(0)
	await get_tree().process_frame
	await get_tree().process_frame
	await _capture_to("res://captures/filter_still_ab_hud.png")
	options_menu.debug_set_compare(false)
	options_menu.debug_set_bypass(true)
	filter_fx.freeze_noise_at(0)
	await get_tree().process_frame
	await get_tree().process_frame
	await _capture_to("res://captures/filter_still_bypass_hud.png")
	options_menu.debug_set_bypass(false)
	options_menu.debug_apply_filter("")
	get_tree().paused = false
	await get_tree().create_timer(0.2).timeout
	get_tree().quit()


func _capture_filter_reference_source() -> void:
	DisplayServer.window_set_size(Vector2i(960, 540))
	await get_tree().process_frame
	await get_tree().process_frame
	_autoplay = true
	start_match()
	await get_tree().create_timer(1.8).timeout
	_snap_camera()
	await get_tree().create_timer(0.35).timeout
	get_tree().paused = true
	if hud_root:
		hud_root.visible = false
	if reticle:
		reticle.visible = false
	if menu_root:
		menu_root.visible = false
	var ref_cam := Camera3D.new()
	ref_cam.fov = 52.0
	ref_cam.near = 0.05
	ref_cam.far = 120.0
	add_child(ref_cam)
	ref_cam.position = Vector3(18.5, 10.8, 17.5)
	ref_cam.look_at(Vector3(-0.5, 0.55, 0.0), Vector3.UP)
	ref_cam.current = true
	options_menu.debug_apply_filter("")
	filter_fx.freeze_noise_at(0)
	await get_tree().process_frame
	await get_tree().process_frame
	await _capture_to("res://captures/filter_ref_source.png")
	get_tree().paused = false
	get_tree().quit()


func _capture_filter_reference_outputs() -> void:
	var _tr := await _prepare_filter_reference()
	await get_tree().process_frame
	await get_tree().process_frame
	await _capture_to("res://captures/filter_ref_off.png")
	for id in FilterCatalog.ORDER:
		options_menu.debug_apply_filter(id)
		filter_fx.freeze_noise_at(0)
		await get_tree().process_frame
		await get_tree().process_frame
		await _capture_to("res://captures/filter_ref_%s.png" % id)
	options_menu.debug_apply_filter("")
	await get_tree().process_frame
	get_tree().quit()


func _capture_filter_sweep() -> void:
	var _tr := await _prepare_filter_reference()
	await get_tree().process_frame
	await get_tree().process_frame
	for id in FilterCatalog.ORDER:
		options_menu.debug_apply_filter(id)
		filter_fx.freeze_noise_at(0)
		await get_tree().process_frame
		await get_tree().process_frame
		await _capture_to("res://captures/filter_sweep_%s_default.png" % id)
		for key in FilterCatalog.param_keys(id):
			var p := FilterCatalog.param_def(id, key)
			options_menu.debug_set_param(id, key, float(p["min"]))
			filter_fx.freeze_noise_at(0)
			await get_tree().process_frame
			await _capture_to("res://captures/filter_sweep_%s_%s_min.png" % [id, key])
			options_menu.debug_set_param(id, key, float(p["max"]))
			filter_fx.freeze_noise_at(0)
			await get_tree().process_frame
			await _capture_to("res://captures/filter_sweep_%s_%s_max.png" % [id, key])
			options_menu.debug_set_param(id, key, float(p["default"]))
	filter_fx.freeze_noise_at(0)
	options_menu.debug_apply_filter("")
	get_tree().quit()


func _run_filter_demo() -> void:
	_autoplay = true
	start_match()
	var layer := CanvasLayer.new()
	layer.layer = 25
	add_child(layer)
	var label := Label.new()
	label.set_anchors_and_offsets_preset(Control.PRESET_TOP_WIDE)
	label.position.y = 22
	label.custom_minimum_size = Vector2(0, 48)
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.add_theme_font_override("font", title_font)
	label.add_theme_font_size_override("font_size", 26)
	label.add_theme_color_override("font_color", Color("#ffe066"))
	label.add_theme_color_override("font_outline_color", Color("#0c1216"))
	label.add_theme_constant_override("outline_size", 6)
	layer.add_child(label)
	var ids := [FilterCatalog.PRINT, FilterCatalog.SIGNAL, FilterCatalog.SCAN]
	var index := 0
	for _i in range(4):
		var id := String(ids[index % ids.size()])
		label.text = FilterCatalog.display_name(id) + "  ·  PÓS-PROCESSAMENTO EM TEMPO REAL"
		options_menu.debug_apply_filter(id)
		index += 1
		await get_tree().create_timer(4.5).timeout
	label.text = "DESATIVADO"
	options_menu.debug_apply_filter("")
	await get_tree().create_timer(1.0).timeout
	get_tree().quit()


func _animate_slider(slider: HSlider, from_value: float, to_value: float, duration: float) -> void:
	if slider == null:
		return
	slider.value = from_value
	var elapsed := 0.0
	while elapsed < duration:
		await get_tree().process_frame
		elapsed += get_process_delta_time()
		var k := clampf(elapsed / maxf(duration, 0.0001), 0.0, 1.0)
		slider.value = lerpf(from_value, to_value, k)
	slider.value = to_value


func _run_filter_slider_demo() -> void:
	_autoplay = true
	start_match()
	await get_tree().create_timer(1.0).timeout
	_set_paused(true)
	options_menu.open()
	options_menu._set_tab("filter")
	await get_tree().create_timer(0.8).timeout
	for id in FilterCatalog.ORDER:
		options_menu.debug_apply_filter(id)
		await get_tree().create_timer(0.35).timeout
		for key in ["strength", "detail"]:
			var slider: HSlider = options_menu._filter_sliders.get("%s:%s" % [id, key])
			if slider == null:
				continue
			var default_value := float(FilterCatalog.param_def(id, key)["default"])
			var max_value := float(FilterCatalog.param_def(id, key)["max"])
			var min_value := float(FilterCatalog.param_def(id, key)["min"])
			await _animate_slider(slider, default_value, max_value, 1.30)
			await _animate_slider(slider, max_value, min_value, 0.80)
			await _animate_slider(slider, min_value, default_value, 0.80)
		await get_tree().create_timer(0.30).timeout
	options_menu.debug_apply_filter(FilterCatalog.SIGNAL)
	options_menu.debug_set_compare(true, 0.5)
	await get_tree().create_timer(0.35).timeout
	var split_slider: HSlider = options_menu._filter_split_slider
	await _animate_slider(split_slider, 0.5, 0.92, 1.10)
	await _animate_slider(split_slider, 0.92, 0.08, 1.10)
	await _animate_slider(split_slider, 0.08, 0.5, 0.80)
	options_menu.debug_set_compare(false)
	await get_tree().create_timer(0.30).timeout
	options_menu.debug_set_bypass(true)
	await get_tree().create_timer(0.90).timeout
	options_menu.debug_set_bypass(false)
	await get_tree().create_timer(0.60).timeout
	options_menu.close(false)
	get_tree().paused = false
	await get_tree().create_timer(0.4).timeout
	get_tree().quit()


func _capture_filter_reticle() -> void:
	_autoplay = false
	start_match()
	await get_tree().create_timer(1.2).timeout
	get_tree().paused = true
	if hud_root:
		hud_root.visible = true
	if reticle:
		reticle.visible = true
		reticle.global_position = Vector3(0.0, 0.045, 0.0)
		reticle.rotation.y = 0.35
		reticle.scale = Vector3(1.08, 1.0, 1.08)
	filter_fx.freeze_noise_at(0)
	options_menu.debug_apply_filter("")
	await get_tree().process_frame
	await get_tree().process_frame
	await _capture_to("res://captures/filter_reticle_off.png")
	for id in FilterCatalog.ORDER:
		options_menu.debug_apply_filter(id)
		filter_fx.freeze_noise_at(0)
		if reticle:
			reticle.visible = true
			reticle.global_position = Vector3(0.0, 0.045, 0.0)
		await get_tree().process_frame
		await get_tree().process_frame
		await _capture_to("res://captures/filter_reticle_%s.png" % id)
	options_menu.debug_apply_filter("")
	get_tree().paused = false
	get_tree().quit()


func _capture_filter_resolutions() -> void:
	_autoplay = true
	start_match()
	await get_tree().create_timer(1.4).timeout
	get_tree().paused = true
	filter_fx.freeze_noise_at(0)
	for target in [Vector2i(1280, 720), Vector2i(1280, 800), Vector2i(1920, 1080)]:
		DisplayServer.window_set_size(target)
		await get_tree().process_frame
		await get_tree().process_frame
		await get_tree().process_frame
		var tag := "%dx%d" % [target.x, target.y]
		for id in FilterCatalog.ORDER:
			options_menu.debug_apply_filter(id)
			filter_fx.freeze_noise_at(0)
			await get_tree().process_frame
			await get_tree().process_frame
			await _capture_to("res://captures/filter_res_%s_%s.png" % [tag, id])
	options_menu.debug_apply_filter("")
	get_tree().paused = false
	get_tree().quit()


func _run_filter_bench() -> void:
	var requested := _cmd_arg("--bench-filter=", "off")
	_autoplay = true
	start_match()
	await get_tree().create_timer(0.8).timeout
	get_tree().paused = true
	var cam := Camera3D.new()
	cam.fov = 52.0
	cam.near = 0.05
	cam.far = 120.0
	add_child(cam)
	cam.position = Vector3(18.5, 10.8, 17.5)
	cam.look_at(Vector3(-0.5, 0.55, 0.0), Vector3.UP)
	cam.current = true
	options_menu.debug_apply_filter(requested if requested != "off" else "")
	filter_fx.freeze_noise_at(0)
	var size := DisplayServer.window_get_size()
	print("FILTER_BENCH start mode=%s size=%dx%d" % [requested, size.x, size.y])
	await get_tree().create_timer(8.0, true).timeout
	print("FILTER_BENCH end mode=%s" % requested)
	get_tree().quit()


func _run_filter_bench_reference() -> void:
	var requested := _cmd_arg("--bench-filter=", "off")
	var _tr := await _prepare_filter_reference()
	DisplayServer.window_set_size(Vector2i(1600, 900))
	await get_tree().process_frame
	await get_tree().process_frame
	await get_tree().process_frame
	get_viewport().disable_3d = true
	options_menu.debug_apply_filter(requested if requested != "off" else "")
	filter_fx.freeze_noise_at(0)
	var size := DisplayServer.window_get_size()
	print("FILTER_BENCH_REF start mode=%s size=%dx%d" % [requested, size.x, size.y])
	await get_tree().create_timer(8.0, true).timeout
	print("FILTER_BENCH_REF end mode=%s" % requested)
	get_tree().quit()


func _test_filter_preview_animation() -> void:
	_autoplay = true
	start_match()
	await get_tree().create_timer(0.8).timeout
	_set_paused(true)
	options_menu.open()
	options_menu._set_tab("filter")
	options_menu.debug_apply_filter("print")
	var preview = options_menu._filter_preview
	var ok := preview != null
	var puffs := 0
	if preview != null:
		preview.replay()
		await get_tree().create_timer(0.8).timeout
		await RenderingServer.frame_post_draw
		var img_a: Image = preview.get_preview_viewport().get_texture().get_image()
		img_a.save_png("res://captures/filter_preview_a.png")
		var a_bytes := img_a.get_data()
		await get_tree().create_timer(1.2).timeout
		await RenderingServer.frame_post_draw
		var img_b: Image = preview.get_preview_viewport().get_texture().get_image()
		img_b.save_png("res://captures/filter_preview_b.png")
		var b_bytes := img_b.get_data()
		var diff := 0
		for i in range(0, mini(a_bytes.size(), b_bytes.size()), 97):
			if a_bytes[i] != b_bytes[i]:
				diff += 1
		puffs = 0
		for child in preview._stage.get_children():
			if String(child.name).begins_with("ImpactPuff") or child.has_method("configure"):
				puffs += 1
		print("FILTER_PREVIEW_TEST ok=%s diff_samples=%d puffs=%d size=%s" % [ok and diff > 0, diff, puffs, str(preview.get_preview_viewport().size)])
	options_menu.close(false)
	get_tree().paused = false
	await get_tree().create_timer(0.2).timeout
	get_tree().quit(0 if ok else 1)


func _debug_filter_layout() -> void:
	_autoplay = true
	start_match()
	await get_tree().create_timer(0.8).timeout
	_set_paused(true)
	options_menu.open()
	options_menu._set_tab("filter")
	options_menu.debug_apply_filter("print")
	await get_tree().create_timer(1.0).timeout
	var preview = options_menu._filter_preview
	if preview != null:
		var chain: Node = preview
		for depth in range(9):
			if chain is Control:
				print("FILTER_LAYOUT %d %s pos=%s size=%s vis=%s" % [depth, chain.name, (chain as Control).global_position, (chain as Control).size, (chain as Control).is_visible_in_tree()])
			else:
				print("FILTER_LAYOUT %d %s %s" % [depth, chain.name, chain.get_class()])
			chain = chain.get_parent()
			if chain == null:
				break
		await RenderingServer.frame_post_draw
		var img: Image = preview.get_preview_viewport().get_texture().get_image()
		img.save_png("res://captures/filter_layout_direct.png")
	await _capture_to("res://captures/filter_layout_root.png")
	options_menu.close(false)
	get_tree().paused = false
	get_tree().quit()


func _capture_filter_ab() -> void:
	_autoplay = true
	start_match()
	await get_tree().create_timer(1.6).timeout
	get_tree().paused = true
	options_menu.debug_apply_filter("signal")
	filter_fx.freeze_noise_at(0)
	for split in [0.25, 0.75]:
		options_menu.debug_set_compare(true, split)
		filter_fx.freeze_noise_at(0)
		await get_tree().process_frame
		await get_tree().process_frame
		await _capture_to("res://captures/filter_ab_%d.png" % int(split * 100.0))
	options_menu.debug_set_compare(false)
	options_menu.debug_apply_filter("")
	get_tree().paused = false
	get_tree().quit()


func _filter_persist_write() -> void:
	options_menu.debug_apply_filter("scan", {"strength": 0.42, "detail": 6.25, "grain": 0.33, "tone": 0.77})
	options_menu._dirty = true
	options_menu.close(true)
	var state: Dictionary = options_menu.debug_get_filter_state()
	print("FILTER_PERSIST_WRITE active=%s params=%s" % [state.get("active", ""), state.get("params", {})])
	await get_tree().process_frame
	get_tree().quit()


func _filter_persist_read() -> void:
	await get_tree().create_timer(0.4).timeout
	var state: Dictionary = options_menu.debug_get_filter_state()
	var fx_state: Dictionary = filter_fx.get_state()
	print("FILTER_PERSIST_READ active=%s fx=%s params=%s" % [state.get("active", ""), fx_state.get("active", ""), state.get("params", {})])
	var ok := String(state.get("active", "")) == "scan" and String(fx_state.get("active", "")) == "scan"
	ok = ok and is_equal_approx(float(state["params"]["scan"]["strength"]), 0.42)
	ok = ok and is_equal_approx(float(state["params"]["scan"]["detail"]), 6.25)
	ok = ok and is_equal_approx(float(state["params"]["scan"]["grain"]), 0.33)
	ok = ok and is_equal_approx(float(state["params"]["scan"]["tone"]), 0.77)
	print("FILTER_PERSIST ok=%s" % ok)
	get_tree().quit(0 if ok else 1)


func _handle_cmdline() -> void:
	var args := OS.get_cmdline_user_args()
	if args.has("--hud-lab"):
		await get_tree().create_timer(0.25).timeout
		_toggle_hud_lab()
		return
	if args.has("--capture-menu"):
		await get_tree().create_timer(1.2).timeout
		await _capture("menu")
		await get_tree().create_timer(0.2).timeout
		get_tree().quit()
		return
	if args.has("--capture-player"):
		start_match()
		await get_tree().create_timer(0.8).timeout
		Input.warp_mouse(get_viewport().get_visible_rect().size * Vector2(0.58, 0.52))
		await get_tree().create_timer(0.4).timeout
		await _capture("player")
		await get_tree().create_timer(0.2).timeout
		get_tree().quit()
		return
	if args.has("--capture-game"):
		_autoplay = true
		start_match()
		await get_tree().create_timer(2.5).timeout
		await _capture("game_1")
		await get_tree().create_timer(2.4).timeout
		await _capture("game_2")
		await get_tree().create_timer(0.2).timeout
		get_tree().quit()
		return
	if args.has("--guardian-demo"):
		_autoplay = true
		start_match()
		await get_tree().create_timer(16.0).timeout
		get_tree().quit()
		return
	if args.has("--capture-mummy"):
		_autoplay = true
		start_match()
		await get_tree().create_timer(0.6).timeout
		_capture_focus = inner_team[1][0]
		_snap_camera()
		await get_tree().create_timer(7.0).timeout
		get_tree().quit()
		return
	if args.has("--capture-mummy-match"):
		_autoplay = true
		start_match()
		await get_tree().create_timer(1.0).timeout
		_capture_focus = inner_team[1][0]
		_snap_camera()
		await get_tree().create_timer(120.0).timeout
		get_tree().quit()
		return
	if args.has("--showcase-dodge"):
		_autoplay = true
		start_match()
		await get_tree().create_timer(1.0).timeout
		var md = inner_team[1][0]
		var spawn: Vector3 = inner_spawns[1][0]
		_capture_focus = md
		var cam2 := Camera3D.new()
		cam2.fov = 48.0
		add_child(cam2)
		cam2.global_position = spawn + Vector3(0, 3.2, 9.0)
		cam2.look_at(spawn + Vector3(0, 1.0, 0), Vector3.UP)
		cam2.current = true
		var t := 0.0
		var next_dash := 2.0
		while t < 60.0:
			await get_tree().create_timer(0.5).timeout
			t += 0.5
			if t >= next_dash:
				if is_instance_valid(md):
					md.reset_for_match(spawn)
					md.force_mummy_dash()
				next_dash += 9.0
		get_tree().quit()
		return
	if args.has("--showcase-dodge-slow"):
		_autoplay = true
		start_match()
		await get_tree().create_timer(1.0).timeout
		var md = inner_team[1][0]
		var dashes := 10
		var start := Vector3(-8.0, 0.03, 0.0)
		_capture_focus = md
		md.global_position = start
		var box := AABB()
		var has_box := false
		for _m in md.find_children("*", "MeshInstance3D", true, false):
			var _mi := _m as MeshInstance3D
			if _mi == null or _mi.mesh == null:
				continue
			var _b: AABB = _mi.global_transform * _mi.mesh.get_aabb()
			if not has_box:
				box = _b
				has_box = true
			else:
				box = box.merge(_b)
		var focus_pos: Vector3 = md.global_position + Vector3(0, 1.0, 0)
		if has_box:
			focus_pos = box.get_center()
		var cam2 := Camera3D.new()
		cam2.fov = 42.0
		add_child(cam2)
		cam2.global_position = focus_pos + Vector3(0, 2.0, 6.0)
		cam2.look_at(focus_pos + Vector3(0, 0.1, 0), Vector3.UP)
		cam2.current = true
		for i in range(dashes):
			md.global_position = start
			md.velocity = Vector3.ZERO
			await get_tree().create_timer(1.2).timeout
			Engine.time_scale = 0.18
			md.force_mummy_dash()
			await get_tree().create_timer(2.6, true, false, true).timeout
			Engine.time_scale = 1.0
			await get_tree().create_timer(1.8).timeout
		await get_tree().create_timer(1.0).timeout
		get_tree().quit()
		return
	if args.has("--audit-mummy"):
		_autoplay = true
		start_match()
		await get_tree().create_timer(0.9).timeout
		var m = inner_team[1][0]
		_capture_focus = m
		_snap_camera()
		m.set_physics_process(false)
		m.collision_layer = 0
		var layer := CanvasLayer.new()
		add_child(layer)
		var bar := ColorRect.new()
		bar.position = Vector2(0, 168)
		bar.size = Vector2(get_viewport().get_visible_rect().size.x, 74)
		bar.color = Color(0.04, 0.07, 0.09, 0.88)
		layer.add_child(bar)
		var label := Label.new()
		label.position = Vector2(0, 168)
		label.size = Vector2(get_viewport().get_visible_rect().size.x, 74)
		label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		label.add_theme_font_size_override("font_size", 38)
		label.add_theme_color_override("font_color", YELLOW)
		label.add_theme_color_override("font_outline_color", INK)
		label.add_theme_constant_override("outline_size", 8)
		layer.add_child(label)
		var states := [
			["0137_00", "IDLE", 1.4, true, 1.0],
			["0137_01", "CORRIDA (1.25x)", 1.4, true, 1.25],
			["0137_11", "ATAQUE / DISPARO", 1.6, false, 1.0],
			["0137_10", "RECEBER DANO", 1.4, false, 1.0],
			["0137_32", "PARRY / TAPA", 1.6, false, 1.0],
			["0137_12", "SEGURAR / BLOQUEAR", 1.6, false, 1.0],
			["0137_30", "DERROTADO / TIME OUT", 2.6, false, 1.0],
			["0137_50", "DANÇA DA VITÓRIA", 3.0, true, 1.0],
		]
		for s in states:
			label.text = str(s[0]) + "  —  " + str(s[1])
			m.mummy_audit_play(str(s[0]), s[3], s[4])
			await get_tree().create_timer(s[2]).timeout
		get_tree().quit()
		return
	if args.has("--sim"):
		_autoplay = true
		start_match()
		Engine.time_scale = 4.0
		var deadline := Time.get_ticks_msec() + 80000
		while match_state == MatchState.PLAYING and Time.get_ticks_msec() < deadline:
			await get_tree().create_timer(0.35).timeout
		var a0 := _alive_inner(0)
		var a1 := _alive_inner(1)
		var h0 := _team_hp(0)
		var h1 := _team_hp(1)
		var title := result_title.text if result_title else ""
		var ok := match_state == MatchState.RESULT
		print("SIM_RESULT ok=%s state=%d inner0=%d inner1=%d hp0=%d hp1=%d time=%.1f title=%s" % [ok, match_state, a0, a1, int(h0), int(h1), time_left, title])
		await get_tree().create_timer(0.7).timeout
		get_tree().quit(0 if ok else 1)
		return
	if args.has("--capture-vfx"):
		start_match()
		human.debug_sprint = true
		await get_tree().create_timer(0.4).timeout
		_send_key(KEY_A, true)
		await get_tree().create_timer(0.18).timeout
		await _capture("vfx_ramps")
		await get_tree().create_timer(0.8).timeout
		await _capture("vfx_dash")
		await get_tree().create_timer(0.6).timeout
		_send_key(KEY_A, false)
		human.debug_sprint = false
		spawn_impact_vfx(human.global_position + Vector3(0.0, 1.0, 1.5), 6.0)
		await get_tree().create_timer(0.18).timeout
		await _capture("vfx_impact")
		if _atmo and _atmo.has_method("burst"):
			_atmo.burst()
		await get_tree().create_timer(0.35).timeout
		await _capture("vfx_wind")
		await get_tree().create_timer(0.3).timeout
		get_tree().quit()
		return
	if args.has("--capture-trail"):
		start_match()
		human.debug_sprint = true
		await get_tree().create_timer(0.5).timeout
		_send_key(KEY_A, true)
		await get_tree().create_timer(1.0).timeout
		await _capture("trail_1")
		await get_tree().create_timer(0.8).timeout
		await _capture("trail_2")
		await get_tree().create_timer(0.6).timeout
		_send_key(KEY_A, false)
		human.debug_sprint = false
		await get_tree().create_timer(0.5).timeout
		await _capture("trail_3")
		await get_tree().create_timer(0.2).timeout
		get_tree().quit()
		return
	if args.has("--input-test"):
		_test_input.call_deferred()
		return
	if args.has("--ko-test"):
		_test_ko.call_deferred()
		return
	if args.has("--capture-ball"):
		_capture_ball_anim.call_deferred()
		return
	if args.has("--capture-ball-fx"):
		_capture_ball_fx.call_deferred()
		return
	if args.has("--camera-test"):
		_test_camera.call_deferred()
		return
	if args.has("--camera-audit"):
		_camera_audit.call_deferred()
		return
	if args.has("--capture-camera"):
		_capture_camera_ab.call_deferred()
		return
	if args.has("--capture-camera-profiles"):
		_capture_camera_profiles.call_deferred()
		return
	if args.has("--capture-options"):
		_capture_options.call_deferred()
		return
	if args.has("--filter-test"):
		_test_filters.call_deferred()
		return
	if args.has("--capture-filter"):
		_capture_filter_stills.call_deferred()
		return
	if args.has("--filter-demo"):
		_run_filter_demo.call_deferred()
		return
	if args.has("--filter-slider-demo"):
		_run_filter_slider_demo.call_deferred()
		return
	if args.has("--filter-reference-source"):
		_capture_filter_reference_source.call_deferred()
		return
	if args.has("--filter-reference"):
		_capture_filter_reference_outputs.call_deferred()
		return
	if args.has("--filter-sweep"):
		_capture_filter_sweep.call_deferred()
		return
	if args.has("--capture-filter-reticle"):
		_capture_filter_reticle.call_deferred()
		return
	if args.has("--filter-resolutions"):
		_capture_filter_resolutions.call_deferred()
		return
	if args.has("--filter-bench"):
		_run_filter_bench.call_deferred()
		return
	if args.has("--filter-bench-ref"):
		_run_filter_bench_reference.call_deferred()
		return
	if args.has("--filter-preview-test"):
		_test_filter_preview_animation.call_deferred()
		return
	if args.has("--filter-layout"):
		_debug_filter_layout.call_deferred()
		return
	if args.has("--filter-persist-write"):
		_filter_persist_write.call_deferred()
		return
	if args.has("--filter-persist-read"):
		_filter_persist_read.call_deferred()
		return
	if args.has("--capture-filter-ab"):
		_capture_filter_ab.call_deferred()
		return
	if args.has("--smear-all"):
		_test_smear_all.call_deferred()
		return
	if args.has("--hit-test"):
		_test_real_hit.call_deferred()
		return
	if args.has("--gameplay-test"):
		push_warning("--gameplay-test é legado; use scripts/tests/physical_gameplay_test.gd")
		print("GAMEPLAY_TEST_LEGACY use: godot --headless --path . --script res://scripts/tests/physical_gameplay_test.gd")
		get_tree().quit(2)
		return
	if args.has("--hitstop-test"):
		_test_hitstop.call_deferred()
		return
	if args.has("--parry-test"):
		_test_parry.call_deferred()
		return
	if args.has("--dodge-test"):
		_test_human_dodge.call_deferred()
		return


func _test_input() -> void:
	start_match()
	for p in players:
		if p != human:
			p.set_physics_process(false)
	await get_tree().create_timer(0.5).timeout
	var start_pos: Vector3 = human.global_position
	_send_key(KEY_W, true)
	await get_tree().create_timer(0.45).timeout
	_send_key(KEY_W, false)
	await get_tree().create_timer(0.1).timeout
	var moved: float = human.global_position.distance_to(start_pos)

	# arremesso
	var b = balls[0]
	b.capture(human)
	human.has_ball = true
	human.held_ball = b
	human._held_mesh.visible = true
	aim_point = inner_team[1][0].global_position
	_send_mouse_click()
	await get_tree().create_timer(0.35).timeout
	var thrown: bool = not human.has_ball

	# catch via input (RMB) + carga de especial
	human.has_ball = false
	human.held_ball = null
	human._held_mesh.visible = false
	human.catch_cd = 0.0
	human.special_points = 0
	var catch_ball_obj = balls[1]
	catch_ball_obj.team = 1
	var hp_before: float = human.hp
	_send_mouse_right_click()
	await get_tree().create_timer(0.1).timeout
	on_ball_hit(human, catch_ball_obj, human.global_position + Vector3(0, 1, 0))
	await get_tree().process_frame
	var caught: bool = human.hp == hp_before and human.has_ball and human.special_points == 1

	# especial
	var target = inner_team[1][1]
	var enemy_hp_before: float = target.hp
	human.special_points = 4
	var special_ball = balls[2]
	special_ball.capture(human)
	human.has_ball = true
	human.held_ball = special_ball
	human._held_mesh.visible = true
	_send_key(KEY_E, true)
	await get_tree().create_timer(0.1).timeout
	_send_key(KEY_E, false)
	await get_tree().create_timer(0.2).timeout
	var special_ok: bool = target.hp < enemy_hp_before and human.special_points == 0

	# troca de interno
	var old_human = human
	_send_key(KEY_TAB, true)
	await get_tree().create_timer(0.1).timeout
	_send_key(KEY_TAB, false)
	var switched: bool = human != old_human

	_send_key(KEY_ESCAPE, true)
	await get_tree().create_timer(0.1).timeout
	_send_key(KEY_ESCAPE, false)
	var paused := match_state == MatchState.PAUSED
	_send_key(KEY_ESCAPE, true)
	await get_tree().create_timer(0.1).timeout
	_send_key(KEY_ESCAPE, false)
	var resumed := match_state == MatchState.PLAYING
	var ok := moved > 0.5 and thrown and caught and special_ok and switched and paused and resumed
	print("INPUT_TEST ok=%s moved=%.2f thrown=%s caught=%s special=%s switched=%s paused=%s resumed=%s" % [
		ok, moved, thrown, caught, special_ok, switched, paused, resumed
	])
	await get_tree().create_timer(0.7).timeout
	get_tree().quit(0 if ok else 1)

func _test_ko() -> void:
	_autoplay = false
	start_match()
	for p in players:
		p.set_physics_process(false)
	await get_tree().create_timer(0.4).timeout
	var original = human
	original.take_damage(999.0)
	await get_tree().process_frame
	var switched: bool = human != original and human != null and human.alive
	var still_playing: bool = match_state == MatchState.PLAYING
	for enemy in inner_team[1]:
		if is_instance_valid(enemy) and enemy.alive:
			enemy.take_damage(999.0)
	await get_tree().create_timer(0.2).timeout
	var ended: bool = match_state == MatchState.RESULT
	var title := result_title.text if result_title else ""
	var ok := switched and still_playing and ended and title == "VITÓRIA!"
	print("KO_TEST ok=%s switched=%s playing_after_switch=%s ended=%s title=%s" % [ok, switched, still_playing, ended, title])
	await get_tree().create_timer(0.7).timeout
	get_tree().quit(0 if ok else 1)

func _capture_ball_anim() -> void:
	start_match()
	_autoplay = false
	camera.current = false
	var cam := Camera3D.new()
	cam.projection = Camera3D.PROJECTION_PERSPECTIVE
	cam.fov = 32.0
	add_child(cam)
	cam.current = true
	for p in players:
		if p != human:
			p.set_physics_process(false)
	var b = balls[0]
	for i in range(balls.size()):
		if balls[i] != b:
			balls[i].visible = false
			balls[i].set_physics_process(false)
			balls[i].collision_layer = 0
	human.global_position = Vector3(3.0, 0.03, 0.0)
	var target = inner_team[1][0]
	target.global_position = Vector3(-3.0, 0.03, 0.0)
	b.capture(human)
	human.has_ball = true
	human.held_ball = b
	human._held_mesh.visible = true
	human._held_pop = 1.0
	_lock_aim = true
	aim_point = target.global_position
	human.aim_target = target.global_position
	if hud_root:
		hud_root.visible = false
	if reticle:
		reticle.visible = false
	await get_tree().process_frame
	Engine.time_scale = 0.15
	human.request_throw()
	for i in range(14):
		await get_tree().create_timer(0.05).timeout
		if not human.has_ball and human.is_physics_processing():
			human.set_physics_process(false)
			human.set_human(false)
		var focus: Vector3 = human._held_mesh.global_position if human.has_ball and human._held_mesh else b.global_position
		cam.global_position = focus + Vector3(0, 0.75, 5.4)
		cam.look_at(focus, Vector3.UP)
		await _capture("ballseq_%02d" % i)
	Engine.time_scale = 1.0
	get_tree().quit()

# showcase das melhorias da bola na quadra real, com a câmera de gameplay
func _capture_ball_fx() -> void:
	_autoplay = false
	start_match()
	if human == null or not is_instance_valid(human):
		Engine.time_scale = 1.0
		get_tree().quit()
		return
	for p in players:
		if is_instance_valid(p) and p != human:
			p.set_physics_process(false)
	human.global_position = Vector3(4.0, 0.03, 0.0)
	human.velocity = Vector3.ZERO
	var target = inner_team[1][0]
	target.global_position = Vector3(-4.0, 0.03, 0.0)
	target.velocity = Vector3.ZERO
	target.catch_cd = 999.0
	target.catch_timer = 0.0
	target._ai_timer = 999.0
	target._ai_dir = Vector3.ZERO
	_snap_camera()
	if announce_label:
		announce_label.visible = false
		_announce_timer = 0.0
	await get_tree().process_frame
	var aim_screen: Vector2 = camera.unproject_position(target.global_position + Vector3(0.0, 0.05, 0.0))
	Input.warp_mouse(aim_screen)
	var b = balls[0]
	if b == null or not is_instance_valid(b):
		Engine.time_scale = 1.0
		get_tree().quit()
		return

	Engine.time_scale = 0.45
	await get_tree().create_timer(0.2).timeout

	# 1) voo: arco alto cruzando a câmera em terceira pessoa
	b.reset_to_spawn()
	b.launch(Vector3(4.0, 1.35, -1.5), Vector3(-13.0, 5.6, 5.0), human, 0, 20.0)
	await get_tree().create_timer(0.35).timeout
	await _capture("ballfx_flight")

	# 2) quique: mergulha e captura o contato com o piso
	if is_instance_valid(b) and b.is_flying():
		b.linear_velocity = Vector3(-2.5, -9.0, 1.5)
	var bounce_deadline := Time.get_ticks_msec() + 3000
	while Time.get_ticks_msec() < bounce_deadline:
		if not is_instance_valid(b):
			break
		if b.global_position.y <= 0.5 and b.linear_velocity.y > 0.0:
			break
		await get_tree().physics_frame
	await get_tree().create_timer(0.05).timeout
	await _capture("ballfx_bounce")

	# 3) arremesso real do humano e impacto no rival (fallback forçado se errar)
	b.reset_to_spawn()
	b.capture(human)
	human.has_ball = true
	human.held_ball = b
	human._held_mesh.visible = true
	human._held_pop = 1.0
	_lock_aim = true
	aim_point = target.global_position
	human.aim_target = target.global_position
	_snap_camera()
	human.request_throw()
	var release_deadline := Time.get_ticks_msec() + 1500
	while Time.get_ticks_msec() < release_deadline and human.has_ball:
		await get_tree().physics_frame
	_lock_aim = false
	if human.has_ball and is_instance_valid(b):
		# fallback: lança direto se o arremesso não completar
		var hand: Vector3 = human._held_mesh.global_position if human._held_mesh else human.global_position + Vector3(0.0, 1.2, 0.0)
		b.launch(hand, compute_launch_velocity(hand, target.global_position + Vector3(0.0, 1.0, 0.0), 22.0), human, 0, 20.0)
		human.has_ball = false
		human.held_ball = null
		if human._held_mesh:
			human._held_mesh.visible = false
	var hit_deadline := Time.get_ticks_msec() + 2500
	var hp_before: float = target.hp
	while Time.get_ticks_msec() < hit_deadline and is_instance_valid(b) and b.is_flying():
		await get_tree().physics_frame
	if is_instance_valid(b) and target.hp >= hp_before:
		on_ball_hit(target, b, target.global_position + Vector3(0.0, 1.0, 0.0))
	await get_tree().create_timer(0.06).timeout
	await _capture("ballfx_hit")

	# 4) catch do rival com o rebote
	await get_tree().create_timer(0.15).timeout
	if is_instance_valid(b) and is_instance_valid(target) and target.has_method("catch_ball"):
		target.catch_ball(b)
	await get_tree().create_timer(0.25).timeout
	await _capture("ballfx_catch")

	Engine.time_scale = 1.0
	await get_tree().create_timer(0.3).timeout
	get_tree().quit()

func _capture_options() -> void:
	if options_menu == null:
		get_tree().quit(1)
		return
	await options_menu.debug_capture()
	await get_tree().create_timer(0.25).timeout
	get_tree().quit()

func _capture_camera_profiles() -> void:
	_autoplay = false
	start_match()
	for p in players:
		if is_instance_valid(p) and p != human:
			p.set_physics_process(false)
	if human == null or not is_instance_valid(human):
		get_tree().quit(1)
		return
	if camera_engine != null:
		camera_engine.set_enabled(true)
	var target = inner_team[1][0] if inner_team[1].size() > 0 else null
	var profiles := ["ACTION", "TACTICAL", "CINEMATIC", "KINETIC", "TACTICAL+"]
	for profile_name in profiles:
		if camera_engine != null:
			camera_engine.set_profile(profile_name)
		human.global_position = Vector3(10.0, 0.03, 0.0)
		human.velocity = Vector3.ZERO
		if target != null and is_instance_valid(target):
			target.global_position = Vector3(-4.0, 0.03, 0.0)
			target.velocity = Vector3.ZERO
			target.catch_cd = 999.0
			target.catch_timer = 0.0
		if camera_engine != null:
			camera_engine.snap()
		await get_tree().create_timer(0.3).timeout
		await _camera_profile_moves()
		await get_tree().create_timer(0.4).timeout
	if camera_engine != null:
		camera_engine.set_enabled(false)
	_cam_shake = 0.0
	_snap_camera_baseline()
	_send_key(KEY_W, true)
	await get_tree().create_timer(1.0).timeout
	_send_key(KEY_W, false)
	await get_tree().create_timer(0.5).timeout
	get_tree().quit()


func _camera_profile_moves() -> void:
	# Corrida frontal + sprint.
	_send_key(KEY_W, true)
	await get_tree().create_timer(0.7).timeout
	human.debug_sprint = true
	await get_tree().create_timer(0.5).timeout
	human.debug_sprint = false
	_send_key(KEY_W, false)
	await get_tree().create_timer(0.15).timeout
	# Corrida lateral.
	_send_key(KEY_D, true)
	await get_tree().create_timer(0.7).timeout
	_send_key(KEY_D, false)
	await get_tree().create_timer(0.15).timeout
	# Recuo.
	_send_key(KEY_S, true)
	await get_tree().create_timer(0.6).timeout
	_send_key(KEY_S, false)
	await get_tree().create_timer(0.2).timeout
	# Mudan├ºas consecutivas de dire├º├úo.
	_send_key(KEY_W, true)
	await get_tree().create_timer(0.4).timeout
	_send_key(KEY_A, true)
	await get_tree().create_timer(0.32).timeout
	_send_key(KEY_A, false)
	_send_key(KEY_D, true)
	await get_tree().create_timer(0.32).timeout
	_send_key(KEY_D, false)
	await get_tree().create_timer(0.3).timeout
	_send_key(KEY_W, false)
	# Salto.
	_send_key(KEY_SPACE, true)
	await get_tree().create_timer(0.08).timeout
	_send_key(KEY_SPACE, false)
	await get_tree().create_timer(0.55).timeout
	# Ataque (arremesso) para leitura do enquadramento.
	var b = balls[0] if balls.size() > 0 else null
	if b != null and is_instance_valid(b) and human != null:
		b.reset_to_spawn()
		b.capture(human)
		human.has_ball = true
		human.held_ball = b
		if human._held_mesh:
			human._held_mesh.visible = true
		_lock_aim = true
		aim_point = Vector3(-4.0, 0.0, 0.0)
		human.aim_target = Vector3(-4.0, 1.0, 0.0)
		human.request_throw()
		await get_tree().create_timer(0.3).timeout
		_lock_aim = false
		human.has_ball = false
		human.held_ball = null
		if human._held_mesh:
			human._held_mesh.visible = false
	await get_tree().create_timer(0.5).timeout


func _capture_camera_ab() -> void:
	_autoplay = false
	start_match()
	for p in players:
		if is_instance_valid(p) and p != human:
			p.set_physics_process(false)
	if human == null or not is_instance_valid(human) or camera_engine == null:
		get_tree().quit(1)
		return
	var target = inner_team[1][0]
	human.global_position = Vector3(13.0, 0.03, 0.0)
	human.velocity = Vector3.ZERO
	camera_engine.set_enabled(true)
	camera_engine.set_profile("ACTION")
	_snap_camera()
	await get_tree().create_timer(0.5).timeout
	_print_camera_metrics("action_neutral")
	await _capture("camera_action_neutral")

	_send_key(KEY_W, true)
	await get_tree().create_timer(0.7).timeout
	_print_camera_metrics("action_run")
	await _capture("camera_action_run")
	human.debug_sprint = true
	await get_tree().create_timer(0.5).timeout
	_print_camera_metrics("action_sprint")
	await _capture("camera_action_sprint")
	human.debug_sprint = false
	_send_key(KEY_W, false)
	await get_tree().create_timer(0.2).timeout

	human.global_position = Vector3(6.0, 0.03, 0.0)
	_snap_camera()
	_send_key(KEY_D, true)
	await get_tree().create_timer(0.7).timeout
	_print_camera_metrics("action_lateral")
	await _capture("camera_action_lateral")
	_send_key(KEY_D, false)
	await get_tree().create_timer(0.15).timeout
	_send_key(KEY_S, true)
	await get_tree().create_timer(0.8).timeout
	_print_camera_metrics("action_back")
	await _capture("camera_action_back")
	_send_key(KEY_S, false)

	human.global_position = Vector3(6.0, 0.03, 0.0)
	_snap_camera()
	await get_tree().create_timer(0.2).timeout
	_send_key(KEY_SPACE, true)
	await get_tree().create_timer(0.08).timeout
	_send_key(KEY_SPACE, false)
	await get_tree().create_timer(0.25).timeout
	_print_camera_metrics("action_air")
	await _capture("camera_action_air")
	await get_tree().create_timer(0.6).timeout

	var b = balls[0]
	if b != null and is_instance_valid(b):
		b.reset_to_spawn()
		b.capture(human)
		human.has_ball = true
		human.held_ball = b
		if human._held_mesh:
			human._held_mesh.visible = true
		_lock_aim = true
		aim_point = target.global_position
		human.aim_target = target.global_position
		human.request_throw()
		await get_tree().create_timer(0.25).timeout
		_print_camera_metrics("action_throw")
		await _capture("camera_action_throw")
		_lock_aim = false
		await get_tree().create_timer(0.4).timeout

	camera_engine.set_enabled(false)
	_cam_shake = 0.0
	_snap_camera_baseline()
	human.global_position = Vector3(13.0, 0.03, 0.0)
	human.velocity = Vector3.ZERO
	await get_tree().create_timer(0.5).timeout
	_print_camera_metrics("baseline_neutral")
	await _capture("camera_baseline_neutral")
	_send_key(KEY_W, true)
	await get_tree().create_timer(0.7).timeout
	_print_camera_metrics("baseline_run")
	await _capture("camera_baseline_run")
	human.debug_sprint = true
	await get_tree().create_timer(0.5).timeout
	_print_camera_metrics("baseline_sprint")
	await _capture("camera_baseline_sprint")
	human.debug_sprint = false
	_send_key(KEY_W, false)
	await get_tree().create_timer(0.2).timeout
	human.global_position = Vector3(6.0, 0.03, 0.0)
	_snap_camera()
	_send_key(KEY_D, true)
	await get_tree().create_timer(0.7).timeout
	_print_camera_metrics("baseline_lateral")
	await _capture("camera_baseline_lateral")
	_send_key(KEY_D, false)

	camera_engine.set_enabled(true)
	camera_engine.set_profile("CINEMATIC")
	human.global_position = Vector3(13.0, 0.03, 0.0)
	_snap_camera()
	await get_tree().create_timer(0.4).timeout
	_send_key(KEY_W, true)
	human.debug_sprint = true
	await get_tree().create_timer(0.5).timeout
	_print_camera_metrics("cinematic_sprint")
	await _capture("camera_cinematic_sprint")
	human.debug_sprint = false
	_send_key(KEY_W, false)

	camera_engine.set_profile("TACTICAL")
	human.global_position = Vector3(13.0, 0.03, 0.0)
	_snap_camera()
	await get_tree().create_timer(0.4).timeout
	_send_key(KEY_W, true)
	await get_tree().create_timer(0.7).timeout
	_print_camera_metrics("tactical_run")
	await _capture("camera_tactical_run")
	_send_key(KEY_W, false)
	await get_tree().create_timer(0.3).timeout
	get_tree().quit()

func _court_hit(cam: Camera3D, screen: Vector2) -> Variant:
	if cam == null or not is_instance_valid(cam):
		return null
	var from := cam.project_ray_origin(screen)
	var dir := cam.project_ray_normal(screen)
	return Plane(Vector3.UP, 0.0).intersects_ray(from, dir)


## Métrica real de mira: usa o raio da câmera de mira (mecânica) e o raio da
## câmera visível no MESMO ponto de tela; compara com o alvo mecânico.
func _camera_aim_probe(target_court: Vector3) -> Dictionary:
	var vis_cam: Camera3D = camera
	var aim_cam: Camera3D = camera
	if camera_engine != null and camera_engine.is_enabled():
		var helper = camera_engine.get_aim_camera()
		if helper is Camera3D and is_instance_valid(helper):
			aim_cam = helper
	if vis_cam == null or aim_cam == null:
		return {"valid": false}
	var size := get_viewport().get_visible_rect().size
	var cursor := aim_cam.unproject_position(target_court)
	if aim_cam.is_position_behind(target_court):
		cursor = size * 0.5
	var aim_hit_v = _court_hit(aim_cam, cursor)
	var vis_hit_v = _court_hit(vis_cam, cursor)
	var result := {
		"valid": aim_hit_v != null and vis_hit_v != null,
		"cursor": cursor,
		"screen": Vector2(cursor.x / maxf(size.x, 1.0), cursor.y / maxf(size.y, 1.0)),
	}
	if aim_hit_v == null or vis_hit_v == null:
		return result
	var aim_hit: Vector3 = aim_hit_v
	var vis_hit: Vector3 = vis_hit_v
	var target := Vector3(target_court.x, 0.0, target_court.z)
	var mechanical_err := Vector2(aim_hit.x - target.x, aim_hit.z - target.z).length()
	var visual_err := Vector2(vis_hit.x - target.x, vis_hit.z - target.z).length()
	var reticle_world := Vector3(aim_hit.x, 0.045, aim_hit.z)
	var reticle_screen := vis_cam.unproject_position(reticle_world)
	var pixel_err := reticle_screen.distance_to(cursor)
	result["aim_hit"] = aim_hit
	result["vis_hit"] = vis_hit
	result["mechanical_err_m"] = mechanical_err
	result["visual_err_m"] = visual_err
	result["pixel_err"] = pixel_err
	result["reticle_screen"] = reticle_screen
	return result


func _camera_audit() -> void:
	_autoplay = false
	start_match()
	var requested_fps := _audit_requested_fps()
	if requested_fps > 0:
		DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_DISABLED)
		Engine.max_fps = requested_fps
	for p in players:
		if is_instance_valid(p) and p != human:
			p.set_physics_process(false)
			p.collision_layer = 0
			p.collision_mask = 0
	if human == null or not is_instance_valid(human):
		get_tree().quit(1)
		return
	var target = inner_team[1][0] if inner_team[1].size() > 0 else null
	if target == null:
		get_tree().quit(1)
		return
	var profiles := ["ACTION", "TACTICAL", "CINEMATIC", "KINETIC", "TACTICAL+"]
	for profile_name in profiles:
		if camera_engine != null:
			camera_engine.set_enabled(true)
			camera_engine.set_profile(profile_name)
		await _audit_camera_profile(profile_name, target)
	if camera_engine != null:
		camera_engine.set_enabled(false)
	_cam_shake = 0.0
	_baseline_noise_time = 0.0
	_snap_camera_baseline()
	await _audit_camera_profile("BASELINE", target)
	get_tree().quit()


func _audit_camera_profile(profile_name: String, target: Node) -> void:
	_lock_aim = true
	_capture_focus = null
	_last_aim = Vector3.ZERO
	_camera_event_last.clear()
	human.global_position = Vector3(4.0, 0.03, 0.0)
	human.velocity = Vector3.ZERO
	if target is Node3D and is_instance_valid(target):
		target.global_position = Vector3(-6.0, 0.03, 0.0)
		target.velocity = Vector3.ZERO
		target.catch_cd = 999.0
		target.catch_timer = 0.0
		target.set_physics_process(false)
	var target_court := Vector3(-6.0, 0.0, 0.0)
	aim_point = target_court
	human.aim_target = target_court + Vector3(0.0, 1.0, 0.0)
	if reticle:
		reticle.visible = true
		reticle.global_position = Vector3(target_court.x, 0.045, target_court.z)
	if camera_engine != null and camera_engine.is_enabled():
		camera_engine.snap()
	else:
		_snap_camera_baseline()
	await get_tree().create_timer(0.3).timeout
	var neutral := _camera_aim_probe(target_court)

	# Impulso de shake medido a partir do estado neutro.
	if camera_engine != null and camera_engine.is_enabled():
		camera_engine.add_impulse("shake", 1.0)
	else:
		add_camera_shake(0.35)
	var peak_visual := 0.0
	var peak_pixel := 0.0
	for _i in range(8):
		await get_tree().create_timer(0.02).timeout
		var sample := _camera_aim_probe(target_court)
		peak_visual = maxf(peak_visual, float(sample.get("visual_err_m", 0.0)))
		peak_pixel = maxf(peak_pixel, float(sample.get("pixel_err", 0.0)))
	await get_tree().create_timer(0.15).timeout

	_send_key(KEY_W, true)
	for _i in range(36):
		await get_tree().physics_frame
	var run := _camera_aim_probe(target_court)
	var run_m: Dictionary = {}
	if camera_engine != null:
		run_m = camera_engine.get_metrics()
	_send_key(KEY_W, false)
	await get_tree().create_timer(0.15).timeout

	# Sprint limpo em linha lateral (n├úo cruza a linha central).
	human.global_position = Vector3(4.0, 0.03, 0.0)
	human.velocity = Vector3.ZERO
	await get_tree().create_timer(0.1).timeout
	human.debug_sprint = true
	_send_key(KEY_D, true)
	for _i in range(48):
		await get_tree().physics_frame
	var sprint_m: Dictionary = {}
	if camera_engine != null:
		sprint_m = camera_engine.get_metrics()
	_send_key(KEY_D, false)
	human.debug_sprint = false
	await get_tree().create_timer(0.2).timeout
	if target is Node3D and is_instance_valid(target):
		target.global_position = Vector3(-6.0, 0.03, 0.0)
	human.global_position = Vector3(4.0, 0.03, 0.0)
	human.velocity = Vector3.ZERO
	await get_tree().create_timer(0.15).timeout

	# Deslocamento f├¡sico produzido pelo MESMO input (temporizado por rel├│gio).
	human.global_position = Vector3(4.0, 0.03, 0.0)
	human.velocity = Vector3.ZERO
	await get_tree().create_timer(0.1).timeout
	var start_pos: Vector3 = human.global_position
	_send_key(KEY_W, true)
	for _i in range(30):
		await get_tree().physics_frame
	_send_key(KEY_W, false)
	await get_tree().physics_frame
	var displacement := Vector2(
		human.global_position.x - start_pos.x,
		human.global_position.z - start_pos.z
	).length()
	_send_key(KEY_W, false)
	await get_tree().create_timer(0.1).timeout

	# Seguran├ºa: canto com parede atr├ís da c├ómera (volume do near plane).
	human.set_physics_process(false)
	var audit_wall := _audit_spawn_wall(Vector3(20.5, 3.0, 9.2), Vector3(2.0, 6.0, 2.0))
	human.global_position = Vector3(17.8, 0.03, 8.7)
	human.velocity = Vector3.ZERO
	await get_tree().create_timer(0.15).timeout
	if camera_engine != null and camera_engine.is_enabled():
		camera_engine.snap()
	else:
		_snap_camera_baseline()
	await get_tree().create_timer(0.25).timeout
	var wall_m: Dictionary = {}
	if camera_engine != null:
		wall_m = camera_engine.get_metrics()
	var wall_cam: Vector3 = camera.global_position if camera != null else Vector3.ZERO
	var wall_human: Vector3 = human.global_position
	if audit_wall != null and is_instance_valid(audit_wall):
		audit_wall.queue_free()
	human.set_physics_process(true)
	human.global_position = Vector3(4.0, 0.03, 0.0)
	human.velocity = Vector3.ZERO
	await get_tree().create_timer(0.1).timeout

	# Dire├º├úo resultante do lan├ºamento em rela├º├úo ├á mira mec├ónica.
	var throw_deg := -1.0
	var b = balls[0] if balls.size() > 0 else null
	if b != null and is_instance_valid(b):
		b.reset_to_spawn()
		b.capture(human)
		human.has_ball = true
		human.held_ball = b
		if human._held_mesh:
			human._held_mesh.visible = true
		human.request_throw()
		await get_tree().create_timer(0.25).timeout
		if is_instance_valid(b) and b.linear_velocity.length() > 1.0:
			var v := Vector3(b.linear_velocity.x, 0.0, b.linear_velocity.z)
			var want := Vector3(aim_point.x - b.global_position.x, 0.0, aim_point.z - b.global_position.z)
			if v.length() > 0.1 and want.length() > 0.1:
				throw_deg = rad_to_deg(acos(clampf(v.normalized().dot(want.normalized()), -1.0, 1.0)))
		human.has_ball = false
		human.held_ball = null
		if human._held_mesh:
			human._held_mesh.visible = false

	# Amea├ºa real: bola inimiga voando na dire├º├úo do foco.
	var threat_m: Dictionary = {}
	var tb = balls[0] if balls.size() > 0 else null
	if tb != null and is_instance_valid(tb) and target is Node3D and is_instance_valid(target):
		tb.reset_to_spawn()
		tb.launch(Vector3(4.0, 1.0, -8.0), Vector3(0.0, 0.0, 9.0), target, 1, 20.0)
		await get_tree().create_timer(0.1).timeout
		if camera_engine != null:
			threat_m = camera_engine.get_metrics()
		tb.consume()
		await get_tree().create_timer(0.05).timeout

	var m: Dictionary = {}
	if camera_engine != null:
		m = camera_engine.get_metrics()
	var vp := get_viewport().get_visible_rect().size
	var row := {
		"profile": profile_name,
		"fps": Engine.get_frames_per_second(),
		"requested_fps": _audit_requested_fps(),
		"physics_tps": Engine.physics_ticks_per_second,
		"viewport": [vp.x, vp.y],
		"aspect": snappedf(vp.x / maxf(vp.y, 1.0), 0.001),
		"mechanical_err_m": snappedf(float(neutral.get("mechanical_err_m", -1.0)), 0.001),
		"visual_err_m": snappedf(float(neutral.get("visual_err_m", -1.0)), 0.001),
		"pixel_err": snappedf(float(neutral.get("pixel_err", -1.0)), 0.1),
		"run_visual_err_m": snappedf(float(run.get("visual_err_m", -1.0)), 0.001),
		"run_pixel_err": snappedf(float(run.get("pixel_err", -1.0)), 0.1),
		"run_speed": snappedf(float(run_m.get("speed", 0.0)), 0.01),
		"sprint_fov": snappedf(float(sprint_m.get("fov", 0.0)), 0.01),
		"sprint_speed": snappedf(float(sprint_m.get("speed", 0.0)), 0.01),
		"peak_visual_m": snappedf(peak_visual, 0.001),
		"peak_pixel": snappedf(peak_pixel, 0.1),
		"displacement_m": snappedf(displacement, 0.001),
		"throw_deg": snappedf(throw_deg, 0.01),
		"speed": snappedf(float(m.get("speed", 0.0)), 0.01),
		"fov": snappedf(float(m.get("fov", 0.0)), 0.01),
		"collision": bool(m.get("collision", false)),
		"final_correction": snappedf(float(m.get("final_correction", 0.0)), 0.001),
		"threats": int(m.get("threat_count", 0)),
		"threat_count": int(threat_m.get("threat_count", 0)),
		"threat_kind": str(threat_m.get("threat_kind", "")),
		"threat_risk": snappedf(float(threat_m.get("threat_risk", 0.0)), 0.001),
		"threat_ttc": snappedf(float(threat_m.get("threat_ttc", 999.0)), 0.01),
		"wall_collision": bool(wall_m.get("collision", false)),
		"wall_final_blocked": bool(wall_m.get("final_blocked", false)),
		"wall_final_correction": snappedf(float(wall_m.get("final_correction", 0.0)), 0.001),
		"wall_cam": [snappedf(wall_cam.x, 0.01), snappedf(wall_cam.y, 0.01), snappedf(wall_cam.z, 0.01)],
		"wall_human": [snappedf(wall_human.x, 0.01), snappedf(wall_human.y, 0.01), snappedf(wall_human.z, 0.01)],
	}
	print("CAMERA_AUDIT " + JSON.stringify(row))
	_lock_aim = false


func _audit_spawn_wall(pos: Vector3, size: Vector3) -> StaticBody3D:
	var body := StaticBody3D.new()
	body.name = "CameraAuditWall"
	body.collision_layer = 1
	body.collision_mask = 0
	var cs := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = size
	cs.shape = box
	body.add_child(cs)
	add_child(body)
	body.global_position = pos
	return body


func _audit_requested_fps() -> int:
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--audit-fps="):
			return int(arg.trim_prefix("--audit-fps="))
	return Engine.physics_ticks_per_second


func _test_camera() -> void:
	_autoplay = false
	start_match()
	for p in players:
		if is_instance_valid(p) and p != human:
			p.set_physics_process(false)
	if human == null or not is_instance_valid(human):
		get_tree().quit(1)
		return
	var target = inner_team[1][0] if inner_team[1].size() > 0 else null
	if target != null and is_instance_valid(target):
		target.global_position = Vector3(-6.0, 0.03, 0.0)
		target.velocity = Vector3.ZERO
		if target.has_method("set_physics_process"):
			target.set_physics_process(false)
	human.global_position = Vector3(4.0, 0.03, 0.0)
	human.velocity = Vector3.ZERO
	_lock_aim = true
	var target_court := Vector3(-6.0, 0.0, 0.0)
	aim_point = target_court
	human.aim_target = target_court + Vector3(0.0, 1.0, 0.0)
	if reticle:
		reticle.visible = true
		reticle.global_position = Vector3(target_court.x, 0.045, target_court.z)
	if camera_engine != null:
		camera_engine.set_enabled(true)
		camera_engine.set_profile("ACTION")
	_snap_camera()
	await get_tree().create_timer(0.35).timeout
	if not _camera_lab_visible:
		_toggle_camera_lab()
	_print_camera_metrics("neutral")
	await _capture("camera_test_neutral")

	# Métrica REAL: raio de mira x alvo mecânico x retículo visível (não a câmera auxiliar).
	var before := _camera_aim_probe(target_court)
	var aim0: Transform3D = camera_engine.get_aim_transform()
	camera_engine.add_impulse("shake", 1.0)
	var peak_visual := float(before.get("visual_err_m", 0.0))
	var peak_pixel := float(before.get("pixel_err", 0.0))
	var after := before
	for _i in range(5):
		await get_tree().create_timer(0.025).timeout
		after = _camera_aim_probe(target_court)
		peak_visual = maxf(peak_visual, float(after.get("visual_err_m", 0.0)))
		peak_pixel = maxf(peak_pixel, float(after.get("pixel_err", 0.0)))
	var aim1: Transform3D = camera_engine.get_aim_transform()
	print("CAMERA_STABILITY mechanical_err=%.3f->%.3f visual_err=%.3f->%.3f peak_visual=%.3f pixel_err=%.1f->%.1f peak_pixel=%.1f aim_delta=%.6f cursor=%s" % [
		float(before.get("mechanical_err_m", -1.0)),
		float(after.get("mechanical_err_m", -1.0)),
		float(before.get("visual_err_m", -1.0)),
		float(after.get("visual_err_m", -1.0)),
		peak_visual,
		float(before.get("pixel_err", -1.0)),
		float(after.get("pixel_err", -1.0)),
		peak_pixel,
		aim0.origin.distance_to(aim1.origin),
		str(after.get("cursor", Vector2.ZERO)),
	])
	camera_engine.snap()
	await get_tree().create_timer(0.2).timeout

	_send_key(KEY_W, true)
	await get_tree().create_timer(0.8).timeout
	_print_camera_metrics("run")
	await _capture("camera_test_run")
	_send_key(KEY_W, false)
	await get_tree().create_timer(0.4).timeout

	human.global_position = Vector3(17.0, 0.03, 8.0)
	camera_engine.snap()
	await get_tree().create_timer(0.5).timeout
	_print_camera_metrics("wall")
	await _capture("camera_test_wall")
	human.global_position = Vector3(8.0, 0.03, 0.0)
	camera_engine.snap()
	await get_tree().create_timer(0.3).timeout

	if camera_engine != null:
		camera_engine.set_enabled(false)
	_cam_shake = 0.0
	_snap_camera_baseline()
	await get_tree().create_timer(0.4).timeout
	_print_camera_metrics("baseline")
	await _capture("camera_test_baseline")
	await get_tree().create_timer(0.2).timeout
	get_tree().quit()

func _print_camera_metrics(tag: String) -> void:
	var m: Dictionary = {}
	if camera_engine != null:
		m = camera_engine.get_metrics()
	var cam_pos := camera.global_position if camera != null else Vector3.ZERO
	var focus_pos: Vector3 = m.get("focus_pos", Vector3.ZERO)
	print("CAMERA_DIAG %s enabled=%s profile=%s fov=%.2f cam=%s focus=%s screen=%s on=%s collision=%s final=%s push=%.3f speed=%.2f yaw=%.2f roll=%.2f" % [
		tag,
		str(m.get("enabled", false)),
		str(m.get("profile", "?")),
		float(m.get("fov", 0.0)),
		str(cam_pos),
		str(focus_pos),
		str(m.get("focus_screen", Vector2.ZERO)),
		str(m.get("focus_on_screen", false)),
		str(m.get("collision", false)),
		str(m.get("final_blocked", false)),
		float(m.get("final_correction", 0.0)),
		float(m.get("speed", 0.0)),
		float(m.get("yaw_deg", 0.0)),
		float(m.get("roll_deg", 0.0)),
	])

func _test_smear_all() -> void:
	_autoplay = true
	start_match()
	for p in players:
		if is_instance_valid(p):
			p.set_physics_process(false)
	await get_tree().create_timer(0.35).timeout
	trigger_smear_all()
	if announce_label:
		announce_label.visible = false
	await _capture("smear_all_00")
	Engine.time_scale = 0.35
	for i in range(1, 4):
		await get_tree().create_timer(0.06).timeout
		await _capture("smear_all_%02d" % i)
	Engine.time_scale = 1.0
	await get_tree().create_timer(0.4).timeout
	get_tree().quit()

func _send_key(code: int, pressed: bool) -> void:
	var ev := InputEventKey.new()
	ev.keycode = code
	ev.physical_keycode = code
	ev.pressed = pressed
	Input.parse_input_event(ev)

func _send_mouse_click() -> void:
	var ev := InputEventMouseButton.new()
	ev.button_index = MOUSE_BUTTON_LEFT
	ev.pressed = true
	ev.position = get_viewport().get_visible_rect().size * 0.5
	Input.parse_input_event(ev)
	var ev2 := InputEventMouseButton.new()
	ev2.button_index = MOUSE_BUTTON_LEFT
	ev2.pressed = false
	ev2.position = ev.position
	Input.parse_input_event(ev2)

func _send_mouse_right_click() -> void:
	var ev := InputEventMouseButton.new()
	ev.button_index = MOUSE_BUTTON_RIGHT
	ev.pressed = true
	ev.position = get_viewport().get_visible_rect().size * 0.5
	Input.parse_input_event(ev)
	var ev2 := InputEventMouseButton.new()
	ev2.button_index = MOUSE_BUTTON_RIGHT
	ev2.pressed = false
	ev2.position = ev.position
	Input.parse_input_event(ev2)

func _test_hitstop() -> void:
	_autoplay = false
	start_match()
	var b = balls[0]
	b.freeze = false
	b.global_position = Vector3(2.0, 1.0, 0.0)
	b.linear_velocity = Vector3(5.0, 2.0, 0.0)
	var p = inner_team[1][0]
	p.global_position = Vector3(-4.0, 0.03, 0.0)
	p.velocity = Vector3(3.0, 0.0, 0.0)
	var bpos: Vector3 = b.global_position
	var ppos: Vector3 = p.global_position
	var start_frame := Engine.get_physics_frames()
	_start_hitstop(12)
	await get_tree().physics_frame
	await get_tree().physics_frame
	var frozen: bool = b.global_position.distance_to(bpos) < 0.001 and p.global_position.distance_to(ppos) < 0.001
	while _hitstop_ticks > 0:
		await get_tree().physics_frame
	var elapsed := Engine.get_physics_frames() - start_frame - 1
	print("HITSTOP_TEST ticks=%d frozen=%s" % [elapsed, frozen])
	await get_tree().create_timer(0.1).timeout
	get_tree().quit(0 if elapsed == 12 and frozen else 1)

func _test_human_dodge() -> void:
	_autoplay = false
	start_match()
	var uargs := OS.get_cmdline_user_args()
	if uargs.has("--dodge-style=echo"):
		_set_dodge_vfx_style(1)
	else:
		_set_dodge_vfx_style(0)
	for p in players:
		if is_instance_valid(p) and p != human:
			p.set_physics_process(false)
	if human == null or not is_instance_valid(human):
		get_tree().quit(1)
		return
	var target = inner_team[1][0] if inner_team[1].size() > 0 else null
	if target != null and is_instance_valid(target):
		target.global_position = Vector3(2.0, 0.03, -4.0)
		target.velocity = Vector3.ZERO
		target.catch_cd = 999.0
		target.catch_timer = 0.0
		if target.has_method("set_physics_process"):
			target.set_physics_process(false)
	for b in balls:
		if is_instance_valid(b):
			b.reset_to_spawn()
			b.freeze = true
			b.set_physics_process(false)
			b.collision_layer = 0
			b.collision_mask = 0
	human.global_position = Vector3(8.0, 0.03, 0.0)
	human.velocity = Vector3.ZERO
	var b = balls[0] if balls.size() > 0 else null
	var attacker = target if target != null else (inner_team[1][1] if inner_team[1].size() > 1 else null)
	if b != null and is_instance_valid(b) and attacker != null and is_instance_valid(attacker):
		b.reset_to_spawn()
		b.freeze = false
		b.set_physics_process(true)
		b.collision_layer = 4
		b.collision_mask = 5
		var origin: Vector3 = human.global_position + Vector3(-7.0, 1.2, 0.0)
		var aim: Vector3 = human.global_position + Vector3(0.0, 1.0, 0.0)
		b.launch(origin, (aim - origin).normalized() * 20.0, attacker, 1, 20.0)
	await get_tree().create_timer(0.12).timeout
	human.request_dodge(get_camera_movement_basis().x)
	await get_tree().create_timer(0.06).timeout
	print("DODGE_TEST active=%s pos=%s hp=%.0f" % [
		str(human.dodge.human_active if human.get("dodge") != null else false), str(human.global_position), human.hp
	])
	await get_tree().create_timer(0.15).timeout
	await _capture("human_dodge_mid")
	await get_tree().create_timer(0.25).timeout
	await _capture("human_dodge_end")
	var mate = inner_team[0][1] if inner_team[0].size() > 1 else null
	if mate != null and is_instance_valid(mate):
		mate.global_position = Vector3(5.0, 0.03, -3.0)
		mate.velocity = Vector3.ZERO
		mate.set_physics_process(true)
		if mate.get("dodge") != null:
			mate.dodge.begin_block(Vector3(-1.0, 0.0, 0.0))
		await get_tree().create_timer(0.15).timeout
		await _capture("ai_dodge")
		await get_tree().create_timer(0.35).timeout
		mate.set_physics_process(false)
	if target != null and is_instance_valid(target) and bool(target.get("alive")):
		target.set_physics_process(true)
		if target.has_method("force_mummy_dash"):
			target.force_mummy_dash()
		await get_tree().create_timer(0.2).timeout
		await _capture("mummy_dash")
		await get_tree().create_timer(0.5).timeout
		target.set_physics_process(false)
	var moved_ok: bool = human.global_position.distance_to(Vector3(8.0, 0.03, 0.0)) > 1.2
	var survived_ok: bool = human.hp >= 100.0
	var dodge_ok: bool = moved_ok and survived_ok
	print("DODGE_TEST_END ok=%s hp=%.0f moved=%.2f human_pos=%s mummy_pos=%s" % [
		str(dodge_ok),
		human.hp,
		human.global_position.distance_to(Vector3(8.0, 0.03, 0.0)),
		str(human.global_position),
		str(target.global_position) if target != null and is_instance_valid(target) else "",
	])
	await get_tree().create_timer(0.2).timeout
	get_tree().quit(0 if dodge_ok else 1)


func _test_parry() -> void:
	_autoplay = false
	start_match()
	for p in players:
		p.set_physics_process(false)
	var p_human = inner_team[0][0]
	var attacker = inner_team[1][0]
	p_human.global_position = Vector3(4.0, 0.03, 0.0)
	attacker.global_position = Vector3(8.0, 0.03, 0.0)
	p_human.special_points = 2
	p_human.parry_cd = 0.0
	p_human.aim_target = Vector3(-6.0, 0.0, 0.0)
	var b = balls[0]
	b.launch(Vector3(1.5, 1.0, 0.0), Vector3(18.0, 0.5, 0.0), attacker, 1, 20.0)
	var hp_before: float = p_human.hp
	var opened: bool = p_human.request_parry()
	on_ball_hit(p_human, b, p_human.global_position + Vector3(0, 1.0, 0))
	var hitstop := _hitstop_ticks
	var ok: bool = opened and p_human.hp == hp_before and p_human.special_points == 1 and b.team == 0 and b.linear_velocity.x < -10.0 and hitstop == 12
	print("PARRY_TEST opened=%s hp=%.1f mp=%d team=%d vx=%.1f hitstop=%d ok=%s" % [
		opened, p_human.hp, p_human.special_points, b.team, b.linear_velocity.x, hitstop, ok
	])
	await get_tree().create_timer(0.3).timeout
	get_tree().quit(0 if ok else 1)

func _test_real_hit() -> void:
	_autoplay = false
	start_match()
	for p in players:
		p.set_physics_process(false)
	var shooter = inner_team[0][0]
	var victim = inner_team[1][0]
	shooter.global_position = Vector3(4.0, 0.03, 0.0)
	victim.global_position = Vector3(-4.0, 0.03, 0.0)
	victim.set_physics_process(true)
	# Determina o teste: sem catch da IA e sem movimento de IA, só o knockback.
	victim.catch_cd = 999.0
	victim.catch_timer = 0.0
	victim._ai_timer = 999.0
	victim._ai_dir = Vector3.ZERO
	var hp_before: float = victim.hp
	var pos_before: Vector3 = victim.global_position
	var b = balls[0]
	var origin: Vector3 = shooter.global_position + Vector3(-0.7, 1.1, 0.0)
	var vel := compute_launch_velocity(origin, victim.global_position + Vector3(0.0, 1.0, 0.0), 22.0)
	b.launch(origin, vel, shooter, shooter.team, 20.0)
	await get_tree().create_timer(0.8).timeout
	var damaged: bool = victim.hp < hp_before
	var bounced: bool = b.linear_velocity.length() > 0.5 or not b.is_flying()
	var knocked: bool = victim.global_position.distance_to(pos_before) > 0.05
	var ok := damaged and knocked and bounced
	print("HIT_TEST damaged=%s hp_after=%.1f knocked=%s bounced=%s" % [damaged, victim.hp, knocked, bounced])
	await get_tree().create_timer(0.2).timeout
	get_tree().quit(0 if ok else 1)

## Suíte de regressão rígida (--gameplay-test): valida Ricochete Múltiplo, Parry, Voleio e Invasão Aérea.
func _test_gameplay_suite() -> void:
	_autoplay = false
	start_match()
	for p in players:
		p.set_physics_process(false)
	for b in balls:
		b.consume()

	# 1) RICOCHETE OFENSIVO MÚLTIPLO
	var shooter = inner_team[0][0]
	var v1 = inner_team[1][0]
	var v2 = inner_team[1][1]
	shooter.global_position = Vector3(4.0, 0.03, 0.0)
	v1.global_position = Vector3(-4.0, 0.03, 0.0)
	v2.global_position = Vector3(-6.2, 0.03, 0.8)
	v1.set_physics_process(true)
	v2.set_physics_process(true)
	var v1_pos0: Vector3 = v1.global_position
	var b0 = balls[0]
	var orig0: Vector3 = shooter.global_position + Vector3(-0.7, 1.1, 0.0)
	b0.launch(orig0, compute_launch_velocity(orig0, v1.global_position + Vector3(0, 1.0, 0), 22.0), shooter, shooter.team, 20.0)
	await get_tree().create_timer(1.1).timeout
	var t_ricochet: bool = v1.hp < 100.0 and v1.global_position.distance_to(v1_pos0) > 0.08 and b0.ricochet_count >= 1 and v2.hp < 100.0
	b0.consume()

	# 2) TAPA / PARRY (custa 1 MP, anula dano, inverte time e direção)
	var p_human = inner_team[0][0]
	p_human.global_position = Vector3(4.0, 0.03, 0.0)
	p_human.hp = 100.0
	p_human.has_ball = false
	p_human.special_points = 2
	p_human.parry_cd = 0.0
	p_human.aim_target = Vector3(-6.0, 0.0, 0.0)
	var b1 = balls[1]
	b1.launch(Vector3(1.5, 1.0, 0.0), Vector3(18.0, 0.5, 0.0), v1, 1, 20.0)
	var parry_opened: bool = p_human.request_parry()
	on_ball_hit(p_human, b1, p_human.global_position + Vector3(0, 1.0, 0))
	var t_parry: bool = parry_opened and p_human.hp == 100.0 and p_human.special_points == 1 and b1.team == 0 and b1.linear_velocity.x < -10.0 and b1.attack_profile == b1.AttackProfile.PARRY
	b1.consume()

	# 3) VOLEIO RÁPIDO (intercepta passe aliado no ar sem windup)
	var ally = inner_team[0][1]
	ally.global_position = Vector3(8.0, 0.03, 0.0)
	p_human.has_ball = false
	p_human.throw_cd = 0.0
	p_human._throw_phase = 0
	p_human.aim_target = Vector3(-8.0, 0.0, 0.0)
	var b2 = balls[2]
	b2.launch(p_human.global_position + Vector3(0.9, 1.1, 0.0), Vector3(-6.0, 1.2, 0.0), ally, 0, 0.0, true, p_human)
	p_human.request_throw()
	var t_volley: bool = b2.is_flying() and not b2.is_pass and b2.attack_profile == b2.AttackProfile.VOLLEY and b2.linear_velocity.length() > 22.0 and p_human._throw_phase == 2
	b2.consume()

	# 4) INVASÃO AÉREA (atravessa linha central no pulo, retorna ao próprio campo no chão)
	p_human.global_position = Vector3(1.0, 0.03, 0.0)
	p_human.velocity = Vector3(-9.0, p_human.JUMP_VELOCITY, 0.0)
	p_human.set_physics_process(true)
	var crossed_midair := false
	for _i in range(24):
		await get_tree().physics_frame
		if not p_human.is_on_floor() and p_human.global_position.x < 0.0:
			crossed_midair = true
	await get_tree().create_timer(0.55).timeout
	var clamped_on_land: bool = p_human.is_on_floor() and p_human.global_position.x >= 0.69
	var t_air_invasion: bool = crossed_midair and clamped_on_land

	var all_ok := t_ricochet and t_parry and t_volley and t_air_invasion
	print("GAMEPLAY_TEST all_ok=%s ricochet=%s parry=%s volley=%s air_invasion=%s (crossed=%s landed_x=%.2f)" % [
		all_ok, t_ricochet, t_parry, t_volley, t_air_invasion, crossed_midair, p_human.global_position.x
	])
	await get_tree().create_timer(0.2).timeout
	get_tree().quit(0 if all_ok else 1)


