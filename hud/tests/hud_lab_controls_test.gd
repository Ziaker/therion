extends Node

## Exercises the HUD Lab controls and modes (signals and methods) so the
## delivered lab is not just a static mockup.
## Run windowed:
##   godot --path game res://hud/tests/hud_lab_controls_test.tscn

const MainScene: PackedScene = preload("res://main.tscn")

var main: Node
var lab: Node
var failures := 0
var checks := 0


func _ready() -> void:
	DisplayServer.window_set_size(Vector2i(1600, 900))
	for i in range(6):
		await get_tree().process_frame
	main = MainScene.instantiate()
	add_child(main)
	for i in range(8):
		await get_tree().process_frame
	main._toggle_hud_lab()
	for i in range(8):
		await get_tree().process_frame
	lab = main.hud_lab
	_check(lab != null, "lab_instantiated")
	await _test_modes()
	await _test_themes()
	await _test_scenarios()
	await _test_values()
	await _test_guards()
	await _test_capture()
	await _test_close()
	print("HUD_LAB_CONTROLS checks=%d failures=%d" % [checks, failures])
	get_tree().quit(0 if failures == 0 else 1)


func _check(condition: bool, name: String, detail: String = "") -> void:
	checks += 1
	if condition:
		print("HUD_LAB_CONTROLS PASS ", name)
	else:
		failures += 1
		print("HUD_LAB_CONTROLS FAIL ", name, " | ", detail)


func _test_modes() -> void:
	lab._set_mode("presentation")
	_check(lab._mode == "presentation", "mode_presentation")
	lab._set_mode("gameplay")
	_check(lab._mode == "gameplay", "mode_gameplay")
	lab._set_mode("presentation")
	_check(lab._mode == "presentation", "mode_back")


func _test_themes() -> void:
	for id in ["panel", "zine", "hyper", "panel"]:
		lab._choose_theme(id)
		await get_tree().process_frame
		_check(String(lab.preview.theme_id) == id, "theme_" + id, String(lab.preview.theme_id))
		_check(lab.preview.view_host.get_child_count() == 1, "theme_single_view_" + id)


func _test_scenarios() -> void:
	for id in ["neutral", "catch", "catch4", "throw", "parry", "low", "ko", "urgent", "special_held", "special_noheld", "lethal_throw", "pass", "long", "ia"]:
		lab._set_scenario(id)
		await get_tree().process_frame
		_check(lab._scenario == id, "scenario_" + id, String(lab._scenario))


func _test_values() -> void:
	lab._set_scenario("neutral")
	var slider: HSlider = lab._hp_sliders[0]
	slider.value = 37.0
	await get_tree().process_frame
	_check(is_equal_approx(float(lab._hp[0][0]), 37.0), "hp_slider_signal", str(lab._hp[0][0]))
	lab._held_check.button_pressed = false
	lab._held_check.toggled.emit(false)
	await get_tree().process_frame
	_check(not bool(lab._held), "possession_checkbox")
	lab._charges_spin.value = 4
	await get_tree().process_frame
	_check(int(lab._charges) == 4, "charges_spin", str(lab._charges))
	lab._time_slider.value = 12
	await get_tree().process_frame
	_check(int(lab._time) == 12, "time_slider", str(lab._time))
	lab._active_option.select(3)
	lab._active_option.item_selected.emit(3)
	await get_tree().process_frame
	_check(bool(lab._ia_mode), "active_option_ia")
	lab._active_option.select(0)
	lab._active_option.item_selected.emit(0)
	await get_tree().process_frame
	_check(not bool(lab._ia_mode), "active_option_1p")
	lab._set_controls_visible(false)
	_check(not lab.panel.visible, "controls_hidden")
	lab._set_controls_visible(true)
	_check(lab.panel.visible, "controls_shown")
	lab._replay_announce()
	await get_tree().process_frame
	_check(not String(lab.preview.announce.get("text", "")).is_empty(), "replay_announce")


func _test_guards() -> void:
	lab._set_mode("presentation")
	lab._set_scenario("neutral")
	await get_tree().process_frame
	_check(bool(lab._animate_hp), "animate_hp_default_on", str(lab._animate_hp))
	_check(lab._animate_check.button_pressed, "animate_hp_checkbox_synced")

	lab._set_scenario("pass")
	await get_tree().process_frame
	var pass_snap: Dictionary = lab._build_snapshot()
	var controlled_has_ball := false
	var receiver_has_ball := false
	for entry in pass_snap.get("players", []):
		if String(entry.get("id", "")) == "inner_0_0":
			controlled_has_ball = bool(entry.get("has_ball", false))
		elif String(entry.get("id", "")) == "inner_0_1":
			receiver_has_ball = bool(entry.get("has_ball", false))
	_check(not controlled_has_ball, "pass_controlled_without_ball")
	_check(receiver_has_ball, "pass_receiver_has_ball")

	lab._set_scenario("lethal_throw")
	await get_tree().process_frame
	_check(is_equal_approx(float(lab._hp[1][1]), 0.0), "lethal_throw_rival_02_ko", str(lab._hp[1][1]))
	_check(not bool(lab._held), "lethal_throw_no_possession")

	lab._set_mode("gameplay")
	await get_tree().process_frame
	var real_status: String = lab.status_label.text
	var real_snapshot: Dictionary = lab.production.snapshot.duplicate(true)
	_check(lab._scenario_buttons["catch"].disabled, "gameplay_scenario_disabled")
	_check(not lab._presentation_box.visible, "gameplay_presentation_box_hidden")
	_check(not lab._hp_sliders[0].editable, "gameplay_hp_disabled")
	_check(lab._animate_check.disabled, "gameplay_animation_disabled")
	lab._set_scenario("catch")
	lab._hp_sliders[0].value = 5.0
	await get_tree().process_frame
	_check(lab.status_label.text == real_status, "gameplay_status_stays_real", lab.status_label.text)
	_check(lab.production.snapshot.get("state_key", "") == real_snapshot.get("state_key", ""),
		"gameplay_snapshot_unchanged")
	lab._set_mode("presentation")
	await get_tree().process_frame


func _test_capture() -> void:
	lab._set_mode("presentation")
	lab._set_scenario("catch")
	lab._capture_busy = false
	await lab._capture_mode("png")
	await get_tree().process_frame
	var path := "res://captures/hud_lab/hud_panel_catch.png"
	_check(FileAccess.file_exists(path), "capture_png", path)
	lab._capture_busy = false
	await lab._capture_mode("seq")
	await get_tree().process_frame
	_check(FileAccess.file_exists("res://captures/hud_lab/hud_panel_catch_seq_00.png"), "capture_sequence")
	lab._capture_busy = false
	await lab._capture_mode("iso")
	await get_tree().process_frame
	_check(FileAccess.file_exists("res://captures/hud_lab/hud_panel_catch_iso.png"), "capture_isolated")
	lab._capture_busy = false
	await lab._capture_mode("arena")
	await get_tree().process_frame
	_check(FileAccess.file_exists("res://captures/hud_lab/hud_panel_catch_presentation.png"), "capture_arena")
	lab._set_mode("gameplay")
	main._autoplay = true
	main.start_match()
	await get_tree().create_timer(0.8).timeout
	lab._capture_busy = false
	await lab._capture_mode("iso")
	await get_tree().process_frame
	_check(FileAccess.file_exists("res://captures/hud_lab/hud_gameplay_panel_iso.png"), "capture_gameplay_isolated")
	lab._capture_busy = false
	await lab._capture_mode("arena")
	await get_tree().process_frame
	_check(FileAccess.file_exists("res://captures/hud_lab/hud_gameplay_panel_arena.png"), "capture_gameplay_arena")
	lab._tab_button.visible = false


func _test_close() -> void:
	lab._set_mode("gameplay")
	lab._set_original(true)
	_check(main.legacy_hud_root.visible, "lab_original_on")
	lab._set_original(false)
	_check(not main.legacy_hud_root.visible, "lab_original_off")
	lab._close()
	await get_tree().process_frame
	_check(main.hud_lab == null, "lab_closed")
