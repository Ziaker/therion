extends SceneTree
const Rules = preload("res://scripts/stats/stat_rules.gd")
const Profile = preload("res://scripts/stats/character_stat_profile.gd")
const Runtime = preload("res://scripts/stats/character_stat_runtime.gd")
const Defense = preload("res://scripts/stats/defensive_resolution.gd")
const Offense = preload("res://scripts/stats/offensive_resolution.gd")
const System = preload("res://scripts/stats/character_stats_system.gd")
var _checks: int = 0
var _failures: Array[String] = []

func _initialize() -> void:
	call_deferred("_run")

func _check(ok: bool, name: String) -> void:
	_checks += 1
	if not ok:
		_failures.append(name)
		printerr("STATS_FAIL ", name)

func _near(actual: float, expected: float, name: String) -> void:
	_check(is_equal_approx(actual, expected), "%s actual=%.8f expected=%.8f" % [name, actual, expected])

func _run() -> void:
	_test_profiles()
	_test_math()
	_test_offense()
	_test_defense()
	_test_modifiers()
	_test_dodge()
	_test_lifecycle()
	print("STATS_RESULT ", JSON.stringify({"ok": _failures.is_empty(), "checks": _checks, "failed": _failures.size(), "failures": _failures}))
	quit(0 if _failures.is_empty() else 1)

func _test_profiles() -> void:
	var paths := ["balanced", "artillery", "fortress", "acrobat", "duelist", "ghost", "interceptor", "titan"]
	for id in paths:
		var p := load("res://data/character_stats/%s.tres" % id) as Profile
		_check(p != null, "load " + id)
		if p != null:
			_check(p.validation_errors().is_empty(), "valid " + id)
			_check(String(p.profile_id) == id, "id " + id)
	var invalid := Profile.new()
	invalid.strength = 11
	_check(not invalid.validation_errors().is_empty(), "out of range")
	invalid.strength = 4
	_check(not invalid.validation_errors().is_empty(), "budget")
	_check(not Runtime.new().configure(invalid), "reject bad profile")
	var count: int = 0
	var p := Profile.new()
	for s in range(11):
		for d in range(11):
			for a in range(11):
				var g: int = 20 - s - d - a
				if g < 0 or g > 10:
					continue
				p.strength = s
				p.defense = d
				p.agility = a
				p.sagacity = g
				_check(p.validation_errors().is_empty(), "legal distribution %s" % str(p.values()))
				count += 1
	_check(count == 891, "legal distribution count")

func _test_math() -> void:
	for v in range(11):
		_near(Rules.max_hp(v), 80.0 + 4.0 * v, "HP %d" % v)
		_near(Rules.nominal_speed(Rules.Attack.NORMAL, v), 18.7 + 0.66 * v, "throw %d" % v)
		_near(Rules.attack_damage(Rules.Attack.NORMAL, v), 16.0 + 0.8 * v, "damage %d" % v)
		_near(Rules.catch_limit(v), 24.0 + 1.2 * v, "catch %d" % v)
		_near(Rules.block_reduction(v), 0.30 + 0.04 * v, "block %d" % v)
		_near(Rules.run_speed(v), 5.12 + 0.256 * v, "run %d" % v)
		_near(Rules.run_speed(v, true), 3.84 + 0.192 * v, "outer run %d" % v)
		_near(Rules.sprint_speed(v), (5.12 + 0.256 * v) * 1.45, "sprint %d" % v)
		_near(Rules.jump_velocity(v), 7.82 + 0.276 * v, "jump %d" % v)
		_near(Rules.dodge_recovery(v), 1.8 - 0.1 * v, "dodge %d" % v)
		_near(Rules.knockback_mult(v), 1.2 - 0.04 * v, "knockback %d" % v)
		_near(Rules.nominal_speed(Rules.Attack.PASS, v), 16.0, "pass speed independent")
		_near(Rules.attack_damage(Rules.Attack.PASS, v), 0.0, "pass no damage")
		_near(Rules.attack_damage(Rules.Attack.SPECIAL, v), 25.0, "special independent")
	_near(Rules.nominal_speed(Rules.Attack.AIR, 5), 24.64, "air speed")
	_near(Rules.attack_damage(Rules.Attack.AIR, 5), 25.0, "air damage")
	_near(Rules.attack_damage(Rules.Attack.OUTER, 5), 12.0, "outer damage")
	_near(Rules.nominal_speed(Rules.Attack.VOLLEY, 5), 27.5, "volley speed")
	_near(Rules.attack_damage(Rules.Attack.VOLLEY, 5), 26.0, "volley damage")
	_near(Rules.attack_damage(Rules.Attack.PARRY, 10, 20.0), 29.6, "parry bonus only")
	_near(Rules.attack_damage(Rules.Attack.PARRY, 10, 40.0), 42.0, "parry damage cap")
	_near(Rules.nominal_speed(Rules.Attack.PARRY, 10, 40.0), 39.1, "parry nominal cap then STR")
	_check(Rules.final_damage(20.5) == 21, "round half up")
	_check(Rules.final_damage(0.01) == 1, "positive minimum")
	_check(Rules.final_damage(0.0) == 0, "no phantom damage")

func _test_offense() -> void:
	var payload := Offense.snapshot(Rules.Attack.NORMAL, 10)
	_near(payload.nominal_speed, 25.3, "payload speed")
	_near(payload.damage, 24.0, "payload damage")
	_near(payload.momentum_transfer, 0.35, "payload momentum")
	payload = Offense.snapshot(Rules.Attack.PARRY, 10, false, 40.0, 20.0)
	_near(payload.parry_bonus, 9.6, "parry bonus only")
	_near(payload.damage, 29.6, "parry final payload")
	_near(payload.momentum_transfer, 0.0, "no extra parry momentum")
	_check(Offense.snapshot(-1, 5).is_empty(), "invalid attack")

func _test_defense() -> void:
	for s in range(11):
		for d in range(11):
			var e := Vector4i(s, d, 5, 5)
			var speed := Rules.catch_limit(s)
			var r := Defense.resolve(e, Vector3(speed, 0, 0), 20.0, true, false, true)
			_check(r.outcome == Defense.Outcome.CATCH and r.capture and r.damage == 0 and r.charge_delta == 1, "catch threshold %d/%d" % [s,d])
			r = Defense.resolve(e, Vector3(speed + 0.01, 0, 0), 20.0, true, false, true)
			_check(r.outcome == Defense.Outcome.BLOCK and r.neutralize_ball and r.damage == Rules.final_damage(20.0, 1.0 - Rules.block_reduction(d)) and not r.capture and r.charge_delta == 0, "block above threshold %d/%d" % [s,d])
			_near(r.knockback_mult, 0.60, "block knockback")
			r = Defense.resolve(e, Vector3(speed, 0, 0), 20.0, true, true, true)
			_check(r.outcome == Defense.Outcome.PARRY and r.damage == 0, "parry priority")
			r = Defense.resolve(e, Vector3(speed, 0, 0), 20.0, true, false, false)
			_check(r.outcome == Defense.Outcome.HIT and r.damage == 20, "no passive DEF reduction")
	var invalid := Defense.resolve(Vector4i.ZERO, Vector3.ZERO, 20.0, false, true, true)
	_check(invalid.outcome == Defense.Outcome.INVALID, "reject ineligible contact")
	_near(Defense.knockback_vector(Vector3(30, 0, 0), 0.8).length(), 7.6, "knockback once")
	_near(Defense.knockback_vector(Vector3(30, 0, 0), 0.48).length(), 4.56, "block + SAG once")

func _test_modifiers() -> void:
	var rt := Runtime.new()
	var p := Profile.new()
	_check(rt.configure(p), "configure runtime")
	p.strength = 0
	_check(rt.base_values() == Vector4i(5,5,5,5), "profile copied")
	_check(rt.apply_modifier(Rules.Attribute.STR, 1), "buff accepted")
	_check(rt.apply_modifier(Rules.Attribute.STR, 2), "buff stacking")
	_check(rt.effective_values().x == 7, "stage +2 cap")
	_check(rt.apply_modifier(Rules.Attribute.STR, -1), "partial cancel")
	_check(rt.effective_values().x == 6, "partial cancel result")
	_check(rt.apply_modifier(Rules.Attribute.STR, -1), "full cancel")
	_check(rt.modifiers.snapshot().is_empty(), "zero removed")
	_check(rt.apply_modifier(Rules.Attribute.DEF, 2), "fortify")
	_check(rt.max_hp() == 100 and rt.effective_values().y == 7, "HP fixed")
	for i in range(359):
		rt.advance(1.0 / 60.0)
	_check(rt.effective_values().y == 7, "modifier not early")
	rt.advance(1.0 / 60.0)
	_check(rt.effective_values().y == 5, "modifier expires at 6s")
	_check(not rt.apply_modifier(4, 1) and not rt.apply_modifier(0, 3) and not rt.apply_modifier(0, 1, 0.0), "reject invalid applications")
	p = Profile.new()
	p.strength = 10
	p.defense = 0
	var limit := Runtime.new()
	_check(limit.configure(p), "extreme profile")
	limit.apply_modifier(Rules.Attribute.STR, 2)
	limit.apply_modifier(Rules.Attribute.DEF, -2)
	_check(limit.effective_values().x == 10 and limit.effective_values().y == 0, "effective clamp")
	limit.mark_ko()
	_check(limit.modifiers.snapshot().is_empty() and not limit.apply_modifier(0, 1), "KO cleanup and rejection")

func _test_dodge() -> void:
	var rt := Runtime.new()
	rt.configure(Profile.new())
	_check(not rt.request_dodge(Vector3.ZERO, true, true, false), "no zero direction")
	_check(not rt.request_dodge(Vector3.RIGHT, false, true, false), "no air dodge")
	_check(not rt.request_dodge(Vector3.RIGHT, true, true, true), "busy denied")
	_check(not rt.request_dodge(Vector3.RIGHT, true, false, false), "menu denied")
	_check(not rt.request_dodge(Vector3.RIGHT, true, true, false, true), "outer denied")
	_check(rt.request_dodge(Vector3(3, 1, 0), true, true, false), "dodge start")
	_near(rt.dodge.movement_intent().length(), 8.0, "dodge speed")
	_check(not rt.request_dodge(Vector3.LEFT, true, true, false), "no repeated start")
	for i in range(14):
		rt.advance(1.0 / 60.0)
	_check(rt.dodge.is_active(), "dodge not short")
	rt.advance(1.0 / 60.0)
	_check(not rt.dodge.is_active() and not rt.dodge.is_ready(), "recovery starts at tick 15")
	_near(rt.dodge.snapshot().remaining, 1.3, "full cooldown")
	rt.apply_modifier(Rules.Attribute.SAG, 2)
	_near(rt.dodge.snapshot().remaining, 1.3, "no retroactive cooldown")
	for i in range(78):
		rt.advance(1.0 / 60.0)
	_check(rt.dodge.is_ready(), "recovery expires")
	_check(rt.request_dodge(Vector3.RIGHT, true, true, false), "second dodge")
	rt.dodge.finish_active(rt.effective_values().w)
	_near(rt.dodge.snapshot().remaining, 1.1, "interrupted active, current SAG")
	rt.mark_ko()
	_check(not rt.request_dodge(Vector3.RIGHT, true, true, false), "KO dodge denied")

func _test_lifecycle() -> void:
	var system := System.new()
	system.begin_match(17)
	var p := Profile.new()
	var a := system.register_character(&"A", p)
	var b := system.register_character(&"B", p)
	_check(a != null and b != null, "independent registrations")
	_check(system.register_character(&"A", p) == null, "duplicate ID rejected")
	if a == null or b == null:
		return
	a.apply_modifier(0, 1, 1.0)
	_check(b.effective_values().x == 5, "no shared modifier")
	_check(not system.advance_physics(17, 0, 0.5, false, false), "pause")
	_check(not system.advance_physics(17, 1, 0.5, true, true), "hitstop")
	_near(a.modifiers.snapshot()[0].remaining, 1.0, "paused clock unchanged")
	_check(system.advance_physics(17, 2, 0.5, true, false), "one active tick")
	_check(not system.advance_physics(17, 2, 0.5, true, false), "duplicate tick denied")
	_check(not system.advance_physics(18, 3, 0.5, true, false), "wrong match denied")
	_near(a.modifiers.snapshot()[0].remaining, 0.5, "one advance only")
	_check(system.advance_physics(17, 3, 0.5, true, false), "next active tick")
	_check(a.effective_values().x == 5, "expired")
	a.mark_ko()
	_check(system.resolve_defense(&"A", Vector3.RIGHT, 20.0, true, true, true).outcome == Defense.Outcome.INVALID, "KO contact rejected")
	system.end_match()
	_check(system.get_character(&"A") == null and not b.is_alive(), "match cleanup")
	_check(not system.advance_physics(17, 4, 1.0, true, false), "stale tick rejected")
	system.begin_match(18)
	_check(system.register_character(&"A", p) != null, "new match")
	system.end_match()
