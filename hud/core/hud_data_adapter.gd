class_name HudDataAdapter
extends RefCounted

## Reads the authoritative match state and produces immutable snapshots for the
## presentation layer. The adapter never writes to gameplay and never emits HUD
## events. Every theme receives the same snapshot.

const INNER_MAX_HP := 100.0
const SPECIAL_MAX := 4

var game: Node = null


func _init(p_game: Node) -> void:
	game = p_game


func is_available() -> bool:
	return game != null and is_instance_valid(game)


func build_snapshot() -> Dictionary:
	if not is_available():
		return _empty_snapshot()

	var state_int := int(game.match_state)
	var state_name := _state_name(state_int)
	var time_left := maxf(0.0, float(game.time_left))
	var time_ceil := int(ceil(time_left))
	var match_id := int(game._match_id)
	var configured_balls := _configured_ball_count()

	var players: Array = []
	var teams: Array = [
		{"alive": 0, "count": 0, "hp_total": 0.0, "hp_max_total": 0.0},
		{"alive": 0, "count": 0, "hp_total": 0.0, "hp_max_total": 0.0},
	]
	for team in range(2):
		for role in range(2):
			var source: Array = []
			if role == 0:
				if game.inner_team.size() > team:
					source = game.inner_team[team]
			else:
				if game.outer_team.size() > team:
					source = game.outer_team[team]
			for index in range(3):
				var p: Node = source[index] if index < source.size() else null
				var entry := _player_entry(p, team, role, index)
				players.append(entry)
				if role == 0:
					teams[team]["count"] += 1
					if entry["present"] and entry["alive"]:
						teams[team]["alive"] += 1
						teams[team]["hp_total"] += entry["hp"]
					teams[team]["hp_max_total"] += float(entry["hp_max"])

	var human: Node = game.human if game.human != null and is_instance_valid(game.human) else null
	var controlled_id := ""
	if human != null and bool(human.is_human) and bool(human.alive):
		controlled_id = String(human.name)

	var focus: Node = null
	if game.has_method("_camera_focus"):
		focus = game.call("_camera_focus")
	if focus != null and not is_instance_valid(focus):
		focus = null
	var focus_id := String(focus.name) if focus != null else ""
	var observed_id := ""
	if controlled_id == "" and focus != null and bool(focus.alive):
		observed_id = focus_id

	var mode := "SEM_CONTROLE"
	if controlled_id != "":
		mode = "1P"
	elif focus_id != "":
		mode = "IA_VS_IA"

	var balls := _ball_counts(players, configured_balls)
	var parry_ready := _parry_ready(human)

	var snapshot := {
		"match_id": match_id,
		"state": state_name,
		"state_int": state_int,
		"time_left": time_left,
		"time_ceil": time_ceil,
		"time_critical": time_ceil <= 15,
		"mode": mode,
		"controlled_id": controlled_id,
		"camera_focus_id": focus_id,
		"observed_id": observed_id,
		"players": players,
		"teams": teams,
		"balls": balls,
		"parry_ready": parry_ready,
		"ball_count_configured": configured_balls,
		"paused": state_name == "PAUSED",
		"rival_name": _rival_name(),
		"sudden_death": (game.get("sudden_death") == true) if is_available() else false,
	}
	snapshot["state_key"] = _state_key(snapshot)
	return snapshot


func _parry_ready(human: Node) -> bool:
	if human == null or not is_instance_valid(human) or not (human is Node3D):
		return false
	if bool(human.has_ball) or int(human.special_points) < 1 or float(human.parry_cd) > 0.0:
		return false
	var pos: Vector3 = human.global_position + Vector3(0.0, 0.9, 0.0)
	for b in game.balls:
		if b == null or not is_instance_valid(b) or not b.is_flying():
			continue
		if int(b.team) == int(human.team):
			continue
		var rel: Vector3 = pos - b.global_position
		var vel: Vector3 = b.linear_velocity
		var vv := vel.length_squared()
		if vv < 9.0:
			continue
		var t: float = rel.dot(vel) / vv
		if t <= 0.0 or t > 0.55:
			continue
		var closest: Vector3 = b.global_position + vel * t
		var flat := Vector2(closest.x - human.global_position.x, closest.z - human.global_position.z)
		if flat.length() <= 1.35:
			return true
	return false


func _empty_snapshot() -> Dictionary:
	var players: Array = []
	for team in range(2):
		for role in range(2):
			for index in range(3):
				players.append(_missing_entry(team, role, index))
	var snap := {
		"match_id": 0,
		"state": "MENU",
		"state_int": 0,
		"time_left": 0.0,
		"time_ceil": 0,
		"time_critical": false,
		"mode": "SEM_CONTROLE",
		"controlled_id": "",
		"camera_focus_id": "",
		"observed_id": "",
		"players": players,
		"teams": [
			{"alive": 0, "count": 3, "hp_total": 0.0, "hp_max_total": 300.0},
			{"alive": 0, "count": 3, "hp_total": 0.0, "hp_max_total": 300.0},
		],
		"balls": {"configured": 6, "pickable": 0, "flying": 0, "held": 0, "ground": 0, "consumed": 6, "in_world": 0},
		"parry_ready": false,
		"ball_count_configured": 6,
		"paused": false,
	}
	snap["state_key"] = "empty"
	return snap


func _player_entry(p: Node, team: int, role: int, index: int) -> Dictionary:
	if p == null or not is_instance_valid(p):
		return _missing_entry(team, role, index)
	var is_inner := role == 0
	var hp := float(p.hp) if is_inner else 0.0
	var max_hp := INNER_MAX_HP
	var modifiers: Array = []
	var dodge_state := {}
	var attrs := {}
	var rt = null
	var stats_system = game.get("character_stats") if is_available() else null
	if stats_system != null:
		rt = stats_system.get_character(StringName(p.name))
	if rt != null and rt.is_valid():
		max_hp = float(rt.max_hp())
		modifiers = rt.modifiers.snapshot()
		dodge_state = rt.dodge.snapshot()
		var ev: Vector4i = rt.effective_values()
		attrs = {"str": ev.x, "def": ev.y, "agi": ev.z, "sag": ev.w}
	var alive := bool(p.alive) and (hp > 0.0 or not is_inner)
	return {
		"present": true,
		"id": String(p.name),
		"team": int(p.team),
		"role": "inner" if is_inner else "outer",
		"index": int(p.index),
		"display_name": _display_name(team, role, index),
		"hp": hp,
		"hp_max": max_hp if is_inner else 0.0,
		"hp_ratio": clampf(hp / max_hp, 0.0, 1.0) if is_inner and max_hp > 0.0 else 0.0,
		"alive": alive,
		"ko": is_inner and not alive,
		"has_ball": bool(p.has_ball),
		"special": int(p.special_points),
		"special_max": SPECIAL_MAX,
		"throw_phase": int(p._throw_phase),
		"is_human": bool(p.is_human),
		"catch_timer": maxf(0.0, float(p.catch_timer)),
		"parry_timer": maxf(0.0, float(p.parry_timer)),
		"catch_cd": maxf(0.0, float(p.catch_cd)),
		"parry_cd": maxf(0.0, float(p.parry_cd)),
		"throw_cd": maxf(0.0, float(p.throw_cd)),
		"modifiers": modifiers,
		"dodge": dodge_state,
		"attrs": attrs,
	}


func _missing_entry(team: int, role: int, index: int) -> Dictionary:
	return {
		"present": false,
		"id": "",
		"team": team,
		"role": "inner" if role == 0 else "outer",
		"index": index,
		"display_name": _display_name(team, role, index),
		"hp": 0.0,
		"hp_max": INNER_MAX_HP if role == 0 else 0.0,
		"hp_ratio": 0.0,
		"alive": false,
		"ko": role == 0,
		"has_ball": false,
		"special": 0,
		"special_max": SPECIAL_MAX,
		"throw_phase": 0,
		"is_human": false,
		"catch_timer": 0.0,
		"parry_timer": 0.0,
		"catch_cd": 0.0,
		"parry_cd": 0.0,
		"throw_cd": 0.0,
		"modifiers": [],
		"dodge": {},
	}


func _rival_name() -> String:
	if is_available() and game.has_method("rival_name"):
		return String(game.rival_name())
	return "RIVAIS"


func _display_name(team: int, role: int, index: int) -> String:
	if role == 0:
		if team == 1 and is_available() and game.has_method("rival_label"):
			return "%s %02d" % [String(game.rival_label()), index + 1]
		return ("INTERNO %02d" if team == 0 else "RIVAL %02d") % (index + 1)
	return ("APOIO %02d" if team == 0 else "APOIO %02d") % (index + 1)


func _state_name(value: int) -> String:
	match value:
		0: return "MENU"
		1: return "PLAYING"
		2: return "PAUSED"
		3: return "RESULT"
	return "DESCONHECIDO"


func _configured_ball_count() -> int:
	if not is_available():
		return 6
	var script: Script = game.get_script()
	if script is GDScript:
		var gd := script as GDScript
		var constants: Dictionary = gd.get_script_constant_map()
		if constants.has("BALL_COUNT"):
			return int(constants["BALL_COUNT"])
	return 6


func _ball_counts(players: Array, configured: int) -> Dictionary:
	var pickable := 0
	var flying := 0
	var held := 0
	var ground := 0
	if is_available():
		for b in game.balls:
			if b == null or not is_instance_valid(b):
				continue
			var state := int(b.state)
			if state == 1:
				flying += 1
			elif state == 0:
				ground += 1
				if b.can_pickup():
					pickable += 1
	for entry in players:
		if entry["present"] and entry["has_ball"]:
			held += 1
	var in_world := ground + flying + held
	var consumed := maxi(0, configured - in_world)
	return {
		"configured": configured,
		"pickable": pickable,
		"flying": flying,
		"held": held,
		"ground": ground,
		"consumed": consumed,
		"in_world": in_world,
	}


func _state_key(snap: Dictionary) -> String:
	var parts := PackedStringArray()
	parts.append(str(snap["match_id"]))
	parts.append(str(snap["state"]))
	parts.append(str(snap["time_ceil"]))
	parts.append(str(snap["controlled_id"]))
	parts.append(str(snap["camera_focus_id"]))
	parts.append(str(snap["observed_id"]))
	parts.append(str(snap["mode"]))
	for entry in snap["players"]:
		if entry["role"] != "inner":
			continue
		var mod_sig := ""
		for m in entry.get("modifiers", []):
			mod_sig += "%d:%d:%d," % [int(m.get("attribute", 0)), int(m.get("stage", 0)),
				roundi(float(m.get("remaining", 0.0)) * 10.0)]
		var dodge_state := int(entry.get("dodge", {}).get("state", 0))
		parts.append("%s:%d:%d:%d:%d:%d:%d:%d:%d:%d:%d:%s" % [
			entry["id"],
			roundi(entry["hp"] * 10.0),
			roundi(entry["hp_max"] * 10.0),
			1 if entry["alive"] else 0,
			1 if entry["has_ball"] else 0,
			entry["special"],
			entry["throw_phase"],
			roundi(entry["catch_cd"] * 10.0),
			roundi(entry["parry_cd"] * 10.0),
			roundi(entry["throw_cd"] * 10.0),
			dodge_state,
			mod_sig,
		])
	var balls: Dictionary = snap["balls"]
	parts.append("b:%d:%d:%d:%d:%d" % [balls["pickable"], balls["flying"], balls["held"],
		balls.get("ground", 0), balls["consumed"]])
	return "|".join(parts)
