extends RefCounted
## Contadores da partida para a tela de resultado e MVP. So leitura de eventos
## que ja existem; nao altera nenhuma regra.

var damage := [0.0, 0.0]
var hits := [0, 0]
var catches := [0, 0]
var parries := [0, 0]
var blocks := [0, 0]
var passes := [0, 0]
var kos := [0, 0]
var per_player_damage := {}
var start_msec := 0


func reset() -> void:
	damage = [0.0, 0.0]
	hits = [0, 0]
	catches = [0, 0]
	parries = [0, 0]
	blocks = [0, 0]
	passes = [0, 0]
	kos = [0, 0]
	per_player_damage = {}
	start_msec = Time.get_ticks_msec()


func _team_of(node: Node) -> int:
	if node == null or not is_instance_valid(node):
		return -1
	var t = node.get("team")
	return int(t) if t != null else -1


func add_hit(attacker: Node, amount: float, lethal: bool) -> void:
	var t := _team_of(attacker)
	if t < 0 or t > 1:
		return
	damage[t] += amount
	hits[t] += 1
	if lethal:
		kos[t] += 1
	var key := String(attacker.name)
	per_player_damage[key] = float(per_player_damage.get(key, 0.0)) + amount


func add_block(defender: Node) -> void:
	var t := _team_of(defender)
	if t >= 0 and t <= 1:
		blocks[t] += 1


func add_catch(defender: Node) -> void:
	var t := _team_of(defender)
	if t >= 0 and t <= 1:
		catches[t] += 1


func add_parry(defender: Node) -> void:
	var t := _team_of(defender)
	if t >= 0 and t <= 1:
		parries[t] += 1


func add_pass(receiver: Node) -> void:
	var t := _team_of(receiver)
	if t >= 0 and t <= 1:
		passes[t] += 1


## Jogador do time `team` com mais dano causado; "" se ninguem causou dano.
func mvp(team: int) -> String:
	var best := ""
	var best_d := 0.0
	for k in per_player_damage:
		var name := String(k)
		var is_team := name.begins_with("Inner_%d_" % team) or name.begins_with("Outer_%d_" % team)
		if is_team and float(per_player_damage[k]) > best_d:
			best_d = float(per_player_damage[k])
			best = name
	return best


func elapsed_seconds() -> float:
	return float(Time.get_ticks_msec() - start_msec) / 1000.0
