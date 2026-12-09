extends Node

## Captures the three themes at the required resolutions and aspects.
## Run windowed:
##   godot --path game res://hud/tests/hud_resolution_runner.tscn

const LabScene: PackedScene = preload("res://hud/lab/hud_lab.tscn")
const SIZES := [
	Vector2i(1280, 720),
	Vector2i(1600, 900),
	Vector2i(1920, 1080),
	Vector2i(2560, 1440),
	Vector2i(1024, 768),
	Vector2i(2560, 1080),
]
const THEMES := ["panel", "zine", "hyper"]


func _ready() -> void:
	DisplayServer.window_set_position(Vector2i(20, 20))
	for i in range(5):
		await get_tree().process_frame
	var lab := LabScene.instantiate()
	add_child(lab)
	for i in range(6):
		await get_tree().process_frame
	lab._set_mode("presentation")
	lab._set_controls_visible(false)
	lab._tab_button.visible = false
	lab._freeze = true
	lab.preview.set_animation_paused(true)
	lab._set_scenario("neutral")
	for size in SIZES:
		DisplayServer.window_set_size(size)
		for i in range(4):
			await get_tree().process_frame
		for theme in THEMES:
			lab._choose_theme(theme)
			lab._set_scenario("neutral")
			for i in range(2):
				await get_tree().process_frame
			await lab._capture_one("res_%s_%dx%d" % [theme, size.x, size.y])
	print("HUD_RESOLUTION_DONE")
	get_tree().quit(0)
