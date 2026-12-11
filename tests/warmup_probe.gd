extends Node
const MainScene: PackedScene = preload("res://main.tscn")
var main
var rows: Array = []
var recording := false
var events: Array = []
var tt := 0.0
var prev_names := {}
func _ready() -> void:
	var args := OS.get_cmdline_user_args()
	await get_tree().process_frame
	main = MainScene.instantiate()
	add_child(main)
	await get_tree().create_timer(0.6).timeout
	for a in args:
		if a.begins_with("--wait="):
			load("res://scripts/fx/game_warmup.gd").wait_scale = float(a.get_slice("=", 1))
		if a.begins_with("--speed="):
			load("res://scripts/fx/game_warmup.gd").speed = float(a.get_slice("=", 1))
	var t0 := Time.get_ticks_msec()
	if "--nowarm" in args:
		main.warmup_enabled = false
	await main._on_play_pressed()
	print("WU warmup+start took %.1f s, state=%d" % [float(Time.get_ticks_msec() - t0) / 1000.0, main.match_state])
	await get_tree().create_timer(0.5).timeout
	rows.clear()
	recording = true
	await get_tree().create_timer(15.0).timeout
	recording = false
	var ds: Array = rows.duplicate()
	ds.sort()
	var slow := 0
	var very := 0
	for d in ds:
		if d > 0.025: slow += 1
		if d > 0.066: very += 1
	print("WU %s frames=%d slow(>25ms)=%d >66ms=%d max=%.0fms p99=%.1fms" % [str(args), ds.size(), slow, very, ds[ds.size() - 1] * 1000.0, ds[int(ds.size() * 0.99)] * 1000.0])
	for e in events:
		print("WU EVT ", e)
	get_tree().quit()
func _process(delta: float) -> void:
	if recording:
		rows.append(delta)
		tt += delta
		var cur := {}
		for c in main.get_children():
			cur[str(c.name)] = true
		var added: Array = []
		for k in cur:
			if not prev_names.has(k): added.append(k)
		prev_names = cur
		if delta > 0.045:
			var parts: Array = []
			for p in main.players:
				var tags := ""
				if p.sky_counter != null and int(p.sky_counter.get("state")) != 0: tags += "sky%d " % int(p.sky_counter.get("state"))
				if p.dodge != null and (p.dodge.mummy_active or p.dodge.human_active or p.dodge.ai_timer > 0.0): tags += "dodge "
				if int(p.get("_throw_phase")) != 0: tags += "throw "
				if p.catch_timer > 0.0: tags += "catch "
				if p.parry_timer > 0.0: tags += "parry "
				if not p.alive: tags += "KO "
				if p.special_points >= 4: tags += "sp4 "
				if tags != "": parts.append("%s:%s" % [p.name, tags.strip_edges()])
			events.append("t=%.2f dt=%.0fms hitstop=%d countdown=%.1f new=%s | %s" % [tt, delta * 1000.0, int(main.get("_hitstop_ticks")), float(main.get("_countdown_left")), ",".join(added.slice(0, 6)), " ; ".join(parts)])
