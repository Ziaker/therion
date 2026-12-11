extends RefCounted
## Pure math; no Nodes, random numbers, clock, physics or shared mutable state.
enum Attribute { STR, DEF, AGI, SAG }
enum Attack { NORMAL, AIR, OUTER, VOLLEY, PARRY, PASS, SPECIAL }
const HP_BASE: int = 80
const POINT_BUDGET: int = 20
const MODIFIER_DURATION: float = 6.0
const CATCH_WINDOW: float = 0.28
const CATCH_COOLDOWN: float = 0.45
const PARRY_WINDOW: float = 0.24
const PARRY_COOLDOWN: float = 0.55
const PARRY_COST: int = 1
const SPECIAL_MAX: int = 4
const DODGE_DURATION: float = 0.24
const DODGE_SPEED_MULT: float = 1.25
const SPRINT_MULT: float = 1.45
const MOMENTUM_TRANSFER: float = 0.35
const BLOCK_KNOCKBACK_MULT: float = 0.60

static func max_hp(base_def: int) -> int:
	return HP_BASE + 4 * clampi(base_def, 0, 10)

static func speed_mult(strength: int) -> float:
	return 0.85 + 0.03 * clampi(strength, 0, 10)

static func damage_mult(strength: int) -> float:
	return 0.80 + 0.04 * clampi(strength, 0, 10)

static func catch_limit(strength: int) -> float:
	return 24.0 + 1.2 * clampi(strength, 0, 10)

static func block_reduction(defense: int) -> float:
	return 0.30 + 0.04 * clampi(defense, 0, 10)

static func run_speed(agility: int, outer: bool = false) -> float:
	return (4.8 if outer else 6.4) * (0.80 + 0.04 * clampi(agility, 0, 10))

static func sprint_speed(agility: int, outer: bool = false) -> float:
	return run_speed(agility, outer) * SPRINT_MULT

static func jump_velocity(agility: int) -> float:
	return 9.2 * (0.85 + 0.03 * clampi(agility, 0, 10))

## Fracao do ACCEL que vale no ar (criador, 2026-12-11): minimo 30% ao pular + 5% por ponto de AGI.
static func air_control(agility: int) -> float:
	return 0.30 + 0.05 * clampi(agility, 0, 10)

static func dodge_recovery(sagacity: int) -> float:
	return 1.8 - 0.10 * clampi(sagacity, 0, 10)

static func knockback_mult(sagacity: int) -> float:
	return 1.20 - 0.04 * clampi(sagacity, 0, 10)

static func nominal_speed(attack: int, strength: int, incoming_speed: float = 0.0, airborne: bool = false) -> float:
	# PARRY: preserve old clamped nominal reference, then apply STR once.
	# It is NOT a cap on the actual ballistic launch velocity.
	match attack:
		Attack.NORMAL, Attack.OUTER:
			return 22.0 * (1.12 if airborne else 1.0) * speed_mult(strength)
		Attack.AIR:
			return 22.0 * 1.12 * speed_mult(strength)
		Attack.VOLLEY:
			return 27.5 * speed_mult(strength)
		Attack.PARRY:
			if not is_finite(incoming_speed) or incoming_speed < 0.0:
				return 0.0
			return clampf(maxf(incoming_speed * 1.32, 26.5), 26.5, 34.0) * speed_mult(strength)
		Attack.PASS:
			return 16.0
		_:
			return 0.0

static func attack_damage(attack: int, strength: int, incoming_damage: float = 0.0) -> float:
	# Do not round here: keep payload precision through flight and ricochet.
	var mult := damage_mult(strength)
	match attack:
		Attack.NORMAL:
			return 20.0 * mult
		Attack.AIR:
			return 25.0 * mult
		Attack.OUTER:
			return 12.0 * mult
		Attack.VOLLEY:
			return 26.0 * mult
		Attack.PARRY:
			if not is_finite(incoming_damage) or incoming_damage < 0.0:
				return 0.0
			return clampf(incoming_damage + 8.0 * mult, 24.0, 42.0)
		Attack.SPECIAL:
			return 25.0
		_:
			return 0.0

static func final_damage(raw: float, multiplier: float = 1.0) -> int:
	if not is_finite(raw) or not is_finite(multiplier) or raw <= 0.0 or multiplier <= 0.0:
		return 0
	return maxi(1, int(floor(raw * multiplier + 0.5)))

static func resolve(base: Vector4i, effective: Vector4i) -> Dictionary:
	return {
		"base": base, "effective": effective,
		"max_hp": max_hp(base.y),
		"throw_speed": nominal_speed(Attack.NORMAL, effective.x),
		"throw_damage": attack_damage(Attack.NORMAL, effective.x),
		"catch_limit": catch_limit(effective.x),
		"block_reduction": block_reduction(effective.y),
		"run_speed": run_speed(effective.z),
		"outer_speed": run_speed(effective.z, true),
		"sprint_speed": sprint_speed(effective.z),
		"jump_velocity": jump_velocity(effective.z),
		"dodge_recovery": dodge_recovery(effective.w),
		"knockback_mult": knockback_mult(effective.w),
	}

## C: embalo do sprint (criador, 2026-12-11): 2%/s + 2%/s por ponto de AGI sobre a velocidade base de sprint.
static func sprint_bonus_rate(agility: int) -> float:
	return 0.02 + 0.02 * clampi(agility, 0, 10)
