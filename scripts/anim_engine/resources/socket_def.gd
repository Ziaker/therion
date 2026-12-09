class_name SocketDef
extends Resource

## Ponto de ancoragem configurável (bola, captura, tapa, voleio, VFX).
## Substitui offsets fixos hardcoded no player.gd.

enum SocketRole {
	BALL_RIGHT_HAND,
	BALL_LEFT_HAND,
	BALL_TWO_HANDS,
	CATCH_POINT,
	RELEASE_POINT,
	PARRY_CONTACT,
	VOLLEY_CONTACT,
	VFX_ROOT,
}

@export var role: SocketRole = SocketRole.BALL_RIGHT_HAND
## Nome exato do osso no Skeleton3D (deixe vazio para usar fallback_local_pos em modelos sem esqueleto).
@export var bone_name: String = ""
@export var local_offset: Vector3 = Vector3.ZERO
@export var local_rotation_deg: Vector3 = Vector3.ZERO
## Fallback usado quando bone_name está vazio ou o modelo não possui Skeleton3D (ex.: blockout).
@export var fallback_local_pos: Vector3 = Vector3(0.74, 1.15, 0.0)
## Overrides opcionais de offset por ação universal (chave: String nome da ação, valor: Vector3).
@export var per_action_offset_overrides: Dictionary = {}

func get_offset_for_action(action_id: int) -> Vector3:
	var key := AnimActions.action_name(action_id)
	if per_action_offset_overrides.has(key) and per_action_offset_overrides[key] is Vector3:
		return local_offset + (per_action_offset_overrides[key] as Vector3)
	return local_offset
