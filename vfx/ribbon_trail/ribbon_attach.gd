extends Node3D

var _player: CharacterBody3D
var _last_pos := Vector3.ZERO
var _has_last_pos := false
var _was_moving := false
var _last_move_dir := Vector3.FORWARD
var _last_speed := 0.0
var _burst_cd := 0.0

@onready var trail: MeshInstance3D = $Trail
@onready var run_dust: GPUParticles3D = $RunDust
@onready var dust_grains: GPUParticles3D = $DustGrains
@onready var burst_dust: GPUParticles3D = $BurstDust

func _ready() -> void:
	_player = get_parent() as CharacterBody3D
	if _player != null and is_instance_valid(_player):
		_last_pos = _player.global_position
		_has_last_pos = true
	run_dust.emitting = false
	dust_grains.emitting = false
	burst_dust.emitting = false

func reset_vfx() -> void:
	_player = get_parent() as CharacterBody3D
	_was_moving = false
	_last_speed = 0.0
	_burst_cd = 0.0
	if _player != null and is_instance_valid(_player):
		_last_pos = _player.global_position
		_has_last_pos = true
	else:
		_has_last_pos = false

	if trail and trail.has_method("clear_trail"):
		trail.clear_trail()
	var pos := _player.global_position if (_player != null and is_instance_valid(_player)) else global_position
	if run_dust and run_dust.has_method("safe_teleport"):
		run_dust.safe_teleport(pos, false)
	if dust_grains and dust_grains.has_method("safe_teleport"):
		dust_grains.safe_teleport(pos, false)
	if burst_dust:
		burst_dust.emitting = false

func _process(delta: float) -> void:
	if _burst_cd > 0.0:
		_burst_cd -= delta

	var parent_body := get_parent() as CharacterBody3D
	if parent_body != _player:
		_player = parent_body

	if _player == null or not is_instance_valid(_player) or ("alive" in _player and not _player.alive):
		run_dust.emitting = false
		dust_grains.emitting = false
		if trail and trail.has_method("update_from_actor"):
			trail.update_from_actor(global_position, _last_move_dir, 0.0, false)
		_was_moving = false
		_last_speed = 0.0
		return

	var cur_pos := _player.global_position
	if _has_last_pos and cur_pos.distance_to(_last_pos) > 2.5:
		reset_vfx()
		return
	_last_pos = cur_pos
	_has_last_pos = true

	var flat := Vector3(_player.velocity.x, 0.0, _player.velocity.z)
	var speed := flat.length()
	var moving := speed > 0.8

	if moving:
		var move_dir := flat / speed
		var back_dir := -move_dir
		var speed_ratio := clampf((speed - 0.8) / 5.4, 0.2, 1.0)
		var foot_pos := cur_pos + back_dir * 0.42 + Vector3(0.0, 0.09, 0.0)

		run_dust.global_position = foot_pos
		if run_dust.has_method("orient_backward"):
			run_dust.orient_backward(back_dir)
		run_dust.emitting = true

		dust_grains.global_position = foot_pos
		if dust_grains.has_method("orient_backward"):
			dust_grains.orient_backward(back_dir)
		dust_grains.emitting = speed > 2.0

		var trail_anchor: Vector3 = Vector3(cur_pos.x, trail.ground_y, cur_pos.z) + back_dir * trail.head_offset
		if trail.has_method("update_from_actor"):
			trail.update_from_actor(trail_anchor, move_dir, speed_ratio, true)

		var sprint_start := (not _was_moving) and speed > 1.8
		var sharp_turn := _was_moving and _last_move_dir.dot(move_dir) < 0.35 and speed > 2.2
		if (sprint_start or sharp_turn) and _burst_cd <= 0.0:
			if burst_dust.has_method("trigger_burst"):
				burst_dust.trigger_burst(foot_pos, back_dir)
			_burst_cd = 0.24

		_last_move_dir = move_dir
		_was_moving = true
		_last_speed = speed
	else:
		if _was_moving and _last_speed > 3.5 and _burst_cd <= 0.0:
			var skid_back := -_last_move_dir
			var skid_pos := cur_pos + skid_back * 0.32 + Vector3(0.0, 0.09, 0.0)
			if burst_dust.has_method("trigger_burst"):
				burst_dust.trigger_burst(skid_pos, skid_back)
			_burst_cd = 0.24

		run_dust.emitting = false
		dust_grains.emitting = false
		var idle_anchor: Vector3 = Vector3(cur_pos.x, trail.ground_y, cur_pos.z) - _last_move_dir * trail.head_offset
		if trail.has_method("update_from_actor"):
			trail.update_from_actor(idle_anchor, _last_move_dir, 0.0, false)
		_was_moving = false
		_last_speed = 0.0
