extends SceneTree

## Teste automatizado CLI da Fase C (CharacterAnimationController, transições, prioridades,
## slicing, time warping, root motion policies e reset). Não depende de GLBs externos (< 1s):
##   godot --headless --script res://scripts/anim_engine/tests/test_phase_c_controller.gd

var _events_log: Array[String] = []

func _init() -> void:
	# O SceneTree só fica "inside tree" após o primeiro frame; adiar garante
	# SkinReference/global_transform válidos para root motion e bake de pose.
	_run.call_deferred()


func _run() -> void:
	var failures: Array[String] = []

	# 1) Constrói cena sintética com Skeleton3D (2 ossos) + AnimationPlayer
	var host := Node3D.new()
	get_root().add_child(host)
	var model_root := Node3D.new()
	host.add_child(model_root)

	var sk := Skeleton3D.new()
	sk.name = "TestSkeleton"
	sk.add_bone("root")
	sk.add_bone("hips")
	sk.set_bone_parent(1, 0)
	sk.set_bone_rest(0, Transform3D.IDENTITY)
	sk.set_bone_rest(1, Transform3D(Basis.IDENTITY, Vector3(0.0, 1.0, 0.0)))
	model_root.add_child(sk)

	var ap := AnimationPlayer.new()
	ap.name = "AnimationPlayer"
	model_root.add_child(ap)

	var lib := AnimationLibrary.new()
	lib.add_animation(&"idle_clip", _make_anim(1.0, Animation.LOOP_LINEAR, Vector3.ZERO))
	lib.add_animation(&"run_rm_clip", _make_anim(1.0, Animation.LOOP_LINEAR, Vector3(4.0, 0.4, 0.0)))
	lib.add_animation(&"throw_clip", _make_anim(2.0, Animation.LOOP_NONE, Vector3(1.0, 0.0, 0.0)))
	lib.add_animation(&"catch_clip", _make_anim(1.0, Animation.LOOP_NONE, Vector3.ZERO))
	lib.add_animation(&"ko_clip", _make_anim(1.0, Animation.LOOP_NONE, Vector3(2.0, 0.0, 0.0)))
	ap.add_animation_library(&"", lib)

	# 2) Monta CharacterDefinition de teste
	var skp := AnimSkeletonProfile.new()
	skp.family_id = "synthetic"
	skp.root_bone = "root"
	skp.hips_bone = "hips"

	var prof := AnimationProfile.new()
	prof.family_id = "synthetic"
	prof.default_crossfade = 0.0

	var c_idle := ActionClipDef.new()
	c_idle.action = AnimActions.Action.IDLE
	c_idle.clip_name = "idle_clip"
	c_idle.approved = true

	var c_run := ActionClipDef.new()
	c_run.action = AnimActions.Action.RUN
	c_run.clip_name = "run_rm_clip"
	c_run.root_motion_policy = ActionClipDef.RootMotionPolicy.IGNORE_HORIZONTAL
	c_run.approved = true

	var c_throw := ActionClipDef.new()
	c_throw.action = AnimActions.Action.THROW
	c_throw.clip_name = "throw_clip"
	c_throw.slice_start = 0.2
	c_throw.slice_end = 1.2
	c_throw.target_mechanical_duration = 0.50 # 1.0s de trecho em 0.50s -> 2.0x
	c_throw.root_motion_policy = ActionClipDef.RootMotionPolicy.ALLOW_HORIZONTAL
	c_throw.approved = true

	var c_ko := ActionClipDef.new()
	c_ko.action = AnimActions.Action.KO
	c_ko.clip_name = "ko_clip"
	c_ko.root_motion_policy = ActionClipDef.RootMotionPolicy.IGNORE_ALL
	c_ko.approved = true

	var c_catch := ActionClipDef.new()
	c_catch.action = AnimActions.Action.CATCH
	c_catch.clip_name = "catch_clip"
	c_catch.approved = true

	prof.actions = [c_idle, c_run, c_throw, c_catch, c_ko]

	var def := CharacterDefinition.new()
	def.id = "synth_unit"
	def.display_name = "Synthetic Unit"
	def.model_scene_path = "res://synthetic.glb"
	def.skeleton_profile = skp
	def.animation_profile = prof

	# 3) Vincula CharacterAnimationController
	var ctrl := CharacterAnimationController.new()
	ctrl.auto_process = false
	ctrl.enable_procedural_layer = false
	host.add_child(ctrl)
	ctrl.action_started.connect(func(a, e, _cd, _fb): _events_log.append("start:%d:%d" % [a, e]))
	ctrl.action_finished.connect(func(a, e): _events_log.append("finish:%d:%d" % [a, e]))
	ctrl.action_cancelled.connect(func(a, e, _r): _events_log.append("cancel:%d:%d" % [a, e]))

	if not ctrl.bind_character(def, model_root, ap, sk):
		failures.append("bind_character retornou false.")

	# 4) Teste de locomoção + RootMotionPolicy.IGNORE_HORIZONTAL
	ctrl.update_locomotion(Vector3(6.4, 0.0, 0.0), true, false, false, 0.0)
	ctrl.step(0.5) # metade do clipe de 1s -> deslocamento X=2.0m, Y=0.2m
	if ctrl.get_current_action() != AnimActions.Action.RUN:
		failures.append("Locomoção não transitou para RUN.")
	var comp := ctrl.root_motion_handler.get_last_compensation()
	if absf(comp.x - 2.0) > 0.15 or absf(comp.y) > 0.01:
		failures.append("IGNORE_HORIZONTAL falhou: comp=%s (esperado x~2.0, y=0.0)" % str(comp))
	if ctrl.consume_root_motion_delta().length() > 0.001:
		failures.append("IGNORE_HORIZONTAL não deveria acumular root motion delta.")

	# 5) Teste de Fallback (AIR_THROW -> THROW), Prioridade, Slicing e ALLOW_HORIZONTAL
	var exec_throw := ctrl.request_action(AnimActions.Action.AIR_THROW)
	if exec_throw <= 0:
		failures.append("request_action(AIR_THROW) falhou no fallback para THROW.")
	# Ação de prioridade menor (PICKUP=30 < THROW=45) não deve interromper THROW
	var rejected := ctrl.request_action(AnimActions.Action.PICKUP)
	if rejected != -1:
		failures.append("Prioridade menor (PICKUP) interrompeu THROW indevidamente.")

	# Avança 0.25s (metade de target_mechanical_duration=0.50s) -> ainda deve estar travada
	ctrl.step(0.25)
	if not ctrl.is_action_locked():
		failures.append("THROW terminou cedo demais em 0.25s (alvo 0.50s).")
	var rm_delta := ctrl.consume_root_motion_delta()
	if rm_delta.x <= 0.1:
		failures.append("ALLOW_HORIZONTAL não expôs delta X positivo: %s" % str(rm_delta))

	# Avança mais 0.30s -> deve concluir no slice_end e retornar à locomoção
	ctrl.step(0.30)
	if ctrl.is_action_locked():
		failures.append("THROW não concluiu após ultrapassar target_mechanical_duration.")

	# 5b) Prioridade pertence à AÇÃO solicitada, não ao clipe de fallback.
	ctrl.request_action(AnimActions.Action.CATCH)
	if ctrl.get_current_action() != AnimActions.Action.CATCH or not ctrl.is_action_locked():
		failures.append("CATCH não iniciou como ação travada.")
	# CATCH_FAIL (50) usa o clipe de CATCH, mas não pode interromper CATCH (55).
	if ctrl.request_action(AnimActions.Action.CATCH_FAIL) != -1:
		failures.append("CATCH_FAIL interrompeu CATCH (prioridade do fallback usada indevidamente).")
	# PARRY (58) usa o clipe de CATCH, mas deve interromper CATCH (55).
	if ctrl.request_action(AnimActions.Action.PARRY) <= 0:
		failures.append("PARRY não interrompeu CATCH (prioridade da ação ignorada).")

	# 6) Teste de KO: interrompe ação ativa, trava controller e zera tudo em reset_controller()
	ctrl.request_action(AnimActions.Action.THROW)
	var exec_ko := ctrl.request_action(AnimActions.Action.KO)
	if exec_ko <= 0 or not ctrl.is_ko_locked():
		failures.append("KO não travou o controller.")
	if ctrl.request_action(AnimActions.Action.THROW) != -1:
		failures.append("Controller aceitou THROW mesmo travado em KO.")

	ctrl.step(1.2)
	if not ctrl.is_ko_locked():
		failures.append("KO perdeu trava ao terminar o clipe.")

	# Passos extras após o fim do KO não podem reemitir action_finished.
	ctrl.step(0.5)
	ctrl.step(0.5)
	var ko_finishes := 0
	for ev in _events_log:
		if ev.begins_with("finish:%d:" % AnimActions.Action.KO):
			ko_finishes += 1
	if ko_finishes != 1:
		failures.append("KO emitiu action_finished %d vez(es) (esperado 1)." % ko_finishes)

	ctrl.reset_controller()
	if ctrl.is_ko_locked() or ctrl.is_action_locked() or ctrl.get_current_action() != AnimActions.Action.IDLE:
		failures.append("reset_controller() não restaurou estado limpo (IDLE).")
	if not model_root.position.is_equal_approx(Vector3.ZERO):
		failures.append("reset_controller() deixou resíduo em model_root.position: %s" % str(model_root.position))

	# 7) Camada procedural: impulso + passos grandes não podem explodir a mola.
	ctrl.procedural_layer.enabled = true
	ctrl.procedural_layer.trigger_squash_impulse(0.2)
	for i in range(10):
		ctrl.step(0.5)
	var proc_scale := model_root.scale
	if not (is_finite(proc_scale.x) and is_finite(proc_scale.y) and is_finite(proc_scale.z)):
		failures.append("AnimProceduralLayer gerou escala não finita: %s" % str(proc_scale))
	elif proc_scale.y < 0.5 or proc_scale.y > 1.5:
		failures.append("AnimProceduralLayer explodiu com passo grande: scale=%s" % str(proc_scale))

	host.free()
	var all_ok := failures.is_empty()
	print("PHASE_C_TEST ok=%s events=%d failures=%s" % [all_ok, _events_log.size(), str(failures)])
	quit(0 if all_ok else 1)


func _make_anim(length: float, loop_mode: int, end_offset: Vector3) -> Animation:
	var a := Animation.new()
	a.length = length
	a.loop_mode = loop_mode
	var t := a.add_track(Animation.TYPE_POSITION_3D)
	a.track_set_path(t, NodePath("TestSkeleton:hips"))
	a.position_track_insert_key(t, 0.0, Vector3(0.0, 1.0, 0.0))
	a.position_track_insert_key(t, length, Vector3(0.0, 1.0, 0.0) + end_offset)
	return a
