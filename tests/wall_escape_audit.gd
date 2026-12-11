extends Node
## Item 5: partida longa so com IA. Conta cada vez que a bola cruza a linha da muralha
## (sai por cima) e e teleportada ao spawn, com posicao e velocidade no cruzamento.
const MainScene: PackedScene = preload("res://main.tscn")
const _ST = preload("res://scripts/support_territory.gd")
var main
var last := {}
var escapes := []
var other_jumps := []
var throws_seen := 0
var max_y := 0.0
var max_y_info := ""
var ceiling_hits := 0
var near_ceiling := {}
var pstate := {}
var ground_inv := 0
var inv_drops := 0
var max_inv := 0.0
var stuck_inv := 0
var max_pspeed := 0.0
var max_pspeed_info := ""
var max_bonus := 0.0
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
	await _wait(0.3)
	main.set("time_left", 99999.0)
	var secs := float(OS.get_environment("AUDIT_SECS")) if OS.get_environment("AUDIT_SECS") != "" else 600.0
	var restarts := 0
	var f := 0
	while f < int(secs * 60.0):
		await get_tree().physics_frame
		f += 1
		if main.match_state != 1:
			restarts += 1
			main.call("start_match")
			main.set("time_left", 99999.0)
			last.clear()
			continue
		_sample(f)
		_sample_players(f)
		if f % 3600 == 0:
			print("WE progresso %d s: saidas=%d" % [f / 60, escapes.size()])
	print("WE RESULTADO segundos=%.0f arremessos=%d saidas_por_cima=%d outros_saltos=%d reinicios=%d" % [secs, throws_seen, escapes.size(), other_jumps.size(), restarts])
	print("WE ALTURA max_y=%.2f %s toques_no_teto=%d" % [max_y, max_y_info, ceiling_hits])
	print("WE INVASAO_CHAO entradas=%d bolas_soltas=%d profundidade_max=%.2f m presos_mais_de_3s=%d" % [ground_inv, inv_drops, max_inv, stuck_inv])
	print("WE VELOCIDADE interno max %.2f m/s sem knockback (%s), embalo max %.0f%%" % [max_pspeed, max_pspeed_info, max_bonus * 100.0])
	for s in escapes: print("WE SAIDA ", s)
	for s in other_jumps.slice(0, 20): print("WE SALTO ", s)
	get_tree().quit()
func _sample(f: int) -> void:
	for b in main.balls:
		if not is_instance_valid(b):
			continue
		var id: int = b.get_instance_id()
		var pos: Vector3 = b.global_position
		var vel: Vector3 = b.linear_velocity
		var st: int = b.state
		if OS.get_environment("TRACE_HIGH") != "" and pos.y > 5.0 and st != 2:
			print("WE TRACE t=%.2f id=%d pos=(%.2f,%.2f,%.2f) v=(%.2f,%.2f,%.2f) st=%d perfil=%d dono=%s sky=%s" % [f / 60.0, id % 1000, pos.x, pos.y, pos.z, vel.x, vel.y, vel.z, st, b.attack_profile, str(b.thrown_by.name) if b.thrown_by != null and is_instance_valid(b.thrown_by) else "-", str(b.get("sky_prep_active"))])
		if pos.y > max_y and st != 2:
			max_y = pos.y
			max_y_info = "t=%.1fs pos=(%.1f, %.1f, %.1f) |v|=%.1f perfil=%d" % [f / 60.0, pos.x, pos.y, pos.z, vel.length(), b.attack_profile]
		var nc: bool = pos.y > 30.0 - 0.45
		if nc and not near_ceiling.get(id, false):
			ceiling_hits += 1
		near_ceiling[id] = nc
		var outside: bool = absf(pos.x) > _ST.FLOOR_HX + 0.25 or absf(pos.z) > _ST.FLOOR_HZ + 0.25
		if last.has(id):
			var prev: Dictionary = last[id]
			if st == 1 and prev.st == 2:
				throws_seen += 1
			if outside and not prev.outside and st != 2:
				var who = b.thrown_by
				var who_s := "?"
				if who != null and is_instance_valid(who):
					who_s = "%s role=%d team=%d" % [who.name, who.role, who.team]
				escapes.append({"t": "%.1fs" % (f / 60.0), "pos": "(%.2f, %.2f, %.2f)" % [prev.pos.x, prev.pos.y, prev.pos.z], "vel": "(%.1f, %.1f, %.1f) |v|=%.1f" % [prev.vel.x, prev.vel.y, prev.vel.z, prev.vel.length()], "estado": prev.st, "perfil": b.attack_profile, "por": who_s, "teleportou": false})
			if st != 2 and prev.st != 2:
				var step: float = pos.distance_to(prev.pos)
				if step > maxf(prev.vel.length(), vel.length()) / 60.0 * 2.5 + 0.6:
					if prev.outside and escapes.size() > 0:
						escapes[escapes.size() - 1]["teleportou"] = "para (%.1f, %.1f, %.1f)" % [pos.x, pos.y, pos.z]
					else:
						other_jumps.append("t=%.1fs %.2fm de (%.1f,%.1f,%.1f) para (%.1f,%.1f,%.1f) estado %d->%d" % [f / 60.0, step, prev.pos.x, prev.pos.y, prev.pos.z, pos.x, pos.y, pos.z, prev.st, st])
		last[id] = {"pos": pos, "vel": vel, "st": st, "outside": outside}

func _sample_players(f: int) -> void:
	for p in main.players:
		if not is_instance_valid(p) or p.role != 0 or not p.alive:
			continue
		var id: int = p.get_instance_id()
		var home_x: float = 0.7 if p.team == 0 else -0.7
		var crossed: bool = (p.team == 0 and p.global_position.x < home_x - 0.05) or (p.team == 1 and p.global_position.x > home_x + 0.05)
		var fs: float = Vector2(p.velocity.x, p.velocity.z).length()
		if fs > max_pspeed and p.get("_knockback_vel") != null and (p.get("_knockback_vel") as Vector3).length_squared() < 0.01:
			max_pspeed = fs
			max_pspeed_info = "%s t=%.1fs embalo %.0f%%" % [p.name, f / 60.0, float(p.get("_sprint_bonus")) * 100.0]
		max_bonus = maxf(max_bonus, float(p.get("_sprint_bonus")))
		var prev: Dictionary = pstate.get(id, {"crossed": false, "ball": false, "t": 0})
		var ground: bool = p.is_on_floor()
		if crossed and not prev.crossed and ground:
			ground_inv += 1
			if prev.ball and not p.has_ball:
				inv_drops += 1
		var t: int = (prev.t + 1) if (crossed and ground) else 0
		if t == 180:
			stuck_inv += 1
		if crossed and ground:
			max_inv = maxf(max_inv, absf(p.global_position.x - home_x))
		pstate[id] = {"crossed": crossed, "ball": p.has_ball, "t": t}
