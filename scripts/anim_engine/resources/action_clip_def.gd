class_name ActionClipDef
extends Resource

## Define como uma ação universal (AnimActions.Action) é reproduzida a partir de um clipe real
## importado no AnimationPlayer, incluindo recorte, time warping, root motion e eventos.

enum LoopPolicy {
	USE_CLIP_DEFAULT,
	FORCE_NONE,
	FORCE_LINEAR,
	FORCE_PINGPONG,
}

enum RootMotionPolicy {
	IGNORE_HORIZONTAL,  # Padrão seguro: CharacterBody3D controla XZ, preserva pulo vertical visual
	IGNORE_ALL,         # Zera deslocamento XYZ do osso raiz (útil quando física controla salto)
	ALLOW_HORIZONTAL,   # Uso explícito apenas em ações aprovadas
	ALLOW_ALL,          # Uso explícito apenas em ações aprovadas
}

@export var action: AnimActions.Action = AnimActions.Action.IDLE
## Nome exato retornado por AnimationPlayer.get_animation_list() (ex.: "Armature_001|Armature|cm_00_0137_00").
## Não usar o nome "amigável" do arquivo fonte: o importador do Godot prefixa com Armature/Skeleton e troca "." por "_".
@export var clip_name: String = ""
## Recorte opcional do clipe (segundos). slice_end < 0 significa "até o final do clipe".
@export var slice_start: float = 0.0
@export var slice_end: float = -1.0
@export var loop_policy: LoopPolicy = LoopPolicy.USE_CLIP_DEFAULT
@export_range(0.05, 6.0, 0.05) var playback_speed: float = 1.0
## Duração alvo mecânica em segundos (> 0 ajusta automaticamente a velocidade para encaixar no gameplay).
@export var target_mechanical_duration: float = 0.0
## Curva opcional de time warping (eixo X = progresso [0..1], eixo Y = multiplicador de velocidade).
@export var time_warp_curve: Curve
## Ao terminar o clipe, segura o ultimo quadro (acao continua travada ate cancel_action/outra acao).
@export var hold_last_frame: bool = false
@export_range(0.0, 1.0, 0.01) var blend_in: float = 0.10
@export_range(0.0, 1.0, 0.01) var blend_out: float = 0.10
## Grupo de ossos do AnimSkeletonProfile para bone masking (vazio = corpo inteiro).
@export var bone_mask_group: String = ""
## Se >= 0, sobrescreve AnimActions.DEFAULT_PRIORITY.
@export var priority_override: int = -1
@export var root_motion_policy: RootMotionPolicy = RootMotionPolicy.IGNORE_HORIZONTAL
@export var events: Array[AnimEventDef] = []
## Sugestões automáticas iniciam com approved = false até revisão visual no Studio.
@export var approved: bool = false
@export_multiline var notes: String = ""

func get_effective_priority() -> int:
	if priority_override >= 0:
		return priority_override
	return AnimActions.get_priority(action)

func get_slice_duration(full_clip_length: float) -> float:
	var start_t := maxf(slice_start, 0.0)
	var end_t := full_clip_length if slice_end < 0.0 else minf(slice_end, full_clip_length)
	return maxf(end_t - start_t, 0.0)

func get_effective_speed(full_clip_length: float) -> float:
	if target_mechanical_duration > 0.001:
		var slice_len := get_slice_duration(full_clip_length)
		if slice_len > 0.001:
			return slice_len / target_mechanical_duration
	return maxf(playback_speed, 0.05)
