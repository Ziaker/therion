extends SceneTree
## Mira automatica (TAB alterna/trava), camera suave por mouse e indicador do alvo.
## Run: godot --headless --path game --script res://scripts/tests/aim_cam_test.gd

var main = null
var failures: Array[String] = []
var checks := 0


func _init() -> void:
	_run.call_deferred()


func _check(cond: bool, label: String) -> void:
	checks += 1
	if not cond:
		failures.append(label)


func _key(code: int) -> void:
	var e := InputEventKey.new()
	e.keycode = code
	e.pressed = true
	main._unhandled_input(e)


func _run() -> void:
	main = load("res://main.tscn").instantiate()
	root.add_child(main)
	await process_frame
	await physics_frame
	main.settings.persist = false
	main.start_match()
	main._countdown_left = 0.0
	for i in range(8):
		await physics_frame
		await process_frame
	var h = main.human
	var foes: Array = main.inner_team[1]

	# Mira automatica: escolhe um rival vivo, aim_point acompanha o rival (nao o mouse).
	_check(main.auto_target != null and main.auto_target in foes, "alvo_auto_e_rival")
	var t0 = main.auto_target
	_check(not main._target_locked, "auto_nao_travado")
	var tp: Vector3 = t0.global_position
	_check(Vector2(main.aim_point.x - tp.x, main.aim_point.z - tp.z).length() < 0.9, "aim_point_no_alvo")

	# Mouse nao mexe na mira: mudar posicao do mouse nao altera o alvo.
	var before = main.aim_point
	root.warp_mouse(Vector2(10, 10))
	await process_frame
	_check(main.aim_point.distance_to(before) < 0.5 or main.auto_target == t0, "mouse_nao_mira")

	# TAB percorre rivais e trava; ao passar do ultimo volta ao automatico.
	var seen: Array = []
	for i in range(foes.size()):
		_key(KEY_TAB)
		await process_frame
		_check(main._target_locked, "tab_trava_%d" % i)
		if main.auto_target not in seen:
			seen.append(main.auto_target)
	_check(seen.size() == foes.size(), "tab_visita_todos_rivais")
	_key(KEY_TAB)
	await process_frame
	_check(not main._target_locked, "tab_apos_ultimo_volta_ao_auto")

	# Alvo travado persiste mesmo se outro ficar mais perto; morto -> destrava.
	_key(KEY_TAB)
	await process_frame
	var locked = main.auto_target
	for i in range(30):
		await process_frame
	_check(main.auto_target == locked and main._target_locked, "alvo_travado_persiste")
	locked.alive = false
	for i in range(3):
		await process_frame
	_check(main.auto_target != locked and not main._target_locked, "alvo_morto_destrava")
	locked.alive = true

	# Indicador visual do alvo.
	await process_frame
	_check(main._target_marker != null and main._target_marker.visible, "marcador_visivel")
	_check(main._target_marker.global_position.y > 2.0, "marcador_acima_da_cabeca")

	# Camera por mouse: suave (nao salta) e movimento acompanha a camera.
	var basis0: Basis = main.get_camera_movement_basis()
	var cam_pos0: Vector3 = main.camera.global_position
	var ev := InputEventMouseMotion.new()
	ev.relative = Vector2(120, 0)
	main._unhandled_input(ev)
	_check(absf(main._cam_yaw_goal) > 0.1, "mouse_gira_meta_da_camera")
	await process_frame
	_check(absf(main._cam_yaw) < absf(main._cam_yaw_goal), "camera_suavizada_nao_salta")
	for i in range(60):
		await process_frame
	_check(absf(main._cam_yaw - main._cam_yaw_goal) < 0.02, "camera_alcanca_meta")
	_check(main.camera.global_position.distance_to(cam_pos0) > 0.5, "camera_se_moveu")
	var basis1: Basis = main.get_camera_movement_basis()
	_check(basis1.z.distance_to(basis0.z) > 0.1, "movimento_segue_camera")
	var aim_after = main.aim_point
	_check(main.auto_target != null and aim_after.distance_to(main.auto_target.global_position * Vector3(1, 0, 1)) < 0.9, "mira_continua_automatica_com_camera_girada")

	# Botao do meio recentra.
	var mb := InputEventMouseButton.new()
	mb.button_index = MOUSE_BUTTON_MIDDLE
	mb.pressed = true
	main._unhandled_input(mb)
	for i in range(80):
		await process_frame
	_check(absf(main._cam_yaw) < 0.02, "botao_meio_recentra")

	print("AIM_CAM_TEST checks=%d failures=%s" % [checks, str(failures)])
	quit(0 if failures.is_empty() else 1)
