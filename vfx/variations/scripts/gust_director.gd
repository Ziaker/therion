extends Node3D

var _t := 0.0

@onready var cam: Camera3D = $Camera3D
@onready var gust_a: MeshInstance3D = $GustA
@onready var gust_b: MeshInstance3D = $GustB
@onready var dust_front: GPUParticles3D = $DustFront
@onready var dust_billows: GPUParticles3D = $DustBillows
@onready var flag: MeshInstance3D = $Flag

func _process(delta: float) -> void:
	_t += delta

	var g: float = clampf(_t / 6.0, 0.0, 1.0)
	var e: float = g * g * (3.0 - 2.0 * g)
	var x: float = lerpf(-14.0, 15.0, e)
	gust_a.position.x = x
	gust_b.position.x = x - 2.0
	dust_front.position.x = x - 0.6
	dust_billows.position.x = x - 0.4

	var flag_mat: ShaderMaterial = flag.mesh.material as ShaderMaterial
	var proximity: float = clampf(1.0 - absf(x + 2.0) / 9.0, 0.0, 1.0)
	flag_mat.set_shader_parameter("wind_strength", 1.3 + 1.2 * proximity)

	var ct: float = clampf(_t / 8.0, 0.0, 1.0)
	var base: Vector3 = Vector3(7.5, 4.6, 14.2).lerp(Vector3(9.6, 4.7, 13.4), ct)
	base += Vector3(sin(_t * 1.7) * 0.03, sin(_t * 2.3 + 0.7) * 0.02, 0.0)
	cam.position = base
	cam.rotation_degrees = Vector3(-5.0, 31.0 + ct * 2.5 + sin(_t * 1.3) * 0.2, 0.0)
