extends SceneTree


func _init() -> void:
	var f := FontFile.new()
	f.load_dynamic_font("C:/Windows/Fonts/ariblk.ttf")
	f.subpixel_positioning = TextServer.SUBPIXEL_POSITIONING_AUTO
	f.hinting = TextServer.HINTING_NONE
	for spec in [
		[33, "ARREMESSE!", -1.5],
		[68, "CATCH!", -5.0],
		[62, "2:18", -5.0],
		[14, "INTERNO 01", 0.2],
		[19, "SEU TIME", 1.5],
		[31, "INTERNO 01", -1.5],
	]:
		var size: int = spec[0]
		var text: String = spec[1]
		var ls: float = spec[2]
		var sum := 0.0
		for i in text.length():
			sum += f.get_char_size(text.unicode_at(i), size).x
		var whole := f.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, size).x
		print("'%s' size=%d whole=%.2f sum=%.2f sum+ls=%.2f target_spacing=%.1f" % [text, size, whole, sum, sum + ls * text.length(), ls])
	quit()
