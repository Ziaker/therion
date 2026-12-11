extends Node
## Camada de audio do jogo: variantes sintetizadas (sem repeticao mecanica),
## posicionamento 3D dos efeitos, reverb de ginasio no barramento SFX,
## ambiente de torcida que reage ao jogo, apito/contagem e sons de interface.
## Tudo gerado por codigo (sem arquivos de audio), como o restante do projeto.

const RATE := 22050
const VARIANTS := 4
const POOL_3D := 10
const POOL_2D := 6
## Numero de variantes por efeito (padrao VARIANTS).
const COUNTS := {"step": 6, "land": 3, "special": 2, "start": 1, "beep": 1, "beep_go": 1, "win": 1, "lose": 1,
	"final_whistle": 1, "crowd_ooh": 3, "ui_click": 1, "ui_hover": 1, "ui_back": 1, "heartbeat": 1}

var _variants := {}          # nome -> Array[AudioStreamWAV]
var _pool_2d: Array[AudioStreamPlayer] = []
var _pool_3d: Array[AudioStreamPlayer3D] = []
var _idx_2d := 0
var _idx_3d := 0
var _crowd: AudioStreamPlayer = null
var _music: AudioStreamPlayer = null
var _music_cache := {}
var _music_style := ""
const MusicGen = preload("res://scripts/audio/music_gen.gd")
var _crowd_level := 0.25
var _crowd_target := 0.25
var _last_step_msec := 0
var _last_charge_msec := 0
var game: Node = null
var enabled := true


func setup(p_game: Node) -> void:
	game = p_game
	_ensure_buses()
	_build_all()
	for i in range(POOL_2D):
		var p := AudioStreamPlayer.new()
		p.bus = "SFX"
		add_child(p)
		_pool_2d.append(p)
	for i in range(POOL_3D):
		var p3 := AudioStreamPlayer3D.new()
		p3.bus = "SFX"
		p3.unit_size = 9.0
		p3.max_distance = 60.0
		p3.attenuation_model = AudioStreamPlayer3D.ATTENUATION_INVERSE_DISTANCE
		p3.panning_strength = 1.2
		add_child(p3)
		_pool_3d.append(p3)
	_crowd = AudioStreamPlayer.new()
	_crowd.stream = _make_crowd_loop()
	_crowd.bus = "Ambience"
	_crowd.volume_db = -34.0
	add_child(_crowd)
	_crowd.play()
	_music = AudioStreamPlayer.new()
	_music.bus = "Music"
	_music.volume_db = -17.0
	add_child(_music)


## Troca a trilha (por mapa). Gera a faixa na primeira vez e guarda em cache.
func set_music_style(style_id: String) -> void:
	if _music == null or style_id == _music_style:
		return
	_music_style = style_id
	if not _music_cache.has(style_id):
		_music_cache[style_id] = MusicGen.build(style_id)
	_music.stream = _music_cache[style_id]
	_music.play()


func _process(delta: float) -> void:
	if _crowd == null:
		return
	_crowd_level = lerpf(_crowd_level, _crowd_target, clampf(delta * 3.0, 0.0, 1.0))
	_crowd_target = lerpf(_crowd_target, _base_crowd(), clampf(delta * 0.8, 0.0, 1.0))
	_crowd.volume_db = linear_to_db(clampf(_crowd_level, 0.001, 1.0)) - 20.0
	_crowd.pitch_scale = 0.94 + _crowd_level * 0.16
	if _music != null:
		var target_db := -15.0 if (game != null and game.has_method("is_playing") and bool(game.is_playing())) else -12.0
		_music.volume_db = lerpf(_music.volume_db, target_db, clampf(delta * 2.0, 0.0, 1.0))


func _base_crowd() -> float:
	if game != null and game.has_method("is_playing") and bool(game.is_playing()):
		return 0.30
	return 0.18


## Aumenta a empolgacao da torcida (0..1) por um instante.
func crowd_excite(amount: float) -> void:
	_crowd_target = clampf(maxf(_crowd_target, _base_crowd() + amount), 0.0, 1.0)


# ----------------------------------------------------------------------------
# reproducao
# ----------------------------------------------------------------------------
func has_sound(sfx_name: String) -> bool:
	return _variants.has(sfx_name)


## Toca um efeito. `pos` != null usa som 3D (panorama e distancia).
func play(sfx_name: String, pitch: float = 1.0, pos = null, volume_db: float = 0.0) -> void:
	if not enabled or not _variants.has(sfx_name):
		return
	var list: Array = _variants[sfx_name]
	var stream: AudioStreamWAV = list[randi() % list.size()]
	var jitter := randf_range(0.97, 1.04)
	if pos is Vector3 and _can_3d():
		var p3: AudioStreamPlayer3D = _pool_3d[_idx_3d]
		_idx_3d = (_idx_3d + 1) % _pool_3d.size()
		p3.stream = stream
		p3.global_position = pos
		p3.pitch_scale = pitch * jitter
		p3.volume_db = volume_db - 6.0
		p3.play()
	else:
		var p: AudioStreamPlayer = _pool_2d[_idx_2d]
		_idx_2d = (_idx_2d + 1) % _pool_2d.size()
		p.stream = stream
		p.pitch_scale = pitch * jitter
		p.volume_db = volume_db - 8.0
		p.play()


func _can_3d() -> bool:
	return get_viewport() != null and get_viewport().get_camera_3d() != null


## Camadas de impacto por faixa de dano: 0 leve, 1 medio, 2 pesado, 3 KO.
func play_hit(tier: int, pos = null) -> void:
	match tier:
		0:
			play("hit_light", 1.0, pos)
			crowd_excite(0.12)
		1:
			play("hit_mid", 1.0, pos)
			crowd_excite(0.2)
		2:
			play("hit_heavy", 1.0, pos)
			play("crowd_ooh", 1.0, null, -6.0)
			crowd_excite(0.32)
		_:
			play("hit_heavy", 0.9, pos)
			play("ko", 1.0, pos)
			play("crowd_ooh", 0.85, null, -2.0)
			crowd_excite(0.55)


## Subida de tom enquanto o arremesso carrega (charge 0..1).
func charge_riser(charge: float) -> void:
	var now := Time.get_ticks_msec()
	if float(now - _last_charge_msec) < 85.0 - charge * 30.0:
		return
	_last_charge_msec = now
	play("pickup", 0.7 + charge * 1.5, null, -13.0)


func step(pos: Vector3, speed: float) -> void:
	var now := Time.get_ticks_msec()
	var gap := 330.0 - clampf(speed, 0.0, 10.0) * 18.0
	if float(now - _last_step_msec) < gap:
		return
	_last_step_msec = now
	play("step", 1.0 + clampf(speed, 0.0, 9.0) * 0.015, pos, -9.0)


func _ensure_buses() -> void:
	if AudioServer.get_bus_index("SFX") < 0:
		AudioServer.add_bus()
		var i := AudioServer.bus_count - 1
		AudioServer.set_bus_name(i, "SFX")
		AudioServer.set_bus_send(i, "Master")
	if AudioServer.get_bus_index("Music") < 0:
		AudioServer.add_bus()
		var m := AudioServer.bus_count - 1
		AudioServer.set_bus_name(m, "Music")
		AudioServer.set_bus_send(m, "Master")
	if AudioServer.get_bus_index("Ambience") < 0:
		AudioServer.add_bus()
		var j := AudioServer.bus_count - 1
		AudioServer.set_bus_name(j, "Ambience")
		AudioServer.set_bus_send(j, "Master")
	var sfx_idx := AudioServer.get_bus_index("SFX")
	if AudioServer.get_bus_effect_count(sfx_idx) == 0:
		var rv := AudioEffectReverb.new()
		rv.room_size = 0.42
		rv.damping = 0.55
		rv.wet = 0.13
		rv.dry = 0.92
		AudioServer.add_bus_effect(sfx_idx, rv)
	if AudioServer.get_bus_effect_count(0) == 0:
		var lim := AudioEffectLimiter.new()
		lim.ceiling_db = -1.0
		AudioServer.add_bus_effect(0, lim)


# ----------------------------------------------------------------------------
# sintese
# ----------------------------------------------------------------------------
func _add(sfx_name: String, duration: float, gen: Callable) -> void:
	var list: Array = []
	for v in range(int(COUNTS.get(sfx_name, VARIANTS))):
		list.append(_render(duration, gen, v))
	_variants[sfx_name] = list


func _render(duration: float, gen: Callable, variant: int) -> AudioStreamWAV:
	var count := int(duration * RATE)
	var bytes := PackedByteArray()
	bytes.resize(count * 2)
	for i in range(count):
		var t := float(i) / float(RATE)
		var s: float = clampf(gen.call(t, variant), -0.95, 0.95)
		bytes.encode_s16(i * 2, int(s * 32767.0))
	var st := AudioStreamWAV.new()
	st.format = AudioStreamWAV.FORMAT_16_BITS
	st.mix_rate = RATE
	st.stereo = false
	st.data = bytes
	return st


func _n() -> float:
	return randf_range(-1.0, 1.0)


func _build_all() -> void:
	# Arremessos
	_add("throw", 0.16, func(t: float, v: int) -> float:
		var f := 640.0 + 70.0 * v
		return (sin(TAU * (f - 380.0 * t) * t) * 0.20 + _n() * 0.13) * exp(-t * 23.0))
	_add("power_throw", 0.30, func(t: float, v: int) -> float:
		var boom := sin(TAU * (170.0 - 105.0 * t) * t) * 0.50 * exp(-t * 13.0)
		var whoosh := (sin(TAU * (540.0 - 310.0 * t) * t) * 0.20 + _n() * 0.22) * exp(-t * 15.0)
		return boom + whoosh + _n() * 0.06 * exp(-t * 60.0))
	_add("pass", 0.12, func(t: float, v: int) -> float:
		return sin(TAU * (390.0 + 28.0 * v) * t) * 0.17 * exp(-t * 20.0))
	_add("feint", 0.10, func(t: float, v: int) -> float:
		return sin(TAU * (650.0 - 290.0 * t) * t) * 0.22 * exp(-t * 34.0))
	# Impactos por faixa
	_add("hit_light", 0.20, func(t: float, v: int) -> float:
		return (sin(TAU * (150.0 + 12.0 * v) * t) * 0.40 + _n() * 0.22 * exp(-t * 50.0)) * exp(-t * 22.0))
	_add("hit_mid", 0.26, func(t: float, v: int) -> float:
		var thump := sin(TAU * (112.0 + 8.0 * v - 30.0 * t) * t) * 0.52
		return (thump + _n() * 0.26 * exp(-t * 45.0)) * exp(-t * 16.0))
	_add("hit_heavy", 0.40, func(t: float, v: int) -> float:
		var sub := sin(TAU * (72.0 + 6.0 * v) * t) * 0.48 * exp(-t * 9.0)
		var body := sin(TAU * (130.0 - 55.0 * t) * t) * 0.30 * exp(-t * 14.0)
		return sub + body + _n() * 0.22 * exp(-t * 36.0))
	_add("ko", 0.55, func(t: float, v: int) -> float:
		var sub_drop := sin(TAU * (140.0 * exp(-t * 3.6)) * t) * 0.58 * exp(-t * 4.8)
		return sub_drop + _n() * 0.34 * exp(-t * 34.0))
	# Defesa
	_add("catch", 0.14, func(t: float, v: int) -> float:
		return (sin(TAU * (540.0 + 25.0 * v) * t) * 0.22 + sin(TAU * 820.0 * t) * 0.12) * exp(-t * 24.0))
	_add("parry", 0.26, func(t: float, v: int) -> float:
		var clang := (sin(TAU * (960.0 + 30.0 * v) * t) * 0.27 + sin(TAU * 1480.0 * t) * 0.19 + sin(TAU * 2190.0 * t) * 0.11) * exp(-t * 17.0)
		return clang + sin(TAU * (150.0 - 90.0 * t) * t) * 0.44 * exp(-t * 24.0))
	_add("volley", 0.20, func(t: float, v: int) -> float:
		var snap := (sin(TAU * (1100.0 - 750.0 * t) * t) * 0.27 + _n() * 0.22 * exp(-t * 45.0)) * exp(-t * 21.0)
		return snap + sin(TAU * (180.0 - 110.0 * t) * t) * 0.36 * exp(-t * 19.0))
	_add("dodge", 0.18, func(t: float, v: int) -> float:
		var air := _n() * 0.25 * sin(minf(t / 0.18, 1.0) * PI)
		return air + sin(TAU * (320.0 + 480.0 * t) * t) * 0.13 * exp(-t * 15.0))
	# Bola / mundo
	_add("bounce", 0.18, func(t: float, v: int) -> float:
		var thump := sin(TAU * (118.0 + 6.0 * v - 50.0 * t) * t) * 0.42
		return (thump + _n() * 0.15 * exp(-t * 55.0)) * exp(-t * 23.0))
	_add("pickup", 0.11, func(t: float, v: int) -> float:
		return sin(TAU * (700.0 + 40.0 * v) * t) * 0.16 * exp(-t * 26.0))
	_add("step", 0.09, func(t: float, v: int) -> float:
		return (sin(TAU * (88.0 + 9.0 * v) * t) * 0.30 + _n() * 0.10 * exp(-t * 80.0)) * exp(-t * 38.0))
	_add("land", 0.16, func(t: float, v: int) -> float:
		return (sin(TAU * (74.0 - 22.0 * t) * t) * 0.46 + _n() * 0.16 * exp(-t * 60.0)) * exp(-t * 20.0))
	_add("special", 0.60, func(t: float, v: int) -> float:
		return (sin(TAU * (220.0 + 660.0 * t) * t) * 0.30 + _n() * 0.06) * exp(-t * 3.8))
	# Fluxo de partida
	_add("start", 0.45, func(t: float, v: int) -> float:
		# apito curto com trinado
		var trill := sin(TAU * 38.0 * t) * 0.35 + 0.65
		return (sin(TAU * 2750.0 * t) * 0.14 + sin(TAU * 2910.0 * t) * 0.10) * trill * minf(t * 60.0, 1.0) * exp(-t * 4.0))
	_add("beep", 0.12, func(t: float, v: int) -> float:
		return sin(TAU * 880.0 * t) * 0.22 * minf(t * 120.0, 1.0) * exp(-t * 14.0))
	_add("beep_go", 0.34, func(t: float, v: int) -> float:
		return (sin(TAU * 1320.0 * t) * 0.20 + sin(TAU * 1980.0 * t) * 0.08) * minf(t * 120.0, 1.0) * exp(-t * 6.0))
	_add("win", 0.9, func(t: float, v: int) -> float:
		var notes: Array[float] = [523.25, 659.25, 783.99, 1046.5, 1318.5]
		var idx := mini(int(t / 0.13), notes.size() - 1)
		return (sin(TAU * notes[idx] * t) * 0.18 + sin(TAU * notes[idx] * 2.0 * t) * 0.05) * exp(-t * 3.2))
	_add("lose", 0.9, func(t: float, v: int) -> float:
		var notes: Array[float] = [392.0, 329.63, 261.63, 196.0, 164.81]
		var idx := mini(int(t / 0.15), notes.size() - 1)
		return sin(TAU * notes[idx] * t) * 0.19 * exp(-t * 3.4))
	_add("final_whistle", 0.7, func(t: float, v: int) -> float:
		var trill := sin(TAU * 34.0 * t) * 0.3 + 0.7
		return (sin(TAU * 2600.0 * t) * 0.15 + sin(TAU * 2780.0 * t) * 0.10) * trill * minf(t * 60.0, 1.0) * exp(-t * 2.6))
	# Torcida (one-shot)
	_add("crowd_ooh", 0.8, func(t: float, v: int) -> float:
		var env := sin(minf(t / 0.8, 1.0) * PI)
		var voice := sin(TAU * (210.0 + 60.0 * v - 40.0 * t) * t) * 0.08 + sin(TAU * (330.0 + 30.0 * v) * t) * 0.05
		return (voice + _n() * 0.11) * env * env)
	# Interface
	_add("ui_click", 0.07, func(t: float, v: int) -> float:
		return (sin(TAU * 1180.0 * t) * 0.20 + sin(TAU * 1770.0 * t) * 0.09) * exp(-t * 55.0))
	_add("ui_hover", 0.05, func(t: float, v: int) -> float:
		return sin(TAU * 820.0 * t) * 0.10 * exp(-t * 70.0))
	_add("ui_back", 0.09, func(t: float, v: int) -> float:
		return sin(TAU * (700.0 - 260.0 * t) * t) * 0.17 * exp(-t * 38.0))
	_add("heartbeat", 0.45, func(t: float, v: int) -> float:
		var b1 := sin(TAU * 52.0 * t) * exp(-t * 26.0)
		var t2 := maxf(t - 0.18, 0.0)
		var b2 := sin(TAU * 46.0 * t2) * exp(-t2 * 30.0) * (1.0 if t > 0.18 else 0.0)
		return (b1 * 0.50 + b2 * 0.38))


## Cama de ruido filtrado em loop: murmurio da torcida.
func _make_crowd_loop() -> AudioStreamWAV:
	var seconds := 4.0
	var count := int(seconds * RATE)
	var bytes := PackedByteArray()
	bytes.resize(count * 2)
	var lp1 := 0.0
	var lp2 := 0.0
	for i in range(count):
		var t := float(i) / float(RATE)
		var n := randf_range(-1.0, 1.0)
		lp1 += (n - lp1) * 0.09
		lp2 += (lp1 - lp2) * 0.12
		# ondulacao lenta para parecer gente conversando
		var swell := 0.75 + 0.25 * sin(TAU * t / seconds * 2.0) * sin(TAU * t / seconds * 3.0 + 1.3)
		var s := clampf(lp2 * 5.5 * swell, -0.9, 0.9)
		bytes.encode_s16(i * 2, int(s * 32767.0))
	# emenda sem estalo: cross-fade dos ultimos 200 amostras com as primeiras
	for k in range(200):
		var a := float(k) / 200.0
		var head := bytes.decode_s16(k * 2)
		var tail := bytes.decode_s16((count - 200 + k) * 2)
		bytes.encode_s16((count - 200 + k) * 2, int(lerpf(float(tail), float(head), a)))
	var st := AudioStreamWAV.new()
	st.format = AudioStreamWAV.FORMAT_16_BITS
	st.mix_rate = RATE
	st.stereo = false
	st.data = bytes
	st.loop_mode = AudioStreamWAV.LOOP_FORWARD
	st.loop_begin = 0
	st.loop_end = count
	return st
