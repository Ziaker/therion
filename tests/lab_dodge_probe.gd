extends Node
const MainScene: PackedScene = preload("res://main.tscn")
func _wait(sec: float) -> void:
	await get_tree().create_timer(sec).timeout
func _ready() -> void:
	await _wait(0.3)
	var main := MainScene.instantiate()
	add_child(main)
	await _wait(0.4)
	main.toggle_anim_lab()
	var lab = main.anim_lab
	await _wait(0.8)
	for c in ["ronin", "badboon", "mummy", "block"]:
		lab._set_character(c)
		await _wait(0.6)
		for i in range(2):
			var p0: Vector3 = lab._subject.get_meta("lab_home") if lab._subject.has_meta("lab_home") else lab._subject.global_position
			lab._run_dodge()
			await _wait(0.45)
			var mid: float = lab._subject.global_position.distance_to(p0)
			await _wait(1.0)
			print("DODGEP ", c, " run", i, " human=", lab._subject.is_human, " mid_disp=", snappedf(mid, 0.01), " status=", lab._status.text)
	print("DODGEP done")
	get_tree().quit()
