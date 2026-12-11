extends SceneTree

## Deterministic AI-vs-AI measurement harness. Read-only w.r.t. gameplay.
## Run:
##   godot --headless --path <game> --script res://tests/ai_match_harness.gd -- --seed=7 --match-seconds=40 --tag=baseline

const MainScene: PackedScene = preload("res://main.tscn")
const SupportTerritoryScript = preload("res://scripts/support_territory.gd")

var main: Node
var seed_value := 7
var match_seconds := 40.0
var tag := "run"
var max_frames := 12000
var frames := 0
var events := {}
var event_by_team := {}
var possession := [0, 0]
var no_ball := 0
var contact_pairs := {}
var contact_frames := 0
var overlap_frames := 0
var overlap_worst := 0.0
var overlap_worst_pair := ""
var overlap_worst_at := 0
var overlap_worst_pos := ""
var overlap_pairs := 0
var _active_overlaps := {}
var territory := {}
var territory_first := {}
var stuck := {}
var dodges := {}
var result := {}
var last_pos := {}
var still_time := {}
var last_dodge := {}
var last_dash := {}
var _active_contacts := {}


func _init() -> void:
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--seed="):
			seed_value = int(arg.substr(7))
		elif arg.begins_with("--match-seconds="):
			match_seconds = float(arg.substr(16))
		elif arg.begins_with("--tag="):
			tag = arg.substr(6)
		elif arg.begins_with("--max-frames="):
			max_frames = int(arg.substr(13))
	call_deferred("_run")


func _run() -> void:
	await process_frame
	main = MainScene.instantiate()
	root.add_child(main)
	for i in range(10):
		await process_frame
	main._autoplay = true
	main.hud_events.occurred.connect(_on_event)
	main.start_match()
	main.time_left = 99999.0
	Engine.time_scale = 1.0
	await physics_frame
	for p in _players():
		last_pos[p.get_instance_id()] = p.global_position
		still_time[p.get_instance_id()] = 0.0
		last_dodge[p.get_instance_id()] = 0.0
		last_dash[p.get_instance_id()] = false
	var tick_limit := int(match_seconds * 60.0)
	while frames < tick_limit and int(main.match_state) == 1:
		await physics_frame
		frames += 1
		_sample()
	Engine.time_scale = 1.0
	print("AI_MATCH ", JSON.stringify(_summary()))
	quit(0)


func _players() -> Array:
	var out: Array = []
	for team in range(2):
		for p in main.inner_team[team]:
			out.append(p)
		for p in main.outer_team[team]:
			out.append(p)
	return out


func _on_event(event: HudEvent) -> void:
	var kind := event.kind_name()
	events[kind] = int(events.get(kind, 0)) + 1
	var key := "%s:%d" % [kind, int(event.team)]
	event_by_team[key] = int(event_by_team.get(key, 0)) + 1
	if kind == "MATCH_ENDED":
		result = {
			"winner": int(event.team),
			"reason": String(event.reason),
			"hp0": float(event.amount),
			"hp1": float(event.value),
		}


func _sample() -> void:
	var holder_team := -1
	for p in _players():
		_track(p)
		if bool(p.has_ball):
			holder_team = int(p.team)
	if holder_team >= 0:
		possession[holder_team] += 1
	else:
		no_ball += 1
	_contacts()
	_overlaps()
	_territory()
	_dodges()


func _track(p: Node) -> void:
	var id: int = p.get_instance_id()
	var pos: Vector3 = p.global_position
	var old: Vector3 = last_pos.get(id, pos)
	var moved: float = Vector2(pos.x - old.x, pos.z - old.z).length()
	var desired: float = 0.0
	if p.get("_ai_dir") != null:
		desired = Vector2(p._ai_dir.x, p._ai_dir.z).length()
	if bool(p.alive) and bool(p.is_on_floor()) and desired > 0.02 and moved < 0.006:
		still_time[id] = float(still_time.get(id, 0.0)) + (1.0 / 60.0)
		if float(still_time[id]) >= 0.8 and not stuck.has(id):
			stuck[id] = {"name": String(p.name), "x": pos.x, "z": pos.z}
	else:
		still_time[id] = 0.0
	last_pos[id] = pos


func _contacts() -> void:
	var seen := {}
	for p in _players():
		for c in range(p.get_slide_collision_count()):
			var other = p.get_slide_collision(c).get_collider()
			if other == null or not other.has_method("is_inner"):
				continue
			var a: int = p.get_instance_id()
			var b: int = other.get_instance_id()
			var key := "%d:%d" % [min(a, b), max(a, b)]
			seen[key] = true
			if not _active_contacts.has(key):
				_active_contacts[key] = true
				contact_pairs[key] = int(contact_pairs.get(key, 0)) + 1
			contact_frames += 1
	for key in _active_contacts.keys():
		if not seen.has(key):
			_active_contacts.erase(key)


func _body_radius_at(p: Node, y: float) -> float:
	var inner := int(p.role) == 0
	var h: float = 1.6 if inner else 1.15
	var r: float = 0.45 if inner else 0.325
	var base_y: float = p.global_position.y
	if base_y > y or y > base_y + h:
		return 0.0
	if p.get("body_radius") == null:
		# Caixa: raio constante em toda a altura.
		return r
	var center: float = base_y + h * 0.5
	var half_cyl: float = h * 0.5 - r
	var dy: float = absf(y - center)
	if dy <= half_cyl:
		return r
	var rem: float = r * r - (dy - half_cyl) * (dy - half_cyl)
	return sqrt(maxf(rem, 0.0))


func _overlaps() -> void:
	var alive_players: Array = []
	for p in _players():
		if bool(p.alive):
			alive_players.append(p)
	var seen := {}
	for i in range(alive_players.size()):
		for j in range(i + 1, alive_players.size()):
			var a = alive_players[i]
			var b = alive_players[j]
			var ha: float = 1.6 if int(a.role) == 0 else 1.15
			var hb: float = 1.6 if int(b.role) == 0 else 1.15
			var lo: float = maxf(a.global_position.y, b.global_position.y)
			var hi: float = minf(a.global_position.y + ha, b.global_position.y + hb)
			if hi <= lo:
				continue
			var flat := Vector2(a.global_position.x - b.global_position.x, a.global_position.z - b.global_position.z).length()
			var need := 0.0
			for k in range(5):
				var y: float = lo + (hi - lo) * (float(k) / 4.0)
				need = maxf(need, _body_radius_at(a, y) + _body_radius_at(b, y))
			var penetration: float = need - flat
			if penetration <= 0.02:
				continue
			var key := "%d:%d" % [min(a.get_instance_id(), b.get_instance_id()), max(a.get_instance_id(), b.get_instance_id())]
			seen[key] = true
			overlap_frames += 1
			if penetration > overlap_worst:
				overlap_worst = penetration
				overlap_worst_pair = "%s|%s" % [String(a.name), String(b.name)]
				overlap_worst_at = frames
				overlap_worst_pos = "%.2f,%.2f,%.2f/%.2f,%.2f,%.2f" % [a.global_position.x, a.global_position.y, a.global_position.z, b.global_position.x, b.global_position.y, b.global_position.z]
			if not _active_overlaps.has(key):
				_active_overlaps[key] = true
				overlap_pairs += 1
	for key in _active_overlaps.keys():
		if not seen.has(key):
			_active_overlaps.erase(key)


func _territory() -> void:
	for p in _players():
		var team := int(p.team)
		var bad := false
		if int(p.role) == 0:
			if bool(p.alive) and bool(p.is_on_floor()):
				bad = (team == 0 and p.global_position.x < 0.69) or (team == 1 and p.global_position.x > -0.69)
		else:
			bad = not SupportTerritoryScript.contains(p.global_position, team)
		if bad:
			territory[String(p.name)] = int(territory.get(String(p.name), 0)) + 1
			if not territory_first.has(String(p.name)):
				territory_first[String(p.name)] = {
					"pos": [p.global_position.x, p.global_position.z],
					"ai_dir": [p._ai_dir.x, p._ai_dir.z] if p.get("_ai_dir") != null else [],
					"has_ball": bool(p.has_ball),
					"velocity": [p.velocity.x, p.velocity.z],
					"frame": frames,
				}


func _dodges() -> void:
	for p in _players():
		var id: int = p.get_instance_id()
		var dg = p.get("dodge")
		var dodge := float(dg.ai_timer) if dg != null else 0.0
		var was := float(last_dodge.get(id, 0.0))
		if dodge > 0.0 and was <= 0.0:
			dodges[id] = int(dodges.get(id, 0)) + 1
		last_dodge[id] = dodge
		var dash := bool(p.get("_mummy_dash_active")) if p.get("_mummy_dash_active") != null else false
		var dash_was := bool(last_dash.get(id, false))
		if dash and not dash_was:
			dodges[id] = int(dodges.get(id, 0)) + 1
		last_dash[id] = dash


func _summary() -> Dictionary:
	var hp := [0.0, 0.0]
	var alive := [0, 0]
	for team in range(2):
		for p in main.inner_team[team]:
			hp[team] += float(p.hp) if bool(p.alive) else 0.0
			if bool(p.alive):
				alive[team] += 1
	var out_result: Dictionary = result.duplicate()
	if out_result.is_empty():
		var w := -1
		if hp[0] > hp[1]:
			w = 0
		elif hp[1] > hp[0]:
			w = 1
		out_result = {"winner": w, "reason": "hp_timeout", "hp0": hp[0], "hp1": hp[1]}
	return {
		"tag": tag,
		"seed": seed_value,
		"match_seconds": match_seconds,
		"frames": frames,
		"events": events,
		"events_by_team": event_by_team,
		"possession": possession,
		"no_ball": no_ball,
		"contact_episodes": contact_pairs,
		"contact_frames": contact_frames,
		"overlap_frames": overlap_frames,
		"overlap_worst": overlap_worst,
		"overlap_worst_pair": overlap_worst_pair,
		"overlap_worst_at": overlap_worst_at,
		"overlap_worst_pos": overlap_worst_pos,
		"overlap_pairs": overlap_pairs,
		"territory_violation_frames": territory,
		"territory_first": territory_first,
		"stuck": stuck,
		"dodges": dodges,
		"result": out_result,
		"hp_total": hp,
		"alive": alive,
		"time_left": float(main.time_left),
		"match_state": int(main.match_state),
	}
