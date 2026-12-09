class_name PowerClashRenderer
extends Control

## Renderer dedicado do COURTSIDE POWER CLASH.
## Porta as camadas e as funções matemáticas de Dodgeball_Clash_Atelier.html
## (funções ring/wedge/sparks/clashOverlay). Desenha em espaço de tela a partir
## de pontos 3D no plano perpendicular ao eixo do choque. Não decide física,
## não altera bolas, não usa TIME do shader nem Tweens para o ciclo de vida.

enum Phase { NONE, SUSTAIN, RELEASE, NORMAL }

const W_REF := 960.0
const H_REF := 540.0
const FOCAL_REF := (H_REF * 0.5) / tan(deg_to_rad(32.0))
const INK := Color("#10151c")
const CROWN_CORE := Color("#fff3bd")
const TINT_A_DEFAULT := Color("#66ecdd")
const TINT_B_DEFAULT := Color("#ff8551")
const SPIRAL_INK := Color("#111820")
const OUTER_DARK := Color("#13161e")
const OUTER_LIGHT := Color("#fff0c8")
const PULSE_CORE := Color("#fffef3")
const NORMAL_RING := Color("#f8e5b5")
const NORMAL_WEDGE := Color("#ffdc99")
const RELEASE_RING := Color("#fff0bd")

var phase: int = Phase.NONE
var time := 0.0
var center := Vector3.ZERO
var axis := Vector3.RIGHT
var tint_a := TINT_A_DEFAULT
var tint_b := TINT_B_DEFAULT
var comic := true
var dramatic_finale := true
var camera: Camera3D = null

var _glow_tex: ImageTexture
var _flash_tex: ImageTexture
var _flash_center_tex: ImageTexture
var _up := Vector3.UP
var _side := Vector3.FORWARD

func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_glow_tex = _radial_texture([
		[0.0, Color("#fff2c856")],
		[0.3, Color("#ffc97530")],
		[1.0, Color("#ffbb5500")],
	])
	_flash_tex = _radial_texture([
		[0.0, Color("#fffdf0")],
		[1.0, Color("#fffdf000")],
	])

func _process(_delta: float) -> void:
	if phase != Phase.NONE:
		queue_redraw()

func set_state(p_phase: int, p_time: float, p_center: Vector3, p_axis: Vector3, p_tint_a: Color, p_tint_b: Color, p_comic: bool, p_camera: Camera3D = null, p_finale: bool = true) -> void:
	phase = p_phase
	time = maxf(0.0, p_time)
	center = p_center
	axis = p_axis
	tint_a = p_tint_a
	tint_b = p_tint_b
	comic = p_comic
	camera = p_camera
	dramatic_finale = p_finale
	_build_basis()
	queue_redraw()

func _build_basis() -> void:
	var a := axis
	if a.length_squared() < 0.0001:
		a = Vector3.RIGHT
	a = a.normalized()
	var u := Vector3.UP
	var s := a.cross(u)
	if s.length_squared() < 0.0001:
		u = Vector3.RIGHT
		s = a.cross(u)
	s = s.normalized()
	u = s.cross(a).normalized()
	_side = s
	_up = u

func _cam() -> Camera3D:
	if camera != null and is_instance_valid(camera):
		return camera
	return get_viewport().get_camera_3d()

func _cam_basis() -> Dictionary:
	var cam := _cam()
	if cam == null:
		return {}
	var b := cam.global_basis
	return {
		"eye": cam.global_position,
		"forward": -b.z,
		"right": b.x,
		"up": b.y,
		"focal": (size.y * 0.5) / tan(deg_to_rad(cam.fov) * 0.5),
	}

func _focal_ratio(data: Dictionary) -> float:
	return float(data["focal"]) / FOCAL_REF

func _depth(p: Vector3, data: Dictionary) -> float:
	return (p - data["eye"]).dot(data["forward"])

func _p(p: Vector3, data: Dictionary) -> Vector2:
	var d := _depth(p, data)
	return Vector2(
		size.x * 0.5 + (p - data["eye"]).dot(data["right"]) * float(data["focal"]) / d,
		size.y * 0.5 - (p - data["eye"]).dot(data["up"]) * float(data["focal"]) / d
	)

func _point(a: float, b: float, c: float) -> Vector3:
	return center + _up * a + _side * b + axis.normalized() * c

func _pt(a: float, b: float, c: float) -> Vector3:
	return center + _up * a + _side * b + (axis.normalized() if axis.length_squared() > 0.0001 else Vector3.RIGHT) * c

func _w(scale: float, factor: float, min_html: float, ratio: float) -> float:
	return maxf(min_html * ratio, scale * factor)

func _draw() -> void:
	if phase == Phase.NONE:
		return
	var data := _cam_basis()
	if data.is_empty() or size.x < 2.0 or size.y < 2.0:
		return
	var d := _depth(center, data)
	if d <= 0.15:
		return
	var scale := float(data["focal"]) / d
	var ratio := _focal_ratio(data)
	match phase:
		Phase.SUSTAIN:
			_draw_sustain(data, scale, ratio)
		Phase.RELEASE:
			_draw_release(data, scale, ratio)
		Phase.NORMAL:
			_draw_normal(data, scale, ratio)

func _draw_sustain(data: Dictionary, scale: float, ratio: float) -> void:
	var t := time
	var open := 1.0 - pow(1.0 - clampf(t / 0.13, 0.0, 1.0), 3.0)
	var end := _smooth(clampf((t - 1.15) / 0.35, 0.0, 1.0)) if dramatic_finale else 0.0
	var r := (0.34 + 2.38 * open) * (1.0 + 0.035 * sin(t * 27.0)) * (1.0 + 0.14 * end)
	var p := _p(center, data)

	# Glow radial (sem borda retangular).
	var glow_r := scale * 2.9
	draw_texture_rect(_glow_tex, Rect2(p - Vector2(glow_r, glow_r), Vector2(glow_r * 2.0, glow_r * 2.0)), false, Color(1, 1, 1, 1))

	# Espirais convergentes: 4 por lado, 13 pontos.
	for j in range(2):
		var side := 1.0 if j == 0 else -1.0
		var tint := tint_a if j == 0 else tint_b
		for k in range(4):
			var phase_k := fmod(t * 3.0 + float(k) / 4.0, 1.0)
			var pts: Array[Vector2] = []
			for m in range(13):
				var f := float(m) / 12.0
				var angle := float(k) * TAU / 4.0 + t * 8.0 + f * 1.6
				var rad := (0.38 + 0.25 * sin(f * PI)) * (0.8 + 0.2 * sin(t * 25.0 + float(k)))
				var p3 := _pt(cos(angle) * rad, sin(angle) * rad, side * (0.32 + f * (1.6 + 0.3 * sin(t * 8.0))))
				pts.append(p3)
			_stroke_world(pts, SPIRAL_INK, _w(scale, 0.07, 1.0, ratio), (.5 + .45 * (1.0 - phase_k)) * open, data)
			_stroke_world(pts, tint, _w(scale, 0.039, 1.0, ratio), (.5 + .45 * (1.0 - phase_k)) * open, data)

	# Coroa principal: 4 passagens.
	_ring(r, 0.0, 0.0, TAU, INK, _w(scale, 0.22, 3.0, ratio), 0.92, 0.022, t, data)
	_ring(r, 0.0, 0.0, TAU, CROWN_CORE, _w(scale, 0.115, 2.0, ratio), 0.95, 0.025, t, data)
	_ring(r * 0.94, 0.0, t * 1.8, t * 1.8 + PI, tint_a, _w(scale, 0.065, 2.0, ratio), 1.0, 0.04, t, data)
	_ring(r * 0.94, 0.0, t * 1.8 + PI, t * 1.8 + TAU, tint_b, _w(scale, 0.065, 2.0, ratio), 1.0, 0.04, t, data)

	# Dois anéis internos + 6 arcos secundários.
	for i in range(2):
		var tint := tint_a if i == 0 else tint_b
		var side := 1.0 if i == 0 else -1.0
		var ri := r * (0.73 + 0.07 * sin(t * 17.0 + float(i)))
		var a0 := side * t * 2.5
		var a1 := a0 + PI * 1.65
		_ring(ri, side * 0.18, a0, a1, INK, _w(scale, 0.14, 1.0, ratio), 0.8, 0.045, t, data)
		_ring(ri, side * 0.18, a0, a1, tint, _w(scale, 0.075, 1.5, ratio), 0.9, 0.045, t, data)
		for k in range(3):
			var ph := fmod(t * 1.55 + float(k) / 3.0, 1.0)
			var rad := r * (0.77 + ph * 0.62)
			var s0 := float(k) * 2.1 + t * side * 2.0
			var s1 := s0 + 1.3
			_ring(rad, side * 0.04, s0, s1, tint, _w(scale, 0.035, 1.0, ratio), (1.0 - ph) * 0.73, 0.02, t, data)

	# 20 pontas radiais.
	for j in range(20):
		var ag := float(j) * TAU / 20.0 + t * 0.48
		var rr := r * (1.06 + 0.08 * sin(t * 20.0 + float(j)))
		var extra := 0.42 if j % 3 == 0 else 0.18
		var half := 0.025 + (0.025 if j % 3 == 0 else 0.0)
		var col := Color("#fef2c2") if j % 2 == 0 else (tint_a if j % 2 == 0 else tint_b)
		_wedge(ag, rr, rr + extra * open, half, col, 0.9, data)

	# Comic FX: 8 pares de triângulos externos.
	if comic:
		for j in range(8):
			var ang := float(j) * TAU / 8.0 + t * 0.7
			_wedge(ang, r * 1.18, r * (1.48 + 0.10 * sin(float(j) + t * 11.0)), 0.045, OUTER_DARK, 0.84, data)
			_wedge(ang + 0.015, r * 1.22, r * 1.44, 0.017, OUTER_LIGHT, 0.9, data)

	# Faíscas determinísticas da sustentação.
	_sparks(t, false, false, data, scale, ratio)

	# Pequeno anel central pulsante.
	var pulse := 0.7 + 0.3 * sin(t * 38.0)
	_ring(0.42 + 0.15 * pulse, 0.0, 0.0, TAU, PULSE_CORE, _w(scale, 0.07, 1.5, ratio), 0.7, 0.0, t, data)

	# Flash inicial.
	if t < 0.10:
		var fr := scale * 1.4
		draw_texture_rect(_flash_tex, Rect2(p - Vector2(fr, fr), Vector2(fr * 2.0, fr * 2.0)), false, Color(1, 1, 1, (1.0 - t / 0.10) * 0.64))

func _draw_release(data: Dictionary, scale: float, ratio: float) -> void:
	var k := clampf(time / 0.36, 0.0, 1.0)
	if k >= 1.0:
		return
	var r := _mix(2.7, 4.25, _ease(k))
	for j in range(9):
		var a := float(j) * TAU / 9.0 + time * 2.0
		var tint := tint_a if j % 2 == 0 else tint_b
		_ring(r, 0.0, a, a + 0.33, RELEASE_RING, _w(scale, 0.105 * (1.0 - k), 1.0, ratio), 1.0 - k, 0.04, time, data)
		_ring(r * 0.93, 0.06, a, a + 0.37, tint, _w(scale, 0.06 * (1.0 - k), 1.0, ratio), 1.0 - k, 0.0, time, data)
	_sparks(time, true, false, data, scale, ratio)

func _draw_normal(data: Dictionary, scale: float, ratio: float) -> void:
	var k := clampf(time / 0.22, 0.0, 1.0)
	if k >= 1.0:
		return
	var r := _mix(0.22, 1.03, _ease(k))
	_ring(r, 0.0, 0.0, TAU, NORMAL_RING, _w(scale, 0.09 * (1.0 - k), 1.0, ratio), 1.0 - k, 0.0, time, data)
	for j in range(9):
		_wedge(float(j) * TAU / 9.0, 0.2 + r * 0.35, r * 1.2, 0.035, NORMAL_WEDGE, 1.0 - k, data)
	_sparks(time, false, true, data, scale, ratio)

func _ring(radius: float, offset: float, angle0: float, angle1: float, color: Color, width: float, alpha: float, rough: float, t: float, data: Dictionary) -> void:
	var pts: Array[Vector3] = []
	for i in range(65):
		var a := _mix(angle0, angle1, float(i) / 64.0)
		var r := radius * (1.0 + rough * (sin(a * 9.0 + t * 18.0) * 0.6 + sin(a * 17.0 - t * 12.0) * 0.4))
		pts.append(_point(cos(a) * r, sin(a) * r, offset))
	_stroke_world(pts, color, width, alpha, data, false)

func _wedge(a: float, r0: float, r1: float, half: float, color: Color, alpha: float, data: Dictionary) -> void:
	var vs := [
		_point(cos(a - half) * r0, sin(a - half) * r0, 0.0),
		_point(cos(a) * r1, sin(a) * r1, 0.0),
		_point(cos(a + half) * r0, sin(a + half) * r0, 0.0),
	]
	var pts: PackedVector2Array = []
	for v in vs:
		if _depth(v, data) <= 0.15:
			return
		pts.append(_p(v, data))
	draw_colored_polygon(pts, Color(color.r, color.g, color.b, alpha))

func _sparks(t: float, release: bool, normal: bool, data: Dictionary, scale: float, ratio: float) -> void:
	var count := 18 if normal else (37 if release else 24)
	var life := 0.23 if normal else (0.35 if release else 0.42)
	for j in range(count):
		var a := float(j) * 2.399963 + sin(float(j) * 7.0) * 0.2
		var d := t if (release or normal) else fmod(t + float(j) * 0.071, life)
		if d < 0.0 or d > life:
			continue
		var r := (0.13 if normal else (1.5 if release else 0.95)) + (10.0 if normal else (8.0 if release else 3.8)) * d
		var length := (0.6 if normal else (0.48 if release else 0.24)) * (1.0 - d / life) + 0.05
		var off := sin(float(j) * 13.0) * d * (3.0 if normal else 1.5)
		var col := Color("#fff5d5") if j % 3 == 0 else (tint_a if j % 2 == 0 else tint_b)
		var width := (3.0 if j % 4 == 0 else 1.5) * ratio
		var p0 := _point(cos(a) * r, sin(a) * r, off)
		var p1 := _point(cos(a) * (r + length), sin(a) * (r + length), off)
		if _depth(p0, data) > 0.15 and _depth(p1, data) > 0.15:
			draw_line(_p(p0, data), _p(p1, data), Color(col.r, col.g, col.b, (1.0 - d / life) * 0.9), width, true)

func _stroke_world(pts: Array, color: Color, width: float, alpha: float, data: Dictionary, close := false) -> void:
	if pts.size() < 2 or alpha <= 0.001:
		return
	var screen: Array[Vector2] = []
	var segment: PackedVector2Array = PackedVector2Array()
	for v in pts:
		if _depth(v, data) <= 0.15:
			_flush_polyline(segment, color, width, alpha)
			segment = PackedVector2Array()
			continue
		segment.append(_p(v, data))
	_flush_polyline(segment, color, width, alpha)
	if close and screen.size() >= 3:
		pass

func _flush_polyline(points: PackedVector2Array, color: Color, width: float, alpha: float) -> void:
	if points.size() < 2:
		return
	draw_polyline(points, Color(color.r, color.g, color.b, alpha), maxf(0.5, width), true)

func _radial_texture(stops: Array) -> ImageTexture:
	var dim := 256
	var img := Image.create(dim, dim, false, Image.FORMAT_RGBA8)
	var c := Vector2(dim * 0.5, dim * 0.5)
	for y in range(dim):
		for x in range(dim):
			var rr := Vector2(x - c.x, y - c.y).length() / (dim * 0.5)
			img.set_pixel(x, y, _sample_gradient(stops, clampf(rr, 0.0, 1.0)))
	return ImageTexture.create_from_image(img)

func _sample_gradient(stops: Array, t: float) -> Color:
	for i in range(stops.size() - 1):
		var a: Array = stops[i]
		var b: Array = stops[i + 1]
		if t >= float(a[0]) and t <= float(b[0]):
			var k := (t - float(a[0])) / maxf(float(b[0]) - float(a[0]), 0.0001)
			return (a[1] as Color).lerp(b[1] as Color, k)
	return (stops[stops.size() - 1][1] as Color)

func _smooth(x: float) -> float:
	return x * x * (3.0 - 2.0 * x)

func _ease(x: float) -> float:
	return 1.0 - pow(1.0 - clampf(x, 0.0, 1.0), 3.0)

func _mix(a: float, b: float, t: float) -> float:
	return a + (b - a) * t
