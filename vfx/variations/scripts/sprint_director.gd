extends Node3D

const BURSTS: Array[float] = [0.8, 3.6]
const WEDGE_POOL := 44

var _t := 0.0
var _wedges: Array[Dictionary] = []
var _next_wedge := 0
var _fired: Array[bool] = [false, false]
var _rng := RandomNumberGenerator.new()

@onready var cam: Camera3D = $Camera3D
@onready var wedge_root: Node3D = $Wedges
@onready var ramp0: MeshInstance3D = $Ramp0
@onready var ramp1: MeshInstance3D = $Ramp1
@onready var ramp2: MeshInstance3D = $Ramp2
@onready var dust_kick: GPUParticles3D = $DustKick
@onready var grain_kick: GPUParticles3D = $GrainKick
@onready var speed_lines: MeshInstance3D = $SpeedLines

func _ready() -> void:
	_rng.seed = 17
	var mat := ShaderMaterial.new()
	mat.shader = load("res://vfx/shaders/sprint_wedge.gdshader")
	var quad := QuadMesh.new()
	quad.size = Vector2(1, 1)
	quad.material = mat
	for i in WEDGE_POOL:
		var node := MeshInstance3D.new()
		node.name = "Wedge%d" % i
		node.mesh = quad
		node.visible = false
		node.set_instance_shader_parameter("tint", Color(1, 1, 1, 0))
		wedge_root.add_child(node)
		_wedges.append({
			"node": node, "active": false, "age": 0.0, "delay": 0.0, "life": 1.0,
			"start": Vector3.ZERO, "dir": Vector3.RIGHT, "speed": 0.0,
			"length": 1.0, "width": 1.0, "alpha": 1.0,
		})
	var ramps: Array[MeshInstance3D] = [ramp0, ramp1, ramp2]
	for ramp in ramps:
		ramp.set_instance_shader_parameter("tint", Color(1, 1, 1, 0))

func _process(delta: float) -> void:
	_t += delta

	for i in BURSTS.size():
		if not _fired[i] and _t >= BURSTS[i]:
			_fired[i] = true
			_fire_burst(BURSTS[i])

	_update_wedges(delta)
	_update_ramps()
	_update_camera()

func _next() -> Dictionary:
	var w: Dictionary = _wedges[_next_wedge]
	_next_wedge = (_next_wedge + 1) % WEDGE_POOL
	return w

func _fire_burst(at: float) -> void:
	# Two hero ramps composed low and mid diagonal.
	var heroes := [
		{"start": Vector3(-8.0, 0.6, -1.5), "len": 12.0, "wid": 2.2, "alpha": 0.5, "speed": 8.0, "delay": 0.0},
		{"start": Vector3(-2.0, 2.0, -2.5), "len": 10.0, "wid": 1.8, "alpha": 0.4, "speed": 7.5, "delay": 0.05},
		{"start": Vector3(2.0, 3.2, -4.0), "len": 8.0, "wid": 1.2, "alpha": 0.3, "speed": 7.0, "delay": 0.1},
	]
	for h in heroes:
		var w := _next()
		w["active"] = true
		w["age"] = 0.0
		w["delay"] = h["delay"]
		w["life"] = 1.9
		w["start"] = h["start"]
		var ang := deg_to_rad(24.0)
		w["dir"] = Vector3(cos(ang), sin(ang), 0.0)
		w["speed"] = h["speed"]
		w["length"] = h["len"]
		w["width"] = h["wid"]
		w["alpha"] = h["alpha"]

	# Medium speed wedges.
	for i in 10:
		var w := _next()
		w["active"] = true
		w["age"] = 0.0
		w["delay"] = i * 0.045
		w["life"] = _rng.randf_range(0.95, 1.35)
		w["start"] = Vector3(_rng.randf_range(-9.0, 4.0), _rng.randf_range(0.5, 4.5), _rng.randf_range(-6.0, -1.0))
		var ang := deg_to_rad(_rng.randf_range(18.0, 30.0))
		w["dir"] = Vector3(cos(ang), sin(ang), 0.0)
		w["speed"] = _rng.randf_range(9.0, 13.0)
		w["length"] = _rng.randf_range(3.5, 6.0)
		w["width"] = _rng.randf_range(0.8, 1.3)
		w["alpha"] = _rng.randf_range(0.45, 0.7)

	# Late echo wave keeps the ramps on screen through the gesture.
	for i in 4:
		var w := _next()
		w["active"] = true
		w["age"] = 0.0
		w["delay"] = 0.30 + i * 0.05
		w["life"] = 1.2
		w["start"] = Vector3(_rng.randf_range(-3.0, 2.0), _rng.randf_range(1.0, 3.4), _rng.randf_range(-4.0, -2.0))
		var ang := deg_to_rad(_rng.randf_range(22.0, 28.0))
		w["dir"] = Vector3(cos(ang), sin(ang), 0.0)
		w["speed"] = _rng.randf_range(8.0, 10.0)
		w["length"] = _rng.randf_range(3.0, 5.0)
		w["width"] = _rng.randf_range(0.5, 0.8)
		w["alpha"] = _rng.randf_range(0.3, 0.45)

	dust_kick.restart()
	grain_kick.restart()

func _update_wedges(delta: float) -> void:
	for w in _wedges:
		if not w["active"]:
			continue
		w["age"] += delta
		var a: float = w["age"] - w["delay"]
		var node: MeshInstance3D = w["node"]
		if a < 0.0:
			node.visible = false
			continue
		var p: float = clampf(a / w["life"], 0.0, 1.0)
		if p >= 1.0:
			w["active"] = false
			node.visible = false
			continue
		var stretch: float = lerpf(0.65, 1.15, p)
		var dir: Vector3 = w["dir"]
		node.visible = true
		node.position = w["start"] + dir * w["speed"] * a
		node.rotation = Vector3(0.0, 0.0, atan2(dir.y, dir.x))
		node.scale = Vector3(w["length"] * stretch, w["width"], 1.0)
		var env: float = smoothstep(0.0, 0.12, p) * (1.0 - smoothstep(0.55, 1.0, p))
		node.set_instance_shader_parameter("tint", Color(1, 1, 1, w["alpha"] * env))

func _ramp_flash(burst_time: float, index: int, ramp: MeshInstance3D) -> void:
	var dt: float = _t - (burst_time + 0.10 * index)
	var alpha := 0.0
	if dt > 0.0:
		alpha = smoothstep(0.0, 0.08, dt) * exp(-maxf(dt - 0.08, 0.0) * 1.5)
	ramp.set_instance_shader_parameter("tint", Color(1, 1, 1, alpha * 0.9))

func _update_ramps() -> void:
	var ramps: Array[MeshInstance3D] = [ramp0, ramp1, ramp2]
	var best := 0.0
	var best_index := 0
	for i in BURSTS.size():
		var dt: float = _t - BURSTS[i]
		if dt > 0.0 and dt < 2.2:
			best = maxf(best, dt)
			best_index = i
	if best <= 0.0:
		for ramp in ramps:
			ramp.set_instance_shader_parameter("tint", Color(1, 1, 1, 0))
		return
	for i in ramps.size():
		_ramp_flash(BURSTS[best_index], i, ramps[i])

func _update_camera() -> void:
	var kick := 0.0
	for b in BURSTS:
		var dt: float = _t - b
		if dt > 0.0:
			kick = maxf(kick, smoothstep(0.0, 0.12, dt) * exp(-maxf(dt - 0.12, 0.0) * 2.4))
	var base := Vector3(0.0, 3.2, 12.5)
	var shake := Vector3(sin(_t * 67.0) * 0.016, sin(_t * 53.0 + 1.0) * 0.01, 0.0)
	cam.position = base + Vector3(0.45 * kick, 0.05 * kick, -0.8 * kick) + shake
	cam.rotation_degrees = Vector3(-4.0 - 1.4 * kick, -1.5 * kick, 1.2 * kick)

	var lines_mat: ShaderMaterial = speed_lines.mesh.material as ShaderMaterial
	lines_mat.set_shader_parameter("density", 0.05 + 0.95 * kick)
