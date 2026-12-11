extends Node

## Records a real AI-vs-AI match without HUD, for AI/collision evidence.
## Run:
##   godot --path <game> --resolution 1600x900 --fixed-fps 30 --write-movie ai_candidate.avi --quit-after 900 res://tests/ai_movie_runner.tscn -- --seed=7

const MainScene: PackedScene = preload("res://main.tscn")


func _ready() -> void:
	DisplayServer.window_set_size(Vector2i(1600, 900))
	for i in range(8):
		await get_tree().process_frame
	var main := MainScene.instantiate()
	add_child(main)
	for i in range(8):
		await get_tree().process_frame
	main._autoplay = true
	main.start_match()
	main.time_left = 60.0
	main.hud_root.visible = false
	if main.menu_root:
		main.menu_root.visible = false
	var layer := CanvasLayer.new()
	layer.layer = 40
	add_child(layer)
	var label := Label.new()
	var seed_id := 7
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--seed="):
			seed_id = int(arg.substr(7))
	label.text = "AI CANDIDATE \u00b7 SEED %d \u00b7 3v3 IA vs IA" % seed_id
	label.add_theme_font_size_override("font_size", 18)
	label.add_theme_color_override("font_color", Color("#f5f2e8"))
	label.add_theme_color_override("font_outline_color", Color("#0a1014"))
	label.add_theme_constant_override("outline_size", 6)
	label.position = Vector2(24, 852)
	layer.add_child(label)
	var cam := Camera3D.new()
	cam.position = Vector3(0.0, 29.0, 21.0)
	cam.fov = 54.0
	cam.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	add_child(cam)
	cam.look_at(Vector3(0.0, -1.5, 0.0), Vector3.UP)
	cam.current = true
	var frames_left := 28 * 30
	while frames_left > 0:
		frames_left -= 1
		await get_tree().process_frame
		if not cam.current:
			cam.current = true

	get_tree().quit(0)

