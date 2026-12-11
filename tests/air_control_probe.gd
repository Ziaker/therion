extends Node
## Item 3: corpo no ar a +9.3 m/s em x com o direcional mandando parar e mandando voltar (-x).
const MainScene: PackedScene = preload("res://main.tscn")
var main
func _wait(sec: float) -> void:
	await get_tree().create_timer(sec, true, false, true).timeout
func _ready() -> void:
	await _wait(0.3)
	main = MainScene.instantiate()
	add_child(main)
	await _wait(0.4)
	main.set("_autoplay", true)
	main.set("countdown_enabled", false)
	main.call("start_match")
	await _wait(0.5)
	main.set("time_left", 99999.0)
	var park := 0
	for p in main.players:
		p.set_physics_process(false)
		p.global_position = Vector3(60 + park * 3, 0, 60)
		park += 1
	for b in main.balls:
		b.freeze = true
		b.global_position = Vector3(80, 1, 80 + b.get_index())
	var p = main.inner_team[0][1]
	p.set_physics_process(true)
	for c in [["direcional solto", Vector3.ZERO], ["direcional para tras", Vector3(-1, 0, 0)]]:
		p.global_position = Vector3(4, 0.05, 0)
		p.velocity = Vector3.ZERO
		for i in range(20):
			await get_tree().physics_frame
		p.set("_ai_timer", 999.0)
		p.set("_ai_dir", c[1])
		p.global_position = Vector3(4, 0.4, 0)
		p.velocity = Vector3(9.3, 6.0, 0)
		var line := ""
		var x0: float = p.global_position.x
		for i in range(80):
			await get_tree().physics_frame
			if i % 8 == 0:
				line += " q%d=%.2f" % [i, p.velocity.x]
			if i > 2 and p.is_on_floor():
				line += " | pousou q%d vel.x=%.2f, andou %.2f m no ar" % [i, p.velocity.x, p.global_position.x - x0]
				break
		print("I3 AGI=%d controle=%.0f%% (%.1f m/s2) %s: vel.x%s" % [p.stats_effective().z, p.stat_air_control() * 100.0, p.ACCEL * p.stat_air_control(), c[0], line])
	get_tree().quit()
