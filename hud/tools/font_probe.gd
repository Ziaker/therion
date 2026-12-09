extends SceneTree

## Prints resolved system fonts and metrics used by the HUD profiles.
## Run: godot --headless --path game --script res://hud/tools/font_probe.gd


func _init() -> void:
	print("GODOT ", Engine.get_version_info())
	for family in ["Arial Black", "Arial", "Consolas", "Segoe UI", "Courier New"]:
		var p := OS.get_system_font_path(family, 400, 100, false)
		print("FONT_PATH family='%s' path='%s'" % [family, p])
	var display := SystemFont.new()
	display.font_names = PackedStringArray(["Arial Black", "Arial"])
	display.font_weight = 400
	var mono := SystemFont.new()
	mono.font_names = PackedStringArray(["Consolas", "Courier New"])
	mono.font_weight = 400
	for spec in [
		[display, 62, "2:18", -5.0],
		[display, 57, "2:18", -4.0],
		[display, 56, "2:18", 0.0],
		[display, 23, "84", -1.0],
		[display, 24, "100", -1.0],
		[display, 22, "100", -1.0],
		[display, 14, "INTERNO 01", 0.2],
		[display, 19, "SEU TIME", 1.5],
		[display, 31, "INTERNO 01", -1.5],
		[display, 33, "ARREMESSE!", -1.5],
		[display, 68, "CATCH!", -5.0],
		[mono, 13, "LMB ataque · Q passe", 0.0],
		[mono, 12, "ESPECIAL · 2/4", 0.7],
		[mono, 12, "1P · 84 / 100 HP", 1.0],
		[mono, 15, "BOLA NA MÃO", 1.5],
		[mono, 13, "3 / 3", 0.0],
	]:
		var f: Font = spec[0]
		var size: int = spec[1]
		var text: String = spec[2]
		var spacing: float = spec[3]
		var fv := FontVariation.new()
		fv.base_font = f
		fv.spacing_glyph = int(round(spacing))
		var s := fv.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, size)
		print("METRIC '%s' size=%d spacing=%.1f w=%.2f h=%.2f ascent=%.2f descent=%.2f" % [
			text, size, spacing, s.x, s.y, fv.get_ascent(size), fv.get_descent(size)
		])
	quit()
