extends SceneTree

## Simulador Monte Carlo headless para balanceamento entre perfis de personagem.
## Uso:
##   godot --headless --path . --script res://tools/balance_sim.gd -- --matches=4 --seconds=15

const MainScene: PackedScene = preload("res://main.tscn")

var matches_per_pair := 2
var match_seconds := 15.0


func _init() -> void:
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--matches="):
			matches_per_pair = maxi(1, int(arg.substr(10)))
		elif arg.begins_with("--seconds="):
			match_seconds = maxf(5.0, float(arg.substr(10)))
	call_deferred("_run")


func _run() -> void:
	await process_frame
	var main := MainScene.instantiate()
	root.add_child(main)
	for _i in range(8):
		await process_frame
	main._autoplay = true
	var profiles := ["balanced", "artillery", "fortress", "acrobat"]
	print("profile_a,profile_b,matches,wins_a,wins_b,draws,avg_hp_diff")
	for a in profiles:
		for b in profiles:
			if a == b:
				continue
			var wins_a := 0
			var wins_b := 0
			var draws := 0
			var hp_diff_sum := 0.0
			for m in range(matches_per_pair):
				var res := await _run_one(main, a, b, m + 1)
				if res.winner == 0:
					wins_a += 1
				elif res.winner == 1:
					wins_b += 1
				else:
					draws += 1
				hp_diff_sum += float(res.hp0 - res.hp1)
			print("%s,%s,%d,%d,%d,%d,%.1f" % [a, b, matches_per_pair, wins_a, wins_b, draws, hp_diff_sum / float(matches_per_pair)])
	quit(0)


func _run_one(main: Node, _pa: String, _pb: String, s: int) -> Dictionary:
	seed(s * 97)
	main.start_match()
	main.time_left = match_seconds
	Engine.time_scale = 1.0
	var ticks := int(match_seconds * 60.0)
	var f := 0
	while f < ticks and int(main.match_state) == 1:
		await physics_frame
		f += 1
	var hp0 := 0.0
	var hp1 := 0.0
	for p in main.inner_team[0]:
		if is_instance_valid(p) and bool(p.get("alive")):
			hp0 += float(p.get("hp"))
	for p in main.inner_team[1]:
		if is_instance_valid(p) and bool(p.get("alive")):
			hp1 += float(p.get("hp"))
	var winner := 0 if hp0 > hp1 else (1 if hp1 > hp0 else -1)
	return {"winner": winner, "hp0": hp0, "hp1": hp1}
