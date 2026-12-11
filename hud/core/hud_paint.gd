class_name HudPaint
extends RefCounted

## Shared drawing primitives for the three theme views. Everything is drawn in
## the 1600x900 design coordinate space; the view applies the fit transform.

const DESIGN := Vector2(1600.0, 900.0)
## Popups de evento (SMACK/PARRY/...) desenhados a 70% do tamanho original.
const EVENT_SCALE := 0.7
## Balões de evento removidos a pedido do criador. O estado de announce segue
## existindo para eventos/testes, mas nao e desenhado no HUD.
const EVENT_POPUPS_VISIBLE := false


static func fit_for(size: Vector2) -> Dictionary:
	var s := minf(size.x / DESIGN.x, size.y / DESIGN.y)
	if s <= 0.0:
		s = 1.0
	var logical_w := size.x / s
	var logical_h := size.y / s
	var content_h := DESIGN.y
	var vy := maxf(0.0, (logical_h - content_h) * 0.5)
	return {
		"scale": s,
		"lw": logical_w,
		"lh": logical_h,
		"vy": vy,
		"top": vy,
		"bottom": vy + content_h,
		"center_x": logical_w * 0.5,
		"center_y": vy + content_h * 0.5,
	}


static func base_transform(fit: Dictionary) -> void:
	var s: float = fit["scale"]
	# draw_set_transform is relative to the CanvasItem; the values are design px.
	pass


static func begin_base(ci: CanvasItem, fit: Dictionary) -> void:
	var s: float = fit["scale"]
	ci.draw_set_transform(Vector2.ZERO, 0.0, Vector2(s, s))


static func base_matrix(fit: Dictionary) -> Transform2D:
	var s: float = fit["scale"]
	return Transform2D(Vector2(s, 0.0), Vector2(0.0, s), Vector2.ZERO)


static func italic_matrix(group: Transform2D, center: Vector2, degrees: float = 12.0) -> Transform2D:
	var t := tan(deg_to_rad(degrees))
	var basis_x := group.x
	var basis_y := group.y - basis_x * t
	var origin := group.origin + basis_x * (t * center.y)
	return Transform2D(basis_x, basis_y, origin)


static func begin_group(ci: CanvasItem, fit: Dictionary, matrix: Transform2D) -> void:
	ci.draw_set_transform_matrix(matrix)


static func skew_matrix(fit: Dictionary, origin: Vector2, center: Vector2, degrees: float) -> Transform2D:
	var s: float = fit["scale"]
	var t := tan(deg_to_rad(degrees))
	var basis := Transform2D(Vector2(1.0, 0.0), Vector2(t, 1.0), Vector2.ZERO)
	var design_origin: Vector2 = origin + center - basis * center
	return Transform2D(basis.x * s, basis.y * s, design_origin * s)


static func rotate_matrix(fit: Dictionary, origin: Vector2, center: Vector2, degrees: float) -> Transform2D:
	var s: float = fit["scale"]
	var basis := Transform2D(deg_to_rad(degrees), Vector2.ZERO)
	var design_origin: Vector2 = origin + center - basis * center
	return Transform2D(basis.x * s, basis.y * s, design_origin * s)


## Encolhe o grupo desenhado (poligono + textos) ao redor do centro local do
## popup (0..w, 0..h), antes da rotacao/fit aplicada pelo matrix do grupo.
static func scale_matrix_around(matrix: Transform2D, local_center: Vector2, factor: float) -> Transform2D:
	if is_equal_approx(factor, 1.0):
		return matrix
	var scale_local := Transform2D(Vector2(factor, 0.0), Vector2(0.0, factor),
		local_center * (1.0 - factor))
	return matrix * scale_local


static func rect(ci: CanvasItem, x: float, y: float, w: float, h: float, color: Color) -> void:
	ci.draw_rect(Rect2(x, y, w, h), color, true)


static func rect_outline(ci: CanvasItem, x: float, y: float, w: float, h: float,
		color: Color, width: float = 1.0) -> void:
	ci.draw_rect(Rect2(x, y, w, h), color, false, width)


static func panel(ci: CanvasItem, x: float, y: float, w: float, h: float, fill: Color,
		border: Color, border_w: float, shadow: Color = Color.TRANSPARENT,
		shadow_offset: Vector2 = Vector2.ZERO) -> void:
	if shadow.a > 0.0:
		rect(ci, x + shadow_offset.x, y + shadow_offset.y, w, h, shadow)
	rect(ci, x, y, w, h, border)
	var iw := maxf(0.0, w - border_w * 2.0)
	var ih := maxf(0.0, h - border_w * 2.0)
	if iw > 0.0 and ih > 0.0:
		rect(ci, x + border_w, y + border_w, iw, ih, fill)


static func polygon(ci: CanvasItem, points: PackedVector2Array, color: Color) -> void:
	if points.size() >= 3:
		ci.draw_colored_polygon(points, color)


static func polygon_outline(ci: CanvasItem, points: PackedVector2Array, color: Color,
		width: float = 1.0) -> void:
	if points.size() >= 2:
		var closed := points.duplicate()
		closed.append(points[0])
		ci.draw_polyline(closed, color, width)


static func text_width(font: Font, text: String, size: int, spacing: float = 0.0) -> float:
	return HudFonts.variant(font, spacing).get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, size).x


static func text_height(font: Font, size: int) -> float:
	return font.get_height(size)


static func text(ci: CanvasItem, font: Font, value: String, x: float, top: float,
		size: int, line_height: float, color: Color,
		align: int = HORIZONTAL_ALIGNMENT_LEFT, spacing: float = 0.0,
		shadows: Array = [], outline_size: int = 0, outline_color: Color = Color.BLACK,
		alpha: float = 1.0, italic: bool = false, group: Transform2D = Transform2D.IDENTITY) -> float:
	if value.is_empty():
		return 0.0
	var variant := HudFonts.variant(font, spacing)
	var ascent := variant.get_ascent(size)
	var descent := variant.get_descent(size)
	var baseline := top + (line_height - (ascent + descent)) * 0.5 + ascent
	var width := variant.get_string_size(value, HORIZONTAL_ALIGNMENT_LEFT, -1, size).x
	var px := x
	if align == HORIZONTAL_ALIGNMENT_CENTER:
		px = x - width * 0.5
	elif align == HORIZONTAL_ALIGNMENT_RIGHT:
		px = x - width
	var pos := Vector2(px, baseline)
	var col := color
	col.a *= alpha
	if italic:
		var m2 := italic_matrix(group, Vector2(px + width * 0.5, baseline), 12.0)
		ci.draw_set_transform_matrix(m2)
	if outline_size > 0:
		for s in shadows:
			ci.draw_string_outline(variant, pos + s["offset"], value,
				HORIZONTAL_ALIGNMENT_LEFT, -1, size, outline_size, s["color"])
		ci.draw_string_outline(variant, pos, value, HORIZONTAL_ALIGNMENT_LEFT, -1, size,
			outline_size, outline_color)
	else:
		for s in shadows:
			var sc: Color = s["color"]
			sc.a *= alpha
			ci.draw_string(variant, pos + s["offset"], value, HORIZONTAL_ALIGNMENT_LEFT, -1, size, sc)
	ci.draw_string(variant, pos, value, HORIZONTAL_ALIGNMENT_LEFT, -1, size, col)
	if italic:
		ci.draw_set_transform_matrix(group)
	return width


static func text_shadow(offset: Vector2, color: Color) -> Dictionary:
	return {"offset": offset, "color": color}


static var _dot_cache: Dictionary = {}


static func dots(ci: CanvasItem, x: float, y: float, w: float, h: float,
		step: float, color: Color) -> void:
	var key := int(step)
	var tex: Texture2D = _dot_cache.get(key)
	if tex == null:
		var px := maxi(3, int(step))
		var img := Image.create(px, px, false, Image.FORMAT_RGBA8)
		img.fill(Color(1, 1, 1, 0))
		var c := px / 2
		for oy in range(-1, 2):
			for ox in range(-1, 2):
				var d := absi(ox) + absi(oy)
				if d == 0:
					img.set_pixel(c + ox, c + oy, Color.WHITE)
				elif d == 1:
					# Soft edge: a 1px-radius CSS radial dot, not a hard plus.
					img.set_pixel(c + ox, c + oy, Color(1, 1, 1, 0.5))
		tex = ImageTexture.create_from_image(img)
		_dot_cache[key] = tex
	ci.draw_texture_rect(tex, Rect2(x, y, w, h), true, color)


static func dotted_grid(ci: CanvasItem, x: float, y: float, w: float, h: float,
		step: float, radius: float, color: Color) -> void:
	dots(ci, x, y, w, h, step, color)


static func texture(ci: CanvasItem, tex: Texture2D, x: float, y: float, w: float, h: float,
		modulate: Color = Color.WHITE) -> void:
	if tex != null:
		ci.draw_texture_rect(tex, Rect2(x, y, w, h), false, modulate)


static func texture_fit(ci: CanvasItem, tex: Texture2D, x: float, y: float, w: float, h: float,
		modulate: Color = Color.WHITE) -> void:
	## SVG default preserveAspectRatio="xMidYMid meet": uniform scale, centered.
	if tex == null:
		return
	var src := tex.get_size()
	if src.x <= 0.0 or src.y <= 0.0:
		return
	var s := minf(w / src.x, h / src.y)
	var dw := src.x * s
	var dh := src.y * s
	ci.draw_texture_rect(tex, Rect2(x + (w - dw) * 0.5, y + (h - dh) * 0.5, dw, dh), false, modulate)


static func kd_points(x: float, y: float, w: float, h: float) -> PackedVector2Array:
	return PackedVector2Array([
		Vector2(x, y), Vector2(x + w, y), Vector2(x + w, y + h), Vector2(x, y + h)
	])


static func color_with_alpha(c: Color, alpha: float) -> Color:
	return Color(c.r, c.g, c.b, c.a * alpha)


static func grayscale(c: Color, amount: float = 0.75) -> Color:
	var lum := 0.2126 * c.r + 0.7152 * c.g + 0.0722 * c.b
	return c.lerp(Color(lum, lum, lum, c.a), amount)


static func ko_color(c: Color) -> Color:
	var g := grayscale(c, 0.75)
	return Color(g.r, g.g, g.b, c.a * 0.57)


static func ko_modulate() -> Color:
	return Color(1.0, 1.0, 1.0, 0.57)


static func step_pulse(seconds: float, period: float = 1.0, low: float = 0.75) -> float:
	var phase := fmod(seconds, period) / period
	return low if phase >= 0.5 else 1.0


static func ease_css(t: float, curve: Array = []) -> float:
	## CSS cubic-bezier() used by the approved 300 ms HP bar.
	var x := clampf(t, 0.0, 1.0)
	var x1 := 0.25
	var y1 := 0.1
	var x2 := 0.25
	var y2 := 1.0
	if curve.size() >= 4:
		x1 = float(curve[0])
		y1 = float(curve[1])
		x2 = float(curve[2])
		y2 = float(curve[3])
	var u := x
	for _i in range(8):
		var one := 1.0 - u
		var px := 3.0 * one * one * u * x1 + 3.0 * one * u * u * x2 + u * u * u
		var dx := 3.0 * one * one * x1 + 6.0 * one * u * (x2 - x1) + 3.0 * u * u * (1.0 - x2)
		if absf(dx) < 0.000001:
			break
		u = clampf(u - (px - x) / dx, 0.0, 1.0)
	var one2 := 1.0 - u
	return 3.0 * one2 * one2 * u * y1 + 3.0 * one2 * u * u * y2 + u * u * u
