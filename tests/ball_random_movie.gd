extends Node
const MainScene: PackedScene = preload("res://main.tscn")
func _wait(sec: float) -> void:
	await get_tree().create_timer(sec, true, false, true).timeout
func _ready() -> void:
	await _wait(0.5)
	var main := MainScene.instantiate()
	add_child(main)
	await _wait(0.8)
	var om = main.options_menu
	main.open_options()
	await _wait(0.6)
	om._set_tab("ball")
	om._set_ball_group("surface")
	await _wait(1.2)
	for i in range(4):
		om.randomize_ball_colors()
		await _wait(1.3)
	om._set_ball_group("trail")
	await _wait(0.8)
	om.randomize_ball_colors()
	await _wait(1.3)
	om._set_ball_group("impact")
	await _wait(0.8)
	om.randomize_ball_colors()
	await _wait(1.3)
	om._set_random_each_match(true)
	await _wait(0.8)
	om.close()
	for i in range(2):
		main.call("start_match")
		await _wait(1.0)
		var h = main.human
		var b = main.balls[1]
		b.call("launch", Vector3(-2, 1.4, 0), Vector3(-16, 2, 0), h, 0, 10.0)
		await _wait(1.6)
	get_tree().quit()
