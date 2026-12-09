class_name HudController
extends Control

## Owns the HUD lifecycle: shared snapshots, semantic events, animation state,
## theme switching and persistence. It is a full-rect, mouse-ignore Control
## child of the existing CanvasLayer 10 root (hud_root).

const PROFILE_PATHS := [
	"res://hud/profiles/panel_break.tres",
	"res://hud/profiles/print_league.tres",
	"res://hud/profiles/hyper_ink.tres",
]
const SAVE_PATH := "user://dodgeball_options.cfg"
const LEGACY_SAVE_PATH := "user://hud_settings.cfg"
const POLL_INTERVAL := 0.05

var game: Node = null
var adapter: HudDataAdapter = null

var profile: HudThemeProfile = null
var profiles: Array[HudThemeProfile] = []
var profile_by_id: Dictionary = {}
var theme_id: String = "panel"
var persist_enabled := true

var view_host: Control = null
var view: HudThemeView = null

var snapshot: Dictionary = {}
var hp_display: Array = [[100.0, 100.0, 100.0], [100.0, 100.0, 100.0]]
var _hp_target: Array = [[-1.0, -1.0, -1.0], [-1.0, -1.0, -1.0]]
var _hp_from: Array = [[100.0, 100.0, 100.0], [100.0, 100.0, 100.0]]
var _hp_to: Array = [[100.0, 100.0, 100.0], [100.0, 100.0, 100.0]]
var _hp_t: Array = [[1.0, 1.0, 1.0], [1.0, 1.0, 1.0]]
var _hp_active: Array = [[false, false, false], [false, false, false]]

var context: Dictionary = {}
var context_override: Dictionary = {}
var _clash_session = null
var announce: Dictionary = {"text": "", "sub": "", "remaining": 0.0, "alpha": 0.0, "duration": 1.3}
var pulse_t := 0.0

var paused := false
var animation_paused := false
var preview_mode := false
var handle_hotkeys := true
var last_seq := -1
var _last_match_id := -1
var _urgent_match := -1
var _low_last: Dictionary = {}

var _poll_accum := 0.0
var _needs_draw := true
var _legacy_visible := false
var _last_context_ready := false
var _special_guard_msec := 0
var debug_process_usec := 0
var debug_process_frames := 0


func _ready() -> void:
	name = "HudController"
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	process_mode = Node.PROCESS_MODE_ALWAYS
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	view_host = Control.new()
	view_host.name = "ViewHost"
	view_host.mouse_filter = Control.MOUSE_FILTER_IGNORE
	view_host.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	view_host.process_mode = Node.PROCESS_MODE_ALWAYS
	add_child(view_host)

	_load_profiles()
	theme_id = _load_saved_theme()
	if game != null:
		bind_game(game)
	_install_theme(theme_id, false)
	set_process(true)


func bind_game(p_game: Node) -> void:
	game = p_game
	adapter = HudDataAdapter.new(game)
	var bus: Node = game.get("hud_events") if game != null else null
	if bus != null and bus.has_signal("occurred") and not bus.occurred.is_connected(_on_event):
		bus.occurred.connect(_on_event)
	snapshot = adapter.build_snapshot()
	_last_match_id = int(snapshot.get("match_id", -1))
	_sync_hp_targets(true)
	context = _context_for(snapshot)
	_render(true)


func _load_profiles() -> void:
	profiles.clear()
	profile_by_id.clear()
	for path in PROFILE_PATHS:
		if not ResourceLoader.exists(path):
			push_warning("HudController: missing profile " + path)
			continue
		var p := load(path) as HudThemeProfile
		if p == null or not p.is_valid():
			push_warning("HudController: invalid profile " + path)
			continue
		profiles.append(p)
		profile_by_id[String(p.id)] = p
	if profiles.is_empty():
		push_error("HudController: no valid HUD profiles")


func _load_saved_theme() -> String:
	var cfg := ConfigFile.new()
	if cfg.load(SAVE_PATH) == OK:
		var saved := String(cfg.get_value("hud", "theme", "panel"))
		if profile_by_id.has(saved):
			return saved
	# Migration from the first HUD persistence file, if it exists.
	var legacy := ConfigFile.new()
	if legacy.load(LEGACY_SAVE_PATH) == OK:
		var old := String(legacy.get_value("hud", "theme", "panel"))
		if profile_by_id.has(old):
			var migrated := ConfigFile.new()
			migrated.load(SAVE_PATH)
			migrated.set_value("hud", "theme", old)
			migrated.save(SAVE_PATH)
			return old
	if profile_by_id.has("panel"):
		return "panel"
	if not profiles.is_empty():
		return String(profiles[0].id)
	return "panel"


func _save_theme() -> void:
	if not persist_enabled:
		return
	var cfg := ConfigFile.new()
	cfg.load(SAVE_PATH)
	cfg.set_value("hud", "theme", theme_id)
	var err := cfg.save(SAVE_PATH)
	if err != OK:
		push_warning("HudController: could not save theme preference (%d)" % err)


func apply_theme(id: String, persist: bool = true) -> void:
	if id == "legacy":
		_show_legacy(true)
		return
	if not profile_by_id.has(id):
		return
	_show_legacy(false)
	if id == theme_id and view != null:
		return
	theme_id = id
	persist_enabled = persist
	_install_theme(id, persist)
	persist_enabled = true


func cycle_theme() -> void:
	if profiles.is_empty():
		return
	var ids: Array[String] = []
	for p in profiles:
		ids.append(String(p.id))
	var idx := ids.find(theme_id)
	idx = (idx + 1) % ids.size()
	apply_theme(ids[idx], true)


func theme_ids() -> Array[String]:
	var ids: Array[String] = []
	for p in profiles:
		ids.append(String(p.id))
	return ids


func _install_theme(id: String, persist: bool) -> void:
	if not profile_by_id.has(id):
		return
	var next_profile: HudThemeProfile = profile_by_id[id]
	var scene := next_profile.view_scene
	if scene == null:
		push_error("HudController: profile %s has no view scene" % id)
		return
	var next_view := scene.instantiate() as HudThemeView
	if next_view == null:
		push_error("HudController: view scene for %s is not a HudThemeView" % id)
		return
	next_view.setup(next_profile)
	view_host.add_child(next_view)
	next_view.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	if view != null:
		view.visible = false
		view.queue_free()
	view = next_view
	profile = next_profile
	theme_id = id
	apply_visibility_from_state()
	_sync_external_theme_menu()
	_render(true)
	if persist:
		_save_theme()


func _sync_external_theme_menu() -> void:
	if game == null or not is_instance_valid(game):
		return
	var options: Node = game.get("options_menu")
	if options == null or not is_instance_valid(options):
		return
	if options.has_method("sync_hud_theme"):
		options.call("sync_hud_theme", theme_id)
		return
	# Runtime fallback for the concurrently developed options menu: keep its
	# in-memory HUD selection and dropdown aligned with the controller so a
	# later "save options" cannot overwrite the F5 choice with a stale value.
	if options.get("_hud_theme") != null:
		options.set("_hud_theme", theme_id)
	var option := options.get("_hud_option") as OptionButton
	if option != null:
		var ids := ["panel", "zine", "hyper"]
		var index := ids.find(theme_id)
		if index >= 0:
			option.select(index)


func _show_legacy(value: bool) -> void:
	_legacy_visible = value
	var legacy: Control = null
	if game != null:
		legacy = game.get("legacy_hud_root") as Control
	if legacy != null:
		legacy.visible = value
	if value:
		view_host.visible = false
	else:
		apply_visibility_from_state()


func _process(delta: float) -> void:
	var started := Time.get_ticks_usec()
	if not preview_mode:
		if adapter == null and game != null:
			adapter = HudDataAdapter.new(game)
		if adapter != null:
			_poll_accum += delta
			if _poll_accum >= POLL_INTERVAL:
				_poll_accum = 0.0
				_poll_snapshot()
	var changed := _advance(delta)
	if changed or _needs_draw:
		_render(false)
		_needs_draw = false
	debug_process_usec += Time.get_ticks_usec() - started
	debug_process_frames += 1


func _poll_snapshot() -> void:
	if adapter == null:
		return
	var next := adapter.build_snapshot()
	if String(next.get("state_key", "")) == String(snapshot.get("state_key", "")):
		return
	_apply_snapshot(next)


func refresh_now() -> void:
	if preview_mode or adapter == null:
		return
	_poll_snapshot()
	context = _context_for(snapshot)
	apply_visibility_from_state()
	_needs_draw = true
	_render(true)


func apply_visibility_from_state() -> void:
	var state := String(snapshot.get("state", "MENU"))
	if view_host != null:
		view_host.visible = state == "PLAYING" or state == "PAUSED"


func _apply_snapshot(next: Dictionary) -> void:
	var previous := snapshot
	var previous_match := int(previous.get("match_id", -1))
	var next_match := int(next.get("match_id", -1))
	snapshot = next
	paused = bool(next.get("paused", false))

	if next_match != previous_match:
		_reset_presentation_state()

	_sync_hp_targets(false)
	context = _context_for(snapshot)
	_detect_presentation_events(previous, next)

	var state := String(next.get("state", "MENU"))
	view_host.visible = state == "PLAYING" or state == "PAUSED"
	if state == "RESULT" or state == "MENU":
		_clear_announce()
		context_override = {}
	elif state == "PAUSED":
		context_override = {}
	_needs_draw = true


func _reset_presentation_state() -> void:
	last_seq = -1
	_urgent_match = -1
	_low_last.clear()
	_clear_announce()
	context_override = {}
	pulse_t = 0.0
	_special_guard_msec = 0


func _sync_hp_targets(immediate: bool) -> void:
	for team in range(2):
		for index in range(3):
			var entry := _inner_entry(snapshot, team, index)
			var target := float(entry.get("hp", 0.0)) if bool(entry.get("present", false)) and bool(entry.get("alive", false)) else 0.0
			if immediate or _hp_target[team][index] < 0.0:
				hp_display[team][index] = target
				_hp_target[team][index] = target
				_hp_from[team][index] = target
				_hp_to[team][index] = target
				_hp_t[team][index] = 1.0
				_hp_active[team][index] = false
				continue
			if absf(target - float(_hp_target[team][index])) > 0.001:
				_hp_target[team][index] = target
				_hp_from[team][index] = float(hp_display[team][index])
				_hp_to[team][index] = target
				_hp_t[team][index] = 0.0
				_hp_active[team][index] = true
				if paused:
					hp_display[team][index] = target
					_hp_t[team][index] = 1.0
					_hp_active[team][index] = false


func _advance(delta: float) -> bool:
	if paused or animation_paused:
		return false
	var changed := false
	var hp_duration := profile.anim("hp_duration", 0.3) if profile != null else 0.3
	for team in range(2):
		for index in range(3):
			if not bool(_hp_active[team][index]):
				continue
			_hp_t[team][index] = minf(1.0, float(_hp_t[team][index]) + delta / maxf(hp_duration, 0.001))
			var t: float = _hp_t[team][index]
			var eased := HudPaint.ease_css(t, profile.anim_curve("hp_ease"))
			hp_display[team][index] = lerpf(float(_hp_from[team][index]), float(_hp_to[team][index]), eased)
			if t >= 1.0:
				hp_display[team][index] = float(_hp_to[team][index])
				_hp_active[team][index] = false
			changed = true

	var fade := profile.anim("announce_fade", 0.12) if profile != null else 0.12
	var duration := float(announce.get("duration", 1.3))
	var remaining := float(announce.get("remaining", 0.0))
	if remaining > 0.0:
		remaining = maxf(0.0, remaining - delta)
		announce["remaining"] = remaining
	var target_alpha := 1.0 if remaining > 0.0 else 0.0
	var alpha := float(announce.get("alpha", 0.0))
	if not is_equal_approx(alpha, target_alpha):
		alpha = move_toward(alpha, target_alpha, delta / maxf(fade, 0.001))
		announce["alpha"] = alpha
		changed = true
	if remaining <= 0.0 and alpha <= 0.0 and not String(announce.get("text", "")).is_empty():
		_clear_announce()
		changed = true

	if not context_override.is_empty():
		var rem := float(context_override.get("remaining", 0.0))
		var is_clash := str(context_override.get("kind", "")) == "clash"
		if is_clash and _clash_session != null and is_instance_valid(_clash_session) and not _clash_session.ended:
			# Relógio autoritativo do clash: para durante o hitstop.
			rem = maxf(0.0, float(_clash_session.time_left()))
			context_override["remaining"] = rem
		elif rem > 0.0:
			rem = maxf(0.0, rem - delta)
			context_override["remaining"] = rem
		if rem > 0.0 or is_clash:
			if is_clash:
				context_override["sub"] = "PRESSÃO EM EQUILÍBRIO · %.2f s" % rem
			changed = true
		if rem <= 0.0:
			context_override = {}
			context = _context_for(snapshot)

	var ready := bool(context.get("ready", false))
	if ready:
		var period := profile.anim("pulse_period", 1.0) if profile != null else 1.0
		var low := profile.anim("pulse_low", 0.75) if profile != null else 0.75
		var before := HudPaint.step_pulse(pulse_t, period, low)
		pulse_t += delta
		if not is_equal_approx(before, HudPaint.step_pulse(pulse_t, period, low)):
			changed = true
	if ready != _last_context_ready:
		if ready:
			pulse_t = 0.0
		_last_context_ready = ready
		changed = true
	return changed


func _render(_force: bool) -> void:
	if view == null:
		return
	var pulse_alpha := HudPaint.step_pulse(pulse_t, profile.anim("pulse_period", 1.0), profile.anim("pulse_low", 0.75)) if bool(context.get("ready", false)) else 1.0
	var state := {
		"snapshot": snapshot,
		"hp_display": hp_display,
		"context": _active_context(),
		"announcement": announce,
		"pulse_alpha": pulse_alpha,
		"paused": paused,
	}
	view.render(state)


func _active_context() -> Dictionary:
	if not context_override.is_empty():
		var merged := context.duplicate(true)
		for key in context_override.keys():
			merged[key] = context_override[key]
		return merged
	return context


func _context_for(snap: Dictionary) -> Dictionary:
	var state := String(snap.get("state", "MENU"))
	if state == "PAUSED":
		return _ctx("pause", "PAUSA", "PAUSADO", "ESC retomar", "JOGO PAUSADO", false)
	if state == "MENU" or state == "RESULT":
		return _ctx("hidden", "", "", "", "", false)

	var controlled_id := String(snap.get("controlled_id", ""))
	var entry: Dictionary = _entry_by_id(snap, controlled_id)
	if entry.is_empty():
		var observed_id := String(snap.get("observed_id", ""))
		var observed_entry: Dictionary = _entry_by_id(snap, observed_id)
		if not observed_entry.is_empty():
			return _ctx("observed", "IA vs IA", "OBSERVANDO", "SEM CONTROLE 1P", "MODO AUTOMÁTICO", false)
		return _ctx("none", "SEM CONTROLE", "AGUARDE", "NENHUM INTERNO", "SEM PERSONAGEM", false)

	var special := int(entry.get("special", 0))
	var has_ball := bool(entry.get("has_ball", false))
	var throw_phase := int(entry.get("throw_phase", 0))
	var parry_cd := float(entry.get("parry_cd", 0.0))
	var balls: Dictionary = snap.get("balls", {})
	var pickable := int(balls.get("pickable", 0))
	var flying := int(balls.get("flying", 0))
	var ground := int(balls.get("ground", 0))

	if throw_phase == 1:
		return _ctx("preparing", "ARREMESSO", "PREPARANDO...", "MOUSE mira", "ARREMESSO PREPARADO", false)
	if special >= 4 and has_ball:
		return _ctx("special_ready", "ESPECIAL CARREGADO", "E · ESPECIAL", "LMB ataque · Q passe", "4/4 · ESPECIAL PRONTO", true)
	if special >= 4 and not has_ball:
		var notice := "4/4 · PEGUE UMA BOLA" if pickable > 0 else "4/4 · SEM BOLA LIVRE"
		return _ctx("special_no_ball", "ESPECIAL CARREGADO", "PEGUE A BOLA", "RMB captura", notice, false)
	if has_ball:
		return _ctx("has_ball", "POSSE DA BOLA", "ARREMESSE!", "LMB ataque · Q passe", "BOLA NA MÃO", false)
	if parry_cd > 0.0 and special > 0:
		return _ctx("parry_cooldown", "TAPA / PARRY", "COOLDOWN", "F · %.1fs" % parry_cd, "AGUARDE TAPA", false)
	if bool(snap.get("parry_ready", false)) and special > 0 and parry_cd <= 0.0:
		return _ctx("parry_ready", "TAPA / PARRY", "REBATA!", "F · 1 carga", "TAPA PRONTO", false)
	if pickable > 0:
		return _ctx("no_ball", "SEM POSSE", "PEGUE A BOLA", "RMB captura · F tapa", "BOLA LIVRE", false)
	if flying > 0:
		return _ctx("no_ball", "SEM POSSE", "PEGUE A BOLA", "RMB captura · F tapa", "BOLA EM VOO", false)
	if ground > 0:
		return _ctx("no_ball", "SEM POSSE", "PEGUE A BOLA", "RMB captura · F tapa", "BOLA EM REPOSIÇÃO", false)
	return _ctx("no_ball", "SEM POSSE", "AGUARDE", "RMB captura · F tapa", "SEM BOLA EM CAMPO", false)


func _ctx(kind: String, label: String, big: String, sub: String, notice: String, ready: bool) -> Dictionary:
	return {
		"kind": kind,
		"label": label,
		"big": big,
		"sub": sub,
		"notice": notice,
		"ready": ready,
	}


func _detect_presentation_events(previous: Dictionary, next: Dictionary) -> void:
	if String(next.get("state", "")) != "PLAYING":
		return
	var controlled := String(next.get("controlled_id", ""))
	var prev_controlled := String(previous.get("controlled_id", ""))
	if controlled != "" and controlled == prev_controlled:
		var before := _entry_by_id(previous, controlled)
		var after := _entry_by_id(next, controlled)
		if not before.is_empty() and not after.is_empty() and bool(after.get("alive", false)):
			var was_low := float(before.get("hp_ratio", 0.0)) <= 0.25
			var is_low := float(after.get("hp_ratio", 0.0)) <= 0.25
			if not was_low and is_low:
				_show_announce("DANGER!", "HP CRÍTICO")
	var match_id := int(next.get("match_id", -1))
	if match_id != _urgent_match and bool(next.get("time_critical", false)):
		_urgent_match = match_id
		_show_announce("FINAL %d!" % int(next.get("time_ceil", 0)), "MAIS HP INTERNO VENCE")


func _on_event(event: HudEvent) -> void:
	if event == null:
		return
	if preview_mode:
		return
	if adapter != null and str(snapshot.get("match_id", "")) != str(event.match_id):
		_poll_snapshot()
	if int(event.match_id) != int(snapshot.get("match_id", -1)):
		return
	if event.seq <= last_seq:
		return
	last_seq = event.seq
	_poll_snapshot()

	match event.kind:
		HudEvent.Kind.MATCH_STARTED:
			_reset_presentation_state()
			context = _context_for(snapshot)
		HudEvent.Kind.MATCH_ENDED:
			_clear_announce()
			context_override = {}
			view_host.visible = false
		HudEvent.Kind.CAPTURE_ATTEMPTED:
			pass
		HudEvent.Kind.CAPTURE_CONFIRMED:
			if _is_relevant(event):
				_show_announce("CATCH!", "CAPTURA · ESPECIAL %d/4" % event.charges_after)
		HudEvent.Kind.CAPTURE_REJECTED:
			if _is_relevant(event):
				_show_announce("MISS!", "CAPTURA PERDIDA")
		HudEvent.Kind.PARRY_ATTEMPTED:
			if _is_relevant(event):
				_handle_parry_attempt(event)
		HudEvent.Kind.PARRY_CONTACT:
			if _is_relevant(event):
				_show_announce("PARRY!", "REBATEU · −1 CARGA")
				_set_context_override("TAPA / PARRY", "REBATA!", "F · 1 carga", "CONTATO CONFIRMADO", 1.3)
		HudEvent.Kind.BLOCK_CONFIRMED:
			if _is_relevant(event):
				var block_hp := maxi(0, int(round(float(event.amount))))
				_show_announce("BLOCK!", "−%d HP · %s" % [block_hp, _display_name(event.team, event.index)])
				_set_context_override("BLOQUEIO", "BLOQUE!", "DEF reduz o dano", "BLOQUEIO CONFIRMADO", 1.1)
		HudEvent.Kind.THROW_PREPARED:
			if _is_relevant(event):
				_set_context_override("ARREMESSO", "PREPARANDO...", "MOUSE mira", "ARREMESSO PREPARADO", 0.35)
		HudEvent.Kind.THROW_RELEASED, HudEvent.Kind.VOLLEY_RELEASED:
			if _is_relevant(event):
				_set_context_override("ARREMESSO", "BOLA EM VOO", "MOUSE mira", "ATAQUE LANÇADO", 1.3)
		HudEvent.Kind.PASS_LAUNCHED:
			pass
		HudEvent.Kind.PASS_RECEIVED:
			if _is_relevant(event):
				_show_announce("PASSE!", "RECEBIDO · %s" % _display_name(event.team, event.index))
		HudEvent.Kind.PASS_REJECTED:
			if _is_relevant(event):
				_show_announce("PASSE PERDIDO", "RECEPÇÃO FALHOU")
		HudEvent.Kind.DAMAGE_APPLIED:
			if Time.get_ticks_msec() >= _special_guard_msec:
				var applied := maxi(0, int(round(event.hp_before - event.hp_after)))
				_show_announce("SMACK!", "−%d HP · %s" % [applied, _display_name(event.team, event.index)])
		HudEvent.Kind.KNOCKOUT:
			var sub := "CONTROLE TRANSFERIDO" if event.is_human else "%s NOCAUTEADO" % _display_name(event.team, event.index)
			_show_announce("K.O.!", sub)
		HudEvent.Kind.SPECIAL_USED:
			_special_guard_msec = Time.get_ticks_msec() + 450
			_show_announce("SUPER BALL STRIKE!", "%d ALVOS · −25 HP" % event.value)
		HudEvent.Kind.CONTROL_CHANGED:
			if event.value == 1 and event.reason == "manual":
				_show_announce("TROCA!", "CONTROLE · %s" % _display_name(event.team, event.index))
		HudEvent.Kind.CLASH_STARTED:
			_clash_session = _find_clash_session(int(event.value))
			_show_announce("CLASH!", "PRESSÃO EM EQUILÍBRIO")
			announce["remaining"] = 0.44
			announce["duration"] = 0.44
			_set_context_override("BOLAS EM CHOQUE", "CLASH!", "PRESSÃO EM EQUILÍBRIO · 1.00 s",
				"CHOQUE EM CURSO", 1.0, "clash")
		HudEvent.Kind.CLASH_ENDED:
			_clash_session = null
			if not context_override.is_empty() and str(context_override.get("kind", "")) == "clash":
				context_override = {}
	context = _context_for(snapshot)
	_needs_draw = true
	_render(true)


func _handle_parry_attempt(event: HudEvent) -> void:
	if event.value == 1:
		_show_announce("PARRY!", "TAPA ATIVO · −%d CARGA" % maxi(1, event.charges_before - event.charges_after))
		_set_context_override("TAPA / PARRY", "REBATA!", "F · 1 carga", "TAPA ATIVO", 0.7)
	else:
		context_override = {}
		match event.reason:
			"no_charge":
				_show_announce("SEM MP!", "TAPA INDISPONÍVEL")
			"cooldown":
				_show_announce("TAPA!", "EM COOLDOWN")
			"has_ball":
				_show_announce("TAPA!", "COM A BOLA NA MÃO")


func _show_announce(text: String, sub: String) -> void:
	announce["text"] = text
	announce["sub"] = sub
	announce["remaining"] = profile.anim("announce_duration", 1.3) if profile != null else 1.3
	announce["duration"] = announce["remaining"]
	if float(announce.get("alpha", 0.0)) <= 0.0:
		announce["alpha"] = 0.0
	_needs_draw = true


func _clear_announce() -> void:
	announce["text"] = ""
	announce["sub"] = ""
	announce["remaining"] = 0.0
	announce["alpha"] = 0.0
	_needs_draw = true


func _set_context_override(label: String, big: String, sub: String, notice: String, remaining: float, kind: String = "event") -> void:
	context_override = {
		"kind": kind,
		"label": label,
		"big": big,
		"sub": sub,
		"notice": notice,
		"ready": false,
		"remaining": remaining,
	}
	_needs_draw = true


func _find_clash_session(id: int):
	if game == null or id <= 0:
		return null
	var director = game.get("power_clash_director")
	if director == null or not is_instance_valid(director):
		return null
	for s in director.get("sessions"):
		if is_instance_valid(s) and int(s.id) == id:
			return s
	return null


func _is_relevant(event: HudEvent) -> bool:
	if event.is_human:
		return true
	var controlled := String(snapshot.get("controlled_id", ""))
	if controlled.is_empty() and String(event.player_id) == String(snapshot.get("observed_id", "")):
		return true
	return false


func _entry_by_id(snap: Dictionary, id: String) -> Dictionary:
	if id.is_empty():
		return {}
	for entry in snap.get("players", []):
		if String(entry.get("id", "")) == id:
			return entry
	return {}


func _inner_entry(snap: Dictionary, team: int, index: int) -> Dictionary:
	for entry in snap.get("players", []):
		if String(entry.get("role", "")) == "inner" and int(entry.get("team", -1)) == team and int(entry.get("index", -1)) == index:
			return entry
	return {}


func _display_name(team: int, index: int) -> String:
	if team == 0:
		return "INTERNO %02d" % (index + 1)
	return "RIVAL %02d" % (index + 1)


func _unhandled_input(event: InputEvent) -> void:
	if not handle_hotkeys:
		return
	if event is InputEventKey:
		var key := event as InputEventKey
		if key.pressed and not key.echo and key.keycode == KEY_F5:
			cycle_theme()
			get_viewport().set_input_as_handled()


# ---------------------------------------------------------------------------
# HUD Lab preview API (synthetic data, never presented as gameplay evidence)
# ---------------------------------------------------------------------------
func begin_preview() -> void:
	preview_mode = true
	animation_paused = false
	paused = false
	_clear_announce()
	context_override = {}


func end_preview() -> void:
	preview_mode = false
	animation_paused = false
	if adapter != null:
		var next := adapter.build_snapshot()
		_apply_snapshot(next)
		_sync_hp_targets(true)
		context = _context_for(snapshot)
		_render(true)


func set_preview_snapshot(next: Dictionary, immediate: bool = true) -> void:
	if not preview_mode:
		return
	var previous := snapshot
	snapshot = next
	_sync_hp_targets(immediate)
	context = _context_for(snapshot)
	_detect_presentation_events(previous, next)
	view_host.visible = true
	_needs_draw = true
	_render(true)


func preview_announce(text: String, sub: String, alpha: float = 1.0, remaining: float = 999.0) -> void:
	if not preview_mode:
		return
	announce["text"] = text
	announce["sub"] = sub
	announce["alpha"] = alpha
	announce["remaining"] = remaining
	announce["duration"] = remaining
	_needs_draw = true
	_render(true)


func preview_context(label: String, big: String, sub: String, notice: String, ready: bool = false) -> void:
	if not preview_mode:
		return
	context_override = {
		"kind": "preview",
		"label": label,
		"big": big,
		"sub": sub,
		"notice": notice,
		"ready": ready,
		"remaining": 1.0e9,
	}
	_needs_draw = true
	_render(true)


func preview_clear_context() -> void:
	context_override = {}
	context = _context_for(snapshot)
	_needs_draw = true
	_render(true)


func set_animation_paused(value: bool) -> void:
	animation_paused = value


func get_debug_metrics() -> Dictionary:
	return {
		"theme": theme_id,
		"profile": String(profile.id) if profile != null else "",
		"view": view.name if view != null else "",
		"view_host_children": view_host.get_child_count() if view_host != null else 0,
		"preview": preview_mode,
		"paused": paused,
		"last_seq": last_seq,
		"match_id": int(snapshot.get("match_id", -1)),
		"announce_remaining": float(announce.get("remaining", 0.0)),
		"announce_alpha": float(announce.get("alpha", 0.0)),
		"hp_display": hp_display.duplicate(true),
		"node_count": count_nodes(self),
		"signal_connections": _bus_connection_count(),
	}


func count_nodes(node: Node) -> int:
	var total := 1
	for child in node.get_children():
		total += count_nodes(child)
	return total


func _bus_connection_count() -> int:
	if game == null:
		return 0
	var bus: Node = game.get("hud_events")
	if bus == null or not bus.has_signal("occurred"):
		return 0
	return bus.occurred.get_connections().size()
