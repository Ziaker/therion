extends Node
const MainScene: PackedScene = preload("res://main.tscn")
var main
var rows: Array = []
var prev_pos := Vector3.ZERO
var prev_fwd := Vector3.FORWARD
var prev_fov := 0.0
var prev_h := Vector3.ZERO
var hist: Array = []
var prev_focus := Vector3.ZERO
var t := 0.0
var keys := {}
func _key(k: int, pressed: bool) -> void:
	var e := InputEventKey.new()
	e.keycode = k
	e.physical_keycode = k
	e.pressed = pressed
	Input.parse_input_event(e)
var slow: Array = []
func _ready() -> void:
	if "--fxoff" in OS.get_cmdline_user_args():
		var fxc = load("res://scripts/fx/ball_fx_config.gd")
		for i in range(1, 16):
			fxc.set_enabled(i, false)
		print("CAMJ fx_all_off")
	await get_tree().process_frame
	main = MainScene.instantiate()
	add_child(main)
	await get_tree().create_timer(0.6).timeout
	if "--warm" in OS.get_cmdline_user_args():
		load("res://scripts/fx/ball_fx_prewarm.gd").warm(main, get_viewport().get_camera_3d())
		await get_tree().create_timer(0.8).timeout
		print("CAMJ warmed")
	main.start_match()
	await get_tree().create_timer(1.0).timeout
	var cam: Camera3D = get_viewport().get_camera_3d()
	prev_pos = cam.global_position
	prev_fwd = -cam.global_basis.z
	prev_fov = cam.fov
	set_process(true)
func _process(delta: float) -> void:
	if main == null or get_viewport().get_camera_3d() == null or prev_fov == 0.0:
		return
	t += delta
	if delta > 0.04:
		slow.append("%.2f:%dms proc=%.0fms phys=%.0fms draws=%d nodes=%d objs=%d ticks=%d" % [t, int(delta * 1000.0), Performance.get_monitor(Performance.TIME_PROCESS) * 1000.0, Performance.get_monitor(Performance.TIME_PHYSICS_PROCESS) * 1000.0, int(Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME)), int(Performance.get_monitor(Performance.OBJECT_NODE_COUNT)), int(Performance.get_monitor(Performance.OBJECT_COUNT)), Engine.get_physics_frames()])
	# anda em circulos com W/D e esquerda/direita alternando
	var phase := int(t / 1.5) % 4
	for k in [KEY_W, KEY_A, KEY_S, KEY_D, KEY_SHIFT]:
		_key(k, false)
	match phase:
		0: _key(KEY_W, true)
		1:
			_key(KEY_D, true)
			_key(KEY_SHIFT, true)
		2: _key(KEY_S, true)
		3:
			_key(KEY_A, true)
			_key(KEY_W, true)
	var cam: Camera3D = get_viewport().get_camera_3d()
	var p := cam.global_position
	var f := -cam.global_basis.z
	var dpos := p.distance_to(prev_pos)
	var dang := prev_fwd.angle_to(f)
	var dfov := absf(cam.fov - prev_fov)
	var h = main.human
	var hv := Vector3.ZERO
	if h != null:
		hv = (h as CharacterBody3D).velocity
	var m: Dictionary = main.camera_engine.get_metrics() if main.camera_engine != null else {}
	var hp: Vector3 = (h as Node3D).global_position
	var fp: Vector3 = m.get("focus_pos", Vector3.ZERO)
	var line := "t=%.2f dpos=%.2f dang=%.3f prof=%s yaw=%.1f roll=%.1f pitch=%.1f shake=%.2f drift=%.2f thr=%d/%.2f/%.2f/%s fov=%.1f tfov=%.1f" % [t, dpos, dang, str(m.get("profile")), float(m.get("yaw_deg", 0)), float(m.get("roll_deg", 0)), float(m.get("pitch_deg", 0)), float(m.get("shake", 0)), float(m.get("drift", 0)), int(m.get("threat_count", 0)), float(m.get("threat_risk", 0)), float(m.get("threat_ttc", 0)), str(m.get("threat_kind")), cam.fov, float(m.get("fov_target", 0))]
	hist.append(line)
	if hist.size() > 5:
		hist.pop_front()
	if dang > 0.08 or dpos > 0.4:
		print("CAMBURST ---")
		for hl in hist:
			print("CAMBURST ", hl)
	if false:
		var cf = main._camera_focus()
		print("CAMFOCUS focus_node=", cf.name if cf else "null", " is_human=", cf == h, " capture_focus=", main.get("_capture_focus"), " human_alive=", h.alive, " focus_gp=", (cf as Node3D).global_position if cf else Vector3.ZERO, " human_gp=", hp, " human_interp=", (h as Node3D).get_global_transform_interpolated().origin, " phys_interp=", ProjectSettings.get_setting("physics/common/physics_interpolation", false))
		print("CAMSPIKE dh=%.2f dfocus=%.2f " % [hp.distance_to(prev_h), fp.distance_to(prev_focus)], " t=%.2f dpos=%.2f dang=%.3f prof=%s focus=%s final_blocked=%s corr=%.2f coll=%s yaw=%.1f speed=%.1f hv=%.1f human_on_floor=%s orbit=%.2f" % [t, dpos, dang, str(m.get("profile")), str(m.get("focus_pos")), str(m.get("final_blocked")), float(m.get("final_correction", 0.0)), str(m.get("collision")), float(m.get("yaw_deg", 0.0)), float(m.get("speed", 0.0)), hv.length(), str((h as CharacterBody3D).is_on_floor()), float(main.get("_cam_yaw"))])
	rows.append([t, dpos, dang, dfov, hv.length(), delta, cam.global_position, int(main.get("match_state"))])
	prev_h = hp
	prev_focus = fp
	prev_pos = p
	prev_fwd = f
	prev_fov = cam.fov
	if t > 14.0:
		set_process(false)
		_report()
func _report() -> void:
	print("CAMSLOW count=", slow.size())
	for x in slow:
		print("CAMSLOW ", x)
	var worst := rows.duplicate()
	worst.sort_custom(func(a, b): return (a[1] + a[2] * 3.0) > (b[1] + b[2] * 3.0))
	print("CAMJ frames=", rows.size(), " ")
	for i in range(12):
		var r = worst[i]
		print("CAMJ t=%.2f dpos=%.3f dang=%.3f dfov=%.2f hspeed=%.1f dt=%.3f state=%d" % [r[0], r[1], r[2], r[3], r[4], r[5], r[7]])
	var avg := 0.0
	for r in rows: avg += r[1]
	print("CAMJ avg_dpos=", avg / rows.size())
	get_tree().quit()
