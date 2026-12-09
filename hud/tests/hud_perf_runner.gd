extends Node

## Measures the legacy HUD and the new HUD in the same live match.
## Run windowed:
##   godot --path game res://hud/tests/hud_perf_runner.tscn

const MainScene: PackedScene = preload("res://main.tscn")


func _ready() -> void:
	DisplayServer.window_set_size(Vector2i(1600, 900))
	DisplayServer.window_set_position(Vector2i(40, 40))
	for i in range(6):
		await get_tree().process_frame
	var main := MainScene.instantiate()
	add_child(main)
	for i in range(8):
		await get_tree().process_frame
	main._autoplay = true
	main.start_match()
	await get_tree().create_timer(2.0).timeout
	print("HUD_PERF legacy_nodes=%d new_nodes=%d" % [
		_count(main.legacy_hud_root), _count(main.hud_controller)
	])
	await _sample(main, "legacy", true)
	await _sample(main, "native", false)
	get_tree().quit(0)


func _count(node: Node) -> int:
	if node == null:
		return 0
	var total := 1
	for child in node.get_children():
		total += _count(child)
	return total


func _sample(main: Node, label: String, legacy: bool) -> void:
	if legacy:
		main.legacy_hud_root.visible = true
		main.hud_controller.view_host.visible = false
		main.hud_controller.set_process(false)
	else:
		main.legacy_hud_root.visible = false
		main.hud_controller.set_process(true)
		main.hud_controller.view_host.visible = true
	await get_tree().create_timer(0.6).timeout
	main.hud_controller.debug_process_usec = 0
	main.hud_controller.debug_process_frames = 0
	var process_total := 0.0
	var draw_total := 0.0
	var fps_total := 0.0
	var nodes := 0
	var frames := 180
	for i in range(frames):
		await get_tree().process_frame
		process_total += float(Performance.get_monitor(Performance.TIME_PROCESS))
		draw_total += float(Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME))
		fps_total += float(Performance.get_monitor(Performance.TIME_FPS))
		nodes = int(Performance.get_monitor(Performance.OBJECT_NODE_COUNT))
	print("HUD_PERF %s frames=%d nodes=%d draw_calls=%.1f process_ms=%.3f fps=%.1f hud_nodes=%d hud_process_ms=%.4f" % [
		label, frames, nodes, draw_total / frames, process_total * 1000.0 / frames, fps_total / frames,
		_count(main.legacy_hud_root if legacy else main.hud_controller),
		float(main.hud_controller.debug_process_usec) / maxf(1.0, float(main.hud_controller.debug_process_frames)) / 1000.0
	])
