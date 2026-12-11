extends Node
const MainScene: PackedScene = preload("res://main.tscn")
var main
var rows: Array = []
var recording := false
func _ready() -> void:
	var args := OS.get_cmdline_user_args()
	await get_tree().process_frame
	main = MainScene.instantiate()
	add_child(main)
	await get_tree().create_timer(0.6).timeout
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
	get_tree().quit()
func _process(delta: float) -> void:
	if recording:
		rows.append(delta)
