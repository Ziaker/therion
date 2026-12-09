class_name VfxNoise
extends RefCounted

static var _cache: Dictionary = {}

static func seamless_noise(size: int = 256, freq: float = 0.025, octaves: int = 4, seed_val: int = 1337) -> ImageTexture:
	var key := "%d_%.4f_%d_%d" % [size, freq, octaves, seed_val]
	if _cache.has(key):
		return _cache[key]

	var fn := FastNoiseLite.new()
	fn.noise_type = FastNoiseLite.TYPE_SIMPLEX_SMOOTH
	fn.fractal_type = FastNoiseLite.FRACTAL_FBM
	fn.frequency = freq
	fn.fractal_octaves = octaves
	fn.seed = seed_val

	var img := fn.get_seamless_image(size, size)
	img.generate_mipmaps()
	var tex := ImageTexture.create_from_image(img)
	_cache[key] = tex
	return tex
