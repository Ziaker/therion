class_name PowerClashRenderer
extends Control

## COURTSIDE POWER CLASH renderer.
##
## Direct port of the approved Clash Atelier canvas composition
## (Dodgeball_Clash_Atelier.html, SHA-256
## c73cf563e4b4b63e8da59df3a1d3757919df663413e5dbd65a93e74876aa3607).
##
## The HTML defines every primitive in the plane perpendicular to the clash
## axis and projects it through the visible camera. This renderer does the
## same: points/curves live in 3D, strokes are projected to the control and
## drawn in screen space, exactly like the canvas.
##
## It is presentation only:
## - never decides physics, ownership, damage or hit results;
## - never touches the balls;
## - receives the authoritative elapsed time and visual phase every frame;
## - keeps working after the participants disappear (it only needs the
##   contact point, axis and time previously stored by the session).
##
## No Tween, no TIME shader, no Time.get_ticks_msec().

enum Phase { NONE, SUSTAIN, RELEASE, NORMAL }

const REF_H := 540.0
const HIT := 0.7
const SUSTAIN_DURATION := 1.5
const RELEASE_DURATION := 0.36
const NORMAL_DURATION := 0.22
const THIRD := 1.48

const INK := Color("#10151c")
const CROWN_CORE := Color("#fff3bd")
const TINT := [Color("#66ecdd"), Color("#ff8551")]
const SPIRAL_INK := Color("#111820")
const OUTER_DARK := Color("#13161e")
const OUTER_LIGHT := Color("#fff0c8")
const PULSE_CORE := Color("#fffef3")
const NORMAL_RING := Color("#f8e5b5")
const NORMAL_WEDGE := Color("#ffdc99")
const RELEASE_RING := Color("#fff0bd")
const SPARK_LIGHT := Color("#fff5d5")
const WEDGE_CREAM := Color("#fef2c2")

const GLOW_STOPS := [
	[0.0, Color("#fff2c856")],
	[0.3, Color("#ffc97530")],
	[1.0, Color("#ffbb5500")],
]
const FLASH_STOPS := [
	[0.0, Color("#fffdf0")],
	[1.0, Color("#fffdf000")],
]

# --- contract fields (filled by the clash session) ---
var run_id := 0
var match_id := 0
var contact_point := Vector3.ZERO
var clash_axis := Vector3.RIGHT
var tint_a: Color = TINT[0]
var tint_b: Color = TINT[1]
var comic_fx := true
var camera_override: Camera3D = null
var end_reason := ""
var external_up := Vector3.ZERO
var external_side := Vector3.ZERO

# --- authoritative presentation state ---
var phase: int = Phase.NONE
var phase_time := 0.0

# --- derived local basis (perpendicular to the clash axis) ---
var _up := Vector3.UP
var _side := Vector3.FORWARD
var _axis := Vector3.RIGHT

var _glow_tex: ImageTexture
var _flash_tex: ImageTexture


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_glow_tex = _radial_texture(GLOW_STOPS)
	_flash_tex = _radial_texture(FLASH_STOPS)


func configure(p_run_id: int, p_match_id: int, p_contact: Vector3, p_axis: Vector3,
		p_tint_a: Color = TINT[0], p_tint_b: Color = TINT[1],
		p_comic: bool = true, p_camera: Camera3D = null,
		p_up: Vector3 = Vector3.ZERO, p_side: Vector3 = Vector3.ZERO) -> void:
	run_id = p_run_id
	match_id = p_match_id
	contact_point = p_contact
	clash_axis = p_axis if p_axis.length_squared() > 0.0001 else Vector3.RIGHT
	tint_a = p_tint_a
	tint_b = p_tint_b
	comic_fx = p_comic
	camera_override = p_camera
	external_up = p_up
	external_side = p_side
	_build_basis()
	queue_redraw()


func set_phase(p_phase: int, p_time: float, p_end_reason: String = "") -> void:
	if p_phase != phase:
		end_reason = p_end_reason
	phase = p_phase
	phase_time = maxf(0.0, p_time)
	queue_redraw()


func clear_visual() -> void:
	phase = Phase.NONE
	phase_time = 0.0
	end_reason = ""
	queue_redraw()


func is_active() -> bool:
	return phase != Phase.NONE


## Read-only metrics for the frame-by-frame audit and tests.
func metrics() -> Dictionary:
	var data := _camera_data()
	if data.is_empty():
		return {}
	var depth := _depth(contact_point, data)
	return {
		"size": size,
		"eye": data["eye"],
		"forward": data["forward"],
		"focal": float(data["focal"]),
		"depth": depth,
		"scale": float(data["focal"]) / depth if depth > 0.0001 else 0.0,
		"center": _proj(contact_point, data) if depth > 0.15 else Vector2.ZERO,
		"axis": _axis,
		"side": _side,
		"up": _up,
	}


func _build_basis() -> void:
	_axis = clash_axis.normalized() if clash_axis.length_squared() > 0.0001 else Vector3.RIGHT
	# External basis is supplied by the session; it is projected exactly like
	# the HTML U/B vectors. Fall back to the canonical construction if absent.
	if external_up.length_squared() > 0.000001 and external_side.length_squared() > 0.000001:
		_up = external_up.normalized()
		_side = external_side - _axis * external_side.dot(_axis)
		if _side.length_squared() > 0.000001:
			_side = _side.normalized()
			_up = _side.cross(_axis).normalized()
			return
	# Canonical HTML basis: B = cross(AX, worldUp). When the axis is nearly
	# vertical, worldUp is unusable, so a stable fallback keeps B non-zero.
	var up_hint := Vector3.UP
	if absf(_axis.dot(up_hint)) > 0.985:
		up_hint = Vector3.FORWARD
	_side = _axis.cross(up_hint)
	if _side.length_squared() < 0.000001:
		up_hint = Vector3.RIGHT
		_side = _axis.cross(up_hint)
	_side = _side.normalized()
	_up = _side.cross(_axis).normalized()


func _process(_delta: float) -> void:
	# The owner calls set_phase every rendered frame with an authoritative
	# time. Repainting here keeps the Control alive without owning time.
	if phase != Phase.NONE:
		queue_redraw()


func _draw() -> void:
	if phase == Phase.NONE or size.x < 2.0 or size.y < 2.0:
		return
	var data := _camera_data()
	if data.is_empty():
		return
	var depth := _depth(contact_point, data)
	if depth <= 0.15:
		return
	var scale := float(data["focal"]) / depth
	var px := size.y / REF_H
	match phase:
		Phase.SUSTAIN:
			_draw_sustain(data, scale, px)
		Phase.RELEASE:
			_draw_release(data, scale, px)
		Phase.NORMAL:
			_draw_normal(data, scale, px)


# ---------------------------------------------------------------------------
# Camera / projection (proj() in the HTML)
# ---------------------------------------------------------------------------
func _camera_data() -> Dictionary:
	var cam := _camera()
	if cam == null or not is_instance_valid(cam):
		return {}
	var basis := cam.global_basis
	var fov := deg_to_rad(clampf(cam.fov, 1.0, 179.0))
	return {
		"eye": cam.global_position,
		"forward": -basis.z,
		"right": basis.x,
		"up": basis.y,
		"focal": (size.y * 0.5) / tan(fov * 0.5),
	}


func _camera() -> Camera3D:
	if camera_override != null and is_instance_valid(camera_override):
		return camera_override
	if is_inside_tree():
		return get_viewport().get_camera_3d()
	return null


func _depth(p: Vector3, data: Dictionary) -> float:
	return (p - data["eye"]).dot(data["forward"])


func _proj(p: Vector3, data: Dictionary) -> Vector2:
	var depth := _depth(p, data)
	return Vector2(
		size.x * 0.5 + (p - data["eye"]).dot(data["right"]) * float(data["focal"]) / depth,
		size.y * 0.5 - (p - data["eye"]).dot(data["up"]) * float(data["focal"]) / depth
	)


## point(a, b, c) from the HTML: C + U*a + B*b + AX*c.
func _point(a: float, b: float, c: float) -> Vector3:
	return contact_point + _up * a + _side * b + _axis * c


# ---------------------------------------------------------------------------
# Sustain (the 1.5 s crown)
# ---------------------------------------------------------------------------
func _draw_sustain(data: Dictionary, scale: float, px: float) -> void:
	var t := phase_time
	var open := _ease(clampf(t / 0.13, 0.0, 1.0)) # 1-(1-x)^3
	var end := _smooth(clampf((t - 1.15) / 0.35, 0.0, 1.0))
	var radius := (0.34 + 2.38 * open) * (1.0 + 0.035 * sin(t * 27.0)) * (1.0 + 0.14 * end)
	var p := _proj(contact_point, data)

	# Radial glow. This is a texture, not bloom; it has no rectangular edge
	# because the last gradient stop is fully transparent.
	var glow_r := scale * 2.9
	if glow_r > 0.5:
		draw_texture_rect(_glow_tex,
			Rect2(p - Vector2(glow_r, glow_r), Vector2(glow_r * 2.0, glow_r * 2.0)),
			false, Color(1, 1, 1, 1))

	# Converging force ribbons: 4 per side, 13 points each. They wrap around
	# each ball and make the opposition legible.
	for j in range(2):
		var side := 1.0 if j == 0 else -1.0
		var tint: Color = tint_a if j == 0 else tint_b
		for k in range(4):
			var ph := fposmod(t * 3.0 + float(k) / 4.0, 1.0)
			var pts: Array[Vector3] = []
			for m in range(13):
				var f := float(m) / 12.0
				var ang := float(k) * TAU / 4.0 + t * 8.0 + f * 1.6
				var rad := (0.38 + 0.25 * sin(f * PI)) * (0.8 + 0.2 * sin(t * 25.0 + float(k)))
				pts.append(_point(cos(ang) * rad, sin(ang) * rad,
					side * (0.32 + f * (1.6 + 0.3 * sin(t * 8.0)))))
			var alpha := (0.5 + 0.45 * (1.0 - ph)) * open
			_stroke_world(pts, SPIRAL_INK, _w(scale, 0.07, 1.0, px), alpha, data)
			_stroke_world(pts, tint, _w(scale, 0.039, 1.0, px), alpha, data)

	# Four crown passes.
	_ring(radius, 0.0, 0.0, TAU, INK, _w(scale, 0.22, 3.0, px), 0.92, 0.022, t, data)
	_ring(radius, 0.0, 0.0, TAU, CROWN_CORE, _w(scale, 0.115, 2.0, px), 0.95, 0.025, t, data)
	_ring(radius * 0.94, 0.0, t * 1.8, t * 1.8 + PI, tint_a, _w(scale, 0.065, 2.0, px), 1.0, 0.04, t, data)
	_ring(radius * 0.94, 0.0, t * 1.8 + PI, t * 1.8 + TAU, tint_b, _w(scale, 0.065, 2.0, px), 1.0, 0.04, t, data)

	# Two inner rings + six secondary arcs.
	for i in range(2):
		var tint: Color = tint_a if i == 0 else tint_b
		var side := 1.0 if i == 0 else -1.0
		var ri := radius * (0.73 + 0.07 * sin(t * 17.0 + float(i)))
		var a0 := side * t * 2.5
		var a1 := a0 + PI * 1.65
		_ring(ri, side * 0.18, a0, a1, INK, _w(scale, 0.14, 1.0, px), 0.8, 0.045, t, data)
		_ring(ri, side * 0.18, a0, a1, tint, _w(scale, 0.075, 1.5, px), 0.9, 0.045, t, data)
		for k in range(3):
			var ph := fposmod(t * 1.55 + float(k) / 3.0, 1.0)
			var rad := radius * (0.77 + ph * 0.62)
			var s0 := float(k) * 2.1 + t * side * 2.0
			var s1 := s0 + 1.3
			_ring(rad, side * 0.04, s0, s1, tint, _w(scale, 0.035, 1.0, px),
				(1.0 - ph) * 0.73, 0.02, t, data)

	# Twenty radial wedges.
	for j in range(20):
		var ang := float(j) * TAU / 20.0 + t * 0.48
		var rr := radius * (1.06 + 0.08 * sin(t * 20.0 + float(j)))
		var extra := 0.42 if j % 3 == 0 else 0.18
		var half := 0.025 + (0.025 if j % 3 == 0 else 0.0)
		var col: Color = WEDGE_CREAM if j % 2 == 0 else tint_b
		_wedge(ang, rr, rr + extra * open, half, col, 0.9, data)

	# Comic FX: eight pairs of outer triangles.
	if comic_fx:
		for j in range(8):
			var ang := float(j) * TAU / 8.0 + t * 0.7
			_wedge(ang, radius * 1.18,
				radius * (1.48 + 0.10 * sin(float(j) + t * 11.0)),
				0.045, OUTER_DARK, 0.84, data)
			_wedge(ang + 0.015, radius * 1.22, radius * 1.44, 0.017, OUTER_LIGHT, 0.9, data)

	# Deterministic sparks.
	_sparks(t, false, false, data, px)

	# Central pulse ring (not in the first prompt; present in the HTML).
	var pulse := 0.7 + 0.3 * sin(t * 38.0)
	_ring(0.42 + 0.15 * pulse, 0.0, 0.0, TAU, PULSE_CORE,
		_w(scale, 0.07, 1.5, px), 0.7, 0.0, t, data)

	# Initial flash, first 0.10 s.
	if t < 0.10:
		var fr := scale * 1.4
		if fr > 0.5:
			draw_texture_rect(_flash_tex,
				Rect2(p - Vector2(fr, fr), Vector2(fr * 2.0, fr * 2.0)),
				false, Color(1, 1, 1, (1.0 - t / 0.10) * 0.64))


# ---------------------------------------------------------------------------
# Natural rupture (0.36 s)
# ---------------------------------------------------------------------------
func _draw_release(data: Dictionary, scale: float, px: float) -> void:
	var d := phase_time
	var k := clampf(d / RELEASE_DURATION, 0.0, 1.0)
	if k >= 1.0:
		return
	var radius := _mix(2.7, 4.25, _ease(k))
	for j in range(9):
		var ang := float(j) * TAU / 9.0 + d * 2.0
		var tint: Color = tint_a if j % 2 == 0 else tint_b
		_ring(radius, 0.0, ang, ang + 0.33, RELEASE_RING,
			_w(scale, 0.105 * (1.0 - k), 1.0, px), 1.0 - k, 0.04, d, data)
		_ring(radius * 0.93, 0.06, ang, ang + 0.37, tint,
			_w(scale, 0.06 * (1.0 - k), 1.0, px), 1.0 - k, 0.0, d, data)
	_sparks(d, true, false, data, px)


# ---------------------------------------------------------------------------
# Normal impact (0.22 s): triple impact and clash break
# ---------------------------------------------------------------------------
func _draw_normal(data: Dictionary, scale: float, px: float) -> void:
	var d := phase_time
	var k := clampf(d / NORMAL_DURATION, 0.0, 1.0)
	if k >= 1.0:
		return
	var radius := _mix(0.22, 1.03, _ease(k))
	_ring(radius, 0.0, 0.0, TAU, NORMAL_RING,
		_w(scale, 0.09 * (1.0 - k), 1.0, px), 1.0 - k, 0.0, d, data)
	for j in range(9):
		_wedge(float(j) * TAU / 9.0, 0.2 + radius * 0.35, radius * 1.2,
			0.035, NORMAL_WEDGE, 1.0 - k, data)
	_sparks(d, false, true, data, px)


# ---------------------------------------------------------------------------
# Primitives (ring / wedge / pathWorld / line)
# ---------------------------------------------------------------------------
func _ring(radius: float, offset: float, angle0: float, angle1: float,
		color: Color, width: float, alpha: float, rough: float, t: float,
		data: Dictionary) -> void:
	if alpha <= 0.001 or width <= 0.01:
		return
	var pts: Array[Vector3] = []
	for i in range(65):
		var ang := _mix(angle0, angle1, float(i) / 64.0)
		var rr := radius * (1.0 + rough * (sin(ang * 9.0 + t * 18.0) * 0.6
			+ sin(ang * 17.0 - t * 12.0) * 0.4))
		pts.append(_point(cos(ang) * rr, sin(ang) * rr, offset))
	_stroke_world(pts, color, width, alpha, data, absf((angle1 - angle0) - TAU) < 0.01)


func _wedge(ang: float, r0: float, r1: float, half: float,
		color: Color, alpha: float, data: Dictionary) -> void:
	if alpha <= 0.001:
		return
	var verts := [
		_point(cos(ang - half) * r0, sin(ang - half) * r0, 0.0),
		_point(cos(ang) * r1, sin(ang) * r1, 0.0),
		_point(cos(ang + half) * r0, sin(ang + half) * r0, 0.0),
	]
	var screen := PackedVector2Array()
	for v in verts:
		if _depth(v, data) <= 0.15:
			return
		screen.append(_proj(v, data))
	if screen.size() == 3:
		var col := Color(color.r, color.g, color.b, alpha)
		RenderingServer.canvas_item_add_triangle_array(
			get_canvas_item(), PackedInt32Array([0, 1, 2]), screen,
			PackedColorArray([col, col, col]))


## pathWorld() + lineJoin=miter + lineCap=butt, built as one triangle ribbon so
## a translucent stroke blends once instead of once per segment. When the path
## crosses the near plane, it is split exactly like pathWorld() restarts it.
func _stroke_world(pts: Array, color: Color, width: float, alpha: float,
		data: Dictionary, closed := false) -> void:
	if pts.size() < 2 or alpha <= 0.001 or width <= 0.01:
		return
	var chunks: Array[PackedVector2Array] = []
	var current := PackedVector2Array()
	for v in pts:
		if _depth(v, data) <= 0.15:
			if current.size() >= 2:
				chunks.append(current)
			current = PackedVector2Array()
			continue
		current.append(_proj(v, data))
	if current.size() >= 2:
		chunks.append(current)
	for chunk in chunks:
		_ribbon(chunk, color, width, alpha, closed and chunk.size() == pts.size())


func _ribbon(points: PackedVector2Array, color: Color, width: float, alpha: float, closed: bool) -> void:
	var n := points.size()
	if n < 2:
		return
	# Ignore duplicated consecutive samples (the HTML would draw a zero-length
	# segment; skipping it avoids NaN normals).
	var clean := PackedVector2Array()
	for p in points:
		if clean.is_empty() or clean[clean.size() - 1].distance_squared_to(p) > 0.000001:
			clean.append(p)
	if closed and clean.size() >= 3 and clean[0].distance_squared_to(clean[clean.size() - 1]) < 0.0001:
		clean.remove_at(clean.size() - 1)
	n = clean.size()
	if n < 2:
		return
	if n == 2 and not closed:
		# Straight spark/trail stroke: butt caps, no miter math.
		var d := (clean[1] - clean[0]).normalized()
		var nrm := Vector2(-d.y, d.x) * (width * 0.5)
		_draw_quad(clean[0] + nrm, clean[1] + nrm, clean[1] - nrm, clean[0] - nrm, color, alpha)
		return

	var left := PackedVector2Array()
	var right := PackedVector2Array()
	var half := width * 0.5
	var miter_limit := width * 5.0
	for i in range(n):
		var prev_i := i - 1
		var next_i := i + 1
		if closed:
			prev_i = (i - 1 + n) % n
			next_i = (i + 1) % n
		else:
			prev_i = maxi(i - 1, 0)
			next_i = mini(i + 1, n - 1)
		var dir_in := (clean[i] - clean[prev_i])
		var dir_out := (clean[next_i] - clean[i])
		if dir_in.length_squared() < 0.000001:
			dir_in = dir_out
		if dir_out.length_squared() < 0.000001:
			dir_out = dir_in
		dir_in = dir_in.normalized()
		dir_out = dir_out.normalized()
		var norm_in := Vector2(-dir_in.y, dir_in.x)
		var norm_out := Vector2(-dir_out.y, dir_out.x)
		var miter := norm_in + norm_out
		if miter.length_squared() < 0.000001:
			miter = norm_in
		miter = miter.normalized()
		var denom := miter.dot(norm_in)
		var miter_len := half / maxf(absf(denom), 0.08)
		miter_len = minf(miter_len, miter_limit)
		left.append(clean[i] + miter * miter_len)
		right.append(clean[i] - miter * miter_len)

	var verts := PackedVector2Array()
	var colors := PackedColorArray()
	var indices := PackedInt32Array()
	var col := Color(color.r, color.g, color.b, alpha)
	var seg_count := n if closed else n - 1
	for i in range(seg_count):
		var j := (i + 1) % n
		var base := verts.size()
		verts.append(left[i])
		verts.append(right[i])
		verts.append(left[j])
		verts.append(right[j])
		for _k in range(4):
			colors.append(col)
		indices.append(base)
		indices.append(base + 1)
		indices.append(base + 3)
		indices.append(base)
		indices.append(base + 3)
		indices.append(base + 2)
	if verts.size() >= 3 and indices.size() >= 3:
		RenderingServer.canvas_item_add_triangle_array(
			get_canvas_item(), indices, verts, colors)


func _draw_quad(a: Vector2, b: Vector2, c: Vector2, d: Vector2,
		color: Color, alpha: float) -> void:
	var verts := PackedVector2Array([a, b, c, d])
	var colors := PackedColorArray([
		Color(color.r, color.g, color.b, alpha),
		Color(color.r, color.g, color.b, alpha),
		Color(color.r, color.g, color.b, alpha),
		Color(color.r, color.g, color.b, alpha),
	])
	var indices := PackedInt32Array([0, 1, 2, 0, 2, 3])
	RenderingServer.canvas_item_add_triangle_array(
		get_canvas_item(), indices, verts, colors)


func _line_world(a: Vector3, b: Vector3, color: Color, width: float,
		alpha: float, data: Dictionary) -> void:
	if alpha <= 0.001:
		return
	if _depth(a, data) <= 0.15 or _depth(b, data) <= 0.15:
		return
	draw_line(_proj(a, data), _proj(b, data),
		Color(color.r, color.g, color.b, alpha), maxf(0.5, width), true)


# ---------------------------------------------------------------------------
# sparks() — deterministic, no global RNG
# ---------------------------------------------------------------------------
func _sparks(t: float, release: bool, normal: bool, data: Dictionary, px: float) -> void:
	var count := 18 if normal else (37 if release else 24)
	var life := 0.23 if normal else (0.35 if release else 0.42)
	for j in range(count):
		var ang := float(j) * 2.399963 + sin(float(j) * 7.0) * 0.2
		var d := t if (release or normal) else fposmod(t + float(j) * 0.071, life)
		if d < 0.0 or d > life:
			continue
		var radius := (0.13 if normal else (1.5 if release else 0.95)) \
			+ (10.0 if normal else (8.0 if release else 3.8)) * d
		var length := (0.6 if normal else (0.48 if release else 0.24)) * (1.0 - d / life) + 0.05
		var offset := sin(float(j) * 13.0) * d * (3.0 if normal else 1.5)
		var col: Color = SPARK_LIGHT if j % 3 == 0 else (tint_a if j % 2 == 0 else tint_b)
		var width := (3.0 if j % 4 == 0 else 1.5) * px
		var a := _point(cos(ang) * radius, sin(ang) * radius, offset)
		var b := _point(cos(ang) * (radius + length), sin(ang) * (radius + length), offset)
		_line_world(a, b, col, width, (1.0 - d / life) * 0.9, data)


# ---------------------------------------------------------------------------
# Helpers / test hooks
# ---------------------------------------------------------------------------
func _w(scale: float, factor: float, min_html: float, px: float) -> float:
	return maxf(min_html * px, scale * factor)


func _radial_texture(stops: Array) -> ImageTexture:
	var dim := 128
	var img := Image.create(dim, dim, false, Image.FORMAT_RGBA8)
	var center := Vector2(dim * 0.5, dim * 0.5)
	for y in range(dim):
		for x in range(dim):
			var rr := Vector2(x - center.x, y - center.y).length() / (dim * 0.5)
			img.set_pixel(x, y, _sample_gradient(stops, clampf(rr, 0.0, 1.0)))
	return ImageTexture.create_from_image(img)


func _sample_gradient(stops: Array, t: float) -> Color:
	for i in range(stops.size() - 1):
		var a: Array = stops[i]
		var b: Array = stops[i + 1]
		if t >= float(a[0]) and t <= float(b[0]):
			var k := (t - float(a[0])) / maxf(float(b[0]) - float(a[0]), 0.0001)
			return (a[1] as Color).lerp(b[1] as Color, k)
	return stops[stops.size() - 1][1]


func _smooth(x: float) -> float:
	var c := clampf(x, 0.0, 1.0)
	return c * c * (3.0 - 2.0 * c)


func _ease(x: float) -> float:
	return 1.0 - pow(1.0 - clampf(x, 0.0, 1.0), 3.0)


func _mix(a: float, b: float, t: float) -> float:
	return a + (b - a) * t


# Pure math hooks used by the presentation tests. They are the HTML formulas.
static func crown_radius(t: float, finale := true) -> float:
	var open := 1.0 - pow(1.0 - clampf(t / 0.13, 0.0, 1.0), 3.0)
	var end := 0.0
	if finale:
		var x := clampf((t - 1.15) / 0.35, 0.0, 1.0)
		end = x * x * (3.0 - 2.0 * x)
	return (0.34 + 2.38 * open) * (1.0 + 0.035 * sin(t * 27.0)) * (1.0 + 0.14 * end)


static func ring_point_radius(radius: float, rough: float, angle: float, t: float) -> float:
	return radius * (1.0 + rough * (sin(angle * 9.0 + t * 18.0) * 0.6
		+ sin(angle * 17.0 - t * 12.0) * 0.4))


static func spark_count(normal: bool, release: bool) -> int:
	return 18 if normal else (37 if release else 24)


static func spark_life(normal: bool, release: bool) -> float:
	return 0.23 if normal else (0.35 if release else 0.42)


static func local_basis(axis: Vector3) -> Dictionary:
	var ax := axis.normalized() if axis.length_squared() > 0.0001 else Vector3.RIGHT
	var up_hint := Vector3.UP
	if absf(ax.dot(up_hint)) > 0.985:
		up_hint = Vector3.FORWARD
	var side := ax.cross(up_hint)
	if side.length_squared() < 0.000001:
		up_hint = Vector3.RIGHT
		side = ax.cross(up_hint)
	side = side.normalized()
	var up := side.cross(ax).normalized()
	return {"axis": ax, "side": side, "up": up}
