class_name SfxBank
extends Node

## Banco de efeitos sonoros sintetizados (fallback quando GameAudio nao possui o som),
## com pool de AudioStreamPlayer por efeito para nao cortar sons simultaneos.

const SFX_POOL_SIZE := 4

var _pools: Dictionary = {}
var _idx: Dictionary = {}


func build_defaults() -> void:
	if not _pools.is_empty():
		return
	_add_sfx("throw", 0.14, func(t: float) -> float:
		return (sin(TAU * (700.0 - 400.0 * t) * t) * 0.2 + randf_range(-1, 1) * 0.12) * exp(-t * 24.0)
	)
	_add_sfx("hit", 0.22, func(t: float) -> float:
		return (sin(TAU * 105.0 * t) * 0.5 + randf_range(-1, 1) * 0.25) * exp(-t * 18.0)
	)
	_add_sfx("bounce", 0.16, func(t: float) -> float:
		var thump := sin(TAU * (118.0 - 50.0 * t) * t) * 0.42
		var noise := randf_range(-1, 1) * 0.16 * exp(-t * 55.0)
		return (thump + noise) * exp(-t * 24.0)
	)
	_add_sfx("catch", 0.12, func(t: float) -> float:
		return (sin(TAU * 560.0 * t) * 0.22 + sin(TAU * 840.0 * t) * 0.12) * exp(-t * 25.0)
	)
	_add_sfx("pass", 0.1, func(t: float) -> float:
		return sin(TAU * 420.0 * t) * 0.16 * exp(-t * 22.0)
	)
	_add_sfx("pickup", 0.1, func(t: float) -> float:
		return sin(TAU * 720.0 * t) * 0.16 * exp(-t * 28.0)
	)
	_add_sfx("special", 0.55, func(t: float) -> float:
		var env := exp(-t * 4.0)
		return (sin(TAU * (220.0 + 660.0 * t) * t) * 0.3 + randf_range(-1, 1) * 0.06) * env
	)
	_add_sfx("start", 0.3, func(t: float) -> float:
		return sin(TAU * (440.0 + 380.0 * t) * t) * 0.2 * minf(t * 30.0, 1.0) * exp(-t * 6.0)
	)
	_add_sfx("win", 0.5, func(t: float) -> float:
		var notes: Array[float] = [523.25, 659.25, 783.99, 1046.5]
		var idx := mini(int(t / 0.12), notes.size() - 1)
		return sin(TAU * notes[idx] * t) * 0.2 * exp(-t * 5.0)
	)
	_add_sfx("lose", 0.5, func(t: float) -> float:
		var notes: Array[float] = [392.0, 329.63, 261.63, 196.0]
		var idx := mini(int(t / 0.13), notes.size() - 1)
		return sin(TAU * notes[idx] * t) * 0.2 * exp(-t * 5.0)
	)
	_add_sfx("dodge", 0.16, func(t: float) -> float:
		var air := randf_range(-1, 1) * 0.26 * sin(minf(t / 0.16, 1.0) * PI)
		var sweep := sin(TAU * (320.0 + 480.0 * t) * t) * 0.14 * exp(-t * 16.0)
		return air + sweep
	)
	_add_sfx("parry", 0.24, func(t: float) -> float:
		var clang := (sin(TAU * 980.0 * t) * 0.28 + sin(TAU * 1470.0 * t) * 0.20 + sin(TAU * 2210.0 * t) * 0.12) * exp(-t * 18.0)
		var punch := sin(TAU * (150.0 - 90.0 * t) * t) * 0.45 * exp(-t * 24.0)
		return clang + punch
	)
	_add_sfx("volley", 0.18, func(t: float) -> float:
		var snap := (sin(TAU * (1100.0 - 750.0 * t) * t) * 0.28 + randf_range(-1, 1) * 0.22 * exp(-t * 45.0)) * exp(-t * 22.0)
		var sub := sin(TAU * (180.0 - 110.0 * t) * t) * 0.36 * exp(-t * 20.0)
		return snap + sub
	)
	_add_sfx("power_throw", 0.26, func(t: float) -> float:
		var boom := sin(TAU * (165.0 - 115.0 * t) * t) * 0.52 * exp(-t * 14.0)
		var whoosh := (sin(TAU * (520.0 - 320.0 * t) * t) * 0.22 + randf_range(-1, 1) * 0.20) * exp(-t * 18.0)
		return boom + whoosh
	)
	_add_sfx("feint", 0.09, func(t: float) -> float:
		return sin(TAU * (640.0 - 280.0 * t) * t) * 0.22 * exp(-t * 36.0)
	)
	_add_sfx("ko", 0.48, func(t: float) -> float:
		var sub_drop := sin(TAU * (135.0 * exp(-t * 3.8)) * t) * 0.58 * exp(-t * 5.2)
		var crack := randf_range(-1, 1) * 0.35 * exp(-t * 38.0)
		return sub_drop + crack
	)


func _add_sfx(sfx_name: String, duration: float, gen: Callable) -> void:
	var rate := 22050
	var count := int(duration * rate)
	var bytes := PackedByteArray()
	bytes.resize(count * 2)
	for i in range(count):
		var t := float(i) / float(rate)
		var s: float = clampf(gen.call(t), -0.95, 0.95)
		bytes.encode_s16(i * 2, int(s * 32767.0))
	var stream := AudioStreamWAV.new()
	stream.format = AudioStreamWAV.FORMAT_16_BITS
	stream.mix_rate = rate
	stream.stereo = false
	stream.data = bytes
	var pool: Array[AudioStreamPlayer] = []
	for _k in range(SFX_POOL_SIZE):
		var player := AudioStreamPlayer.new()
		player.stream = stream
		player.volume_db = -10.0
		add_child(player)
		pool.append(player)
	_pools[sfx_name] = pool
	_idx[sfx_name] = 0


func play(sfx_name: String, pitch: float = -1.0, pos = null, game_audio: Node = null) -> void:
	if game_audio != null:
		if sfx_name == "hit":
			var tier := 1
			if pitch > 1.0:
				tier = 0
			elif pitch >= 0.0 and pitch < 0.8:
				tier = 3
			elif pitch >= 0.0 and pitch < 0.9:
				tier = 2
			game_audio.play_hit(tier, pos)
			return
		if game_audio.has_sound(sfx_name):
			if sfx_name in ["catch", "parry", "special", "volley"]:
				game_audio.crowd_excite(0.22)
			game_audio.play(sfx_name, 1.0 if pitch < 0.0 else pitch, pos)
			return
	if not _pools.has(sfx_name):
		return
	var pool: Array = _pools[sfx_name]
	var i: int = _idx[sfx_name]
	var p: AudioStreamPlayer = pool[i]
	_idx[sfx_name] = (i + 1) % pool.size()
	if p:
		if pitch >= 0.0:
			p.pitch_scale = pitch
		else:
			p.pitch_scale = randf_range(0.96, 1.05) if sfx_name in ["throw", "hit", "pickup", "pass"] else 1.0
		p.play()
