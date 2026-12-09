extends SceneTree

var game: Node
var human: Node
var failures: Array[String] = []


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	var packed: PackedScene = load("res://main.tscn")
	game = packed.instantiate()
	root.add_child(game)
	await process_frame
	await process_frame
	game.start_match()
	await create_timer(0.35).timeout
	human = game.human
	if human == null:
		_fail("human null")
		_finish()
		return
	game._autoplay = false
	for p in game.players:
		if p != human:
			p.set_physics_process(false)
	human.set_physics_process(false)
	human.global_position.y = 0.03
	human.velocity = Vector3.ZERO
	var target: Vector3 = human.global_position + Vector3(9.0, 1.0, 0.0)

	var b: Node = _give_ball()
	human._throw_phase = 1
	human._throw_timer = 0.0
	human._throw_hold_active = false
	human._throw_charge = 0.0
	human._throw_target = target
	human._release_throw()
	await process_frame
	_check(is_equal_approx(b.damage, 20.0), "tap damage 20 (got %.1f)" % b.damage)
	_check(b.linear_velocity.length() > 22.0 and b.linear_velocity.length() < 25.0, "tap speed ~22 nominal (got %.1f)" % b.linear_velocity.length())
	_check(b.attack_profile == 0, "tap profile NORMAL")

	b = _give_ball()
	human._throw_phase = 1
	human._throw_timer = 0.0
	human._throw_hold_active = true
	human._throw_charge = 1.0
	human._throw_target = target
	human._release_throw()
	await process_frame
	_check(is_equal_approx(b.damage, 32.0), "power damage 32 (got %.1f)" % b.damage)
	_check(b.linear_velocity.length() > 29.0 and b.linear_velocity.length() < 33.0, "power speed ~31 (got %.1f)" % b.linear_velocity.length())
	_check(b.attack_profile == 2, "power profile POWER")

	b = _give_ball()
	human._throw_phase = 1
	human._throw_timer = 0.0
	human._throw_hold_active = true
	human._throw_charge = 0.6
	human._throw_target = target
	human.velocity = Vector3(0.0, 0.0, 6.0)
	human._release_throw()
	await process_frame
	_check(b.curve_accel.length() > 1.0, "curve accel > 1 (got %.2f)" % b.curve_accel.length())
	_check(absf(b.curve_accel.z) > 1.0, "curve lateral z (got %.2f)" % b.curve_accel.z)
	b.collision_layer = 0
	b.collision_mask = 0
	var min_dist := 1e9
	var min_pos := Vector3.ZERO
	for i in range(12):
		await create_timer(0.05).timeout
		var d: float = b.global_position.distance_to(target)
		if d < min_dist:
			min_dist = d
			min_pos = b.global_position
	print("CURVE_CLOSEST pos=", min_pos, " target=", target, " delta=", min_pos - target)
	var landing_dist: float = min_dist
	_check(landing_dist < 0.8, "curve compensated closest (got %.2f m)" % landing_dist)

	b = _give_ball()
	human._throw_phase = 1
	human._throw_timer = 0.2
	human._throw_hold_active = true
	human._throw_charge = 0.5
	human.throw_cd = 0.0
	var feinted: bool = human.request_feint()
	_check(feinted, "feint returns true")
	_check(human._throw_phase == 0, "feint cancels windup")
	_check(human.has_ball, "feint keeps ball")
	_check(absf(human.throw_cd - 0.14) < 0.001, "feint cooldown 0.14")

	b = _give_ball()
	human._throw_phase = 1
	human._throw_timer = 0.0
	human._throw_hold_active = true
	human._throw_charge = 0.8
	human._throw_target = target
	human.velocity = Vector3.ZERO
	human.release_throw_input()
	await process_frame
	_check(not human.has_ball, "release input throws")
	_check(b.damage > 27.0 and b.damage < 31.0, "charged damage ~29.6 (got %.1f)" % b.damage)

	_finish()


func _give_ball() -> Node:
	var b: Node = game.balls[0]
	b.reset_to_spawn()
	human.has_ball = false
	human.held_ball = null
	b.pick_up(human)
	human.has_ball = true
	human.held_ball = b
	human._held_mesh.visible = true
	return b


func _check(cond: bool, label: String) -> void:
	print("POWER_TEST ", label, " -> ", cond)
	if not cond:
		failures.append(label)


func _fail(label: String) -> void:
	print("POWER_TEST ", label, " -> false")
	failures.append(label)


func _finish() -> void:
	print("POWER_TEST_RESULT ok=", failures.is_empty(), " failures=", failures)
	quit(0 if failures.is_empty() else 1)
