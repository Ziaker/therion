extends RefCounted
const Rules = preload("res://scripts/stats/stat_rules.gd")
const POSITIVE_NAMES := ["Power Up", "Fortify", "Haste", "Focus"]
const NEGATIVE_NAMES := ["Weaken", "Exposed", "Slow", "Disoriented"]
var _stages := Vector4i.ZERO
var _remaining: Array[float] = [0.0, 0.0, 0.0, 0.0]

func stage(attribute: int) -> int:
	return _stages[attribute] if attribute >= 0 and attribute < 4 else 0

func effective(base: Vector4i) -> Vector4i:
	var result := base
	for i in range(4):
		result[i] = clampi(base[i] + _stages[i], 0, 10)
	return result

func apply(attribute: int, amount: int, duration: float = Rules.MODIFIER_DURATION) -> bool:
	if attribute < 0 or attribute >= 4 or amount == 0 or absi(amount) > 2:
		return false
	if not is_finite(duration) or duration <= 0.0:
		return false
	# Signed shared slot per attribute. Cancellation/reapplication refreshes
	# the surviving nonzero stage using this application duration.
	_stages[attribute] = clampi(_stages[attribute] + amount, -2, 2)
	_remaining[attribute] = duration if _stages[attribute] != 0 else 0.0
	return true

func advance(active_delta: float) -> void:
	if not is_finite(active_delta) or active_delta <= 0.0:
		return
	for i in range(4):
		if _stages[i] == 0:
			continue
		_remaining[i] = maxf(0.0, _remaining[i] - active_delta)
		if _remaining[i] <= 0.000001:
			_stages[i] = 0
			_remaining[i] = 0.0

func clear() -> void:
	_stages = Vector4i.ZERO
	_remaining = [0.0, 0.0, 0.0, 0.0]

func snapshot() -> Array[Dictionary]:
	var result: Array[Dictionary] = []
	for i in range(4):
		if _stages[i] == 0:
			continue
		result.append({"attribute": i, "stage": _stages[i], "remaining": _remaining[i],
			"name": POSITIVE_NAMES[i] if _stages[i] > 0 else NEGATIVE_NAMES[i]})
	return result
