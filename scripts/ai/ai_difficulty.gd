class_name AiDifficulty
extends Resource

## Parametros de dificuldade da IA como dados (.tres), substituindo constantes no codigo.

@export var id: StringName = &"normal"
@export_range(0.05, 0.60, 0.01) var reaction_delay: float = 0.14
@export_range(0.0, 2.5, 0.05) var aim_error: float = 0.65
@export_range(0.0, 1.0, 0.02) var feint_chance: float = 0.18
@export_range(0.0, 1.0, 0.02) var parry_chance: float = 0.65
@export_range(0.0, 1.0, 0.02) var catch_chance: float = 0.55
@export_range(0.0, 1.0, 0.02) var dodge_chance: float = 0.50
@export_range(0.5, 2.0, 0.05) var skill_multiplier: float = 1.0
