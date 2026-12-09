extends Node3D

## Sombra de contato suave (blob branco) sob a bola.
## Vive em coordenadas de mundo via top_level, com raycast vertical pré-alocado.

const SHADOW_SHADER: Shader = preload("res://shaders/ball_contact_shadow.gdshader")
const MAX_HEIGHT := 2.4
const QUERY_INTERVAL := 0.06
const FLOOR_MASK := 1

var _mesh: MeshInstance3D
var _mat: ShaderMaterial
var _ray := PhysicsRayQueryParameters3D.new()
var _query_cd := 0.0
var _has_floor := false
var _floor_point := Vector3.ZERO
var _last_query := Vector3(9999.0, 9999.0, 9999.0)

func _ready() -> void:
	top_level = true
	global_transform = Transform3D.IDENTITY
	visible = false
	_ray.collision_mask = FLOOR_MASK
	_ray.collide_with_bodies = true
	_ray.collide_with_areas = false
	_ray.hit_from_inside = false

	_mat = ShaderMaterial.new()
	_mat.shader = SHADOW_SHADER
	_mat.set_shader_parameter("color", Color(0.96, 0.97, 0.98, 0.30))

	_mesh = MeshInstance3D.new()
	var quad := PlaneMesh.new()
	quad.size = Vector2(1.0, 1.0)
	quad.orientation = PlaneMesh.FACE_Y
	_mesh.mesh = quad
	_mesh.material_override = _mat
	_mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_mesh.extra_cull_margin = 4.0
	add_child(_mesh)

func update_shadow(ball_pos: Vector3, enabled: bool, delta: float) -> void:
	if not enabled or not is_inside_tree():
		hide_shadow()
		return

	_query_cd = maxf(0.0, _query_cd - delta)
	if _query_cd <= 0.0 or ball_pos.distance_squared_to(_last_query) > 0.16:
		_query_cd = QUERY_INTERVAL
		_last_query = ball_pos
		_ray.from = ball_pos + Vector3(0.0, 0.06, 0.0)
		_ray.to = ball_pos + Vector3(0.0, -3.2, 0.0)
		var world := get_world_3d()
		if world == null or world.direct_space_state == null:
			visible = false
			return
		var hit: Dictionary = world.direct_space_state.intersect_ray(_ray)
		_has_floor = not hit.is_empty()
		if _has_floor:
			_floor_point = hit.get("position", Vector3.ZERO)

	if not _has_floor:
		visible = false
		return

	var height := maxf(0.0, ball_pos.y - _floor_point.y)
	if height > MAX_HEIGHT:
		visible = false
		return

	var k := clampf(height / MAX_HEIGHT, 0.0, 1.0)
	global_position = Vector3(_floor_point.x, _floor_point.y + 0.018, _floor_point.z)
	scale = Vector3.ONE * (0.62 + 0.50 * k)
	_mat.set_shader_parameter("color", Color(0.96, 0.97, 0.98, 0.34 * (1.0 - k) * (1.0 - k)))
	visible = true

func hide_shadow() -> void:
	visible = false
	_has_floor = false
	_query_cd = 0.0
	_last_query = Vector3(9999.0, 9999.0, 9999.0)


