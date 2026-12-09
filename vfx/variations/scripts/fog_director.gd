extends Node3D

var _t := 0.0

@onready var cam: Camera3D = $Camera3D
@onready var lanes: MeshInstance3D = $Lanes

func _process(delta: float) -> void:
	_t += delta

	var ct: float = clampf(_t / 8.0, 0.0, 1.0)
	cam.position = Vector3(5.4, 1.6, 10.8).lerp(Vector3(7.6, 1.7, 10.0), ct)
	cam.rotation_degrees = Vector3(-2.5, 30.0 + ct * 2.0, 0.0)

	var lane_mat: ShaderMaterial = lanes.mesh.material as ShaderMaterial
	lane_mat.set_shader_parameter("density", lerpf(0.35, 1.0, ct))
