extends Node3D

const IMPACT_TIME := 1.0
const RING_TIME := 1.8
const SHEET_TIME := 2.1

var _t := 0.0
var _fired := false

@onready var cam: Camera3D = $Camera3D
@onready var ring_a: MeshInstance3D = $RingA
@onready var ring_b: MeshInstance3D = $RingB
@onready var sheet: MeshInstance3D = $Sheet
@onready var blast_fine: GPUParticles3D = $BlastFine
@onready var blast_puffs: GPUParticles3D = $BlastPuffs
@onready var impact_smoke: GPUParticles3D = $ImpactSmoke
@onready var impact_specks: GPUParticles3D = $ImpactSpecks

func _process(delta: float) -> void:
	_t += delta

	var pa: float = clampf((_t - IMPACT_TIME) / RING_TIME, 0.0, 1.0)
	var pb: float = clampf((_t - IMPACT_TIME - 0.08) / (RING_TIME + 0.2), 0.0, 1.0)
	var ps: float = clampf((_t - IMPACT_TIME) / SHEET_TIME, 0.0, 1.0)
	(ring_a.mesh.material as ShaderMaterial).set_shader_parameter("progress", pa)
	(ring_b.mesh.material as ShaderMaterial).set_shader_parameter("progress", pb)
	(sheet.mesh.material as ShaderMaterial).set_shader_parameter("progress", ps)

	if _t >= IMPACT_TIME and not _fired:
		_fired = true
		blast_fine.restart()
		blast_puffs.restart()
		impact_smoke.restart()
		impact_specks.restart()

	var ct: float = clampf(_t / 8.0, 0.0, 1.0)
	var shake: Vector3 = Vector3.ZERO
	var roll: float = 0.0
	if _t > IMPACT_TIME:
		var amp: float = 0.12 * exp(-(_t - IMPACT_TIME) * 5.0)
		shake = Vector3(sin(_t * 93.0) * amp, sin(_t * 71.0 + 1.3) * amp * 0.7, 0.0)
		roll = sin(_t * 83.0 + 0.4) * amp * 1.3

	cam.position = Vector3(5.6, 0.95, 8.4).lerp(Vector3(5.1, 0.9, 7.6), ct) + shake
	cam.look_at(Vector3(0.0, 1.4, 0.0), Vector3.UP)
	cam.rotation.z += roll
