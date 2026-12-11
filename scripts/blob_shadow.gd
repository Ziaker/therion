extends Node3D

## Sombra circular basica no chao sob um personagem. Segue o alvo em XZ (posicao
## interpolada), fica rente ao piso e encolhe/clareia quando o alvo sobe (pulo/KO).

const SHADOW_SHADER: Shader = preload("res://shaders/blob_shadow.gdshader")
const FLOOR_Y := 0.05
const MAX_HEIGHT := 3.0

var target: Node3D = null
var radius := 0.7
var base_alpha := 0.5
var _mesh: MeshInstance3D
var _mat: ShaderMaterial


func _ready() -> void:
	top_level = true
	_mat = ShaderMaterial.new()
	_mat.shader = SHADOW_SHADER
	_mesh = MeshInstance3D.new()
	var quad := PlaneMesh.new()
	quad.size = Vector2(2.0, 2.0)
	quad.orientation = PlaneMesh.FACE_Y
	_mesh.mesh = quad
	_mesh.material_override = _mat
	_mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_mesh.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	add_child(_mesh)
	physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF


func _process(_delta: float) -> void:
	if target == null or not is_instance_valid(target) or not target.is_inside_tree():
		visible = false
		return
	if target.get("alive") == false:
		visible = false
		return
	if target.has_method("shadow_radius"):
		radius = target.shadow_radius()
	var xf := target.get_global_transform_interpolated()
	var height := maxf(0.0, xf.origin.y)
	var k := clampf(height / MAX_HEIGHT, 0.0, 1.0)
	global_position = Vector3(xf.origin.x, FLOOR_Y, xf.origin.z)
	scale = Vector3.ONE * radius * (1.0 - 0.35 * k)
	_mat.set_shader_parameter("color", Color(0.0, 0.0, 0.0, base_alpha * (1.0 - 0.75 * k)))
	visible = true
