class_name AnimEventDef
extends Resource

## Evento sincronizado dentro de um ActionClipDef.
## O gameplay continua autoridade sobre posse, dano, custos e colisões;
## o AnimationEventSystem usa estes dados apenas para sinalizar o instante visual/mecânico.

enum EventType {
	BALL_ATTACH,
	BALL_RELEASE,
	CATCH_CONTACT,
	PARRY_CONTACT,
	VOLLEY_CONTACT,
	FOOTSTEP,
	TAKEOFF,
	LAND,
	SMEAR_START,
	SMEAR_END,
	AFTERIMAGE,
	HIT_FLASH,
	SFX,
	RECOVERY_END,
}

@export var event_type: EventType = EventType.BALL_RELEASE
## Tempo em segundos relativo ao início do trecho (ou normalizado [0..1] se use_normalized_time = true).
@export var time: float = 0.0
@export var use_normalized_time: bool = false
## Payload opcional (ex.: nome do SFX, nome do socket ou tag de VFX).
@export var tag: String = ""
## Proteção contra disparo duplicado dentro da mesma execução da ação.
@export var fire_once_per_execution: bool = true
## Se verdadeiro, dispara limpeza/fechamento mesmo se a ação for cancelada antes deste instante.
@export var fire_on_cancel: bool = false

func resolve_time_seconds(clip_duration: float) -> float:
	if use_normalized_time:
		return clampf(time, 0.0, 1.0) * maxf(clip_duration, 0.0)
	return maxf(time, 0.0)
