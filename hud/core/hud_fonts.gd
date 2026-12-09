class_name HudFonts
extends RefCounted

## Resolves the same font families the browser used and caches every variant.
## No font file is shipped with the project: system fonts are loaded at runtime.

static var _base_cache: Dictionary = {}
static var _variant_cache: Dictionary = {}
static var _report: Dictionary = {}


static func resolve(names: PackedStringArray, weight: int = 400) -> Font:
	var key := "%s|%d" % [",".join(names), weight]
	if _base_cache.has(key):
		return _base_cache[key]

	var path := ""
	for candidate_weight in [weight, 700, 400]:
		for family in names:
			path = OS.get_system_font_path(family, candidate_weight, 100, false)
			if path != "":
				break
		if path != "":
			break

	var font: Font
	if path != "":
		var file := FontFile.new()
		var err := file.load_dynamic_font(path)
		if err == OK:
			file.subpixel_positioning = TextServer.SUBPIXEL_POSITIONING_AUTO
			file.hinting = TextServer.HINTING_NONE
			file.antialiasing = TextServer.FONT_ANTIALIASING_GRAY
			font = file
	_report[key] = path
	if font == null:
		var system := SystemFont.new()
		system.font_names = names
		system.font_weight = weight
		system.subpixel_positioning = TextServer.SUBPIXEL_POSITIONING_AUTO
		font = system
	_base_cache[key] = font
	print("HUD_FONT names='%s' weight=%d resolved='%s' family='%s'" % [
		",".join(names), weight, path, font.get_font_name()
	])
	return font


static func display(profile: HudThemeProfile) -> Font:
	return resolve(profile.font_names("display"), profile.font_weight("display", 900))


static func mono(profile: HudThemeProfile) -> Font:
	return resolve(profile.font_names("mono"), profile.font_weight("mono", 400))


static func mono_bold(profile: HudThemeProfile) -> Font:
	return resolve(profile.font_names("mono"), profile.font_weight("mono_bold", 700))


static func variant(font: Font, spacing: float) -> FontVariation:
	var glyph_spacing := roundi(spacing)
	var key := "%d|%d" % [font.get_instance_id(), glyph_spacing]
	if _variant_cache.has(key):
		return _variant_cache[key]
	var fv := FontVariation.new()
	fv.base_font = font
	fv.spacing_glyph = glyph_spacing
	fv.spacing_space = 0
	_variant_cache[key] = fv
	return fv


static func measure(font: Font, text: String, size: int, spacing: float = 0.0) -> Vector2:
	return variant(font, spacing).get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, size)


static func text_width(font: Font, text: String, size: int, spacing: float = 0.0) -> float:
	return measure(font, text, size, spacing).x


static func line_height(font: Font, size: int) -> float:
	return float(font.get_height(size))


static func resolved_report() -> Dictionary:
	return _report.duplicate(true)
