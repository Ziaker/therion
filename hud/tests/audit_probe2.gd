extends Node

const MainScene: PackedScene = preload("res://main.tscn")

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	DisplayServer.window_set_size(Vector2i(1600, 900))
	for i in range(6):
		await get_tree().process_frame
	var main := MainScene.instantiate()
	add_child(main)
	for i in range(10):
		await get_tree().process_frame
	main._toggle_hud_lab()
	for i in range(8):
		await get_tree().process_frame
	var lab = main.hud_lab
	lab._set_mode("presentation")
	for i in range(3):
		await get_tree().process_frame
	lab._set_scenario("pass")
	for i in range(5):
		await get_tree().process_frame
	var entry := {}
	for e in lab.preview.snapshot.get("players", []):
		if String(e.get("id", "")) == String(lab.preview.snapshot.get("controlled_id", "")):
			entry = e
	print("PROBE pass_presentation announce=%s/%s controlled=%s has_ball=%s held=%s context=%s/%s/%s" % [
		String(lab.preview.announce.get("text", "")), String(lab.preview.announce.get("sub", "")),
		String(lab.preview.snapshot.get("controlled_id", "")), str(entry.get("has_ball", false)), str(lab._held),
		String(lab.preview.context.get("label", "")), String(lab.preview.context.get("big", "")), String(lab.preview.context.get("notice", ""))])
	lab._set_scenario("lethal")
	for i in range(5):
		await get_tree().process_frame
	print("PROBE lethal announce=%s/%s pips=%d ctx=%s/%s" % [
		String(lab.preview.announce.get("text", "")), String(lab.preview.announce.get("sub", "")),
		int(lab.preview.snapshot.get("players", [{}])[0].get("special", 0)) if false else 0,
		String(lab.preview.context.get("label", "")), String(lab.preview.context.get("big", ""))])
	lab._close()
	for i in range(4):
		await get_tree().process_frame
	await get_tree().create_timer(0.3).timeout
	print("PROBE close_from_presentation snap=%s hud_root=%s view=%s" % [
		String(main.hud_controller.snapshot.get("state", "?")),
		str(main.hud_root.visible), str(main.hud_controller.view_host.visible)])
	get_tree().quit(0)
