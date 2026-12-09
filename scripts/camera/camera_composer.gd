extends RefCounted
## Base composition, continuous modifiers and event impulses.
## Cosmetic values are bounded here; camera_safety is the last line of defence.

const CameraProfile = preload("res://scripts/camera/camera_profile.gd")
const CameraContext = preload("res://scripts/camera/camera_context.gd")
const CameraNoise = preload("res://scripts/camera/camera_noise.gd")
const CameraSafety = preload("res://scripts/camera/camera_safety.gd")

const BASE_CAMERA_OFFSET := Vector3(4.0, 2.0, 1.0)
const BASE_LOOK_OFFSET := Vector3(-1.8, -0.45, 0.0)
const UP := Vector3.UP
const NOISE_SEED := 0x51A7C0DE

const MAX_FRAME_DISPLACEMENT := 2.5
const MAX_CONTINUOUS_FOV_ADD := 7.0
const MAX_IMPULSE_PUSH := 0.35
const MAX_IMPULSE_FOV := 12.0
const MAX_SHAKE := 0.5
const IMPULSE_KIND_COUNT := 11

var profile: CameraProfile = null

var aim_transform := Transform3D()
var visible_transform := Transform3D()
var aim_fov := 72.0
var visible_fov := 72.0
var fov_target := 72.0

var speed := 0.0
var speed_norm := 0.0
var yaw_deg := 0.0
var pitch_deg := 0.0
var roll_deg := 0.0
var shake := 0.0
var shake_offset := Vector3.ZERO
var drift := 0.0
var windup := false
var movement_basis := Basis()
var clash_envelope := 0.0
var clash_contact := Vector3.ZERO
var clash_offset := Vector3.ZERO

var _noise := CameraNoise.new(NOISE_SEED)
var _time := 0.0

var _has_focus_history := false
var _last_focus_pos := Vector3.ZERO
var _last_focus_id := 0
var _speed_smooth := 0.0

var _fov_add_smooth := 0.0
var _pitch_smooth := 0.0
var _yaw_smooth := 0.0
var _roll_smooth := 0.0
var _distance_smooth := 0.0
var _anticipation_smooth := 0.0
var _intent_smooth := Vector3.ZERO

var _last_lateral_speed := 0.0
var _lateral_accel_smooth := 0.0
var _lateral_smooth := 0.0
var _threat_pos := Vector3.ZERO
var _threat_risk := 0.0
var _threat_hold := 0.0
var _prev_move_dir := Vector3.ZERO
var _turn_ref_dir := Vector3.ZERO
var _turn_ref_timer := 0.0
var _dir_hold_time := 0.0
var _turn_cooldown := 0.0
var _last_turn_focus_id := 0
var _air_time := 0.0

var _has_pose := false
var _aim_position := Vector3.ZERO
var _visible_position := Vector3.ZERO
var _current_pivot := Vector3.ZERO

var _shake_peak := 0.0
var _shake_time := 0.0
var _shake_duration := 0.0
var _shake_frequency := 24.0
var _shake_decay := 7.0

var _imp_active := PackedByteArray()
var _imp_time := PackedFloat32Array()
var _imp_duration := PackedFloat32Array()
var _imp_decay := PackedFloat32Array()
var _imp_amp := PackedFloat32Array()
var _imp_fov := PackedFloat32Array()
var _imp_roll := PackedFloat32Array()
var _imp_yaw := PackedFloat32Array()
var _imp_push := PackedFloat32Array()
var _imp_dir: Array[Vector3] = []

var _imp_push_total := Vector3.ZERO
var _imp_fov_total := 0.0
var _imp_yaw_total := 0.0
var _imp_roll_total := 0.0


func _init() -> void:
	var flat_forward := Vector3(
		BASE_LOOK_OFFSET.x - BASE_CAMERA_OFFSET.x,
		0.0,
		BASE_LOOK_OFFSET.z - BASE_CAMERA_OFFSET.z
	).normalized()
	movement_basis = Basis.looking_at(flat_forward, UP)

	_imp_active.resize(IMPULSE_KIND_COUNT)
	_imp_time.resize(IMPULSE_KIND_COUNT)
	_imp_duration.resize(IMPULSE_KIND_COUNT)
	_imp_decay.resize(IMPULSE_KIND_COUNT)
	_imp_amp.resize(IMPULSE_KIND_COUNT)
	_imp_fov.resize(IMPULSE_KIND_COUNT)
	_imp_roll.resize(IMPULSE_KIND_COUNT)
	_imp_yaw.resize(IMPULSE_KIND_COUNT)
	_imp_push.resize(IMPULSE_KIND_COUNT)
	_imp_dir.resize(IMPULSE_KIND_COUNT)
	for i in IMPULSE_KIND_COUNT:
		_imp_dir[i] = Vector3.ZERO


func setup(p_profile: Resource) -> void:
	profile = p_profile as CameraProfile
	if profile == null:
		profile = CameraProfile.new()
	_noise.configure(NOISE_SEED)
	reset()


func set_profile(p_profile: Resource) -> void:
	var next_profile := p_profile as CameraProfile
	if next_profile != null:
		profile = next_profile


func reset() -> void:
	_has_focus_history = false
	clash_offset = Vector3.ZERO
	_speed_smooth = 0.0
	_fov_add_smooth = 0.0
	_pitch_smooth = 0.0
	_yaw_smooth = 0.0
	_roll_smooth = 0.0
	_distance_smooth = 0.0
	_anticipation_smooth = 0.0
	_intent_smooth = Vector3.ZERO
	_last_lateral_speed = 0.0
	_lateral_accel_smooth = 0.0
	_lateral_smooth = 0.0
	_threat_pos = Vector3.ZERO
	_threat_risk = 0.0
	_threat_hold = 0.0
	_prev_move_dir = Vector3.ZERO
	_turn_ref_dir = Vector3.ZERO
	_turn_ref_timer = 0.0
	_dir_hold_time = 0.0
	_turn_cooldown = 0.0
	_last_turn_focus_id = 0
	_air_time = 0.0
	_has_pose = false
	_shake_peak = 0.0
	_shake_time = 0.0
	_shake_duration = 0.0
	shake = 0.0
	shake_offset = Vector3.ZERO
	speed = 0.0
	speed_norm = 0.0
	yaw_deg = 0.0
	pitch_deg = 0.0
	roll_deg = 0.0
	drift = 0.0
	fov_target = 72.0
	aim_fov = 72.0
	visible_fov = 72.0
	windup = false
	_imp_push_total = Vector3.ZERO
	_imp_fov_total = 0.0
	_imp_yaw_total = 0.0
	_imp_roll_total = 0.0
	for i in IMPULSE_KIND_COUNT:
		_imp_active[i] = 0


func evaluate(ctx: CameraContext, delta: float, snap: bool = false, reset_history: bool = false) -> void:
	if profile == null:
		return
	var dt := delta
	if not is_finite(dt) or dt < 0.0:
		dt = 0.0
	dt = minf(dt, 0.25)
	_time += dt
	windup = ctx.throw_phase == 1
	if reset_history or snap:
		_has_focus_history = false

	_update_speed(ctx, dt, snap)
	_update_air(ctx, dt)
	_update_impulses(dt)
	_update_turn(ctx, dt, snap)
	_update_threat(ctx, dt)

	var intensity := clampf(profile.intensity, 0.0, 2.0)
	var wind := 1.0
	if windup:
		wind = clampf(profile.windup_scale, 0.0, 1.0)

	var run_speed := maxf(profile.run_speed, 0.1)
	var sprint_speed := maxf(profile.sprint_speed, run_speed + 0.1)
	var run_t := clampf((speed - 1.2) / maxf(run_speed - 1.2, 0.1), 0.0, 1.0)
	var sprint_t := clampf((speed - run_speed) / maxf(sprint_speed - run_speed, 0.1), 0.0, 1.0)

	var fov_add_target := run_t * profile.fov_run_add + sprint_t * profile.fov_sprint_add
	if not ctx.on_floor:
		var air_onset := clampf(_air_time / 0.08, 0.0, 1.0)
		var air_factor := maxf(
			clampf(absf(ctx.focus_velocity.y) / 9.2, 0.0, 1.0),
			clampf(speed / run_speed, 0.0, 1.0)
		) * air_onset
		fov_add_target = maxf(fov_add_target, 3.0 + profile.fov_air_add * air_factor)
	fov_add_target *= maxf(profile.fov_speed_gain, 0.0)
	fov_add_target = clampf(fov_add_target, 0.0, MAX_CONTINUOUS_FOV_ADD)
	fov_add_target = minf(fov_add_target, profile.fov_max_continuous_add)
	_fov_add_smooth = _approach(_fov_add_smooth, fov_add_target, profile.fov_response, dt, snap)

	var planar_vel := Vector3(ctx.focus_velocity.x, 0.0, ctx.focus_velocity.z)
	if not planar_vel.is_finite():
		planar_vel = Vector3.ZERO
	if planar_vel.length_squared() > 196.0:
		planar_vel = planar_vel.normalized() * 14.0
	var forward := -movement_basis.z
	var right := movement_basis.x
	var forward_speed := planar_vel.dot(forward)
	var lateral_speed := planar_vel.dot(right)
	var planar_speed := planar_vel.length()
	var lateral_ratio := clampf(lateral_speed / run_speed, -1.0, 1.0)
	var backward := forward_speed < -maxf(0.35, planar_speed * 0.35)

	var yaw_target := 0.0
	var yaw_scale := 1.0 if not backward else clampf(profile.backward_yaw_scale, 0.0, 1.0)
	yaw_target = lateral_ratio * profile.yaw_gain * yaw_scale
	var pitch_target := profile.pitch_gain * clampf(speed / sprint_speed, 0.0, 1.0)
	if not ctx.on_floor:
		pitch_target -= 0.8 * clampf(absf(ctx.focus_velocity.y) / 9.2, 0.0, 1.0)
	var lateral_accel := 0.0
	if dt > 0.0001:
		lateral_accel = clampf((lateral_speed - _last_lateral_speed) / dt, -40.0, 40.0)
	_lateral_accel_smooth = _approach(_lateral_accel_smooth, lateral_accel, 10.0, dt, snap)
	_last_lateral_speed = lateral_speed
	var roll_target := -lateral_ratio * profile.roll_gain
	roll_target += clampf(-_lateral_accel_smooth * 0.01, -0.3, 0.3)

	_yaw_smooth = _approach(_yaw_smooth, yaw_target, profile.yaw_response, dt, snap)
	_pitch_smooth = _approach(_pitch_smooth, pitch_target, profile.pitch_response, dt, snap)
	_roll_smooth = _approach(_roll_smooth, roll_target, profile.roll_response, dt, snap)
	_lateral_smooth = _approach(
		_lateral_smooth,
		lateral_ratio * profile.lateral_lead,
		profile.intent_response,
		dt,
		snap
	)

	var distance_target := clampf(
		profile.distance_gain * clampf(speed / sprint_speed, 0.0, 1.0),
		0.0,
		0.04
	)
	_distance_smooth = _approach(_distance_smooth, distance_target, profile.distance_response, dt, snap)

	var intent_target := Vector3.ZERO
	if ctx.intent_available:
		intent_target = ctx.intent
	if snap:
		_intent_smooth = intent_target
	else:
		var intent_k := 1.0 - exp(-maxf(profile.intent_response, 0.1) * dt)
		_intent_smooth = _intent_smooth.lerp(intent_target, intent_k)
	var anticipation_target := 0.0
	if intent_target.length_squared() > 0.0001:
		var anticipation_t := clampf(speed / run_speed, 0.0, 1.0)
		anticipation_target = lerpf(profile.anticipation_min, profile.anticipation_max, anticipation_t)
		anticipation_target *= maxf(profile.anticipation_gain, 0.0)
		anticipation_target = clampf(anticipation_target, 0.0, profile.anticipation_max)
	_anticipation_smooth = _approach(
		_anticipation_smooth,
		anticipation_target,
		profile.intent_response,
		dt,
		snap
	)

	var yaw_out := CameraSafety.clamp_yaw(_yaw_smooth * intensity * wind)
	var pitch_out := CameraSafety.clamp_pitch(_pitch_smooth * intensity * wind)
	var roll_out := CameraSafety.clamp_roll(_roll_smooth * intensity * wind)
	var distance_out := clampf(_distance_smooth * intensity * wind, 0.0, 0.04)
	var anticipation_out := clampf(
		_anticipation_smooth * intensity * wind,
		0.0,
		profile.anticipation_max
	)

	_update_shake(dt)
	var impulse_fov := 0.0
	if not windup:
		impulse_fov = clampf(
			_imp_fov_total * maxf(profile.impulse_fov_gain, 0.0),
			0.0,
			MAX_IMPULSE_FOV
		)

	var neutral := profile.fov_neutral
	var fov_add_out := clampf(_fov_add_smooth * intensity * wind, 0.0, MAX_CONTINUOUS_FOV_ADD)
	aim_fov = CameraSafety.clamp_fov(neutral + fov_add_out)
	visible_fov = CameraSafety.clamp_fov(aim_fov + impulse_fov + 3.0 * clampf(clash_envelope, 0.0, 1.0))
	fov_target = CameraSafety.clamp_fov(
		neutral + clampf(fov_add_target * intensity * wind, 0.0, MAX_CONTINUOUS_FOV_ADD) + impulse_fov
	)

	_build_pose(ctx, yaw_out, pitch_out, roll_out, distance_out, anticipation_out, dt, snap)
	# Port of the demo clash eye deltas, scaled by the current camera distance
	# so it remains a localized framing response instead of replacing the
	# approved Godot profile. The aim transform is untouched.
	var env := clampf(clash_envelope, 0.0, 1.0)
	if env > 0.0:
		var dist := visible_transform.origin.distance_to(clash_contact)
		var ratio := clampf(dist / 17.66, 0.12, 1.0)
		clash_offset = Vector3(-0.65, -0.4, 0.5) * env * ratio
		visible_transform.origin += clash_offset
	else:
		clash_offset = Vector3.ZERO


func _build_pose(
	ctx: CameraContext,
	yaw_out: float,
	pitch_out: float,
	roll_out: float,
	distance_out: float,
	anticipation_out: float,
	dt: float,
	snap: bool
) -> void:
	var yaw_total := CameraSafety.clamp_yaw(yaw_out + _imp_yaw_total)
	var roll_total := CameraSafety.clamp_roll(roll_out + _imp_roll_total)
	var pitch_total := CameraSafety.clamp_pitch(pitch_out)

	var pivot := ctx.pivot + _intent_smooth * anticipation_out
	_current_pivot = pivot

	var base_position := pivot + BASE_CAMERA_OFFSET + Vector3(0.0, profile.camera_lift, 0.0)
	var back_direction := (BASE_CAMERA_OFFSET - BASE_LOOK_OFFSET).normalized()
	var distance_extra := distance_out * BASE_CAMERA_OFFSET.length()
	var raw_aim_position := base_position + back_direction * distance_extra
	var aim_look := pivot + BASE_LOOK_OFFSET + movement_basis.x * profile.look_shift_x
	if _threat_risk > 0.01:
		var threat_weight := clampf(profile.threat_bias * 0.20 * _threat_risk, 0.0, 0.22)
		aim_look = aim_look.lerp(_threat_pos + Vector3(0.0, 0.9, 0.0), threat_weight)

	var look_vector := aim_look - raw_aim_position
	var look_distance := look_vector.length()
	var aim_direction := (BASE_LOOK_OFFSET - BASE_CAMERA_OFFSET).normalized()
	if look_distance > 0.0001:
		aim_direction = look_vector / look_distance
		var right_axis := aim_direction.cross(UP)
		if right_axis.length_squared() > 0.0001:
			aim_direction = aim_direction.rotated(
				right_axis.normalized(),
				deg_to_rad(pitch_total)
			)
			aim_look = raw_aim_position + aim_direction * look_distance

	var position_k := 1.0 - exp(-maxf(profile.position_response, 0.1) * dt)
	if snap or not _has_pose:
		_aim_position = raw_aim_position
	else:
		_aim_position = _aim_position.lerp(raw_aim_position, position_k)

	var yaw_radians := deg_to_rad(yaw_total)
	var orbited_position := pivot + (raw_aim_position - pivot).rotated(UP, yaw_radians)
	var visible_look := pivot + (aim_look - pivot).rotated(UP, yaw_radians)
	var raw_visible_position := orbited_position + _imp_push_total + movement_basis.x * _lateral_smooth

	if snap or not _has_pose:
		_visible_position = raw_visible_position
	else:
		_visible_position = _visible_position.lerp(raw_visible_position, position_k)

	aim_transform = Transform3D(Basis.looking_at(aim_direction, UP), _aim_position)

	var visible_direction := visible_look - _visible_position
	if visible_direction.length_squared() > 0.0001:
		visible_direction = visible_direction.normalized()
	else:
		visible_direction = aim_direction
	var visible_basis := Basis.looking_at(visible_direction, UP)
	visible_basis = visible_basis.rotated(visible_basis.z, deg_to_rad(roll_total))
	visible_transform = Transform3D(visible_basis, _visible_position)

	yaw_deg = yaw_total
	pitch_deg = pitch_total
	roll_deg = roll_total
	drift = (ctx.pivot + BASE_CAMERA_OFFSET).distance_to(_visible_position)
	_has_pose = true


func _update_speed(ctx: CameraContext, dt: float, snap: bool) -> void:
	# Fonte principal: velocidade física do foco (independente da taxa de renderização).
	# O deslocamento entre frames é apenas fallback quando o corpo não expõe velocity.
	var instant := 0.0
	if ctx.has_focus and ctx.focus_planar_velocity.is_finite():
		instant = ctx.focus_planar_velocity.length()
	if instant <= 0.0001 and ctx.has_focus and ctx.focus_pos.is_finite():
		if _has_focus_history and ctx.focus_id == _last_focus_id:
			var displacement := ctx.focus_pos - _last_focus_pos
			if displacement.is_finite():
				var planar := Vector3(displacement.x, 0.0, displacement.z)
				if (
					planar.length() > MAX_FRAME_DISPLACEMENT
					or displacement.length() > MAX_FRAME_DISPLACEMENT
				):
					_has_focus_history = false
				elif dt > 0.0001:
					instant = planar.length() / dt
		_last_focus_pos = ctx.focus_pos
		_last_focus_id = ctx.focus_id
		_has_focus_history = true
	elif not ctx.has_focus:
		_has_focus_history = false

	if not is_finite(instant) or instant < 0.0:
		instant = 0.0
	if snap:
		_speed_smooth = instant
	else:
		var k := 1.0 - exp(-maxf(profile.speed_response, 0.1) * dt)
		_speed_smooth = lerpf(_speed_smooth, instant, k)
		if _speed_smooth < 0.02:
			_speed_smooth = 0.0
	speed = clampf(_speed_smooth, 0.0, 14.0)
	var sprint_speed := maxf(profile.sprint_speed, 0.1)
	speed_norm = clampf(speed / sprint_speed, 0.0, 1.0)


func _update_air(ctx: CameraContext, dt: float) -> void:
	if ctx.has_focus and not ctx.on_floor:
		_air_time += dt
	else:
		_air_time = 0.0


func _update_threat(ctx: CameraContext, dt: float) -> void:
	if ctx.threat_risk > 0.05:
		if _threat_risk <= 0.01 or ctx.threat_risk >= _threat_risk * 0.8 or _threat_hold <= 0.0:
			_threat_pos = ctx.threat_pos
			_threat_risk = ctx.threat_risk
			_threat_hold = 0.35
		else:
			_threat_hold = maxf(0.0, _threat_hold - dt)
	else:
		_threat_hold = maxf(0.0, _threat_hold - dt)
		if _threat_hold <= 0.0:
			_threat_risk = 0.0


func _update_turn(ctx: CameraContext, dt: float, snap: bool) -> void:
	_turn_cooldown = maxf(0.0, _turn_cooldown - dt)
	if ctx.focus_id != _last_turn_focus_id:
		_last_turn_focus_id = ctx.focus_id
		_prev_move_dir = Vector3.ZERO
		_turn_ref_dir = Vector3.ZERO
		_turn_ref_timer = 0.0
		_dir_hold_time = 0.0
		_turn_cooldown = 0.0
		_last_lateral_speed = 0.0
		_lateral_accel_smooth = 0.0
	if windup or snap:
		_prev_move_dir = Vector3.ZERO
		_turn_ref_dir = Vector3.ZERO
		_turn_ref_timer = 0.0
		_dir_hold_time = 0.0
		return

	var planar := ctx.focus_planar_velocity
	if not planar.is_finite():
		planar = Vector3.ZERO
	var planar_speed := planar.length()
	if not ctx.has_focus or planar_speed < 2.4:
		_prev_move_dir = Vector3.ZERO
		_turn_ref_dir = Vector3.ZERO
		_turn_ref_timer = 0.0
		_dir_hold_time = 0.0
		return

	var move_dir := planar / planar_speed
	var ref_time := maxf(profile.turn_reference_time, 0.05)
	var threshold := cos(deg_to_rad(clampf(profile.turn_threshold_deg, 10.0, 170.0)))
	# Compara com uma referência temporal (não com o frame imediatamente anterior).
	if _turn_ref_dir.length_squared() < 0.25:
		_turn_ref_dir = move_dir
		_turn_ref_timer = ref_time
	elif move_dir.dot(_turn_ref_dir) < threshold and _turn_cooldown <= 0.0 and planar_speed > 2.6:
		var strength := clampf(planar_speed / maxf(profile.run_speed, 0.1), 0.0, 1.5)
		strength *= maxf(profile.turn_gain, 0.0)
		add_impulse("turn", strength, {"direction": move_dir})
		_turn_cooldown = maxf(profile.turn_cooldown, 0.05)
		_turn_ref_dir = move_dir
		_turn_ref_timer = ref_time
	elif _turn_ref_timer <= 0.0:
		_turn_ref_dir = move_dir
		_turn_ref_timer = ref_time
	_turn_ref_timer = maxf(0.0, _turn_ref_timer - dt)
	_dir_hold_time += dt
	_prev_move_dir = move_dir


func _update_impulses(dt: float) -> void:
	_imp_push_total = Vector3.ZERO
	_imp_fov_total = 0.0
	_imp_yaw_total = 0.0
	_imp_roll_total = 0.0
	for i in IMPULSE_KIND_COUNT:
		if _imp_active[i] == 0:
			continue
		_imp_time[i] += dt
		var duration := _imp_duration[i]
		if duration <= 0.0 or _imp_time[i] >= duration:
			_imp_active[i] = 0
			continue
		var t := _imp_time[i]
		var envelope := exp(-_imp_decay[i] * t) * (1.0 - t / duration)
		var amplitude := _imp_amp[i]
		_imp_fov_total += _imp_fov[i] * amplitude * envelope
		_imp_yaw_total += _imp_yaw[i] * amplitude * envelope
		_imp_roll_total += _imp_roll[i] * amplitude * envelope
		_imp_push_total += _imp_dir[i] * (_imp_push[i] * amplitude * envelope)

	_imp_fov_total = clampf(_imp_fov_total, 0.0, MAX_IMPULSE_FOV)
	_imp_yaw_total = clampf(_imp_yaw_total, -3.5, 3.5)
	_imp_roll_total = clampf(_imp_roll_total, -1.2, 1.2)
	if _imp_push_total.length_squared() > MAX_IMPULSE_PUSH * MAX_IMPULSE_PUSH:
		_imp_push_total = _imp_push_total.normalized() * MAX_IMPULSE_PUSH


func set_clash_envelope(value: float) -> void:
	clash_envelope = clampf(value, 0.0, 1.0)


func set_clash_context(contact: Vector3, value: float) -> void:
	clash_contact = contact
	clash_envelope = clampf(value, 0.0, 1.0)


func add_impulse(kind: String, strength: float = 1.0, data: Dictionary = {}) -> void:
	if profile == null or not is_finite(strength):
		return
	var index := _kind_index(kind)
	if index < 0:
		return
	var scaled_strength := clampf(strength, 0.0, 3.0)
	if scaled_strength <= 0.0:
		return

	var base_fov := 0.0
	var base_yaw := 0.0
	var base_roll := 0.0
	var base_push := 0.0
	var base_shake := 0.0
	var base_duration := 0.2
	var base_decay := 8.0
	var base_frequency := 24.0
	match index:
		0: # throw
			base_fov = 0.8
			base_yaw = 0.10
			base_roll = 0.06
			base_push = 0.015
			base_shake = 0.015
			base_duration = 0.18
			base_decay = 10.0
			base_frequency = 26.0
		1: # hit
			base_fov = 2.0
			base_yaw = 0.18
			base_roll = 0.20
			base_push = 0.05
			base_shake = 0.08
			base_duration = 0.30
			base_decay = 7.0
			base_frequency = 22.0
		2: # catch
			base_fov = 0.8
			base_yaw = 0.08
			base_roll = 0.10
			base_push = 0.02
			base_shake = 0.03
			base_duration = 0.20
			base_decay = 9.0
			base_frequency = 28.0
		3: # parry
			base_fov = 2.5
			base_yaw = 0.20
			base_roll = 0.28
			base_push = 0.045
			base_shake = 0.07
			base_duration = 0.28
			base_decay = 7.5
			base_frequency = 24.0
		4: # special
			base_fov = 5.5
			base_yaw = 0.30
			base_roll = 0.40
			base_push = 0.07
			base_shake = 0.14
			base_duration = 0.45
			base_decay = 5.0
			base_frequency = 18.0
		5: # ko
			base_fov = 4.5
			base_yaw = 0.35
			base_roll = 0.45
			base_push = 0.07
			base_shake = 0.16
			base_duration = 0.50
			base_decay = 4.5
			base_frequency = 16.0
		6: # jump
			base_fov = 0.6
			base_yaw = 0.0
			base_roll = 0.04
			base_push = 0.012
			base_shake = 0.012
			base_duration = 0.16
			base_decay = 10.0
			base_frequency = 30.0
		7: # land
			base_fov = 1.2
			base_yaw = 0.0
			base_roll = 0.12
			base_push = 0.04
			base_shake = 0.05
			base_duration = 0.22
			base_decay = 8.0
			base_frequency = 20.0
		8: # turn
			base_fov = 0.0
			base_yaw = 0.45
			base_roll = 0.20
			base_push = 0.01
			base_shake = 0.012
			base_duration = 0.24
			base_decay = 7.0
			base_frequency = 24.0
		9: # pure shake (main.add_camera_shake bridge)
			base_fov = 0.0
			base_yaw = 0.0
			base_roll = 0.0
			base_push = 0.0
			base_shake = 0.35
			base_duration = 0.20
			base_decay = 8.0
			base_frequency = 26.0
		10: # dash / dodge
			base_fov = 1.2
			base_yaw = 0.12
			base_roll = 0.12
			base_push = 0.02
			base_shake = 0.02
			base_duration = 0.20
			base_decay = 9.0
			base_frequency = 28.0

	var gain := scaled_strength
	gain *= clampf(profile.intensity, 0.0, 2.0)
	gain *= maxf(profile.impulse_gain, 0.0)
	gain = clampf(gain, 0.0, 3.0)

	if _imp_active[index] == 1:
		_imp_amp[index] = minf(3.0, maxf(_imp_amp[index], gain))
	else:
		_imp_amp[index] = gain
	_imp_time[index] = 0.0
	_imp_duration[index] = maxf(base_duration, 0.01)
	_imp_decay[index] = maxf(base_decay, 0.0)
	_imp_fov[index] = base_fov
	_imp_yaw[index] = base_yaw
	_imp_roll[index] = base_roll
	_imp_push[index] = base_push
	_imp_dir[index] = _resolve_impulse_dir(index, data)
	_imp_active[index] = 1

	var shake_amplitude := base_shake * scaled_strength
	shake_amplitude *= clampf(profile.intensity, 0.0, 2.0)
	shake_amplitude *= maxf(profile.impulse_gain, 0.0)
	shake_amplitude *= maxf(profile.shake_gain, 0.0)
	_trigger_shake(shake_amplitude, base_frequency, base_duration, base_decay)


func _kind_index(kind: String) -> int:
	match kind.to_lower():
		"throw":
			return 0
		"hit":
			return 1
		"catch":
			return 2
		"parry":
			return 3
		"special":
			return 4
		"ko":
			return 5
		"jump":
			return 6
		"land":
			return 7
		"turn":
			return 8
		"shake":
			return 9
	return -1


func _resolve_impulse_dir(index: int, data: Dictionary) -> Vector3:
	var direction_v = data.get("direction", null)
	if direction_v is Vector3:
		var direction: Vector3 = direction_v
		if direction.is_finite():
			direction.y = 0.0
			if direction.length_squared() > 0.0001:
				return direction.normalized()

	var position_v = data.get("position", null)
	if position_v is Vector3 and _has_pose:
		var position: Vector3 = position_v
		if position.is_finite():
			var toward := position - _current_pivot
			toward.y = 0.0
			if toward.length_squared() > 0.0001:
				return toward.normalized()

	if index == 7:
		return Vector3.DOWN
	if index == 8:
		return movement_basis.x
	return (BASE_CAMERA_OFFSET - BASE_LOOK_OFFSET).normalized()


func _trigger_shake(amplitude: float, frequency: float, duration: float, decay: float) -> void:
	if windup or amplitude <= 0.0 or duration <= 0.0:
		return
	if _shake_time < _shake_duration and amplitude <= _shake_peak:
		return
	_shake_peak = minf(amplitude, MAX_SHAKE)
	_shake_time = 0.0
	_shake_duration = maxf(duration, 0.01)
	_shake_frequency = maxf(frequency, 1.0)
	_shake_decay = maxf(decay, 0.0)


func _update_shake(dt: float) -> void:
	if windup:
		_shake_peak = 0.0
		_shake_time = 0.0
		_shake_duration = 0.0
		shake = 0.0
		shake_offset = Vector3.ZERO
		return
	if _shake_peak <= 0.0 or _shake_duration <= 0.0:
		shake = 0.0
		shake_offset = Vector3.ZERO
		return

	_shake_time += dt
	if _shake_time >= _shake_duration:
		_shake_peak = 0.0
		shake = 0.0
		shake_offset = Vector3.ZERO
		return

	var envelope := _shake_peak
	envelope *= exp(-_shake_decay * _shake_time)
	envelope *= pow(maxf(1.0 - _shake_time / _shake_duration, 0.0), 2.0)
	if envelope <= 0.000001:
		shake = 0.0
		shake_offset = Vector3.ZERO
		return

	shake = envelope
	var sample := _noise.vector_at(_time * _shake_frequency, envelope)
	shake_offset = Vector3(sample.x, sample.y * 0.72, sample.z)


func _approach(current: float, target: float, response: float, dt: float, snap: bool) -> float:
	if snap:
		return target
	var k := 1.0 - exp(-maxf(response, 0.1) * dt)
	return lerpf(current, target, k)
