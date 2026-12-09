extends Resource
## Tuning data for the dynamic action camera.
## The profile only scales intensity between variants; every bounded value lives here.

@export var profile_name := "ACTION"
@export_range(0.0, 2.0, 0.01) var intensity := 1.0

@export_group("FOV")
@export var fov_neutral := 72.0
@export var fov_run_add := 3.0
@export var fov_sprint_add := 2.0
@export var fov_air_add := 4.0
@export var fov_speed_gain := 1.0
@export var fov_response := 7.0
@export var fov_max_continuous_add := 7.0

@export_group("Composition")
@export var distance_gain := 0.035
@export var anticipation_min := 0.3
@export var anticipation_max := 0.8
@export var anticipation_gain := 1.0
@export var pitch_gain := 2.0
@export var yaw_gain := 3.0
@export var roll_gain := 0.75
@export var pitch_response := 6.0
@export var yaw_response := 6.5
@export var roll_response := 7.0
@export var distance_response := 5.0
@export var intent_response := 8.0
@export var position_response := 7.0

@export_group("Motion measurement")
@export var speed_response := 9.0
@export var run_speed := 6.4
@export var sprint_speed := 9.28
@export var turn_threshold_deg := 70.0
@export var turn_cooldown := 0.4
@export var turn_gain := 1.0

@export_group("Impulses")
@export var impulse_gain := 1.0
@export var impulse_fov_gain := 1.0
@export var shake_gain := 1.0
@export var windup_scale := 0.25

@export_group("Experimental (lab-only)")
## Deslocamento lateral do enquadramento (assimetria visual).
@export var look_shift_x := 0.0
## Deslocamento lateral da câmera visível durante desvios (m).
@export var lateral_lead := 0.0
## Elevação extra em situação defensiva (m).
@export var camera_lift := 0.0
## Quanto do yaw é preservado em recuo (0 = comportamento atual, 1 = preserva visão).
@export var backward_yaw_scale := 0.0
## Peso de enquadramento de ameaça (0 = desligado).
@export var threat_bias := 0.0
## Intervalo da referência temporal para detectar mudança de direção (s).
@export var turn_reference_time := 0.12
