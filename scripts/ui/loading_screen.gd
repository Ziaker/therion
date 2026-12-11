extends Control
## Tela de carregamento animada (aquecimento de efeitos). Desenhada por codigo, sem assets.
## Estilo "faixa de HQ" (escolhido pelo criador). set_progress(0..1) alimenta a barra. Usa tempo real (ignora Engine.time_scale).

const YELLOW := Color(1.0, 0.82, 0.22)
const TEAL := Color(0.22, 0.84, 0.74)
const CREAM := Color(0.96, 0.92, 0.80)
const INK := Color(0.03, 0.04, 0.05)
const BG := Color(0.04, 0.06, 0.08)

var progress := 0.0
var _shown := 0.0
var _font: Font


func _ready() -> void:
	set_anchors_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	var f := SystemFont.new()
	f.font_names = PackedStringArray(["Arial Black", "Arial", "Noto Sans Display", "DejaVu Sans"])
	f.font_weight = 900
	_font = f


func set_progress(p: float) -> void:
	progress = clampf(p, 0.0, 1.0)


var _clock := 0.0


func _t() -> float:
	return _clock


func _process(delta: float) -> void:
	_clock += delta / maxf(Engine.time_scale, 0.001) # tempo "real": nao acelera com o aquecimento em 2x
	var vs := get_viewport_rect().size
	if size != vs:
		position = Vector2.ZERO
		size = vs
	# a barra alcanca o valor real sem pular
	_shown = move_toward(_shown, progress, maxf(delta, 0.016) * 1.4)
	queue_redraw()


func _draw() -> void:
	var sz := size
	draw_rect(Rect2(Vector2.ZERO, sz), BG)
	_draw_comic(sz)


# ---------------------------------------------------------------- helpers

func _text(pos: Vector2, s: String, px: int, col: Color, outline: float = 0.0, align := HORIZONTAL_ALIGNMENT_CENTER, width := -1.0) -> void:
	if outline > 0.0:
		for o in [Vector2(-1, -1), Vector2(1, -1), Vector2(-1, 1), Vector2(1, 1), Vector2(0, 2), Vector2(0, -2), Vector2(2, 0), Vector2(-2, 0)]:
			draw_string(_font, pos + o * outline, s, align, width, px, INK)
	draw_string(_font, pos, s, align, width, px, col)


func _dots() -> String:
	return ".".repeat(int(_t() * 2.5) % 4)


func _segments_bar(rect: Rect2, segs: int, fill: Color) -> void:
	draw_rect(rect.grow(4), INK)
	var gap := 4.0
	var w := (rect.size.x - gap * float(segs - 1)) / float(segs)
	var lit := _shown * float(segs)
	for i in range(segs):
		var r := Rect2(rect.position.x + float(i) * (w + gap), rect.position.y, w, rect.size.y)
		draw_rect(r, Color(1, 1, 1, 0.08))
		var a := clampf(lit - float(i), 0.0, 1.0)
		if a > 0.0:
			draw_rect(Rect2(r.position, Vector2(r.size.x * a, r.size.y)), fill)


# ---------------------------------------------------------------- 1: faixa de HQ

func _draw_comic(sz: Vector2) -> void:
	var t := _t()
	# listras diagonais deslizando
	var step := sz.x * 0.11
	var off := fmod(t * 90.0, step * 2.0)
	for i in range(-4, 24):
		var x := float(i) * step * 2.0 + off - step * 2.0
		var pts := PackedVector2Array([Vector2(x, 0), Vector2(x + step, 0), Vector2(x + step - sz.y * 0.45, sz.y), Vector2(x - sz.y * 0.45, sz.y)])
		draw_colored_polygon(pts, Color(0.07, 0.17, 0.18))
	# retícula de pontos
	var dstep := 26.0
	for iy in range(0, int(sz.y / dstep) + 1):
		for ix in range(0, int(sz.x / dstep) + 1):
			var p := Vector2(float(ix) * dstep + (dstep * 0.5 if iy % 2 == 1 else 0.0), float(iy) * dstep)
			var d := clampf(1.0 - (p.y / sz.y), 0.0, 1.0)
			draw_circle(p, 1.0 + 3.0 * d * d, Color(TEAL, 0.10))
	# etiqueta amarela inclinada
	var cx := sz.x * 0.5
	var cy := sz.y * 0.46
	var w := sz.x * 0.56
	var hh := sz.y * 0.20
	var bob := sin(t * 2.4) * 5.0
	var sk := 40.0
	var tag := PackedVector2Array([Vector2(cx - w * 0.5 + sk, cy - hh * 0.5 + bob), Vector2(cx + w * 0.5 + sk, cy - hh * 0.5 + bob), Vector2(cx + w * 0.5 - sk, cy + hh * 0.5 + bob), Vector2(cx - w * 0.5 - sk, cy + hh * 0.5 + bob)])
	var shadow := PackedVector2Array()
	for p in tag:
		shadow.append(p + Vector2(14, 14))
	draw_colored_polygon(shadow, INK)
	var border := PackedVector2Array()
	for p in tag:
		border.append(p + (p - Vector2(cx, cy + bob)).normalized() * 6.0)
	draw_colored_polygon(border, INK)
	draw_colored_polygon(tag, YELLOW)
	_text(Vector2(cx - w * 0.5, cy + bob + hh * 0.20), "CARREGANDO" + _dots(), int(hh * 0.62), INK, 0.0, HORIZONTAL_ALIGNMENT_CENTER, w)
	# faixa de subtitulo
	_text(Vector2(0, cy + hh * 0.95 + bob), "PREPARANDO EFEITOS", int(sz.y * 0.035), CREAM, 2.0, HORIZONTAL_ALIGNMENT_CENTER, sz.x)
	# barra segmentada inclinada
	_segments_bar(Rect2(sz.x * 0.22, sz.y * 0.80, sz.x * 0.56, sz.y * 0.035), 24, TEAL)
	# raios de velocidade nos cantos
	for i in range(6):
		var k := fmod(t * 1.3 + float(i) * 0.17, 1.0)
		var y := sz.y * (0.12 + 0.76 * fmod(float(i) * 0.37, 1.0))
		var x0 := sz.x * (1.1 - k * 1.3)
		draw_line(Vector2(x0, y), Vector2(x0 + sz.x * 0.18, y), Color(CREAM, 0.22 * (1.0 - k)), 3.0)
