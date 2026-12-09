extends Node

## Captures the HUD Lab controls in both modes for the audit.
## Run windowed:
##   godot --path game res://hud/tests/hud_lab_capture.gd

const MainScene: PackedScene = preload("res://main.tscn")


func _ready() -> void:
	DisplayServer.window_set_size(Vector2i(1600, 900))
	DisplayServer.window_set_position(Vector2i(40, 40))
	for i in range(6):
		await get_tree().process_frame
	var main := MainScene.instantiate()
	add_child(main)
	for i in range(8):
		await get_tree().process_frame
	main._toggle_hud_lab()
	for i in range(8):
		await get_tree().process_frame
	await get_tree().create_timer(0.5).timeout
	await _capture("lab_presentation")
	var lab = main.hud_lab
	lab._set_mode("gameplay")
	main._autoplay = true
	main.start_match()
	await get_tree().create_timer(1.2).timeout
	await _capture("lab_gameplay")
	get_tree().quit(0)


func _capture(tag: String) -> void:
	await RenderingServer.frame_post_draw
	var dir := ProjectSettings.globalize_path("res://captures/hud_lab")
	DirAccess.make_dir_recursive_absolute(dir)
	var path := "res://captures/hud_lab/%s.png" % tag
	var img := get_viewport().get_texture().get_image()
	print("HUD_LAB_UI_CAPTURE path=%s size=%dx%d err=%d" % [path, img.get_width(), img.get_height(), img.save_png(path)])
