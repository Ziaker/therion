class_name HudEvent
extends RefCounted

## Typed HUD event contract.
##
## Gameplay code emits these through HudEventBus at the exact operation that
## produced the outcome. The HUD never infers success from a method call and
## never treats _announce() text as a source of truth.

enum Kind {
	MATCH_STARTED,
	MATCH_ENDED,
	CAPTURE_ATTEMPTED,
	CAPTURE_CONFIRMED,
	CAPTURE_REJECTED,
	PARRY_ATTEMPTED,
	PARRY_CONTACT,
	THROW_PREPARED,
	THROW_RELEASED,
	VOLLEY_RELEASED,
	PASS_LAUNCHED,
	PASS_RECEIVED,
	PASS_REJECTED,
	DAMAGE_APPLIED,
	KNOCKOUT,
	SPECIAL_USED,
	CONTROL_CHANGED,
	CLASH_STARTED,
	CLASH_ENDED,
	BLOCK_CONFIRMED,
}

var kind: int = -1
var match_id: int = 0
var seq: int = 0
var msec: int = 0

var player_id: String = ""
var other_id: String = ""
var ball_id: String = ""
var team: int = -1
var index: int = -1
var is_human: bool = false

var hp_before: float = -1.0
var hp_after: float = -1.0
var charges_before: int = -1
var charges_after: int = -1
var amount: float = 0.0
var value: int = 0
var reason: String = ""

var data: Dictionary = {}


func id() -> String:
	return "%d:%d" % [match_id, seq]


func kind_name() -> String:
	return HudEvent.kind_to_string(kind)


static func kind_to_string(p_kind: int) -> String:
	match p_kind:
		Kind.MATCH_STARTED: return "MATCH_STARTED"
		Kind.MATCH_ENDED: return "MATCH_ENDED"
		Kind.CAPTURE_ATTEMPTED: return "CAPTURE_ATTEMPTED"
		Kind.CAPTURE_CONFIRMED: return "CAPTURE_CONFIRMED"
		Kind.CAPTURE_REJECTED: return "CAPTURE_REJECTED"
		Kind.PARRY_ATTEMPTED: return "PARRY_ATTEMPTED"
		Kind.PARRY_CONTACT: return "PARRY_CONTACT"
		Kind.THROW_PREPARED: return "THROW_PREPARED"
		Kind.THROW_RELEASED: return "THROW_RELEASED"
		Kind.VOLLEY_RELEASED: return "VOLLEY_RELEASED"
		Kind.PASS_LAUNCHED: return "PASS_LAUNCHED"
		Kind.PASS_RECEIVED: return "PASS_RECEIVED"
		Kind.PASS_REJECTED: return "PASS_REJECTED"
		Kind.DAMAGE_APPLIED: return "DAMAGE_APPLIED"
		Kind.KNOCKOUT: return "KNOCKOUT"
		Kind.SPECIAL_USED: return "SPECIAL_USED"
		Kind.CONTROL_CHANGED: return "CONTROL_CHANGED"
		Kind.CLASH_STARTED: return "CLASH_STARTED"
		Kind.CLASH_ENDED: return "CLASH_ENDED"
		Kind.BLOCK_CONFIRMED: return "BLOCK_CONFIRMED"
	return "UNKNOWN"


func to_dict() -> Dictionary:
	return {
		"kind": kind,
		"kind_name": kind_name(),
		"match_id": match_id,
		"seq": seq,
		"id": id(),
		"msec": msec,
		"player_id": player_id,
		"other_id": other_id,
		"ball_id": ball_id,
		"team": team,
		"index": index,
		"is_human": is_human,
		"hp_before": hp_before,
		"hp_after": hp_after,
		"charges_before": charges_before,
		"charges_after": charges_after,
		"amount": amount,
		"value": value,
		"reason": reason,
		"data": data.duplicate(true),
	}


func _to_string() -> String:
	return "HudEvent(%s match=%d seq=%d player=%s hp=%.1f>%.1f charges=%d>%d)" % [
		kind_name(), match_id, seq, player_id, hp_before, hp_after, charges_before, charges_after
	]
