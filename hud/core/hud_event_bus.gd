class_name HudEventBus
extends Node

## Single authoritative event pipe for the match.
##
## Every event carries match_id and a monotonically increasing seq so the HUD
## can reject stale or duplicated deliveries. The bus is attached to Main and
## created before the players, so gameplay can emit from its first operation.

signal occurred(event: HudEvent)

var match_id: int = 0
var seq: int = 0
var last_event: HudEvent = null
var history: Array[HudEvent] = []
var history_limit: int = 48


func begin_match(p_match_id: int) -> void:
	match_id = p_match_id
	seq = 0
	last_event = null
	history.clear()


func push(p_kind: int, fields: Dictionary = {}) -> HudEvent:
	seq += 1
	var event := HudEvent.new()
	event.kind = p_kind
	event.match_id = match_id
	event.seq = seq
	event.msec = Time.get_ticks_msec()
	for key in fields.keys():
		if key in event:
			event.set(key, fields[key])
		else:
			event.data[key] = fields[key]
	last_event = event
	history.append(event)
	if history.size() > history_limit:
		history.pop_front()
	occurred.emit(event)
	return event


# ---------------------------------------------------------------------------
# Player helpers. All of them are no-ops for invalid players so a freed node can
# never inject a phantom event into the HUD.
# ---------------------------------------------------------------------------
func _valid(p: Node) -> bool:
	return p != null and is_instance_valid(p)


func _pid(p: Node) -> String:
	return String(p.name) if _valid(p) else ""


func _fill_player(event: HudEvent, p: Node) -> void:
	if not _valid(p):
		return
	event.player_id = _pid(p)
	event.team = int(p.get("team"))
	event.index = int(p.get("index"))
	event.is_human = bool(p.get("is_human"))


func _ball_id(ball: Node) -> String:
	return String(ball.name) if _valid(ball) else ""


func _base(kind: int, p: Node) -> Dictionary:
	var fields := {}
	if _valid(p):
		fields["player_id"] = _pid(p)
		fields["team"] = int(p.get("team"))
		fields["index"] = int(p.get("index"))
		fields["is_human"] = bool(p.get("is_human"))
	return fields


# ---------------------------------------------------------------------------
# Match lifecycle
# ---------------------------------------------------------------------------
func match_started() -> HudEvent:
	return push(HudEvent.Kind.MATCH_STARTED, {})


func match_ended(winner_team: int, reason: String, hp0: float, hp1: float) -> HudEvent:
	return push(HudEvent.Kind.MATCH_ENDED, {
		"team": winner_team,
		"reason": reason,
		"amount": hp0,
		"value": int(hp1),
		"data": {"hp_team0": hp0, "hp_team1": hp1},
	})


# ---------------------------------------------------------------------------
# Capture
# ---------------------------------------------------------------------------
func capture_attempted(p: Node, window: float) -> HudEvent:
	var fields := _base(HudEvent.Kind.CAPTURE_ATTEMPTED, p)
	fields["amount"] = window
	return push(HudEvent.Kind.CAPTURE_ATTEMPTED, fields)


func capture_confirmed(p: Node, ball: Node, hp_before: float, hp_after: float,
		charges_before: int, charges_after: int) -> HudEvent:
	var fields := _base(HudEvent.Kind.CAPTURE_CONFIRMED, p)
	fields["hp_before"] = hp_before
	fields["hp_after"] = hp_after
	fields["charges_before"] = charges_before
	fields["charges_after"] = charges_after
	fields["value"] = charges_after - charges_before
	fields["ball_id"] = String(ball.name) if _valid(ball) else ""
	return push(HudEvent.Kind.CAPTURE_CONFIRMED, fields)


func capture_rejected(p: Node, reason: String) -> HudEvent:
	var fields := _base(HudEvent.Kind.CAPTURE_REJECTED, p)
	fields["reason"] = reason
	return push(HudEvent.Kind.CAPTURE_REJECTED, fields)


# ---------------------------------------------------------------------------
# Parry / tapa
# ---------------------------------------------------------------------------
func parry_attempted(p: Node, success: bool, reason: String,
		charges_before: int, charges_after: int) -> HudEvent:
	var fields := _base(HudEvent.Kind.PARRY_ATTEMPTED, p)
	fields["reason"] = reason
	fields["value"] = 1 if success else 0
	fields["charges_before"] = charges_before
	fields["charges_after"] = charges_after
	fields["amount"] = float(maxi(0, charges_before - charges_after))
	return push(HudEvent.Kind.PARRY_ATTEMPTED, fields)


func parry_contact(p: Node, ball: Node, damage: float) -> HudEvent:
	var fields := _base(HudEvent.Kind.PARRY_CONTACT, p)
	fields["ball_id"] = _ball_id(ball)
	fields["amount"] = damage
	return push(HudEvent.Kind.PARRY_CONTACT, fields)


func block_confirmed(p: Node, ball: Node, damage: float) -> HudEvent:
	var fields := _base(HudEvent.Kind.BLOCK_CONFIRMED, p)
	fields["ball_id"] = _ball_id(ball)
	fields["amount"] = damage
	return push(HudEvent.Kind.BLOCK_CONFIRMED, fields)


# ---------------------------------------------------------------------------
# Throw / pass
# ---------------------------------------------------------------------------
func throw_prepared(p: Node, ball: Node) -> HudEvent:
	var fields := _base(HudEvent.Kind.THROW_PREPARED, p)
	fields["ball_id"] = _ball_id(ball)
	return push(HudEvent.Kind.THROW_PREPARED, fields)


func throw_released(p: Node, ball: Node, profile: int, damage: float, airborne: bool) -> HudEvent:
	var fields := _base(HudEvent.Kind.THROW_RELEASED, p)
	fields["ball_id"] = _ball_id(ball)
	fields["value"] = profile
	fields["amount"] = damage
	fields["data"] = {"airborne": airborne}
	return push(HudEvent.Kind.THROW_RELEASED, fields)


func volley_released(p: Node, ball: Node, damage: float) -> HudEvent:
	var fields := _base(HudEvent.Kind.VOLLEY_RELEASED, p)
	fields["ball_id"] = _ball_id(ball)
	fields["amount"] = damage
	return push(HudEvent.Kind.VOLLEY_RELEASED, fields)


func pass_launched(p: Node, target: Node, ball: Node) -> HudEvent:
	var fields := _base(HudEvent.Kind.PASS_LAUNCHED, p)
	fields["other_id"] = _pid(target)
	fields["ball_id"] = _ball_id(ball)
	return push(HudEvent.Kind.PASS_LAUNCHED, fields)


func pass_received(p: Node, ball: Node) -> HudEvent:
	var fields := _base(HudEvent.Kind.PASS_RECEIVED, p)
	fields["ball_id"] = _ball_id(ball)
	return push(HudEvent.Kind.PASS_RECEIVED, fields)


func pass_rejected(p: Node, ball: Node, reason: String) -> HudEvent:
	var fields := _base(HudEvent.Kind.PASS_REJECTED, p)
	fields["ball_id"] = _ball_id(ball)
	fields["reason"] = reason
	return push(HudEvent.Kind.PASS_REJECTED, fields)


# ---------------------------------------------------------------------------
# Damage / KO / special / control
# ---------------------------------------------------------------------------
func damage_applied(p: Node, hp_before: float, hp_after: float, amount: float,
		source: Node = null, ball: Node = null) -> HudEvent:
	var fields := _base(HudEvent.Kind.DAMAGE_APPLIED, p)
	fields["hp_before"] = hp_before
	fields["hp_after"] = hp_after
	fields["amount"] = amount
	fields["other_id"] = _pid(source)
	fields["ball_id"] = _ball_id(ball)
	fields["value"] = 1 if hp_after <= 0.0 else 0
	return push(HudEvent.Kind.DAMAGE_APPLIED, fields)


func knockout(p: Node) -> HudEvent:
	return push(HudEvent.Kind.KNOCKOUT, _base(HudEvent.Kind.KNOCKOUT, p))


func special_used(p: Node, charges_before: int, target_count: int) -> HudEvent:
	var fields := _base(HudEvent.Kind.SPECIAL_USED, p)
	fields["charges_before"] = charges_before
	fields["charges_after"] = 0
	fields["value"] = target_count
	fields["amount"] = 25.0
	return push(HudEvent.Kind.SPECIAL_USED, fields)


func control_changed(old_player: Node, new_player: Node, reason: String) -> HudEvent:
	var fields := _base(HudEvent.Kind.CONTROL_CHANGED, new_player)
	fields["other_id"] = _pid(old_player)
	fields["reason"] = reason
	fields["value"] = 1 if _valid(new_player) and bool(new_player.get("is_human")) else 0
	return push(HudEvent.Kind.CONTROL_CHANGED, fields)


# ---------------------------------------------------------------------------
# Power Clash
# ---------------------------------------------------------------------------
func clash_started(session) -> HudEvent:
	var fields := {
		"value": int(session.id) if session != null else 0,
		"amount": float(session.time_left()) if session != null else 1.0,
		"reason": "sustain",
		"ball_id": String(session.ball_a.name) if session != null and _valid(session.ball_a) else "",
		"other_id": String(session.ball_b.name) if session != null and _valid(session.ball_b) else "",
		"data": {
			"contact": session.contact_point if session != null else Vector3.ZERO,
			"axis": session.axis if session != null else Vector3.RIGHT,
		},
	}
	return push(HudEvent.Kind.CLASH_STARTED, fields)


func clash_ended(run_id: int, reason: String, elapsed: float, relative: float = 0.0) -> HudEvent:
	return push(HudEvent.Kind.CLASH_ENDED, {
		"value": run_id,
		"amount": elapsed,
		"reason": reason,
		"data": {"relative_speed": relative},
	})

