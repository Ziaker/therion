class_name AnimActions
extends RefCounted

## Catálogo universal de ações do Dodgeball Character Animation Engine.
## O gameplay só conhece estes IDs — nunca nomes originais de clipes importados.

enum Action {
	IDLE,
	IDLE_HOLD,
	WALK,
	RUN,
	SPRINT,
	STRAFE,
	PICKUP,
	THROW,
	POWER_THROW,
	AIR_THROW,
	PASS,
	CATCH,
	CATCH_FAIL,
	PARRY,
	VOLLEY,
	DODGE,
	JUMP,
	FALL,
	LAND,
	HIT_LIGHT,
	HIT_HEAVY,
	KNOCKBACK,
	KO,
	VICTORY,
	## Carregando a forca do arremesso (pose de preparacao, segura o ultimo quadro).
	CHARGE,
}

const NAMES: Dictionary = {
	Action.IDLE: "IDLE",
	Action.IDLE_HOLD: "IDLE_HOLD",
	Action.WALK: "WALK",
	Action.RUN: "RUN",
	Action.SPRINT: "SPRINT",
	Action.STRAFE: "STRAFE",
	Action.PICKUP: "PICKUP",
	Action.THROW: "THROW",
	Action.POWER_THROW: "POWER_THROW",
	Action.AIR_THROW: "AIR_THROW",
	Action.PASS: "PASS",
	Action.CATCH: "CATCH",
	Action.CATCH_FAIL: "CATCH_FAIL",
	Action.PARRY: "PARRY",
	Action.VOLLEY: "VOLLEY",
	Action.DODGE: "DODGE",
	Action.JUMP: "JUMP",
	Action.FALL: "FALL",
	Action.LAND: "LAND",
	Action.HIT_LIGHT: "HIT_LIGHT",
	Action.HIT_HEAVY: "HIT_HEAVY",
	Action.KNOCKBACK: "KNOCKBACK",
	Action.KO: "KO",
	Action.VICTORY: "VICTORY",
	Action.CHARGE: "CHARGE",
}

## Ações que já possuem mecânica correspondente no gameplay atual (v5).
const IMPLEMENTED_IN_GAMEPLAY: Array[int] = [
	Action.IDLE,
	Action.IDLE_HOLD,
	Action.WALK,
	Action.RUN,
	Action.SPRINT,
	Action.PICKUP,
	Action.THROW,
	Action.AIR_THROW,
	Action.PASS,
	Action.CATCH,
	Action.PARRY,
	Action.VOLLEY,
	Action.JUMP,
	Action.FALL,
	Action.HIT_LIGHT,
	Action.KNOCKBACK,
	Action.KO,
]

## Ações previstas no catálogo universal cuja mecânica ainda não existe ou é opcional.
const PLANNED_OR_OPTIONAL: Array[int] = [
	Action.STRAFE,
	Action.POWER_THROW,
	Action.CATCH_FAIL,
	Action.DODGE,
	Action.LAND,
	Action.HIT_HEAVY,
	Action.VICTORY,
	Action.CHARGE,
]

## Ações mínimas exigidas para considerar um perfil pronto para partida.
const CORE_REQUIRED: Array[int] = [
	Action.IDLE,
	Action.RUN,
	Action.THROW,
	Action.HIT_LIGHT,
	Action.KO,
]

## Prioridade visual padrão (maior interrompe menor).
const DEFAULT_PRIORITY: Dictionary = {
	Action.IDLE: 0,
	Action.IDLE_HOLD: 1,
	Action.WALK: 5,
	Action.STRAFE: 6,
	Action.RUN: 10,
	Action.SPRINT: 12,
	Action.JUMP: 20,
	Action.FALL: 20,
	Action.LAND: 22,
	Action.PICKUP: 30,
	Action.PASS: 40,
	Action.THROW: 45,
	Action.AIR_THROW: 48,
	Action.CHARGE: 44,
	Action.POWER_THROW: 50,
	Action.VOLLEY: 52,
	Action.CATCH: 55,
	Action.CATCH_FAIL: 50,
	Action.PARRY: 58,
	Action.DODGE: 60,
	Action.HIT_LIGHT: 70,
	Action.HIT_HEAVY: 75,
	Action.KNOCKBACK: 80,
	Action.VICTORY: 85,
	Action.KO: 100,
}

## Cadeia de fallbacks aprovados quando uma ação específica não tem clipe próprio.
const FALLBACK_CHAIN: Dictionary = {
	Action.IDLE_HOLD: [Action.IDLE],
	Action.WALK: [Action.RUN, Action.IDLE],
	Action.STRAFE: [Action.RUN, Action.WALK, Action.IDLE],
	Action.SPRINT: [Action.RUN, Action.WALK],
	Action.POWER_THROW: [Action.THROW],
	Action.CHARGE: [Action.THROW],
	Action.AIR_THROW: [Action.THROW],
	Action.PASS: [Action.THROW],
	Action.VOLLEY: [Action.THROW],
	Action.PARRY: [Action.CATCH, Action.THROW],
	Action.CATCH_FAIL: [Action.CATCH, Action.IDLE],
	Action.PICKUP: [Action.IDLE],
	Action.JUMP: [Action.FALL, Action.RUN, Action.IDLE],
	Action.FALL: [Action.JUMP, Action.IDLE],
	Action.LAND: [Action.IDLE],
	Action.HIT_HEAVY: [Action.HIT_LIGHT],
	Action.KNOCKBACK: [Action.HIT_HEAVY, Action.HIT_LIGHT],
	Action.DODGE: [Action.RUN],
	Action.VICTORY: [Action.IDLE],
}

static func action_name(action_id: int) -> String:
	return String(NAMES.get(action_id, "UNKNOWN_%d" % action_id))

static func all_actions() -> Array[int]:
	var out: Array[int] = []
	for k in NAMES.keys():
		out.append(int(k))
	return out

static func is_gameplay_implemented(action_id: int) -> bool:
	return IMPLEMENTED_IN_GAMEPLAY.has(action_id)

static func get_priority(action_id: int) -> int:
	return int(DEFAULT_PRIORITY.get(action_id, 0))

static func get_fallbacks(action_id: int) -> Array:
	return FALLBACK_CHAIN.get(action_id, [])
