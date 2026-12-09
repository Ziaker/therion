class_name SkyScreenScratches
extends Control

## Riscos radiais de tela do SKY COUNTER (22 no pico da liberação).
## Desenhados em 2D sobre a cena, sem cobrir o alvo: linhas finas partindo de
## um centro projetado, com vida de 0,19 s. Não usa textura nem shader de tela.

var progress := 0.0
var count := 22
var center := Vector2.ZERO
var seed_value := 551
var colors: Array[Color] = [Color("#101619"), Color("#fff2da"), Color("#ff8a3d")]


static func spawn(host: Node, world_pos: Vector3, p_count: int = 22, duration: float = 0.19) -> void:
	if host == null or not is_instance_valid(host) or not host.is_inside_tree():
		return
	var layer := CanvasLayer.new()
	layer.name = "SkyScreenScratchesLayer"
	layer.layer = 60
	layer.add_to_group("sky_counter_fx")
	host.add_child(layer)
	var ctrl := SkyScreenScratches.new()
	ctrl.count = p_count
	ctrl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	ctrl.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	layer.add_child(ctrl)
	ctrl.center = ctrl.size * 0.5
	var vp := host.get_viewport()
	if vp != null:
		var cam := vp.get_camera_3d()
		if cam != null and not cam.is_position_behind(world_pos):
			var screen_pos := cam.unproject_position(world_pos)
			ctrl.center = screen_pos
	var tw := host.create_tween()
	layer.set_meta("sky_tw", tw)
	tw.bind_node(ctrl)
	tw.tween_method(ctrl.set_progress, 0.0, 1.0, duration)
	tw.tween_callback(layer.queue_free)


func set_progress(value: float) -> void:
	progress = clampf(value, 0.0, 1.0)
	queue_redraw()


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	resized.connect(func() -> void:
		if center == Vector2.ZERO:
			center = size * 0.5
	)


func _draw() -> void:
	var c := center
	if c == Vector2.ZERO:
		c = size * 0.5
	var fade := clampf(1.0 - progress / 0.85, 0.0, 1.0)
	for i in range(count):
		var ang := _rand(i + seed_value) * TAU
		var dist := 230.0 + _rand(i + seed_value + 1) * 300.0
		var length := 65.0 + _rand(i + seed_value + 2) * 165.0
		var dir := Vector2(cos(ang), sin(ang))
		var side := Vector2(-dir.y, dir.x)
		var base := c + dir * (dist + progress * 42.0)
		var start := base
		var end := base + dir * length * (0.65 + progress * 0.55)
		var col: Color = colors[i % colors.size()]
		col.a = fade * 0.72
		var w := 1.0 + _rand(i + seed_value + 3) * 1.8
		draw_line(start + side * w, end, col, w)
		if i % 3 == 0:
			draw_line(start - side * w * 0.7, end - side * w * 0.7, col, w * 0.6)


func _rand(seed_val: int) -> float:
	var n := sin(float(seed_val) * 127.1 + 19.3) * 43758.5453
	return n - floor(n)
