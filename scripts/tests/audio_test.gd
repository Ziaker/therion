extends SceneTree
## Verifica a camada de audio: todos os efeitos sintetizados, variantes, picos
## dentro do limite e tempo de montagem aceitavel.
## Run: godot --headless --path game --script res://scripts/tests/audio_test.gd

const GameAudioScript = preload("res://scripts/audio/game_audio.gd")
const REQUIRED := ["throw", "power_throw", "pass", "feint", "hit_light", "hit_mid", "hit_heavy", "ko", "catch",
	"parry", "volley", "dodge", "bounce", "pickup", "step", "land", "special", "start", "beep", "beep_go",
	"win", "lose", "final_whistle", "crowd_ooh", "ui_click", "ui_hover", "ui_back", "heartbeat"]


func _init() -> void:
	_run.call_deferred()


func _run() -> void:
	var failures: Array[String] = []
	var a = GameAudioScript.new()
	root.add_child(a)
	var t0 := Time.get_ticks_msec()
	a.setup(null)
	var ms := Time.get_ticks_msec() - t0
	for n in REQUIRED:
		if not a.has_sound(n):
			failures.append("falta_" + n)
			continue
		var list: Array = a._variants[n]
		var expected := int(GameAudioScript.COUNTS.get(n, GameAudioScript.VARIANTS))
		if list.size() != expected:
			failures.append("variantes_" + n)
		for st in list:
			var peak := 0
			var data: PackedByteArray = st.data
			for i in range(0, data.size() / 2, 7):
				peak = maxi(peak, absi(data.decode_s16(i * 2)))
			if peak < 400:
				failures.append("mudo_" + n)
				break
			if peak > 31000:
				failures.append("estoura_" + n)
				break
	# variantes de um mesmo efeito devem diferir (sem repeticao mecanica)
	var h: Array = a._variants["hit_heavy"]
	if h[0].data == h[1].data:
		failures.append("variantes_identicas")
	# Trilhas: uma por mapa, em loop, sem estouro e geradas em tempo razoavel.
	var MusicGen = load("res://scripts/audio/music_gen.gd")
	for style in ["quarry", "forge", "neon"]:
		var m0 := Time.get_ticks_msec()
		var track = MusicGen.build(style)
		var gen_ms := Time.get_ticks_msec() - m0
		var peak2 := 0
		for i in range(0, track.data.size() / 2, 11):
			peak2 = maxi(peak2, absi(track.data.decode_s16(i * 2)))
		if track.loop_mode != AudioStreamWAV.LOOP_FORWARD or track.data.size() < 200000:
			failures.append("musica_loop_" + style)
		if peak2 < 8000 or peak2 > 31000:
			failures.append("musica_nivel_" + style)
		if gen_ms > 6000:
			failures.append("musica_lenta_" + style)
		print("MUSIC %s bytes=%d gen_ms=%d" % [style, track.data.size(), gen_ms])
	if ms > 4000:
		failures.append("montagem_lenta_%dms" % ms)
	print("AUDIO_TEST sounds=%d setup_ms=%d failures=%s" % [REQUIRED.size(), ms, failures])
	quit(0 if failures.is_empty() else 1)
