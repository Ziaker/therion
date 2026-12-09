extends Node

## Power Clash presentation cost probe.
##
## Measures the production renderer inside the real game with the effect
## visible and hidden, over the same 0.75 s sustain window. Draw calls and
## primitives come from Godot's Renderer monitors. GPU time is not exposed by
## Godot in this environment, so it is reported as unavailable, never invented.

var game: Node
var director: Node


func _ready() -> void:
	seed(20261209)
	game = load("res://main.tscn").instantiate()
	add_child(game)
	await get_tree().process_frame
	game._autoplay = false
	game.start_match()
	await get_tree().process_frame
	_setup()
	var visible := await _measure(true)
	var hidden := await _measure(false)
	print("CLASH_PERF visible=%s hidden=%s" % [str(visible), str(hidden)])
	game.queue_free()
	await get_tree().process_frame
	get_tree().quit(0)


func _setup() -> void:
	for p in game.players:
		p.global_position = Vector3(16.0 if p.team == 0 else -16.0, 0.03, 10.0)
		p.velocity = Vector3.ZERO
		p._knockback_vel = Vector3.ZERO
		p._ai_timer = 999.0
		p.catch_cd = 999.0
		p.parry_cd = 999.0
		p.throw_cd = 999.0
		p.has_ball = false
		p.held_ball = null
		p.hp = 100.0
		p.alive = true
	for b in game.balls:
		b.reset_to_spawn()
		b.consume()
	await get_tree().physics_frame


func _measure(show_effect: bool) -> Dictionary:
	game.start_match()
	game._autoplay = false
	await get_tree().physics_frame
	for b in game.balls:
		b.reset_to_spawn()
		b.consume()
	var a = game.balls[0]
	var b = game.balls[1]
	var thrower = game.inner_team[0][1]
	a.launch(Vector3(-0.9, 1.05, 0.0), Vector3(9.0, 0.0, 0.0), thrower, 0, 20.0)
	b.launch(Vector3(0.9, 1.05, 0.0), Vector3(-9.0, 0.0, 0.0), thrower, 0, 20.0)
	for _i in range(120):
		await get_tree().physics_frame
		if game.power_clash_director.sessions.size() > 0:
			break
	var s = game.power_clash_director.sessions[0]
	if s != null and s.renderer != null:
		s.renderer.visible = show_effect
	await _wait(0.2)
	var process_us := 0.0
	var physics_us := 0.0
	var draw_calls := 0.0
	var primitives := 0.0
	var frames := 45
	for _i in range(frames):
		await get_tree().process_frame
		process_us += float(Performance.get_monitor(Performance.TIME_PROCESS)) * 1_000_000.0
		physics_us += float(Performance.get_monitor(Performance.TIME_PHYSICS_PROCESS)) * 1_000_000.0
		draw_calls += float(Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME))
		primitives += float(Performance.get_monitor(Performance.RENDER_TOTAL_PRIMITIVES_IN_FRAME))
	return {
		"effect_visible": show_effect,
		"process_us": process_us / float(frames),
		"physics_us": physics_us / float(frames),
		"draw_calls": draw_calls / float(frames),
		"primitives": primitives / float(frames),
		"gpu_time": "unavailable",
	}


func _wait(seconds: float) -> void:
	await get_tree().create_timer(seconds).timeout
