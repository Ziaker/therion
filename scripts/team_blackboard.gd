class_name TeamBlackboard
extends RefCounted

## Percepção compartilhada por time: aliados, inimigos, bola solta, portador,
## alvo focado e opções de passe. Não decide ações; apenas centraliza leitura.

var game: Node = null
var team := 0
var allies: Array = []
var enemies: Array = []
var loose_balls: Array = []
var holder: Node = null
var focus_enemy: Node = null
var focus_until := 0.0
var last_refresh := -1.0


func setup(p_game: Node, p_team: int) -> void:
	game = p_game
	team = p_team
	refresh(0.0)


func refresh(now: float) -> void:
	if game == null:
		return
	allies.clear()
	enemies.clear()
	loose_balls.clear()
	holder = null
	for group in [game.inner_team[team], game.outer_team[team]]:
		for p in group:
			if not is_instance_valid(p) or not bool(p.alive):
				continue
			allies.append(p)
			if bool(p.has_ball):
				holder = p
	for group in [game.inner_team[1 - team], game.outer_team[1 - team]]:
		for p in group:
			if is_instance_valid(p) and bool(p.alive):
				enemies.append(p)
	for b in game.balls:
		if not is_instance_valid(b):
			continue
		if b.has_method("can_pickup") and bool(b.can_pickup()):
			loose_balls.append(b)
	if focus_enemy == null or not is_instance_valid(focus_enemy) or not bool(focus_enemy.alive) or now > focus_until:
		focus_enemy = _choose_focus()
		focus_until = now + 2.0
	last_refresh = now


func _choose_focus() -> Node:
	var best: Node = null
	var best_score := INF
	for e in enemies:
		if not e.has_method("is_inner") or not bool(e.is_inner()):
			continue
		var score := float(e.hp)
		if bool(e.has_ball):
			score -= 25.0
		if holder != null and is_instance_valid(holder):
			score += holder.global_position.distance_to(e.global_position) * 0.5
		if score < best_score:
			best_score = score
			best = e
	return best


func nearest_enemy_to(pos: Vector3) -> Node:
	var best: Node = null
	var best_d := INF
	for e in enemies:
		var d: float = pos.distance_to(e.global_position)
		if d < best_d:
			best_d = d
			best = e
	return best


func pressure_at(pos: Vector3, radius: float) -> float:
	var total := 0.0
	for e in enemies:
		var d: float = pos.distance_to(e.global_position)
		if d < radius:
			total += (radius - d) / radius
	return total


func best_pass_target(from: Node) -> Node:
	var best: Node = null
	var best_score := -INF
	for a in allies:
		if a == from or not is_instance_valid(a) or bool(a.has_ball):
			continue
		var d: float = from.global_position.distance_to(a.global_position)
		if d < 2.0 or d > 18.0:
			continue
		var score := 12.0 - d * 0.25
		for e in enemies:
			if e.global_position.distance_to(a.global_position) < 3.5:
				score -= 2.5
		if a.has_method("is_inner") and bool(a.is_inner()):
			score += 1.0
		if score > best_score:
			best_score = score
			best = a
	return best
