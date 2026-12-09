extends RefCounted
## Pure decision only. Integration owns ball transitions, HP, charges, events.
const Rules = preload("res://scripts/stats/stat_rules.gd")
enum Outcome { INVALID, PARRY, CATCH, BLOCK, HIT }

static func resolve(effective: Vector4i, incoming_velocity: Vector3, raw_damage: float,
		eligible_contact: bool, parry_active_and_eligible: bool,
		catch_active_and_eligible: bool) -> Dictionary:
	var result := {"outcome": Outcome.INVALID, "damage": 0, "charge_delta": 0,
		"knockback_mult": 0.0, "capture": false, "neutralize_ball": false,
		"incoming_speed": 0.0, "catch_limit": Rules.catch_limit(effective.x)}
	if not eligible_contact or not incoming_velocity.is_finite() or not is_finite(raw_damage) or raw_damage < 0.0:
		return result
	var speed := incoming_velocity.length()
	if not is_finite(speed):
		return result
	result["incoming_speed"] = speed
	if parry_active_and_eligible:
		result["outcome"] = Outcome.PARRY
		return result
	if catch_active_and_eligible:
		# Small numeric tolerance, not an additional gameplay grace interval.
		if speed <= float(result["catch_limit"]) + 0.00001:
			result["outcome"] = Outcome.CATCH
			result["charge_delta"] = 1
			result["capture"] = true
			return result
		result["outcome"] = Outcome.BLOCK
		result["damage"] = Rules.final_damage(raw_damage, 1.0 - Rules.block_reduction(effective.y))
		result["knockback_mult"] = Rules.BLOCK_KNOCKBACK_MULT * Rules.knockback_mult(effective.w)
		result["neutralize_ball"] = true
		return result
	result["outcome"] = Outcome.HIT
	result["damage"] = Rules.final_damage(raw_damage)
	result["knockback_mult"] = Rules.knockback_mult(effective.w)
	return result

static func knockback_vector(incoming_velocity: Vector3, multiplier: float) -> Vector3:
	# Matches existing main/player horizontal projection (no renormalization).
	if not incoming_velocity.is_finite() or not is_finite(multiplier) or multiplier <= 0.0 or incoming_velocity.length_squared() <= 0.1:
		return Vector3.ZERO
	var impulse := incoming_velocity.normalized() * clampf(incoming_velocity.length() * 0.42, 4.0, 9.5)
	return Vector3(impulse.x, 0.0, impulse.z) * multiplier
