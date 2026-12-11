extends Node
const MainScene: PackedScene = preload("res://main.tscn")
func _wait(n: int) -> void:
	for i in range(n):
		await get_tree().process_frame
func _find_tabs(n: Node) -> TabContainer:
	if n is TabContainer:
		return n
	for c in n.get_children():
		var r := _find_tabs(c)
		if r != null:
			return r
	return null
func _dump(n: Node, d: int) -> void:
	for c in n.get_children():
		if c is Control:
			print("LABTABS   ", "  ".repeat(d), c.get_class(), " minx=", (c as Control).get_combined_minimum_size().x, " ", (c.text if "text" in c else ""))
			_dump(c, d + 1)
func _ready() -> void:
	DisplayServer.window_set_size(Vector2i(1600, 900))
	await _wait(8)
	var main := MainScene.instantiate()
	add_child(main)
	await _wait(10)
	main.toggle_anim_lab()
	var lab = main.anim_lab
	await _wait(40)
	var tabs := _find_tabs(lab)
	print("LABTABS count=", tabs.get_tab_count())
	for i in range(tabs.get_tab_count()):
		tabs.current_tab = i
		await _wait(20)
		get_viewport().get_texture().get_image().save_png("res://captures/lab_tab_%d.png" % i)
		print("LABTABS tab ", i, " ", tabs.get_tab_title(i))
		for sc in tabs.get_child(i).find_children("*", "ScrollContainer", true, false) + ([tabs.get_child(i)] if tabs.get_child(i) is ScrollContainer else []):
			(sc as ScrollContainer).scroll_vertical = 100000
		await _wait(10)
		get_viewport().get_texture().get_image().save_png("res://captures/lab_tab_%d_end.png" % i)
	tabs.current_tab = 3
	await _wait(10)
	var sc = tabs.get_child(3)
	var vb = sc.get_child(0) if sc.get_child_count() > 0 else null
	print("LABTABS tabchild ", sc.name, " type=", sc.get_class(), " min=", sc.get_combined_minimum_size(), " size=", sc.size)
	if vb != null:
		print("LABTABS vbox min=", vb.get_combined_minimum_size(), " size=", vb.size)
		for c in vb.get_children():
			var m: Vector2 = c.get_combined_minimum_size()
			if m.x > 380:
				print("LABTABS wide ", c.get_class(), " ", c.name, " minx=", m.x)
				_dump(c, 1)
	# uso real: bola + auto-play + acoes
	tabs.current_tab = 3
	await _wait(15)
	lab._ball_launch(1.0)
	await _wait(40)
	lab._ball_speed.value = 28.0
	await _wait(50)
	tabs.current_tab = 1
	await _wait(15)
	lab._clip_pick.select(2)
	lab._clip_pick.item_selected.emit(2)
	await _wait(40)
	lab._act_speed.value = 2.5
	await _wait(60)
	tabs.current_tab = 0
	await _wait(15)
	lab._set_character("badboon")
	await _wait(40)
	get_viewport().get_texture().get_image().save_png("res://captures/lab_final_badboon.png")
	print("LABTABS done")
