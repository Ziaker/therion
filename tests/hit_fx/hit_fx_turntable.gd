extends Node3D
## Prova de volume 3D v3: mostra o relevo 3D + anel conico de onda de choque girando 360 graus.
## Flags opcionais:
##   -- --cycle                    (alterna os 8 frames durante o giro)
##   -- --tier=light|normal|heavy|ko (visualiza a paleta e dispersao RGB do tier)

const MESHES := [
	preload("res://vfx/hit_fx/meshes/hit_00.res"),
	preload("res://vfx/hit_fx/meshes/hit_01.res"),
	preload("res://vfx/hit_fx/meshes/hit_02.res"),
	preload("res://vfx/hit_fx/meshes/hit_03.res"),
	preload("res://vfx/hit_fx/meshes/hit_04.res"),
	preload("res://vfx/hit_fx/meshes/hit_05.res"),
	preload("res://vfx/hit_fx/meshes/hit_06.res"),
	preload("res://vfx/hit_fx/meshes/hit_07.res"),
]
const TEXS := [
	preload("res://vfx/hit_fx/frames3d/hit_00.png"),
	preload("res://vfx/hit_fx/frames3d/hit_01.png"),
	preload("res://vfx/hit_fx/frames3d/hit_02.png"),
	preload("res://vfx/hit_fx/frames3d/hit_03.png"),
	preload("res://vfx/hit_fx/frames3d/hit_04.png"),
	preload("res://vfx/hit_fx/frames3d/hit_05.png"),
	preload("res://vfx/hit_fx/frames3d/hit_06.png"),
	preload("res://vfx/hit_fx/frames3d/hit_07.png"),
]
const SHADER: Shader = preload("res://vfx/hit_fx/hit_extruded.gdshader")
const RING_SHADER: Shader = preload("res://vfx/hit_fx/hit_shock_ring.gdshader")
const HitBurstScript = preload("res://vfx/hit_fx/hit_burst.gd")

var _pivot: Node3D
var _mesh: MeshInstance3D
var _mat: ShaderMaterial
var _ring: MeshInstance3D
var _ring_mat: ShaderMaterial
var _t := 0.0
var _cycle := false
var _frame := 3
var _tier_name := "normal"


func _ready() -> void:
	for a in OS.get_cmdline_user_args():
		if a == "--cycle":
			_cycle = true
		elif a.begins_with("--tier="):
			_tier_name = a.substr(7).to_lower()

	print("TT_TIER=", _tier_name)
	RenderingServer.set_default_clear_color(Color("#16242a"))
	_build_camera()
	_build_environment()
	_build_stage()

	_pivot = Node3D.new()
	_pivot.position = Vector3(0.0, 1.15, 0.0)
	add_child(_pivot)

	_mesh = MeshInstance3D.new()
	_mesh.mesh = MESHES[_frame]
	_mat = ShaderMaterial.new()
	_mat.shader = SHADER
	_mat.set_shader_parameter("albedo_tex", TEXS[_frame])
	_mat.set_shader_parameter("fade", 1.0)
	_mat.render_priority = 18
	_mesh.material_override = _mat
	_mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_pivot.add_child(_mesh)

	_ring = MeshInstance3D.new()
	_ring.mesh = HitBurstScript._get_or_build_ring_mesh()
	_ring_mat = ShaderMaterial.new()
	_ring_mat.shader = RING_SHADER
	_ring_mat.set_shader_parameter("progress", 0.32)
	_ring_mat.render_priority = 17
	_ring.material_override = _ring_mat
	_ring.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_pivot.add_child(_ring)

	_apply_tier_visuals()


func _apply_tier_visuals() -> void:
	match _tier_name:
		"heavy":
			_mat.set_shader_parameter("bevel_color", Color(1.0, 0.62, 0.24))
			_mat.set_shader_parameter("rim_color", Color(1.0, 0.82, 0.34))
			_mat.set_shader_parameter("chroma_split", 0.0052)
			_ring_mat.set_shader_parameter("edge_color", Color(1.0, 0.66, 0.24))
			_ring_mat.set_shader_parameter("chroma_strength", 0.45)
		"ko":
			_mat.set_shader_parameter("bevel_color", Color(1.0, 0.33, 0.35))
			_mat.set_shader_parameter("rim_color", Color(1.0, 0.55, 0.38))
			_mat.set_shader_parameter("chroma_split", 0.0075)
			_ring_mat.set_shader_parameter("edge_color", Color(1.0, 0.36, 0.42))
			_ring_mat.set_shader_parameter("chroma_strength", 0.68)
		_:
			_mat.set_shader_parameter("bevel_color", Color(0.80, 0.87, 0.95))
			_mat.set_shader_parameter("rim_color", Color(1.0, 0.98, 0.92))
			_mat.set_shader_parameter("chroma_split", 0.0022)
			_ring_mat.set_shader_parameter("edge_color", Color(0.76, 0.90, 1.0))
			_ring_mat.set_shader_parameter("chroma_strength", 0.22)


func _process(delta: float) -> void:
	_t += delta
	_pivot.rotation.y = _t * TAU / 8.0
	_ring_mat.set_shader_parameter("progress", fmod(_t * 0.65, 0.85))
	if _cycle:
		var next_f := int(floor(_t * 3.0)) % MESHES.size()
		if next_f != _frame:
			_frame = next_f
			_mesh.mesh = MESHES[_frame]
			_mat.set_shader_parameter("albedo_tex", TEXS[_frame])
	if _t >= 8.0:
		set_process(false)
		get_tree().quit()


func _build_camera() -> void:
	var cam := Camera3D.new()
	cam.fov = 50.0
	cam.position = Vector3(0.0, 1.55, 4.3)
	add_child(cam)
	cam.look_at(Vector3(0.0, 1.10, 0.0), Vector3.UP)
	cam.current = true


func _build_environment() -> void:
	var env := Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color("#16242a")
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color("#86a2ad")
	env.ambient_light_energy = 0.75
	env.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	var we := WorldEnvironment.new()
	we.environment = env
	add_child(we)
	var key := DirectionalLight3D.new()
	key.rotation_degrees = Vector3(-48.0, -32.0, 0.0)
	key.light_energy = 1.1
	key.light_color = Color("#ffe3bf")
	add_child(key)


func _build_stage() -> void:
	var floor_mesh := PlaneMesh.new()
	floor_mesh.size = Vector2(12.0, 12.0)
	var floor_mat := StandardMaterial3D.new()
	floor_mat.albedo_color = Color("#2e4045")
	floor_mat.roughness = 0.9
	var floor := MeshInstance3D.new()
	floor.mesh = floor_mesh
	floor.material_override = floor_mat
	add_child(floor)
