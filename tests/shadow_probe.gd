extends Node
const MainScene: PackedScene = preload("res://main.tscn")
func _ready() -> void:
	for i in range(8):
		await get_tree().process_frame
	var main := MainScene.instantiate()
	add_child(main)
	for i in range(8):
		await get_tree().process_frame
	main._autoplay = true
	main.start_match()
	for i in range(60):
		await get_tree().process_frame
	for p in main.players.slice(0, 2):
		var s = p.get_node_or_null("BlobShadow")
		print("SHADOW ", p.name, " node=", s != null)
		if s != null:
			print("  vis=", s.visible, " in_tree_vis=", s.is_visible_in_tree(), " pos=", s.global_position, " scale=", s.scale, " children=", s.get_child_count(), " tl=", s.top_level, " player=", p.global_position, " alive=", p.alive)
	get_tree().quit()
