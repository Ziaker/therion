extends CanvasLayer
## Telemetria de movimento (F4): mostra, ao vivo, os numeros das regras de movimento do personagem
## controlado (velocidade, chao/ar, controle aereo, embalo do sprint, origem do sprint, invasao).
## So texto; desligada por padrao. Serve para o criador testar B, C, D e E jogando.

var game: Node = null
var _label: Label
var _bg: ColorRect

func _ready() -> void:
	layer = 90
	visible = false
	_bg = ColorRect.new()
	_bg.color = Color(0, 0, 0, 0.6)
	_bg.position = Vector2(12, 160)
	_bg.size = Vector2(430, 150)
	_bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_bg)
	_label = Label.new()
	_label.position = Vector2(22, 166)
	_label.add_theme_font_size_override("font_size", 14)
	_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_label)

func toggle() -> void:
	visible = not visible

func _process(_delta: float) -> void:
	if not visible or game == null or not is_instance_valid(game):
		return
	var h = game.get("human")
	if h == null or not is_instance_valid(h):
		_label.text = "sem personagem controlado"
		return
	var v: Vector3 = h.velocity
	var flat := Vector2(v.x, v.z).length()
	var src := "-"
	if h.sprinting:
		var dt: StringName = h.get("_dt_run_action") if h.get("_dt_run_action") != null else &""
		src = "dois toques (%s)" % String(dt) if dt != &"" else ("Shift/controle" if Input.is_key_pressed(KEY_SHIFT) else "outro (IA/esquiva/debug)")
	var crossed: bool = h.has_method("_is_crossed_center") and bool(h.call("_is_crossed_center"))
	_label.text = "TELEMETRIA DE MOVIMENTO (F4)\nvel. horizontal %.2f m/s   vertical %.2f m/s   %s\ncorrendo: %s   origem: %s\nembalo do sprint: %.0f%%   sprint base %.2f m/s\ncontrole no ar: %.0f%% do ACCEL (AGI %d)\ninvadindo o campo rival: %s   x = %.2f\nknockback: %.2f m/s" % [
		flat, v.y, "NO CHAO" if h.is_on_floor() else "NO AR",
		"sim" if h.sprinting else "nao", src,
		float(h.get("_sprint_bonus")) * 100.0, h.stat_sprint_speed(),
		h.stat_air_control() * 100.0, h.stats_effective().z,
		"sim" if crossed else "nao", h.global_position.x,
		(h.get("_knockback_vel") as Vector3).length()]
