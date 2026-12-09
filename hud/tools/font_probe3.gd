extends SceneTree


func _make(path: String, subpixel: int, hinting: int) -> FontFile:
	var f := FontFile.new()
	var err := f.load_dynamic_font(path)
	assert(err == OK)
	f.subpixel_positioning = subpixel
	f.hinting = hinting
	return f


func _report(label: String, f: Font, size: int, text: String, spacing: int) -> void:
	var fv := FontVariation.new()
	fv.base_font = f
	fv.spacing_glyph = spacing
	var s := fv.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, size)
	print("%-28s size=%2d sp=%2d w=%7.2f" % [label + " '" + text + "'", size, spacing, s.x])


func _init() -> void:
	var specs := [
		["subpixel_auto", TextServer.SUBPIXEL_POSITIONING_AUTO, TextServer.HINTING_NONE],
		["subpixel_quarter", TextServer.SUBPIXEL_POSITIONING_ONE_QUARTER, TextServer.HINTING_NONE],
		["subpixel_disabled", TextServer.SUBPIXEL_POSITIONING_DISABLED, TextServer.HINTING_NONE],
		["subpixel_auto_hintlight", TextServer.SUBPIXEL_POSITIONING_AUTO, TextServer.HINTING_LIGHT],
	]
	for spec in specs:
		var f := _make("C:/Windows/Fonts/ariblk.ttf", spec[1], spec[2])
		print("--- ", spec[0], " hinting=", spec[2])
		for t in ["INTERNO 01", "ARREMESSE!", "CATCH!", "SMACK!", "SEU TIME", "2:18"]:
			for size in [14, 19, 33, 62, 68]:
				_report("ariblk", f, size, t, 0)
	quit()
