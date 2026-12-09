extends Control

## Isolated Clash Atelier stage used by the presentation laboratory.
## It reproduces the canvas-only context of the approved HTML (neutral
## background, authored ballPos/trail3 positions and low-poly ball shading)
## so the production PowerClashRenderer can be compared frame by frame.
## This is a lab harness, never used by gameplay.

const HIT := 0.7
const THIRD_ABS := 1.48
const TAU := PI * 2.0
const TINT := [Color("#66ecdd"), Color("#ff8551")]
const BALL_COLORS := [Color("#60ccbe"), Color("#f18e5e"), Color("#f5c060")]
const AX := Vector3(0.97227, 0.0, -0.23334)
const U := Vector3.UP
const B := Vector3(0.23334, 0.0, 0.97227) # cross(AX, U)
const C := Vector3(0.0, 1.75, 0.0)

var case_id := "duel"
var elapsed := 0.0 # seconds after contact
var camera: Camera3D
var show_shadows := false
var arena := false


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)


func set_state(p_case: String, p_elapsed: float) -> void:
	case_id = p_case
	elapsed = maxf(0.0, p_elapsed)
	queue_redraw()


func _draw() -> void:
	draw_rect(Rect2(Vector2.ZERO, size), Color("#101820"))
	if camera == null or not is_instance_valid(camera):
		return
	var data := _cam_data()
	if data.is_empty():
		return
	var t_html := HIT + elapsed
	var stop := _stop_at()
	var stop_third := _third_at()
	if arena:
		_draw_arena(data)
	var n := 2 if case_id == "duel" else 3
	for i in range(n):
		_trail3(i, t_html, stop, stop_third, data)
	var polys: Array = []
	for i in range(n):
		var p := _ball_pos(i, t_html, stop, stop_third)
		_sphere(p, 0.29, BALL_COLORS[i], data, polys)
	polys.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return float(a["d"]) > float(b["d"]))
	for o in polys:
		var pts: PackedVector2Array = o["pts"]
		var col: Color = o["color"]
		RenderingServer.canvas_item_add_triangle_array(
			get_canvas_item(), PackedInt32Array([0, 1, 2, 0, 2, 3]), pts,
			PackedColorArray([col, col, col, col]))
		if o.get("stroke", false):
			draw_polyline(pts, Color("#8b512322"), 0.7, true)


# ---------------------------------------------------------------------------
# Camera + projection, identical to the HTML action/clash camera
# ---------------------------------------------------------------------------
func _draw_arena(data: Dictionary) -> void:
	var y := 0.0
	_quad(Vector3(-18, y, -9), Vector3(18, y, -9), Vector3(18, y, 9), Vector3(-18, y, 9), Color("#1d3032"), data)
	_quad(Vector3(-18, y + 0.002, 0), Vector3(0, y + 0.002, 0), Vector3(0, y + 0.002, 9), Vector3(-18, y + 0.002, 9), Color("#203638"), data)
	_quad(Vector3(0, y + 0.002, -9), Vector3(18, y + 0.002, -9), Vector3(18, y + 0.002, 0), Vector3(0, y + 0.002, 0), Color("#4a3b34"), data)
	_quad(Vector3(0, y + 0.002, 0), Vector3(18, y + 0.002, 0), Vector3(18, y + 0.002, 9), Vector3(0, y + 0.002, 9), Color("#4a3b34"), data)
	for x in range(-18, 19, 3):
		_line(Vector3(x, y + 0.01, -9), Vector3(x, y + 0.01, 9), Color("#d8d2b566"), 1.0, data)
	for z in range(-9, 10, 3):
		_line(Vector3(-18, y + 0.01, z), Vector3(18, y + 0.01, z), Color("#d8d2b566"), 1.0, data)
	for x in [-18.0, 0.0, 18.0]:
		_line(Vector3(x, y + 0.02, -9), Vector3(x, y + 0.02, 9), Color("#e9dfb8"), 2.0, data)
	for z in [-9.0, 0.0, 9.0]:
		_line(Vector3(-18, y + 0.02, z), Vector3(18, y + 0.02, z), Color("#e9dfb8"), 2.0, data)


func _quad(a: Vector3, b: Vector3, c: Vector3, d: Vector3, color: Color, data: Dictionary) -> void:
	var pts := PackedVector2Array()
	for v in [a, b, c, d]:
		if _depth(v, data) <= 0.15:
			return
		pts.append(proj(v, data))
	if pts.size() == 4:
		RenderingServer.canvas_item_add_triangle_array(
			get_canvas_item(), PackedInt32Array([0, 1, 2, 0, 2, 3]), pts,
			PackedColorArray([color, color, color, color]))


func _cam_data() -> Dictionary:
	var basis := camera.global_basis
	var fov := deg_to_rad(clampf(camera.fov, 1.0, 179.0))
	return {
		"eye": camera.global_position,
		"forward": -basis.z,
		"right": basis.x,
		"up": basis.y,
		"focal": (size.y * 0.5) / tan(fov * 0.5),
	}


func _depth(v: Vector3, data: Dictionary) -> float:
	return (v - data["eye"]).dot(data["forward"])


func proj(v: Vector3, data: Dictionary) -> Vector2:
	var d := _depth(v, data)
	return Vector2(
		size.x * 0.5 + (v - data["eye"]).dot(data["right"]) * float(data["focal"]) / d,
		size.y * 0.5 - (v - data["eye"]).dot(data["up"]) * float(data["focal"]) / d
	)


func html_point(a: float, b: float, c := 0.0) -> Vector3:
	return C + U * a + B * b + AX * c


func _stop_at() -> float:
	if case_id == "triple":
		return HIT
	if case_id == "interrupt":
		return THIRD_ABS
	return HIT + 1.5


func _third_at() -> float:
	return HIT if case_id == "triple" else THIRD_ABS


func _ball_pos(i: int, t: float, stop: float, third: float) -> Vector3:
	var sign := 1.0 if i == 0 else -1.0
	if i == 2:
		if t <= third:
			var k := clampf(t / third, 0.0, 1.0)
			return html_point(0.12 + sin(k * PI) * 0.28, lerpf(-9.0, -0.47, k), 0.0)
		var d := t - third
		return html_point(-minf(1.45, d * d * 2.5), -0.47 - 4.9 * d, 0.6 * d)
	if t < HIT:
		var k := clampf(t / HIT, 0.0, 1.0)
		return html_point(sin(k * PI) * 0.35, 0.0, sign * lerpf(8.4, 0.31, k))
	if t < stop:
		var a := t - HIT
		return html_point(sin(a * 35.0 + float(i) * PI) * 0.018,
			cos(a * 28.0 + float(i) * PI) * 0.017,
			sign * (0.31 + 0.025 * sin(a * 32.0)))
	var d := t - stop
	return html_point(maxf(-1.45, 0.6 * d - 2.9 * d * d), sign * d, sign * (0.31 + 5.6 * d))


# ---------------------------------------------------------------------------
# trail3()
# ---------------------------------------------------------------------------
func _trail3(i: int, t: float, stop: float, third: float, data: Dictionary) -> void:
	var col: Color = Color("#f9da8c") if i == 2 else TINT[i]
	var arrival := third if i == 2 else HIT
	if t >= arrival and t < stop and i < 2:
		return
	for n in range(1, 13):
		var a := t - float(n) * 0.014
		var b := t - float(n - 1) * 0.014
		if a < 0.0:
			break
		if a < arrival and t >= arrival:
			break
		var q := _ball_pos(i, a, stop, third)
		var r := _ball_pos(i, b, stop, third)
		_line(q, r, col, maxf(0.7, 4.6 * (1.0 - float(n) / 13.0)), data)
		if n < 5:
			_line(q, r, Color("#fff2cb"), maxf(0.55, 1.5 * (1.0 - float(n) / 6.0)), data)


func _line(a: Vector3, b: Vector3, color: Color, width: float, data: Dictionary) -> void:
	if _depth(a, data) <= 0.15 or _depth(b, data) <= 0.15:
		return
	draw_line(proj(a, data), proj(b, data), color, width, true)


# ---------------------------------------------------------------------------
# sphere(): low-poly shaded ball from the HTML, painter-sorted
# ---------------------------------------------------------------------------
func _sphere(p: Vector3, radius: float, color: Color, data: Dictionary, out: Array) -> void:
	var rings: Array = []
	for i in range(6):
		var lat := -PI * 0.5 + float(i) * PI / 5.0
		var ring: Array = []
		for j in range(10):
			var lon := float(j) * PI / 5.0
			ring.append(p + Vector3(
				radius * cos(lat) * cos(lon),
				radius * sin(lat),
				radius * cos(lat) * sin(lon)
			))
		rings.append(ring)
	for i in range(5):
		for j in range(10):
			var vs := [rings[i][j], rings[i][(j + 1) % 10],
				rings[i + 1][(j + 1) % 10], rings[i + 1][j]]
			var pts := PackedVector2Array()
			var depth := 0.0
			var visible := true
			for v in vs:
				var d := _depth(v, data)
				if d <= 0.15:
					visible = false
					break
				pts.append(proj(v, data))
				depth += d
			if not visible or pts.size() != 4:
				continue
			var base: Color = Color("#f9e5b0") if (j == 1 or j == 2) else color
			var k := 0.7 + 0.3 * sin((float(j) + 2.0) / 10.0 * PI) + 0.12 * float(i) / 5.0
			out.append({
				"pts": pts,
				"color": Color(base.r * k, base.g * k, base.b * k, 1.0),
				"d": depth / 4.0,
				"stroke": true,
			})
