extends Node3D

const WAYPOINTS: Array[Vector3] = [
	Vector3(-10.0, 0.0, 4.0),
	Vector3(-6.0, 0.0, 4.5),
	Vector3(-2.0, 0.0, 3.5),
	Vector3(2.0, 0.0, 2.0),
	Vector3(5.5, 0.0, 0.0),
	Vector3(8.0, 0.0, -2.0),
]

@export var speed := 6.5

var _index := 0
var _done := false

func _process(delta: float) -> void:
	if _done:
		return
	if _index >= WAYPOINTS.size() - 1:
		_done = true
		_stop_smoke()
		return

	var target: Vector3 = WAYPOINTS[_index + 1]
	var to := target - global_position
	to.y = 0.0
	var step := speed * delta
	if to.length() <= step:
		global_position = target
		_index += 1
		if _index >= WAYPOINTS.size() - 1:
			_done = true
			_stop_smoke()
	else:
		global_position += to.normalized() * step

func _stop_smoke() -> void:
	for child in get_children():
		if child is GPUParticles3D:
			child.emitting = false
