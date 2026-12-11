extends RefCounted
## Applies the final visible transform and maintains the hidden aim Camera3D.
## The helper camera is never made current and never receives shake.

var _visible: Camera3D = null
var _aim: Camera3D = null
var _aim_transform := Transform3D()
var _visible_transform := Transform3D()


func setup(p_main: Node, p_camera: Camera3D) -> void:
	_visible = p_camera
	if _aim != null and is_instance_valid(_aim):
		_aim.current = false
		_aim.queue_free()
	_aim = null
	if p_main == null or not is_instance_valid(p_main):
		return

	_aim = Camera3D.new()
	_aim.name = "CameraAimHelper"
	_aim.projection = Camera3D.PROJECTION_PERSPECTIVE
	_aim.fov = 72.0
	_aim.near = 0.05
	_aim.far = 160.0
	_aim.top_level = true
	_aim.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	_aim.current = false
	p_main.add_child(_aim)
	_aim.current = false


func apply(
	visible_tf: Transform3D,
	visible_fov: float,
	aim_tf: Transform3D,
	aim_fov: float,
	shake_offset: Vector3
) -> void:
	var shaken := visible_tf
	shaken.origin += shake_offset
	_visible_transform = shaken
	_aim_transform = aim_tf

	if _visible != null and is_instance_valid(_visible):
		_visible.global_transform = shaken
		_visible.fov = visible_fov

	if _aim != null and is_instance_valid(_aim):
		_aim.global_transform = aim_tf
		_aim.fov = aim_fov
		if _visible != null and is_instance_valid(_visible):
			_aim.near = _visible.near
			_aim.far = _visible.far
		if _aim.current:
			_aim.current = false


func apply_visible(visible_tf: Transform3D, visible_fov: float, shake_offset: Vector3) -> void:
	var shaken := visible_tf
	shaken.origin += shake_offset
	_visible_transform = shaken
	if _visible != null and is_instance_valid(_visible):
		_visible.global_transform = shaken
		_visible.fov = visible_fov


func get_aim_camera() -> Camera3D:
	return _aim


func get_aim_transform() -> Transform3D:
	return _aim_transform


func get_visible_transform() -> Transform3D:
	return _visible_transform


func destroy() -> void:
	if _aim != null and is_instance_valid(_aim):
		_aim.current = false
		_aim.queue_free()
	_aim = null
	_visible = null
