class_name PowerClashDirector
extends Node

## Single authority for the Power Clash lifecycle.
##
## Contact reports arrive from the two balls. The director:
## 1. freezes a candidate pair provisionally for at most one physics tick;
## 2. classifies all relevant contacts of that tick (including third balls);
## 3. creates exactly one session for a clean pair, or only the normal impact
##    for 3+ simultaneous balls;
## 4. ticks the session's authoritative 1.5 s clock and the release visuals;
## 5. cancels the session immediately when a third ball physically touches a
##    participant (Clash Break -> normal impact, never the epic release).
##
## It owns no gameplay rules beyond the clash lock itself and never changes
## ownership, damage, attack profile, pass target or pickability.

const RendererScript = preload("res://scripts/fx/power_clash_renderer.gd")
const SessionScript = preload("res://scripts/fx/power_clash_session.gd")
const MIN_RELATIVE_SPEED := 1.8
## Clash exige as DUAS bolas em voo e com velocidade horizontal alta.
## Bola parada, rolando no chao ou caindo nao entra no clash.
const MIN_BALL_SPEED := 6.5
const RESTITUTION := 0.36
const COOLDOWN := 0.35
const NORMAL_LIFE := 0.22
const NORMAL_EVENT_DEDUPE := 0.12

var game: Node = null
var verbose := false
var sessions: Array = []
var provisionals: Array = []
var normal_fx: Array = []
var pending_4plus := 0
var last_clash_started := 0
var last_clash_ended := 0

var _root: Control = null
var _layer: CanvasLayer = null
var _next_id := 1
var _last_normal_frame := -10
var _last_triple_frame := -10
var _pre_velocities: Dictionary = {}
var _pre_prev_velocities: Dictionary = {}
var _normal_events: Dictionary = {}


func setup(p_game: Node) -> void:
	game = p_game
	process_mode = Node.PROCESS_MODE_PAUSABLE
	process_priority = -1000
	_layer = CanvasLayer.new()
	_layer.name = "PowerClashCanvas"
	_layer.layer = 4
	add_child(_layer)
	_root = Control.new()
	_root.name = "PowerClashVFX"
	_root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_layer.add_child(_root)
	_root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)


func _physics_process(delta: float) -> void:
	if game == null or not is_instance_valid(game):
		return
	_snapshot_pre_velocities()
	if game.has_method("is_clash_clock_running") and not bool(game.call("is_clash_clock_running")):
		if (sessions.size() > 0 or provisionals.size() > 0) and game.match_state in [0, 3]: # MENU, RESULT
			end_all("match_end")
		return
	_classify_provisionals()
	for s in sessions.duplicate():
		if not is_instance_valid(s):
			sessions.erase(s)
			continue
		s.tick(delta)
		if s.is_finished():
			sessions.erase(s)
	_tick_normal_fx(delta)
	_update_camera()
	_cleanup_invalid()


func _process(_delta: float) -> void:
	# Presentation can refresh at render rate; authority stays in physics.
	# Interpolation only smooths the same mechanical time between ticks.
	var dt := 1.0 / float(maxi(Engine.physics_ticks_per_second, 1))
	var frac := clampf(Engine.get_physics_interpolation_fraction(), 0.0, 1.0)
	for s in sessions:
		if not is_instance_valid(s):
			continue
		var r = s.renderer
		if r != null and is_instance_valid(r):
			var vt: float = s.visual_reference_time(frac, dt)
			r.call("set_phase", int(s.phase), vt, String(s.end_reason))
	for e in normal_fx:
		var r2 = e["renderer"]
		if r2 == null or not is_instance_valid(r2):
			continue
		var t: float = minf(float(e["time"]) + frac * dt, NORMAL_LIFE)
		r2.call("set_phase", 3, t, "triple_impact" if int(e["count"]) == 3 else "normal")


# ---------------------------------------------------------------------------
# Contact intake
# ---------------------------------------------------------------------------
func report_contact(a: Node, b: Node) -> void:
	if a == null or b == null or not is_instance_valid(a) or not is_instance_valid(b) or a == b:
		return
	if game == null or not is_instance_valid(game):
		return
	# A sessao nunca pode nascer com o relogio parado (menu, resultado, pause):
	# ela ficaria congelada sem tick para encerrar.
	if game.has_method("is_playing") and not bool(game.call("is_playing")):
		return
	if game.has_method("is_clash_clock_running") and not bool(game.call("is_clash_clock_running")):
		return
	if not _is_active_ball(a) or not _is_active_ball(b):
		return

	var sa = _session_for(a)
	var sb = _session_for(b)
	if sa != null and sa == sb:
		return
	if sa != null and sb != null:
		# Colisão entre dois clashes ativos: encerra os dois de forma
		# determinística, sem depender da ordem dos callbacks.
		_break_session(sa, a, b)
		_break_session(sb, b, a)
		a.set("_clash_cooldown", COOLDOWN)
		b.set("_clash_cooldown", COOLDOWN)
		return
	if sa != null:
		_break_session(sa, a, b)
		return
	if sb != null:
		_break_session(sb, b, a)
		return

	var pa = _provisional_for(a)
	var pb = _provisional_for(b)
	var prov = pa if pa != null else pb
	if prov != null:
		if (prov["a"] == a and prov["b"] == b) or (prov["a"] == b and prov["b"] == a):
			return
		prov["has_third"] = true
		return

	if _cooldown(a) > 0.0 or _cooldown(b) > 0.0:
		return

	var comp: Array = _contact_component(a, b)
	if comp.size() >= 3:
		# Triple Impact: never instantiate the sustained crown.
		var c: Vector3 = (a.global_position + b.global_position) * 0.5
		var ax: Vector3 = a.global_position - b.global_position
		_emit_normal(c, ax, comp.size(), comp)
		return

	var pre_a := _pre_velocity(a)
	var pre_b := _pre_velocity(b)
	# As duas precisam estar em voo (FLYING) e com velocidade horizontal alta.
	# Bola parada, rolando ou caindo nao gera Power Clash.
	if int(a.get("state")) != 1 or int(b.get("state")) != 1:
		return
	var h_a := Vector2(pre_a.x, pre_a.z).length()
	var h_b := Vector2(pre_b.x, pre_b.z).length()
	if h_a < MIN_BALL_SPEED or h_b < MIN_BALL_SPEED:
		return
	var relative := (pre_a - pre_b).length()
	if relative < MIN_RELATIVE_SPEED:
		return
	var n: Vector3 = b.global_position - a.global_position
	if n.length_squared() < 0.0001:
		n = -(a.call("_contact_normal") as Vector3) if a.has_method("_contact_normal") else Vector3.RIGHT
	if n.length_squared() < 0.0001:
		return
	n = n.normalized()
	var vn: float = (pre_a - pre_b).dot(n)
	if vn <= 0.01:
		return

	var contact: Vector3 = (a.global_position + b.global_position) * 0.5
	var axis: Vector3 = a.global_position - b.global_position
	if axis.length_squared() < 0.0001:
		axis = -n
	var ok_a: bool = a.call("clash_provisional_begin", b)
	var ok_b: bool = b.call("clash_provisional_begin", a)
	if not ok_a or not ok_b:
		if ok_a:
			a.call("clash_provisional_abort", true)
		if ok_b:
			b.call("clash_provisional_abort", true)
		return
	provisionals.append({
		"a": a,
		"b": b,
		"contact": contact,
		"axis": axis,
		"v_a": pre_a,
		"v_b": pre_b,
		"ang_a": a.angular_velocity,
		"ang_b": b.angular_velocity,
		"relative": relative,
		"has_third": false,
		"frame": Engine.get_physics_frames(),
	})


func _classify_provisionals() -> void:
	if provisionals.is_empty():
		return
	var pending := provisionals.duplicate()
	provisionals.clear()
	for p in pending:
		var a: Node = p["a"]
		var b: Node = p["b"]
		if a == null or b == null or not is_instance_valid(a) or not is_instance_valid(b):
			if a != null and is_instance_valid(a):
				a.call("clash_provisional_abort", true)
			if b != null and is_instance_valid(b):
				b.call("clash_provisional_abort", true)
			continue
		var comp: Array = _contact_component(a, b)
		var count := maxi(comp.size(), 2)
		if bool(p.get("has_third", false)) or count >= 3:
			_release_provisional_normal(p, count)
		else:
			_create_session(p)


func _create_session(p: Dictionary) -> void:
	var a: Node = p["a"]
	var b: Node = p["b"]
	if not _is_active_ball(a) or not _is_active_ball(b):
		a.call("clash_provisional_abort", true)
		b.call("clash_provisional_abort", true)
		return
	var renderer := RendererScript.new()
	renderer.name = "PowerClash_%d" % _next_id
	_root.add_child(renderer)
	renderer.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var s = SessionScript.new()
	var mid := int(game.get("_match_id")) if game != null else 0
	s.setup(self, game, _next_id, mid, a, b, p["contact"], p["axis"],
		p["v_a"], p["v_b"], p["ang_a"], p["ang_b"], float(p["relative"]), renderer)
	_next_id += 1
	sessions.append(s)
	last_clash_started = Engine.get_physics_frames()
	a.call("clash_promote", s)
	b.call("clash_promote", s)
	if verbose:
		print("CLASH_START id=%d frame=%d a=%s b=%s contact=%s rel=%.2f" % [
			s.id, Engine.get_physics_frames(), String(a.name), String(b.name),
			str(p["contact"]), float(p["relative"])])
	if game != null and game.get("hud_events") != null:
		var bus = game.get("hud_events")
		if bus != null and bus.has_method("clash_started"):
			bus.call("clash_started", s)


func _release_provisional_normal(p: Dictionary, count: int) -> void:
	var a: Node = p["a"]
	var b: Node = p["b"]
	var n: Vector3 = b.global_position - a.global_position
	if n.length_squared() < 0.0001:
		n = Vector3.RIGHT
	n = n.normalized()
	var vn: float = (p["v_a"] - p["v_b"]).dot(n)
	var j := (1.0 + RESTITUTION) * maxf(vn, 0.0) * 0.5
	var va: Vector3 = p["v_a"] - n * j
	var vb: Vector3 = p["v_b"] + n * j
	a.call("clash_hold_end", va, p["ang_a"], true)
	b.call("clash_hold_end", vb, p["ang_b"], true)
	a.set("_clash_cooldown", COOLDOWN)
	b.set("_clash_cooldown", COOLDOWN)
	var axis: Vector3 = a.global_position - b.global_position
	_emit_normal(p["contact"], axis, count, [a, b])
	if count >= 4:
		pending_4plus += 1
		print("POWER_CLASH_PENDING_4PLUS count=%d contact=%s" % [count, str(p["contact"])])


func _break_session(s, owner_ball: Node, third_ball: Node) -> void:
	if s == null or s.ended:
		return
	if verbose:
		print("CLASH_BREAK id=%d frame=%d owner=%s third=%s time=%.3f" % [
			s.id, Engine.get_physics_frames(), String(owner_ball.name),
			String(third_ball.name), float(s.time)])
	s.end("clash_break", "normal")
	if third_ball != null and is_instance_valid(third_ball):
		third_ball.set("_clash_cooldown", COOLDOWN)
	last_clash_ended = Engine.get_physics_frames()


# ---------------------------------------------------------------------------
# Normal impact (triple / 4+ only)
# ---------------------------------------------------------------------------
func _emit_normal(contact: Vector3, axis: Vector3, count: int, participants: Array = []) -> void:
	# Deduplica o MESMO evento físico (mesmas bolas), não o frame inteiro.
	# Duas colisões independentes no mesmo tick continuam emitindo dois efeitos.
	# Tempo autoritativo: a janela de deduplicacao acompanha a fisica e para
	# junto com pausa/hitstop, sem relogio de parede.
	var now := float(Engine.get_physics_frames()) / maxf(1.0, float(Engine.physics_ticks_per_second))
	for k in _normal_events.keys():
		if now - float(_normal_events[k]) > NORMAL_EVENT_DEDUPE:
			_normal_events.erase(k)
	var ids := []
	for b in participants:
		if b != null and is_instance_valid(b):
			ids.append(b.get_instance_id())
	ids.sort()
	var event_key := "%s|%d" % [str(ids), count]
	if _normal_events.has(event_key):
		return
	_normal_events[event_key] = now
	_last_normal_frame = Engine.get_physics_frames()
	_last_triple_frame = _last_normal_frame
	var renderer := RendererScript.new()
	renderer.name = "PowerClashNormal_%d" % _last_normal_frame
	_root.add_child(renderer)
	renderer.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var ax: Vector3 = axis.normalized() if axis.length_squared() > 0.0001 else Vector3.RIGHT
	renderer.call("configure", 0, int(game.get("_match_id")) if game != null else 0,
		contact, ax, Color("#66ecdd"), Color("#ff8551"), true,
		game.camera if game != null and "camera" in game else null)
	renderer.call("set_phase", 3, 0.0, "triple_impact" if count == 3 else "normal")
	normal_fx.append({"renderer": renderer, "time": 0.0, "count": count})


func _tick_normal_fx(delta: float) -> void:
	for e in normal_fx.duplicate():
		var r = e["renderer"]
		if r == null or not is_instance_valid(r):
			normal_fx.erase(e)
			continue
		e["time"] = float(e["time"]) + delta
		r.call("set_phase", 3, float(e["time"]), "triple_impact" if int(e["count"]) == 3 else "normal")
		if float(e["time"]) >= NORMAL_LIFE:
			r.call("clear_visual")
			r.queue_free()
			normal_fx.erase(e)


# ---------------------------------------------------------------------------
# Lifecycle operations
# ---------------------------------------------------------------------------
func end_for_ball(ball: Node, reason: String) -> void:
	if ball == null or not is_instance_valid(ball):
		return
	for p in provisionals.duplicate():
		if p["a"] == ball or p["b"] == ball:
			provisionals.erase(p)
			if is_instance_valid(p["a"]):
				p["a"].call("clash_provisional_abort", true)
			if is_instance_valid(p["b"]):
				p["b"].call("clash_provisional_abort", true)
			return
	for s in sessions.duplicate():
		if is_instance_valid(s) and s.contains(ball):
			s.end(reason, "none")
			s.dispose()
			sessions.erase(s)
			return
	# Nenhuma sessao/provisional encontrada para esta bola: limpa o espelho
	# local para ela nao continuar congelada.
	if ball.has_method("clash_force_clear"):
		ball.call("clash_force_clear")


func end_all(reason: String) -> void:
	if verbose:
		print("CLASH_END_ALL reason=%s sessions=%d provisionals=%d normal=%d" % [
			reason, sessions.size(), provisionals.size(), normal_fx.size()])
	for p in provisionals.duplicate():
		if is_instance_valid(p["a"]):
			p["a"].call("clash_provisional_abort", true)
		if is_instance_valid(p["b"]):
			p["b"].call("clash_provisional_abort", true)
	provisionals.clear()
	for s in sessions.duplicate():
		s.end(reason, "none")
		s.dispose()
	sessions.clear()
	for e in normal_fx.duplicate():
		var r = e["renderer"]
		if r != null and is_instance_valid(r):
			r.call("clear_visual")
			r.queue_free()
	normal_fx.clear()
	if game != null and game.has_method("set_clash_camera_envelope"):
		game.call("set_clash_camera_envelope", 0.0)


func on_session_ended(s) -> void:
	last_clash_ended = Engine.get_physics_frames()
	if game != null and game.get("hud_events") != null:
		var bus = game.get("hud_events")
		if bus != null and bus.has_method("clash_ended"):
			bus.call("clash_ended", s.id, s.end_reason, s.time, s.relative_speed)


# ---------------------------------------------------------------------------
# Helpers
# ---------------------------------------------------------------------------
func _is_active_ball(ball: Node) -> bool:
	if ball == null or not is_instance_valid(ball):
		return false
	if not ball.has_method("get_debug_state"):
		return false
	var st := int(ball.get("state"))
	return st != 2 # HELD


func _pre_velocity(ball: Node) -> Vector3:
	var cur = _pre_velocities.get(ball.get_instance_id(), null)
	var prev = _pre_prev_velocities.get(ball.get_instance_id(), null)
	var best: Vector3
	if cur is Vector3 and (cur as Vector3).is_finite():
		best = cur
	elif prev is Vector3 and (prev as Vector3).is_finite():
		best = prev
	else:
		var v = ball.get("_frame_velocity")
		if v is Vector3 and (v as Vector3).is_finite():
			return v
		return ball.linear_velocity
	if prev is Vector3 and (prev as Vector3).is_finite() and (prev as Vector3).length_squared() > best.length_squared():
		best = prev
	return best


func _snapshot_pre_velocities() -> void:
	_pre_prev_velocities = _pre_velocities
	_pre_velocities = {}
	if game == null or not "balls" in game:
		return
	for b in game.balls:
		if b != null and is_instance_valid(b):
			_pre_velocities[b.get_instance_id()] = b.linear_velocity


func _cooldown(ball: Node) -> float:
	var v = ball.get("_clash_cooldown")
	return float(v) if v != null else 0.0


func _session_for(ball: Node):
	for s in sessions:
		if is_instance_valid(s) and not s.ended and s.contains(ball):
			return s
	return null


func _provisional_for(ball: Node):
	for p in provisionals:
		if p["a"] == ball or p["b"] == ball:
			return p
	return null


func _contact_component(a: Node, b: Node) -> Array:
	var out: Array = [a, b]
	var seen := {a.get_instance_id(): true, b.get_instance_id(): true}
	var queue: Array = [a, b]
	var balls: Array = game.balls if game != null and "balls" in game else []
	while not queue.is_empty():
		var cur = queue.pop_front()
		if cur == null or not is_instance_valid(cur) or not cur.has_method("get_colliding_bodies"):
			continue
		for other in cur.get_colliding_bodies():
			if other == null or not is_instance_valid(other):
				continue
			if not balls.has(other):
				continue
			if int(other.get("state")) == 2:
				continue
			var oid: int = other.get_instance_id()
			if seen.has(oid):
				continue
			seen[oid] = true
			out.append(other)
			queue.append(other)
	return out


func _update_camera() -> void:
	if game == null or not game.has_method("set_clash_camera_envelope"):
		return
	var v := 0.0
	var contact := Vector3.ZERO
	for s in sessions:
		if is_instance_valid(s):
			var e: float = s.camera_envelope()
			if e > v:
				v = e
				contact = s.contact_point
	game.call("set_clash_camera_envelope", v, contact)


func _cleanup_invalid() -> void:
	for p in provisionals.duplicate():
		var pa = p.get("a")
		var pb = p.get("b")
		var a_ok: bool = pa != null and is_instance_valid(pa) and not pa.is_queued_for_deletion()
		var b_ok: bool = pb != null and is_instance_valid(pb) and not pb.is_queued_for_deletion()
		if not a_ok or not b_ok:
			# Nao apagar em silencio: o parceiro valido precisa ser liberado.
			provisionals.erase(p)
			if a_ok and pa.has_method("clash_provisional_abort"):
				pa.call("clash_provisional_abort", true)
			if b_ok and pb.has_method("clash_provisional_abort"):
				pb.call("clash_provisional_abort", true)
	for i in range(sessions.size() - 1, -1, -1):
		var s = sessions[i]
		if not is_instance_valid(s) or s.is_finished():
			sessions.remove_at(i)
			continue
		var a_ok: bool = s.ball_a != null and is_instance_valid(s.ball_a) and not s.ball_a.is_queued_for_deletion()
		var b_ok: bool = s.ball_b != null and is_instance_valid(s.ball_b) and not s.ball_b.is_queued_for_deletion()
		if not a_ok or not b_ok:
			# Participante removido: encerra a sessao para a outra bola nao
			# ficar congelada esperando o sustain terminar.
			s.end("participant_removed", "none")
			s.dispose()
			sessions.remove_at(i)


func get_active_debug() -> Array:
	var out: Array = []
	for s in sessions:
		if is_instance_valid(s):
			out.append(s.debug_state())
	return out


func get_camera_envelope() -> float:
	var v := 0.0
	for s in sessions:
		if is_instance_valid(s):
			v = maxf(v, s.camera_envelope())
	return v
