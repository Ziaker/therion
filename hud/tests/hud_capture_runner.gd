extends Node

## Native HUD capture runner at 1600x900. Uses the exact HUD Lab presentation
## pipeline (synthetic snapshots, production theme scenes).
## Run windowed:
##   godot --path game res://hud/tests/hud_capture_runner.tscn

const LabScene: PackedScene = preload("res://hud/lab/hud_lab.tscn")

const THEMES := ["panel", "zine", "hyper"]
const STATES := [
	"neutral", "catch", "catch4", "throw", "parry", "low", "ko",
	"urgent", "special_held", "special_noheld", "lethal_throw", "pass", "long", "ia",
]


func _ready() -> void:
	DisplayServer.window_set_size(Vector2i(1600, 900))
	DisplayServer.window_set_position(Vector2i(40, 40))
	for i in range(5):
		await get_tree().process_frame
	var lab := LabScene.instantiate()
	add_child(lab)
	for i in range(5):
		await get_tree().process_frame
	lab._set_mode("presentation")
	lab._set_controls_visible(false)
	lab._tab_button.visible = false
	lab._freeze = true
	lab.preview.set_animation_paused(true)
	var count := 0
	for theme in THEMES:
		lab._choose_theme(theme)
		for state in STATES:
			lab._set_scenario(state)
			lab.preview.set_animation_paused(true)
			for i in range(2):
				await get_tree().process_frame
			await lab._capture_one("native_%s_%s" % [theme, state])
			count += 1
	print("HUD_CAPTURE_DONE count=%d size=1600x900" % count)
	get_tree().quit(0)
