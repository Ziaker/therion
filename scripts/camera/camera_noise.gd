extends RefCounted
## Deterministic value noise for camera shake.
## No global RNG: the same seed and sample time always produce the same value.

const DEFAULT_SEED := 0x51A7C0DE

var seed_value := DEFAULT_SEED

var _seed := DEFAULT_SEED


func _init(p_seed: int = DEFAULT_SEED) -> void:
	configure(p_seed)


func configure(value: int) -> void:
	seed_value = value
	_seed = value & 0xFFFFFFFF


## Smooth 1D value noise in [-1, 1].
func value_at(time: float, channel: int = 0) -> float:
	if not is_finite(time):
		return 0.0
	var base: float = floor(time)
	var i: int = int(base)
	var f: float = time - base
	var a: float = _lattice(i, channel)
	var b: float = _lattice(i + 1, channel)
	var s: float = f * f * (3.0 - 2.0 * f)
	return lerpf(a, b, s)


## Three decorrelated noise channels multiplied by amplitude.
func vector_at(time: float, amplitude: float) -> Vector3:
	if amplitude == 0.0:
		return Vector3.ZERO
	return Vector3(
		value_at(time, 0),
		value_at(time, 1),
		value_at(time, 2)
	) * amplitude


func _lattice(index: int, channel: int) -> float:
	var h := _hash(index, channel)
	var v := float(h & 0xFFFF) / 65535.0
	return v * 2.0 - 1.0


func _hash(index: int, channel: int) -> int:
	var x := (index * 2654435761 + channel * 40503 + _seed) & 0xFFFFFFFF
	x = (x ^ (x >> 16)) & 0xFFFFFFFF
	x = (x * 0x45D9F3B) & 0xFFFFFFFF
	x = (x ^ (x >> 16)) & 0xFFFFFFFF
	x = (x * 0x45D9F3B) & 0xFFFFFFFF
	x = (x ^ (x >> 16)) & 0xFFFFFFFF
	return x
