extends RefCounted

## Compila de antemao os shaders dos efeitos da bola (trail, aneis, sombra, marcador,
## poeira, faiscas, smear). Sem isto o 1o arremesso/quique/impacto da partida
## compila cada shader na hora e a tela trava de 70 a 130 ms por varios quadros.

const SHADERS := [
	"res://shaders/ball_trail_ribbon.gdshader",
	"res://shaders/ball_sonic_ring.gdshader",
	"res://shaders/ball_shock_ring.gdshader",
	"res://shaders/ball_soft_dot.gdshader",
	"res://shaders/ball_smear.gdshader",
	"res://shaders/blob_shadow.gdshader",
	"res://shaders/landing_marker.gdshader",
	"res://vfx/shaders/soft_disc.gdshader",
]

static func warm(host: Node, camera: Camera3D) -> void:
	if host == null or camera == null or not host.is_inside_tree():
		return
	var root := Node3D.new()
	root.name = "BallFxPrewarm"
	host.add_child(root)
	root.top_level = true
	var fwd := -camera.global_basis.z
	root.global_position = camera.global_position + fwd * 2.0
	for path in SHADERS:
		var sh = load(path)
		if sh == null:
			continue
		var m := MeshInstance3D.new()
		var q := QuadMesh.new()
		q.size = Vector2(0.02, 0.02)
		m.mesh = q
		var mat := ShaderMaterial.new()
		mat.shader = sh
		m.material_override = mat
		m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		root.add_child(m)
		# versao com cor de vertice (o trail usa)
		var m2 := MeshInstance3D.new()
		m2.mesh = q
		m2.material_override = mat
		root.add_child(m2)
		m2.position = Vector3(0.05, 0.0, 0.0)
	# particulas (poeira/graos/faiscas): material de processo + passe de desenho
	var p := GPUParticles3D.new()
	p.amount = 4
	p.lifetime = 0.3
	p.one_shot = true
	p.emitting = true
	var ppm := ParticleProcessMaterial.new()
	ppm.initial_velocity_min = 0.1
	ppm.initial_velocity_max = 0.2
	p.process_material = ppm
	var dq := QuadMesh.new()
	dq.size = Vector2(0.02, 0.02)
	var dmat := ShaderMaterial.new()
	dmat.shader = load("res://shaders/ball_soft_dot.gdshader")
	dq.material = dmat
	p.draw_pass_1 = dq
	root.add_child(p)
	host.get_tree().create_timer(0.6).timeout.connect(func() -> void:
		if is_instance_valid(root):
			root.queue_free()
	)
