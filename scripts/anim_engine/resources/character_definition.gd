class_name CharacterDefinition
extends Resource

## Definição completa orientada a dados de um personagem jogável ou IA no Dodgeball 3v3.
## Adicionar um novo personagem = criar/salvar um CharacterDefinition (.tres), sem editar player.gd.

@export var id: String = ""
@export var display_name: String = ""
@export_file("*.glb", "*.gltf", "*.tscn", "*.scn") var model_scene_path: String = ""
@export var family_id: String = ""

@export_group("Proporções e Transformação")
@export var model_scale: float = 1.0
@export var facing_yaw_offset_deg: float = 0.0
@export var visual_offset: Vector3 = Vector3.ZERO

@export_group("Colisão Física Aprovada")
@export var inner_collision_size: Vector3 = Vector3(0.9, 1.6, 0.9)
@export var inner_collision_offset: Vector3 = Vector3(0.0, 0.8, 0.0)
@export var outer_scale_multiplier: float = 0.72

@export_group("Perfis de Esqueleto, Animação e Sockets")
@export var skeleton_profile: AnimSkeletonProfile
@export var animation_profile: AnimationProfile
@export var sockets: Array[SocketDef] = []

@export_group("Visual Individual")
@export_range(0.0, 1.0, 0.05) var team_tint_strength: float = 0.0
@export var approved_for_gameplay: bool = false

func get_socket(role: SocketDef.SocketRole) -> SocketDef:
	for s in sockets:
		if s != null and s.role == role:
			return s
	return null
