extends Node

## Movie Maker runner for the HUD review.
## Presentation (synthetic snapshots, clearly labelled):
##   godot --path game --write-movie hud_presentation.avi --fixed-fps 30 res://hud/tests/hud_movie_runner.tscn -- --mode=presentation
## Gameplay (real match, AI vs AI):
##   godot --path game --write-movie hud_gameplay.avi --fixed-fps 30 res://hud/tests/hud_movie_runner.tscn -- --mode=gameplay

const LabScene: PackedScene = preload("res://hud/lab/hud_lab.tscn")
const MainScene: PackedScene = preload("res://main.tscn")

var mode := "presentation"


func _ready() -> void:
	for arg in OS.get_cmdline_user_args():
		if arg.contains("gameplay"):
			mode = "gameplay"
	DisplayServer.window_set_size(Vector2i(1600, 900))
	for i in range(6):
		await get_tree().process_frame
	if mode == "gameplay":
		await _run_gameplay()
	else:
		await _run_presentation()
	get_tree().quit(0)


func _add_overlay() -> void:
	var layer := CanvasLayer.new()
	layer.layer = 40
	add_child(layer)
	var label := Label.new()
	label.text = "GAMEPLAY INTEGRATION · PARTIDA REAL (IA vs IA)" if mode == "gameplay" else "PRESENTATION TEST · DADOS SINTÉTICOS"
	label.add_theme_font_size_override("font_size", 16)
	label.add_theme_color_override("font_color", Color("#f5f2e8"))
	label.add_theme_color_override("font_outline_color", Color("#0a1014"))
	label.add_theme_constant_override("outline_size", 6)
	label.position = Vector2(20, 876)
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	layer.add_child(label)


func _run_presentation() -> void:
	_add_overlay()
	var lab := LabScene.instantiate()
	add_child(lab)
	for i in range(6):
		await get_tree().process_frame
	lab._set_mode("presentation")
	lab._set_controls_visible(false)
	lab._tab_button.visible = false
	lab._freeze = false
	lab.preview.set_animation_paused(false)
	var themes := ["panel", "zine", "hyper"]
	var states := ["neutral", "catch", "throw", "parry", "low", "ko", "urgent", "special_held", "special_noheld"]
	for theme in themes:
		lab._choose_theme(theme)
		for state in states:
			lab._set_scenario(state)
			await get_tree().create_timer(1.6).timeout
		# Demonstrate the approved 300 ms HP transition on the rival column.
		lab._animate_hp = true
		lab._hp[1][0] = 22.0
		lab._apply_preview(false)
		await get_tree().create_timer(0.8).timeout
		lab._set_scenario("neutral")
		await get_tree().create_timer(0.6).timeout


func _run_gameplay() -> void:
	_add_overlay()
	var game := MainScene.instantiate()
	add_child(game)
	for i in range(8):
		await get_tree().process_frame
	game._autoplay = true
	game.start_match()
	await get_tree().create_timer(2.0).timeout
	var themes := ["panel", "zine", "hyper"]
	for theme in themes:
		game.hud_controller.apply_theme(theme, false)
		await get_tree().create_timer(3.0).timeout
	game.hud_controller.apply_theme("panel", false)
	await get_tree().create_timer(4.0).timeout
