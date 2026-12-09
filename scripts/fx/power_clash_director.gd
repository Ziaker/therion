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
const RESTITUTION := 0.36
const COOLDOWN := 0.35
const NORMAL_LIFE := 0.22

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


func setup(p_game: Node) -> void:
	game = p_game
	process_mode = Node.PROCESS_MODE_PAUSABLE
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
	if game.has_method("is_clash_clock_running") and not bool(game.call("is_clash_clock_running")):
		if sessions.size() > 0 and game.match_state in [0, 3]: # MENU, RESULT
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
			var vt: float
			if int(s.phase) == 1:
				vt = minf(float(s.time) + frac * dt, 1.5)
			elif int(s.phase) == 2:
				vt = minf(float(s.phase_time) + frac * dt, 0.36)
			elif int(s.phase) == 3:
				vt = minf(float(s.phase_time) + frac * dt, 0.22)
			else:
				vt = float(s.phase_time)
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
	if not _is_active_ball(a) or not _is_active_ball(b):
		return

	var sa = _session_for(a)
	var sb = _session_for(b)
	if sa != null and sa == sb:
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
		_emit_normal(c, ax, comp.size())
		return

	var pre_a := _pre_velocity(a)
	var pre_b := _pre_velocity(b)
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
	_emit_normal(p["contact"], axis, count)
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
func _emit_normal(contact: Vector3, axis: Vector3, count: int) -> void:
	var frame := Engine.get_physics_frames()
	if frame == _last_normal_frame:
		return
	_last_normal_frame = frame
	_last_triple_frame = frame
	var renderer := RendererScript.new()
	renderer.name = "PowerClashNormal_%d" % frame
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
			p["a"].call("clash_provisional_abort", true)
			p["b"].call("clash_provisional_abort", true)
			return
	var s = _session_for(ball)
	if s != null:
		s.end(reason, "none")
		s.dispose()
		sessions.erase(s)


func end_all(reason: String) -> void:
	if verbose:
		print("CLASH_END_ALL reason=%s sessions=%d provisionals=%d normal=%d" % [
			reason, sessions.size(), provisionals.size(), normal_fx.size()])
	for p in provisionals.duplicate():
		p["a"].call("clash_provisional_abort", true)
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
	var v = ball.get("_frame_velocity")
	if v is Vector3 and (v as Vector3).is_finite():
		return v
	return ball.linear_velocity


func _cooldown(ball: Node) -> float:
	var v = ball.get("_clash_cooldown")
	return float(v) if v != null else 0.0


func _session_for(ball: Node):
	for s in sessions:
		if is_instance_valid(s) and s.contains(ball):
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
	for s in sessions:
		if is_instance_valid(s):
			v = maxf(v, s.camera_envelope())
	game.call("set_clash_camera_envelope", v)


func _cleanup_invalid() -> void:
	for i in range(sessions.size() - 1, -1, -1):
		var s = sessions[i]
		if not is_instance_valid(s) or s.is_finished():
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
