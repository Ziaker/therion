extends Node3D

const CAPTURE_TIMES: Array[float] = [0.7, 1.9, 3.2, 4.6, 6.1, 7.6]
const CAPTURE_DIR := "res://captures"

var _capturing := false
var _elapsed := 0.0
var _next_index := 0
var _busy := false
var _saved: Array[String] = []

func _ready() -> void:
	_setup_particles()
	_capturing = "vfx-capture" in OS.get_cmdline_user_args() or OS.get_environment("VFX_CAPTURE") == "1"
	if _capturing:
		print("[vfx] capture mode armed: ", CAPTURE_TIMES)

func _setup_particles() -> void:
	_set_scale_curve("Smoke", [Vector2(0.0, 0.3), Vector2(0.55, 0.9), Vector2(1.0, 1.5)])
	_set_scale_curve("SmokeWisp", [Vector2(0.0, 0.5), Vector2(0.5, 1.0), Vector2(1.0, 1.35)])
	_set_scale_curve("DustBurst", [Vector2(0.0, 0.45), Vector2(0.4, 1.0), Vector2(1.0, 1.6)])

func _set_scale_curve(node_name: String, points: Array) -> void:
	var particles := get_node_or_null(node_name) as GPUParticles3D
	if particles == null:
		return
	var ppm := particles.process_material as ParticleProcessMaterial
	if ppm == null:
		return
	var curve := Curve.new()
	for p in points:
		curve.add_point(p)
	var tex := CurveTexture.new()
	tex.curve = curve
	ppm.scale_curve = tex

func _process(delta: float) -> void:
	if not _capturing or _busy:
		return
	_elapsed += delta
	if _next_index >= CAPTURE_TIMES.size():
		return
	if _elapsed >= CAPTURE_TIMES[_next_index]:
		_busy = true
		var idx := _next_index
		_next_index += 1
		await _capture_frame(idx)
		_busy = false
		if _next_index >= CAPTURE_TIMES.size():
			_build_contact_sheet()
			get_tree().quit()

func _capture_frame(idx: int) -> void:
	await RenderingServer.frame_post_draw
	var img := get_viewport().get_texture().get_image()
	var path := ProjectSettings.globalize_path("%s/vfx_wind_smoke_dust_%02d.png" % [CAPTURE_DIR, idx])
	img.save_png(path)
	_saved.append(path)
	print("[vfx] saved ", path, " t=", _elapsed)

func _build_contact_sheet() -> void:
	if _saved.is_empty():
		return
	var tile := Vector2i(800, 450)
	var pad := 6
	var cols := 2
	var rows := int(ceil(float(_saved.size()) / float(cols)))
	var sheet := Image.create(cols * (tile.x + pad) + pad, rows * (tile.y + pad) + pad, false, Image.FORMAT_RGBA8)
	sheet.fill(Color(0.01, 0.015, 0.025))
	for i in _saved.size():
		var im := Image.load_from_file(_saved[i])
		if im == null:
			continue
		im.convert(Image.FORMAT_RGBA8)
		im.resize(tile.x, tile.y, Image.INTERPOLATE_LANCZOS)
		var col := i % cols
		var row := i / cols
		sheet.blit_rect(im, Rect2i(0, 0, tile.x, tile.y), Vector2i(pad + col * (tile.x + pad), pad + row * (tile.y + pad)))
	var out := ProjectSettings.globalize_path(CAPTURE_DIR + "/vfx_contact_sheet.png")
	sheet.save_png(out)
	print("[vfx] contact sheet ", out)
