extends SceneTree


func _init() -> void:
	var families := OS.get_system_fonts()
	print("SYSTEM_FONT_COUNT ", families.size())
	for family in families:
		if family.to_lower().contains("arial") or family.to_lower().contains("black") or family.to_lower().contains("consol"):
			print("SYSTEM_FAMILY '", family, "'")
	for weight in [400, 700, 900, 1000]:
		for name in ["Arial Black", "Arial"]:
			print("PATH name='%s' weight=%d -> '%s'" % [name, weight, OS.get_system_font_path(name, weight, 100, false)])
	for spec in [
		["SF Arial Black", SystemFont.new()],
		["SF Arial", SystemFont.new()],
		["FILE ariblk", null],
		["FILE arial", null],
		["FILE consola", null],
	]:
		var label: String = spec[0]
		var f: Font = spec[1]
		if f == null:
			var ff := FontFile.new()
			var path := ""
			if label.ends_with("ariblk"):
				path = "C:/Windows/Fonts/ariblk.ttf"
			elif label.ends_with("arial"):
				path = "C:/Windows/Fonts/arial.ttf"
			else:
				path = "C:/Windows/Fonts/consola.ttf"
			var err := ff.load_dynamic_font(path)
			print(label, " load_err=", err, " name='", ff.get_font_name(), "' style='", ff.get_font_style_name(), "' weight=", ff.get_font_weight())
			f = ff
		else:
			var sf := f as SystemFont
			if label.contains("Arial Black"):
				sf.font_names = PackedStringArray(["Arial Black"])
			else:
				sf.font_names = PackedStringArray(["Arial"])
			print(label, " name='", sf.get_font_name(), "' style='", sf.get_font_style_name(), "' weight=", sf.get_font_weight())
		for text in ["INTERNO 01", "ARREMESSE!", "CATCH!", "2:18", "SEU TIME"]:
			print("  '%s' w14=%.1f w33=%.1f w68=%.1f" % [
				text,
				f.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, 14).x,
				f.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, 33).x,
				f.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, 68).x,
			])
	quit()
