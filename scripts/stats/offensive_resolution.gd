extends RefCounted
## Immutable-by-convention launch payload. Calculate once at actual release,
## not when selecting a target. Caller owns trajectory and physics.
const Rules = preload("res://scripts/stats/stat_rules.gd")

static func snapshot(attack: int, effective_strength: int, airborne: bool = false,
		incoming_speed: float = 0.0, incoming_damage: float = 0.0) -> Dictionary:
	if attack < Rules.Attack.NORMAL or attack > Rules.Attack.SPECIAL:
		return {}
	if attack == Rules.Attack.PARRY and (not is_finite(incoming_speed) or not is_finite(incoming_damage) or incoming_speed < 0.0 or incoming_damage < 0.0):
		return {}
	var strength := clampi(effective_strength, 0, 10)
	return {
		"attack": attack,
		"strength_at_release": strength,
		"nominal_speed": Rules.nominal_speed(attack, strength, incoming_speed, airborne),
		"damage": Rules.attack_damage(attack, strength, incoming_damage),
		"parry_bonus": 8.0 * Rules.damage_mult(strength) if attack == Rules.Attack.PARRY else 0.0,
		"momentum_transfer": Rules.MOMENTUM_TRANSFER if attack in [Rules.Attack.NORMAL, Rules.Attack.AIR, Rules.Attack.OUTER] else 0.0,
	}


## Payload para o arremesso carregado existente: a curva de carga continua
## sendo a nominal aprovada do gameplay; os multiplicadores de STR entram uma
## unica vez, dentro do modulo de regras.
static func scaled(attack: int, effective_strength: int, base_speed: float,
		base_damage: float) -> Dictionary:
	var strength := clampi(effective_strength, 0, 10)
	return {
		"attack": attack,
		"strength_at_release": strength,
		"nominal_speed": maxf(0.0, base_speed) * Rules.speed_mult(strength),
		"damage": maxf(0.0, base_damage) * Rules.damage_mult(strength),
		"parry_bonus": 0.0,
		"momentum_transfer": Rules.MOMENTUM_TRANSFER if attack in [Rules.Attack.NORMAL, Rules.Attack.AIR, Rules.Attack.OUTER] else 0.0,
	}
