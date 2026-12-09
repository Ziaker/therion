extends Node

## HUD lifecycle test: pause, theme switching, F5/F6, legacy comparison,
## result/menu visibility and no mechanical mutation by the HUD.
## Run windowed:
##   godot --path game res://hud/tests/hud_lifecycle_test.tscn

const MainScene: PackedScene = preload("res://main.tscn")

var main: Node
var hud: Control
var failures := 0
var checks := 0
var original_theme := "panel"


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	DisplayServer.window_set_size(Vector2i(1600, 900))
	for i in range(6):
		await get_tree().process_frame
	main = MainScene.instantiate()
	add_child(main)
	for i in range(8):
		await get_tree().process_frame
	hud = main.hud_controller
	original_theme = String(hud.theme_id)
	main._autoplay = false
	main.start_match()
	await get_tree().process_frame
	await get_tree().create_timer(0.2).timeout
	_check(hud != null and is_instance_valid(hud), "controller_present")
	_check(hud.mouse_filter == Control.MOUSE_FILTER_IGNORE, "controller_mouse_ignore")
	_check(hud.view_host.mouse_filter == Control.MOUSE_FILTER_IGNORE, "view_host_mouse_ignore")
	_check(main.hud_root.mouse_filter == Control.MOUSE_FILTER_IGNORE, "hud_root_mouse_ignore")
	_check(main.legacy_hud_root != null and not main.legacy_hud_root.visible, "legacy_hidden_in_match")
	_check(main.hud_root.visible, "hud_visible_in_match")

	main._set_paused(true)
	await get_tree().process_frame
	_check(bool(hud.paused), "pause_flag")
	_check(String(hud.snapshot.get("state", "")) == "PAUSED", "pause_snapshot", str(hud.snapshot.get("state", "")))
	_check(String(hud.context.get("kind", "")) == "pause", "pause_context", str(hud.context))
	var time_before := float(main.time_left)
	var hp_before := float(main.inner_team[0][0].hp)
	var charges_before := int(main.inner_team[0][0].special_points)
	var ball_before := bool(main.inner_team[0][0].has_ball)
	var theme_before := String(hud.theme_id)
	for id in hud.theme_ids():
		hud.apply_theme(id, false)
	_check(is_equal_approx(float(main.time_left), time_before), "theme_switch_time_unchanged", str(main.time_left))
	_check(is_equal_approx(float(main.inner_team[0][0].hp), hp_before), "theme_switch_hp_unchanged")
	_check(int(main.inner_team[0][0].special_points) == charges_before, "theme_switch_charges_unchanged")
	_check(bool(main.inner_team[0][0].has_ball) == ball_before, "theme_switch_ball_unchanged")
	_check(hud.view_host.visible, "theme_switch_view_visible")

	main._set_paused(false)
	await get_tree().process_frame
	_check(not bool(hud.paused), "resume_flag")
	hud.apply_theme(theme_before, false)

	main.open_options()
	await get_tree().process_frame
	await get_tree().process_frame
	var options = main.options_menu
	_check(options != null, "options_menu_present")
	if options != null and options._hud_option != null:
		_check(String(options._hud_theme) == String(hud.theme_id), "options_menu_theme_synced_after_f5", "%s vs %s" % [options._hud_theme, hud.theme_id])
		options._hud_option.select(2)
		options._hud_option.item_selected.emit(2)
		await get_tree().process_frame
		_check(String(hud.theme_id) == "hyper", "options_menu_hud_theme", String(hud.theme_id))
		options.close(false)
		await get_tree().process_frame
	hud.apply_theme(theme_before, false)

	hud.apply_theme("legacy", false)
	_check(main.legacy_hud_root.visible, "legacy_visible")
	_check(not hud.view_host.visible, "native_hidden_in_legacy")
	hud.apply_theme(theme_before, false)
	_check(not main.legacy_hud_root.visible, "legacy_hidden_again")
	_check(hud.view_host.visible, "native_visible_again")

	var before_f5 := String(hud.theme_id)
	_send_key(KEY_F5)
	await get_tree().process_frame
	_check(String(hud.theme_id) != before_f5, "f5_cycles_theme", "%s -> %s" % [before_f5, hud.theme_id])

	_send_key(KEY_F6)
	await get_tree().process_frame
	await get_tree().process_frame
	_check(main.hud_lab != null and is_instance_valid(main.hud_lab), "f6_opens_lab")
	_send_key(KEY_F6)
	await get_tree().process_frame
	await get_tree().process_frame
	_check(main.hud_lab == null, "f6_closes_lab")
	_check(not main.legacy_hud_root.visible, "lab_close_restores_native")

	main._end_match(0, "TESTE")
	await get_tree().create_timer(0.1).timeout
	_check(not main.hud_root.visible, "result_hides_hud")
	main.start_match()
	await get_tree().create_timer(0.1).timeout
	_check(main.hud_root.visible, "restart_shows_hud")
	_check(int(hud.snapshot.get("match_id", -1)) == int(main._match_id), "restart_match_id")
	main.show_menu()
	await get_tree().create_timer(0.1).timeout
	_check(not main.hud_root.visible, "menu_hides_hud")

	# B1 regression: menu -> F6 -> Gameplay Integration -> F6 must stay HUD-free.
	_send_key(KEY_F6)
	await get_tree().process_frame
	await get_tree().process_frame
	var menu_lab = main.hud_lab
	_check(menu_lab != null and is_instance_valid(menu_lab), "lab_opens_from_menu")
	if menu_lab != null and is_instance_valid(menu_lab):
		menu_lab._set_mode("gameplay")
		await get_tree().process_frame
		_check(not main.hud_root.visible, "lab_gameplay_menu_hud_root_hidden")
		_check(not hud.view_host.visible, "lab_gameplay_menu_view_hidden",
			"visible=%s mode=%s state=%s snapshot=%s" % [hud.view_host.visible,
			menu_lab._mode, hud.snapshot.get("state", "?"), hud.snapshot.get("state_key", "?")])
	_send_key(KEY_F6)
	await get_tree().process_frame
	await get_tree().process_frame
	_check(main.hud_lab == null, "lab_closes_from_menu")
	_check(not main.hud_root.visible, "lab_close_menu_hud_root_hidden")
	_check(not hud.view_host.visible, "lab_close_menu_view_hidden")

	# F6 must not be shadowed by the camera lab.
	_send_key(KEY_F3)
	await get_tree().process_frame
	_send_key(KEY_F6)
	await get_tree().process_frame
	await get_tree().process_frame
	_check(main.hud_lab != null and is_instance_valid(main.hud_lab), "f6_not_shadowed_by_camera_lab")
	_send_key(KEY_F6)
	await get_tree().process_frame
	await get_tree().process_frame
	_check(main.hud_lab == null, "f6_lab_closes_with_camera_lab")
	_send_key(KEY_F3)
	await get_tree().process_frame

	hud.apply_theme(original_theme, true)
	print("HUD_LIFECYCLE checks=%d failures=%d" % [checks, failures])
	get_tree().quit(0 if failures == 0 else 1)


func _check(condition: bool, name: String, detail: String = "") -> void:
	checks += 1
	if condition:
		print("HUD_LIFECYCLE PASS ", name)
	else:
		failures += 1
		print("HUD_LIFECYCLE FAIL ", name, " | ", detail)


func _send_key(code: int) -> void:
	var ev := InputEventKey.new()
	ev.keycode = code
	ev.physical_keycode = code
	ev.pressed = true
	Input.parse_input_event(ev)
	var up := InputEventKey.new()
	up.keycode = code
	up.physical_keycode = code
	up.pressed = false
	Input.parse_input_event(up)
