extends Node3D

## COURTSIDE POWER CLASH — presentation laboratory.
##
## Production renderer, production math, deterministic time. Used for the
## isolated frame-by-frame comparison and for the creator's visual review.
## It never touches a real match.
##
## Capture examples:
##   godot --path . res://tests/clash_lab/power_clash_lab.tscn -- \
##     --case=duel --times=0,0.05,0.10,0.13,0.30,0.60,0.90,1.15,1.30,1.49,1.50,1.60,1.80 \
##     --out=res://captures/clash_lab/duel --w=960 --h=540
##   ... --case=triple --times=0,0.05,0.10,0.16,0.22
##   ... --case=interrupt --times=1.30,1.48,1.53,1.60,1.70

const RendererScript = preload("res://scripts/fx/power_clash_renderer.gd")
const StageScript = preload("res://tests/clash_lab/power_clash_lab_stage.gd")
const HudLabScene: PackedScene = preload("res://hud/lab/hud_lab.tscn")

const SUSTAIN := 1.5
const INTERRUPT_AT := 0.78
const NORMAL := 0.22

var case_id := "duel"
var elapsed := 0.0
var playing := true
var looping := true
var speed := 1.0
var comic := true
var dynamic_camera := true
var capture_mode := false
var once := false
var hide_ui := false
var hud_on := false
var hud_theme := "panel"
var arena_on := false
var capture_times: Array[float] = []
var capture_dir := ""
var window_size := Vector2i(1600, 900)

var camera: Camera3D
var stage: Control
var renderer: Control
var ui: CanvasLayer
var hud_lab: CanvasLayer
var arena := false
var scrub: HSlider
var time_label: Label
var state_label: Label
var pause_button: Button

var _last_case := ""


func _ready() -> void:
	_parse_args()
	_build_camera()
	_build_layers()
	_build_ui()
	if hide_ui:
		ui.visible = false
	if arena_on:
		arena = true
		stage.arena = true
	if hud_on:
		hud_lab.visible = true
		if hud_lab.has_method("_choose_theme"):
			hud_lab.call("_choose_theme", hud_theme)
	_apply_case(case_id, 0.0)
	if capture_mode:
		ui.visible = false
		await _run_capture()
	else:
		_apply_case(case_id, 0.0)
		set_process(true)


func _parse_args() -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--case="):
			case_id = a.trim_prefix("--case=")
		elif a.begins_with("--t="):
			elapsed = float(a.trim_prefix("--t="))
			playing = false
		elif a.begins_with("--times="):
			for s in a.trim_prefix("--times=").split(",", false):
				capture_times.append(float(s))
			playing = false
		elif a.begins_with("--out="):
			capture_dir = a.trim_prefix("--out=")
			capture_mode = true
		elif a.begins_with("--w="):
			window_size.x = int(a.trim_prefix("--w="))
		elif a.begins_with("--h="):
			window_size.y = int(a.trim_prefix("--h="))
		elif a == "--capture":
			capture_mode = true
		elif a == "--no-comic":
			comic = false
		elif a == "--fixed-camera":
			dynamic_camera = false
		elif a == "--once":
			once = true
		elif a == "--hide-ui":
			hide_ui = true
		elif a == "--hud":
			hud_on = true
		elif a == "--arena":
			arena_on = true
		elif a.begins_with("--theme="):
			hud_theme = a.trim_prefix("--theme=")
	if case_id not in ["duel", "triple", "interrupt"]:
		case_id = "duel"


func _build_camera() -> void:
	camera = Camera3D.new()
	camera.name = "LabCamera"
	camera.projection = Camera3D.PROJECTION_PERSPECTIVE
	camera.keep_aspect = Camera3D.KEEP_HEIGHT
	camera.near = 0.05
	camera.far = 160.0
	camera.fov = 64.0
	add_child(camera)
	camera.current = true
	_update_camera(0.0)


func _build_layers() -> void:
	var layer := CanvasLayer.new()
	layer.name = "LabCanvas"
	layer.layer = 1
	add_child(layer)
	stage = StageScript.new()
	stage.name = "Stage"
	layer.add_child(stage)
	stage.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	stage.camera = camera
	renderer = RendererScript.new()
	renderer.name = "PowerClashRenderer"
	layer.add_child(renderer)
	renderer.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	renderer.configure(1, 1, Vector3(0.0, 1.75, 0.0),
		Vector3(1.0, 0.0, -0.24).normalized(),
		Color("#66ecdd"), Color("#ff8551"), comic, camera)
	# Real production HUD lab preview (synthetic snapshot, exact theme scenes).
	hud_lab = HudLabScene.instantiate()
	add_child(hud_lab)
	hud_lab.layer = 3
	hud_lab.visible = false
	hud_lab.panel.visible = false
	hud_lab.background.visible = false


func _build_ui() -> void:
	var layer := CanvasLayer.new()
	layer.name = "LabUI"
	layer.layer = 4
	add_child(layer)
	ui = layer
	var panel := PanelContainer.new()
	panel.position = Vector2(18, 18)
	panel.custom_minimum_size = Vector2(360, 0)
	layer.add_child(panel)
	var margin := MarginContainer.new()
	margin.add_theme_constant_override("margin_left", 12)
	margin.add_theme_constant_override("margin_right", 12)
	margin.add_theme_constant_override("margin_top", 10)
	margin.add_theme_constant_override("margin_bottom", 10)
	panel.add_child(margin)
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 7)
	margin.add_child(box)

	var title := Label.new()
	title.text = "COURTSIDE CLASH / LAB"
	title.add_theme_font_size_override("font_size", 16)
	box.add_child(title)

	var cases := HBoxContainer.new()
	cases.add_theme_constant_override("separation", 5)
	box.add_child(cases)
	_add_case_button(cases, "POWER CLASH", "duel")
	_add_case_button(cases, "TRIPLE", "triple")
	_add_case_button(cases, "BREAK", "interrupt")

	var huds := HBoxContainer.new()
	huds.add_theme_constant_override("separation", 4)
	box.add_child(huds)
	for spec in [["PANEL", "panel"], ["PRINT", "zine"], ["HYPER", "hyper"]]:
		var hb := Button.new()
		hb.text = String(spec[0])
		var theme_id := String(spec[1])
		hb.pressed.connect(func() -> void: _set_hud_theme(theme_id))
		huds.add_child(hb)
	var hud_box := CheckBox.new()
	hud_box.text = "HUD"
	hud_box.button_pressed = false
	hud_box.toggled.connect(func(v: bool) -> void: hud_lab.visible = v)
	huds.add_child(hud_box)

	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 6)
	box.add_child(row)
	var replay := Button.new()
	replay.text = "REPLAY"
	replay.pressed.connect(_replay)
	row.add_child(replay)
	pause_button = Button.new()
	pause_button.text = "PAUSE"
	pause_button.pressed.connect(_toggle_pause)
	row.add_child(pause_button)
	var loop := CheckBox.new()
	loop.text = "LOOP"
	loop.button_pressed = true
	loop.toggled.connect(func(v: bool) -> void: looping = v)
	row.add_child(loop)

	scrub = HSlider.new()
	scrub.min_value = 0.0
	scrub.max_value = 1.86
	scrub.step = 0.001
	scrub.value = 0.0
	scrub.value_changed.connect(_on_scrub)
	box.add_child(scrub)

	var row2 := HBoxContainer.new()
	row2.add_theme_constant_override("separation", 8)
	box.add_child(row2)
	var speed_box := OptionButton.new()
	speed_box.add_item("1x", 0)
	speed_box.add_item("1/2x", 1)
	speed_box.add_item("1/4x", 2)
	speed_box.item_selected.connect(func(i: int) -> void:
		speed = [1.0, 0.5, 0.25][i])
	row2.add_child(speed_box)
	var comic_box := CheckBox.new()
	comic_box.text = "COMIC FX"
	comic_box.button_pressed = true
	comic_box.toggled.connect(func(v: bool) -> void:
		comic = v
		renderer.comic_fx = v
		renderer.queue_redraw())
	row2.add_child(comic_box)
	var cam_box := CheckBox.new()
	cam_box.text = "CAMERA"
	cam_box.button_pressed = true
	cam_box.toggled.connect(func(v: bool) -> void: dynamic_camera = v)
	row2.add_child(cam_box)
	var arena_box := CheckBox.new()
	arena_box.text = "ARENA"
	arena_box.button_pressed = false
	arena_box.toggled.connect(func(v: bool) -> void:
		arena = v
		stage.arena = v
		stage.queue_redraw())
	row2.add_child(arena_box)

	time_label = Label.new()
	box.add_child(time_label)
	state_label = Label.new()
	box.add_child(state_label)
	var hint := Label.new()
	hint.text = "Lab only. Production renderer; no gameplay state is changed."
	hint.add_theme_font_size_override("font_size", 11)
	hint.modulate = Color(1, 1, 1, 0.62)
	box.add_child(hint)


func _add_case_button(parent: Control, text: String, id: String) -> void:
	var b := Button.new()
	b.text = text
	b.toggle_mode = true
	b.button_pressed = id == case_id
	b.pressed.connect(func() -> void: _apply_case(id, 0.0))
	parent.add_child(b)


func _set_hud_theme(id: String) -> void:
	hud_lab.visible = true
	if hud_lab.has_method("_choose_theme"):
		hud_lab.call("_choose_theme", id)


func _on_scrub(v: float) -> void:
	playing = false
	elapsed = v
	_apply_case(case_id, elapsed)


func _replay() -> void:
	elapsed = 0.0
	playing = true
	_apply_case(case_id, 0.0)


func _toggle_pause() -> void:
	playing = not playing
	pause_button.text = "PAUSE" if playing else "PLAY"


func _apply_case(id: String, t: float) -> void:
	case_id = id
	elapsed = maxf(0.0, t)
	_last_case = id
	stage.case_id = id
	_update_visual()


func _process(delta: float) -> void:
	if not playing:
		return
	elapsed += delta * speed
	var limit := _duration()
	if elapsed >= limit:
		if looping and not once:
			elapsed = fposmod(elapsed, limit)
		else:
			elapsed = limit
			playing = false
			pause_button.text = "PLAY"
			if once:
				get_tree().quit()
				return
	_update_visual()


func _duration() -> float:
	match case_id:
		"triple":
			return NORMAL
		"interrupt":
			return INTERRUPT_AT + NORMAL
		_:
			return SUSTAIN + 0.36


func _phase() -> Dictionary:
	match case_id:
		"triple":
			if elapsed < NORMAL:
				return {"phase": 3, "time": elapsed, "reason": "triple_impact"}
			return {"phase": 0, "time": 0.0, "reason": "done"}
		"interrupt":
			if elapsed < INTERRUPT_AT:
				return {"phase": 1, "time": elapsed, "reason": ""}
			if elapsed < INTERRUPT_AT + NORMAL:
				return {"phase": 3, "time": elapsed - INTERRUPT_AT, "reason": "clash_break"}
			return {"phase": 0, "time": 0.0, "reason": "done"}
		_:
			if elapsed < SUSTAIN:
				return {"phase": 1, "time": elapsed, "reason": ""}
			if elapsed < SUSTAIN + 0.36:
				return {"phase": 2, "time": elapsed - SUSTAIN, "reason": "natural"}
			return {"phase": 0, "time": 0.0, "reason": "done"}


func _update_visual() -> void:
	var p := _phase()
	renderer.configure(1, 1, Vector3(0.0, 1.75, 0.0),
		Vector3(1.0, 0.0, -0.24).normalized(),
		Color("#66ecdd"), Color("#ff8551"), comic, camera)
	renderer.set_phase(int(p["phase"]), float(p["time"]), String(p["reason"]))
	stage.set_state(case_id, elapsed)
	_update_camera(float(p["time"]))
	if time_label:
		time_label.text = "t = %.3f s   ·   %s" % [elapsed, _case_label()]
	if state_label:
		state_label.text = "phase=%s   end=%s" % [_phase_name(int(p["phase"])), String(p["reason"])]
	if scrub and not scrub.has_focus():
		scrub.set_value_no_signal(minf(elapsed, scrub.max_value))


func _case_label() -> String:
	match case_id:
		"triple": return "TRIPLE IMPACT"
		"interrupt": return "CLASH BREAK"
		_: return "POWER CLASH"


func _phase_name(p: int) -> String:
	match p:
		1: return "SUSTAIN"
		2: return "RELEASE"
		3: return "NORMAL"
		_: return "NONE"


func _camera_envelope() -> float:
	if not dynamic_camera or case_id == "triple":
		return 0.0
	var stop := INTERRUPT_AT if case_id == "interrupt" else SUSTAIN
	if elapsed < stop:
		return _smooth(clampf(elapsed / 0.13, 0.0, 1.0))
	return 1.0 - _smooth(clampf((elapsed - stop) / 0.35, 0.0, 1.0))


func _update_camera(_t: float) -> void:
	if camera == null:
		return
	var w := _camera_envelope()
	if not dynamic_camera:
		camera.position = Vector3(27.0, 23.0, 9.0)
		camera.fov = 56.0
		camera.look_at(Vector3.ZERO, Vector3.UP)
		return
	camera.position = Vector3(15.0 - 0.65 * w, 8.8 - 0.4 * w, 6.1 + 0.5 * w)
	camera.fov = 64.0 + 3.0 * w
	camera.look_at(Vector3(2.2, 1.05, 0.25), Vector3.UP)


func _smooth(x: float) -> float:
	var c := clampf(x, 0.0, 1.0)
	return c * c * (3.0 - 2.0 * c)


# ---------------------------------------------------------------------------
# Deterministic captures
# ---------------------------------------------------------------------------
func _run_capture() -> void:
	get_window().content_scale_mode = Window.CONTENT_SCALE_MODE_DISABLED
	get_window().size = window_size
	await get_tree().process_frame
	await get_tree().process_frame
	if capture_dir.is_empty():
		capture_dir = "res://captures/clash_lab/%s" % case_id
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(capture_dir))
	var times := capture_times
	if times.is_empty():
		times = [elapsed]
	for t in times:
		elapsed = maxf(0.0, t)
		playing = false
		_update_visual()
		await get_tree().process_frame
		await RenderingServer.frame_post_draw
		var img := get_viewport().get_texture().get_image()
		var safe := "%.3f" % elapsed
		var path := "%s/%s_%s.png" % [capture_dir, case_id, safe.replace(".", "_")]
		var err := img.save_png(path)
		print("LAB_CAPTURE case=%s t=%.3f path=%s err=%d size=%dx%d" % [
			case_id, elapsed, path, err, img.get_width(), img.get_height()])
		if elapsed in [0.0, 0.6, 1.15, 1.49]:
			var m: Dictionary = renderer.metrics()
			print("LAB_METRICS t=%.3f size=%s focal=%.3f depth=%.3f scale=%.3f center=%s" % [
				elapsed, str(m.get("size", Vector2.ZERO)), float(m.get("focal", 0.0)),
				float(m.get("depth", 0.0)), float(m.get("scale", 0.0)), str(m.get("center", Vector2.ZERO))])
	print("LAB_CAPTURE_DONE case=%s frames=%d dir=%s" % [case_id, times.size(), capture_dir])
	get_tree().quit()
