extends RefCounted
## Orchestrator and public API for the dynamic action camera.
## The integrator owns main/player wiring; this file only reads gameplay state.

const CameraProfiles = preload("res://scripts/camera/camera_profiles.gd")
const CameraProfile = preload("res://scripts/camera/camera_profile.gd")
const CameraContext = preload("res://scripts/camera/camera_context.gd")
const CameraComposer = preload("res://scripts/camera/camera_composer.gd")
const CameraSafety = preload("res://scripts/camera/camera_safety.gd")
const CameraRig = preload("res://scripts/camera/camera_rig.gd")

const BASE_FOV := 72.0
const BASE_CAMERA_OFFSET := Vector3(4.0, 2.0, 1.0)
const BASE_LOOK_OFFSET := Vector3(-1.8, -0.45, 0.0)
const CYCLE_PROFILES := ["ACTION", "TACTICAL", "CINEMATIC"]

var _main: Node = null
var _camera: Camera3D = null
var _context: CameraContext = null
var _composer: CameraComposer = null
var _safety: CameraSafety = null
var _rig: CameraRig = null

var _profiles: Dictionary = {}
var _profile_name := "ACTION"
var _enabled := true
var _debug := false
var _ready := false
var _needs_snap := true

var _move_basis := Basis()
var _focus_point := Vector3.ZERO


func _init() -> void:
	var flat_forward := Vector3(
		BASE_LOOK_OFFSET.x - BASE_CAMERA_OFFSET.x,
		0.0,
		BASE_LOOK_OFFSET.z - BASE_CAMERA_OFFSET.z
	).normalized()
	_move_basis = Basis.looking_at(flat_forward, Vector3.UP)
	_profiles = {
		"TACTICAL": CameraProfiles.make("TACTICAL"),
		"ACTION": CameraProfiles.make("ACTION"),
		"CINEMATIC": CameraProfiles.make("CINEMATIC"),
		"KINETIC": CameraProfiles.make("KINETIC"),
		"TACTICAL+": CameraProfiles.make("TACTICAL+")
	}


func setup(p_main: Node, p_camera: Camera3D) -> void:
	if p_main == null or not is_instance_valid(p_main):
		return
	if p_camera == null or not is_instance_valid(p_camera):
		return
	if _rig != null:
		_rig.destroy()
	_ready = false
	_main = p_main
	_camera = p_camera
	_context = CameraContext.new()
	_composer = CameraComposer.new()
	var profile_resource = _profiles.get(_profile_name, null)
	if profile_resource == null:
		_profile_name = "ACTION"
		profile_resource = _profiles.get(_profile_name, null)
	_composer.setup(profile_resource)
	_safety = CameraSafety.new()
	_safety.setup(_main, _camera)
	_rig = CameraRig.new()
	_rig.setup(_main, _camera)
	_ready = true
	_needs_snap = true
	if _enabled:
		snap()


func set_enabled(value: bool) -> void:
	if _enabled == value:
		return
	_enabled = value
	if not _ready:
		return
	if not _enabled:
		if _composer != null:
			_composer.reset()
		if _safety != null:
			_safety.reset()
		if _camera != null and is_instance_valid(_camera):
			_camera.fov = BASE_FOV
	else:
		_needs_snap = true


func is_enabled() -> bool:
	return _enabled


func set_profile(name: String) -> bool:
	if name.is_empty() or _profiles.is_empty():
		return false
	var key := name.to_upper()
	if not _profiles.has(key):
		return false
	var profile_resource = _profiles[key]
	if profile_resource == null:
		return false
	_profile_name = key
	if _composer != null:
		_composer.set_profile(profile_resource)
	return true


func cycle_profile() -> String:
	var index := CYCLE_PROFILES.find(_profile_name)
	index = (index + 1) % CYCLE_PROFILES.size()
	var next_name: String = CYCLE_PROFILES[index]
	if set_profile(next_name):
		return _profile_name
	return _profile_name


func get_profile_name() -> String:
	return _profile_name


func snap() -> void:
	if not _enabled or not _ready or _composer == null or _context == null:
		return
	_composer.reset()
	_context.capture(_main)
	_composer.evaluate(_context, 0.0, true, true)
	_apply_frame(0.0, true)
	_needs_snap = false


func update(delta: float) -> void:
	if not _enabled or not _ready:
		return
	if _main == null or not is_instance_valid(_main):
		return
	if _camera == null or not is_instance_valid(_camera):
		return
	if _context == null or _composer == null or _safety == null or _rig == null:
		return
	var dt := delta
	if not is_finite(dt):
		return
	dt = clampf(dt, 0.0, 0.25)
	if dt <= 0.0:
		if _needs_snap:
			snap()
		return

	_context.capture(_main)
	var snap_frame := _needs_snap
	_composer.evaluate(_context, dt, snap_frame, snap_frame)
	_apply_frame(dt, snap_frame)
	_needs_snap = false


func _apply_frame(dt: float, snap_frame: bool) -> void:
	if _context == null or _composer == null or _safety == null or _rig == null:
		return
	var pivot := _context.pivot
	var safe_visible := _safety.resolve(
		pivot,
		_composer.visible_transform.origin,
		dt if not snap_frame else 0.0
	)
	var safe_aim := _safety.resolve_aim(
		pivot,
		_composer.aim_transform.origin,
		dt if not snap_frame else 0.0
	)

	var visible := _composer.visible_transform
	visible.origin = safe_visible + _composer.shake_offset
	var aim := _composer.aim_transform
	aim.origin = safe_aim
	var visible_fov := CameraSafety.clamp_fov(_composer.visible_fov)
	var aim_fov := CameraSafety.clamp_fov(_composer.aim_fov)

	# Shake entra ANTES da validação final: o solver volumétrico é a última palavra.
	var aspect := 16.0 / 9.0
	if _camera != null and is_instance_valid(_camera) and _camera.is_inside_tree():
		var vsize := _camera.get_viewport().get_visible_rect().size
		if vsize.y > 1.0:
			aspect = vsize.x / vsize.y
	visible.origin = _safety.resolve_final(pivot, visible.origin, visible_fov, aspect)

	_rig.apply(visible, visible_fov, aim, aim_fov, Vector3.ZERO)
	_focus_point = pivot
	_safety.update_screen(_camera, _focus_point, _context.focus as Node3D)

	if not _safety.focus_on_screen and _safety.screen_severity > 0.001:
		var origin := visible.origin
		var current_look := origin - visible.basis.z * 4.5
		var corrected_look := _safety.bias_look(current_look, _focus_point)
		var corrected_direction := corrected_look - origin
		if corrected_direction.length_squared() > 0.0001:
			var corrected := Transform3D(
				Basis.looking_at(corrected_direction.normalized(), Vector3.UP),
				origin
			)
			_rig.apply_visible(corrected, visible_fov, Vector3.ZERO)
			_safety.update_screen(_camera, _focus_point, _context.focus as Node3D)


func add_impulse(kind: String, strength: float = 1.0, data: Dictionary = {}) -> void:
	if not _enabled or not _ready or _composer == null:
		return
	_composer.add_impulse(kind, strength, data)


func set_clash_envelope(value: float) -> void:
	if not _enabled or not _ready or _composer == null:
		return
	_composer.set_clash_envelope(value)


func set_clash_context(contact: Vector3, value: float) -> void:
	if not _enabled or not _ready or _composer == null:
		return
	_composer.set_clash_context(contact, value)


func get_aim_camera() -> Camera3D:
	if _rig == null:
		return null
	return _rig.get_aim_camera()


func get_aim_transform() -> Transform3D:
	if _rig == null:
		return Transform3D()
	return _rig.get_aim_transform()


func get_movement_basis() -> Basis:
	return _move_basis


func get_metrics() -> Dictionary:
	var fov_now := BASE_FOV
	var camera_position := Vector3.ZERO
	if _camera != null and is_instance_valid(_camera):
		fov_now = _camera.fov
		camera_position = _camera.global_position

	var focus_id := 0
	var focus_position := Vector3.ZERO
	var threat_count := 0
	var threat_risk := 0.0
	var threat_ttc := 999.0
	var threat_kind := ""
	if _context != null:
		focus_id = _context.focus_id
		focus_position = _context.focus_pos if _context.has_focus else _context.pivot
		threat_count = _context.threat_count
		threat_risk = _context.threat_risk
		threat_ttc = _context.threat_ttc
		threat_kind = _context.threat_kind

	var fov_target_value := fov_now
	var speed_value := 0.0
	var speed_norm_value := 0.0
	var yaw_value := 0.0
	var roll_value := 0.0
	var pitch_value := 0.0
	var shake_value := 0.0
	var drift_value := 0.0
	if _composer != null:
		fov_target_value = _composer.fov_target
		speed_value = _composer.speed
		speed_norm_value = _composer.speed_norm
		yaw_value = _composer.yaw_deg
		roll_value = _composer.roll_deg
		pitch_value = _composer.pitch_deg
		shake_value = _composer.shake
		drift_value = _composer.drift

	var focus_screen_value := Vector2(0.5, 0.5)
	var focus_on_screen_value := true
	var collision_value := false
	var final_blocked_value := false
	var final_correction_value := 0.0
	if _safety != null:
		focus_screen_value = _safety.focus_screen
		focus_on_screen_value = _safety.focus_on_screen
		collision_value = _safety.blocked
		final_blocked_value = _safety.final_blocked
		final_correction_value = _safety.final_correction

	return {
		"profile": _profile_name,
		"enabled": _enabled,
		"fov": fov_now,
		"fov_target": fov_target_value,
		"speed": speed_value,
		"speed_norm": speed_norm_value,
		"yaw_deg": yaw_value,
		"roll_deg": roll_value,
		"pitch_deg": pitch_value,
		"shake": shake_value,
		"focus_id": focus_id,
		"focus_screen": focus_screen_value,
		"focus_on_screen": focus_on_screen_value,
		"collision": collision_value,
		"final_blocked": final_blocked_value,
		"final_correction": final_correction_value,
		"camera_pos": camera_position,
		"focus_pos": focus_position,
		"threat_count": threat_count,
		"threat_risk": threat_risk,
		"threat_ttc": threat_ttc,
		"threat_kind": threat_kind,
		"drift": drift_value
	}


func set_debug_enabled(value: bool) -> void:
	_debug = value


func destroy() -> void:
	if _rig != null:
		_rig.destroy()
		_rig = null
	_ready = false
	_main = null
	_camera = null


func adjust(param: String, amount: float) -> void:
	if not is_finite(amount) or _profiles.is_empty():
		return
	var profile_resource = _profiles.get(_profile_name, null)
	var p := profile_resource as CameraProfile
	if p == null:
		return
	match param.to_lower():
		"fov_speed_gain":
			p.fov_speed_gain = clampf(p.fov_speed_gain + amount, 0.0, 3.0)
		"distance_gain":
			p.distance_gain = clampf(p.distance_gain + amount, 0.0, 0.04)
		"anticipation_gain":
			p.anticipation_gain = clampf(p.anticipation_gain + amount, 0.0, 2.0)
		"yaw_gain":
			p.yaw_gain = clampf(p.yaw_gain + amount, 0.0, 3.0)
		"roll_gain":
			p.roll_gain = clampf(p.roll_gain + amount, 0.0, 0.75)
		"intensity":
			p.intensity = clampf(p.intensity + amount, 0.0, 2.0)
		"pitch_gain":
			p.pitch_gain = clampf(p.pitch_gain + amount, 0.0, 3.0)
		"shake_gain":
			p.shake_gain = clampf(p.shake_gain + amount, 0.0, 2.0)
		"impulse_gain":
			p.impulse_gain = clampf(p.impulse_gain + amount, 0.0, 2.0)
		"look_shift_x":
			p.look_shift_x = clampf(p.look_shift_x + amount, -1.0, 1.0)
		"lateral_lead":
			p.lateral_lead = clampf(p.lateral_lead + amount, 0.0, 1.0)
		"camera_lift":
			p.camera_lift = clampf(p.camera_lift + amount, 0.0, 2.0)
		"threat_bias":
			p.threat_bias = clampf(p.threat_bias + amount, 0.0, 1.5)


func get_profile_resource() -> Resource:
	return _profiles.get(_profile_name, null)


## Salva o Resource do perfil atual (laboratório). Retorna o caminho em caso de sucesso.
func save_profile(path: String) -> String:
	var p := get_profile_resource()
	if p == null or path.is_empty():
		return ""
	var err := ResourceSaver.save(p, path)
	if err != OK:
		return ""
	return path


func profile_names() -> PackedStringArray:
	return PackedStringArray(_profiles.keys())


