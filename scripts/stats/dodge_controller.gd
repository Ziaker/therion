extends RefCounted
const Rules = preload("res://scripts/stats/stat_rules.gd")
enum State { READY, ACTIVE, RECOVERY }
var _state: int = State.READY
var _remaining: float = 0.0
var _direction := Vector3.ZERO
var _speed: float = 0.0

func request(direction: Vector3, agility: int, alive: bool, grounded: bool,
		playing: bool, action_busy: bool, outer: bool = false) -> bool:
	if _state != State.READY or not alive or not grounded or not playing or action_busy or outer:
		return false
	if not direction.is_finite():
		return false
	var flat := Vector3(direction.x, 0.0, direction.z)
	if flat.length_squared() < 0.000001:
		return false
	_direction = flat.normalized()
	_speed = Rules.run_speed(agility) * Rules.DODGE_SPEED_MULT
	_remaining = Rules.DODGE_DURATION
	_state = State.ACTIVE
	return true

func advance(active_delta: float, sagacity: int) -> void:
	if _state == State.READY or not is_finite(active_delta) or active_delta <= 0.0:
		return
	_remaining = maxf(0.0, _remaining - active_delta)
	if _remaining > 0.000001:
		return
	if _state == State.ACTIVE:
		finish_active(sagacity)
	else:
		clear()

func finish_active(sagacity: int) -> void:
	# Also used when actual movement is interrupted by a wall or loss of ground.
	if _state != State.ACTIVE:
		return
	_state = State.RECOVERY
	_remaining = Rules.dodge_recovery(sagacity)
	_direction = Vector3.ZERO
	_speed = 0.0

func is_active() -> bool:
	return _state == State.ACTIVE

func is_ready() -> bool:
	return _state == State.READY

func movement_intent() -> Vector3:
	return _direction * _speed if is_active() else Vector3.ZERO

func clear() -> void:
	_state = State.READY
	_remaining = 0.0
	_direction = Vector3.ZERO
	_speed = 0.0

func snapshot() -> Dictionary:
	return {"state": _state, "remaining": _remaining, "ready": is_ready(),
		"active": is_active(), "direction": _direction, "speed": _speed}
