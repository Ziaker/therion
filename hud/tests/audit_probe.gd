extends Node

## Audit-only probe. Does not modify the delivery; runs in the validation copy.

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
	print("PROBE start state=%d hud_root=%s view=%s snap=%s" % [
		int(main.match_state), str(main.hud_root.visible),
		str(main.hud_controller.view_host.visible),
		String(main.hud_controller.snapshot.get("state", "?"))])
	main._toggle_hud_lab()
	for i in range(8):
		await get_tree().process_frame
	var lab = main.hud_lab
	print("PROBE lab_open mode=%s snap=%s hud_root=%s view=%s" % [
		String(lab._mode), String(main.hud_controller.snapshot.get("state", "?")),
		str(main.hud_root.visible), str(main.hud_controller.view_host.visible)])
	var close_text := "NOT_FOUND"
	for c in lab.find_children("*", "Button", true, false):
		if String(c.text).begins_with("Fechar"):
			close_text = String(c.text)
	print("PROBE lab_checks animate_check=%s animate_hp=%s close_text=%s" % [
		str(lab._animate_check.button_pressed), str(lab._animate_hp), close_text])
	lab._set_mode("gameplay")
	for i in range(4):
		await get_tree().process_frame
	print("PROBE gameplay_in_menu snap=%s hud_root=%s view=%s status=%s" % [
		String(main.hud_controller.snapshot.get("state", "?")),
		str(main.hud_root.visible), str(main.hud_controller.view_host.visible),
		lab.status_label.text])
	await get_tree().create_timer(0.3).timeout
	print("PROBE gameplay_in_menu_after_300ms snap=%s hud_root=%s view=%s" % [
		String(main.hud_controller.snapshot.get("state", "?")),
		str(main.hud_root.visible), str(main.hud_controller.view_host.visible)])
	lab._set_scenario("pass")
	for i in range(4):
		await get_tree().process_frame
	var entry := {}
	for e in lab.preview.snapshot.get("players", []):
		if String(e.get("id", "")) == String(lab.preview.snapshot.get("controlled_id", "")):
			entry = e
	print("PROBE pass_scenario announce=%s/%s controlled=%s has_ball=%s held=%s" % [
		String(lab.preview.announce.get("text", "")), String(lab.preview.announce.get("sub", "")),
		String(lab.preview.snapshot.get("controlled_id", "")), str(entry.get("has_ball", false)), str(lab._held)])
	lab._close()
	for i in range(4):
		await get_tree().process_frame
	await get_tree().create_timer(0.3).timeout
	print("PROBE after_lab_close snap=%s hud_root=%s view=%s" % [
		String(main.hud_controller.snapshot.get("state", "?")),
		str(main.hud_root.visible), str(main.hud_controller.view_host.visible)])
	get_tree().quit(0)
