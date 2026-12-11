extends Node
## Grava os mapas (temas de arena) com IA vs IA, camera alta fixa, sem HUD.
## Run:
##   godot --path <game> --resolution 1600x900 --fixed-fps 30 --write-movie themes.avi --quit-after 540 res://tests/arena_themes_runner.tscn -- --seed=7

const MainScene: PackedScene = preload("res://main.tscn")
const SECONDS_PER_THEME := 6


func _ready() -> void:
	DisplayServer.window_set_size(Vector2i(1600, 900))
	for i in range(8):
		await get_tree().process_frame
	var main := MainScene.instantiate()
	add_child(main)
	for i in range(8):
		await get_tree().process_frame
	main._autoplay = true
	var layer := CanvasLayer.new()
	layer.layer = 40
	add_child(layer)
	var label := Label.new()
	label.add_theme_font_size_override("font_size", 26)
	label.add_theme_color_override("font_color", Color("#f5f2e8"))
	label.add_theme_color_override("font_outline_color", Color("#0a1014"))
	label.add_theme_constant_override("outline_size", 8)
	label.position = Vector2(28, 840)
	layer.add_child(label)
	var cam := Camera3D.new()
	cam.position = Vector3(0.0, 29.0, 21.0)
	cam.fov = 54.0
	cam.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	add_child(cam)
	cam.look_at(Vector3(0.0, -1.5, 0.0), Vector3.UP)
	var names: Array = main.ArenaThemesScript.names()
	for t in range(names.size()):
		main.show_menu()
		main.set_arena(t)
		for i in range(4):
			await get_tree().process_frame
		main.start_match()
		main.time_left = 60.0
		main.hud_root.visible = false
		if main.menu_root:
			main.menu_root.visible = false
		label.text = "MAPA %d/%d · %s" % [t + 1, names.size(), String(names[t])]
		cam.current = true
		var frames_left := SECONDS_PER_THEME * 30
		while frames_left > 0:
			frames_left -= 1
			await get_tree().process_frame
			if not cam.current:
				cam.current = true
	get_tree().quit(0)
