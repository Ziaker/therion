extends Node3D

var _t := 0.0

@onready var cam: Camera3D = $Camera3D
@onready var vortex_a: MeshInstance3D = $VortexA
@onready var vortex_b: MeshInstance3D = $VortexB
@onready var vortex_ground: MeshInstance3D = $VortexGround
@onready var swirl_rig: Node3D = $SwirlRig

func _process(delta: float) -> void:
	_t += delta

	var ct: float = clampf(_t / 8.0, 0.0, 1.0)
	var ang: float = deg_to_rad(20.0 - 26.0 * ct)
	var radius: float = 8.2
	var height: float = lerpf(2.2, 2.9, ct)
	cam.position = Vector3(sin(ang) * radius, height, cos(ang) * radius)
	cam.look_at(Vector3(0.0, 2.5, 0.0), Vector3.UP)

	var intensity: float = clampf(_t / 1.6, 0.0, 1.0) * clampf((8.2 - _t) / 1.2, 0.0, 1.0)
	intensity *= 0.85 + 0.15 * sin(_t * 1.3)

	var quads: Array[MeshInstance3D] = [vortex_a, vortex_b]
	for node in quads:
		var mat: ShaderMaterial = node.mesh.material as ShaderMaterial
		mat.set_shader_parameter("density", intensity)
		node.scale = Vector3.ONE * lerpf(0.78, 1.0, intensity)

	var ground_mat: ShaderMaterial = vortex_ground.mesh.material as ShaderMaterial
	ground_mat.set_shader_parameter("density", intensity)

	swirl_rig.rotation.y += delta * 2.6 * (0.4 + 0.6 * intensity)
