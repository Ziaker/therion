extends RefCounted
## Trilhas procedurais em loop (uma por mapa). Sintetizador simples: baixo quadrado,
## arpejo triangular, bumbo e chimbal. Sem arquivos de audio.

const RATE := 22050

## Cada estilo: bpm, nota raiz (MIDI), escala (semitons), progressao (graus por compasso),
## padrao de arpejo (indices de escala), baixo/bumbo/chimbal (16 passos).
const STYLES := {
	"quarry": {
		"bpm": 92.0, "root": 45, "scale": [0, 3, 5, 7, 10], "prog": [0, 0, 3, 4],
		"arp": [0, 2, 4, 2, 1, 3, 4, 3], "bass": [1, 0, 0, 1, 0, 0, 1, 0, 1, 0, 0, 1, 0, 1, 0, 0],
		"kick": [1, 0, 0, 0, 0, 0, 1, 0, 1, 0, 0, 0, 0, 0, 0, 0], "hat": [0, 0, 1, 0, 0, 0, 1, 0, 0, 0, 1, 0, 0, 1, 1, 0],
		"wave": 0.0,
	},
	"forge": {
		"bpm": 118.0, "root": 48, "scale": [0, 2, 4, 7, 9], "prog": [0, 3, 4, 3],
		"arp": [0, 1, 2, 4, 2, 1, 3, 2], "bass": [1, 0, 1, 0, 0, 1, 0, 1, 1, 0, 1, 0, 0, 1, 0, 0],
		"kick": [1, 0, 0, 0, 1, 0, 0, 0, 1, 0, 0, 0, 1, 0, 0, 1], "hat": [0, 1, 0, 1, 0, 1, 0, 1, 0, 1, 0, 1, 0, 1, 0, 1],
		"wave": 0.5,
	},
	"neon": {
		"bpm": 108.0, "root": 43, "scale": [0, 2, 3, 7, 8], "prog": [0, 4, 3, 0],
		"arp": [0, 2, 1, 3, 4, 3, 2, 1], "bass": [1, 0, 0, 1, 1, 0, 0, 1, 1, 0, 0, 1, 0, 0, 1, 0],
		"kick": [1, 0, 0, 0, 0, 0, 1, 0, 0, 0, 1, 0, 0, 0, 0, 0], "hat": [0, 0, 1, 0, 0, 1, 0, 0, 0, 0, 1, 0, 0, 1, 0, 1],
		"wave": 1.0,
	},
}


static func _hz(midi: float) -> float:
	return 440.0 * pow(2.0, (midi - 69.0) / 12.0)


static func build(style_id: String) -> AudioStreamWAV:
	var st: Dictionary = STYLES.get(style_id, STYLES["quarry"])
	var bpm: float = st.bpm
	var step_len := 60.0 / bpm / 4.0           # semicolcheia
	var bars: int = (st.prog as Array).size()
	var steps := bars * 16
	var total := int(float(steps) * step_len * RATE)
	var buf := PackedFloat32Array()
	buf.resize(total)
	var scale: Array = st.scale
	var rng := RandomNumberGenerator.new()
	rng.seed = 4242
	for s in range(steps):
		var bar := s / 16
		var k := s % 16
		var start := int(float(s) * step_len * RATE)
		var len_s := int(step_len * RATE)
		var degree: int = (st.prog as Array)[bar]
		var root_midi: float = float(st.root) + float(scale[degree % scale.size()])
		# baixo (onda quadrada macia)
		if int((st.bass as Array)[k]) == 1:
			_voice(buf, start, int(len_s * 1.7), _hz(root_midi - 12.0), 0.13, 1, 7.0, float(st.wave))
		# arpejo (triangular), 2 notas por passo-par
		if k % 2 == 0:
			var ai: int = int((st.arp as Array)[(k / 2) % 8])
			var note: float = float(st.root) + 12.0 + float(scale[(ai + degree) % scale.size()])
			_voice(buf, start, int(len_s * 2.4), _hz(note), 0.075, 2, 9.0, float(st.wave))
		# bumbo
		if int((st.kick as Array)[k]) == 1:
			_kick(buf, start, int(len_s * 1.6), 0.30)
		# chimbal
		if int((st.hat as Array)[k]) == 1:
			_hat(buf, start, int(len_s * 0.6), 0.05, rng)
	# normaliza + fade de emenda
	var peak := 0.01
	for i in range(total):
		peak = maxf(peak, absf(buf[i]))
	var gain := 0.8 / peak
	var bytes := PackedByteArray()
	bytes.resize(total * 2)
	for i in range(total):
		var edge := minf(1.0, minf(float(i) / 400.0, float(total - 1 - i) / 400.0))
		bytes.encode_s16(i * 2, int(clampf(buf[i] * gain * edge, -0.95, 0.95) * 32767.0))
	var out := AudioStreamWAV.new()
	out.format = AudioStreamWAV.FORMAT_16_BITS
	out.mix_rate = RATE
	out.stereo = false
	out.data = bytes
	out.loop_mode = AudioStreamWAV.LOOP_FORWARD
	out.loop_begin = 0
	out.loop_end = total
	return out


## kind 1 = quadrada, 2 = triangular; `wave` mistura um pouco de serra (0..1).
static func _voice(buf: PackedFloat32Array, start: int, length: int, freq: float, amp: float, kind: int, decay: float, wave: float) -> void:
	var n := mini(length, buf.size() - start)
	for i in range(n):
		var t := float(i) / float(RATE)
		var ph := fposmod(t * freq, 1.0)
		var w: float
		if kind == 1:
			w = (1.0 if ph < 0.5 else -1.0) * 0.6 + (ph * 2.0 - 1.0) * 0.4 * wave
		else:
			w = (absf(ph * 4.0 - 2.0) - 1.0) + (ph * 2.0 - 1.0) * 0.25 * wave
		var env := minf(t * 180.0, 1.0) * exp(-t * decay)
		buf[start + i] += w * env * amp


static func _kick(buf: PackedFloat32Array, start: int, length: int, amp: float) -> void:
	var n := mini(length, buf.size() - start)
	for i in range(n):
		var t := float(i) / float(RATE)
		var f := 52.0 + 90.0 * exp(-t * 28.0)
		buf[start + i] += sin(TAU * f * t) * exp(-t * 11.0) * amp


static func _hat(buf: PackedFloat32Array, start: int, length: int, amp: float, rng: RandomNumberGenerator) -> void:
	var n := mini(length, buf.size() - start)
	for i in range(n):
		var t := float(i) / float(RATE)
		buf[start + i] += rng.randf_range(-1.0, 1.0) * exp(-t * 70.0) * amp
