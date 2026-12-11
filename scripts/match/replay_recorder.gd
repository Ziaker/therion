class_name ReplayRecorder
extends RefCounted

## Ring buffer leve para replay instantaneo / kill-cam (ultimos N segundos de partida).
## Armazena apenas Transform3D de jogadores e bolas sem alocar nos.

const MAX_FRAMES := 180  # ~6s a 30 Hz

var _frames: Array[Dictionary] = []
var _accum := 0.0
var _sample_interval := 1.0 / 30.0
var enabled := true


func clear() -> void:
	_frames.clear()
	_accum = 0.0


func step(delta: float, players: Array, balls: Array) -> void:
	if not enabled:
		return
	_accum += delta
	if _accum < _sample_interval:
		return
	_accum -= _sample_interval

	var p_poses: Array[Transform3D] = []
	for p in players:
		if is_instance_valid(p) and p is Node3D:
			p_poses.append((p as Node3D).global_transform)
	var b_poses: Array[Transform3D] = []
	for b in balls:
		if is_instance_valid(b) and b is Node3D:
			b_poses.append((b as Node3D).global_transform)

	_frames.append({
		"t": Time.get_ticks_msec(),
		"players": p_poses,
		"balls": b_poses,
	})
	if _frames.size() > MAX_FRAMES:
		_frames.pop_front()


func get_clip(seconds: float = 3.0) -> Array[Dictionary]:
	var count := mini(_frames.size(), maxi(1, int(round(seconds / _sample_interval))))
	if count <= 0:
		return []
	return _frames.slice(_frames.size() - count, _frames.size())


func frame_count() -> int:
	return _frames.size()
