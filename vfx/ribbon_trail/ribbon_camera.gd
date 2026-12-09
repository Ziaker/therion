extends Camera3D

@export var offset := Vector3(5.2, 2.3, 8.6)
@export var look_height := 0.7

@onready var emitter: Node3D = get_parent().get_node("Emitter")

func _process(_delta: float) -> void:
	var target := emitter.global_position
	global_position = target + offset
	look_at(target + Vector3(0.0, look_height, 0.0), Vector3.UP)
