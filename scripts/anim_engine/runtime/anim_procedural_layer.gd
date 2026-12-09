class_name AnimProceduralLayer
extends RefCounted

## Camada procedural complementar e não destrutiva (respiração sutil, banking em curvas,
## inclinação por aceleração e squash/recoil por mola).
## Projetada para enriquecer modelos esqueléticos e blockouts sem sobrescrever a personalidade do clipe.

@export var enabled: bool = true
@export var max_bank_rad: float = 0.09
@export var max_pitch_rad: float = 0.08
@export var breath_amplitude: float = 0.012
@export var breath_speed: float = 2.6

var _target: Node3D = null
var _base_scale: Vector3 = Vector3.ONE
var _base_yaw_offset_rad: float = 0.0

var _prev_flat_vel: Vector3 = Vector3.ZERO
var _bank: float = 0.0
var _pitch: float = 0.0
var _squash: float = 0.0
var _squash_vel: float = 0.0
var _breath_phase: float = 0.0


func bind(target_node: Node3D, base_scale: Vector3 = Vector3.ONE, facing_yaw_offset_deg: float = 0.0) -> void:
	_target = target_node
	_base_scale = base_scale
	_base_yaw_offset_rad = deg_to_rad(facing_yaw_offset_deg)
	_breath_phase = randf_range(0.0, TAU)
	reset()


func trigger_squash_impulse(amount: float) -> void:
	_squash = clampf(_squash + amount, -0.22, 0.25)
	_squash_vel = 0.0


func update(delta: float, velocity: Vector3, facing_yaw: float, allow_breathing: bool, allow_lean: bool) -> void:
	if not enabled or _target == null or not is_finite(delta) or delta <= 0.0:
		return
	if not velocity.is_finite():
		velocity = Vector3.ZERO
	if not is_finite(facing_yaw):
		facing_yaw = 0.0

	# Delta limitado: o `step()` determinístico pode receber passos grandes (testes/scrubbing)
	# e a mola explodiria com integração de Euler em dt alto.
	var sdt := minf(delta, 0.05)

	# Mola amortecida para squash/stretch sutil (aterrissagem, impacto, arremesso)
	_squash_vel += (-180.0 * _squash - 14.0 * _squash_vel) * sdt
	_squash = clampf(_squash + _squash_vel * sdt, -0.22, 0.25)

	var flat_vel := Vector3(velocity.x, 0.0, velocity.z)
	var speed := flat_vel.length()

	var target_bank := 0.0
	var target_pitch := 0.0
	if allow_lean:
		var accel := (flat_vel - _prev_flat_vel) / maxf(delta, 0.001)
		var local_right := Vector3(cos(facing_yaw), 0.0, -sin(facing_yaw))
		var local_fwd := Vector3(sin(facing_yaw), 0.0, cos(facing_yaw))
		target_bank = clampf(-accel.dot(local_right) * 0.0028, -max_bank_rad, max_bank_rad)
		target_pitch = clampf(flat_vel.dot(local_fwd) * 0.0075, -max_pitch_rad, max_pitch_rad)
	_prev_flat_vel = flat_vel

	var k := clampf(sdt * 11.0, 0.0, 1.0)
	_bank = lerpf(_bank, target_bank, k)
	_pitch = lerpf(_pitch, target_pitch, k)

	var breath := 0.0
	if allow_breathing and speed < 0.35:
		_breath_phase += sdt * breath_speed
		breath = sin(_breath_phase) * breath_amplitude

	var sy := (1.0 + breath) * (1.0 - _squash)
	var sxz := (1.0 - breath * 0.5) * (1.0 + _squash * 0.5)
	_target.scale = Vector3(_base_scale.x * sxz, _base_scale.y * sy, _base_scale.z * sxz)
	_target.rotation = Vector3(_pitch, _base_yaw_offset_rad, _bank)


func reset() -> void:
	_prev_flat_vel = Vector3.ZERO
	_bank = 0.0
	_pitch = 0.0
	_squash = 0.0
	_squash_vel = 0.0
	if _target != null:
		_target.scale = _base_scale
		_target.rotation = Vector3(0.0, _base_yaw_offset_rad, 0.0)


