extends Node3D
const _UserPaths = preload("res://scripts/core/user_paths.gd")

const SupportTerritory = preload("res://scripts/support_territory.gd")
const PlayerScript = preload("res://scripts/player.gd")
const BallFXC = preload("res://scripts/fx/ball_fx_config.gd")
const TeamBlackboardScript = preload("res://scripts/team_blackboard.gd")
const MatchSettingsScript = preload("res://scripts/match/match_settings.gd")
const MatchStatsScript = preload("res://scripts/match/match_stats.gd")
const GameAudioScript = preload("res://scripts/audio/game_audio.gd")
const SfxBankScript = preload("res://scripts/audio/sfx_bank.gd")
const InputActionsScript = preload("res://scripts/input/input_actions.gd")
const WorldBuilderScript = preload("res://scripts/arena/world_builder.gd")
const ReplayRecorderScript = preload("res://scripts/match/replay_recorder.gd")
const VfxBudgetScript = preload("res://scripts/fx/vfx_budget.gd")
const ArenaThemesScript = preload("res://scripts/arena/arena_themes.gd")
const BallPresetsScript = preload("res://scripts/match/ball_presets.gd")
const AB_BASELINE_PATH := "res://tests/player_baseline_ab.gd"
const BallScript = preload("res://scripts/ball.gd")
const CameraEngine = preload("res://scripts/camera/camera_engine.gd")
const CameraNoise = preload("res://scripts/camera/camera_noise.gd")
const OptionsMenuScript = preload("res://scripts/options_menu.gd")
const FilterControllerScript = preload("res://scripts/filters/filter_controller.gd")
const FilterCatalog = preload("res://scripts/filters/filter_catalog.gd")
const HudEventsScript = preload("res://hud/core/hud_event_bus.gd")
const HudControllerScript = preload("res://hud/core/hud_controller.gd")
const HudLabScene: PackedScene = preload("res://hud/lab/hud_lab.tscn")
const AnimLabScript = preload("res://scripts/lab/anim_lab.gd")
const ATMO_SCENE: PackedScene = preload("res://vfx/game_vfx/court_atmosphere.tscn")
const GUARDIAN_SCENE: PackedScene = preload("res://assets/models/therion_arena_guardian.glb")
const RockArena = preload("res://scripts/arena/rock_arena.gd")
const CourtVisual = preload("res://scripts/arena/court_visual.gd")
const DASH_SCENE: PackedScene = preload("res://vfx/game_vfx/dash_trail.tscn")
const DASH_GROUND_SKIRT := preload("res://vfx/game_vfx/dash_ground_skirt.gd")
const GameWarmup := preload("res://scripts/fx/game_warmup.gd")
const IMPACT_PUFF_SCENE: PackedScene = preload("res://vfx/game_vfx/impact_puff.tscn")
const HIT_BURST_SCENE: PackedScene = preload("res://vfx/hit_fx/hit_burst.tscn")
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
## Roster jogavel desta build. Fichas de Badboon/Ronin ainda sao provisorias
## (Equilibrado) porque o criador nao definiu as fichas deles.
const PLAYER_CHARACTERS := {
	"block": {"name": "Bloco", "model": "block", "profile": "balanced"},
	"mummy": {"name": "Mummy", "model": "mummy", "profile": "duelist"},
	"badboon": {"name": "Badboon", "model": "badboon", "profile": "balanced"},
	"ronin": {"name": "Ronin", "model": "ronin", "profile": "balanced"},
}

enum MatchState { MENU, PLAYING, PAUSED, RESULT }

const COURT_HX := SupportTerritory.COURT_HX
const COURT_HZ := SupportTerritory.COURT_HZ
const OUTER_Z := SupportTerritory.OUTER_Z
const OUTER_X := SupportTerritory.OUTER_X
const FLOOR_HX := SupportTerritory.FLOOR_HX
const FLOOR_HZ := SupportTerritory.FLOOR_HZ
const MATCH_TIME := 180.0
## Duas bolas, as duas no meio (decisao do criador, 2026-12-10: "so duas no meio").
const BALL_COUNT := 2
const BALL_SPAWN_POINTS: Array[Vector3] = [
	Vector3(2, 0, 0), Vector3(-2, 0, 0),
]
const SFX_POOL_SIZE := 3

## Propriedades fisicas da bola (ver scripts/ball.gd em _ready).
## O damping do corpo combina com o default do projeto; por isso o solver soma
## os dois. Mantidos aqui para o calculo balistico e os testes.
const BALL_LINEAR_DAMP := BallScript.LINEAR_DAMP
## Escala de gravidade da bola: a mesma fonte que a bola usa (FXC, ajustavel no laboratorio).
static func ball_gravity_scale() -> float:
	return BallFXC.n("gravity_scale")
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
## Hitstop de impacto configuravel: liga/desliga e duracao em ticks fisicos.
var hitstop_enabled := true
var hitstop_ticks := 4
var _autoplay := false
var _ab_mode := 0
var _seed_value := 0
var _ai_debug := false
var _ai_debug_timer := 0.0
var _ai_debug_label: Label = null
var blackboards: Array = []
var _bb_time := 0.0
var _bb_last := 0.0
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
var human_character := "block"
var settings = MatchSettingsScript.new()
var match_stats = MatchStatsScript.new()
var sudden_death := false
## Controle (gamepad): mira pelo analogico direito, vibracao nos impactos.
var rumble_enabled := true
var _using_pad := false
var _tip_timer := 0.0
var _tip_index := 0
var _tip_label: Label = null
## Contagem regressiva 3-2-1 e auto-pausa: so no jogo real (nunca em testes/harness).
var countdown_enabled := false
var auto_pause := false
var _countdown_left := 0.0
var _last_tick_sec := -1
var _menu_panel: Control = null
var _result_panel: Control = null
var _pause_panel: Control = null
var _menu_orbit_t := 0.0
## Assistencia de mira para o jogador humano (puxa levemente para o rival proximo).
var aim_assist := true
## Correr com dois toques na mesma direcao (Opcoes; criador: ligado por padrao).
var double_tap_sprint := true
## Tempo para o bonus progressivo do sprint decair a zero (Opcoes; criador: 0,7 s, 0,3 a 2 s).
var sprint_decay_time := 0.7
var _movement_telemetry: CanvasLayer = null
var audio: Node = null
var _heartbeat_timer := 0.0
var _sd_hp := [0.0, 0.0]
var _mode_buttons: Array = []
var _diff_buttons: Array = []
var _time_buttons: Array = []
var _mode_info: Label = null
var result_stats: Label = null
var result_again: Button = null
var _character_buttons: Dictionary = {}
var _character_stats: Label = null
var power_clash_director: Node = null
var _human_dash: Node3D = null
## Character Stats V1: uma fachada por partida, um runtime por personagem.
var character_stats = StatsSystemScript.new()
## Overrides de ficha por nome de no (String -> Resource ou id). Vazio = balanced.
var character_profile_overrides: Dictionary = {}

var inner_spawns: Array = []
var outer_spawns: Array = []

var camera: Camera3D
var offscreen_alert: Node = null
var camera_engine = null
var options_menu = null
var filter_fx = null
var reticle: Node3D
var aim_point := Vector3.ZERO
## Mira automatica: alvo atual (escolhido por pontuacao; TAB alterna e trava).
var auto_target: Node = null
var _target_locked := false
var _target_retarget_t := 0.0
var _target_marker: Node3D = null
var _target_marker_label: Label3D = null
var _target_marker_mat: StandardMaterial3D = null
## Camera controlada pelo mouse (suavizada): yaw/pitch em torno do jogador.
var _cam_yaw := 0.0
var _cam_yaw_goal := 0.0
var _cam_pitch := 0.0
var _cam_pitch_goal := 0.0
const CAM_YAW_LIMIT := 1.1
const CAM_PITCH_MIN := -0.5
const CAM_PITCH_MAX := 0.3
const MOUSE_CAM_SENS := 0.0022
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
var anim_lab: Node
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

var _sfx_bank: Node = null
var replay_recorder := ReplayRecorderScript.new()
var vfx_budget := VfxBudgetScript.new()
var _atmo: Node = null

func _ready() -> void:
	var seeded := false
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--seed="):
			_seed_value = int(arg.substr(7))
			seed(_seed_value)
			seeded = true
		elif arg == "--ab":
			_ab_mode = 1
		elif arg == "--ab-reverse":
			_ab_mode = 2
		elif arg == "--ai-debug":
			_ai_debug = true
	if not seeded:
		randomize()
	# Testes/harness (argumentos de usuario) nao herdam o progresso salvo.
	settings.persist = OS.get_cmdline_user_args().is_empty() and DisplayServer.get_name() != "headless"
	InputActionsScript.ensure_registered(settings.persist)
	if settings.persist:
		settings.load_saved()
		countdown_enabled = true
		auto_pause = true
		if PLAYER_CHARACTERS.has(settings.character):
			human_character = settings.character
	for a_arg in OS.get_cmdline_user_args():
		if String(a_arg).begins_with("--arena="):
			settings.arena_index = clampi(int(String(a_arg).substr(8)), 0, ArenaThemesScript.THEMES.size() - 1)
	ArenaThemesScript.current_index = settings.arena_index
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
	audio = GameAudioScript.new()
	audio.name = "GameAudio"
	add_child(audio)
	audio.setup(self)
	audio.set_music_style(String(ArenaThemesScript.theme().id))
	_build_filter_fx()
	offscreen_alert = preload("res://scripts/fx/offscreen_throw_alert.gd").new()
	offscreen_alert.name = "OffscreenThrowAlert"
	add_child(offscreen_alert)
	_setup_ai_debug()
	_build_options_menu()
	_prewarm_hit_fx()
	_prewarm_skirt_pool()
	show_menu()
	_snap_camera()
	_handle_cmdline.call_deferred()

func _process(delta: float) -> void:
	vfx_budget.update_fps(Engine.get_frames_per_second())
	_update_ai_debug(delta)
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
	if match_state == MatchState.MENU:
		_menu_orbit(delta)
		_update_tip(delta)
	if match_state == MatchState.PLAYING:
		replay_recorder.step(delta, players, balls)
		if _countdown_left > 0.0:
			_update_countdown(delta)
		elif _hitstop_ticks <= 0:
			time_left -= delta
			_update_time_ticks()
			if sudden_death:
				_check_sudden_death()
			if time_left <= 0.0 and match_state == MatchState.PLAYING:
				time_left = 0.0
				_end_by_time()
		_update_time_label()
		_update_ball_hint()
		_update_heartbeat(delta)
		var sky = human.get("sky_counter") if human != null and is_instance_valid(human) else null
		if sky != null and bool(sky.call("is_air_lock")):
			if not _lock_aim:
				var sp := _auto_aim_point(delta)
				sp.y = 1.05
				sky.call("set_aim_point", sp)
			if reticle:
				reticle.visible = false
		elif human and human.is_human and human.alive and not _lock_aim:
			var p := _auto_aim_point(delta)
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
	_update_pad_camera(delta)
	_update_target_marker(delta)
	if _announce_timer > 0.0:
		_announce_timer -= delta
		if announce_label:
			announce_label.modulate.a = clampf(_announce_timer * 2.0, 0.0, 1.0)
			if _announce_timer <= 0.0:
				announce_label.visible = false

# Hitstop em ticks de física (60 Hz por padrão): 12 ticks = 0,2 s.
# Congela jogadores e bolas diretamente, sem pausar a árvore:
# câmera, HUD, timers e menu de pausa continuam funcionando.
func _start_hitstop(ticks: int, extra: int = 0) -> void:
	if match_state != MatchState.PLAYING:
		return
	# A duracao efetiva vem da opcao de gameplay; o argumento fica por
	# compatibilidade com os chamadores antigos e com testes.
	if not hitstop_enabled or hitstop_ticks <= 0:
		return
	# extra: impactos fortes/KO congelam um pouco mais; toques leves um pouco menos.
	ticks = clampi(hitstop_ticks + extra, 1, 60)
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
	_bb_time += delta
	if blackboards.size() == 2 and _bb_time - _bb_last >= 0.05:
		_bb_last = _bb_time
		for bb in blackboards:
			bb.refresh(_bb_time)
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

## Botoes do gamepad (A arremessa, X catch/finta, B esquiva, Y passa, LB tapa, RB especial,
## START pausa, BACK troca de interno).
func _handle_pad_button(e: InputEventJoypadButton) -> void:
	if match_state == MatchState.PAUSED and e.pressed and e.button_index == JOY_BUTTON_START:
		_set_paused(false)
		get_viewport().set_input_as_handled()
		return
	if match_state != MatchState.PLAYING:
		return
	if e.button_index == JOY_BUTTON_START and e.pressed:
		_set_paused(true)
		get_viewport().set_input_as_handled()
		return
	if human == null or not is_instance_valid(human) or not human.is_human:
		return
	if e.button_index == JOY_BUTTON_A:
		_using_pad = true
		if e.pressed:
			var sky = human.get("sky_counter")
			if sky != null and bool(sky.call("is_air_lock")):
				human.request_sky_strike()
			else:
				human.request_throw()
		elif human.has_method("release_throw_input"):
			human.release_throw_input()
		get_viewport().set_input_as_handled()
		return
	if not e.pressed:
		return
	match e.button_index:
		JOY_BUTTON_X:
			if human.has_ball and int(human.get("_throw_phase")) == 1 and human.has_method("request_feint"):
				human.request_feint()
			else:
				human.request_catch()
		JOY_BUTTON_B:
			if human.request_dodge(human.get_move_intent()):
				_announce("ESQUIVA!", 0.35)
		JOY_BUTTON_Y:
			human.request_pass()
		JOY_BUTTON_LEFT_SHOULDER:
			if human.request_parry():
				_announce("TAPA PRONTO", 0.35)
		JOY_BUTTON_RIGHT_SHOULDER:
			human.request_special()
		JOY_BUTTON_BACK:
			if not _autoplay:
				_switch_controlled()
		JOY_BUTTON_RIGHT_STICK:
			_cycle_target()
		_:
			return
	get_viewport().set_input_as_handled()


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
	if event is InputEventMouseMotion:
		_using_pad = false
		if match_state == MatchState.PLAYING:
			var mm := event as InputEventMouseMotion
			_cam_yaw_goal = clampf(_cam_yaw_goal - mm.relative.x * MOUSE_CAM_SENS, -CAM_YAW_LIMIT, CAM_YAW_LIMIT)
			_cam_pitch_goal = clampf(_cam_pitch_goal - mm.relative.y * MOUSE_CAM_SENS, CAM_PITCH_MIN, CAM_PITCH_MAX)
	elif event is InputEventJoypadMotion:
		var jm := event as InputEventJoypadMotion
		if (jm.axis == JOY_AXIS_RIGHT_X or jm.axis == JOY_AXIS_RIGHT_Y) and absf(jm.axis_value) > 0.4:
			_using_pad = true
	elif event is InputEventJoypadButton:
		_handle_pad_button(event as InputEventJoypadButton)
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
			elif mb.button_index == MOUSE_BUTTON_MIDDLE and match_state == MatchState.PLAYING:
				_cam_yaw_goal = 0.0
				_cam_pitch_goal = 0.0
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
		if event.is_action_pressed(&"pause_game"):
			if match_state == MatchState.PLAYING:
				_set_paused(true)
				get_viewport().set_input_as_handled()
			elif match_state == MatchState.PAUSED:
				_set_paused(false)
				get_viewport().set_input_as_handled()
		elif k.keycode == KEY_F6:
			_toggle_hud_lab()
			get_viewport().set_input_as_handled()
		elif k.keycode == KEY_F7:
			toggle_anim_lab()
			get_viewport().set_input_as_handled()
		elif k.keycode == KEY_F4:
			# Melhoria 2026-12-11: telemetria de movimento (texto) para testar as regras de movimento.
			if _movement_telemetry == null:
				_movement_telemetry = load("res://scripts/debug/movement_telemetry.gd").new()
				_movement_telemetry.game = self
				add_child(_movement_telemetry)
			_movement_telemetry.toggle()
			get_viewport().set_input_as_handled()
		elif event.is_action_pressed(&"cycle_target") and match_state == MatchState.PLAYING:
			if not _autoplay:
				_cycle_target()
			get_viewport().set_input_as_handled()
		elif event.is_action_pressed(&"switch_char") and match_state == MatchState.PLAYING:
			if not _autoplay:
				_switch_controlled()
			get_viewport().set_input_as_handled()
		elif event.is_action_pressed(&"pass_ball") and match_state == MatchState.PLAYING and human and human.is_human:
			human.request_pass()
			get_viewport().set_input_as_handled()
		elif event.is_action_pressed(&"special") and match_state == MatchState.PLAYING and human and human.is_human:
			human.request_special()
			get_viewport().set_input_as_handled()
		elif event.is_action_pressed(&"jump") and match_state == MatchState.PLAYING and human and human.is_human:
			if human.has_method("request_sky_jump") and human.request_sky_jump():
				get_viewport().set_input_as_handled()
				return
		elif event.is_action_pressed(&"parry_ball") and match_state == MatchState.PLAYING and human and human.is_human:
			if human.request_parry():
				_announce("TAPA PRONTO", 0.35)
			get_viewport().set_input_as_handled()
		elif event.is_action_pressed(&"dodge") and match_state == MatchState.PLAYING and human and human.is_human:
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

## Mira pelo analogico direito: ponto a ~10 m do humano na direcao do stick (relativa a camera).
func _pad_aim_point() -> Vector3:
	if human == null or not is_instance_valid(human):
		return _last_aim
	var stick := Vector2(Input.get_joy_axis(0, JOY_AXIS_RIGHT_X), Input.get_joy_axis(0, JOY_AXIS_RIGHT_Y))
	if stick.length() < 0.3:
		return _last_aim
	var basis := get_camera_movement_basis()
	var right := basis.x
	right.y = 0.0
	right = right.normalized()
	var forward := -basis.z
	forward.y = 0.0
	forward = forward.normalized()
	var dir := (right * stick.x + forward * (-stick.y)).normalized()
	var p: Vector3 = human.global_position + dir * 10.0
	p.x = clampf(p.x, -COURT_HX + 0.8, COURT_HX - 0.8)
	p.z = clampf(p.z, -COURT_HZ + 0.8, COURT_HZ - 0.8)
	p.y = 0.0
	_last_aim = p
	return p


## Vibracao do controle proporcional ao dano (so se houver gamepad e a opcao estiver ligada).
func _rumble(strength: float, duration: float) -> void:
	if not rumble_enabled or Input.get_connected_joypads().is_empty():
		return
	Input.start_joy_vibration(0, clampf(strength * 0.6, 0.0, 1.0), clampf(strength, 0.0, 1.0), duration)


func is_playing() -> bool:
	return match_state == MatchState.PLAYING and _countdown_left <= 0.0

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
		return Basis(Vector3.UP, _cam_yaw) * camera_engine.get_movement_basis()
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


func _build_world() -> void:
	WorldBuilderScript.build(self, {
		"floor_hx": FLOOR_HX,
		"floor_hz": FLOOR_HZ,
		"court_hx": COURT_HX,
		"court_hz": COURT_HZ,
		"outer_x": OUTER_X,
		"outer_z": OUTER_Z,
		"teal_light": TEAL_LIGHT,
		"terra_light": TERRA_LIGHT,
	}, GUARDIAN_SCENE)


## Sentinel statues behind both end walls. Decorative only: they sit outside
## the playable floor and carry no collision.
## Troca o mapa (tema) so no menu: reconstroi o cenario; colisao e regras sao identicas.
func set_arena(index: int) -> void:
	if match_state != MatchState.MENU:
		return
	index = clampi(index, 0, ArenaThemesScript.THEMES.size() - 1)
	if index == ArenaThemesScript.current_index and has_node("CourtArena"):
		return
	ArenaThemesScript.current_index = index
	settings.arena_index = index
	if audio != null:
		audio.set_music_style(String(ArenaThemesScript.theme().id))
	var old := get_node_or_null("CourtArena")
	if old != null:
		old.name = "CourtArena_old"
		old.queue_free()
	_build_world()
	if _atmo != null and is_instance_valid(_atmo):
		move_child(_atmo, get_child_count() - 1)

func _build_camera() -> void:
	camera = Camera3D.new()
	camera.projection = Camera3D.PROJECTION_PERSPECTIVE
	camera.fov = 72.0
	camera.near = 0.05
	camera.far = 160.0
	camera.position = Vector3(12, 3, 1)
	# Camera movida em _process: sem interpolacao de fisica (evita atraso/tremida).
	camera.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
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
	reticle.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	add_child(reticle)
	reticle.visible = false
	_build_target_marker()

# ============================================================
# elenco
# ============================================================
## Script do jogador: no modo --ab o time rival usa o baseline antigo da IA.
func _new_player_script(team: int) -> GDScript:
	if (_ab_mode == 1 and team == 1) or (_ab_mode == 2 and team == 0):
		var base = load(AB_BASELINE_PATH)
		if base != null:
			return base
	return PlayerScript


func _setup_ai_debug() -> void:
	if not _ai_debug:
		return
	var layer := CanvasLayer.new()
	layer.layer = 60
	add_child(layer)
	_ai_debug_label = Label.new()
	_ai_debug_label.position = Vector2(14, 12)
	_ai_debug_label.add_theme_font_size_override("font_size", 14)
	_ai_debug_label.add_theme_color_override("font_color", Color("#e8eef2"))
	_ai_debug_label.add_theme_color_override("font_outline_color", Color("#0a1014"))
	_ai_debug_label.add_theme_constant_override("outline_size", 4)
	layer.add_child(_ai_debug_label)


func _update_ai_debug(delta: float) -> void:
	if not _ai_debug or _ai_debug_label == null:
		return
	_ai_debug_timer -= delta
	if _ai_debug_timer > 0.0:
		return
	_ai_debug_timer = 0.15
	var lines: Array[String] = []
	for p in players:
		if p == null or not is_instance_valid(p) or not bool(p.alive):
			continue
		var state := "base"
		if bool(p.get("has_ball")):
			state = "BALL"
		elif p.get("_pass_incoming_until") != null:
			var at = p.get("_ai_time")
			var now := float(at) if at != null else 0.0
			if float(p._pass_incoming_until) > now:
				state = "RECV"
		elif p.get("_ai_range_state") != null:
			state = String(p._ai_range_state)
		var target = p.get("_ai_target")
		var tname := "-"
		if target != null and is_instance_valid(target):
			tname = String(target.name)
		lines.append("T%d %s%d  %-4s  >%s" % [int(p.team), "I" if int(p.role) == 0 else "O", int(p.index), state, tname])
	var focus0 := "-"
	var focus1 := "-"
	if blackboards.size() == 2:
		if blackboards[0].focus_enemy != null and is_instance_valid(blackboards[0].focus_enemy):
			focus0 = String(blackboards[0].focus_enemy.name)
		if blackboards[1].focus_enemy != null and is_instance_valid(blackboards[1].focus_enemy):
			focus1 = String(blackboards[1].focus_enemy.name)
	_ai_debug_label.text = "AI DEBUG  seed=%d  focus T0=%s T1=%s\n%s" % [_seed_value, focus0, focus1, "\n".join(lines)]


## Escolhe um ponto de spawn livre para uma bola que esta renascendo.
## Evita materializar a bola dentro de um jogador ou de outra bola parada.
func find_free_ball_spawn(preferred: Vector3) -> Vector3:
	var candidates: Array[Vector3] = [preferred]
	for s in BALL_SPAWN_POINTS:
		if s != preferred:
			candidates.append(s)
	var best := preferred
	var best_clearance := -1.0
	for c in candidates:
		var clearance := 99.0
		for p in players:
			if p == null or not is_instance_valid(p) or not bool(p.get("alive")):
				continue
			var flat := Vector2(c.x - p.global_position.x, c.z - p.global_position.z).length()
			clearance = minf(clearance, flat)
		for b in balls:
			if b == null or not is_instance_valid(b):
				continue
			if int(b.get("state")) != 0:
				continue
			if b.global_position.distance_to(c) < 0.8:
				clearance = 0.0
		if clearance >= 1.15:
			return c
		if clearance > best_clearance:
			best_clearance = clearance
			best = c
	return best


func get_ball_holder(team_id: int) -> Node:
	for group in [inner_team[team_id], outer_team[team_id]]:
		for p in group:
			if is_instance_valid(p) and bool(p.alive) and bool(p.has_ball):
				return p
	return null


func _build_players() -> void:
	inner_spawns = [
		[Vector3(8, 0.03, 0), Vector3(14, 0.03, -6.5), Vector3(14, 0.03, 6.5)],
		[Vector3(-8, 0.03, 0), Vector3(-14, 0.03, 6.5), Vector3(-14, 0.03, -6.5)]
	]
	outer_spawns = [[], []]
	for team in range(2):
		for index in range(3):
			outer_spawns[team].append(SupportTerritory.spawn(team, index))
	for team in range(2):
		for i in range(3):
			var p = _new_player_script(team).new()
			p.name = "Inner_%d_%d" % [team, i]
			add_child(p)
			p.configure(self, team, 0, i, inner_spawns[team][i], team == 0 and i == 0)
			inner_team[team].append(p)
			players.append(p)
	for team in range(2):
		for i in range(3):
			var p = _new_player_script(team).new()
			p.name = "Outer_%d_%d" % [team, i]
			add_child(p)
			p.configure(self, team, 1, i, outer_spawns[team][i], false)
			outer_team[team].append(p)
			players.append(p)
	blackboards = [TeamBlackboardScript.new(), TeamBlackboardScript.new()]
	for t_id in range(2):
		blackboards[t_id].setup(self, t_id)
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
	var spawn_positions := BALL_SPAWN_POINTS
	for i in range(spawn_positions.size()):
		var b = BallScript.new()
		b.name = "Ball%d" % i
		add_child(b)
		b.setup(self, spawn_positions[i])
		# Uma bola de cor propria (a outra segue laranja).
		if i == 0:
			b.set_ball_skin(Color("#63B8AA"))
		balls.append(b)
		# quique (sinal opcional adicionado em ball.gd)
		if b.has_signal("bounced"):
			var cb := Callable(self, "_on_ball_bounced")
			if not b.is_connected("bounced", cb):
				b.connect("bounced", cb)

var _impact_puff_pool: Array = []
const IMPACT_PUFF_POOL_MAX := 8

func _new_pooled_impact_puff() -> Node3D:
	var puff: Node3D = IMPACT_PUFF_SCENE.instantiate()
	puff.process_mode = Node.PROCESS_MODE_PAUSABLE
	puff.pooled = true
	puff.visible = false
	add_child(puff)
	_impact_puff_pool.append(puff)
	return puff

func spawn_impact_vfx(pos: Vector3, power: float) -> void:
	var puff: Node3D = null
	for i in range(_impact_puff_pool.size() - 1, -1, -1):
		var c = _impact_puff_pool[i]
		if not is_instance_valid(c):
			_impact_puff_pool.remove_at(i)
		elif not c.busy and puff == null:
			puff = c
	if puff == null and _impact_puff_pool.size() < IMPACT_PUFF_POOL_MAX:
		puff = _new_pooled_impact_puff()
	if puff == null and not _impact_puff_pool.is_empty():
		puff = _impact_puff_pool.pop_front()
		_impact_puff_pool.append(puff)
	if puff != null and puff.has_method("fire"):
		puff.fire(pos, power)

## Saia de terra do VFX Studio (vfx3): toca na arrancada de corrida e na esquiva.
var _skirt_pool: Array = []
const SKIRT_POOL_MAX := 4

func _new_pooled_skirt() -> Node3D:
	var fx := DASH_GROUND_SKIRT.new()
	fx.name = "DashGroundSkirt"
	fx.process_mode = Node.PROCESS_MODE_PAUSABLE
	fx.pooled = true
	fx.visible = false
	add_child(fx)
	_skirt_pool.append(fx)
	return fx

## Cria a saia do pool antes da partida: montar o efeito custa ~23 ms e viraria engasgo na primeira esquiva.
func _prewarm_skirt_pool() -> void:
	if _skirt_pool.is_empty():
		var fx := _new_pooled_skirt()
		fx.fire(Vector3(0.0, -50.0, 0.0), Vector3.RIGHT)

func spawn_dash_ground_skirt(pos: Vector3, dir: Vector3) -> void:
	var fx: Node3D = null
	for i in range(_skirt_pool.size() - 1, -1, -1):
		var c = _skirt_pool[i]
		if not is_instance_valid(c):
			_skirt_pool.remove_at(i)
		elif not c.busy and fx == null:
			fx = c
	if fx == null and _skirt_pool.size() < SKIRT_POOL_MAX:
		fx = _new_pooled_skirt()
	if fx == null:
		return
	fx.fire(Vector3(pos.x, 0.005, pos.z), dir)

const MAX_ACTIVE_HIT_BURSTS := 6

func _prewarm_hit_fx() -> void:
	var script_res := HIT_BURST_SCENE.instantiate()
	if script_res != null:
		var scr = script_res.get_script()
		script_res.free()
		if scr != null and scr.has_method("prewarm_shaders"):
			scr.prewarm_shaders(self)

## Hit FX 3D autoral v3 (relevo 3D + anel conico 3D + faiscas 3D + 4 tiers + luz local),
## exibido apenas quando a bolada realmente causa dano (HIT), nunca em CATCH/PARRY/BLOCK.
func spawn_hit_burst(
	pos: Vector3,
	impact_dir: Vector3 = Vector3.ZERO,
	damage_amount: float = 20.0,
	impact_speed: float = 20.0,
	is_ko: bool = false
) -> Node3D:
	# Limite anti-spam (mantem no maximo MAX_ACTIVE_HIT_BURSTS ativos)
	var active_bursts: Array[Node3D] = []
	for child in get_children():
		if is_instance_valid(child) and child.is_in_group("hit_fx") and child is Node3D:
			active_bursts.append(child as Node3D)
	while active_bursts.size() >= MAX_ACTIVE_HIT_BURSTS:
		var oldest: Node3D = active_bursts.pop_front()
		if is_instance_valid(oldest):
			oldest.queue_free()

	var fx: Node3D = HIT_BURST_SCENE.instantiate()
	fx.name = "HitBurst"
	fx.add_to_group("hit_fx")
	fx.process_mode = Node.PROCESS_MODE_PAUSABLE
	add_child(fx)

	var cam: Camera3D = camera
	if cam == null or not is_instance_valid(cam):
		cam = get_viewport().get_camera_3d()
	var dir := impact_dir
	if dir.length_squared() < 0.0001 and cam != null:
		dir = pos - cam.global_position
	var offset := Vector3(0.0, 0.05, 0.0)
	if cam != null:
		var to_cam := cam.global_position - pos
		if to_cam.length_squared() > 0.0001:
			offset = to_cam.normalized() * 0.36 + Vector3(0.0, 0.04, 0.0)
	elif dir.length_squared() > 0.0001:
		offset += -dir.normalized() * 0.24

	var target_pos := pos + offset
	# Desempate espacial anti-Z-fighting quando dois hits caem quase no mesmo ponto
	for other in active_bursts:
		if is_instance_valid(other) and other.global_position.distance_to(target_pos) < 0.18:
			var bump := (cam.global_position - target_pos).normalized() * 0.08 if cam != null else Vector3(0.0, 0.08, 0.0)
			target_pos += bump + Vector3(0.0, 0.05, 0.0)
			break
	fx.global_position = target_pos

	var tier := 1
	var scr = fx.get_script()
	if scr != null and scr.has_method("resolve_tier"):
		tier = int(scr.resolve_tier(damage_amount, impact_speed, is_ko))
	var power_scale := clampf(remap(damage_amount, 12.0, 38.0, 0.85, 1.42), 0.82, 1.45)
	if is_ko:
		power_scale = maxf(power_scale, 1.40)
	if fx.has_method("configure_tier"):
		fx.configure_tier(tier, power_scale)
	elif fx.has_method("configure_impact"):
		fx.configure_impact(power_scale, tier >= 2)

	if hitstop_enabled and hitstop_ticks > 0 and fx.has_method("set_hitstop_hold"):
		fx.set_hitstop_hold(0.045 if tier >= 2 else 0.025)

	if cam != null and fx.has_method("aim_impact_3d"):
		fx.aim_impact_3d(cam.global_position, dir, 0.30)
	elif cam != null and fx.has_method("aim_at_camera"):
		fx.aim_at_camera(cam.global_position, false)
	elif fx.has_method("aim_along"):
		fx.aim_along(dir)
	return fx

func clear_hit_bursts() -> void:
	for child in get_children():
		if not is_instance_valid(child):
			continue
		if child.is_in_group("hit_fx"):
			child.queue_free()
		elif child.is_in_group("damage_fx") and child is Node3D:
			if child.has_meta("_tw"):
				var tw = child.get_meta("_tw")
				if tw is Tween and (tw as Tween).is_valid():
					(tw as Tween).kill()
			(child as Node3D).visible = false

var _damage_num_pool: Array = []
const DAMAGE_NUM_POOL_MAX := 8

func _acquire_damage_number() -> Node3D:
	for i in range(_damage_num_pool.size() - 1, -1, -1):
		if not is_instance_valid(_damage_num_pool[i]):
			_damage_num_pool.remove_at(i)
	for n in _damage_num_pool:
		if not (n as Node3D).visible:
			return n
	var host: Node3D
	if _damage_num_pool.size() >= DAMAGE_NUM_POOL_MAX:
		host = _damage_num_pool.pop_front()
		_damage_num_pool.append(host)
		if host.has_meta("_tw"):
			var old_tw = host.get_meta("_tw")
			if old_tw is Tween and (old_tw as Tween).is_valid():
				(old_tw as Tween).kill()
		host.visible = false
		return host
	host = Node3D.new()
	host.name = "DamageNumber"
	host.add_to_group("damage_fx")
	host.process_mode = Node.PROCESS_MODE_PAUSABLE
	var lbl := Label3D.new()
	lbl.name = "Label"
	lbl.font = title_font
	lbl.font_size = 100
	lbl.outline_size = 24
	lbl.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	lbl.no_depth_test = true
	lbl.fixed_size = true
	lbl.pixel_size = 0.0010
	lbl.render_priority = 30
	lbl.outline_render_priority = 29
	lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	lbl.double_sided = true
	host.add_child(lbl)
	host.visible = false
	add_child(host)
	_damage_num_pool.append(host)
	return host

## Numero de dano flutuante. So aparece quando a bola e do jogador (ele arremessou)
## ou quando o jogador e o atingido — aliados acertando ou sendo acertados ficam fora.
func spawn_damage_number(victim: Node, amount: float, ball: Node = null) -> void:
	if amount <= 0.0 or victim == null or not is_instance_valid(victim):
		return
	if human == null or not is_instance_valid(human):
		return
	if ball == null or not is_instance_valid(ball):
		return
	var thrower = ball.get("thrown_by")
	var player_team := int(human.get("team"))
	var victim_team := int(victim.get("team"))
	var victim_is_player := victim == human
	var thrower_is_player: bool = thrower == human and victim_team != player_team
	if not victim_is_player and not thrower_is_player:
		return
	if victim_is_player and thrower != null and is_instance_valid(thrower) \
			and thrower != human and int(thrower.get("team")) == player_team:
		return

	var host := _acquire_damage_number()
	if host.has_meta("_tw"):
		var old_tw = host.get_meta("_tw")
		if old_tw is Tween and (old_tw as Tween).is_valid():
			(old_tw as Tween).kill()
	host.global_position = victim.global_position + Vector3(
		randf_range(-0.16, 0.16), 2.12, randf_range(-0.12, 0.12))

	var is_ko := not bool(victim.get("alive")) or float(victim.get("hp")) <= 0.0
	var is_heavy := amount >= 26.0
	var num_color := Color("#ff5555") if is_ko else (Color("#ffe066") if is_heavy else Color("#f8efda"))
	var target_scale := Vector3.ONE * (1.32 if is_ko else (1.18 if is_heavy else 1.0))

	var label := host.get_node("Label") as Label3D
	label.text = ("K.O. -%d" if is_ko else "-%d") % int(round(amount))
	label.outline_modulate = Color("#0b1114")
	label.modulate = num_color
	label.scale = Vector3(0.55, 0.55, 0.55)
	host.visible = true

	var tw := host.create_tween()
	tw.bind_node(host)
	host.set_meta("_tw", tw)
	tw.set_parallel(true)
	tw.tween_property(host, "global_position", host.global_position + Vector3(0.0, 0.9, 0.0), 0.9) \
		.set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	tw.tween_property(label, "scale", target_scale, 0.16).from(Vector3(0.55, 0.55, 0.55)) \
		.set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tw.tween_property(label, "modulate:a", 0.0, 0.32).set_delay(0.58)
	tw.tween_property(label, "outline_modulate:a", 0.0, 0.32).set_delay(0.58)
	tw.chain().tween_callback(func() -> void:
		if is_instance_valid(host):
			host.visible = false)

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
			pass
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

## Sucesso único do aparo (alcance ou colisão): SFX, HUD, câmera e hitstop.
func on_sky_parry_success(victim: Node, ball: Node) -> void:
	if victim == null or not is_instance_valid(victim) or ball == null or not is_instance_valid(ball):
		return
	play_sfx("parry")
	var bus = victim.call("_hud_bus") if victim.has_method("_hud_bus") else null
	if bus != null:
		bus.call("parry_contact", victim, ball, float(ball.get("damage")))
	if _is_camera_near(victim):
		on_camera_event("parry", 1.0, {"position": ball.global_position})
	_update_hud()
	_announce("PARRY!", 0.65)
	if match_state == MatchState.PLAYING:
		_start_hitstop(hitstop_ticks)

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
	var g := float(ProjectSettings.get_setting("physics/3d/default_gravity", 9.8)) * ball_gravity_scale()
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

## Linha de botoes exclusivos (estilo seletor). Devolve a lista de botoes.
func _option_row(parent: Control, title: String, labels: Array, selected: int, on_pick: Callable) -> Array:
	var row := HBoxContainer.new()
	row.alignment = BoxContainer.ALIGNMENT_BEGIN
	row.add_theme_constant_override("separation", 8)
	row.custom_minimum_size = Vector2(700, 0)
	row.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	parent.add_child(row)
	var cap := _label(title, 11, MUTED, HORIZONTAL_ALIGNMENT_RIGHT, title_font)
	cap.custom_minimum_size = Vector2(70, 0)
	var bw := 130.0 if labels.size() <= 4 else 118.0
	row.add_child(cap)
	var group := ButtonGroup.new()
	var buttons: Array = []
	for i in range(labels.size()):
		var b := _button(String(labels[i]), false)
		b.toggle_mode = true
		b.button_group = group
		_style_toggle(b)
		b.custom_minimum_size = Vector2(bw, 30)
		b.add_theme_font_size_override("font_size", 12)
		b.button_pressed = i == selected
		var idx := i
		b.toggled.connect(func(on: bool) -> void:
			if on:
				on_pick.call(idx)
		)
		row.add_child(b)
		buttons.append(b)
	return buttons


func _refresh_mode_info() -> void:
	if _mode_info == null:
		return
	var diff: Dictionary = settings.difficulty()
	if settings.is_tournament():
		if settings.tournament_finished():
			_mode_info.text = "TORNEIO CONCLUÍDO — você é o CAMPEÃO! Pressione JOGAR para recomeçar."
		else:
			var rv: Dictionary = settings.current_rival()
			_mode_info.text = "RODADA %d/5  ·  %s  ·  IA %s  ·  %d vitórias" % [
				settings.tournament_stage + 1, String(rv.name), String(diff.name), settings.tournament_wins]
	else:
		_mode_info.text = "Amistoso  ·  IA %s  ·  %d:%02d  ·  Vitórias %d/%d" % [
			String(diff.name), int(settings.match_time()) / 60, int(settings.match_time()) % 60,
			int(settings.records["wins"]), int(settings.records["matches"])]


## Nome do time rival para cabecalhos de HUD.
func rival_name() -> String:
	if settings.is_tournament() and not settings.tournament_finished():
		return String(settings.current_rival().name)
	return "RIVAIS"


## Texto do time rival no HUD (nome do time no torneio).
func rival_label() -> String:
	if settings.is_tournament() and not settings.tournament_finished():
		return String(settings.current_rival().tag)
	return "RIVAL"


## Aplica dificuldade e fichas do rival antes de registrar o Character Stats.
func _apply_match_setup() -> void:
	if settings.is_tournament() and settings.tournament_finished():
		settings.reset_tournament()
		settings.save()
	time_left = settings.match_time()
	var skill: float = settings.rival_skill()
	var diff_prof: Resource = settings.difficulty_profile()
	var normal_prof: Resource = load("res://data/ai/normal.tres") if ResourceLoader.exists("res://data/ai/normal.tres") else null
	for p in players:
		if not is_instance_valid(p):
			continue
		var sk = p.get("ai_skill")
		if sk == null:
			continue
		p.ai_skill = skill if int(p.team) == 1 else 1.0
		p.set("ai_difficulty", diff_prof if int(p.team) == 1 else normal_prof)
	if settings.is_tournament():
		var profs: Array = settings.current_rival().profiles
		for i in range(3):
			var rv = inner_team[1][i]
			if is_instance_valid(rv):
				set_character_profile(rv.name, String(profs[i]))
	else:
		# Fora do torneio os rivais 2 e 3 voltam a ficha padrao (o rival 1 segue _apply_human_character).
		for i in range(1, 3):
			var rv2 = inner_team[1][i]
			if is_instance_valid(rv2):
				set_character_profile(rv2.name, null)
	sudden_death = false
	match_stats.reset()


## Batimento cardiaco quando o jogador controlado esta com pouca vida.
func _update_heartbeat(delta: float) -> void:
	_heartbeat_timer -= delta
	if _heartbeat_timer > 0.0 or human == null or not is_instance_valid(human) or not human.alive:
		return
	var max_hp: float = human.stat_max_hp() if human.has_method("stat_max_hp") else 100.0
	if human.hp / maxf(max_hp, 1.0) < 0.3:
		play_sfx("heartbeat")
		_heartbeat_timer = lerpf(0.55, 1.0, clampf(human.hp / maxf(max_hp * 0.3, 1.0), 0.0, 1.0))


func _announce_match_go() -> void:
	if settings.is_tournament():
		_announce("RODADA %d/5 · %s — VAI!" % [settings.tournament_stage + 1, String(settings.current_rival().name)], 1.8)
	else:
		_announce("3 INTERNOS + 3 EXTERNOS · HP — VAI!", 1.2)


## Contagem 3-2-1 antes da bola rolar: jogadores e relogio parados.
func _update_countdown(delta: float) -> void:
	var before := int(ceil(_countdown_left))
	_countdown_left = maxf(0.0, _countdown_left - delta)
	var after := int(ceil(_countdown_left))
	if _countdown_left <= 0.0:
		play_sfx("beep_go")
		_announce_match_go()
		if audio != null:
			audio.crowd_excite(0.4)
	elif after != before:
		_announce(str(after), 0.95)
		play_sfx("beep")


## Tiques de aviso nos ultimos segundos.
func _update_time_ticks() -> void:
	if sudden_death:
		return
	var sec := int(ceil(time_left))
	if sec == _last_tick_sec or sec > 10 or sec <= 0:
		return
	_last_tick_sec = sec
	if sec <= 3:
		play_sfx("beep", 1.25)
	else:
		play_sfx("ui_hover", 1.0)


func _notification(what: int) -> void:
	if what == NOTIFICATION_APPLICATION_FOCUS_OUT and auto_pause and match_state == MatchState.PLAYING:
		_set_paused(true)


func _begin_sudden_death() -> void:
	sudden_death = true
	time_left = 30.0
	_sd_hp = [_team_hp(0), _team_hp(1)]
	_announce("MORTE SÚBITA! O PRIMEIRO A PERDER HP CAI", 2.0)
	play_sfx("start")
	if hud_events and hud_events.has_method("announce_sudden_death"):
		hud_events.announce_sudden_death()


func _check_sudden_death() -> void:
	var lost0 := _team_hp(0) < float(_sd_hp[0]) - 0.01
	var lost1 := _team_hp(1) < float(_sd_hp[1]) - 0.01
	if lost0 == lost1 and not lost0:
		return
	var winner := 0
	if lost0 and not lost1:
		winner = 1
	elif lost0 and lost1:
		winner = 0 if _team_hp(0) > _team_hp(1) else 1
	_end_match(winner, "MORTE SÚBITA")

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
	_animate_panel_in(_menu_panel, true)

func _reset_all() -> void:
	_cam_shake = 0.0
	force_release_sky_time()
	SkyCounterFXScript.clear_all(self)
	clear_hit_bursts()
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

## Primeira partida da execucao: aquece os efeitos atras de uma tela de carregamento
## (sem isso cada efeito compila no primeiro uso e causa travadas de 30 a 130 ms).
var warmup_enabled := true

func _on_play_pressed() -> void:
	if warmup_enabled and not GameWarmup.done:
		await GameWarmup.run(self)
	start_match()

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
	time_left = settings.match_time()
	_apply_human_character()
	_apply_match_setup()
	if options_menu != null and options_menu.has_method("on_match_start"):
		options_menu.on_match_start()
	if not _register_stats_for_match():
		match_state = MatchState.MENU
		return
	_reset_all()
	match_state = MatchState.PLAYING
	if menu_root: menu_root.visible = false
	if result_root: result_root.visible = false
	if pause_root: pause_root.visible = false
	if hud_root: hud_root.visible = true
	Input.set_mouse_mode(Input.MOUSE_MODE_CAPTURED)
	_cam_yaw = 0.0
	_cam_yaw_goal = 0.0
	_cam_pitch = 0.0
	_cam_pitch_goal = 0.0
	auto_target = null
	_target_locked = false
	if reticle: reticle.visible = true
	_snap_camera()
	_update_hud()
	_update_time_label()
	play_sfx("start")
	_countdown_left = 3.0 if countdown_enabled else 0.0
	_last_tick_sec = -1
	if _countdown_left > 0.0:
		_announce("3", 0.95)
		play_sfx("beep")
	else:
		_announce_match_go()
	if hud_events: hud_events.match_started()
	if hud_controller and hud_controller.has_method("refresh_now"): hud_controller.refresh_now()

func _set_paused(value: bool) -> void:
	if value and match_state == MatchState.PLAYING:
		_end_hitstop()
		match_state = MatchState.PAUSED
		get_tree().paused = true
		Input.set_mouse_mode(Input.MOUSE_MODE_VISIBLE)
		if pause_root: pause_root.visible = true
		_animate_panel_in(_pause_panel, false)
		if reticle: reticle.visible = false
		if hud_controller and hud_controller.has_method("refresh_now"): hud_controller.refresh_now()
	elif not value and match_state == MatchState.PAUSED:
		match_state = MatchState.PLAYING
		_end_hitstop()
		get_tree().paused = false
		Input.set_mouse_mode(Input.MOUSE_MODE_CAPTURED)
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
			match_stats.add_parry(victim)
		StatsDefense.Outcome.CATCH:
			if victim.catch_ball(ball):
				match_stats.add_catch(victim)
				if _is_camera_near(victim):
					on_camera_event("catch", 0.7, {"position": victim.global_position})
				_update_hud()
				_announce("CATCH! +1 ESPECIAL", 0.6)
				_start_hitstop(hitstop_ticks)
			# Captura recusada: a bola continua no ar, sem dano ficticio.
		StatsDefense.Outcome.BLOCK:
			var block_damage: float = float(result.damage)
			var block_impulse: Vector3 = StatsDefense.knockback_vector(pre_vel, float(result.knockback_mult))
			if ball.has_method("block_off_hit"):
				ball.block_off_hit(hit_pos, pre_vel, victim)
			if victim.has_method("apply_knockback") and block_impulse.length_squared() > 0.01:
				victim.apply_knockback(block_impulse, {}, block_damage, pre_vel.length())
			victim.take_damage(block_damage, ball.thrown_by, ball, block_impulse)
			match_stats.add_block(victim)
			match_stats.add_hit(ball.thrown_by, block_damage, false)
			if hud_events and hud_events.has_method("block_confirmed"):
				hud_events.block_confirmed(victim, ball, block_damage)
			if _is_camera_near(victim):
				on_camera_event("block", 0.8, {"position": hit_pos})
			_update_hud()
			play_sfx("parry")
			if victim.alive:
				_announce("BLOCK! -%d HP" % int(block_damage), 0.6)
			if match_state == MatchState.PLAYING:
				_start_hitstop(hitstop_ticks)
		StatsDefense.Outcome.HIT:
			var dmg: float = float(result.damage)
			var spd: float = pre_vel.length()
			var is_lethal: bool = float(victim.hp) - dmg <= 0.0
			var impulse: Vector3 = StatsDefense.knockback_vector(pre_vel, float(result.knockback_mult))
			ball.bounce_off_hit(hit_pos, pre_vel, victim)
			spawn_hit_burst(hit_pos, pre_vel, dmg, spd, is_lethal)
			if victim.has_method("apply_knockback") and impulse.length_squared() > 0.01:
				victim.apply_knockback(impulse, {}, dmg, spd)
			victim.take_damage(dmg, ball.thrown_by, ball, impulse)
			match_stats.add_hit(ball.thrown_by, dmg, is_lethal)
			if victim == human:
				_rumble(clampf(dmg / 30.0, 0.25, 1.0) + (0.3 if is_lethal else 0.0), 0.28 if not is_lethal else 0.6)
			if _is_camera_near(victim):
				on_camera_event("hit", clampf(spd / 28.0, 0.4, 1.35), {"position": hit_pos})
			_update_hud()
			var hit_pitch := 0.78 if is_lethal else (0.86 if (dmg >= 26.0 or spd >= 26.0) else (1.06 if dmg <= 15.0 else -1.0))
			play_sfx("hit", hit_pitch, hit_pos)
			if is_lethal:
				play_sfx("ko")
			if victim.alive:
				_announce("-%d HP" % int(dmg), 0.5)
			if match_state == MatchState.PLAYING:
				_start_hitstop(hitstop_ticks, 3 if is_lethal else (1 if dmg >= 26.0 else (-1 if dmg <= 12.0 else 0)))
		_:
			pass


func _is_camera_near(victim: Node) -> bool:
	return victim == human or (distant_camera_events and human != null and is_instance_valid(human)
		and victim.global_position.distance_to(human.global_position) < 6.0)


func _on_ball_hit_legacy(victim: Node, ball: Node, hit_pos: Vector3) -> void:
	if victim.parry_timer > 0.0 and not victim.has_ball:
		victim.execute_parry(ball)
		return
	if victim.catch_timer > 0.0 and not victim.has_ball:
		if victim.catch_ball(ball):
			if _is_camera_near(victim):
				on_camera_event("catch", 0.7, {"position": victim.global_position})
			_update_hud()
			_announce("CATCH! +1 ESPECIAL", 0.6)
			_start_hitstop(hitstop_ticks)
			return
		return
	var hit_vel: Vector3 = ball.linear_velocity
	var dmg: float = ball.damage
	var spd: float = hit_vel.length()
	var is_lethal: bool = float(victim.hp) - dmg <= 0.0
	var impulse: Vector3 = _ball_impact_impulse(hit_vel, dmg, victim, ball.thrown_by)
	ball.bounce_off_hit(hit_pos, hit_vel, victim)
	spawn_hit_burst(hit_pos, hit_vel, dmg, spd, is_lethal)
	if victim.has_method("apply_knockback") and impulse.length_squared() > 0.01:
		victim.apply_knockback(impulse, {}, dmg, spd)
	victim.take_damage(dmg, ball.thrown_by, ball, impulse)
	match_stats.add_hit(ball.thrown_by, dmg, is_lethal)
	if victim == human:
		_rumble(clampf(dmg / 30.0, 0.25, 1.0) + (0.3 if is_lethal else 0.0), 0.28 if not is_lethal else 0.6)
	if _is_camera_near(victim):
		on_camera_event("hit", clampf(spd / 28.0, 0.4, 1.35), {"position": hit_pos})
	_update_hud()
	var hit_pitch := 0.78 if is_lethal else (0.86 if (dmg >= 26.0 or spd >= 26.0) else (1.06 if dmg <= 15.0 else -1.0))
	play_sfx("hit", hit_pitch, hit_pos)
	if is_lethal:
		play_sfx("ko")
	if victim.alive:
		_announce("-%d HP" % int(dmg), 0.5)
	if match_state == MatchState.PLAYING:
		_start_hitstop(hitstop_ticks, 3 if is_lethal else (1 if dmg >= 26.0 else (-1 if dmg <= 12.0 else 0)))

func _on_ball_bounced(_pos: Vector3, speed: float, _is_floor: bool) -> void:
	if match_state != MatchState.PLAYING:
		return
	play_sfx("bounce", clampf(0.82 + speed * 0.035, 0.85, 1.55), _pos)

func on_pass_received(receiver: Node, ball: Node) -> bool:
	if receiver == null or not is_instance_valid(receiver) or not receiver.alive:
		return false
	if receiver.receive_pass(ball):
		match_stats.add_pass(receiver)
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
	if is_equal_approx(h0, h1) and not sudden_death:
		_begin_sudden_death()
		return
	# empate persistente: derrota do jogador, como no modo de 1P do original
	var winner := 0 if h0 > h1 else 1
	_end_match(winner, "MORTE SÚBITA" if sudden_death else "TEMPO")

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
	play_sfx("final_whistle")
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
			_animate_panel_in(_result_panel, false)
			if result_stats:
				result_stats.visible_ratio = 0.0
				create_tween().tween_property(result_stats, "visible_ratio", 1.0, 1.1).set_delay(0.35)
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
		if reason == "MORTE SÚBITA":
			detail = "MORTE SÚBITA"
		result_sub.text = "%s\nHP INTERNO  %d × %d" % [detail, int(h0), int(h1)]
	var outcome: Dictionary = settings.report_result(winner_team == 0, _team_hp(0))
	if result_title and bool(outcome.champion):
		result_title.text = "CAMPEÃO!"
		result_title.add_theme_color_override("font_color", YELLOW)
	if result_again:
		if settings.is_tournament():
			if bool(outcome.champion):
				result_again.text = "NOVO TORNEIO"
			elif bool(outcome.advance):
				result_again.text = "PRÓXIMO RIVAL"
			else:
				result_again.text = "TENTAR DE NOVO"
		else:
			result_again.text = "JOGAR DE NOVO"
	if result_stats:
		var mvp_name: String = match_stats.mvp(0)
		var lines := PackedStringArray()
		lines.append("DANO  %d × %d   ·   ACERTOS  %d × %d   ·   CATCHES  %d × %d" % [
			int(match_stats.damage[0]), int(match_stats.damage[1]), match_stats.hits[0], match_stats.hits[1],
			match_stats.catches[0], match_stats.catches[1]])
		lines.append("TAPAS  %d × %d   ·   PASSES  %d × %d   ·   KOs  %d × %d" % [
			match_stats.parries[0], match_stats.parries[1], match_stats.passes[0], match_stats.passes[1],
			match_stats.kos[0], match_stats.kos[1]])
		if mvp_name != "":
			lines.append("MVP: %s (%d de dano)" % [mvp_name.replace("_", " "), int(match_stats.per_player_damage.get(mvp_name, 0.0))])
		if settings.is_tournament():
			lines.append("TORNEIO  %d vitórias · %d derrotas" % [settings.tournament_wins, settings.tournament_losses])
		result_stats.text = "\n".join(lines)
	_refresh_mode_info()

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
	var pos: Vector3 = base + Vector3(4.0, 3.6, 1.0)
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
		_apply_camera_orbit(delta)
		_update_camera_lab()
		return
	_update_camera_baseline(delta)
	_apply_camera_orbit(delta)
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

## ---- mira automatica -------------------------------------------------
func _enemy_candidates() -> Array:
	var out: Array = []
	if human == null or not is_instance_valid(human):
		return out
	var foe := 1 - int(human.team)
	for p in inner_team[foe]:
		if is_instance_valid(p) and p.alive:
			out.append(p)
	return out


func _target_score(p: Node) -> float:
	var to_p: Vector3 = p.global_position - human.global_position
	to_p.y = 0.0
	var dist := to_p.length()
	var fwd: Vector3 = -get_camera_movement_basis().z
	fwd.y = 0.0
	fwd = fwd.normalized()
	var align := 1.0
	if dist > 0.01:
		align = to_p.normalized().dot(fwd)
	var s := align * 2.0 - dist * 0.06
	if p.has_ball:
		s += 0.35
	return s


func _auto_aim_point(delta: float) -> Vector3:
	_target_retarget_t -= delta
	var cands := _enemy_candidates()
	if auto_target != null and (not is_instance_valid(auto_target) or not (auto_target in cands)):
		auto_target = null
		_target_locked = false
	if not _target_locked and (auto_target == null or _target_retarget_t <= 0.0):
		_target_retarget_t = 0.2
		var best: Node = null
		var best_s := -INF
		for p in cands:
			var s := _target_score(p) + (0.3 if p == auto_target else 0.0)
			if s > best_s:
				best_s = s
				best = p
		auto_target = best
	if auto_target == null:
		return _last_aim
	var tp: Vector3 = auto_target.global_position
	tp.x = clampf(tp.x, -COURT_HX + 0.8, COURT_HX - 0.8)
	tp.z = clampf(tp.z, -COURT_HZ + 0.8, COURT_HZ - 0.8)
	tp.y = 0.0
	_last_aim = tp
	return tp


## TAB: percorre os rivais da esquerda para a direita da tela; depois do ultimo volta ao automatico.
func _cycle_target() -> void:
	if match_state != MatchState.PLAYING or human == null or not is_instance_valid(human):
		return
	var cands := _enemy_candidates()
	if cands.is_empty():
		return
	var cam := camera
	cands.sort_custom(func(a, b) -> bool:
		var ax: float = cam.unproject_position(a.global_position).x if cam != null else a.global_position.z
		var bx: float = cam.unproject_position(b.global_position).x if cam != null else b.global_position.z
		return ax < bx)
	var idx := cands.find(auto_target) if _target_locked else -1
	if _target_locked and idx == cands.size() - 1:
		_target_locked = false
		_target_retarget_t = 0.0
		_announce("ALVO AUTOMÁTICO", 0.6)
	else:
		auto_target = cands[idx + 1]
		_target_locked = true
		_announce("ALVO TRAVADO", 0.6)
	play_sfx("ui_hover")


func _build_target_marker() -> void:
	_target_marker = Node3D.new()
	_target_marker.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	_target_marker_mat = StandardMaterial3D.new()
	_target_marker_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_target_marker_mat.albedo_color = YELLOW
	_target_marker_mat.no_depth_test = true
	_target_marker_mat.render_priority = 5
	var cone := MeshInstance3D.new()
	var cm := CylinderMesh.new()
	cm.top_radius = 0.3
	cm.bottom_radius = 0.0
	cm.height = 0.42
	cm.radial_segments = 4
	cm.rings = 1
	cone.mesh = cm
	cone.material_override = _target_marker_mat
	cone.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_target_marker.add_child(cone)
	_target_marker_label = Label3D.new()
	_target_marker_label.text = "ALVO"
	_target_marker_label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	_target_marker_label.no_depth_test = true
	_target_marker_label.pixel_size = 0.0075
	_target_marker_label.font_size = 40
	_target_marker_label.outline_size = 12
	_target_marker_label.outline_modulate = Color("#0a1014")
	_target_marker_label.modulate = YELLOW
	_target_marker_label.position = Vector3(0, 0.52, 0)
	_target_marker.add_child(_target_marker_label)
	add_child(_target_marker)
	_target_marker.visible = false


func _update_target_marker(_delta: float) -> void:
	if _target_marker == null:
		return
	var show := reticle != null and reticle.visible and auto_target != null and is_instance_valid(auto_target) and match_state == MatchState.PLAYING
	_target_marker.visible = show
	if not show:
		return
	var t := Time.get_ticks_msec() * 0.001
	var bob := 0.08 * sin(t * 5.0)
	_target_marker.global_position = auto_target.global_position + Vector3(0.0, 2.35 + bob, 0.0)
	_target_marker.rotation.y = t * 2.2
	var cam_d: float = camera.global_position.distance_to(_target_marker.global_position) if camera != null else 14.0
	var sc := clampf(cam_d / 12.0, 1.0, 2.6)
	_target_marker.scale = Vector3(sc, sc, sc)
	var col := Color("#ff7a3d") if _target_locked else YELLOW
	_target_marker_mat.albedo_color = col
	_target_marker_label.modulate = col
	_target_marker_label.text = "ALVO TRAVADO" if _target_locked else "ALVO"
	_target_marker_label.rotation.y = -_target_marker.rotation.y


## ---- camera controlada pelo mouse / analogico direito ------------------
func _update_pad_camera(delta: float) -> void:
	if match_state != MatchState.PLAYING:
		return
	var stick := Vector2(Input.get_joy_axis(0, JOY_AXIS_RIGHT_X), Input.get_joy_axis(0, JOY_AXIS_RIGHT_Y))
	if stick.length() < 0.25:
		return
	_cam_yaw_goal = clampf(_cam_yaw_goal - stick.x * 2.0 * delta, -CAM_YAW_LIMIT, CAM_YAW_LIMIT)
	_cam_pitch_goal = clampf(_cam_pitch_goal - stick.y * 1.2 * delta, CAM_PITCH_MIN, CAM_PITCH_MAX)


func _apply_camera_orbit(delta: float) -> void:
	if camera == null or match_state != MatchState.PLAYING:
		return
	var k := 1.0 - exp(-8.0 * delta)
	_cam_yaw = lerpf(_cam_yaw, _cam_yaw_goal, k)
	_cam_pitch = lerpf(_cam_pitch, _cam_pitch_goal, k)
	if absf(_cam_yaw) < 0.0004 and absf(_cam_pitch) < 0.0004:
		return
	var focus := _camera_focus()
	if focus == null or not is_instance_valid(focus):
		return
	var pivot: Vector3 = focus.global_position + Vector3(0.0, 1.05, 0.0)
	var xf := camera.global_transform
	var ry := Basis(Vector3.UP, _cam_yaw)
	xf.origin = pivot + ry * (xf.origin - pivot)
	xf.basis = ry * xf.basis
	var rp := Basis(xf.basis.x.normalized(), _cam_pitch)
	xf.origin = pivot + rp * (xf.origin - pivot)
	xf.basis = rp * xf.basis
	xf.origin.y = maxf(xf.origin.y, 0.9)
	xf.origin.x = clampf(xf.origin.x, -(COURT_HX + 9.0), COURT_HX + 9.0)
	xf.origin.z = clampf(xf.origin.z, -(COURT_HZ + 8.0), COURT_HZ + 8.0)
	camera.global_transform = xf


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
	b.mouse_entered.connect(func() -> void: play_sfx("ui_hover"))
	b.pressed.connect(func() -> void: play_sfx("ui_click"))
	return b

## Botao seletor: o estado marcado fica claramente destacado (verde + borda clara).
func _style_toggle(b: Button) -> void:
	b.add_theme_stylebox_override("pressed", _style(Color("#2a6f66"), TEAL_LIGHT, 2, 4))
	b.add_theme_stylebox_override("hover_pressed", _style(Color("#318377"), TEAL_LIGHT, 2, 4))
	b.add_theme_color_override("font_pressed_color", Color("#ffffff"))
	b.add_theme_color_override("font_hover_pressed_color", Color("#ffffff"))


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


## Lab de animacao/debug (F7, botao LAB no menu ou --anim-lab).
func toggle_anim_lab() -> void:
	if anim_lab != null and is_instance_valid(anim_lab):
		anim_lab.close()
		anim_lab = null
		return
	if menu_root != null:
		menu_root.visible = false
	anim_lab = AnimLabScript.new()
	anim_lab.game = self
	anim_lab.connect("closed", _on_anim_lab_closed)
	add_child(anim_lab)


func _on_anim_lab_closed() -> void:
	anim_lab = null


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
	cv.add_child(_label("WASD mover   ·   SHIFT correr   ·   MOUSE câmera   ·   mira automática   ·   LMB toque=arremesso / segurar=Força   ·   RMB pegar / finta (na carga)", 11, TEXT, HORIZONTAL_ALIGNMENT_CENTER, body_font))
	cv.add_child(_label("ESPAÇO pular · C esquiva · V estilo smear (Blink/Echo) · F tapa (1 MP) · Q passar · E especial · TAB trocar alvo · R trocar interno", 11, MUTED, HORIZONTAL_ALIGNMENT_CENTER, body_font))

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
	# Os anuncios centrais (VOLEIO!, PARRY!, FINTA!, RODADA - VAI!) ficam no LegacyHud escondido:
	# o criador mandou tira-los da tela. Nao reativar.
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
			name_labels[t][i].text = prefix + (("INTERNO %d" % (i + 1)) if t == 0 else ("%s %d" % [rival_label(), i + 1]))
			name_labels[t][i].add_theme_color_override("font_color",
				(YELLOW if t == 0 and p == human else (TEXT if alive else Color("#59656e"))))
	_update_time_label()
	_update_special()
	_update_ball_hint()

func _update_time_label() -> void:
	if timer_label == null:
		return
	var secs := int(ceil(maxf(0.0, time_left)))
	timer_label.text = ("MS %d:%02d" if sudden_death else "%d:%02d") % [secs / 60, secs % 60]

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
	_pop_label(announce_label)

## Entrada animada de painel: fade + escala com sobrepasso; no menu, as linhas entram escalonadas.
const MENU_TIPS := [
	"DICA · RMB no instante do impacto pega a bola (CATCH) e carrega o especial.",
	"DICA · Segure LMB para carregar o arremesso de Força; RMB durante a carga é uma finta.",
	"DICA · C esquiva e F aplica o TAPA: tempo certo vale mais que correr.",
	"DICA · Q passa para o aliado alinhado com a mira; externos recolhem bolas e passam de volta.",
	"DICA · Com 4 cargas e a bola na mão, E dispara o SUPER BALL STRIKE nos 3 rivais.",
	"DICA · No torneio cada rival tem fichas diferentes: STR, DEF, AGI e SAG mudam o jogo.",
	"DICA · Empate no tempo vai para MORTE SÚBITA: quem perder HP primeiro cai.",
	"DICA · Controle: analógico esquerdo move, direito gira a câmera, R3 troca alvo, A arremessa, X catch, B esquiva, Y passa.",
]


## Dicas do menu: trocam sozinhas com fade.
func _update_tip(delta: float) -> void:
	if _tip_label == null or not is_instance_valid(_tip_label):
		return
	_tip_timer -= delta
	if _tip_timer > 0.0:
		return
	_tip_timer = 5.5
	_tip_label.text = String(MENU_TIPS[_tip_index % MENU_TIPS.size()])
	_tip_index += 1
	_tip_label.modulate.a = 0.0
	create_tween().tween_property(_tip_label, "modulate:a", 1.0, 0.5)


func _animate_panel_in(panel: Control, stagger: bool) -> void:
	if panel == null or not is_instance_valid(panel) or not is_inside_tree():
		return
	panel.pivot_offset = panel.size * 0.5
	panel.modulate.a = 0.0
	panel.scale = Vector2(0.94, 0.94)
	var tw := create_tween().set_parallel(true).set_pause_mode(Tween.TWEEN_PAUSE_PROCESS)
	tw.tween_property(panel, "modulate:a", 1.0, 0.22)
	tw.tween_property(panel, "scale", Vector2.ONE, 0.32).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	if stagger:
		var box := panel.get_child(0).get_child(0) if panel.get_child_count() > 0 and panel.get_child(0).get_child_count() > 0 else null
		if box != null:
			var i := 0
			for c in box.get_children():
				if c is CanvasItem:
					c.modulate.a = 0.0
					tw.tween_property(c, "modulate:a", 1.0, 0.24).set_delay(0.05 + 0.022 * i)
					i += 1


## "Pop" de texto: escala maior que volta ao normal (anuncios, placares).
func _pop_label(label: Control) -> void:
	if label == null or not is_instance_valid(label):
		return
	label.pivot_offset = label.size * 0.5
	label.scale = Vector2(1.28, 1.28)
	var tw := create_tween().set_pause_mode(Tween.TWEEN_PAUSE_PROCESS)
	tw.tween_property(label, "scale", Vector2.ONE, 0.2).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)


## Camera panoramica lenta em volta da arena enquanto o menu esta aberto.
func _menu_orbit(delta: float) -> void:
	if camera == null or not is_instance_valid(camera):
		return
	_menu_orbit_t += delta * 0.11
	var r := 26.0
	var pos := Vector3(cos(_menu_orbit_t) * r, 34.0 + sin(_menu_orbit_t * 0.7) * 3.0, sin(_menu_orbit_t) * r * 0.8)
	camera.global_position = pos
	camera.look_at(Vector3(0.0, -1.0, 0.0), Vector3.UP)
	camera.fov = 52.0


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
	panel.custom_minimum_size = Vector2(790, 820)
	center.add_child(panel)
	_menu_panel = panel
	var margin := _margin(VBoxContainer.new(), 30)
	panel.add_child(margin)
	var v := margin.get_child(0) as VBoxContainer
	v.add_theme_constant_override("separation", 9)

	v.add_child(_label("PROTÓTIPO DE MECÂNICAS", 11, TEAL_LIGHT, HORIZONTAL_ALIGNMENT_CENTER, title_font))
	var title := _label("DODGEBALL", 62, TEAL_LIGHT, HORIZONTAL_ALIGNMENT_CENTER, title_font)
	v.add_child(title)
	v.add_child(_label("3 INTERNOS + 3 EXTERNOS  ·  HP  ·  CATCH  ·  ESPECIAL", 13, YELLOW, HORIZONTAL_ALIGNMENT_CENTER, title_font))
	v.add_child(_label("Mecânicas baseadas em Battle Dodgeball (SNES)", 11, MUTED, HORIZONTAL_ALIGNMENT_CENTER, body_font))
	_tip_label = _label("", 12, TEAL_LIGHT, HORIZONTAL_ALIGNMENT_CENTER, body_font)
	v.add_child(_tip_label)

	v.add_child(_label("PERSONAGEM", 10, TEAL_LIGHT, HORIZONTAL_ALIGNMENT_LEFT, title_font))
	var char_row := HBoxContainer.new()
	char_row.alignment = BoxContainer.ALIGNMENT_CENTER
	char_row.add_theme_constant_override("separation", 8)
	v.add_child(char_row)
	var char_group := ButtonGroup.new()
	_character_buttons.clear()
	for cid in PLAYER_CHARACTERS:
		var character_id := String(cid)
		var cfg: Dictionary = PLAYER_CHARACTERS[cid]
		var char_btn := _button(String(cfg.name), false)
		char_btn.toggle_mode = true
		char_btn.button_group = char_group
		_style_toggle(char_btn)
		char_btn.custom_minimum_size = Vector2(150, 34)
		char_btn.add_theme_font_size_override("font_size", 12)
		char_btn.button_pressed = character_id == human_character
		char_btn.toggled.connect(func(on: bool) -> void:
			if on:
				_select_human_character(character_id)
		)
		char_row.add_child(char_btn)
		_character_buttons[character_id] = char_btn
	_character_stats = _label("", 11, MUTED, HORIZONTAL_ALIGNMENT_CENTER, body_font)
	v.add_child(_character_stats)
	_refresh_character_stats()

	v.add_child(_label("PARTIDA", 10, TEAL_LIGHT, HORIZONTAL_ALIGNMENT_LEFT, title_font))
	_mode_buttons = _option_row(v, "MODO", MatchSettingsScript.MODES.map(func(m): return String(m.name)),
		0 if settings.mode == MatchSettingsScript.MODE_EXHIBITION else 1, func(i: int) -> void:
			settings.mode = String(MatchSettingsScript.MODES[i].id)
			settings.save()
			_refresh_mode_info())
	_diff_buttons = _option_row(v, "IA", MatchSettingsScript.DIFFICULTIES.map(func(d): return String(d.name)),
		settings.difficulty_index, func(i: int) -> void:
			settings.difficulty_index = i
			settings.save()
			_refresh_mode_info())
	_time_buttons = _option_row(v, "TEMPO", MatchSettingsScript.TIME_OPTIONS.map(func(s): return "%d:%02d" % [int(s) / 60, int(s) % 60]),
		settings.time_index, func(i: int) -> void:
			settings.time_index = i
			settings.save()
			_refresh_mode_info())
	_option_row(v, "ARENA", ArenaThemesScript.names(), settings.arena_index, func(i: int) -> void:
		settings.arena_index = i
		settings.save()
		set_arena(i))
	_option_row(v, "BOLA", BallPresetsScript.names(), settings.ball_index, func(i: int) -> void:
		settings.ball_index = i
		settings.save()
		if options_menu != null:
			options_menu.apply_ball_preset(BallPresetsScript.PRESETS[i].colors))
	_mode_info = _label("", 12, YELLOW, HORIZONTAL_ALIGNMENT_CENTER, body_font)
	v.add_child(_mode_info)
	_refresh_mode_info()

	var rules := VBoxContainer.new()
	rules.add_theme_constant_override("separation", 3)
	var rule_lines := [
		"Cada time tem 3 internos (com HP) e 3 externos de apoio nas laterais.",
		"Zere o HP dos 3 internos rivais. No tempo, vence quem tiver mais HP; empate vai para MORTE SÚBITA.",
		"RMB no timing certo = CATCH: anula o dano, pega a bola e ganha 1 carga de especial.",
		"Com 4 cargas e a bola na mão, E dispara o SUPER BALL STRIKE nos 3 internos rivais.",
		"TAB troca o interno controlado. Os externos recolhem bolas e passam ou atacam.",
		"2 bolas em jogo. Torneio: vença os 5 times para ser campeão."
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
	menu_play_button.pressed.connect(_on_play_pressed)
	buttons.add_child(menu_play_button)
	var options_btn := _button("OPÇÕES", false)
	options_btn.pressed.connect(open_options)
	buttons.add_child(options_btn)
	var lab_btn := _button("LAB (F7)", false)
	lab_btn.pressed.connect(toggle_anim_lab)
	buttons.add_child(lab_btn)
	var quit := _button("SAIR", false)
	quit.pressed.connect(func(): get_tree().quit())
	buttons.add_child(quit)

func _select_human_character(character_id: String) -> void:
	if not PLAYER_CHARACTERS.has(character_id):
		return
	human_character = character_id
	settings.character = character_id
	settings.save()
	_apply_human_character()
	_refresh_character_stats()


func _apply_human_character() -> void:
	if human == null or not is_instance_valid(human):
		return
	var cfg: Dictionary = PLAYER_CHARACTERS.get(human_character, PLAYER_CHARACTERS["block"])
	human.set_character_visual(String(cfg.model))
	set_character_profile(human.name, String(cfg.profile))
	# O mummy e unico: se o humano escolhe o mummy, o rival vira bloco;
	# nas outras escolhas o rival volta a ser o mummy.
	var rival = inner_team[1][0] if inner_team.size() > 1 and inner_team[1].size() > 0 else null
	if rival != null and is_instance_valid(rival):
		var rival_model := "block" if String(cfg.model) == "mummy" else "mummy"
		rival.set_character_visual(rival_model)
		set_character_profile(rival.name, "balanced" if rival_model == "block" else "duelist")


func _refresh_character_stats() -> void:
	if _character_stats == null:
		return
	var cfg: Dictionary = PLAYER_CHARACTERS.get(human_character, PLAYER_CHARACTERS["block"])
	var profile = STATS_PROFILES.get(String(cfg.profile), PROFILE_BALANCED)
	var hp: int = StatsRules.max_hp(int(profile.defense))
	var run: float = StatsRules.run_speed(int(profile.agility))
	var provisional := " (provisório)" if human_character in ["badboon", "ronin"] else ""
	_character_stats.text = "%s%s  ·  STR %d  DEF %d  AGI %d  SAG %d  ·  HP %d  ·  corrida %.1f m/s" % [
		String(profile.display_name), provisional,
		int(profile.strength), int(profile.defense), int(profile.agility), int(profile.sagacity),
		hp, run]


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
	panel.custom_minimum_size = Vector2(680, 440)
	center.add_child(panel)
	_result_panel = panel
	var m := _margin(VBoxContainer.new(), 30)
	panel.add_child(m)
	var v := m.get_child(0) as VBoxContainer
	v.add_theme_constant_override("separation", 14)
	v.alignment = BoxContainer.ALIGNMENT_CENTER
	result_title = _label("VITÓRIA!", 54, TEAL_LIGHT, HORIZONTAL_ALIGNMENT_CENTER, title_font)
	v.add_child(result_title)
	result_sub = _label("", 15, TEXT, HORIZONTAL_ALIGNMENT_CENTER, body_font)
	v.add_child(result_sub)
	result_stats = _label("", 12, MUTED, HORIZONTAL_ALIGNMENT_CENTER, body_font)
	result_stats.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	v.add_child(result_stats)
	var buttons := HBoxContainer.new()
	buttons.alignment = BoxContainer.ALIGNMENT_CENTER
	buttons.add_theme_constant_override("separation", 12)
	v.add_child(buttons)
	var again := _button("JOGAR DE NOVO", true)
	again.pressed.connect(start_match)
	buttons.add_child(again)
	result_again = again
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
	_pause_panel = panel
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
	var restart_btn := _button("REINICIAR", false)
	restart_btn.pressed.connect(func(): start_match())
	buttons.add_child(restart_btn)
	var options_btn := _button("OPÇÕES", false)
	options_btn.pressed.connect(open_options)
	buttons.add_child(options_btn)
	var lab_btn := _button("LAB (F7)", false)
	lab_btn.pressed.connect(toggle_anim_lab)
	buttons.add_child(lab_btn)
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
	if _sfx_bank == null:
		_sfx_bank = SfxBankScript.new()
		_sfx_bank.name = "SfxBank"
		add_child(_sfx_bank)
		_sfx_bank.build_defaults()

func play_sfx(sfx_name: String, pitch: float = -1.0, pos = null) -> void:
	if _sfx_bank != null:
		_sfx_bank.play(sfx_name, pitch, pos, audio)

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
	var had_file := FileAccess.file_exists(_UserPaths.resolve("user://dodgeball_options.cfg"))
	if had_file:
		original = FileAccess.get_file_as_bytes(_UserPaths.resolve("user://dodgeball_options.cfg"))
	var seed_cfg := ConfigFile.new()
	seed_cfg.load(_UserPaths.resolve("user://dodgeball_options.cfg"))
	seed_cfg.set_value("concurrent_test", "sentinel", "preservar")
	seed_cfg.save(_UserPaths.resolve("user://dodgeball_options.cfg"))
	options_menu.debug_apply_filter("signal", {"strength": 0.42, "detail": 7.25, "grain": 0.11, "tone": 0.87})
	options_menu._dirty = true
	var saved: bool = options_menu._save_config()
	check.call(saved, "save_ok")
	var reread := ConfigFile.new()
	check.call(reread.load(_UserPaths.resolve("user://dodgeball_options.cfg")) == OK, "reload_ok")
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
	bad_cfg.load(_UserPaths.resolve("user://dodgeball_options.cfg"))
	bad_cfg.set_value("filters", "active", "cel")
	bad_cfg.set_value("filter_print", "detail", "abc")
	bad_cfg.set_value("filter_signal", "strength", 99.0)
	bad_cfg.save(_UserPaths.resolve("user://dodgeball_options.cfg"))
	options_menu._load_config()
	check.call(options_menu._filter_active_id == "", "load_id_invalido_desativa")
	check.call(is_equal_approx(float(options_menu._filter_params["print"]["detail"]), 5.2), "load_tipo_invalido_default")
	check.call(is_equal_approx(float(options_menu._filter_params["signal"]["strength"]), 1.0), "load_limite_clamp")
	options_menu.debug_apply_filter("scan")
	options_menu._dirty = true
	options_menu.close(true)
	var close_cfg := ConfigFile.new()
	check.call(close_cfg.load(_UserPaths.resolve("user://dodgeball_options.cfg")) == OK, "close_salva_cfg")
	check.call(String(close_cfg.get_value("filters", "active", "")) == "scan", "close_persiste_ativo")
	if had_file:
		var f := FileAccess.open(_UserPaths.resolve("user://dodgeball_options.cfg"), FileAccess.WRITE)
		if f != null:
			f.store_buffer(original)
			f.close()
	else:
		DirAccess.remove_absolute(ProjectSettings.globalize_path(_UserPaths.resolve("user://dodgeball_options.cfg")))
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

var _debug_tools: RefCounted = null


## Ferramentas de debug/teste vivem em scripts/debug/main_debug_tools.gd (carregadas sob demanda).
func _dbg() -> RefCounted:
	if _debug_tools == null:
		_debug_tools = load("res://scripts/debug/main_debug_tools.gd").new(self)
	return _debug_tools


func _handle_cmdline() -> void:
	await _dbg()._handle_cmdline()


func _send_key(code: int, pressed: bool) -> void:
	_dbg()._send_key(code, pressed)


func _send_mouse_click() -> void:
	_dbg()._send_mouse_click()
