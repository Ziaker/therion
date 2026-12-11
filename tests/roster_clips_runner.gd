extends Node
const PATHS := {"badboon": "res://assets/dq_tact_units/glb/Badboon.glb","ronin": "res://assets/dq_tact_units/glb/RoninRaccoon.glb","mummy": "res://assets/tact_units/glb/Tact_Mummy.glb"}
func _ready() -> void:
	for id in PATHS:
		var m := (load(PATHS[id]) as PackedScene).instantiate()
		var ap: AnimationPlayer = m.find_children("*", "AnimationPlayer", true, false)[0]
		var rows := []
		for a in ap.get_animation_list():
			var an := ap.get_animation(a)
			rows.append("%s(%.2fs,loop=%d)" % [String(a).get_slice("|", 2), an.length, an.loop_mode])
		print("CLIPS ", id, " ", ", ".join(rows))
	get_tree().quit()
