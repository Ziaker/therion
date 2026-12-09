class_name HudPortraits
extends RefCounted

## The six provisional portraits are the exact SVGs from the approved HTML,
## rasterized once at 320x320 by the same browser engine and cached as textures.
## Rendered portraits from the character engine are deliberately not required.

const BASE := "res://hud/assets/portraits/"

static var _color_cache: Dictionary = {}
static var _gray_cache: Dictionary = {}
static var _missing: Dictionary = {}


static func texture(team: int, index: int) -> Texture2D:
	var key := _key(team, index)
	if _color_cache.has(key):
		return _color_cache[key]
	var png_path := BASE + key + ".png"
	var tex: Texture2D = null
	if ResourceLoader.exists(png_path):
		tex = load(png_path) as Texture2D
	if tex == null:
		var svg_path := BASE + key + ".svg"
		if ResourceLoader.exists(svg_path):
			tex = load(svg_path) as Texture2D
	if tex == null:
		if not _missing.has(key):
			_missing[key] = true
			push_warning("HudPortraits: missing portrait " + key)
		return null
	_color_cache[key] = tex
	return tex


static func gray_texture(team: int, index: int) -> Texture2D:
	var key := _key(team, index)
	if _gray_cache.has(key):
		return _gray_cache[key]
	var ko_path := BASE + key + "_ko.png"
	if ResourceLoader.exists(ko_path):
		var cached := load(ko_path) as Texture2D
		if cached != null:
			_gray_cache[key] = cached
			return cached
	var source := texture(team, index)
	if source == null:
		return null
	var image := source.get_image()
	if image == null or image.is_empty():
		return source
	image = image.duplicate()
	image.convert(Image.FORMAT_RGBA8)
	for y in range(image.get_height()):
		for x in range(image.get_width()):
			var c := image.get_pixel(x, y)
			var lum := 0.2126 * c.r + 0.7152 * c.g + 0.0722 * c.b
			var gray := Color(lum, lum, lum, c.a)
			image.set_pixel(x, y, c.lerp(gray, 0.75))
	var tex := ImageTexture.create_from_image(image)
	_gray_cache[key] = tex
	return tex


static func _key(team: int, index: int) -> String:
	var side := "ally" if team == 0 else "enemy"
	return "%s_%d" % [side, clampi(index, 0, 2) + 1]


static func clear_cache() -> void:
	_color_cache.clear()
	_gray_cache.clear()
	_missing.clear()
